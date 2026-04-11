SELECT
    order_id,
    SUM(payment_value) AS total_payment_value,
    COUNT(DISTINCT payment_type) AS distinct_payment_types,
    MAX(payment_installments) AS max_installments,
    LISTAGG(DISTINCT payment_type, ', ') WITHIN GROUP (ORDER BY payment_type) AS payment_methods
FROM {{ ref('stg_payments') }}
GROUP BY 1
