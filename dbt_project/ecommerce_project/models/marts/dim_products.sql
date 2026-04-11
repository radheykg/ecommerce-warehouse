WITH products AS (
    SELECT
        product_id,
        category,
        product_name_length,
        product_description_length,
        photos_qty,
        weight_g,
        length_cm,
        height_cm,
        width_cm
    FROM {{ ref('stg_products') }}
),

order_items AS (
    SELECT
        product_id,
        COUNT(DISTINCT order_id) AS total_orders,
        SUM(price) AS total_revenue,
        AVG(price) AS avg_price
    FROM {{ ref('stg_order_items') }}
    GROUP BY 1
),

reviews AS (
    SELECT
        oi.product_id,
        AVG(r.review_score) AS avg_review_score,
        COUNT(r.review_id) AS total_reviews
    FROM {{ ref('stg_reviews') }} r
    JOIN {{ ref('stg_order_items') }} oi ON r.order_id = oi.order_id
    GROUP BY 1
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['p.product_id']) }} AS product_sk,
    p.product_id,
    p.category,
    p.product_name_length,
    p.product_description_length,
    p.photos_qty,
    p.weight_g,
    p.length_cm,
    p.height_cm,
    p.width_cm,
    ROUND(p.length_cm * p.height_cm * p.width_cm, 2) AS volume_cm3,
    COALESCE(oi.total_orders, 0) AS total_orders,
    COALESCE(oi.total_revenue, 0) AS total_revenue,
    COALESCE(oi.avg_price, 0) AS avg_price,
    COALESCE(r.avg_review_score, 0) AS avg_review_score,
    COALESCE(r.total_reviews, 0) AS total_reviews
FROM products p
LEFT JOIN order_items oi ON p.product_id = oi.product_id
LEFT JOIN reviews r ON p.product_id = r.product_id