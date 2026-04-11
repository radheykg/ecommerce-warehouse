-- Product affinity / market basket analysis.
-- Finds product pairs (by category) frequently purchased together.
-- Uses a self-join on order items to find co-occurring products within orders.
-- Grain: one row per product category pair.

{{ config(materialized='table') }}

WITH order_products AS (
    SELECT DISTINCT
        oi.order_id,
        p.product_id,
        p.category
    FROM {{ ref('stg_order_items') }} oi
    INNER JOIN {{ ref('stg_products') }} p ON oi.product_id = p.product_id
    WHERE p.category IS NOT NULL
),

-- Self-join to find all product category pairs within the same order
-- Use < (not !=) to avoid duplicates: (A,B) and (B,A) are the same pair
category_pairs AS (
    SELECT
        a.order_id,
        a.category AS category_a,
        b.category AS category_b
    FROM order_products a
    INNER JOIN order_products b
        ON a.order_id = b.order_id
        AND a.category < b.category  -- ensures each pair counted once
),

pair_stats AS (
    SELECT
        category_a,
        category_b,
        COUNT(DISTINCT order_id) AS co_occurrence_count
    FROM category_pairs
    GROUP BY 1, 2
),

-- Get individual category order counts for support/confidence calculation
category_counts AS (
    SELECT
        category,
        COUNT(DISTINCT order_id) AS category_order_count
    FROM order_products
    GROUP BY 1
),

total_orders AS (
    SELECT COUNT(DISTINCT order_id) AS total_order_count
    FROM order_products
)

SELECT
    ps.category_a,
    ps.category_b,
    ps.co_occurrence_count,
    ca.category_order_count AS category_a_order_count,
    cb.category_order_count AS category_b_order_count,

    -- Support: how often this pair appears out of all orders (%)
    ROUND(ps.co_occurrence_count * 100.0 / t.total_order_count, 4) AS support_pct,

    -- Confidence A→B: if a customer buys A, what % also buy B?
    ROUND(ps.co_occurrence_count * 100.0 / ca.category_order_count, 2) AS confidence_a_to_b_pct,

    -- Confidence B→A: if a customer buys B, what % also buy A?
    ROUND(ps.co_occurrence_count * 100.0 / cb.category_order_count, 2) AS confidence_b_to_a_pct,

    -- Lift: are they bought together MORE than expected by chance?
    -- Lift > 1 = positive association, Lift < 1 = negative, Lift = 1 = independent
    ROUND(
        (ps.co_occurrence_count::FLOAT / t.total_order_count)
        / NULLIF(
            (ca.category_order_count::FLOAT / t.total_order_count)
            * (cb.category_order_count::FLOAT / t.total_order_count),
          0),
    2) AS lift

FROM pair_stats ps
INNER JOIN category_counts ca ON ps.category_a = ca.category
INNER JOIN category_counts cb ON ps.category_b = cb.category
CROSS JOIN total_orders t
WHERE ps.co_occurrence_count >= 5  -- filter out noise from rare pairings
ORDER BY lift DESC
