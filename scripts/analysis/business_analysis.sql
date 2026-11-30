/*
===============================================================================
Business Analysis on the Gold Layer
===============================================================================
Script Purpose:
    Answers common business questions directly from the star schema
    (gold.fact_sales, gold.dim_customers, gold.dim_products).
    Techniques used: joins, aggregation, CASE segmentation, CTEs and
    window functions (RANK, LAG, running totals, share of total).

Usage:
    Run each query on its own after the Gold views are created.
===============================================================================
*/

-- ----------------------------------------------------------------------------
-- 1. Headline KPIs
-- ----------------------------------------------------------------------------
SELECT
    SUM(sales_amount)                               AS total_revenue,
    COUNT(DISTINCT order_number)                    AS total_orders,
    SUM(quantity)                                   AS total_units,
    COUNT(DISTINCT customer_key)                    AS active_customers,
    SUM(sales_amount) / COUNT(DISTINCT order_number) AS avg_order_value
FROM gold.fact_sales;

-- ----------------------------------------------------------------------------
-- 2. Revenue by year with year-over-year growth (LAG)
-- ----------------------------------------------------------------------------
WITH yearly AS (
    SELECT
        YEAR(order_date)  AS order_year,
        SUM(sales_amount) AS revenue
    FROM gold.fact_sales
    WHERE order_date IS NOT NULL
    GROUP BY YEAR(order_date)
)
SELECT
    order_year,
    revenue,
    LAG(revenue) OVER (ORDER BY order_year) AS prev_year_revenue,
    ROUND(100.0 * (revenue - LAG(revenue) OVER (ORDER BY order_year))
          / NULLIF(LAG(revenue) OVER (ORDER BY order_year), 0), 1) AS yoy_growth_pct
FROM yearly
ORDER BY order_year;

-- ----------------------------------------------------------------------------
-- 3. Monthly revenue with a running total (cumulative window)
-- ----------------------------------------------------------------------------
WITH monthly AS (
    SELECT
        DATEFROMPARTS(YEAR(order_date), MONTH(order_date), 1) AS order_month,
        SUM(sales_amount)                                     AS revenue
    FROM gold.fact_sales
    WHERE order_date IS NOT NULL
    GROUP BY DATEFROMPARTS(YEAR(order_date), MONTH(order_date), 1)
)
SELECT
    order_month,
    revenue,
    SUM(revenue) OVER (ORDER BY order_month
                       ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS running_revenue
FROM monthly
ORDER BY order_month;

-- ----------------------------------------------------------------------------
-- 4. Revenue and share of total by country
-- ----------------------------------------------------------------------------
SELECT
    c.country,
    SUM(f.sales_amount) AS revenue,
    ROUND(100.0 * SUM(f.sales_amount) / SUM(SUM(f.sales_amount)) OVER (), 1) AS pct_of_total
FROM gold.fact_sales f
JOIN gold.dim_customers c ON c.customer_key = f.customer_key
GROUP BY c.country
ORDER BY revenue DESC;

-- ----------------------------------------------------------------------------
-- 5. Revenue and share of total by product category
-- ----------------------------------------------------------------------------
SELECT
    p.category,
    SUM(f.sales_amount) AS revenue,
    ROUND(100.0 * SUM(f.sales_amount) / SUM(SUM(f.sales_amount)) OVER (), 1) AS pct_of_total
FROM gold.fact_sales f
JOIN gold.dim_products p ON p.product_key = f.product_key
GROUP BY p.category
ORDER BY revenue DESC;

-- ----------------------------------------------------------------------------
-- 6. Top 3 products by revenue within each category (RANK + PARTITION BY)
-- ----------------------------------------------------------------------------
WITH product_revenue AS (
    SELECT
        p.category,
        p.product_name,
        SUM(f.sales_amount) AS revenue,
        RANK() OVER (PARTITION BY p.category ORDER BY SUM(f.sales_amount) DESC) AS rnk
    FROM gold.fact_sales f
    JOIN gold.dim_products p ON p.product_key = f.product_key
    GROUP BY p.category, p.product_name
)
SELECT category, product_name, revenue, rnk
FROM product_revenue
WHERE rnk <= 3
ORDER BY category, rnk;

-- ----------------------------------------------------------------------------
-- 7. Customer segmentation by lifetime spend and tenure
--    VIP     = 12+ months of history and spend > 5,000
--    Regular = 12+ months of history and spend <= 5,000
--    New     = less than 12 months of history
-- ----------------------------------------------------------------------------
WITH customer_spend AS (
    SELECT
        customer_key,
        SUM(sales_amount)                                   AS total_spend,
        DATEDIFF(month, MIN(order_date), MAX(order_date))   AS lifespan_months
    FROM gold.fact_sales
    GROUP BY customer_key
)
SELECT
    CASE
        WHEN lifespan_months >= 12 AND total_spend > 5000 THEN 'VIP'
        WHEN lifespan_months >= 12                        THEN 'Regular'
        ELSE 'New'
    END                AS customer_segment,
    COUNT(*)           AS customers,
    SUM(total_spend)   AS revenue
FROM customer_spend
GROUP BY
    CASE
        WHEN lifespan_months >= 12 AND total_spend > 5000 THEN 'VIP'
        WHEN lifespan_months >= 12                        THEN 'Regular'
        ELSE 'New'
    END
ORDER BY revenue DESC;

-- ----------------------------------------------------------------------------
-- 8. Revenue by age group (customer demographics)
-- ----------------------------------------------------------------------------
WITH customer_age AS (
    SELECT
        customer_key,
        DATEDIFF(year, birthdate, GETDATE()) AS age
    FROM gold.dim_customers
    WHERE birthdate IS NOT NULL
)
SELECT
    CASE
        WHEN a.age < 40 THEN 'Under 40'
        WHEN a.age < 50 THEN '40-49'
        WHEN a.age < 60 THEN '50-59'
        ELSE '60+'
    END                 AS age_group,
    COUNT(DISTINCT f.customer_key) AS customers,
    SUM(f.sales_amount) AS revenue
FROM gold.fact_sales f
JOIN customer_age a ON a.customer_key = f.customer_key
GROUP BY
    CASE
        WHEN a.age < 40 THEN 'Under 40'
        WHEN a.age < 50 THEN '40-49'
        WHEN a.age < 60 THEN '50-59'
        ELSE '60+'
    END
ORDER BY revenue DESC;
