-- Analysis: Customer geographic concentration — which states drive the most revenue?
-- Useful for understanding market penetration across Brazil.

SELECT
    c.customer_state,
    st.state_name,
    st.region,
    COUNT(DISTINCT c.customer_unique_id) AS unique_customers,
    COUNT(DISTINCT o.order_id) AS total_orders,
    ROUND(SUM(oi.price + oi.freight_value), 2) AS total_revenue,
    ROUND(AVG(oi.price + oi.freight_value), 2) AS avg_line_item_value,
    ROUND(SUM(oi.price + oi.freight_value) * 100.0 /
        SUM(SUM(oi.price + oi.freight_value)) OVER (), 2) AS revenue_share_pct
FROM {{ ref('stg_customers') }} c
INNER JOIN {{ ref('stg_orders') }} o ON c.customer_id = o.customer_id
INNER JOIN {{ ref('stg_order_items') }} oi ON o.order_id = oi.order_id
LEFT JOIN {{ ref('brazilian_states') }} st ON c.customer_state = st.state_code
WHERE o.order_status = 'delivered'
GROUP BY 1, 2, 3
ORDER BY total_revenue DESC
