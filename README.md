# SQL Data Warehouse & Analytics Project

An end-to-end data warehouse built in **SQL Server**. It combines data from two source systems (a **CRM** and an **ERP**), cleans it through a **Medallion Architecture** (Bronze → Silver → Gold), models it as a **star schema**, validates it with **automated quality checks**, and answers business questions with **SQL analysis queries**.

---

## Results at a Glance

| Layer | Output |
| :--- | :--- |
| Bronze | 6 raw tables loaded from CSV (≈ 116,000 rows) |
| Silver | 6 cleaned tables (duplicates, invalid dates, bad sales values and inconsistent codes fixed) |
| Gold | `dim_customers` (18,484 rows) · `dim_products` (295 current products) · `fact_sales` (60,398 rows) |
| Quality checks | 27 checks across Silver and Gold, all passing (no duplicate keys, no orphan fact rows, no rows lost) |

**Sample insights from `scripts/analysis/business_analysis.sql`:**
- Total revenue of **29.4M** across **27,659 orders** (average order value ≈ 1,061).
- **Bikes drive 96.5% of revenue.** Accessories and clothing are add-on categories.
- The **United States (31.2%) and Australia (30.9%)** together make up 62% of revenue.
- **VIP customers** (12+ months of history, spend > 5,000) are **9% of customers but 37% of revenue**.

---

## Data Architecture

Diagram: [`docs/data_architecture.drawio`](docs/data_architecture.drawio) (open with [draw.io](https://app.diagrams.net)).

| Layer | Object type | Load method | What happens |
| :--- | :--- | :--- | :--- |
| **Bronze** | Tables | Full load (truncate + `BULK INSERT`) | Raw CSV data loaded as-is, so every value can be traced back to the source. |
| **Silver** | Tables | Full load (truncate + insert) via stored procedure | Cleaning, standardisation, deduplication, derived columns. |
| **Gold** | Views | No load (views over Silver) | Business-ready star schema for BI and ad-hoc SQL. |

### Source systems
- **CRM:** customers (`cust_info`), products (`prd_info`), sales transactions (`sales_details`)
- **ERP:** customer birthdate & gender (`CUST_AZ12`), customer country (`LOC_A101`), product categories (`PX_CAT_G1V2`)

---

## Transformation Rules (Silver Layer)

| Table | Rule |
| :--- | :--- |
| `crm_cust_info` | Keep only the latest record per customer (`ROW_NUMBER() ... ORDER BY cst_create_date DESC`), drop null IDs, trim names, map codes (`S/M` → Single/Married, `F/M` → Female/Male, else `n/a`). |
| `crm_prd_info` | Split `prd_key` into a category ID and a product key, replace null cost with 0, map product-line codes, derive `prd_end_dt` as one day before the next version's start date (`LEAD`). |
| `crm_sales_details` | Convert `YYYYMMDD` integers to dates (invalid → NULL); if sales is null, non-positive, or ≠ quantity × price, recalculate it; derive missing price from sales ÷ quantity. |
| `erp_cust_az12` | Remove the `NAS` prefix so IDs match the CRM, set future birthdates to NULL, standardise gender. |
| `erp_loc_a101` | Remove `-` from IDs, map country codes (`DE`, `US`, `USA`) to full names, blanks → `n/a`. |
| `erp_px_cat_g1v2` | Loaded as-is (already clean). |

## Data Model (Gold Layer)

A star schema with one fact view and two dimension views (see `docs/data_model_star_schema.drawio` and `docs/data_catalog.md`):

- **`gold.fact_sales`**: one row per order line; measures `sales_amount`, `quantity`, `price`.
- **`gold.dim_customers`**: CRM customer data combined with ERP country, birthdate and gender (CRM is the main source for gender, ERP is the fallback).
- **`gold.dim_products`**: current products only, combined with ERP category, subcategory and maintenance flag.

---

## Repository Structure

```text
sql-data-warehouse-project/
│
├── datasets/
│   ├── source_crm/                    # cust_info.csv, prd_info.csv, sales_details.csv
│   └── source_erp/                    # CUST_AZ12.csv, LOC_A101.csv, PX_CAT_G1V2.csv
│
├── docs/
│   ├── data_architecture.drawio       # Sources → Bronze → Silver → Gold → consumers
│   ├── data_flow.drawio               # Table-level lineage across layers
│   ├── integration_model.drawio       # How CRM and ERP tables relate
│   ├── data_model_star_schema.drawio  # Fact and dimension design
│   ├── data_catalog.md                # Column definitions for the Gold layer
│   └── naming_conventions.md          # Naming rules for schemas, tables, columns
│
├── scripts/
│   ├── init_database.sql              # Creates the database and the three schemas
│   ├── bronze/                        # Bronze DDL + load procedure
│   ├── silver/                        # Silver DDL + cleaning procedure
│   ├── gold/                          # Star schema views
│   └── analysis/                      # Business analysis queries
│
├── tests/
│   ├── quality_checks_silver.sql
│   └── quality_checks_gold.sql
│
├── LICENSE
└── README.md
```

---

## How to Run

1. Run `scripts/init_database.sql` to create the `DataWarehouse` database and the `bronze`, `silver` and `gold` schemas.
2. Run `scripts/bronze/ddl_bronze.sql`, then open `scripts/bronze/proc_load_bronze.sql`, **change the file paths to where you saved `datasets/`**, and run it.
3. Load Bronze: `EXEC bronze.load_bronze;`
4. Run `scripts/silver/ddl_silver.sql` and `scripts/silver/proc_load_silver.sql`.
5. Load Silver: `EXEC silver.load_silver;`
6. Run `scripts/gold/ddl_gold.sql` to create the Gold views.
7. Run `tests/quality_checks_silver.sql` and `tests/quality_checks_gold.sql`. Every check should return no rows.
8. Explore `scripts/analysis/business_analysis.sql`.

---

## Design Decisions & Known Limitations

- **SCD Type 0 (current state only).** Gold keeps only current products (`prd_end_dt IS NULL`). Silver already holds the start/end dates needed to switch to SCD Type 2 if history is required.
- **Surrogate keys are generated with `ROW_NUMBER()` inside views.** This keeps the project simple, but the keys are not stable across reloads. In production the dimensions would be stored as tables with `IDENTITY` or hash keys.
- **Full loads.** Every run truncates and reloads. At larger volumes this would move to incremental loads using a watermark column (e.g. `updated_at`) and `MERGE`.
- **2010 and 2014 are partial years** in the source data, so their year-over-year figures are not comparable.

---

## Tech Stack

SQL Server · SSMS · T-SQL (stored procedures, CTEs, window functions) · draw.io · Git/GitHub

## Acknowledgements

This project was built by following the **SQL Data Warehouse** course by [Data With Baraa](https://github.com/DataWithBaraa/sql-data-warehouse-project) (MIT License), which is also the source of the datasets. On top of the course I extended the quality checks (business-key uniqueness, cross-table join checks, silver-to-gold row reconciliation), added the business analysis queries, and documented the design limitations above.
