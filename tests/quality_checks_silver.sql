/*
===============================================================================
Quality Checks: Silver Layer
===============================================================================
Script Purpose:
    This script runs quality checks on the 'silver' schema after it is loaded.
    It checks for:
    - Null or duplicate primary keys
    - Unwanted spaces in string fields
    - Data standardisation and consistency
    - Invalid date ranges and date orders
    - Consistency between related fields (sales = quantity * price)
    - Keys that will not join to other tables

Usage Notes:
    - Run after EXEC silver.load_silver.
    - Every check below is written so that the EXPECTED result is NO ROWS,
      except the "Distinct values" checks, which list values for review.
===============================================================================
*/

-- ============================================================================
-- silver.crm_cust_info
-- ============================================================================

-- Null or duplicate primary key | Expectation: no rows
SELECT cst_id, COUNT(*) AS row_count
FROM silver.crm_cust_info
GROUP BY cst_id
HAVING COUNT(*) > 1 OR cst_id IS NULL;

-- Unwanted spaces | Expectation: no rows
SELECT cst_key
FROM silver.crm_cust_info
WHERE cst_key != TRIM(cst_key)
   OR cst_firstname != TRIM(cst_firstname)
   OR cst_lastname  != TRIM(cst_lastname);

-- Distinct values (review: only 'Male', 'Female', 'n/a' / 'Single', 'Married', 'n/a')
SELECT DISTINCT cst_gndr FROM silver.crm_cust_info;
SELECT DISTINCT cst_marital_status FROM silver.crm_cust_info;

-- ============================================================================
-- silver.crm_prd_info
-- ============================================================================

-- Null or duplicate primary key | Expectation: no rows
SELECT prd_id, COUNT(*) AS row_count
FROM silver.crm_prd_info
GROUP BY prd_id
HAVING COUNT(*) > 1 OR prd_id IS NULL;

-- Unwanted spaces | Expectation: no rows
SELECT prd_nm
FROM silver.crm_prd_info
WHERE prd_nm != TRIM(prd_nm);

-- Null or negative cost | Expectation: no rows
SELECT prd_id, prd_cost
FROM silver.crm_prd_info
WHERE prd_cost < 0 OR prd_cost IS NULL;

-- Distinct values (review: 'Mountain', 'Road', 'Other Sales', 'Touring', 'n/a')
SELECT DISTINCT prd_line FROM silver.crm_prd_info;

-- End date before start date | Expectation: no rows
SELECT *
FROM silver.crm_prd_info
WHERE prd_end_dt < prd_start_dt;

-- ============================================================================
-- silver.crm_sales_details
-- ============================================================================

-- Order date after ship or due date | Expectation: no rows
SELECT sls_ord_num, sls_order_dt, sls_ship_dt, sls_due_dt
FROM silver.crm_sales_details
WHERE sls_order_dt > sls_ship_dt
   OR sls_order_dt > sls_due_dt;

-- Dates outside a sensible range | Expectation: no rows
SELECT sls_ord_num, sls_order_dt
FROM silver.crm_sales_details
WHERE sls_order_dt < '1990-01-01' OR sls_order_dt > '2050-01-01';

-- Sales must equal quantity * price, and none may be null, zero or negative
-- Expectation: no rows
SELECT DISTINCT sls_sales, sls_quantity, sls_price
FROM silver.crm_sales_details
WHERE sls_sales != sls_quantity * sls_price
   OR sls_sales IS NULL OR sls_quantity IS NULL OR sls_price IS NULL
   OR sls_sales <= 0    OR sls_quantity <= 0    OR sls_price <= 0
ORDER BY sls_sales, sls_quantity, sls_price;

-- Sales rows whose product or customer will not join | Expectation: no rows
SELECT sls_ord_num, sls_prd_key
FROM silver.crm_sales_details
WHERE sls_prd_key NOT IN (SELECT prd_key FROM silver.crm_prd_info);

SELECT sls_ord_num, sls_cust_id
FROM silver.crm_sales_details
WHERE sls_cust_id NOT IN (SELECT cst_id FROM silver.crm_cust_info WHERE cst_id IS NOT NULL);

-- ============================================================================
-- silver.erp_cust_az12
-- ============================================================================

-- Customer ids that will not join to CRM | Expectation: no rows
SELECT cid
FROM silver.erp_cust_az12
WHERE cid NOT IN (SELECT cst_key FROM silver.crm_cust_info);

-- Birthdates in the future or customers over 100 years old
-- Expectation: no future dates (very old dates are listed for review)
SELECT bdate
FROM silver.erp_cust_az12
WHERE bdate < '1926-01-01' OR bdate > GETDATE();

-- Distinct values (review: 'Male', 'Female', 'n/a')
SELECT DISTINCT gen FROM silver.erp_cust_az12;

-- ============================================================================
-- silver.erp_loc_a101
-- ============================================================================

-- Customer ids that will not join to CRM | Expectation: no rows
SELECT cid
FROM silver.erp_loc_a101
WHERE cid NOT IN (SELECT cst_key FROM silver.crm_cust_info);

-- Distinct values (review: full country names and 'n/a', no codes or blanks)
SELECT DISTINCT cntry
FROM silver.erp_loc_a101
ORDER BY cntry;

-- ============================================================================
-- silver.erp_px_cat_g1v2
-- ============================================================================

-- Unwanted spaces | Expectation: no rows
SELECT *
FROM silver.erp_px_cat_g1v2
WHERE cat != TRIM(cat) OR subcat != TRIM(subcat) OR maintenance != TRIM(maintenance);

-- Distinct values (review)
SELECT DISTINCT maintenance FROM silver.erp_px_cat_g1v2;
