/*
    ============================================================
    ORGEE — Phase 11: Delivery Promise Analytics
    04_same_wait_comparison.sql
    ============================================================

    BUSINESS QUESTION
    Is the low rating caused by the long wait, or by the broken
    promise? Compare orders that waited the SAME number of days,
    where one group got its order on time and the other late.

    WHY THIS MATTERS
    ORGEE's own A/B test (Phase 8) was too small to answer causal
    questions. Here the promise date acts as a natural experiment:
    two customers can wait the same 20 days, but one was promised 25
    and the other 15. If ratings differ, it is the promise, not the
    wait. This is strong evidence, not proof: late orders can still
    differ in other ways, so step 2 also holds route and day fixed.

    TECHNIQUES USED
    CASE banding, conditional aggregation, CTEs, weighted average of
    within-group differences (a matched comparison).

    EXPECTED RESULTS
    1. Delivery-time bands (on time vs late):
         10–14 days  4.28★ vs 3.21★   bad 9.16% vs 35.20%
         15–19 days  4.17★ vs 2.90★   bad 10.91% vs 43.80%
         20–24 days  4.05★ vs 2.91★   bad 12.77% vs 43.03%
         25–29 days  3.88★ vs 2.43★   bad 15.34% vs 57.97%
         30–34 days  3.79★ vs 2.05★   bad 18.48% vs 68.61%
    2. Matched on route + exact delivery days: late costs −1.25★ and
       +36.88 percentage points of bad reviews (4,429 late orders in
       665 matched groups).
    3. Without the 1,382 timestamp-anomaly orders, the 20–24 day band
       is unchanged: 4.05★ vs 2.91★.
    ============================================================
*/

-- ------------------------------------------------------------
-- 1. Same wait, different promise (5-day bands)
-- ------------------------------------------------------------
WITH Banded AS (
    SELECT *,
        CASE WHEN delivery_days BETWEEN 10 AND 14 THEN '10-14'
             WHEN delivery_days BETWEEN 15 AND 19 THEN '15-19'
             WHEN delivery_days BETWEEN 20 AND 24 THEN '20-24'
             WHEN delivery_days BETWEEN 25 AND 29 THEN '25-29'
             WHEN delivery_days BETWEEN 30 AND 34 THEN '30-34' END AS delivery_band
    FROM dbo.vw_Promise_Orders
)
SELECT
    delivery_band,
    SUM(CASE WHEN is_late = 0 THEN 1 ELSE 0 END)                                   AS on_time_orders,
    CAST(AVG(CASE WHEN is_late = 0 THEN review_score END) AS DECIMAL(4,2))         AS on_time_score,
    CAST(100.0 * AVG(CASE WHEN is_late = 0 THEN CAST(is_bad_review AS DECIMAL(9,4)) END) AS DECIMAL(5,2)) AS on_time_pct_bad,
    SUM(CASE WHEN is_late = 1 THEN 1 ELSE 0 END)                                   AS late_orders,
    CAST(AVG(CASE WHEN is_late = 1 THEN review_score END) AS DECIMAL(4,2))         AS late_score,
    CAST(100.0 * AVG(CASE WHEN is_late = 1 THEN CAST(is_bad_review AS DECIMAL(9,4)) END) AS DECIMAL(5,2)) AS late_pct_bad
FROM Banded
WHERE delivery_band IS NOT NULL
GROUP BY delivery_band
ORDER BY delivery_band;

-- ------------------------------------------------------------
-- 2. Matched comparison: same route AND same exact delivery days
--    For every (route, delivery_days) group that has both on-time
--    and late orders, take late − on time, then average the
--    differences weighted by the number of late orders.
-- ------------------------------------------------------------
WITH Groups AS (
    SELECT
        route,
        delivery_days,
        SUM(CASE WHEN is_late = 1 THEN 1 ELSE 0 END)                         AS late_n,
        SUM(CASE WHEN is_late = 0 THEN 1 ELSE 0 END)                         AS ontime_n,
        AVG(CASE WHEN is_late = 1 THEN review_score END)                     AS late_score,
        AVG(CASE WHEN is_late = 0 THEN review_score END)                     AS ontime_score,
        AVG(CASE WHEN is_late = 1 THEN CAST(is_bad_review AS DECIMAL(9,4)) END) AS late_bad,
        AVG(CASE WHEN is_late = 0 THEN CAST(is_bad_review AS DECIMAL(9,4)) END) AS ontime_bad
    FROM dbo.vw_Promise_Orders
    GROUP BY route, delivery_days
),
Matched AS (
    SELECT * FROM Groups WHERE late_n > 0 AND ontime_n > 0
)
SELECT
    COUNT(*)                                                                   AS matched_groups,
    SUM(late_n)                                                                AS late_orders_matched,
    CAST(SUM((late_score - ontime_score) * late_n) / SUM(late_n) AS DECIMAL(5,2)) AS stars_lost_when_late,
    CAST(100.0 * SUM((late_bad - ontime_bad) * late_n) / SUM(late_n) AS DECIMAL(5,2)) AS extra_bad_review_pct_points
FROM Matched;

-- ------------------------------------------------------------
-- 3. Robustness: remove the Phase 2 timestamp-anomaly orders
-- ------------------------------------------------------------
SELECT
    CASE WHEN is_late = 1 THEN 'Late' ELSE 'On time or early' END              AS promise_kept,
    COUNT(*)                                                                   AS orders,
    CAST(AVG(review_score) AS DECIMAL(4,2))                                    AS avg_review_score
FROM dbo.vw_Promise_Orders
WHERE delivery_days BETWEEN 20 AND 24
  AND has_timestamp_anomaly = 0
GROUP BY CASE WHEN is_late = 1 THEN 'Late' ELSE 'On time or early' END;
