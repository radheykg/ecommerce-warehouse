-- Monthly revenue KPIs with MoM growth, moving averages, and running totals.
-- This is the canonical "business health" table for executive dashboards.
-- Grain: one row per calendar month.

{{ config(materialized='table') }}

WITH monthly_orders AS (
    SELECT
        DATE_TRUNC('month', o.order_purchase_timestamp)::DATE AS order_month,
        COUNT(DISTINCT o.order_id) AS total_orders,
        COUNT(DISTINCT o.customer_id) AS total_customers,
        SUM(oi.price) AS gross_revenue,
        SUM(oi.freight_value) AS total_freight,
        SUM(oi.price + oi.freight_value) AS total_revenue,
        AVG(oi.price + oi.freight_value) AS avg_line_item_value
    FROM {{ ref('stg_orders') }} o
    INNER JOIN {{ ref('stg_order_items') }} oi ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY 1
),

-- Identify new customers (first-ever order month)
new_customers AS (
    SELECT
        DATE_TRUNC('month', MIN(o.order_purchase_timestamp))::DATE AS first_month,
        COUNT(DISTINCT c.customer_unique_id) AS new_customer_count
    FROM {{ ref('stg_customers') }} c
    INNER JOIN {{ ref('stg_orders') }} o ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
),

new_customers_monthly AS (
    SELECT
        first_month,
        SUM(new_customer_count) AS new_customers
    FROM new_customers
    GROUP BY 1
),

-- Compute AOV at the order level (total per order, then averaged)
order_level_aov AS (
    SELECT
        DATE_TRUNC('month', o.order_purchase_timestamp)::DATE AS order_month,
        o.order_id,
        SUM(oi.price + oi.freight_value) AS order_total
    FROM {{ ref('stg_orders') }} o
    INNER JOIN {{ ref('stg_order_items') }} oi ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY 1, 2
),

monthly_aov AS (
    SELECT
        order_month,
        ROUND(AVG(order_total), 2) AS avg_order_value
    FROM order_level_aov
    GROUP BY 1
)

SELECT
    mo.order_month,
    mo.total_orders,
    mo.total_customers,
    COALESCE(nc.new_customers, 0) AS new_customers,
    mo.total_customers - COALESCE(nc.new_customers, 0) AS returning_customers,
    ROUND(mo.gross_revenue, 2) AS gross_revenue,
    ROUND(mo.total_freight, 2) AS total_freight,
    ROUND(mo.total_revenue, 2) AS total_revenue,
    aov.avg_order_value,

    -- Month-over-month growth %
    ROUND(
        (mo.total_revenue - LAG(mo.total_revenue) OVER (ORDER BY mo.order_month))
        / NULLIF(LAG(mo.total_revenue) OVER (ORDER BY mo.order_month), 0) * 100,
    2) AS revenue_mom_growth_pct,

    ROUND(
        (mo.total_orders - LAG(mo.total_orders) OVER (ORDER BY mo.order_month))
        / NULLIF(LAG(mo.total_orders) OVER (ORDER BY mo.order_month), 0)::FLOAT * 100,
    2) AS orders_mom_growth_pct,

    -- 3-month moving averages (smooths seasonality/noise)
    ROUND(AVG(mo.total_revenue) OVER (
        ORDER BY mo.order_month
        ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
    ), 2) AS revenue_3m_moving_avg,

    ROUND(AVG(mo.total_orders) OVER (
        ORDER BY mo.order_month
        ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
    ), 0) AS orders_3m_moving_avg,

    -- Cumulative running totals
    SUM(mo.total_revenue) OVER (
        ORDER BY mo.order_month
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS cumulative_revenue,

    SUM(mo.total_orders) OVER (
        ORDER BY mo.order_month
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS cumulative_orders

FROM monthly_orders mo
LEFT JOIN new_customers_monthly nc ON mo.order_month = nc.first_month
LEFT JOIN monthly_aov aov ON mo.order_month = aov.order_month
ORDER BY mo.order_month
