{{ config(
    materialized='incremental',
    unique_key='order_item_sk'
) }}

WITH order_items AS (
    SELECT
        oi.order_id,
        oi.order_item_id,
        oi.product_id,
        oi.seller_id,
        oi.price,
        oi.freight_value,
        oi.shipping_limit_date
    FROM {{ ref('stg_order_items') }} oi
),

orders AS (
    SELECT
        o.order_id,
        o.customer_id,
        o.order_status,
        o.order_purchase_timestamp,
        o.order_approved_at,
        o.order_delivered_carrier_date,
        o.order_delivered_customer_date,
        o.order_estimated_delivery_date
    FROM {{ ref('stg_orders') }} o
),

customers AS (
    SELECT customer_id, customer_unique_id
    FROM {{ ref('stg_customers') }}
),

payments AS (
    SELECT
        order_id,
        total_payment_value,
        distinct_payment_types,
        max_installments,
        payment_methods
    FROM {{ ref('int_order_payments') }}
)

SELECT
    {{ dbt_utils.generate_surrogate_key(['o.order_id', 'oi.order_item_id']) }} AS order_item_sk,
    o.order_id,
    oi.order_item_id,
    o.customer_id,
    c.customer_unique_id,
    oi.product_id,
    oi.seller_id,
    o.order_status,
    o.order_purchase_timestamp,
    o.order_approved_at,
    o.order_delivered_carrier_date,
    o.order_delivered_customer_date,
    o.order_estimated_delivery_date,
    oi.shipping_limit_date,
    oi.price,
    oi.freight_value,
    oi.price + oi.freight_value AS line_total,
    p.total_payment_value,
    p.distinct_payment_types,
    p.max_installments,
    p.payment_methods,
    DATEDIFF('day', o.order_purchase_timestamp, o.order_delivered_customer_date) AS delivery_days,
    DATEDIFF('day', o.order_purchase_timestamp, o.order_estimated_delivery_date) AS estimated_delivery_days,
    {{ delivery_status('o.order_delivered_customer_date', 'o.order_estimated_delivery_date') }} AS delivery_status
FROM order_items oi
JOIN orders o ON oi.order_id = o.order_id
JOIN customers c ON o.customer_id = c.customer_id
LEFT JOIN payments p ON o.order_id = p.order_id

{% if is_incremental() %}
WHERE o.order_purchase_timestamp > (SELECT MAX(order_purchase_timestamp) FROM {{ this }})
{% endif %}

