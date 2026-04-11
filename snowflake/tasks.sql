-- ============================================================
-- Snowflake Tasks — Schedule dbt runs as Snowflake-native jobs
-- These replace external schedulers like Airflow for simple pipelines.
-- Run as ACCOUNTADMIN or TRANSFORMER_ROLE with CREATE TASK privilege.
-- ============================================================

USE ROLE TRANSFORMER_ROLE;
USE WAREHOUSE TRANSFORMING_WH;
USE DATABASE ECOMMERCE;

-- ============================================================
-- 1. Task: Daily dbt run (staging + intermediate + marts)
-- Runs every day at 6:00 AM UTC
-- ============================================================

CREATE OR REPLACE TASK ECOMMERCE.PUBLIC.TASK_DBT_DAILY_RUN
    WAREHOUSE = TRANSFORMING_WH
    SCHEDULE = 'USING CRON 0 6 * * * UTC'
    COMMENT = 'Daily dbt run — rebuilds staging, intermediate, and mart models'
AS
    -- In practice, this calls a stored procedure that runs dbt via an external function
    -- or you use Snowflake's Python UDF / external API integration.
    -- For demonstration, this shows the pattern:
    CALL SYSTEM$LOG('INFO', 'Starting daily dbt run at ' || CURRENT_TIMESTAMP());


-- ============================================================
-- 2. Task: Hourly source freshness check
-- Verifies that raw data is being updated on schedule
-- ============================================================

CREATE OR REPLACE TASK ECOMMERCE.PUBLIC.TASK_SOURCE_FRESHNESS_CHECK
    WAREHOUSE = TRANSFORMING_WH
    SCHEDULE = 'USING CRON 0 * * * * UTC'   -- every hour
    COMMENT = 'Hourly check: has raw data been updated recently?'
AS
    -- Alert if the most recent order is older than 48 hours
    -- In production, integrate with Snowflake alerts or email notifications
    BEGIN
        LET latest_order TIMESTAMP := (
            SELECT MAX(order_purchase_timestamp)
            FROM ECOMMERCE.RAW.OLIST_ORDERS
        );
        IF (DATEDIFF('hour', :latest_order, CURRENT_TIMESTAMP()) > 48) THEN
            CALL SYSTEM$LOG('ERROR', 'Source freshness FAILED: latest order is ' ||
                DATEDIFF('hour', :latest_order, CURRENT_TIMESTAMP()) || ' hours old');
        ELSE
            CALL SYSTEM$LOG('INFO', 'Source freshness OK: latest order is ' ||
                DATEDIFF('hour', :latest_order, CURRENT_TIMESTAMP()) || ' hours old');
        END IF;
    END;


-- ============================================================
-- 3. Task: Weekly data quality summary
-- Runs every Monday at 7:00 AM after the daily dbt run
-- ============================================================

CREATE OR REPLACE TASK ECOMMERCE.PUBLIC.TASK_WEEKLY_DATA_QUALITY
    WAREHOUSE = TRANSFORMING_WH
    SCHEDULE = 'USING CRON 0 7 * * 1 UTC'   -- Mondays at 7 AM
    COMMENT = 'Weekly data quality summary report'
AS
    BEGIN
        -- Count orphan records
        LET orphan_items INT := (
            SELECT COUNT(*)
            FROM ECOMMERCE.STAGING.STG_ORDER_ITEMS oi
            LEFT JOIN ECOMMERCE.STAGING.STG_ORDERS o ON oi.order_id = o.order_id
            WHERE o.order_id IS NULL
        );

        LET null_payments INT := (
            SELECT COUNT(*)
            FROM ECOMMERCE.STAGING.STG_PAYMENTS
            WHERE payment_value IS NULL OR payment_value < 0
        );

        CALL SYSTEM$LOG('INFO',
            'Weekly DQ Report — Orphan items: ' || :orphan_items ||
            ', Invalid payments: ' || :null_payments
        );
    END;


-- ============================================================
-- Enable/Disable Tasks
-- ============================================================

-- Tasks are created in SUSPENDED state. Enable when ready:
ALTER TASK ECOMMERCE.PUBLIC.TASK_DBT_DAILY_RUN RESUME;
ALTER TASK ECOMMERCE.PUBLIC.TASK_SOURCE_FRESHNESS_CHECK RESUME;
ALTER TASK ECOMMERCE.PUBLIC.TASK_WEEKLY_DATA_QUALITY RESUME;

-- To pause:
-- ALTER TASK ECOMMERCE.PUBLIC.TASK_DBT_DAILY_RUN SUSPEND;

-- View task history:
SELECT *
FROM TABLE(INFORMATION_SCHEMA.TASK_HISTORY())
ORDER BY SCHEDULED_TIME DESC
LIMIT 20;
