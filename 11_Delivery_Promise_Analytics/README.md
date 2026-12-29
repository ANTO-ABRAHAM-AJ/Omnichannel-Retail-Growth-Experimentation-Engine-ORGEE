# ORGEE — Phase 11: Delivery Promise Analytics

**Business Question:**
> **What upsets customers more: a slow delivery, or a broken delivery promise? And can the company break fewer promises?**

**Data Source:**
Real Olist orders only (Phase 2 processed data and the Phase 3 warehouse). No synthetic data is used in this phase.

**Status:**
**Completed, executed in SQL Server, documented and validated.**

---

## 1. Why this phase exists

ORGEE's A/B test (Phase 8) was too small to answer causal questions: about 2,200 users per group could only detect very large effects. Phase 11 answers a causal-style question **without running a test**, by using a natural experiment hidden in 95,824 real orders.

Every order carries a **promised delivery date**. Two customers can wait exactly the same 20 days, but one was promised 25 days and the other 15. If their ratings differ, the difference comes from the **promise**, not the wait (observational, so strong evidence rather than proof; see §7).

---

## 2. Headline findings

| # | Finding | Evidence |
|:-:|---|---|
| 1 | **A broken promise costs far more than a slow delivery** | Same 20 to 24 day wait: 4.05★ when on time vs 2.91★ when late |
| 2 | **The effect survives strict matching** | Same route and same exact delivery days: −1.25★ and +36.88 points of bad reviews (665 matched groups, 4,429 late orders) |
| 3 | **Ratings fall off a cliff at the promised date** | 4.04★ on the day · 3.73★ one day late · 2.68★ three days late · 1.81★ six days late |
| 4 | **Promises are already padded, yet still break** | 92.01% of orders arrive early (median 12 days); 6.66% arrive late |
| 5 | **Broken promises come in storms** | The worst 8 of 83 weeks hold 42.4% of broken promises but only 15.6% of orders |
| 6 | **A warning sign exists on the day of purchase** | Highest in-transit backlog quintile: 12.92% late vs 4.10% in the lowest |
| 7 | **A storm rule breaks ~30% fewer promises** | 2018 test: 7.61% → 5.29%, better than padding every order by the same amount (5.91%) |
| 8 | **The cost is real** | About 2,353 extra bad reviews; customers whose first order was late came back less often (3.10% vs 4.13%) |

---

## 3. Phase 11 structure

| File | Business question | Key techniques |
|---|---|---|
| `sql/01_fact_order_delivery.sql` | Where are the promise and delivery dates in the warehouse? | New fact table (additive), `DATEDIFF`, `TRY_CONVERT`, validation |
| `sql/02_vw_promise_orders.sql` | Which orders can be analyzed, under one set of rules? | View, CTEs, review aggregation, route building |
| `sql/03_promise_cliff.sql` | How do ratings change around the promised date? | Aggregation, `PERCENTILE_CONT`, window functions |
| `sql/04_same_wait_comparison.sql` | Is it the wait or the broken promise? | Banding, conditional aggregation, weighted matched comparison |
| `sql/05_storm_weeks.sql` | Do broken promises cluster, and is there a warning sign? | `RANK`, `NTILE`, calendar table from `Dim_Date`, correlated subqueries |
| `sql/06_cost_of_broken_promises.sql` | What did broken promises cost? | Matched effect × volume, `ROW_NUMBER`, `COUNT OVER` |
| `python/07_promise_engine.py` | Can a storm rule beat Olist's promises? | Train on 2017, test on 2018, comparison with flat padding |
| `08_Storm_Rule_Launch_Pack.md` | Should we launch it, and how? | Business case, stakeholders, AS-IS / TO-BE, requirements, user stories, A/B rollout plan, KPI tree, risks |
| `09_Storm_Rule_Decision_Model.xlsx` | Which rule, and is it worth it? | Excel model for managers: pick a threshold and extra days, INDEX/MATCH into the 12 backtest results, sensitivity grids, scatter chart, business case with a conversion-loss assumption |

Results documents: `01_` to `07_..._Results.md` in this folder. SSMS result screenshots: `images/`. Promise Engine outputs: `results/`.

---

## 4. How to run

1. Run `sql/01_fact_order_delivery.sql` after setting `@BasePath` to your local `data\` folder (same as Phase 3).
2. Run `sql/02` to `sql/06` in order against the ORGEE database.
3. From the repository root: `python 11_Delivery_Promise_Analytics/python/07_promise_engine.py`

Every SQL file lists its expected results at the top. All of them matched when executed.

---

## 5. Changes to the warehouse

Additive only. Phase 11 creates:

- `dbo.Fact_Order_Delivery` (one row per order, 99,441 rows)
- `dbo.vw_Promise_Orders` (analysis view, 95,824 orders)
- `dbo.Daily_Delivery_Pressure` (one row per day, in-transit backlog)

No existing table, view or constraint from Phases 3 to 10 is modified.

---

## 6. Recommendation

1. **Treat the promised date as a commitment, not an estimate.** At the same delivery time, kept promises are rated about 1.25 stars higher.
2. **Add buffer only when the network is under stress.** Use the in-transit backlog as a daily signal; when it is in the top 20% (above about 13.5 days of normal deliveries), extend new promises.
3. **Prioritize the Northeast routes** (AL 20.81%, MA 17.13%, SE 14.97% late) for carrier capacity in storm periods.
4. **Measure the sales side before scaling.** Longer promises may lower conversion. Run the storm rule as an A/B test that tracks both conversion and broken promises.

The full business case, requirements, user stories and rollout test plan are in [`08_Storm_Rule_Launch_Pack.md`](08_Storm_Rule_Launch_Pack.md).

---

## 7. Limitations

- **Observational data.** Matching on route and delivery days removes the most obvious differences, but late orders could still differ in ways the data does not record. The result is strong evidence, not proof.
- **The storm rule was tested on one period** (January to August 2018), with thresholds set on March to December 2017.
- **Conversion impact is unknown.** Olist has no browsing data, so the cost of longer promises in lost sales cannot be measured.
- **Seller state comes from each order's first item.** Orders with several sellers are assigned the first seller's route.
- **Repeat purchase** (3.10% vs 4.13%) is a simple comparison without matching, so it is reported as a signal only.
