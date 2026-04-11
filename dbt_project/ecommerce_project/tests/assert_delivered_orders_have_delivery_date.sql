-- Test: Every delivered order should have a delivery date
-- 8 rows in raw data are known to have missing delivery dates
{{ config(severity='warn') }}

SELECT order_id
FROM {{ ref('stg_orders') }}
WHERE order_status = 'delivered'
  AND order_delivered_customer_date IS NULL
