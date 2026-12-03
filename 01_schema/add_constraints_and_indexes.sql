-- =====================================================================
-- Project : Olist E-Commerce SQL Analysis
-- File    : 01_schema/add_constraints_and_indexes.sql
-- Purpose : Add foreign keys and indexes AFTER all 9 CSV files are imported.
-- Why after import? Loading is faster, and any FK error points to a
--           data quality problem that is worth documenting in the project.
-- Run once. If a constraint already exists, PostgreSQL will show an error
-- for that line only; this is not harmful.
-- =====================================================================

-- ---------- Foreign keys ----------
ALTER TABLE orders
    ADD CONSTRAINT fk_orders_customer
    FOREIGN KEY (customer_id) REFERENCES customers (customer_id);

ALTER TABLE order_items
    ADD CONSTRAINT fk_items_order
    FOREIGN KEY (order_id) REFERENCES orders (order_id);

ALTER TABLE order_items
    ADD CONSTRAINT fk_items_product
    FOREIGN KEY (product_id) REFERENCES products (product_id);

ALTER TABLE order_items
    ADD CONSTRAINT fk_items_seller
    FOREIGN KEY (seller_id) REFERENCES sellers (seller_id);

ALTER TABLE order_payments
    ADD CONSTRAINT fk_payments_order
    FOREIGN KEY (order_id) REFERENCES orders (order_id);

ALTER TABLE order_reviews
    ADD CONSTRAINT fk_reviews_order
    FOREIGN KEY (order_id) REFERENCES orders (order_id);

-- ---------- Indexes (speed up the joins and filters used in the analysis) ----------
CREATE INDEX idx_orders_customer_id      ON orders (customer_id);
CREATE INDEX idx_orders_purchase_ts      ON orders (order_purchase_timestamp);
CREATE INDEX idx_orders_status           ON orders (order_status);
CREATE INDEX idx_items_product_id        ON order_items (product_id);
CREATE INDEX idx_items_seller_id         ON order_items (seller_id);
CREATE INDEX idx_reviews_order_id        ON order_reviews (order_id);
CREATE INDEX idx_customers_unique_id     ON customers (customer_unique_id);
CREATE INDEX idx_products_category       ON products (product_category_name);
CREATE INDEX idx_geolocation_zip_prefix  ON geolocation (geolocation_zip_code_prefix);
