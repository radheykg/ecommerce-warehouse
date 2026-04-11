-- ============================================================
-- Stored Procedure: Data Quality Health Check
-- Returns a JSON report summarizing data quality across all layers.
-- Can be called manually or scheduled via a Task.
-- ============================================================

USE ROLE TRANSFORMER_ROLE;
USE WAREHOUSE TRANSFORMING_WH;
USE DATABASE ECOMMERCE;

CREATE OR REPLACE PROCEDURE ECOMMERCE.PUBLIC.SP_DATA_QUALITY_REPORT()
    RETURNS VARIANT
    LANGUAGE SQL
    EXECUTE AS CALLER
    COMMENT = 'Runs data quality checks across staging and mart layers. Returns a JSON summary.'
AS
BEGIN
    -- 1. Row counts per layer
    LET raw_orders INT := (SELECT COUNT(*) FROM ECOMMERCE.RAW.OLIST_ORDERS);
    LET stg_orders INT := (SELECT COUNT(*) FROM ECOMMERCE.STAGING.STG_ORDERS);
    LET mart_fact_orders INT := (SELECT COUNT(*) FROM ECOMMERCE.MART.FACT_ORDERS);

    -- 2. Null checks on critical columns
    LET null_order_ids INT := (
        SELECT COUNT(*) FROM ECOMMERCE.STAGING.STG_ORDERS WHERE order_id IS NULL
    );
    LET null_customer_ids INT := (
        SELECT COUNT(*) FROM ECOMMERCE.STAGING.STG_CUSTOMERS WHERE customer_id IS NULL
    );

    -- 3. Orphan checks
    LET orphan_order_items INT := (
        SELECT COUNT(*)
        FROM ECOMMERCE.STAGING.STG_ORDER_ITEMS oi
        LEFT JOIN ECOMMERCE.STAGING.STG_ORDERS o ON oi.order_id = o.order_id
        WHERE o.order_id IS NULL
    );
    LET orphan_payments INT := (
        SELECT COUNT(*)
        FROM ECOMMERCE.STAGING.STG_PAYMENTS p
        LEFT JOIN ECOMMERCE.STAGING.STG_ORDERS o ON p.order_id = o.order_id
        WHERE o.order_id IS NULL
    );

    -- 4. Value range checks
    LET negative_prices INT := (
        SELECT COUNT(*) FROM ECOMMERCE.STAGING.STG_ORDER_ITEMS WHERE price < 0
    );
    LET invalid_reviews INT := (
        SELECT COUNT(*) FROM ECOMMERCE.STAGING.STG_REVIEWS
        WHERE review_score < 1 OR review_score > 5
    );

    -- 5. Freshness check
    LET latest_order TIMESTAMP_NTZ := (
        SELECT MAX(order_purchase_timestamp) FROM ECOMMERCE.STAGING.STG_ORDERS
    );
    LET hours_since_latest INT := (
        SELECT DATEDIFF('hour', :latest_order, CURRENT_TIMESTAMP())
    );

    -- 6. Duplicate checks
    LET duplicate_orders INT := (
        SELECT COUNT(*) FROM (
            SELECT order_id, COUNT(*) AS cnt
            FROM ECOMMERCE.STAGING.STG_ORDERS
            GROUP BY 1 HAVING cnt > 1
        )
    );

    -- Build JSON report
    LET report VARIANT := OBJECT_CONSTRUCT(
        'report_timestamp', CURRENT_TIMESTAMP(),
        'row_counts', OBJECT_CONSTRUCT(
            'raw_orders', :raw_orders,
            'stg_orders', :stg_orders,
            'mart_fact_orders', :mart_fact_orders,
            'staging_coverage_pct', ROUND(:stg_orders * 100.0 / NULLIF(:raw_orders, 0), 2)
        ),
        'null_checks', OBJECT_CONSTRUCT(
            'null_order_ids', :null_order_ids,
            'null_customer_ids', :null_customer_ids
        ),
        'orphan_checks', OBJECT_CONSTRUCT(
            'orphan_order_items', :orphan_order_items,
            'orphan_payments', :orphan_payments
        ),
        'value_range_checks', OBJECT_CONSTRUCT(
            'negative_prices', :negative_prices,
            'invalid_review_scores', :invalid_reviews
        ),
        'freshness', OBJECT_CONSTRUCT(
            'latest_order_timestamp', :latest_order,
            'hours_since_latest', :hours_since_latest,
            'status', IFF(:hours_since_latest > 48, 'STALE', 'FRESH')
        ),
        'duplicate_checks', OBJECT_CONSTRUCT(
            'duplicate_order_ids', :duplicate_orders
        ),
        'overall_status', IFF(
            :null_order_ids = 0
            AND :orphan_order_items = 0
            AND :negative_prices = 0
            AND :duplicate_orders = 0,
            'HEALTHY', 'ISSUES_FOUND'
        )
    );

    RETURN :report;
END;


-- ============================================================
-- Usage
-- ============================================================

-- Run manually:
CALL ECOMMERCE.PUBLIC.SP_DATA_QUALITY_REPORT();

-- Parse the JSON output:
-- SELECT
--     result:overall_status::STRING AS status,
--     result:row_counts.staging_coverage_pct::FLOAT AS coverage,
--     result:freshness.status::STRING AS freshness_status
-- FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()));

-- Schedule via Task:
-- CREATE OR REPLACE TASK ECOMMERCE.PUBLIC.TASK_DQ_REPORT
--     WAREHOUSE = TRANSFORMING_WH
--     SCHEDULE = 'USING CRON 0 8 * * * UTC'
-- AS
--     CALL ECOMMERCE.PUBLIC.SP_DATA_QUALITY_REPORT();
