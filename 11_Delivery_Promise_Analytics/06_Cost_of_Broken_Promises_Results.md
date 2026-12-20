# ORGEE — Phase 11: Delivery Promise Analytics

## 06 — The Cost of Broken Promises

**SQL Script:** `sql/06_cost_of_broken_promises.sql`

**Business Question:**
What did broken promises cost, in bad reviews and in customers coming back?

---

## 1. Objective

Translate the matched effect from file 04 into a total, and check whether customers whose first order was late came back less often.

---

## 2. Method

1. **Extra bad reviews** = late orders × the matched increase in the bad-review rate (route + exact delivery days, from file 04).
2. **Coming back:** for each customer's first order placed before 1 March 2018 (so there is time to return), was it late, and did the customer ever order again? This comparison is **not matched**, so it is a signal, not a measured effect.

---

## 3. SQL Techniques Used

| Technique | Purpose |
|---|---|
| Reused matched-comparison CTE | Same effect size as file 04 |
| `ROW_NUMBER() OVER (PARTITION BY customer_unique_id)` | Each customer's first order |
| `COUNT(*) OVER (PARTITION BY ...)` | Did the customer order again? |
| Conditional aggregation | Return rate by first-order outcome |

---

## 4. Results

### 4.1 Extra bad reviews

![Extra bad reviews](images/06A_extra_bad_reviews.png)

| Late orders | Extra bad-review points | Extra bad reviews |
|---:|---:|---:|
| 6,381 | 36.88 | **2,353** |

### 4.2 Do customers come back?

![Repeat purchase](images/06B_repeat_purchase.png)

| First order | Customers | Came back for another order |
|---|---:|---:|
| On time | 51,468 | 4.13% |
| Late | 3,580 | 3.10% |

---

## 5. Interpretation

- Broken promises caused about **2,353 extra 1–2 star reviews**, reviews that every future shopper on the marketplace can read.
- Customers whose first order broke its promise came back **about a quarter less often** (3.10% vs 4.13%). Repeat buying is already rare on Olist (Phase 5), so every lost returner matters. Because this comparison is not matched, treat it as a warning signal.

---

## 6. Business Implication

A broken promise damages the marketplace twice: once in public ratings that influence new buyers, and again in the customer's willingness to return.
