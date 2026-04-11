-- Category-level monthly performance with trends, rankings, and seasonality.
-- Join to dim_date for calendar context (quarter, season).
-- Grain: one row per category per month.

{{ config(materialized='table') }}

WITH category_monthly AS (
    SELECT
        p.category,
        DATE_TRUNC('month', o.order_purchase_timestamp)::DATE AS order_month,
        COUNT(DISTINCT o.order_id) AS total_orders,
        COUNT(oi.order_item_id) AS total_items_sold,
        SUM(oi.price) AS gross_revenue,
        SUM(oi.freight_value) AS total_freight,
        SUM(oi.price + oi.freight_value) AS total_revenue,
        ROUND(AVG(oi.price), 2) AS avg_item_price,
        COUNT(DISTINCT oi.seller_id) AS active_sellers
    FROM {{ ref('stg_order_items') }} oi
    INNER JOIN {{ ref('stg_orders') }} o ON oi.order_id = o.order_id
    INNER JOIN {{ ref('stg_products') }} p ON oi.product_id = p.product_id
    WHERE o.order_status = 'delivered'
      AND p.category IS NOT NULL
    GROUP BY 1, 2
),

-- Review metrics per category per month
category_reviews AS (
    SELECT
        p.category,
        DATE_TRUNC('month', r.review_creation_date)::DATE AS review_month,
        ROUND(AVG(r.review_score), 2) AS avg_review_score,
        COUNT(r.review_id) AS review_count,
        SUM(CASE WHEN r.review_score >= 4 THEN 1 ELSE 0 END) AS positive_reviews,
        SUM(CASE WHEN r.review_score <= 2 THEN 1 ELSE 0 END) AS negative_reviews
    FROM {{ ref('stg_reviews') }} r
    INNER JOIN {{ ref('stg_order_items') }} oi ON r.order_id = oi.order_id
    INNER JOIN {{ ref('stg_products') }} p ON oi.product_id = p.product_id
    WHERE p.category IS NOT NULL
    GROUP BY 1, 2
)

SELECT
    cm.category,
    cm.order_month,

    -- Calendar context from dim_date
    d.quarter,
    d.season_brazil,

    -- Volume metrics
    cm.total_orders,
    cm.total_items_sold,
    cm.active_sellers,

    -- Revenue metrics
    ROUND(cm.gross_revenue, 2) AS gross_revenue,
    ROUND(cm.total_freight, 2) AS total_freight,
    ROUND(cm.total_revenue, 2) AS total_revenue,
    cm.avg_item_price,

    -- Review metrics
    COALESCE(cr.avg_review_score, 0) AS avg_review_score,
    COALESCE(cr.review_count, 0) AS review_count,
    COALESCE(cr.positive_reviews, 0) AS positive_reviews,
    COALESCE(cr.negative_reviews, 0) AS negative_reviews,

    -- MoM revenue growth per category
    ROUND(
        (cm.total_revenue - LAG(cm.total_revenue) OVER (PARTITION BY cm.category ORDER BY cm.order_month))
        / NULLIF(LAG(cm.total_revenue) OVER (PARTITION BY cm.category ORDER BY cm.order_month), 0) * 100,
    2) AS revenue_mom_growth_pct,

    -- Category rank by revenue within each month
    RANK() OVER (PARTITION BY cm.order_month ORDER BY cm.total_revenue DESC) AS revenue_rank,

    -- Category's share of total monthly revenue
    ROUND(
        cm.total_revenue * 100.0
        / SUM(cm.total_revenue) OVER (PARTITION BY cm.order_month),
    2) AS revenue_share_pct,

    -- 3-month moving average revenue per category
    ROUND(AVG(cm.total_revenue) OVER (
        PARTITION BY cm.category
        ORDER BY cm.order_month
        ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
    ), 2) AS revenue_3m_moving_avg

FROM category_monthly cm
INNER JOIN {{ ref('dim_date') }} d ON cm.order_month = d.date_key
LEFT JOIN category_reviews cr
    ON cm.category = cr.category
    AND cm.order_month = cr.review_month
ORDER BY cm.order_month, revenue_rank
