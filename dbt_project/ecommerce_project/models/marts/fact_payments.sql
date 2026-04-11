SELECT
    {{ dbt_utils.generate_surrogate_key(['p.order_id', 'p.payment_sequential']) }} AS payment_sk,
    p.order_id,
    p.payment_sequential,
    p.payment_type,
    p.payment_installments,
    p.payment_value,
    {{ brl_to_usd('p.payment_value') }} AS payment_value_usd,
    o.order_purchase_timestamp,
    o.order_status,
    o.customer_id,
    CASE
        WHEN p.payment_installments > 1 THEN TRUE
        ELSE FALSE
    END AS is_installment_payment
FROM {{ ref('stg_payments') }} p
JOIN {{ ref('stg_orders') }} o ON p.order_id = o.order_id
