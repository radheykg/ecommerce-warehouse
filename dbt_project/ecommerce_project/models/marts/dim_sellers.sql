WITH sellers AS (
    SELECT
        seller_id,
        seller_zip_code_prefix,
        seller_city,
        seller_state
    FROM {{ ref('stg_sellers') }}
),

order_items AS (
    SELECT
        seller_id,
        COUNT(DISTINCT order_id) AS total_orders,
        COUNT(order_item_id) AS total_items_sold,
        SUM(price) AS total_revenue,
        AVG(price) AS avg_item_price,
        SUM(freight_value) AS total_freight
    FROM {{ ref('stg_order_items') }}
    GROUP BY 1
),

reviews AS (
    SELECT
        oi.seller_id,
        AVG(r.review_score) AS avg_review_score,
        COUNT(r.review_id) AS total_reviews
    FROM {{ ref('stg_reviews') }} r
    JOIN {{ ref('stg_order_items') }} oi ON r.order_id = oi.order_id
    GROUP BY 1
),

geo AS (
    SELECT
        geolocation_zip_code_prefix,
        geolocation_lat,
        geolocation_lng
    FROM {{ ref('stg_geolocation') }}
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['s.seller_id']) }} AS seller_sk,
    s.seller_id,
    s.seller_zip_code_prefix,
    s.seller_city,
    s.seller_state,
    st.state_name AS seller_state_name,
    st.region AS seller_region,
    g.geolocation_lat AS seller_lat,
    g.geolocation_lng AS seller_lng,
    COALESCE(oi.total_orders, 0) AS total_orders,
    COALESCE(oi.total_items_sold, 0) AS total_items_sold,
    COALESCE(oi.total_revenue, 0) AS total_revenue,
    COALESCE(oi.avg_item_price, 0) AS avg_item_price,
    COALESCE(oi.total_freight, 0) AS total_freight,
    COALESCE(r.avg_review_score, 0) AS avg_review_score,
    COALESCE(r.total_reviews, 0) AS total_reviews
FROM sellers s
LEFT JOIN order_items oi ON s.seller_id = oi.seller_id
LEFT JOIN reviews r ON s.seller_id = r.seller_id
LEFT JOIN geo g ON s.seller_zip_code_prefix = g.geolocation_zip_code_prefix
LEFT JOIN {{ ref('brazilian_states') }} st ON s.seller_state = st.state_code

