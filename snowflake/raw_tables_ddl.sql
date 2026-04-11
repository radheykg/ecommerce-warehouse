CREATE TABLE IF NOT EXISTS ecommerce.raw.olist_customers (
    customer_id STRING,
    customer_unique_id STRING,
    customer_zip_code_prefix STRING,
    customer_city STRING,
    customer_state STRING
);

CREATE TABLE IF NOT EXISTS ecommerce.raw.olist_geolocation (
    geolocation_zip_code_prefix STRING,
    geolocation_lat STRING,
    geolocation_lng STRING,
    geolocation_city STRING,
    geolocation_state STRING
);

CREATE TABLE IF NOT EXISTS ecommerce.raw.olist_order_items (
    order_id STRING,
    order_item_id STRING,
    product_id STRING,
    seller_id STRING,
    shipping_limit_date TIMESTAMP,
    price FLOAT,
    freight_value FLOAT
);

CREATE TABLE IF NOT EXISTS ecommerce.raw.olist_order_payments (
    order_id STRING,
    payment_sequential STRING,
    payment_type STRING,
    payment_installments STRING,
    payment_value FLOAT
);

CREATE TABLE IF NOT EXISTS ecommerce.raw.olist_order_reviews (
    review_id STRING,
    order_id STRING,
    review_score INT,
    review_comment_title STRING,
    review_comment_message STRING,
    review_creation_date TIMESTAMP,
    review_answer_timestamp TIMESTAMP
);

CREATE TABLE IF NOT EXISTS ecommerce.raw.olist_orders (
    order_id STRING,
    customer_id STRING,
    order_status STRING,
    order_purchase_timestamp TIMESTAMP,
    order_approved_at TIMESTAMP,
    order_delivered_carrier_date TIMESTAMP,
    order_delivered_customer_date TIMESTAMP,
    order_estimated_delivery_date TIMESTAMP
);

CREATE TABLE IF NOT EXISTS ecommerce.raw.olist_products (
    product_id STRING,
    product_category_name STRING,
    product_name_length INT,
    product_description_length INT,
    product_photos_qty INT,
    product_weight_g FLOAT,
    product_length_cm FLOAT,
    product_height_cm FLOAT,
    product_width_cm FLOAT
);

CREATE TABLE IF NOT EXISTS ecommerce.raw.olist_sellers (
    seller_id STRING,
    seller_zip_code_prefix STRING,
    seller_city STRING,
    seller_state STRING
);

CREATE TABLE IF NOT EXISTS ecommerce.raw.olist_category_translation (
    product_category_name STRING,
    product_category_name_english STRING
);

--ECOMMERCE.PUBLIC."ecommerce.raw.olist_stage"

COPY INTO ecommerce.raw.olist_customers
FROM @ECOMMERCE.RAW.olist_stage/olist_customers_dataset.csv
FILE_FORMAT = (FORMAT_NAME = ecom_csv_format);


COPY INTO ecommerce.raw.olist_geolocation
FROM @ECOMMERCE.RAW.olist_stage/olist_geolocation_dataset.csv
FILE_FORMAT = (FORMAT_NAME = ecom_csv_format);

COPY INTO ecommerce.raw.olist_order_items
FROM @ECOMMERCE.RAW.olist_stage/olist_order_items_dataset.csv
FILE_FORMAT = (FORMAT_NAME = ecom_csv_format);

COPY INTO ecommerce.raw.olist_order_payments
FROM @ECOMMERCE.RAW.olist_stage/olist_order_payments_dataset.csv
FILE_FORMAT = (FORMAT_NAME = ecom_csv_format);

COPY INTO ecommerce.raw.olist_order_reviews
FROM @ECOMMERCE.RAW.olist_stage/olist_order_reviews_dataset.csv
FILE_FORMAT = (FORMAT_NAME = ecom_csv_format);
COPY INTO ecommerce.raw.olist_orders
FROM @ECOMMERCE.RAW.olist_stage/olist_orders_dataset.csv
FILE_FORMAT = (FORMAT_NAME = ecom_csv_format);

COPY INTO ecommerce.raw.olist_products
FROM @ECOMMERCE.RAW.olist_stage/olist_products_dataset.csv
FILE_FORMAT = (FORMAT_NAME = ecom_csv_format);

COPY INTO ecommerce.raw.olist_sellers
FROM @ECOMMERCE.RAW.olist_stage/olist_sellers_dataset.csv
FILE_FORMAT = (FORMAT_NAME = ecom_csv_format);

COPY INTO ecommerce.raw.olist_category_translation
FROM @ECOMMERCE.RAW.olist_stage/product_category_name_translation.csv
FILE_FORMAT = (FORMAT_NAME = ecom_csv_format);

