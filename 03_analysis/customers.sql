-- =====================================================================
-- Project : Olist E-Commerce SQL Analysis
-- File    : 03_analysis/customers.sql
-- Database: PostgreSQL
-- Rules   : Customers are counted with customer_unique_id, never customer_id.
--           Delivered orders only. Spend = SUM(price) from order_items.
-- =====================================================================


-- ---------------------------------------------------------------------
-- 10. Customer spend deciles
-- Business question: How concentrated is revenue among customers?
-- Decile 1 = top 10% of customers by total spend.
-- ---------------------------------------------------------------------
WITH customer_spend AS (
    SELECT
        c.customer_unique_id,
        SUM(oi.price) AS total_spend
    FROM customers AS c
    JOIN orders AS o       ON c.customer_id = o.customer_id
    JOIN order_items AS oi ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
),
deciles AS (
    SELECT
        customer_unique_id,
        total_spend,
        NTILE(10) OVER (
            ORDER BY total_spend DESC, customer_unique_id ASC
        ) AS spend_decile
    FROM customer_spend
)
SELECT
    spend_decile,
    COUNT(*)                                            AS total_customers,
    ROUND(AVG(total_spend), 2)                          AS avg_spend,
    ROUND(SUM(total_spend), 2)                          AS total_revenue,
    ROUND(SUM(total_spend) * 100.0
          / SUM(SUM(total_spend)) OVER (), 2)           AS pct_of_revenue,
    ROUND(SUM(SUM(total_spend)) OVER (
              ORDER BY spend_decile
              ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) * 100.0
          / SUM(SUM(total_spend)) OVER (), 2)           AS cumulative_pct
FROM deciles
GROUP BY spend_decile
ORDER BY spend_decile ASC;


-- ---------------------------------------------------------------------
-- 11. One-time vs repeat customers
-- Business question: How much do repeat customers matter?
-- ---------------------------------------------------------------------
WITH customer_summary AS (
    SELECT
        c.customer_unique_id,
        COUNT(DISTINCT o.order_id) AS total_orders,
        SUM(oi.price)              AS total_spend
    FROM customers c
    JOIN orders o       ON c.customer_id = o.customer_id
    JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
)
SELECT
    CASE WHEN total_orders = 1 THEN 'One-time' ELSE 'Repeat' END                 AS customer_type,
    COUNT(*)                                                                     AS total_customers,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2)                           AS pct_of_customers,
    ROUND(AVG(total_orders), 2)                                                  AS avg_orders,
    ROUND(AVG(total_spend), 2)                                                   AS avg_spend,
    ROUND(SUM(total_spend), 2)                                                   AS total_revenue,
    ROUND(SUM(total_spend) * 100.0 / SUM(SUM(total_spend)) OVER (), 2)           AS pct_of_revenue
FROM customer_summary
GROUP BY CASE WHEN total_orders = 1 THEN 'One-time' ELSE 'Repeat' END
ORDER BY total_customers DESC;
