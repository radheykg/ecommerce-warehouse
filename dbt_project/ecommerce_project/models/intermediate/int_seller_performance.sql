-- Evaluates seller shipping SLA compliance per order item.
-- Compares actual carrier handoff date vs. the shipping deadline.
-- Grain: one row per order line item (order_id + order_item_id).

WITH order_items AS (
    SELECT
        order_id,
        order_item_id,
        seller_id,
        product_id,
        price,
        freight_value,
        shipping_limit_date
    FROM {{ ref('stg_order_items') }}
),

orders AS (
    SELECT
        order_id,
        order_status,
        order_delivered_carrier_date
    FROM {{ ref('stg_orders') }}
    WHERE order_status = 'delivered'
      AND order_delivered_carrier_date IS NOT NULL
)

SELECT
    oi.order_id,
    oi.order_item_id,
    oi.seller_id,
    oi.product_id,
    oi.price,
    oi.freight_value,
    oi.shipping_limit_date,
    o.order_delivered_carrier_date AS actual_ship_date,

    -- How many hours before/after the deadline did the seller ship?
    DATEDIFF('hour', o.order_delivered_carrier_date, oi.shipping_limit_date) AS hours_before_deadline,

    -- SLA flag
    CASE
        WHEN o.order_delivered_carrier_date <= oi.shipping_limit_date THEN 'on_time'
        ELSE 'late'
    END AS seller_ship_status,

    -- How late (in hours)? Negative means early.
    DATEDIFF('hour', oi.shipping_limit_date, o.order_delivered_carrier_date) AS hours_late

FROM order_items oi
INNER JOIN orders o ON oi.order_id = o.order_id
