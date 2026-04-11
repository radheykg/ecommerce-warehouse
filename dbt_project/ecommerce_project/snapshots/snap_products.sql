{% snapshot snap_products %}

{{ config(
    target_schema='snapshots',
    unique_key='product_id',
    strategy='check',
    check_cols=['product_category_name', 'product_weight_g', 'product_length_cm', 'product_height_cm', 'product_width_cm']
) }}

SELECT
    product_id,
    product_category_name,
    product_weight_g,
    product_length_cm,
    product_height_cm,
    product_width_cm
FROM {{ source('raw', 'olist_products') }}
WHERE product_id IS NOT NULL

{% endsnapshot %}
