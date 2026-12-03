-- =====================================================================
-- Project : Olist E-Commerce SQL Analysis
-- File    : 01_schema/create_tables.sql
-- Database: PostgreSQL
-- Purpose : Create the 9 raw tables exactly as they appear in the
--           Kaggle CSV files (column names kept as-is, including the
--           original "lenght" spelling in the products table).
-- Note    : Primary keys are defined here. Foreign keys and indexes are
--           added AFTER the data is imported (see add_constraints_and_indexes.sql).
-- Re-run  : Safe to run again. It drops and recreates all 9 tables.
-- =====================================================================

DROP TABLE IF EXISTS customers CASCADE;
DROP TABLE IF EXISTS geolocation CASCADE;
DROP TABLE IF EXISTS orders CASCADE;
DROP TABLE IF EXISTS order_items CASCADE;
DROP TABLE IF EXISTS order_payments CASCADE;
DROP TABLE IF EXISTS order_reviews CASCADE;
DROP TABLE IF EXISTS products CASCADE;
DROP TABLE IF EXISTS sellers CASCADE;
DROP TABLE IF EXISTS product_category_name_translation CASCADE;

-- 1. customers  (one row per order-customer link; customer_unique_id is the real person)
CREATE TABLE customers (
    customer_id               VARCHAR(32) PRIMARY KEY,
    customer_unique_id        VARCHAR(32) NOT NULL,
    customer_zip_code_prefix  INT,
    customer_city             VARCHAR(60),
    customer_state            CHAR(2)
);

-- 2. geolocation  (many rows per zip prefix, so no primary key)
CREATE TABLE geolocation (
    geolocation_zip_code_prefix  INT,
    geolocation_lat              DOUBLE PRECISION,
    geolocation_lng              DOUBLE PRECISION,
    geolocation_city             VARCHAR(60),
    geolocation_state            CHAR(2)
);

-- 3. orders
CREATE TABLE orders (
    order_id                       VARCHAR(32) PRIMARY KEY,
    customer_id                    VARCHAR(32) NOT NULL,
    order_status                   VARCHAR(20) NOT NULL,
    order_purchase_timestamp       TIMESTAMP,
    order_approved_at              TIMESTAMP,
    order_delivered_carrier_date   TIMESTAMP,
    order_delivered_customer_date  TIMESTAMP,
    order_estimated_delivery_date  TIMESTAMP
);

-- 4. order_items  (one row per item in an order)
CREATE TABLE order_items (
    order_id             VARCHAR(32),
    order_item_id        INT,
    product_id           VARCHAR(32) NOT NULL,
    seller_id            VARCHAR(32) NOT NULL,
    shipping_limit_date  TIMESTAMP,
    price                NUMERIC(10,2),
    freight_value        NUMERIC(10,2),
    PRIMARY KEY (order_id, order_item_id)
);

-- 5. order_payments  (an order can be paid in several parts)
CREATE TABLE order_payments (
    order_id              VARCHAR(32),
    payment_sequential    INT,
    payment_type          VARCHAR(20),
    payment_installments  INT,
    payment_value         NUMERIC(10,2),
    PRIMARY KEY (order_id, payment_sequential)
);

-- 6. order_reviews  (review_id is NOT unique in the raw data, so no primary key)
CREATE TABLE order_reviews (
    review_id                 VARCHAR(32),
    order_id                  VARCHAR(32),
    review_score              INT,
    review_comment_title      TEXT,
    review_comment_message    TEXT,
    review_creation_date      TIMESTAMP,
    review_answer_timestamp   TIMESTAMP
);

-- 7. products  (column spellings "lenght" match the original CSV)
CREATE TABLE products (
    product_id                  VARCHAR(32) PRIMARY KEY,
    product_category_name       VARCHAR(80),
    product_name_lenght         INT,
    product_description_lenght  INT,
    product_photos_qty          INT,
    product_weight_g            INT,
    product_length_cm           INT,
    product_height_cm           INT,
    product_width_cm            INT
);

-- 8. sellers
CREATE TABLE sellers (
    seller_id               VARCHAR(32) PRIMARY KEY,
    seller_zip_code_prefix  INT,
    seller_city             VARCHAR(60),
    seller_state            CHAR(2)
);

-- 9. product_category_name_translation  (Portuguese -> English)
CREATE TABLE product_category_name_translation (
    product_category_name          VARCHAR(80) PRIMARY KEY,
    product_category_name_english  VARCHAR(80)
);
