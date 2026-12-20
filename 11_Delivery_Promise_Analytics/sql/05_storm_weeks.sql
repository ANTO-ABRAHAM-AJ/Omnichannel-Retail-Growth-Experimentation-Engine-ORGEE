/*
    ============================================================
    ORGEE — Phase 11: Delivery Promise Analytics
    05_storm_weeks.sql
    ============================================================

    BUSINESS QUESTION
    Are broken promises spread evenly, or do they come in "storms"?
    And is there a warning sign the company could see on the day an
    order is placed?

    TECHNIQUES USED
    Date bucketing, window functions (RANK, NTILE, SUM OVER), CTEs,
    a generated daily table from Dim_Date, correlated aggregation.

    THE WARNING SIGN: IN-TRANSIT BACKLOG
    On each day, count parcels that were handed to a carrier in the
    last 60 days and are not yet delivered. Divide by the average
    number of deliveries per day over the previous 28 days. The
    result reads as "days of work waiting in the network". It uses
    only information known by the end of the previous day, so it
    could be used when a customer places an order.
    (The 60-day window stops 1,183 parcels that were shipped but never
    marked delivered from piling up forever.)

    EXPECTED RESULTS
    1. Late % by month: normal months ~3%; Nov 2017 12.26%,
       Feb 2018 14.02%, Mar 2018 18.65%.
    2. Worst 8 of 83 weeks (weeks with 300+ orders) hold 42.4% of all
       broken promises but only 15.6% of orders. Worst week:
       26 Feb 2018 (1,833 orders, 26.0% late).
    3. Customer states: AL 20.8% late, MA 17.1%, SE 15.0%.
    4. Backlog quintiles (orders from 1 Mar 2017): late rate
       4.1%, 4.1%, 4.1%, 8.7%, 12.9%.
    ============================================================
*/

-- ------------------------------------------------------------
-- 1. Broken promises and ratings by month
-- ------------------------------------------------------------
SELECT
    purchase_month,
    COUNT(*)                                                                AS orders,
    CAST(100.0 * AVG(CAST(is_late AS DECIMAL(9,4))) AS DECIMAL(5,2))        AS pct_late,
    CAST(AVG(review_score) AS DECIMAL(4,2))                                 AS avg_review_score
FROM dbo.vw_Promise_Orders
GROUP BY purchase_month
HAVING COUNT(*) > 500
ORDER BY purchase_month;

-- ------------------------------------------------------------
-- 2. Storm weeks: how concentrated are broken promises?
-- ------------------------------------------------------------
WITH Weekly AS (
    SELECT
        purchase_week,
        COUNT(*)        AS orders,
        SUM(is_late)    AS late_orders,
        1.0 * SUM(is_late) / COUNT(*) AS late_rate
    FROM dbo.vw_Promise_Orders
    GROUP BY purchase_week
    HAVING COUNT(*) >= 300
),
Ranked AS (
    SELECT *,
        RANK()   OVER (ORDER BY late_rate DESC) AS storm_rank,
        COUNT(*) OVER ()                         AS weeks_total
    FROM Weekly
)
SELECT
    purchase_week,
    orders,
    late_orders,
    CAST(100.0 * late_rate AS DECIMAL(5,2))  AS pct_late,
    storm_rank
FROM Ranked
WHERE storm_rank <= FLOOR(weeks_total * 0.10)
ORDER BY storm_rank;

WITH Weekly AS (
    SELECT purchase_week, COUNT(*) AS orders, SUM(is_late) AS late_orders,
           1.0 * SUM(is_late) / COUNT(*) AS late_rate
    FROM dbo.vw_Promise_Orders
    GROUP BY purchase_week
    HAVING COUNT(*) >= 300
),
Ranked AS (
    SELECT *, RANK() OVER (ORDER BY late_rate DESC) AS storm_rank,
              COUNT(*) OVER () AS weeks_total
    FROM Weekly
),
Totals AS (
    SELECT COUNT(*) AS all_orders, SUM(is_late) AS all_late FROM dbo.vw_Promise_Orders
)
SELECT
    MAX(r.weeks_total)                                                     AS weeks_with_300_plus_orders,
    COUNT(*)                                                               AS storm_weeks,
    CAST(100.0 * SUM(r.late_orders) / MAX(t.all_late)   AS DECIMAL(5,1))   AS pct_of_all_broken_promises,
    CAST(100.0 * SUM(r.orders)      / MAX(t.all_orders) AS DECIMAL(5,1))   AS pct_of_all_orders
