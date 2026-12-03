-- =====================================================================
-- Project : Olist E-Commerce SQL Analysis
-- File    : 02_data_checks/data_quality.sql
-- Database: PostgreSQL
-- Purpose : 10 data quality checks run on the raw tables BEFORE analysis.
--           Raw tables are never modified. Findings and decisions are
--           documented in data_quality_log.md.
-- =====================================================================


-- ---------------------------------------------------------------------
-- Check 1 | Overview | Share of orders by status
-- ---------------------------------------------------------------------
SELECT
    order_status,
    COUNT(order_status) AS total_orders,
    ROUND(COUNT(order_status) / SUM(COUNT(*)) OVER () * 100.0, 2) AS pct_share
FROM orders
GROUP BY order_status
ORDER BY total_orders DESC;


-- ---------------------------------------------------------------------
-- Check 2 | Completeness | Missing order dates by status
-- NULLs are expected for orders that have not reached that step yet.
-- The problem NULLs are the ones inside 'delivered' orders.
-- ---------------------------------------------------------------------
SELECT
    order_status,
    COUNT(order_status) AS total_orders,
    COUNT(CASE WHEN order_approved_at IS NULL THEN 1 END)              AS missing_approved,
    COUNT(CASE WHEN order_delivered_carrier_date IS NULL THEN 1 END)   AS missing_carrier,
    COUNT(CASE WHEN order_delivered_customer_date IS NULL THEN 1 END)  AS missing_delivery
FROM orders
GROUP BY order_status
ORDER BY total_orders DESC;


-- ---------------------------------------------------------------------
-- Check 3 | Validity | Date order logic for delivered orders
-- Expected order of events: purchase -> carrier handover -> customer delivery
-- ---------------------------------------------------------------------
SELECT
    COUNT(order_status) AS total_checked,
    COUNT(CASE WHEN order_delivered_customer_date < order_purchase_timestamp THEN 1 END)  AS delivered_before_purchase,
    COUNT(CASE WHEN order_delivered_carrier_date  < order_purchase_timestamp THEN 1 END)  AS carrier_before_purchase,
    COUNT(CASE WHEN order_delivered_customer_date < order_delivered_carrier_date THEN 1 END) AS delivered_before_carrier
FROM orders
WHERE order_status = 'delivered'
  AND order_delivered_customer_date IS NOT NULL;


-- ---------------------------------------------------------------------
-- Check 4 | Uniqueness | review_id repeated in order_reviews
-- ---------------------------------------------------------------------
SELECT
    review_id,
    COUNT(review_id)           AS times_repeated,
    COUNT(DISTINCT order_id)   AS distinct_orders
FROM order_reviews
GROUP BY review_id
HAVING COUNT(review_id) > 1
ORDER BY times_repeated DESC, review_id ASC
LIMIT 5;


-- ---------------------------------------------------------------------
-- Check 5 | Uniqueness | How many reviews does one order have?
-- total_review_rows must add up to the row count of order_reviews.
-- ---------------------------------------------------------------------
SELECT
    reviews_per_order,
    COUNT(*)                     AS total_orders,
    reviews_per_order * COUNT(*) AS total_review_rows
FROM (
    SELECT order_id, COUNT(*) AS reviews_per_order
    FROM order_reviews
    GROUP BY order_id
) AS t
GROUP BY reviews_per_order
ORDER BY reviews_per_order;


-- ---------------------------------------------------------------------
-- Check 6 | Completeness | Product category and translation coverage
-- ---------------------------------------------------------------------
SELECT
    CASE
        WHEN p.product_category_name IS NULL  THEN 'No Category'
        WHEN pc.product_category_name IS NULL THEN 'Not Translated'
        ELSE 'OK'
    END AS category_status,
    COUNT(*) AS total_products,
    ROUND(COUNT(*) / SUM(COUNT(*)) OVER () * 100.0, 2) AS pct_share
FROM products p
LEFT JOIN product_category_name_translation pc
       ON p.product_category_name = pc.product_category_name
GROUP BY category_status
ORDER BY total_products DESC;


-- ---------------------------------------------------------------------
-- Check 7 | Validity | Numeric sanity checks (one row per check)
-- ---------------------------------------------------------------------
SELECT 'item_price_not_positive' AS check_name, COUNT(*) AS issue_rows
FROM order_items
WHERE price <= 0

UNION ALL
SELECT 'item_freight_negative', COUNT(*)
FROM order_items
WHERE freight_value < 0

UNION ALL
SELECT 'payment_not_positive', COUNT(*)
FROM order_payments
WHERE payment_value <= 0

UNION ALL
SELECT 'payment_type_not_defined', COUNT(*)
FROM order_payments
WHERE payment_type = 'not_defined'

UNION ALL
SELECT 'review_score_out_of_range', COUNT(*)
FROM order_reviews
WHERE review_score NOT BETWEEN 1 AND 5
ORDER BY issue_rows DESC, check_name ASC;


-- ---------------------------------------------------------------------
-- Check 8 | Consistency | Why are some payments zero?
-- ---------------------------------------------------------------------
SELECT
    op.payment_type,
    o.order_status,
    COUNT(*)                        AS issue_rows,
    MIN(op.payment_value)           AS min_payment_value,
    MAX(op.payment_value)           AS max_payment_value,
    COUNT(DISTINCT op.order_id)     AS distinct_orders
FROM order_payments op
JOIN orders o ON op.order_id = o.order_id
WHERE op.payment_value <= 0
GROUP BY op.payment_type, o.order_status
ORDER BY issue_rows DESC, op.payment_type ASC, o.order_status ASC;


-- ---------------------------------------------------------------------
-- Check 9 | Integrity | Orders that have no rows in order_items
-- COUNT(DISTINCT ...) is used because the LEFT JOIN repeats an order
-- once per item.
-- ---------------------------------------------------------------------
SELECT
    o.order_status,
    COUNT(DISTINCT o.order_id) AS total_orders,
    COUNT(DISTINCT CASE WHEN oi.order_id IS NOT NULL THEN o.order_id END) AS orders_with_items,
    COUNT(DISTINCT CASE WHEN oi.order_id IS NULL     THEN o.order_id END) AS orders_without_items,
    ROUND(
        COUNT(DISTINCT CASE WHEN oi.order_id IS NULL THEN o.order_id END) * 100.0
        / COUNT(DISTINCT o.order_id), 2
    ) AS pct_without_items
FROM orders o
LEFT JOIN order_items oi ON o.order_id = oi.order_id
GROUP BY o.order_status
ORDER BY orders_without_items DESC, o.order_status ASC;


-- ---------------------------------------------------------------------
-- Check 10 | Identity | Orders per real customer (customer_unique_id)
-- customer_id is created per order, so it must NOT be used to count customers.
-- ---------------------------------------------------------------------
SELECT
    orders_per_customer,
    COUNT(*) AS total_customers,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS pct_share
FROM (
    SELECT c.customer_unique_id, COUNT(*) AS orders_per_customer
    FROM customers c
    JOIN orders o ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
) AS customer_orders
GROUP BY orders_per_customer
ORDER BY orders_per_customer ASC;
