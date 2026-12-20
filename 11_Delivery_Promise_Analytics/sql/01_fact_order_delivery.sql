/*
    ============================================================
    ORGEE — Phase 11: Delivery Promise Analytics
    01_fact_order_delivery.sql
    ============================================================

    PURPOSE
    The Phase 3 warehouse records what was bought (Fact_Order_Items)
    and how it was reviewed (Fact_Reviews), but not WHEN each order
    was promised and delivered. Those dates exist only in the Olist
    orders file. This script adds one new fact table so the delivery
    promise can be analyzed inside the warehouse.

    ADDITIVE ONLY
    No existing table, view or constraint is changed. The script
    creates dbo.Fact_Order_Delivery and one temporary staging table,
    which it drops at the end.

    GRAIN
    One row per order (order_id), all 99,441 Olist orders.

    SOURCE
    data/processed/Public/olist_orders_dataset.csv (REAL Olist data,
    cleaned in Phase 2). No synthetic data is used in Phase 11.

    DEFINITIONS (all in whole calendar days, DATEDIFF(DAY, ...))
      promise_days     = estimated delivery date − purchase date
      delivery_days    = delivered date − purchase date
      days_vs_promise  = delivered date − estimated delivery date
                         (negative = early, 0 = on the promised day,
                          positive = late)
      is_late          = 1 when days_vs_promise > 0
                         NULL when the order was never delivered
      has_timestamp_anomaly = 1 when the order breaks the Phase 2
                         lifecycle order (purchase → approval → carrier
                         → customer). Same rule as Phase 2; expected
                         1,382 orders. Kept, not deleted (Phase 2 rule).

    EXPECTED RESULTS (checked against the processed CSV in Python)
      rows                          99,441
      delivered with both dates     96,470
      is_late = 1                    6,535   (all delivered orders)
      has_timestamp_anomaly = 1      1,382

    HOW TO RUN
      1. Set @BasePath to your local data\ folder (same as Phase 3).
      2. Run the whole script in SSMS against the ORGEE database.
    ============================================================
*/

SET NOCOUNT ON;
GO

-- ------------------------------------------------------------
-- 1. Temporary staging table (raw text, like Phase 3 staging)
-- ------------------------------------------------------------
IF SCHEMA_ID('staging') IS NULL
    EXEC('CREATE SCHEMA staging');
GO

IF OBJECT_ID('staging.stg_orders_delivery', 'U') IS NOT NULL
    DROP TABLE staging.stg_orders_delivery;

CREATE TABLE staging.stg_orders_delivery (
    order_id                       VARCHAR(32),
    customer_id                    VARCHAR(32),
    order_status                   VARCHAR(20),
    order_purchase_timestamp       VARCHAR(35),
    order_approved_at              VARCHAR(35) NULL,
    order_delivered_carrier_date   VARCHAR(35) NULL,
    order_delivered_customer_date  VARCHAR(35) NULL,
    order_estimated_delivery_date  VARCHAR(35) NULL
);
GO

DECLARE @BasePath VARCHAR(500) =
    'C:\path\to\ORGEE\data\';  -- set this to the full path of your local data\ folder

