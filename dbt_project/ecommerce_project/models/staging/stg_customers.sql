SELECT
    customer_id,
    customer_unique_id,
    customer_zip_code_prefix::STRING AS customer_zip_code_prefix,
    {{ clean_city_name('customer_city') }} AS customer_city,
    customer_state
FROM {{ source('raw', 'olist_customers') }}
WHERE customer_id IS NOT NULL
  AND customer_unique_id IS NOT NULL