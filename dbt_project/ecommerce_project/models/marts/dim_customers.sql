WITH customers AS (
    SELECT
        customer_id,
        customer_unique_id,
        customer_zip_code_prefix,
        customer_city,
        customer_state
    FROM {{ ref('stg_customers') }}
),

orders AS (
    SELECT
        customer_id,
        order_id,
        order_purchase_timestamp,
        order_status
    FROM {{ ref('stg_orders') }}
    WHERE order_status = 'delivered'
),

order_items AS (
    SELECT
        oi.order_id,
        SUM(oi.price + oi.freight_value) AS order_total
    FROM {{ ref('stg_order_items') }} oi
    GROUP BY 1
),

customer_orders AS (
    SELECT
        c.customer_unique_id,
        COUNT(DISTINCT o.order_id) AS total_orders,
        MIN(o.order_purchase_timestamp) AS first_order_date,
        MAX(o.order_purchase_timestamp) AS last_order_date,
        DATEDIFF('day', MIN(o.order_purchase_timestamp), MAX(o.order_purchase_timestamp)) AS customer_lifetime_days,
        SUM(oi.order_total) AS total_spent
    FROM customers c
    JOIN orders o ON c.customer_id = o.customer_id
    LEFT JOIN order_items oi ON o.order_id = oi.order_id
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
    {{ dbt_utils.generate_surrogate_key(['c.customer_unique_id']) }} AS customer_sk,
    c.customer_unique_id,
    c.customer_zip_code_prefix,
    c.customer_city,
    c.customer_state,
    st.state_name AS customer_state_name,
    st.region AS customer_region,
    g.geolocation_lat AS customer_lat,
    g.geolocation_lng AS customer_lng,
    COALESCE(co.total_orders, 0) AS total_orders,
    co.first_order_date,
    co.last_order_date,
    COALESCE(co.customer_lifetime_days, 0) AS customer_lifetime_days,
    COALESCE(co.total_spent, 0) AS total_spent,
    CASE
        WHEN COALESCE(co.total_orders, 0) = 0 THEN 'inactive'
        WHEN co.total_orders = 1 THEN 'one_time'
        WHEN co.total_orders >= 2 THEN 'repeat'
    END AS customer_segment
FROM customers c
LEFT JOIN customer_orders co ON c.customer_unique_id = co.customer_unique_id
LEFT JOIN geo g ON c.customer_zip_code_prefix = g.geolocation_zip_code_prefix
LEFT JOIN {{ ref('brazilian_states') }} st ON c.customer_state = st.state_code
QUALIFY ROW_NUMBER() OVER (PARTITION BY c.customer_unique_id ORDER BY c.customer_id) = 1