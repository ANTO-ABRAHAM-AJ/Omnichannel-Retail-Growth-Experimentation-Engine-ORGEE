/*
    ============================================================
    ORGEE — Phase 11: Delivery Promise Analytics
    06_cost_of_broken_promises.sql
    ============================================================

    BUSINESS QUESTION
    What did broken promises cost, in bad reviews and in customers
    coming back?

    METHOD
    1. Extra bad reviews = late orders × the matched difference in
       bad-review rate (route + exact delivery days, from 04).
    2. Repeat purchase: for each customer's FIRST order (placed before
       1 Mar 2018, so there is time to come back), was it late, and
       did the customer ever order again?
       This part is descriptive only (no matching), so it is reported
       as a signal, not a measured effect.

    TECHNIQUES USED
    CTEs, ROW_NUMBER, COUNT OVER (PARTITION BY), conditional
    aggregation, a reused matched-comparison block.

    EXPECTED RESULTS
    1. 6,381 late orders × 36.88 pp ≈ 2,353 extra bad reviews.
    2. Came back for another order: first order on time 4.13%
       (51,468 customers) vs late 3.10% (3,580 customers).
    ============================================================
*/

-- ------------------------------------------------------------
-- 1. Extra bad reviews caused by broken promises
-- ------------------------------------------------------------
WITH Groups AS (
    SELECT
        route, delivery_days,
        SUM(CASE WHEN is_late = 1 THEN 1 ELSE 0 END)                            AS late_n,
        SUM(CASE WHEN is_late = 0 THEN 1 ELSE 0 END)                            AS ontime_n,
        AVG(CASE WHEN is_late = 1 THEN CAST(is_bad_review AS DECIMAL(9,4)) END) AS late_bad,
        AVG(CASE WHEN is_late = 0 THEN CAST(is_bad_review AS DECIMAL(9,4)) END) AS ontime_bad
    FROM dbo.vw_Promise_Orders
    GROUP BY route, delivery_days
),
Effect AS (
    SELECT SUM((late_bad - ontime_bad) * late_n) / SUM(late_n) AS extra_bad_rate
    FROM Groups
    WHERE late_n > 0 AND ontime_n > 0
),
Late AS (
    SELECT SUM(is_late) AS late_orders FROM dbo.vw_Promise_Orders
)
SELECT
    l.late_orders,
    CAST(100.0 * e.extra_bad_rate AS DECIMAL(5,2))     AS extra_bad_review_pct_points,
    CAST(ROUND(l.late_orders * e.extra_bad_rate, 0) AS INT) AS extra_bad_reviews
FROM Late l
CROSS JOIN Effect e;

-- ------------------------------------------------------------
-- 2. Do customers come back after a broken promise?
-- ------------------------------------------------------------
WITH AllOrders AS (
    SELECT
        f.order_id,
        dc.customer_unique_id,
        f.order_purchase_timestamp,
        ROW_NUMBER() OVER (PARTITION BY dc.customer_unique_id
                           ORDER BY f.order_purchase_timestamp, f.order_id) AS order_number,
        COUNT(*)     OVER (PARTITION BY dc.customer_unique_id)              AS orders_by_customer
    FROM dbo.Fact_Order_Delivery f
    JOIN dbo.Dim_Customer dc
      ON dc.customer_sk = f.customer_sk
)
SELECT
    CASE WHEN v.is_late = 1 THEN 'First order late' ELSE 'First order on time' END AS first_order,
    COUNT(*)                                                                      AS customers,
    CAST(100.0 * AVG(CASE WHEN a.orders_by_customer > 1 THEN 1.0 ELSE 0.0 END) AS DECIMAL(5,2)) AS pct_came_back
FROM AllOrders a
JOIN dbo.vw_Promise_Orders v
  ON v.order_id = a.order_id
WHERE a.order_number = 1
  AND a.order_purchase_timestamp < '2018-03-01'
GROUP BY CASE WHEN v.is_late = 1 THEN 'First order late' ELSE 'First order on time' END;
