SELECT 
    order_id,
    customer_id,
    order_status,
    order_purchase_timestamp::TIMESTAMP_NTZ as order_purchase_timestamp,
    order_approved_at::TIMESTAMP_NTZ as order_approved_at,
    order_delivered_carrier_date::TIMESTAMP_NTZ as order_delivered_carrier_date,
    order_delivered_customer_date::TIMESTAMP_NTZ as order_delivered_customer_date,
    order_estimated_delivery_date::DATE as order_estimated_delivery_date
FROM {{ source('raw', 'olist_orders') }}
WHERE order_id IS NOT NULL