FROM Ranked r
CROSS JOIN Totals t
WHERE r.storm_rank <= FLOOR(r.weeks_total * 0.10);

-- ------------------------------------------------------------
-- 3. Where promises break most (customer state, 300+ orders)
-- ------------------------------------------------------------
SELECT
    customer_state,
    COUNT(*)                                                                AS orders,
    CAST(100.0 * AVG(CAST(is_late AS DECIMAL(9,4))) AS DECIMAL(5,2))        AS pct_late
FROM dbo.vw_Promise_Orders
GROUP BY customer_state
HAVING COUNT(*) >= 300
ORDER BY pct_late DESC;

-- ------------------------------------------------------------
-- 4. The warning sign: daily in-transit backlog
--    Stored as a small table so the Promise Engine can reuse it.
-- ------------------------------------------------------------
IF OBJECT_ID('dbo.Daily_Delivery_Pressure', 'U') IS NOT NULL
    DROP TABLE dbo.Daily_Delivery_Pressure;

;WITH Days AS (
    SELECT full_date AS day_date
    FROM dbo.Dim_Date
    WHERE full_date BETWEEN '2016-10-01' AND '2018-10-31'
),
Parcels AS (
    SELECT
        CAST(order_delivered_carrier_date  AS DATE) AS carrier_date,
        CAST(order_delivered_customer_date AS DATE) AS delivered_date
    FROM dbo.Fact_Order_Delivery
    WHERE order_delivered_carrier_date IS NOT NULL
)
SELECT
    d.day_date,
    (SELECT COUNT(*) FROM Parcels p
      WHERE p.carrier_date BETWEEN DATEADD(DAY, -60, d.day_date) AND DATEADD(DAY, -1, d.day_date)
        AND (p.delivered_date IS NULL OR p.delivered_date >= d.day_date))       AS parcels_in_transit,
    (SELECT COUNT(*) / 28.0 FROM dbo.Fact_Order_Delivery x
      WHERE CAST(x.order_delivered_customer_date AS DATE)
            BETWEEN DATEADD(DAY, -28, d.day_date) AND DATEADD(DAY, -1, d.day_date)) AS avg_daily_deliveries_28d
INTO dbo.Daily_Delivery_Pressure
FROM Days d;
GO

ALTER TABLE dbo.Daily_Delivery_Pressure
    ADD backlog_days AS (CAST(parcels_in_transit / NULLIF(avg_daily_deliveries_28d, 0) AS DECIMAL(9,3)));
GO

-- Late rate by backlog quintile (orders purchased from 1 Mar 2017)
WITH Scored AS (
    SELECT
        o.order_id,
        o.is_late,
        p.backlog_days,
        NTILE(5) OVER (ORDER BY p.backlog_days, o.order_id) AS backlog_quintile
    FROM dbo.vw_Promise_Orders o
    JOIN dbo.Daily_Delivery_Pressure p
      ON p.day_date = o.purchase_date
    WHERE o.purchase_date >= '2017-03-01'
)
SELECT
    backlog_quintile,
    COUNT(*)                                                                AS orders,
    CAST(MIN(backlog_days) AS DECIMAL(6,2))                                 AS backlog_from,
    CAST(MAX(backlog_days) AS DECIMAL(6,2))                                 AS backlog_to,
    CAST(100.0 * AVG(CAST(is_late AS DECIMAL(9,4))) AS DECIMAL(5,2))        AS pct_late
FROM Scored
GROUP BY backlog_quintile
ORDER BY backlog_quintile;
