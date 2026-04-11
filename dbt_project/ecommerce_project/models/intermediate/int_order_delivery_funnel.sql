-- Calculates the time spent in each fulfillment stage.
-- Useful for identifying bottlenecks: slow payment approval? slow seller? slow carrier?

WITH orders AS (
    SELECT
        order_id,
        customer_id,
        order_status,
        order_purchase_timestamp,
        order_approved_at,
        order_delivered_carrier_date,
        order_delivered_customer_date,
        order_estimated_delivery_date
    FROM {{ ref('stg_orders') }}
    WHERE order_status = 'delivered'
      AND order_delivered_customer_date IS NOT NULL
)

SELECT
    order_id,
    customer_id,
    order_purchase_timestamp,
    order_approved_at,
    order_delivered_carrier_date,
    order_delivered_customer_date,
    order_estimated_delivery_date,

    -- Stage durations in hours
    DATEDIFF('hour', order_purchase_timestamp, order_approved_at) AS hours_to_approve,
    DATEDIFF('hour', order_approved_at, order_delivered_carrier_date) AS hours_to_ship,
    DATEDIFF('hour', order_delivered_carrier_date, order_delivered_customer_date) AS hours_in_transit,
    DATEDIFF('hour', order_purchase_timestamp, order_delivered_customer_date) AS hours_total_fulfillment,

    -- Stage durations in days (for dashboard-friendly metrics)
    DATEDIFF('day', order_purchase_timestamp, order_delivered_customer_date) AS days_total_fulfillment,

    -- Was it delivered on time?
    {{ delivery_status('order_delivered_customer_date', 'order_estimated_delivery_date') }} AS delivery_status,

    -- Which stage was the bottleneck for this order?
    CASE
        WHEN GREATEST(
            COALESCE(DATEDIFF('hour', order_purchase_timestamp, order_approved_at), 0),
            COALESCE(DATEDIFF('hour', order_approved_at, order_delivered_carrier_date), 0),
            COALESCE(DATEDIFF('hour', order_delivered_carrier_date, order_delivered_customer_date), 0)
        ) = DATEDIFF('hour', order_purchase_timestamp, order_approved_at)
            THEN 'payment_approval'
        WHEN GREATEST(
            COALESCE(DATEDIFF('hour', order_purchase_timestamp, order_approved_at), 0),
            COALESCE(DATEDIFF('hour', order_approved_at, order_delivered_carrier_date), 0),
            COALESCE(DATEDIFF('hour', order_delivered_carrier_date, order_delivered_customer_date), 0)
        ) = DATEDIFF('hour', order_approved_at, order_delivered_carrier_date)
            THEN 'seller_handling'
        ELSE 'carrier_transit'
    END AS bottleneck_stage

FROM orders
