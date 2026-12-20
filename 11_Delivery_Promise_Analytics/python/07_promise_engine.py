"""
ORGEE — Phase 11: Delivery Promise Analytics
07_promise_engine.py

Question
    Can the company break fewer delivery promises without simply
    promising longer delivery for everyone?

Idea ("storm rule")
    Broken promises cluster in storm weeks (see 05_storm_weeks.sql).
    A warning sign is visible on the day an order is placed: the
    in-transit backlog, i.e. parcels handed to carriers in the last
    60 days and not yet delivered, measured in days of normal
    deliveries (previous 28 days).

    Storm rule: when the backlog is above a threshold, add K days to
    the promise. Otherwise, keep Olist's promise unchanged.

Honest test
    - Thresholds are learned on orders from 1 Mar to 31 Dec 2017 only.
    - The rule is tested on 2018 orders it has never seen.
    - It is compared with the fair alternative: adding the SAME
      average number of days to every order ("flat padding").
    - Longer promises may reduce sales. Olist has no data to measure
      that, so it is shown as a trade-off, not a claim.

Data
    REAL Olist data only: data/processed/Public (Phase 2 output).
    Same population and rules as sql/02_vw_promise_orders.sql.

Outputs (written to ../results/)
    07_storm_rule_results.csv    every threshold × K combination tested
    07_promise_simulator.json    precomputed data for the website page

Run from the repository root:
    python 11_Delivery_Promise_Analytics/python/07_promise_engine.py
"""

from pathlib import Path
import json

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "data" / "processed" / "Public"
OUT = ROOT / "11_Delivery_Promise_Analytics" / "results"
OUT.mkdir(parents=True, exist_ok=True)

TRAIN_START, TEST_START = "2017-03-01", "2018-01-01"
WINDOW_DAYS = 60          # parcels older than this are not counted as in transit
BASELINE_DAYS = 28        # deliveries per day are averaged over this many days
PERCENTILES = [0.60, 0.70, 0.80]
EXTRA_DAYS = [3, 5, 7, 10]
CHOSEN = (0.80, 10)       # rule shown as the recommendation


# ------------------------------------------------------------------
# 1. Analysis population (same rules as vw_Promise_Orders)
# ------------------------------------------------------------------
def load_orders() -> tuple[pd.DataFrame, pd.DataFrame]:
    dates = ["order_purchase_timestamp", "order_delivered_carrier_date",
             "order_delivered_customer_date", "order_estimated_delivery_date"]
    orders = pd.read_csv(DATA / "olist_orders_dataset.csv", parse_dates=dates)
    reviews = pd.read_csv(DATA / "olist_order_reviews_dataset.csv")
    items = pd.read_csv(DATA / "olist_order_items_dataset.csv")
    sellers = pd.read_csv(DATA / "olist_sellers_dataset.csv")
    customers = pd.read_csv(DATA / "olist_customers_dataset.csv")

    d = orders[(orders.order_status == "delivered")
               & orders.order_delivered_customer_date.notna()
               & orders.order_estimated_delivery_date.notna()].copy()

    purchase = d.order_purchase_timestamp.dt.normalize()
    delivered = d.order_delivered_customer_date.dt.normalize()
    promised = d.order_estimated_delivery_date.dt.normalize()
    d["purchase_date"] = purchase
    d["promise_days"] = (promised - purchase).dt.days
    d["delivery_days"] = (delivered - purchase).dt.days
    d["days_vs_promise"] = (delivered - promised).dt.days
    d["is_late"] = d.days_vs_promise > 0

    score = reviews.groupby("order_id").review_score.mean().rename("review_score")
    d = d.merge(score, on="order_id")                       # orders with a review
    d["is_bad_review"] = d.review_score <= 2

    first_item = items[items.order_item_id == 1][["order_id", "seller_id"]]
    first_item = first_item.merge(sellers[["seller_id", "seller_state"]], on="seller_id")
    d = d.merge(first_item[["order_id", "seller_state"]], on="order_id", how="left")
    d = d.merge(customers[["customer_id", "customer_state"]], on="customer_id", how="left")
    d["route"] = d.seller_state + ">" + d.customer_state
    return d, orders


# ------------------------------------------------------------------
# 2. Daily in-transit backlog (same rule as Daily_Delivery_Pressure)
# ------------------------------------------------------------------
def daily_backlog(orders: pd.DataFrame) -> pd.Series:
    days = pd.date_range("2016-09-01", "2018-11-30")
    carrier = orders.order_delivered_carrier_date.dt.normalize()
    delivered = orders.order_delivered_customer_date.dt.normalize()

    parcels = pd.DataFrame({"carrier": carrier, "delivered": delivered}).dropna(subset=["carrier"])
    # A parcel is in transit on day t when it reached the carrier in
    # [t-60, t-1] and is delivered on or after t (or never).
    first_day = parcels.carrier + pd.Timedelta(days=1)
    last_day = pd.concat([parcels.carrier + pd.Timedelta(days=WINDOW_DAYS),
                          parcels.delivered.fillna(pd.Timestamp("2100-01-01"))], axis=1).min(axis=1)
    keep = last_day >= first_day
    change = (first_day[keep].value_counts()
              .sub((last_day[keep] + pd.Timedelta(days=1)).value_counts(), fill_value=0))
    in_transit = change.sort_index().cumsum().reindex(days, method="ffill").fillna(0)

    per_day = delivered.value_counts().reindex(days, fill_value=0)
    normal = per_day.rolling(BASELINE_DAYS).mean().shift(1)   # previous 28 days only
    return (in_transit / normal).rename("backlog_days")


