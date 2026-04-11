-- Truncate all raw tables before reloading data
-- Run this in Snowflake before executing COPY INTO statements

USE DATABASE ECOMMERCE;
USE SCHEMA RAW;

TRUNCATE TABLE olist_customers;
TRUNCATE TABLE olist_geolocation;
TRUNCATE TABLE olist_order_items;
TRUNCATE TABLE olist_order_payments;
TRUNCATE TABLE olist_order_reviews;
TRUNCATE TABLE olist_orders;
TRUNCATE TABLE olist_products;
TRUNCATE TABLE olist_sellers;
TRUNCATE TABLE olist_category_translation;
