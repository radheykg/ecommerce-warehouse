-- Test: No orphan payments (payments without a matching order)
SELECT p.order_id
FROM {{ ref('stg_payments') }} p
LEFT JOIN {{ ref('stg_orders') }} o ON p.order_id = o.order_id
WHERE o.order_id IS NULL
