-- Analysis: Delivery performance by Brazilian region.
-- Shows how delivery times and on-time rates differ across regions.

SELECT
    st.region,
    COUNT(DISTINCT f.order_id) AS total_orders,
    ROUND(AVG(f.hours_total_fulfillment), 2) AS avg_fulfillment_hours,
    ROUND(AVG(f.days_total_fulfillment), 1) AS avg_fulfillment_days,
    ROUND(AVG(f.hours_to_approve), 2) AS avg_hours_to_approve,
    ROUND(AVG(f.hours_to_ship), 2) AS avg_hours_to_ship,
    ROUND(AVG(f.hours_in_transit), 2) AS avg_hours_in_transit,
    ROUND(SUM(CASE WHEN f.delivery_status = 'on_time' THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS on_time_pct,
    ROUND(SUM(CASE WHEN f.bottleneck_stage = 'carrier_transit' THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS transit_bottleneck_pct
FROM {{ ref('int_order_delivery_funnel') }} f
INNER JOIN {{ ref('stg_orders') }} o ON f.order_id = o.order_id
INNER JOIN {{ ref('stg_customers') }} c ON o.customer_id = c.customer_id
LEFT JOIN {{ ref('brazilian_states') }} st ON c.customer_state = st.state_code
GROUP BY 1
ORDER BY avg_fulfillment_days DESC
