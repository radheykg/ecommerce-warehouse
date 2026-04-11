select
    order_item_id,
    order_id,
    product_id,
    seller_id,
    shipping_limit_date::TIMESTAMP_NTZ as shipping_limit_date,
    price::FLOAT as price,
    freight_value::FLOAT as freight_value
from {{ source('raw', 'olist_order_items') }}