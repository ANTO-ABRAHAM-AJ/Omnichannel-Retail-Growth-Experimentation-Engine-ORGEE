# ORGEE — Phase 11: Delivery Promise Analytics

## 02 — Analysis View: vw_Promise_Orders

**SQL Script:** `sql/02_vw_promise_orders.sql`

**Business Question:**
Which orders can be analyzed, under one consistent set of rules?

---

## 1. Objective

Every Phase 11 query reads from one view, so all results share the same population and definitions.

---

## 2. Population

Delivered orders (`order_status = 'delivered'`) with a delivered date, a promised date and at least one review.

---

## 3. Columns Added

| Column | Definition |
|---|---|
| `review_score` | Average review score of the order (547 orders have more than one review row) |
| `is_bad_review` | 1 when the review score is 2 or lower |
| `seller_state` | State of the seller of the order's first item (`order_item_id = 1`) |
| `customer_state` | State of the customer |
| `route` | `seller_state > customer_state`, for example `SP>RJ` |
| `purchase_week` | Monday of the purchase week |
| `purchase_month` | First day of the purchase month |

---

## 4. SQL Techniques Used

| Technique | Purpose |
|---|---|
| View with CTEs | One reusable analysis layer |
| `AVG` per order | One review score per order |
| Joins to `Fact_Order_Items`, `Dim_Seller`, `Dim_Customer` | Route and geography |
| Date arithmetic | Week and month buckets |

---

## 5. Results

![View validation](images/02A_vw_promise_orders_validation.png)

| Check | Actual | Expected |
|---|---:|---:|
| Orders in view | 95,824 | 95,824 |
| Late orders | 6,381 | 6,381 |
| Missing route | 0 | 0 |
| Distinct routes | 409 | 409 |

**All checks passed.**

---

## 6. Interpretation

95,824 orders can be analyzed. 6,381 of them (6.66%) broke their delivery promise. Every order has a route, across 409 seller-state to customer-state routes.
