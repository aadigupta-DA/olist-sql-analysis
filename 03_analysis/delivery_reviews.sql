-- =====================================================================
-- Project : Olist E-Commerce SQL Analysis
-- File    : 03_analysis/delivery_reviews.sql
-- Database: PostgreSQL
-- Rules   : Delivered orders with a delivery date only.
--           "Late" = delivery calendar date is AFTER the estimated calendar date
--           (both cast to DATE, because the estimated date has no time part).
--           Reviews: only the latest review per order is used.
-- =====================================================================


-- ---------------------------------------------------------------------
-- 7. Delivery performance by customer state (states with 100+ orders)
-- Business question: Where is delivery slow or often late?
-- ---------------------------------------------------------------------
SELECT
    c.customer_state,
    COUNT(o.order_id) AS delivered_orders,
    ROUND(AVG(EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_purchase_timestamp)) / 86400.0), 1) AS avg_delivery_days,
    COUNT(CASE WHEN o.order_delivered_customer_date::DATE > o.order_estimated_delivery_date::DATE THEN 1 END)   AS late_orders,
    ROUND(COUNT(CASE WHEN o.order_delivered_customer_date::DATE > o.order_estimated_delivery_date::DATE THEN 1 END)
          * 100.0 / COUNT(o.order_id), 2)                                                                       AS pct_late
FROM orders o
JOIN customers c ON o.customer_id = c.customer_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
GROUP BY c.customer_state
HAVING COUNT(o.order_id) >= 100
ORDER BY pct_late DESC, c.customer_state ASC
LIMIT 10;


-- ---------------------------------------------------------------------
-- 8. Same state vs different state (item level)
-- Business question: Is distance a reason for slow delivery?
-- Note: item level, so multi-item orders count once per item.
-- ---------------------------------------------------------------------
SELECT
    CASE WHEN s.seller_state = c.customer_state THEN 'Same State' ELSE 'Different State' END AS delivery_route,
    COUNT(oi.order_item_id) AS total_items,
    ROUND(AVG(EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_purchase_timestamp)) / 86400.0), 1) AS avg_delivery_days,
    ROUND(COUNT(CASE WHEN o.order_delivered_customer_date::DATE > o.order_estimated_delivery_date::DATE THEN 1 END)
          * 100.0 / COUNT(oi.order_item_id), 2)                                                                 AS pct_late,
    ROUND(SUM(oi.freight_value) / SUM(oi.price) * 100, 2)                                                       AS freight_pct_of_price
FROM orders o
JOIN customers c    ON o.customer_id = c.customer_id
JOIN order_items oi ON o.order_id = oi.order_id
JOIN sellers s      ON oi.seller_id = s.seller_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
GROUP BY CASE WHEN s.seller_state = c.customer_state THEN 'Same State' ELSE 'Different State' END
ORDER BY avg_delivery_days ASC;


-- ---------------------------------------------------------------------
-- 9. Late delivery and review scores (latest review per order)
-- Business question: Does late delivery hurt customer ratings?
-- The CTE only removes duplicate reviews. Aggregation happens after the join.
-- ---------------------------------------------------------------------
WITH latest_review AS (
    SELECT
        order_id,
        review_score,
        ROW_NUMBER() OVER (
            PARTITION BY order_id
            ORDER BY review_answer_timestamp DESC, review_id ASC
        ) AS rn
    FROM order_reviews
)
SELECT
    CASE
        WHEN o.order_delivered_customer_date::DATE > o.order_estimated_delivery_date::DATE
        THEN 'Late'
        ELSE 'On Time or Early'
    END AS delivery_status,
    COUNT(*)                                                                                  AS total_orders,
    ROUND(AVG(lr.review_score), 2)                                                            AS avg_review_score,
    ROUND(COUNT(CASE WHEN lr.review_score BETWEEN 1 AND 2 THEN 1 END) * 100.0 / COUNT(*), 2) AS pct_low_scores,
    ROUND(COUNT(CASE WHEN lr.review_score = 5 THEN 1 END) * 100.0 / COUNT(*), 2)             AS pct_five_star
FROM orders o
JOIN latest_review lr ON lr.order_id = o.order_id
WHERE lr.rn = 1
  AND o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
GROUP BY delivery_status
ORDER BY avg_review_score DESC;
