# ORGEE — Phase 11: Delivery Promise Analytics

## 03 — The Promise Cliff

**SQL Script:** `sql/03_promise_cliff.sql`

**Business Question:**
How do customers rate an order depending on whether it arrived before, on, or after the promised date?

---

## 1. Objective

Measure the review score and the share of bad reviews (1 or 2 stars) for orders that kept and broke their delivery promise, and day by day around the promised date.

---

## 2. Data Source

**View:** `dbo.vw_Promise_Orders` (95,824 delivered and reviewed orders)

---

## 3. SQL Techniques Used

| Technique | Purpose |
|---|---|
| Aggregation + `CASE` | On time vs late comparison |
| `SUM(...) OVER ()` | Share of all orders |
| `PERCENTILE_CONT` | Median days before or after the promise |
| `GROUP BY days_vs_promise` | The day-by-day cliff |

---

## 4. Results

### 4.1 On time vs late

![On time vs late](images/03A_on_time_vs_late.png)

| Promise | Orders | Share | Avg review | Bad reviews |
|---|---:|---:|---:|---:|
| On time or early | 89,443 | 93.34% | 4.29★ | 9.23% |
| Late | 6,381 | 6.66% | 2.27★ | 62.36% |

### 4.2 How padded the promises are

![Promise padding](images/03B_promise_padding.png)

| Arrived early | Median days vs promise | Avg promise | Avg delivery |
|---:|---:|---:|---:|
| 92.01% | −12 | 24.37 days | 12.46 days |

### 4.3 The cliff

![Promise cliff](images/03C_promise_cliff.png)

| Days vs promise | Orders | Avg review | Bad reviews |
|---:|---:|---:|---:|
| −3 | 1,715 | 4.12★ | 10.96% |
| −1 | 1,450 | 4.16★ | 11.03% |
| **0 (on the day)** | 1,280 | **4.04★** | 12.27% |
| **+1** | 820 | **3.73★** | 19.76% |
| +2 | 536 | 3.18★ | 34.33% |
| +3 | 496 | 2.68★ | 50.40% |
| +6 | 407 | 1.81★ | 76.66% |

---

## 5. Interpretation

- Before the promised date, ratings are flat: an order arriving 7 days early (4.26★) is rated almost the same as one arriving 1 day early (4.16★).
- After the promised date, ratings collapse. One day late adds 7.5 points of bad reviews; three days late, half of all reviews are bad.
- Olist promises about twice the actual delivery time (24.37 vs 12.46 days on average), and 92% of orders arrive early. The promise is padded, yet 6.66% of orders still break it.

The shape matters: if customers simply disliked waiting, ratings would fall smoothly with delivery time. Instead they **break at the promised date**.

---

## 6. Business Implication

The promised date is the line customers judge by. Arriving earlier than promised earns little extra credit; arriving later is punished hard. The next question (file 04) is whether this is the promise itself or just the longer wait of late orders.
