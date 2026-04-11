SELECT
    seller_id,
    seller_zip_code_prefix::STRING AS seller_zip_code_prefix,
    {{ clean_city_name('seller_city') }} AS seller_city,
    seller_state
FROM {{ source('raw', 'olist_sellers') }}
WHERE seller_id IS NOT NULL
  AND seller_zip_code_prefix IS NOT NULL
  AND seller_city IS NOT NULL
  AND seller_state IS NOT NULL
QUALIFY ROW_NUMBER() OVER (PARTITION BY seller_id ORDER BY seller_id) = 1