-- =====================================================================
-- Project : Olist E-Commerce SQL Analysis
-- File    : 03_analysis/products_sellers.sql
-- Database: PostgreSQL
-- Rules   : Revenue = SUM(price) from order_items for DELIVERED orders.
--           Category label = COALESCE(english_name, original_name, 'unknown').
-- =====================================================================


-- ---------------------------------------------------------------------
-- 5. Top 10 product categories with Pareto (cumulative) share
-- Business question: Which categories drive most of the revenue?
-- Remove LIMIT 10 to see all categories and where the cumulative share
-- crosses 80%.
-- ---------------------------------------------------------------------
SELECT
    COALESCE(pc.product_category_name_english, p.product_category_name, 'unknown') AS category_english,
    COUNT(oi.order_item_id)                                                        AS items_sold,
    ROUND(SUM(oi.price), 2)                                                        AS total_revenue,
    ROUND(SUM(oi.price) * 100.0 / SUM(SUM(oi.price)) OVER (), 2)                   AS pct_of_revenue,
    ROUND(SUM(SUM(oi.price)) OVER (
              ORDER BY SUM(oi.price) DESC,
                       COALESCE(pc.product_category_name_english, p.product_category_name, 'unknown') ASC)
          * 100 / SUM(SUM(oi.price)) OVER (), 2)                                   AS cumulative_pct
FROM orders o
JOIN order_items oi ON o.order_id = oi.order_id
JOIN products p     ON p.product_id = oi.product_id
LEFT JOIN product_category_name_translation pc
       ON p.product_category_name = pc.product_category_name
WHERE o.order_status = 'delivered'
GROUP BY COALESCE(pc.product_category_name_english, p.product_category_name, 'unknown')
ORDER BY total_revenue DESC, category_english ASC
LIMIT 10;


-- ---------------------------------------------------------------------
-- 6. Top 2 sellers in every state (states with revenue >= 100,000 BRL)
-- Business question: Is revenue concentrated in a few sellers?
-- Two chained CTEs: seller totals, then rank and state total.
-- ---------------------------------------------------------------------
WITH seller_sales AS (
    SELECT
        s.seller_id,
        s.seller_state,
        COUNT(oi.order_id) AS items_sold,
        SUM(oi.price)      AS total_revenue
    FROM order_items AS oi
    JOIN orders  AS o ON oi.order_id = o.order_id
    JOIN sellers AS s ON oi.seller_id = s.seller_id
    WHERE o.order_status = 'delivered'
    GROUP BY s.seller_id, s.seller_state
),
ranked AS (
    SELECT
        seller_id,
        seller_state,
        items_sold,
        total_revenue,
        ROW_NUMBER() OVER (
            PARTITION BY seller_state
            ORDER BY total_revenue DESC, seller_id ASC
        ) AS seller_rank,
        SUM(total_revenue) OVER (PARTITION BY seller_state) AS state_revenue
    FROM seller_sales
)
SELECT
    seller_state,
    seller_rank,
    seller_id,
    items_sold,
    ROUND(total_revenue, 2)                            AS total_revenue,
    ROUND(total_revenue * 100.0 / state_revenue, 2)    AS pct_of_state_revenue
FROM ranked
WHERE seller_rank <= 2
  AND state_revenue >= 100000
ORDER BY seller_state ASC, seller_rank ASC;
