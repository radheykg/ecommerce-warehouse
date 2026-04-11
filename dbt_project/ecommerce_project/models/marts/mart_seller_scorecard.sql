-- Composite seller scorecard combining revenue, SLA, distance, and review metrics.
-- Designed for seller management: identify top performers and those needing intervention.
-- Grain: one row per seller.

{{ config(materialized='table') }}

WITH seller_base AS (
    SELECT
        seller_id,
        seller_city,
        seller_state,
        total_orders,
        total_items_sold,
        total_revenue,
        avg_item_price,
        total_freight,
        avg_review_score,
        total_reviews
    FROM {{ ref('dim_sellers') }}
    WHERE total_orders > 0  -- only active sellers
),

-- Aggregate SLA metrics from the intermediate model
sla_metrics AS (
    SELECT
        seller_id,
        COUNT(*) AS total_shipments,
        SUM(CASE WHEN seller_ship_status = 'on_time' THEN 1 ELSE 0 END) AS on_time_shipments,
        ROUND(
            SUM(CASE WHEN seller_ship_status = 'on_time' THEN 1 ELSE 0 END) * 100.0
            / COUNT(*),
        2) AS on_time_pct,
        ROUND(AVG(hours_before_deadline), 2) AS avg_hours_before_deadline
    FROM {{ ref('int_seller_performance') }}
    GROUP BY 1
),

-- Aggregate distance metrics
distance_metrics AS (
    SELECT
        seller_id,
        ROUND(AVG(distance_km), 2) AS avg_customer_distance_km,
        ROUND(MEDIAN(distance_km), 2) AS median_customer_distance_km,
        COUNT(DISTINCT CASE WHEN distance_bucket = 'long_distance (>1000km)' THEN order_id END) AS long_distance_orders
    FROM {{ ref('int_customer_seller_distance') }}
    WHERE distance_km IS NOT NULL
    GROUP BY 1
),

-- Rank each metric using PERCENT_RANK (0 to 1, higher = better)
scored AS (
    SELECT
        sb.seller_id,
        sb.seller_city,
        sb.seller_state,
        sb.total_orders,
        sb.total_items_sold,
        sb.total_revenue,
        sb.avg_item_price,
        sb.total_freight,
        sb.avg_review_score,
        sb.total_reviews,

        COALESCE(sla.on_time_pct, 0) AS on_time_pct,
        COALESCE(sla.avg_hours_before_deadline, 0) AS avg_hours_before_deadline,
        COALESCE(dm.avg_customer_distance_km, 0) AS avg_customer_distance_km,

        -- Percentile rank each dimension (0 = worst, 1 = best)
        PERCENT_RANK() OVER (ORDER BY sb.total_revenue) AS revenue_percentile,
        PERCENT_RANK() OVER (ORDER BY COALESCE(sla.on_time_pct, 0)) AS sla_percentile,
        PERCENT_RANK() OVER (ORDER BY sb.avg_review_score) AS review_percentile,
        PERCENT_RANK() OVER (ORDER BY sb.total_orders) AS volume_percentile
    FROM seller_base sb
    LEFT JOIN sla_metrics sla ON sb.seller_id = sla.seller_id
    LEFT JOIN distance_metrics dm ON sb.seller_id = dm.seller_id
)

SELECT
    seller_id,
    seller_city,
    seller_state,
    total_orders,
    total_items_sold,
    total_revenue,
    avg_item_price,
    avg_review_score,
    total_reviews,
    on_time_pct,
    avg_hours_before_deadline,
    avg_customer_distance_km,

    -- Individual percentile scores (0-100)
    ROUND(revenue_percentile * 100, 1) AS revenue_score,
    ROUND(sla_percentile * 100, 1) AS sla_score,
    ROUND(review_percentile * 100, 1) AS review_score,
    ROUND(volume_percentile * 100, 1) AS volume_score,

    -- Weighted composite score (0-100)
    -- Weights: Revenue 25%, SLA 30%, Reviews 30%, Volume 15%
    ROUND(
        (revenue_percentile * 0.25
         + sla_percentile * 0.30
         + review_percentile * 0.30
         + volume_percentile * 0.15) * 100,
    1) AS composite_score,

    -- Seller tier based on composite score
    CASE
        WHEN (revenue_percentile * 0.25 + sla_percentile * 0.30 + review_percentile * 0.30 + volume_percentile * 0.15) * 100 >= 75 THEN 'gold'
        WHEN (revenue_percentile * 0.25 + sla_percentile * 0.30 + review_percentile * 0.30 + volume_percentile * 0.15) * 100 >= 50 THEN 'silver'
        WHEN (revenue_percentile * 0.25 + sla_percentile * 0.30 + review_percentile * 0.30 + volume_percentile * 0.15) * 100 >= 25 THEN 'bronze'
        ELSE 'at_risk'
    END AS seller_tier

FROM scored
