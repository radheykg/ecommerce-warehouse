SELECT
    geolocation_zip_code_prefix::STRING as geolocation_zip_code_prefix,
    geolocation_lat::FLOAT as geolocation_lat,
    geolocation_lng::FLOAT as geolocation_lng,
    geolocation_city,
    geolocation_state
FROM {{ source('raw', 'olist_geolocation') }}
QUALIFY ROW_NUMBER() OVER (
    PARTITION BY geolocation_zip_code_prefix
    ORDER BY geolocation_lat
) = 1