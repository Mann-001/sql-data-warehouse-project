/*
===============================================================================
Quality Checks: Gold Layer
===============================================================================
Script Purpose:
    This script checks the integrity, consistency and accuracy of the Gold
    layer (star schema). It checks:
    - Uniqueness of surrogate keys AND business (natural) keys in dimensions
    - Referential integrity between the fact and dimension views
    - That the fact view keeps every row from the silver sales table

Usage Notes:
    - Run after the Gold views are created and the Silver layer is loaded.
    - Expected result for every check: NO ROWS.
===============================================================================
*/

-- ============================================================================
-- gold.dim_customers
-- ============================================================================

-- Surrogate key is unique | Expectation: no rows
SELECT customer_key, COUNT(*) AS duplicate_count
FROM gold.dim_customers
GROUP BY customer_key
HAVING COUNT(*) > 1;

-- Business key is unique (catches duplicates created by the ERP joins)
-- Expectation: no rows
SELECT customer_id, COUNT(*) AS duplicate_count
FROM gold.dim_customers
GROUP BY customer_id
HAVING COUNT(*) > 1;

-- ============================================================================
-- gold.dim_products
-- ============================================================================

-- Surrogate key is unique | Expectation: no rows
SELECT product_key, COUNT(*) AS duplicate_count
FROM gold.dim_products
GROUP BY product_key
HAVING COUNT(*) > 1;

-- Business key is unique (only the current version of each product)
-- Expectation: no rows
SELECT product_number, COUNT(*) AS duplicate_count
FROM gold.dim_products
GROUP BY product_number
HAVING COUNT(*) > 1;

-- ============================================================================
-- gold.fact_sales
-- ============================================================================

-- Every fact row links to a customer and a product | Expectation: no rows
SELECT f.*
FROM gold.fact_sales f
LEFT JOIN gold.dim_customers c ON c.customer_key = f.customer_key
LEFT JOIN gold.dim_products  p ON p.product_key  = f.product_key
WHERE c.customer_key IS NULL OR p.product_key IS NULL;

-- Fact view has the same row count as the silver sales table
-- Expectation: no rows
SELECT
    (SELECT COUNT(*) FROM silver.crm_sales_details) AS silver_rows,
    (SELECT COUNT(*) FROM gold.fact_sales)          AS gold_rows
WHERE (SELECT COUNT(*) FROM silver.crm_sales_details)
   <> (SELECT COUNT(*) FROM gold.fact_sales);
