-- Calculates approximate distance (km) between customer and seller
-- using the Haversine formula on zip code geolocation coordinates.
-- Grain: one row per order line item.

WITH order_items AS (
    SELECT
        order_id,
        order_item_id,
        seller_id,
        product_id
    FROM {{ ref('stg_order_items') }}
),

orders AS (
    SELECT
        order_id,
        customer_id
    FROM {{ ref('stg_orders') }}
),

customers AS (
    SELECT
        customer_id,
        customer_zip_code_prefix
    FROM {{ ref('stg_customers') }}
),

sellers AS (
    SELECT
        seller_id,
        seller_zip_code_prefix
    FROM {{ ref('stg_sellers') }}
),

geo AS (
    SELECT
        geolocation_zip_code_prefix,
        geolocation_lat,
        geolocation_lng
    FROM {{ ref('stg_geolocation') }}
),

-- Resolve coordinates for customers and sellers
enriched AS (
    SELECT
        oi.order_id,
        oi.order_item_id,
        oi.seller_id,
        oi.product_id,
        o.customer_id,
        cg.geolocation_lat AS customer_lat,
        cg.geolocation_lng AS customer_lng,
        sg.geolocation_lat AS seller_lat,
        sg.geolocation_lng AS seller_lng
    FROM order_items oi
    INNER JOIN orders o ON oi.order_id = o.order_id
    INNER JOIN customers c ON o.customer_id = c.customer_id
    INNER JOIN sellers s ON oi.seller_id = s.seller_id
    LEFT JOIN geo cg ON c.customer_zip_code_prefix = cg.geolocation_zip_code_prefix
    LEFT JOIN geo sg ON s.seller_zip_code_prefix = sg.geolocation_zip_code_prefix
)

-- Haversine formula: distance in km between two lat/lng points
-- Earth radius ≈ 6371 km
SELECT
    order_id,
    order_item_id,
    customer_id,
    seller_id,
    product_id,
    customer_lat,
    customer_lng,
    seller_lat,
    seller_lng,

    CASE
        WHEN customer_lat IS NOT NULL
         AND customer_lng IS NOT NULL
         AND seller_lat IS NOT NULL
         AND seller_lng IS NOT NULL
        THEN ROUND(
            6371 * ACOS(
                LEAST(1, GREATEST(-1,
                    COS(RADIANS(customer_lat)) * COS(RADIANS(seller_lat))
                    * COS(RADIANS(seller_lng) - RADIANS(customer_lng))
                    + SIN(RADIANS(customer_lat)) * SIN(RADIANS(seller_lat))
                ))
            ), 2)
        ELSE NULL
    END AS distance_km,

    -- Distance buckets for easy aggregation
    CASE
        WHEN distance_km IS NULL THEN 'unknown'
        WHEN distance_km < 50 THEN 'local (<50km)'
        WHEN distance_km < 200 THEN 'regional (50-200km)'
        WHEN distance_km < 1000 THEN 'domestic (200-1000km)'
        ELSE 'long_distance (>1000km)'
    END AS distance_bucket

FROM enriched
