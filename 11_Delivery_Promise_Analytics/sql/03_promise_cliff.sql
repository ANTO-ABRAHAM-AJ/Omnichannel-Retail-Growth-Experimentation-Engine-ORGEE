/*
    ============================================================
    ORGEE — Phase 11: Delivery Promise Analytics
    03_promise_cliff.sql
    ============================================================

    BUSINESS QUESTION
    How do customers rate an order depending on whether it arrived
    before, on, or after the date they were promised?

    TECHNIQUES USED
    Aggregation, CASE, window function (PERCENTILE_CONT), view reuse.

    EXPECTED RESULTS (95,824 orders)
      on time  89,443 orders · 4.29★ · 9.23% bad reviews
      late      6,381 orders · 2.27★ · 62.36% bad reviews
      arrived early 92.01%; median days vs promise −12;
      average promise 24.37 days vs average delivery 12.46 days
      Cliff: −1 day 4.16★ (11.03% bad) · on the day 4.04★ (12.27%)
             +1 day 3.73★ (19.76%) · +3 days 2.68★ (50.40%)
             +6 days 1.81★ (76.66%)
    ============================================================
*/

-- ------------------------------------------------------------
-- 1. On time vs late
-- ------------------------------------------------------------
SELECT
    CASE WHEN is_late = 1 THEN 'Late' ELSE 'On time or early' END     AS promise_kept,
    COUNT(*)                                                          AS orders,
    CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,2))    AS pct_of_orders,
    CAST(AVG(review_score) AS DECIMAL(4,2))                           AS avg_review_score,
    CAST(100.0 * AVG(CAST(is_bad_review AS DECIMAL(9,4))) AS DECIMAL(5,2)) AS pct_bad_reviews
FROM dbo.vw_Promise_Orders
GROUP BY CASE WHEN is_late = 1 THEN 'Late' ELSE 'On time or early' END
ORDER BY promise_kept DESC;

-- ------------------------------------------------------------
-- 2. How padded are the promises?
-- ------------------------------------------------------------
SELECT DISTINCT
    CAST(100.0 * SUM(CASE WHEN days_vs_promise < 0 THEN 1 ELSE 0 END) OVER ()
         / COUNT(*) OVER () AS DECIMAL(5,2))                          AS pct_arrived_early,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY days_vs_promise) OVER () AS median_days_vs_promise,
    CAST(AVG(CAST(promise_days  AS DECIMAL(9,2))) OVER () AS DECIMAL(5,2)) AS avg_promise_days,
    CAST(AVG(CAST(delivery_days AS DECIMAL(9,2))) OVER () AS DECIMAL(5,2)) AS avg_delivery_days
FROM dbo.vw_Promise_Orders;

-- ------------------------------------------------------------
-- 3. The cliff: rating by days before / after the promise
-- ------------------------------------------------------------
SELECT
    days_vs_promise,
    CASE WHEN days_vs_promise < 0 THEN 'Early'
         WHEN days_vs_promise = 0 THEN 'On the promised day'
         ELSE 'Late' END                                              AS position,
    COUNT(*)                                                          AS orders,
    CAST(AVG(review_score) AS DECIMAL(4,2))                           AS avg_review_score,
    CAST(100.0 * AVG(CAST(is_bad_review AS DECIMAL(9,4))) AS DECIMAL(5,2)) AS pct_bad_reviews
FROM dbo.vw_Promise_Orders
WHERE days_vs_promise BETWEEN -7 AND 7
GROUP BY days_vs_promise
ORDER BY days_vs_promise;
