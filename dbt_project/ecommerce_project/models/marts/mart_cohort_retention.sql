-- Monthly cohort retention analysis.
-- Groups customers by their first purchase month, then tracks
-- what percentage returned in each subsequent month.
-- Grain: one row per cohort_month + months_since_first_order combination.

{{ config(materialized='table') }}

WITH customer_orders AS (
    SELECT
        c.customer_unique_id,
        DATE_TRUNC('month', o.order_purchase_timestamp)::DATE AS order_month
    FROM {{ ref('stg_customers') }} c
    INNER JOIN {{ ref('stg_orders') }} o ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
    GROUP BY 1, 2  -- deduplicate: one row per customer per month
),

-- Identify each customer's cohort (first purchase month)
cohort_assignment AS (
    SELECT
        customer_unique_id,
        MIN(order_month) AS cohort_month
    FROM customer_orders
    GROUP BY 1
),

-- For each customer-month, calculate months since their cohort month
cohort_activity AS (
    SELECT
        ca.cohort_month,
        co.order_month,
        DATEDIFF('month', ca.cohort_month, co.order_month) AS months_since_first_order,
        COUNT(DISTINCT co.customer_unique_id) AS active_customers
    FROM customer_orders co
    INNER JOIN cohort_assignment ca ON co.customer_unique_id = ca.customer_unique_id
    GROUP BY 1, 2, 3
),

-- Count total customers per cohort (month 0 = the cohort size)
cohort_sizes AS (
    SELECT
        cohort_month,
        COUNT(DISTINCT customer_unique_id) AS cohort_size
    FROM cohort_assignment
    GROUP BY 1
)

SELECT
    a.cohort_month,
    a.months_since_first_order,
    a.order_month AS activity_month,
    s.cohort_size,
    a.active_customers,
    ROUND(a.active_customers * 100.0 / s.cohort_size, 2) AS retention_rate_pct
FROM cohort_activity a
INNER JOIN cohort_sizes s ON a.cohort_month = s.cohort_month
ORDER BY a.cohort_month, a.months_since_first_order
