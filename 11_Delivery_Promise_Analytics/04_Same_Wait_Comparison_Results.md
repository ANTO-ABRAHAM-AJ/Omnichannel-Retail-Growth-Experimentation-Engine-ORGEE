# ORGEE — Phase 11: Delivery Promise Analytics

## 04 — Same Wait, Different Promise

**SQL Script:** `sql/04_same_wait_comparison.sql`

**Business Question:**
Is the low rating caused by the long wait, or by the broken promise?

---

## 1. Objective

Late orders usually take longer, so their low ratings could simply reflect the wait. This analysis compares orders that **waited the same number of days**, where one group arrived on time and the other late.

---

## 2. Why this works (a natural experiment)

ORGEE's A/B test (Phase 8) was too small to answer causal questions. Here the promised date does the job of a test: two customers can wait the same 20 days, one promised 25 and the other 15. If their ratings differ, the promise is the reason.

To make the comparison stricter, step 2 matches orders on **both the route** (seller state to customer state) **and the exact number of delivery days**, then averages the late-minus-on-time differences, weighted by late orders.

---

## 3. SQL Techniques Used

| Technique | Purpose |
|---|---|
| `CASE` banding | Groups orders by delivery time |
| Conditional aggregation | On-time and late results side by side |
| CTEs + weighted average | Matched comparison across 665 route × day groups |
| Filter on `has_timestamp_anomaly` | Robustness check |

---

## 4. Results

### 4.1 Same delivery time, on time vs late

![Same wait bands](images/04A_same_wait_bands.png)

| Delivery days | On-time orders | On time | Late orders | Late |
|---|---:|---|---:|---|
| 10–14 | 24,211 | 4.28★ · 9.16% bad | 250 | 3.21★ · 35.20% bad |
| 15–19 | 12,421 | 4.17★ · 10.91% bad | 347 | 2.90★ · 43.80% bad |
| 20–24 | 5,889 | 4.05★ · 12.77% bad | 846 | 2.91★ · 43.03% bad |
| 25–29 | 2,178 | 3.88★ · 15.34% bad | 1,211 | 2.43★ · 57.97% bad |
| 30–34 | 725 | 3.79★ · 18.48% bad | 1,061 | 2.05★ · 68.61% bad |

### 4.2 Matched on route and exact delivery days

![Matched comparison](images/04B_matched_comparison.png)

| Matched groups | Late orders matched | Stars lost when late | Extra bad reviews |
|---:|---:|---:|---:|
| 665 | 4,429 | **−1.25** | **+36.88 points** |

### 4.3 Robustness: without timestamp-anomaly orders (20–24 days)

![Without anomalies](images/04C_without_anomalies.png)

| Promise | Orders | Avg review |
|---|---:|---:|
| On time or early | 5,857 | 4.05★ |
| Late | 843 | 2.91★ |

---

## 5. Interpretation

- In **every** delivery-time band, late orders are rated more than a full star lower than on-time orders that waited just as long.
- Waiting longer does lower ratings a little among on-time orders (4.28★ at 10–14 days to 3.79★ at 30–34 days), but that is small next to the drop from breaking the promise.
- After matching on route and exact delivery time, a broken promise is still rated **1.25 stars** lower and has **36.88 points** more bad reviews.
- Removing the 1,382 timestamp-anomaly orders changes nothing.

---

## 6. Business Implication

Customers judge the **promise**, not the wait. A delivery that takes 20 days and arrives on time keeps the customer happy; the same 20 days after a 15-day promise does not.

**Limitation:** this is observational data. Matching removes the most obvious differences, but late orders could still differ in ways the data does not record. The result is strong evidence, not proof.
