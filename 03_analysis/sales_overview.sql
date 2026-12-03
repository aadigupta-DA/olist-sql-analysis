-- =====================================================================
-- Project : Olist E-Commerce SQL Analysis
-- File    : 03_analysis/sales_overview.sql
-- Database: PostgreSQL
-- Rules   : Revenue = SUM(price) from order_items for DELIVERED orders.
--           Freight is reported separately. All amounts are in BRL.
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. KPI summary (delivered orders)
-- Business question: How big is the business and what does an order look like?
-- ---------------------------------------------------------------------
SELECT
    COUNT(DISTINCT o.order_id)                                                AS total_orders,
    COUNT(oi.order_item_id)                                                   AS total_items,
    ROUND(SUM(oi.price), 2)                                                   AS total_revenue,
    ROUND(SUM(oi.freight_value), 2)                                           AS total_freight,
    ROUND(SUM(oi.price) / COUNT(DISTINCT o.order_id), 2)                      AS avg_order_value,
    ROUND(COUNT(oi.order_item_id) / COUNT(DISTINCT o.order_id)::NUMERIC, 2)   AS items_per_order
FROM order_items oi
JOIN orders o ON oi.order_id = o.order_id
WHERE o.order_status = 'delivered';


-- ---------------------------------------------------------------------
-- 2. Monthly sales with running revenue
-- Business question: How did sales change over time?
-- Note: the first and last months of the dataset are incomplete.
-- ---------------------------------------------------------------------
SELECT
    TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM')                       AS order_month,
    COUNT(DISTINCT oi.order_id)                                          AS total_orders,
    ROUND(SUM(oi.price), 2)                                              AS total_revenue,
    ROUND(SUM(oi.price) / COUNT(DISTINCT o.order_id)::NUMERIC, 2)        AS avg_order_value,
    ROUND(SUM(SUM(oi.price)) OVER (
              ORDER BY TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM')), 2) AS running_revenue
FROM order_items oi
JOIN orders o ON oi.order_id = o.order_id
WHERE o.order_status = 'delivered'
GROUP BY TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM')
ORDER BY order_month ASC;


-- ---------------------------------------------------------------------
-- 3. Month-over-month revenue growth (complete months only)
-- Business question: How fast is revenue growing?
-- Range: January 2017 to August 2018 (half-open date range keeps 31 Aug).
-- ---------------------------------------------------------------------
SELECT
    TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM')                         AS order_month,
    ROUND(SUM(oi.price), 2)                                                AS total_revenue,
    ROUND(LAG(SUM(oi.price)) OVER (
              ORDER BY TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM')), 2) AS prev_month_revenue,
    ROUND((SUM(oi.price) - LAG(SUM(oi.price)) OVER (
                ORDER BY TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM')))
          / LAG(SUM(oi.price)) OVER (
                ORDER BY TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM')) * 100, 2) AS mom_growth_pct
FROM order_items oi
JOIN orders o ON oi.order_id = o.order_id
WHERE o.order_status = 'delivered'
  AND o.order_purchase_timestamp >= '2017-01-01'
  AND o.order_purchase_timestamp <  '2018-09-01'
GROUP BY TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM')
ORDER BY order_month ASC;


-- ---------------------------------------------------------------------
-- 4. Payment methods (delivered orders, payment_value > 0)
-- Business question: How do customers pay?
-- Note: zero-value payments are excluded (see data_quality_log.md, Check 8).
-- ---------------------------------------------------------------------
SELECT
    op.payment_type,
    COUNT(op.payment_type)                                                       AS total_payments,
    COUNT(DISTINCT o.order_id)                                                   AS distinct_orders,
    ROUND(SUM(op.payment_value), 2)                                              AS total_value,
    ROUND(SUM(op.payment_value) / SUM(SUM(op.payment_value)) OVER () * 100.0, 2) AS pct_of_value,
    ROUND(AVG(op.payment_installments), 1)                                       AS avg_installments
FROM order_payments op
JOIN orders o ON op.order_id = o.order_id
WHERE o.order_status = 'delivered'
  AND op.payment_value > 0
GROUP BY op.payment_type
ORDER BY total_value DESC;
