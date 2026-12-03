# Data Quality Log: Olist E-Commerce SQL Analysis

**Database:** PostgreSQL
**Queries:** see `02_data_checks/data_quality.sql` (Check numbers match)
**Principle:** Raw tables are never modified (no `UPDATE` or `DELETE`). Problems are handled with filters, flags and `LEFT JOIN`s inside the analysis queries.

## Summary

| # | Check | Finding | Decision |
|---|---|---|---|
| 1 | Order status | 97.02% of orders are `delivered` | Core analysis on delivered orders |
| 2 | Missing dates | 8 delivered orders have no delivery date, 2 have no carrier date, 14 have no approval date | Keep rows. Exclude from delivery-time metrics |
| 3 | Date logic | 165 orders handed to carrier before purchase, 23 delivered before carrier handover, 0 delivered before purchase | Flag rows. Exclude only from handling-time and transit-time metrics |
| 4 | Repeated `review_id` | `review_id` is not unique. Each repetition in the top 5 belongs to a different order | Do not use `review_id` as a key |
| 5 | Reviews per order | 99,224 review rows for 98,673 orders. 547 orders (about 0.55%) have more than one review | Keep the latest review per order |
| 6 | Product category | About 1.85% of products have no category. A few have no English translation | `LEFT JOIN` and `COALESCE` |
| 7 | Numeric validity | No bad prices, freight or review scores. 9 payment rows have value 0 | Filter `payment_value > 0` for payment analysis |
| 8 | Zero payments | None are negative. 3 are `not_defined` (canceled orders) | Keep rows. Revenue comes from `order_items` |
| 9 | Orders without items | About 775 orders (0.78%) have no items. None are delivered | Revenue from `order_items` is safe |
| 10 | Customer identity | `customer_id` is per order. 2.76% of customers ordered more than once | Always count `customer_unique_id` |

## Analysis rules (used in every query)

- **Revenue** = `SUM(price)` from `order_items` for `delivered` orders. `freight_value` is reported separately.
- **Customers** are counted with `customer_unique_id`, never `customer_id`.
- **Reviews:** only the latest review per order is used (`ROW_NUMBER()` by `review_answer_timestamp DESC`).
- **Delivery metrics** use only rows where the delivery date is not `NULL` and has no date-order issue.
- **Product category label** = `COALESCE(english_name, original_name, 'unknown')`.

---

## Check 1: Order status distribution

**Finding:** 96,478 of 99,441 orders (97.02%) are `delivered`. All other statuses (shipped, canceled, unavailable, invoiced, processing, created, approved) together make up only 2.98%.
**Impact:** Revenue and delivery analysis are dominated by delivered orders.
**Action:** Use `delivered` orders as the base for revenue and delivery metrics.

## Check 2: Missing dates by order status

**Finding:** Among delivered orders, 8 have no customer delivery date, 2 have no carrier date and 14 have no approval date. Other NULLs are expected, for example shipped orders are not delivered yet, and canceled orders (141 without approval date) never reached later steps.
**Impact:** 8 of 96,478 delivered orders is about 0.008%. Negligible.
**Action:** Keep rows. Exclude from delivery-time metrics with `IS NOT NULL`.

## Check 3: Date order logic (delivered orders with a delivery date, n = 96,470)

**Finding:** 0 orders delivered before purchase. 165 orders handed to the carrier before purchase. 23 orders delivered before carrier handover.
**Impact:** Under 0.2% of delivered orders. Customer delivery dates can be trusted. Carrier dates have a small number of errors.
**Action:** Keep rows in raw tables. Flag as `has_date_issue`. Exclude only from seller-handling-time and carrier-transit-time metrics.

## Check 4: Repeated `review_id` in `order_reviews`

**Finding:** `review_id` is not unique. In the top 5 repeated ids, every repetition is linked to a different `order_id`, so these are not exact duplicate rows.
**Impact:** `review_id` cannot be used as a key or for `COUNT(DISTINCT review_id)` of reviews.
**Action:** Use `order_id` as the grain for review analysis (see Check 5).

## Check 5: Reviews per order

**Finding:** `order_reviews` has 99,224 rows for 98,673 distinct orders. 98,126 orders have 1 review, 543 have 2 reviews and 4 have 3 reviews. So 547 orders (about 0.55%) have more than one review.
**Impact:** Joining reviews directly to orders or `order_items` repeats rows and inflates revenue sums (join fan-out). Averages give those orders extra weight.
**Action:** Keep only the latest review per order (`ROW_NUMBER` by `review_answer_timestamp DESC`) before any join.

## Check 6: Product category completeness

**Finding:** About 610 products (1.85% of 32,951) have no category. [FILL: number of products with 'Not Translated' status from your result] products have a category with no English translation. About 98% of products are fine.
**Impact:** An `INNER JOIN` to the translation table would silently drop these products and their sales from category-level revenue.
**Action:** Always `LEFT JOIN`. Use `COALESCE(english_name, original_name, 'unknown')` as the category label.

## Check 7: Numeric validity

**Finding:** No `order_items` with `price <= 0` or negative `freight_value`. No `review_score` outside 1 to 5. 9 payment rows have `payment_value <= 0`, and 3 rows have `payment_type = 'not_defined'`.
**Impact:** `SUM` of payments is unaffected. `COUNT` and `AVG` of payments, and payment-method counts, can be distorted.
**Action:** Investigate the cause (Check 8).

## Check 8: Zero-value payments

**Finding:** All 9 rows have `payment_value = 0` exactly. None are negative, so there are no refunds in the data. The 3 `not_defined` rows belong to canceled orders. The other 6 rows are payment_type [FILL: payment_type from your Check 8 result].
**Impact:** `SUM` of payments is unaffected. `COUNT` and `AVG` of payments are distorted if these rows are included.
**Action:** Keep rows. Filter `payment_value > 0` for payment-method and average-payment analysis. Compute revenue from `order_items`, not from `order_payments`.

## Check 9: Orders without items

**Finding:** About 775 orders (0.78%) have no rows in `order_items`. They are all non-delivered, mostly `unavailable` and `canceled`. 0 delivered orders are missing items.
**Impact:** An `INNER JOIN` between `orders` and `order_items` drops them silently. That is correct for revenue, because no items means no sales value.
**Action:** Revenue = `SUM(price)` from `order_items` for delivered orders. State this definition in the README.

## Check 10: Customer identity

**Finding:** `customer_id` is generated per order. `customer_unique_id` identifies the real person. Among delivered orders, 2.76% of customers ordered more than once and about 97.24% ordered only once.
**Impact:** Counting `customer_id` would make every order look like a new customer and the repeat rate would look like 0%.
**Action:** Always use `customer_unique_id` for customer counts and retention. Treat repeat-customer segments with caution because they are small.