DECLARE @sql NVARCHAR(MAX) = N'
BULK INSERT staging.stg_orders_delivery
FROM ''' + @BasePath + N'processed\Public\olist_orders_dataset.csv''
WITH (FORMAT = ''CSV'', FIRSTROW = 2, FIELDQUOTE = ''"'', CODEPAGE = ''65001'',
      ROWTERMINATOR = ''0x0d0a'', KEEPNULLS, TABLOCK);';
EXEC sp_executesql @sql;

SELECT 'staging.stg_orders_delivery' AS loaded_table, COUNT(*) AS row_count
FROM staging.stg_orders_delivery;   -- expected 99,441
GO

-- ------------------------------------------------------------
-- 2. Fact table
-- ------------------------------------------------------------
IF OBJECT_ID('dbo.Fact_Order_Delivery', 'U') IS NOT NULL
    DROP TABLE dbo.Fact_Order_Delivery;
GO

CREATE TABLE dbo.Fact_Order_Delivery (
    order_delivery_sk              INT          IDENTITY(1,1) NOT NULL,

    -- degenerate dimension
    order_id                       VARCHAR(32)                NOT NULL,
    order_status                   VARCHAR(20)                NULL,

    -- foreign keys
    customer_sk                    INT                        NULL,
    purchase_date_sk               INT                        NULL,
    estimated_delivery_date_sk     INT                        NULL,
    delivered_date_sk              INT                        NULL,

    -- lifecycle timestamps (kept exactly as in the source)
    order_purchase_timestamp       DATETIME2(0)               NOT NULL,
    order_approved_at              DATETIME2(0)               NULL,
    order_delivered_carrier_date   DATETIME2(0)               NULL,
    order_delivered_customer_date  DATETIME2(0)               NULL,
    order_estimated_delivery_date  DATE                       NULL,

    -- measures
    promise_days                   SMALLINT                   NULL,
    delivery_days                  SMALLINT                   NULL,
    days_vs_promise                SMALLINT                   NULL,
    is_late                        BIT                        NULL,
    has_timestamp_anomaly          BIT                        NOT NULL,

    load_timestamp                 DATETIME2  DEFAULT SYSUTCDATETIME() NOT NULL,

    CONSTRAINT PK_Fact_Order_Delivery PRIMARY KEY CLUSTERED (order_delivery_sk),
    CONSTRAINT UQ_Fact_Order_Delivery_order_id UNIQUE (order_id)
);
GO

-- ------------------------------------------------------------
-- 3. Load
-- ------------------------------------------------------------
;WITH Conv AS (
    SELECT
        order_id,
        customer_id,
        order_status,
        TRY_CONVERT(DATETIME2(0), order_purchase_timestamp, 120)        AS purchase_ts,
        TRY_CONVERT(DATETIME2(0), order_approved_at, 120)               AS approved_ts,
        TRY_CONVERT(DATETIME2(0), order_delivered_carrier_date, 120)    AS carrier_ts,
        TRY_CONVERT(DATETIME2(0), order_delivered_customer_date, 120)   AS delivered_ts,
        CAST(TRY_CONVERT(DATETIME2(0), order_estimated_delivery_date, 120) AS DATE) AS estimated_dt
    FROM staging.stg_orders_delivery
)
INSERT INTO dbo.Fact_Order_Delivery (
    order_id, order_status, customer_sk,
    purchase_date_sk, estimated_delivery_date_sk, delivered_date_sk,
    order_purchase_timestamp, order_approved_at, order_delivered_carrier_date,
    order_delivered_customer_date, order_estimated_delivery_date,
    promise_days, delivery_days, days_vs_promise, is_late, has_timestamp_anomaly
)
SELECT
    c.order_id,
    c.order_status,
    dc.customer_sk,
    CAST(CONVERT(VARCHAR(8), c.purchase_ts, 112) AS INT),
    CAST(CONVERT(VARCHAR(8), c.estimated_dt, 112) AS INT),
    CASE WHEN c.delivered_ts IS NOT NULL
         THEN CAST(CONVERT(VARCHAR(8), c.delivered_ts, 112) AS INT) END,
    c.purchase_ts,
    c.approved_ts,
    c.carrier_ts,
    c.delivered_ts,
    c.estimated_dt,
    DATEDIFF(DAY, CAST(c.purchase_ts AS DATE), c.estimated_dt),
    DATEDIFF(DAY, CAST(c.purchase_ts AS DATE), CAST(c.delivered_ts AS DATE)),
    DATEDIFF(DAY, c.estimated_dt, CAST(c.delivered_ts AS DATE)),
    CASE WHEN c.delivered_ts IS NULL OR c.estimated_dt IS NULL THEN NULL
         WHEN CAST(c.delivered_ts AS DATE) > c.estimated_dt THEN 1
         ELSE 0 END,
    CASE WHEN c.approved_ts  < c.purchase_ts
           OR c.carrier_ts   < c.approved_ts
           OR c.delivered_ts < c.carrier_ts
           OR c.delivered_ts < c.approved_ts
         THEN 1 ELSE 0 END
FROM Conv c
LEFT JOIN dbo.Dim_Customer dc
       ON dc.customer_id = c.customer_id;
GO

CREATE NONCLUSTERED INDEX IX_Fact_Order_Delivery_late
    ON dbo.Fact_Order_Delivery (order_status, is_late)
    INCLUDE (days_vs_promise, delivery_days, promise_days, purchase_date_sk);
GO

-- ------------------------------------------------------------
-- 4. Validation (compare with EXPECTED RESULTS above)
-- ------------------------------------------------------------
SELECT 'rows'                       AS check_name, COUNT(*) AS actual, 99441 AS expected FROM dbo.Fact_Order_Delivery
UNION ALL
SELECT 'unique order_id', COUNT(DISTINCT order_id), 99441 FROM dbo.Fact_Order_Delivery
UNION ALL
SELECT 'missing customer_sk', SUM(CASE WHEN customer_sk IS NULL THEN 1 ELSE 0 END), 0 FROM dbo.Fact_Order_Delivery
UNION ALL
SELECT 'delivered with both dates', COUNT(*), 96470
FROM dbo.Fact_Order_Delivery
WHERE order_status = 'delivered'
  AND order_delivered_customer_date IS NOT NULL
  AND order_estimated_delivery_date IS NOT NULL
UNION ALL
SELECT 'is_late = 1 (all orders)', SUM(CAST(is_late AS INT)), 6535 FROM dbo.Fact_Order_Delivery
UNION ALL
SELECT 'has_timestamp_anomaly = 1', SUM(CAST(has_timestamp_anomaly AS INT)), 1382 FROM dbo.Fact_Order_Delivery
UNION ALL
SELECT 'dates outside Dim_Date', COUNT(*), 0
FROM dbo.Fact_Order_Delivery f
WHERE NOT EXISTS (SELECT 1 FROM dbo.Dim_Date d WHERE d.date_sk = f.purchase_date_sk)
   OR NOT EXISTS (SELECT 1 FROM dbo.Dim_Date d WHERE d.date_sk = f.estimated_delivery_date_sk);
GO

-- ------------------------------------------------------------
-- 5. Remove the temporary staging table
-- ------------------------------------------------------------
DROP TABLE IF EXISTS staging.stg_orders_delivery;
GO