# ------------------------------------------------------------------
# 3. Storm rule vs flat padding
# ------------------------------------------------------------------
def broken_rate(delivery_days, promise_days) -> float:
    return float(((delivery_days - promise_days) > 0).mean() * 100)


def flat_padding_rate(test: pd.DataFrame, extra: float) -> float:
    """Broken-promise rate if every order got `extra` more days (interpolated)."""
    low = int(np.floor(extra))
    share = extra - low
    a = broken_rate(test.delivery_days, test.promise_days + low)
    b = broken_rate(test.delivery_days, test.promise_days + low + 1)
    return a * (1 - share) + b * share


def main() -> None:
    d, orders = load_orders()
    d = d.merge(daily_backlog(orders), left_on="purchase_date", right_index=True, how="left")

    train = d[(d.purchase_date >= TRAIN_START) & (d.purchase_date < TEST_START)]
    test = d[d.purchase_date >= TEST_START].copy()

    base_promise = test.promise_days.mean()
    base_broken = broken_rate(test.delivery_days, test.promise_days)

    rows = []
    for pct in PERCENTILES:
        threshold = train.backlog_days.quantile(pct)
        storm = test.backlog_days > threshold
        for k in EXTRA_DAYS:
            new_promise = test.promise_days + np.where(storm, k, 0)
            extra = new_promise.mean() - base_promise
            rule = broken_rate(test.delivery_days, new_promise)
            flat = flat_padding_rate(test, extra)
            rows.append({
                "threshold_percentile": pct,
                "threshold_backlog_days": round(threshold, 2),
                "extra_days_in_storm": k,
                "pct_orders_in_storm": round(storm.mean() * 100, 2),
                "avg_extra_days": round(extra, 2),
                "avg_promise_days": round(new_promise.mean(), 2),
                "pct_broken_storm_rule": round(rule, 2),
                "pct_broken_flat_padding": round(flat, 2),
                "storm_rule_advantage_pp": round(flat - rule, 2),
            })
    results = pd.DataFrame(rows)
    results.to_csv(OUT / "07_storm_rule_results.csv", index=False)

    print(f"2018 test orders: {len(test):,}")
    print(f"Olist today: average promise {base_promise:.2f} days, broken {base_broken:.2f}%")
    print(results.to_string(index=False))

    # --------------------------------------------------------------
    # 4. Data for the website "Promise Simulator"
    # --------------------------------------------------------------
    cliff = (d[d.days_vs_promise.between(-7, 7)]
             .groupby("days_vs_promise")
             .agg(orders=("order_id", "size"),
                  score=("review_score", "mean"),
                  bad=("is_bad_review", "mean")))
    bands = []
    for lo, hi in [(10, 14), (15, 19), (20, 24), (25, 29), (30, 34)]:
        band = d[d.delivery_days.between(lo, hi)]
        for late, group in band.groupby("is_late"):
            bands.append({"band": f"{lo}-{hi}", "late": bool(late), "orders": int(len(group)),
                          "score": round(group.review_score.mean(), 2),
                          "bad_pct": round(group.is_bad_review.mean() * 100, 2)})

    # flat padding curve for the slider (-5 .. +15 days for everyone)
    flat_curve = [{"extra_days": a,
                   "avg_promise_days": round(base_promise + a, 2),
                   "pct_broken": round(broken_rate(test.delivery_days, test.promise_days + a), 2)}
                  for a in range(-5, 16)]

    chosen = results[(results.threshold_percentile == CHOSEN[0])
                     & (results.extra_days_in_storm == CHOSEN[1])].iloc[0].to_dict()

    simulator = {
        "source": "ORGEE Phase 11, real Olist orders (processed). Test period: 2018 orders.",
        "population_orders": int(len(d)),
        "late_orders": int(d.is_late.sum()),
        "cliff": [{"days_vs_promise": int(k), "orders": int(v.orders),
                   "score": round(v.score, 2), "bad_pct": round(v.bad * 100, 2)}
                  for k, v in cliff.iterrows()],
        "same_wait_bands": bands,
        "test_orders_2018": int(len(test)),
        "baseline": {"avg_promise_days": round(base_promise, 2), "pct_broken": round(base_broken, 2)},
        "flat_padding": flat_curve,
        "storm_rules": rows,
        "recommended_rule": chosen,
    }
    with open(OUT / "07_promise_simulator.json", "w", encoding="utf-8") as fh:
        json.dump(simulator, fh, indent=2)
    print(f"\nRecommended rule: {chosen}")


if __name__ == "__main__":
    main()
