# ORGEE — Phase 11: Delivery Promise Analytics

## 01 — Fact_Order_Delivery

**SQL Script:** `sql/01_fact_order_delivery.sql`

**Business Question:**
Where are each order's promised and actual delivery dates, so the delivery promise can be analyzed inside the warehouse?

---

## 1. Objective

The Phase 3 warehouse records what was bought (`Fact_Order_Items`) and how it was reviewed (`Fact_Reviews`), but not when each order was promised and delivered. Those dates exist only in the Olist orders file.

This script adds **one new fact table**, `dbo.Fact_Order_Delivery`, with one row per order. It is additive: no existing table is changed.

---

## 2. Data Source

**Source file:** `data/processed/Public/olist_orders_dataset.csv` (real Olist data, cleaned in Phase 2)

**Linked dimensions:** `dbo.Dim_Customer`, `dbo.Dim_Date`

The script loads the file into a temporary staging table, builds the fact table, validates it and drops the staging table.

---

## 3. Measures Created

| Column | Definition |
|---|---|
| `promise_days` | Promised date − purchase date (calendar days) |
| `delivery_days` | Delivered date − purchase date |
| `days_vs_promise` | Delivered date − promised date (negative = early, 0 = on the day, positive = late) |
| `is_late` | 1 when delivered after the promised date; NULL if never delivered |
| `has_timestamp_anomaly` | 1 when the order breaks the purchase → approval → carrier → customer order (Phase 2 rule) |

All differences use `DATEDIFF(DAY, …)` on dates, so an order delivered at any time on the promised day counts as on time.

---

## 4. SQL Techniques Used

| Technique | Purpose |
|---|---|
| Dynamic SQL + `BULK INSERT` | Loads the CSV from one `@BasePath` setting |
| `TRY_CONVERT` | Converts text timestamps safely |
| `DATEDIFF`, `CASE` | Builds the promise measures and flags |
| Unique constraint + index | Enforces one row per order; speeds up the late/on-time filters |
| Validation query | Compares every count with the value expected from Python |

---

## 5. Results

| Check | Actual | Expected |
|---|---:|---:|
| Staging rows loaded | 99,441 | 99,441 |
| Unique order_id | 99,441 | 99,441 |
| Missing customer_sk | 0 | 0 |
| Delivered with both dates | 96,470 | 96,470 |
| is_late = 1 (all orders) | 6,535 | 6,535 |
| has_timestamp_anomaly = 1 | 1,382 | 1,382 |
| Dates outside Dim_Date | 0 | 0 |

**All checks passed.**

---

## 6. Interpretation

- Every Olist order has exactly one row and links to a customer.
- The 1,382 timestamp anomalies found in Phase 2 are reproduced exactly with the same rule. They are **kept and flagged**, not deleted, following the Phase 2 data contract.
- 6,535 orders arrived after their promised date (6,534 of them with status `delivered`).

---

## 7. Business Implication

The warehouse can now answer delivery-promise questions directly, using the same customer and date dimensions as every other ORGEE phase.
