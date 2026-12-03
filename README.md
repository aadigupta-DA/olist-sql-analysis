# Olist E-Commerce SQL Analysis (PostgreSQL)

An end-to-end SQL project on a real Brazilian e-commerce marketplace. I loaded 9 raw tables (about 100,000 orders) into PostgreSQL, validated the data with 10 quality checks, and answered 11 business questions on sales, delivery, customer reviews, payments, sellers and customers.

**Tools:** PostgreSQL, pgAdmin, SQL (CTEs, window functions, joins), Git and GitHub

**Currency:** All amounts are in Brazilian Real (BRL).

![ER Diagram](images/olist_er_diagram.svg)

## Business questions

1. How big is the business, and how did sales change over time?
2. Which product categories bring most of the revenue?
3. Where is delivery slow or late, and is distance the reason?
4. Does late delivery hurt customer reviews?
5. How do customers pay?
6. Is revenue concentrated in a few sellers?
7. How concentrated is spend among customers, and how many customers come back?

## Dataset

[Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) on Kaggle (orders placed between 2016 and 2018). Credit goes to Olist. The raw CSV files are not included in this repository because of their size. Please download them from Kaggle and check the license on the dataset page.

| Table | Rows | Description |
|---|---|---|
| `customers` | 99,441 | One row per order-customer link (`customer_unique_id` is the real person) |
| `orders` | 99,441 | Order status and timestamps |
| `order_items` | 112,650 | One row per item in an order, with price and freight |
| `order_payments` | 103,886 | Payment rows (an order can have several) |
| `order_reviews` | 99,224 | Customer reviews |
| `products` | 32,951 | Product attributes and category |
| `sellers` | 3,095 | Seller location |
| `geolocation` | 1,000,163 | Latitude and longitude by zip prefix |
| `product_category_name_translation` | 71 | Portuguese to English category names |

## Project structure

```
olist-sql-analysis/
├── README.md
├── 01_schema/
│   ├── create_tables.sql
│   └── add_constraints_and_indexes.sql
├── 02_data_checks/
│   ├── row_counts.sql
│   ├── data_quality.sql
│   └── data_quality_log.md
├── 03_analysis/
│   ├── sales_overview.sql
│   ├── products_sellers.sql
│   ├── delivery_reviews.sql
│   └── customers.sql
└── images/
    └── olist_er_diagram.svg
```

## How to reproduce

1. Download the 9 CSV files from the Kaggle link above.
2. Create a PostgreSQL database, for example `olist_ecommerce`.
3. Run `01_schema/create_tables.sql`.
4. Import each CSV into its table (pgAdmin: right-click the table, then Import/Export Data. Use CSV, header on, UTF8 encoding, quote and escape set to `"`).
5. Run `02_data_checks/row_counts.sql` and confirm the row counts in the table above.
6. Run `01_schema/add_constraints_and_indexes.sql`.
7. Run the queries in `02_data_checks/` and `03_analysis/`.

## Data quality

Before any analysis I ran 10 checks on completeness, uniqueness, validity, consistency and integrity. The raw tables are never modified. Every problem is handled inside the analysis queries with filters, flags or joins. Full details are in [`02_data_checks/data_quality_log.md`](02_data_checks/data_quality_log.md).

| Finding | Decision |
|---|---|
| 97.02% of orders are `delivered` | Core analysis uses delivered orders |
| 8 delivered orders have no delivery date | Excluded from delivery-time metrics |
| 165 orders have a carrier date before the purchase date, and 23 were delivered before carrier handover | Excluded only from handling-time and transit-time metrics |
| `review_id` is not unique, and 547 orders have more than one review | Latest review per order is used |
| About 610 products have no category | `LEFT JOIN` with `COALESCE` so no sales are lost |
| 9 payments have a value of zero, and none are negative | Filtered for payment analysis |
| `customer_id` is created for every order | Customers are counted with `customer_unique_id` |

## Analysis rules

- **Revenue** is `SUM(price)` from `order_items` for delivered orders. Freight is reported separately.
- **Late delivery** means the delivery calendar date is after the estimated calendar date.
- **Customers** are counted with `customer_unique_id`.
- **Month-over-month growth** uses complete months only (January 2017 to August 2018), because the first and last months of the dataset are incomplete.

## Key findings

**1. Sales**
- Delivered orders generated R$ 13.22 million in product sales, with an average order value of R$ 137.04.
- Revenue peaked in November 2017, in line with Black Friday.
- The highest percentage growth came in February and March 2017. This is a low-base effect, because the business was still very small in early 2017.
- Freight adds 16.62% on top of product revenue, which is a heavy cost for customers.

**2. Delivery**
- The slowest states are AL, MA and SE (north-east Brazil). Their average delivery times are 24.5, 21.6 and 21.5 days, and they have the highest share of late orders.
- Items shipped to a different state than the seller's state arrive 7.1 days later on average than items shipped within the same state.

**3. Reviews**
- Orders delivered on time or early score 4.29 stars on average. Late orders score 2.27 stars, which is 2.02 points lower.
- This is an association, not proof of cause, because late orders are also more common on long routes.

**4. Payments**
- Credit card is the most used payment type, with an average of 3.5 installments per payment. It makes up 78.46% of payment value.

**5. Sellers and categories**
- The top 3 categories (health_beauty, watches_gifts, bed_bath_table) generate 25.89% of product revenue.
- In São Paulo, the top seller accounts for 2.67% of the state's seller revenue.

**6. Customers**
- Only 2.76% of customers ordered more than once.
- The top 10% of customers by spend generate 41.10% of revenue, and repeat customers contribute 5.51% of revenue.

## Recommendations

- **Reduce delays in the north-east.** Regional warehouses or more sellers outside São Paulo could shorten delivery distance.
- **Set honest delivery estimates.** Late delivery is tied to the lowest ratings, so a realistic estimate protects reviews.
- **Review freight on low-priced items.** Shipping at 16.62% of product value can discourage small purchases.
- **Use reviews to win new customers.** Since very few customers come back, ratings matter most for new buyers.

## Limitations

- Route analysis is at item level, so orders with several items count once per item.
- The dataset covers only 2016 to 2018, and the first and last months are incomplete.
- Findings show associations. They do not prove cause.
- Customer retention is hard to measure, because most customers bought only once.

## SQL skills used

| Skill | Where |
|---|---|
| Multi-table `JOIN` and `LEFT JOIN` for missing-match checks | Data checks 6 and 9, route and customer analysis |
| CTEs, including chained CTEs | Reviews, sellers, customers |
| Window functions: `ROW_NUMBER`, `LAG`, `NTILE`, running totals, share of total | Monthly trend, growth, top sellers, deciles, Pareto |
| Conditional aggregation with `CASE` | Data checks, late rate, review shares |
| Date and timestamp functions | Delivery time, monthly grouping, late logic |
| `UNION ALL` for a multi-check report | Data check 7 |

## Author

Aditya Gupta | https://www.linkedin.com/in/aditya-gupta-6020293b3 | aadigupta288@gmail.com
