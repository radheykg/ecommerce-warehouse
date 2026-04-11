SELECT 
    p.product_id,
    ct.product_category_name_english as category,
    p.product_name_length::INT as product_name_length, 
    p.product_description_length::INT as product_description_length,
    p.product_photos_qty::INT as photos_qty,
    p.product_weight_g::FLOAT as weight_g,
    p.product_length_cm::FLOAT as length_cm,
    p.product_height_cm::FLOAT as height_cm,
    p.product_width_cm::FLOAT as width_cm
FROM {{ source('raw', 'olist_products') }} p
LEFT JOIN {{ source('raw', 'olist_category_translation') }} ct
ON p.product_category_name = ct.product_category_name