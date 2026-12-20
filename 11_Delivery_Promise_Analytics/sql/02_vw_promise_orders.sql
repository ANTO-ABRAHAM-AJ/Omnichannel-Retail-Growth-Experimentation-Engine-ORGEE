/*
    ============================================================
    ORGEE — Phase 11: Delivery Promise Analytics
    02_vw_promise_orders.sql
    ============================================================

    PURPOSE
    One analysis-ready view used by every Phase 11 query, so all
    results come from the same population and the same rules.

    POPULATION
    Delivered orders (order_status = 'delivered') with a delivered
    date, a promised date and at least one review.
    Expected: 95,824 orders.

    COLUMNS ADDED
      review_score   AVG review score of the order (547 orders in the
                     public data have more than one review row)
      is_bad_review  1 when review_score <= 2
      seller_state   state of the seller of the order's first item
                     (order_item_id = 1)
      customer_state state of the customer
      route          seller_state + '>' + customer_state, e.g. 'SP>RJ'
      purchase_week  Monday of the purchase week
      purchase_month first day of the purchase month

    Run after 01_fact_order_delivery.sql.
    ============================================================
*/

IF OBJECT_ID('dbo.vw_Promise_Orders', 'V') IS NOT NULL
    DROP VIEW dbo.vw_Promise_Orders;
GO

CREATE VIEW dbo.vw_Promise_Orders
AS
WITH OrderReview AS (
    SELECT
        order_id,
        AVG(CAST(review_score AS DECIMAL(4,2))) AS review_score
    FROM dbo.Fact_Reviews
    WHERE review_score IS NOT NULL
    GROUP BY order_id
),
FirstItemSeller AS (
    SELECT
        oi.order_id,
        ds.seller_state
    FROM dbo.Fact_Order_Items oi
    JOIN dbo.Dim_Seller ds
      ON ds.seller_sk = oi.seller_sk
    WHERE oi.order_item_id = 1
)
SELECT
    f.order_id,
    f.customer_sk,
    dc.customer_unique_id,
    f.order_purchase_timestamp,
    CAST(f.order_purchase_timestamp AS DATE)                         AS purchase_date,
    DATEADD(DAY,
            -(DATEDIFF(DAY, '19000101', CAST(f.order_purchase_timestamp AS DATE)) % 7),
            CAST(f.order_purchase_timestamp AS DATE))                AS purchase_week,   -- Monday
    DATEFROMPARTS(YEAR(f.order_purchase_timestamp),
                  MONTH(f.order_purchase_timestamp), 1)              AS purchase_month,
    f.order_delivered_carrier_date,
    f.order_delivered_customer_date,
    f.order_estimated_delivery_date,
    f.promise_days,
    f.delivery_days,
    f.days_vs_promise,
    CAST(f.is_late AS INT)                                           AS is_late,
    CAST(f.has_timestamp_anomaly AS INT)                             AS has_timestamp_anomaly,
    r.review_score,
    CASE WHEN r.review_score <= 2 THEN 1 ELSE 0 END                  AS is_bad_review,
    s.seller_state,
    dc.customer_state,
    s.seller_state + '>' + dc.customer_state                         AS route
FROM dbo.Fact_Order_Delivery f
JOIN OrderReview r
  ON r.order_id = f.order_id
LEFT JOIN FirstItemSeller s
  ON s.order_id = f.order_id
LEFT JOIN dbo.Dim_Customer dc
  ON dc.customer_sk = f.customer_sk
WHERE f.order_status = 'delivered'
  AND f.order_delivered_customer_date IS NOT NULL
  AND f.order_estimated_delivery_date IS NOT NULL;
GO

-- ------------------------------------------------------------
-- Validation
-- ------------------------------------------------------------
SELECT 'orders in view'      AS check_name, COUNT(*) AS actual, 95824 AS expected FROM dbo.vw_Promise_Orders
UNION ALL
SELECT 'late orders',         SUM(is_late), 6381 FROM dbo.vw_Promise_Orders
UNION ALL
SELECT 'missing route',       SUM(CASE WHEN route IS NULL THEN 1 ELSE 0 END), 0 FROM dbo.vw_Promise_Orders
UNION ALL
SELECT 'distinct routes',     COUNT(DISTINCT route), 409 FROM dbo.vw_Promise_Orders;
GO
