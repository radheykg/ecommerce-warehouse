-- ============================================================
-- Snowflake Streams & Dynamic Tables
-- Demonstrates Change Data Capture (CDC) and auto-refreshing tables.
-- These are advanced Snowflake features for near-real-time pipelines.
-- ============================================================

USE ROLE TRANSFORMER_ROLE;
USE WAREHOUSE TRANSFORMING_WH;
USE DATABASE ECOMMERCE;


-- ============================================================
-- 1. Streams — Track changes (inserts/updates/deletes) on raw tables
-- ============================================================

-- Stream on orders table: captures new rows since last consumed
CREATE OR REPLACE STREAM ECOMMERCE.RAW.ORDERS_STREAM
    ON TABLE ECOMMERCE.RAW.OLIST_ORDERS
    APPEND_ONLY = TRUE    -- only track inserts (not updates/deletes)
    COMMENT = 'CDC stream tracking new orders for incremental processing';

-- Stream on order items: captures new line items
CREATE OR REPLACE STREAM ECOMMERCE.RAW.ORDER_ITEMS_STREAM
    ON TABLE ECOMMERCE.RAW.OLIST_ORDER_ITEMS
    APPEND_ONLY = TRUE
    COMMENT = 'CDC stream tracking new order items';

-- Stream on reviews: captures new customer reviews
CREATE OR REPLACE STREAM ECOMMERCE.RAW.REVIEWS_STREAM
    ON TABLE ECOMMERCE.RAW.OLIST_ORDER_REVIEWS
    APPEND_ONLY = TRUE
    COMMENT = 'CDC stream tracking new reviews';


-- Check stream status (shows if there are unconsumed changes):
-- SELECT SYSTEM$STREAM_HAS_DATA('ECOMMERCE.RAW.ORDERS_STREAM');


-- ============================================================
-- 2. Dynamic Tables — Auto-refreshing materialized views
-- These automatically recompute when their upstream data changes.
-- Think of them as "self-updating dbt models" native to Snowflake.
-- ============================================================

-- Dynamic Table: Real-time order summary per customer
-- Refreshes every 10 minutes when upstream data changes
CREATE OR REPLACE DYNAMIC TABLE ECOMMERCE.MART.DT_CUSTOMER_ORDERS_LIVE
    TARGET_LAG = '10 minutes'
    WAREHOUSE = TRANSFORMING_WH
    COMMENT = 'Near-real-time customer order summary, auto-refreshes from raw data'
AS
    SELECT
        c.customer_unique_id,
        c.customer_city,
        c.customer_state,
        COUNT(DISTINCT o.order_id) AS total_orders,
        SUM(oi.price + oi.freight_value) AS total_revenue,
        MAX(o.order_purchase_timestamp) AS last_order_date,
        AVG(r.review_score) AS avg_review_score
    FROM ECOMMERCE.RAW.OLIST_CUSTOMERS c
    INNER JOIN ECOMMERCE.RAW.OLIST_ORDERS o ON c.customer_id = o.customer_id
    INNER JOIN ECOMMERCE.RAW.OLIST_ORDER_ITEMS oi ON o.order_id = oi.order_id
    LEFT JOIN ECOMMERCE.RAW.OLIST_ORDER_REVIEWS r ON o.order_id = r.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY 1, 2, 3;


-- Dynamic Table: Real-time seller SLA monitoring
CREATE OR REPLACE DYNAMIC TABLE ECOMMERCE.MART.DT_SELLER_SLA_LIVE
    TARGET_LAG = '10 minutes'
    WAREHOUSE = TRANSFORMING_WH
    COMMENT = 'Near-real-time seller shipping SLA compliance'
AS
    SELECT
        oi.seller_id,
        s.seller_city,
        s.seller_state,
        COUNT(*) AS total_shipments,
        SUM(CASE
            WHEN o.order_delivered_carrier_date <= oi.shipping_limit_date THEN 1
            ELSE 0
        END) AS on_time_shipments,
        ROUND(
            SUM(CASE WHEN o.order_delivered_carrier_date <= oi.shipping_limit_date THEN 1 ELSE 0 END)
            * 100.0 / NULLIF(COUNT(*), 0), 2
        ) AS on_time_pct,
        AVG(r.review_score) AS avg_review_score
    FROM ECOMMERCE.RAW.OLIST_ORDER_ITEMS oi
    INNER JOIN ECOMMERCE.RAW.OLIST_ORDERS o ON oi.order_id = o.order_id
    INNER JOIN ECOMMERCE.RAW.OLIST_SELLERS s ON oi.seller_id = s.seller_id
    LEFT JOIN ECOMMERCE.RAW.OLIST_ORDER_REVIEWS r ON o.order_id = r.order_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_carrier_date IS NOT NULL
    GROUP BY 1, 2, 3;


-- ============================================================
-- 3. Task triggered by Stream (event-driven pipeline)
-- Only runs when the stream has new data — no wasted compute
-- ============================================================

CREATE OR REPLACE TASK ECOMMERCE.PUBLIC.TASK_PROCESS_NEW_ORDERS
    WAREHOUSE = TRANSFORMING_WH
    SCHEDULE = '5 MINUTE'
    WHEN SYSTEM$STREAM_HAS_DATA('ECOMMERCE.RAW.ORDERS_STREAM')
    COMMENT = 'Process new orders from stream — only runs when new data arrives'
AS
    -- In practice, this would merge new records into staging tables
    -- or trigger downstream incremental dbt models
    INSERT INTO ECOMMERCE.STAGING.STG_ORDERS
    SELECT
        order_id,
        customer_id,
        order_status,
        order_purchase_timestamp::TIMESTAMP_NTZ,
        order_approved_at::TIMESTAMP_NTZ,
        order_delivered_carrier_date::TIMESTAMP_NTZ,
        order_delivered_customer_date::TIMESTAMP_NTZ,
        order_estimated_delivery_date::DATE
    FROM ECOMMERCE.RAW.ORDERS_STREAM;


-- ============================================================
-- Useful Monitoring Queries
-- ============================================================

-- Check dynamic table refresh history:
SELECT *
FROM TABLE(INFORMATION_SCHEMA.DYNAMIC_TABLE_REFRESH_HISTORY())
ORDER BY REFRESH_START_TIME DESC
LIMIT 20;

-- Check stream contents (unconsumed changes):
SELECT * FROM ECOMMERCE.RAW.ORDERS_STREAM LIMIT 10;

-- Monitor all tasks:
SHOW TASKS IN SCHEMA ECOMMERCE.PUBLIC;
