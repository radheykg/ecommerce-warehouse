-- Analysis: Top 10 product categories by revenue with review quality comparison.
-- This is a showcase query, not materialized — run via dbt compile or dbt docs.

SELECT
    p.category,
    COUNT(DISTINCT oi.order_id) AS total_orders,
    ROUND(SUM(oi.price + oi.freight_value), 2) AS total_revenue,
    ROUND(AVG(oi.price), 2) AS avg_item_price,
    ROUND(AVG(r.review_score), 2) AS avg_review_score,
    COUNT(DISTINCT oi.seller_id) AS seller_count,
    ROUND(SUM(oi.price + oi.freight_value) / COUNT(DISTINCT oi.seller_id), 2) AS revenue_per_seller
FROM {{ ref('stg_order_items') }} oi
INNER JOIN {{ ref('stg_orders') }} o ON oi.order_id = o.order_id
INNER JOIN {{ ref('stg_products') }} p ON oi.product_id = p.product_id
LEFT JOIN {{ ref('stg_reviews') }} r ON o.order_id = r.order_id
WHERE o.order_status = 'delivered'
  AND p.category IS NOT NULL
GROUP BY 1
ORDER BY total_revenue DESC
LIMIT 10
