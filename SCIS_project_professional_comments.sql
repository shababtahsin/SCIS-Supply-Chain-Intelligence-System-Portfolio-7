-- ============================================================
-- SUPPLY CHAIN PERFORMANCE ANALYSIS (SCIS) - FULL SQL SCRIPT
-- Author:   Shah Tahsin
-- Database: Microsoft SQL Server (T-SQL)
-- Data:     17 CSV files, artificial data for a made-up company
--           (Southern Cross Industrial Supply)
-- ============================================================
-- SECTION 0  - Database Setup and Data Import
-- SECTION 1  - Data Quality and Profiling
-- SECTION 2  - Data Cleaning and Transformation
-- SECTION 3  - Orders and Sales
-- SECTION 4  - Delivery Performance
-- SECTION 5  - Suppliers and Purchasing
-- SECTION 6  - Inventory
-- SECTION 7  - Demand and Forecast
-- SECTION 8  - Production and Returns
-- SECTION 9  - Views
-- SECTION 10 - Stored Procedures
-- SECTION 11 - Conclusions
-- ============================================================
-- THE PROBLEM I AM SOLVING
-- The company buys, makes, stores and delivers industrial products.
-- Customers are getting their orders late, and nobody knows which part of the chain is causing it.
--
-- Main question:
-- Where is the supply chain performing poorly, why is it happening, and how big is the problem?
--
-- Smaller questions:
-- 1. How much is being ordered, and how much of it is cancelled or waiting? (Section 3)
-- 2. Are orders delivered on time and in full, and if not, why? (Section 4)
-- 3. Are suppliers delivering to us on time? (Section 5)
-- 4. Where is stock running out, and where is money stuck in stock? (Section 6)
-- 5. Can we trust the forecast? (Section 7)
-- 6. Is production making what was planned, and why do customers send goods back? (Section 8)
-- ============================================================
-- RULES I USED
-- 1. On time means delivered on or before the requested date.
-- 2. In full means every line on the order was shipped in full.
-- 3. Purchase values are changed to AUD with the latest weekly rate on or before the PO date.
-- 4. The data is artificial, so the method matters more than the numbers.
-- ============================================================


-- ============================================================
-- SECTION 0 - DATABASE SETUP AND DATA IMPORT
-- ============================================================
-- Problem: The data is spread over 17 CSV files, so it has to be in one database first.

-- 0.1 Create the database
IF NOT EXISTS (SELECT name FROM sys.databases WHERE name = 'SCIS_Analysis')
    CREATE DATABASE SCIS_Analysis;
GO
USE SCIS_Analysis;
GO

-- 0.2 Drop the old raw tables so the script can be run again
IF OBJECT_ID('dbo.raw_warehouses', 'U') IS NOT NULL DROP TABLE dbo.raw_warehouses;
IF OBJECT_ID('dbo.raw_products', 'U') IS NOT NULL DROP TABLE dbo.raw_products;
IF OBJECT_ID('dbo.raw_suppliers', 'U') IS NOT NULL DROP TABLE dbo.raw_suppliers;
IF OBJECT_ID('dbo.raw_carriers', 'U') IS NOT NULL DROP TABLE dbo.raw_carriers;
IF OBJECT_ID('dbo.raw_fx_rates', 'U') IS NOT NULL DROP TABLE dbo.raw_fx_rates;
IF OBJECT_ID('dbo.raw_customer_orders', 'U') IS NOT NULL DROP TABLE dbo.raw_customer_orders;
IF OBJECT_ID('dbo.raw_customer_order_lines', 'U') IS NOT NULL DROP TABLE dbo.raw_customer_order_lines;
IF OBJECT_ID('dbo.raw_shipments', 'U') IS NOT NULL DROP TABLE dbo.raw_shipments;
IF OBJECT_ID('dbo.raw_shipment_lines', 'U') IS NOT NULL DROP TABLE dbo.raw_shipment_lines;
IF OBJECT_ID('dbo.raw_returns', 'U') IS NOT NULL DROP TABLE dbo.raw_returns;
IF OBJECT_ID('dbo.raw_purchase_orders', 'U') IS NOT NULL DROP TABLE dbo.raw_purchase_orders;
IF OBJECT_ID('dbo.raw_purchase_order_lines', 'U') IS NOT NULL DROP TABLE dbo.raw_purchase_order_lines;
IF OBJECT_ID('dbo.raw_goods_receipts', 'U') IS NOT NULL DROP TABLE dbo.raw_goods_receipts;
IF OBJECT_ID('dbo.raw_inventory_snapshots', 'U') IS NOT NULL DROP TABLE dbo.raw_inventory_snapshots;
IF OBJECT_ID('dbo.raw_demand_forecast', 'U') IS NOT NULL DROP TABLE dbo.raw_demand_forecast;
IF OBJECT_ID('dbo.raw_production_orders', 'U') IS NOT NULL DROP TABLE dbo.raw_production_orders;
IF OBJECT_ID('dbo.raw_downtime_events', 'U') IS NOT NULL DROP TABLE dbo.raw_downtime_events;
GO

-- 0.3 Create the raw tables
-- Every column is text here. Why: some dates are in different formats, so I convert them in Section 2.
CREATE TABLE dbo.raw_warehouses (
    warehouse_id VARCHAR(100), warehouse_name VARCHAR(100), region_id VARCHAR(100),
    city VARCHAR(100), location_type VARCHAR(100), capacity_units VARCHAR(100),
    daily_throughput_capacity VARCHAR(100), status VARCHAR(100)
);

CREATE TABLE dbo.raw_products (
    product_id VARCHAR(100), product_name VARCHAR(100), category VARCHAR(100),
    subcategory VARCHAR(100), uom VARCHAR(100), standard_cost_aud VARCHAR(100),
    reorder_point VARCHAR(100), safety_stock VARCHAR(100), standard_lead_time_days VARCHAR(100),
    status VARCHAR(100)
);

CREATE TABLE dbo.raw_suppliers (
    supplier_id VARCHAR(100), supplier_name VARCHAR(100), country VARCHAR(100),
    supplier_category VARCHAR(100), risk_score VARCHAR(100), payment_terms VARCHAR(100),
    status VARCHAR(100)
);

CREATE TABLE dbo.raw_carriers (
    carrier_id VARCHAR(100), carrier_name VARCHAR(100), mode VARCHAR(100),
    target_otif_rate VARCHAR(100)
);

CREATE TABLE dbo.raw_fx_rates (
    rate_date VARCHAR(100), currency VARCHAR(100), aud_per_currency VARCHAR(100)
);

CREATE TABLE dbo.raw_customer_orders (
    sales_order_id VARCHAR(100), customer_id VARCHAR(100), customer_segment VARCHAR(100),
    warehouse_id VARCHAR(100), order_date VARCHAR(100), requested_delivery_date VARCHAR(100),
    order_status VARCHAR(100), order_priority VARCHAR(100)
);

CREATE TABLE dbo.raw_customer_order_lines (
    sales_order_id VARCHAR(100), line_no VARCHAR(100), product_id VARCHAR(100),
    ordered_qty VARCHAR(100), unit_sell_price_aud VARCHAR(100), discount_pct VARCHAR(100)
);

CREATE TABLE dbo.raw_shipments (
    shipment_id VARCHAR(100), sales_order_id VARCHAR(100), carrier_id VARCHAR(100),
    warehouse_id VARCHAR(100), ship_date VARCHAR(100), actual_delivery_date VARCHAR(100),
    requested_delivery_date VARCHAR(100), freight_cost_aud VARCHAR(100),
    shipment_status VARCHAR(100), mode VARCHAR(100)
);

CREATE TABLE dbo.raw_shipment_lines (
    shipment_id VARCHAR(100), sales_order_id VARCHAR(100), line_no VARCHAR(100),
    product_id VARCHAR(100), shipped_qty VARCHAR(100)
);

CREATE TABLE dbo.raw_returns (
    return_id VARCHAR(100), sales_order_id VARCHAR(100), shipment_id VARCHAR(100),
    product_id VARCHAR(100), return_date VARCHAR(100), return_qty VARCHAR(100),
    return_reason VARCHAR(100), disposition VARCHAR(100)
);

CREATE TABLE dbo.raw_purchase_orders (
    po_id VARCHAR(100), supplier_id VARCHAR(100), warehouse_id VARCHAR(100),
    po_date VARCHAR(100), currency VARCHAR(100), po_status VARCHAR(100),
    contract_id VARCHAR(100), buyer VARCHAR(100)
);

CREATE TABLE dbo.raw_purchase_order_lines (
    po_id VARCHAR(100), line_no VARCHAR(100), product_id VARCHAR(100), ordered_qty VARCHAR(100),
    unit_price VARCHAR(100), expected_delivery_date VARCHAR(100),
    contract_compliant_flag VARCHAR(100)
);

CREATE TABLE dbo.raw_goods_receipts (
    receipt_id VARCHAR(100), po_id VARCHAR(100), line_no VARCHAR(100), product_id VARCHAR(100),
    receipt_date VARCHAR(100), received_qty VARCHAR(100), rejected_qty VARCHAR(100),
    receipt_status VARCHAR(100)
);

CREATE TABLE dbo.raw_inventory_snapshots (
    snapshot_date VARCHAR(100), warehouse_id VARCHAR(100), product_id VARCHAR(100),
    on_hand_qty VARCHAR(100), reserved_qty VARCHAR(100), inbound_qty VARCHAR(100),
    last_movement_date VARCHAR(100), unit_cost_aud VARCHAR(100)
);

CREATE TABLE dbo.raw_demand_forecast (
    forecast_month VARCHAR(100), warehouse_id VARCHAR(100), product_id VARCHAR(100),
    forecast_qty VARCHAR(100), forecast_version VARCHAR(100)
);

CREATE TABLE dbo.raw_production_orders (
    production_order_id VARCHAR(100), product_id VARCHAR(100), warehouse_id VARCHAR(100),
    planned_start_date VARCHAR(100), actual_start_date VARCHAR(100),
    actual_finish_date VARCHAR(100), planned_qty VARCHAR(100), actual_good_qty VARCHAR(100),
    scrap_qty VARCHAR(100), status VARCHAR(100)
);

CREATE TABLE dbo.raw_downtime_events (
    downtime_id VARCHAR(100), production_order_id VARCHAR(100), event_date VARCHAR(100),
    downtime_reason VARCHAR(100), downtime_minutes VARCHAR(100)
);

GO

-- 0.4 Load the CSV files
-- Press Ctrl + H and replace C:\SCIS_DATA\ with your own folder.
BULK INSERT dbo.raw_warehouses FROM 'C:\SCIS_DATA\warehouses.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001');
BULK INSERT dbo.raw_products FROM 'C:\SCIS_DATA\products.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001');
BULK INSERT dbo.raw_suppliers FROM 'C:\SCIS_DATA\suppliers.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001');
BULK INSERT dbo.raw_carriers FROM 'C:\SCIS_DATA\carriers.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001');
BULK INSERT dbo.raw_fx_rates FROM 'C:\SCIS_DATA\fx_rates.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001');
BULK INSERT dbo.raw_customer_orders FROM 'C:\SCIS_DATA\customer_orders.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001');
BULK INSERT dbo.raw_customer_order_lines FROM 'C:\SCIS_DATA\customer_order_lines.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001');
BULK INSERT dbo.raw_shipments FROM 'C:\SCIS_DATA\shipments.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001');
BULK INSERT dbo.raw_shipment_lines FROM 'C:\SCIS_DATA\shipment_lines.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001');
BULK INSERT dbo.raw_returns FROM 'C:\SCIS_DATA\returns.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001');
BULK INSERT dbo.raw_purchase_orders FROM 'C:\SCIS_DATA\purchase_orders.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001');
BULK INSERT dbo.raw_purchase_order_lines FROM 'C:\SCIS_DATA\purchase_order_lines.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001');
BULK INSERT dbo.raw_goods_receipts FROM 'C:\SCIS_DATA\goods_receipts.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001');
BULK INSERT dbo.raw_inventory_snapshots FROM 'C:\SCIS_DATA\inventory_snapshots.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001');
BULK INSERT dbo.raw_demand_forecast FROM 'C:\SCIS_DATA\demand_forecast.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001');
BULK INSERT dbo.raw_production_orders FROM 'C:\SCIS_DATA\production_orders.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001');
BULK INSERT dbo.raw_downtime_events FROM 'C:\SCIS_DATA\downtime_events.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001');
GO

-- 0.5 Check the row counts
-- Result: 159,322 rows in total across the 17 tables
SELECT 'warehouses' AS table_name, COUNT(*) AS total_rows FROM dbo.raw_warehouses
UNION ALL
SELECT 'products' AS table_name, COUNT(*) AS total_rows FROM dbo.raw_products
UNION ALL
SELECT 'suppliers' AS table_name, COUNT(*) AS total_rows FROM dbo.raw_suppliers
UNION ALL
SELECT 'carriers' AS table_name, COUNT(*) AS total_rows FROM dbo.raw_carriers
UNION ALL
SELECT 'fx_rates' AS table_name, COUNT(*) AS total_rows FROM dbo.raw_fx_rates
UNION ALL
SELECT 'customer_orders' AS table_name, COUNT(*) AS total_rows FROM dbo.raw_customer_orders
UNION ALL
SELECT 'customer_order_lines' AS table_name, COUNT(*) AS total_rows FROM dbo.raw_customer_order_lines
UNION ALL
SELECT 'shipments' AS table_name, COUNT(*) AS total_rows FROM dbo.raw_shipments
UNION ALL
SELECT 'shipment_lines' AS table_name, COUNT(*) AS total_rows FROM dbo.raw_shipment_lines
UNION ALL
SELECT 'returns' AS table_name, COUNT(*) AS total_rows FROM dbo.raw_returns
UNION ALL
SELECT 'purchase_orders' AS table_name, COUNT(*) AS total_rows FROM dbo.raw_purchase_orders
UNION ALL
SELECT 'purchase_order_lines' AS table_name, COUNT(*) AS total_rows FROM dbo.raw_purchase_order_lines
UNION ALL
SELECT 'goods_receipts' AS table_name, COUNT(*) AS total_rows FROM dbo.raw_goods_receipts
UNION ALL
SELECT 'inventory_snapshots' AS table_name, COUNT(*) AS total_rows FROM dbo.raw_inventory_snapshots
UNION ALL
SELECT 'demand_forecast' AS table_name, COUNT(*) AS total_rows FROM dbo.raw_demand_forecast
UNION ALL
SELECT 'production_orders' AS table_name, COUNT(*) AS total_rows FROM dbo.raw_production_orders
UNION ALL
SELECT 'downtime_events' AS table_name, COUNT(*) AS total_rows FROM dbo.raw_downtime_events
ORDER BY total_rows DESC;


-- ============================================================
-- SECTION 1 - DATA QUALITY AND PROFILING
-- ============================================================
-- Problem: If the data is wrong, the answers will be wrong. What is broken in it?
-- I only look at the data here. Nothing is changed until Section 2.

-- 1.1 Look for rows that are repeated
-- Result: 20 order lines and 10 goods receipts are repeated
SELECT 'customer_order_lines' AS table_name, COUNT(*) AS repeated_keys
FROM (
    SELECT sales_order_id, line_no
    FROM dbo.raw_customer_order_lines
    GROUP BY sales_order_id, line_no
    HAVING COUNT(*) > 1
) AS t
UNION ALL
SELECT 'goods_receipts' AS table_name, COUNT(*) AS repeated_keys
FROM (
    SELECT receipt_id
    FROM dbo.raw_goods_receipts
    GROUP BY receipt_id
    HAVING COUNT(*) > 1
) AS t;

-- 1.2 Look for warehouses and products that are not in the main lists
-- Result: 4 orders use warehouse W99 and 4 stock rows use product P9999
SELECT 'Unknown warehouse' AS problem, COUNT(*) AS total_rows
FROM dbo.raw_customer_orders AS o
LEFT JOIN dbo.raw_warehouses AS w
    ON o.warehouse_id = w.warehouse_id
WHERE w.warehouse_id IS NULL
UNION ALL
SELECT 'Unknown product' AS problem, COUNT(*) AS total_rows
FROM dbo.raw_inventory_snapshots AS i
LEFT JOIN dbo.raw_products AS p
    ON i.product_id = p.product_id
WHERE p.product_id IS NULL;

-- 1.3 Look for negative amounts where they make no sense
-- Result: 9 stock rows and 8 purchase lines are negative
SELECT 'Negative stock' AS problem, COUNT(*) AS total_rows
FROM dbo.raw_inventory_snapshots
WHERE CAST(on_hand_qty AS INT) < 0
UNION ALL
SELECT 'Negative purchase quantity' AS problem, COUNT(*) AS total_rows
FROM dbo.raw_purchase_order_lines
WHERE CAST(ordered_qty AS INT) < 0;

-- 1.4 Look for missing values in the columns I need
-- Result: 5 product costs, 8 purchase prices and 6 received quantities are missing
SELECT 'Product cost' AS missing_value, COUNT(*) AS total_rows
FROM dbo.raw_products
WHERE standard_cost_aud IS NULL
UNION ALL
SELECT 'Purchase price' AS missing_value, COUNT(*) AS total_rows
FROM dbo.raw_purchase_order_lines
WHERE unit_price IS NULL
UNION ALL
SELECT 'Received quantity' AS missing_value, COUNT(*) AS total_rows
FROM dbo.raw_goods_receipts
WHERE received_qty IS NULL;

-- 1.5 Look for dates written in a different format
-- Result: 12 expected dates are dd/mm/yyyy and 8 receipt dates are mm/dd/yyyy
SELECT 'Expected delivery date' AS date_column, COUNT(*) AS total_rows
FROM dbo.raw_purchase_order_lines
WHERE expected_delivery_date LIKE '%/%'
UNION ALL
SELECT 'Receipt date' AS date_column, COUNT(*) AS total_rows
FROM dbo.raw_goods_receipts
WHERE receipt_date LIKE '%/%';

-- 1.6 Look for shipments that were delivered before they were sent
-- Result: 538 of the 5,777 delivered shipments have impossible dates
SELECT COUNT(*) AS delivered_before_sent
FROM dbo.raw_shipments
WHERE shipment_status = 'Delivered'
  AND CAST(actual_delivery_date AS DATE) < CAST(ship_date AS DATE);

-- 1.7 Check the order status spelling
-- Result: 15 orders have extra spaces and small letters
SELECT order_status, COUNT(*) AS total_rows
FROM dbo.raw_customer_orders
WHERE DATALENGTH(order_status) != DATALENGTH(TRIM(order_status))
GROUP BY order_status;

-- 1.8 Check if the receipt status can be trusted
-- Result: 3,567 receipts say Rejected, but only 608 of them have a rejected quantity
-- Why it matters: I use the rejected quantity and not the status.
SELECT
    receipt_status,
    COUNT(*) AS total_receipts,
    SUM(CASE WHEN CAST(rejected_qty AS INT) > 0 THEN 1 ELSE 0 END) AS receipts_with_rejects
FROM (SELECT DISTINCT * FROM dbo.raw_goods_receipts) AS t
GROUP BY receipt_status
ORDER BY total_receipts DESC;

-- 1.9 Check if cancelled purchase orders were still received
-- Result: 1,022 of the 1,072 cancelled purchase orders have goods receipts
-- Why it matters: I use the receipts and not the PO status.
SELECT COUNT(DISTINCT po.po_id) AS cancelled_but_received
FROM dbo.raw_purchase_orders AS po
INNER JOIN dbo.raw_goods_receipts AS gr
    ON po.po_id = gr.po_id
WHERE po.po_status = 'Cancelled';

-- 1.10 Look for products where the reorder point is lower than the safety stock
-- Result: 30 of the 150 products
SELECT COUNT(*) AS reorder_below_safety
FROM dbo.raw_products
WHERE CAST(reorder_point AS INT) < CAST(safety_stock AS INT);


-- ============================================================
-- SECTION 2 - DATA CLEANING AND TRANSFORMATION
-- ============================================================
-- Problem: The raw data has repeated rows, mixed dates and bad values. How do I make it safe to use?

-- ------------------------------------------------------------
-- PART A - CLEAN THE DATA AND LOAD IT INTO NEW TABLES
-- ------------------------------------------------------------
-- Why new tables: the raw tables stay untouched, so I can always check back.

-- 2.1 Drop the old clean tables so this section can be run again
IF OBJECT_ID('dbo.warehouses', 'U') IS NOT NULL DROP TABLE dbo.warehouses;
IF OBJECT_ID('dbo.products', 'U') IS NOT NULL DROP TABLE dbo.products;
IF OBJECT_ID('dbo.suppliers', 'U') IS NOT NULL DROP TABLE dbo.suppliers;
IF OBJECT_ID('dbo.carriers', 'U') IS NOT NULL DROP TABLE dbo.carriers;
IF OBJECT_ID('dbo.fx_rates', 'U') IS NOT NULL DROP TABLE dbo.fx_rates;
IF OBJECT_ID('dbo.orders', 'U') IS NOT NULL DROP TABLE dbo.orders;
IF OBJECT_ID('dbo.order_lines', 'U') IS NOT NULL DROP TABLE dbo.order_lines;
IF OBJECT_ID('dbo.shipments', 'U') IS NOT NULL DROP TABLE dbo.shipments;
IF OBJECT_ID('dbo.returned_goods', 'U') IS NOT NULL DROP TABLE dbo.returned_goods;
IF OBJECT_ID('dbo.purchases', 'U') IS NOT NULL DROP TABLE dbo.purchases;
IF OBJECT_ID('dbo.inventory', 'U') IS NOT NULL DROP TABLE dbo.inventory;
IF OBJECT_ID('dbo.forecast', 'U') IS NOT NULL DROP TABLE dbo.forecast;
IF OBJECT_ID('dbo.production', 'U') IS NOT NULL DROP TABLE dbo.production;
IF OBJECT_ID('dbo.downtime', 'U') IS NOT NULL DROP TABLE dbo.downtime;
GO

-- 2.2 Warehouses, carriers and exchange rates
SELECT warehouse_id, warehouse_name, city, location_type
INTO dbo.warehouses
FROM dbo.raw_warehouses;

SELECT carrier_id, carrier_name,
    CAST(target_otif_rate AS DECIMAL(5,3)) AS target_otif_rate
INTO dbo.carriers
FROM dbo.raw_carriers;

SELECT CAST(rate_date AS DATE) AS rate_date, currency,
    CAST(aud_per_currency AS DECIMAL(10,4)) AS aud_per_currency
INTO dbo.fx_rates
FROM dbo.raw_fx_rates;
GO

-- 2.3 Products
-- The category has extra spaces and small letters on some rows, so I fix the spelling.
SELECT
    product_id,
    product_name,
    CASE
        WHEN LOWER(TRIM(category)) = 'packaging' THEN 'Packaging'
        WHEN LOWER(TRIM(category)) = 'mechanical' THEN 'Mechanical'
        WHEN LOWER(TRIM(category)) = 'chemicals' THEN 'Chemicals'
        WHEN LOWER(TRIM(category)) = 'consumables' THEN 'Consumables'
        WHEN LOWER(TRIM(category)) = 'electronics' THEN 'Electronics'
        WHEN LOWER(TRIM(category)) = 'finished goods' THEN 'Finished Goods'
    END AS category,
    CAST(standard_cost_aud AS DECIMAL(10,2)) AS standard_cost_aud,
    CAST(reorder_point AS INT) AS reorder_point,
    CAST(safety_stock AS INT) AS safety_stock
INTO dbo.products
FROM dbo.raw_products;
GO

-- 2.4 Suppliers
SELECT
    supplier_id,
    TRIM(supplier_name) AS supplier_name,
    supplier_category,
    CAST(risk_score AS DECIMAL(4,1)) AS risk_score
INTO dbo.suppliers
FROM dbo.raw_suppliers;
GO

-- 2.5 Customer orders
SELECT
    sales_order_id,
    customer_id,
    customer_segment,
    warehouse_id,
    CAST(order_date AS DATE) AS order_date,
    CAST(requested_delivery_date AS DATE) AS requested_delivery_date,
    order_priority,
    CASE
        WHEN LOWER(TRIM(order_status)) = 'delivered' THEN 'Delivered'
        WHEN LOWER(TRIM(order_status)) = 'shipped' THEN 'Shipped'
        WHEN LOWER(TRIM(order_status)) = 'open' THEN 'Open'
        WHEN LOWER(TRIM(order_status)) = 'backordered' THEN 'Backordered'
        WHEN LOWER(TRIM(order_status)) = 'cancelled' THEN 'Cancelled'
    END AS order_status
INTO dbo.orders
FROM dbo.raw_customer_orders;
GO

-- 2.6 Order lines
-- ROW_NUMBER finds the 20 repeated lines and I keep only the first one.
-- I also bring in the shipped quantity, so each line shows what was ordered and what was sent.
WITH line_cte AS
(
    SELECT *,
        ROW_NUMBER() OVER (PARTITION BY sales_order_id, line_no ORDER BY product_id) AS row_num
    FROM dbo.raw_customer_order_lines
)
SELECT
    l.sales_order_id,
    CAST(l.line_no AS INT) AS line_no,
    l.product_id,
    CAST(l.ordered_qty AS INT) AS ordered_qty,
    CAST(s.shipped_qty AS INT) AS shipped_qty,
    CAST(l.unit_sell_price_aud AS DECIMAL(10,2)) AS unit_price,
    CAST(l.discount_pct AS DECIMAL(4,2)) AS discount_pct
INTO dbo.order_lines
FROM line_cte AS l
LEFT JOIN dbo.raw_shipment_lines AS s
    ON l.sales_order_id = s.sales_order_id
    AND l.line_no = s.line_no
WHERE l.row_num = 1;
GO

-- 2.7 Shipments and returns
SELECT
    shipment_id,
    sales_order_id,
    carrier_id,
    warehouse_id,
    mode AS transport_mode,
    shipment_status,
    CAST(ship_date AS DATE) AS ship_date,
    CAST(actual_delivery_date AS DATE) AS delivery_date,
    CAST(requested_delivery_date AS DATE) AS requested_delivery_date,
    CAST(freight_cost_aud AS DECIMAL(10,2)) AS freight_cost
INTO dbo.shipments
FROM dbo.raw_shipments;

SELECT return_id, shipment_id, product_id, return_reason,
    CAST(return_date AS DATE) AS return_date,
    CAST(return_qty AS INT) AS return_qty
INTO dbo.returned_goods
FROM dbo.raw_returns;
GO

-- 2.8 Purchases
-- This joins the purchase order, its lines and its goods receipt into one row for each line.
-- SELECT DISTINCT removes the 10 repeated receipts.
-- Style 103 is dd/mm/yyyy and style 101 is mm/dd/yyyy.
-- Negative order quantities become null, because I cannot know the right number.
SELECT
    l.po_id,
    CAST(l.line_no AS INT) AS line_no,
    l.product_id,
    po.supplier_id,
    po.warehouse_id,
    CAST(po.po_date AS DATE) AS po_date,
    po.currency,
    l.contract_compliant_flag,
    CASE
        WHEN CAST(l.ordered_qty AS INT) > 0 THEN CAST(l.ordered_qty AS INT)
    END AS ordered_qty,
    CAST(l.unit_price AS DECIMAL(10,2)) AS unit_price,
    CASE
        WHEN l.expected_delivery_date LIKE '%/%' THEN CONVERT(DATE, l.expected_delivery_date, 103)
        ELSE CONVERT(DATE, l.expected_delivery_date, 23)
    END AS expected_date,
    CASE
        WHEN gr.receipt_date LIKE '%/%' THEN CONVERT(DATE, gr.receipt_date, 101)
        ELSE CONVERT(DATE, gr.receipt_date, 23)
    END AS receipt_date,
    CAST(gr.received_qty AS DECIMAL(10,2)) AS received_qty,
    CAST(gr.rejected_qty AS INT) AS rejected_qty,
    (
        SELECT TOP 1 f.aud_per_currency
        FROM dbo.fx_rates AS f
        WHERE f.currency = po.currency
          AND f.rate_date <= CAST(po.po_date AS DATE)
        ORDER BY f.rate_date DESC
    ) AS fx_rate
INTO dbo.purchases
FROM dbo.raw_purchase_order_lines AS l
INNER JOIN dbo.raw_purchase_orders AS po
    ON l.po_id = po.po_id
LEFT JOIN (SELECT DISTINCT * FROM dbo.raw_goods_receipts) AS gr
    ON l.po_id = gr.po_id
    AND l.line_no = gr.line_no;
GO

-- 2.9 Inventory
-- I leave out the 4 rows with an unknown product and the 9 rows with negative stock.
SELECT
    CAST(i.snapshot_date AS DATE) AS snapshot_date,
    i.warehouse_id,
    i.product_id,
    CAST(i.on_hand_qty AS INT) AS on_hand_qty,
    CAST(i.last_movement_date AS DATE) AS last_movement_date,
    CAST(i.unit_cost_aud AS DECIMAL(10,2)) AS unit_cost
INTO dbo.inventory
FROM dbo.raw_inventory_snapshots AS i
INNER JOIN dbo.products AS p
    ON i.product_id = p.product_id
WHERE CAST(i.on_hand_qty AS INT) >= 0;
GO

-- 2.10 Forecast, production and downtime
SELECT CAST(forecast_month AS DATE) AS forecast_month, warehouse_id, product_id,
    CAST(forecast_qty AS INT) AS forecast_qty
INTO dbo.forecast
FROM dbo.raw_demand_forecast;

SELECT production_order_id, product_id, status AS production_status,
    CAST(planned_start_date AS DATE) AS planned_start_date,
    CAST(actual_start_date AS DATE) AS actual_start_date,
    CAST(planned_qty AS INT) AS planned_qty,
    CAST(actual_good_qty AS INT) AS good_qty,
    CAST(scrap_qty AS INT) AS scrap_qty
INTO dbo.production
FROM dbo.raw_production_orders;

SELECT downtime_id, production_order_id, downtime_reason,
    CAST(downtime_minutes AS INT) AS downtime_minutes
INTO dbo.downtime
FROM dbo.raw_downtime_events;
GO

-- ------------------------------------------------------------
-- PART B - TRANSFORMATION (ADD NEW COLUMNS TO THE CLEAN TABLES)
-- ------------------------------------------------------------
-- Why: I work each rule out once here, so I do not repeat it in every query.

-- 2.11 Add the empty columns
ALTER TABLE dbo.order_lines ADD line_value DECIMAL(15,2);
ALTER TABLE dbo.shipments ADD bad_dates INT, days_late INT, on_time INT;
ALTER TABLE dbo.purchases ADD value_aud DECIMAL(15,2), days_late INT, on_time INT;
ALTER TABLE dbo.inventory ADD stock_value DECIMAL(15,2), days_since_moved INT;
GO

-- 2.12 Order line value after discount
UPDATE dbo.order_lines
SET line_value = ordered_qty * unit_price * (1 - discount_pct);
GO

-- 2.13 Mark the shipments with impossible dates
UPDATE dbo.shipments
SET bad_dates = CASE WHEN delivery_date < ship_date THEN 1 ELSE 0 END;
GO

-- 2.14 Delivery on time (1 = yes, 0 = no)
-- Only delivered shipments with possible dates are measured. The rest stay null.
UPDATE dbo.shipments
SET days_late = DATEDIFF(day, requested_delivery_date, delivery_date),
    on_time = CASE WHEN delivery_date <= requested_delivery_date THEN 1 ELSE 0 END
WHERE shipment_status = 'Delivered'
  AND bad_dates = 0;
GO

-- 2.15 Purchase value in AUD
UPDATE dbo.purchases
SET value_aud = ordered_qty * unit_price * fx_rate;
GO

-- 2.16 Supplier on time (1 = yes, 0 = no)
-- I skip the receipts dated before the purchase order.
UPDATE dbo.purchases
SET days_late = DATEDIFF(day, expected_date, receipt_date),
    on_time = CASE WHEN receipt_date <= expected_date THEN 1 ELSE 0 END
WHERE receipt_date >= po_date;
GO

-- 2.17 Stock value and days since the stock last moved
UPDATE dbo.inventory
SET stock_value = on_hand_qty * unit_cost,
    days_since_moved = DATEDIFF(day, last_movement_date, snapshot_date);
GO

-- ------------------------------------------------------------
-- PART C - CHECK THE TABLES AFTER CLEANING
-- ------------------------------------------------------------

-- 2.18 Compare the rows before and after
-- Result: the only rows removed are 20 order lines and 13 stock rows
-- (the 10 repeated receipts were removed inside the purchases join)
SELECT 'Order lines' AS table_name,
    (SELECT COUNT(*) FROM dbo.raw_customer_order_lines) AS rows_before,
    (SELECT COUNT(*) FROM dbo.order_lines) AS rows_after
UNION ALL
SELECT 'Shipments' AS table_name,
    (SELECT COUNT(*) FROM dbo.raw_shipments) AS rows_before,
    (SELECT COUNT(*) FROM dbo.shipments) AS rows_after
UNION ALL
SELECT 'Purchase lines' AS table_name,
    (SELECT COUNT(*) FROM dbo.raw_purchase_order_lines) AS rows_before,
    (SELECT COUNT(*) FROM dbo.purchases) AS rows_after
UNION ALL
SELECT 'Inventory' AS table_name,
    (SELECT COUNT(*) FROM dbo.raw_inventory_snapshots) AS rows_before,
    (SELECT COUNT(*) FROM dbo.inventory) AS rows_after;

-- 2.19 Check that every purchase found an exchange rate
-- Result: 0 rows
SELECT *
FROM dbo.purchases
WHERE fx_rate IS NULL;


-- ============================================================
-- SECTION 3 - ORDERS AND SALES
-- ============================================================
-- Problem: How much is being ordered, and how much of it is cancelled or waiting?

-- 3.1 Order overview
-- Result: 9,000 orders from 1,200 customers, worth $728.9M
SELECT
    COUNT(DISTINCT o.sales_order_id) AS total_orders,
    COUNT(DISTINCT o.customer_id) AS total_customers,
    SUM(l.ordered_qty) AS total_units,
    SUM(l.line_value) AS total_order_value
FROM dbo.orders AS o
INNER JOIN dbo.order_lines AS l
    ON o.sales_order_id = l.sales_order_id;

-- 3.2 Orders by status
-- Result: backordered and cancelled orders make up 28.75% of the order value
SELECT
    o.order_status,
    COUNT(DISTINCT o.sales_order_id) AS total_orders,
    SUM(l.line_value) AS order_value,
    CAST(SUM(l.line_value) * 100.0 / (SELECT SUM(line_value) FROM dbo.order_lines) AS DECIMAL(5,2)) AS pct_of_value
FROM dbo.orders AS o
INNER JOIN dbo.order_lines AS l
    ON o.sales_order_id = l.sales_order_id
GROUP BY o.order_status
ORDER BY order_value DESC;

-- 3.3 Order value by month
SELECT
    YEAR(o.order_date) AS order_year,
    MONTH(o.order_date) AS order_month,
    COUNT(DISTINCT o.sales_order_id) AS total_orders,
    SUM(l.line_value) AS order_value
FROM dbo.orders AS o
INNER JOIN dbo.order_lines AS l
    ON o.sales_order_id = l.sales_order_id
GROUP BY YEAR(o.order_date), MONTH(o.order_date)
ORDER BY order_year, order_month;

-- 3.4 Order value by customer segment
SELECT
    o.customer_segment,
    COUNT(DISTINCT o.sales_order_id) AS total_orders,
    SUM(l.line_value) AS order_value
FROM dbo.orders AS o
INNER JOIN dbo.order_lines AS l
    ON o.sales_order_id = l.sales_order_id
GROUP BY o.customer_segment
ORDER BY order_value DESC;

-- 3.5 Order value by product category
-- Result: Chemicals is the largest category with 22.33% of the order value
SELECT
    p.category,
    SUM(l.ordered_qty) AS total_units,
    SUM(l.line_value) AS order_value,
    CAST(SUM(l.line_value) * 100.0 / (SELECT SUM(line_value) FROM dbo.order_lines) AS DECIMAL(5,2)) AS pct_of_value
FROM dbo.order_lines AS l
INNER JOIN dbo.products AS p
    ON l.product_id = p.product_id
GROUP BY p.category
ORDER BY order_value DESC;

-- 3.6 The 3 best selling products in each category
WITH product_cte AS
(
    SELECT p.category, p.product_name, SUM(l.line_value) AS order_value
    FROM dbo.order_lines AS l
    INNER JOIN dbo.products AS p
        ON l.product_id = p.product_id
    GROUP BY p.category, p.product_name
),
rank_cte AS
(
    SELECT category, product_name, order_value,
        DENSE_RANK() OVER (PARTITION BY category ORDER BY order_value DESC) AS ranking
    FROM product_cte
)
SELECT *
FROM rank_cte
WHERE ranking <= 3
ORDER BY category, ranking;


-- ============================================================
-- SECTION 4 - DELIVERY PERFORMANCE
-- ============================================================
-- Problem: Are orders delivered on time and in full, and if not, why?

-- 4.1 On time delivery overview
-- Result: 1,529 of 5,239 shipments were on time, which is 29.18%
SELECT
    COUNT(on_time) AS measured_shipments,
    SUM(on_time) AS on_time_shipments,
    CAST(SUM(on_time) * 100.0 / COUNT(on_time) AS DECIMAL(5,2)) AS on_time_pct
FROM dbo.shipments;

-- 4.2 How late are the late ones
-- Result: 3,710 late shipments, 4.55 days late on average and 8 days at most
SELECT
    COUNT(*) AS late_shipments,
    CAST(AVG(days_late * 1.0) AS DECIMAL(5,2)) AS avg_days_late,
    MAX(days_late) AS max_days_late
FROM dbo.shipments
WHERE on_time = 0;

-- 4.3 Why deliveries are late: compare the time customers give with the time we take
-- Result: customers give us 8.95 days, but we take 11.76 days
SELECT
    CAST(AVG(DATEDIFF(day, o.order_date, s.requested_delivery_date) * 1.0) AS DECIMAL(5,2)) AS days_customer_gives,
    CAST(AVG(DATEDIFF(day, o.order_date, s.ship_date) * 1.0) AS DECIMAL(5,2)) AS days_to_ship,
    CAST(AVG(DATEDIFF(day, s.ship_date, s.delivery_date) * 1.0) AS DECIMAL(5,2)) AS days_in_transit,
    CAST(AVG(DATEDIFF(day, o.order_date, s.delivery_date) * 1.0) AS DECIMAL(5,2)) AS total_days_taken
FROM dbo.shipments AS s
INNER JOIN dbo.orders AS o
    ON s.sales_order_id = o.sales_order_id
WHERE s.on_time IS NOT NULL;

-- 4.4 On time delivery by warehouse
SELECT
    w.warehouse_name,
    COUNT(s.on_time) AS measured_shipments,
    CAST(SUM(s.on_time) * 100.0 / COUNT(s.on_time) AS DECIMAL(5,2)) AS on_time_pct
FROM dbo.shipments AS s
INNER JOIN dbo.warehouses AS w
    ON s.warehouse_id = w.warehouse_id
GROUP BY w.warehouse_name
ORDER BY on_time_pct DESC;

-- 4.5 On time delivery by carrier, compared with the target
-- Result: no carrier reaches its target. The best one is at 33.79%
SELECT
    c.carrier_name,
    COUNT(s.on_time) AS measured_shipments,
    CAST(SUM(s.on_time) * 100.0 / COUNT(s.on_time) AS DECIMAL(5,2)) AS on_time_pct,
    CAST(MAX(c.target_otif_rate) * 100 AS DECIMAL(5,2)) AS target_pct
FROM dbo.shipments AS s
INNER JOIN dbo.carriers AS c
    ON s.carrier_id = c.carrier_id
GROUP BY c.carrier_name
ORDER BY on_time_pct DESC;

-- 4.6 On time delivery and freight cost by transport mode
-- Result: Air is 28.07% on time and Road is 29.78%, so changing mode would not help
SELECT
    transport_mode,
    COUNT(*) AS total_shipments,
    CAST(SUM(on_time) * 100.0 / COUNT(on_time) AS DECIMAL(5,2)) AS on_time_pct,
    SUM(freight_cost) AS total_freight,
    CAST(AVG(freight_cost) AS DECIMAL(10,2)) AS avg_freight
FROM dbo.shipments
GROUP BY transport_mode
ORDER BY total_shipments DESC;

-- 4.7 Fill rate: how much of the ordered quantity was shipped
-- Result: 97.77%
SELECT
    SUM(ordered_qty) AS ordered_units,
    SUM(shipped_qty) AS shipped_units,
    CAST(SUM(shipped_qty) * 100.0 / SUM(ordered_qty) AS DECIMAL(5,2)) AS fill_rate_pct
FROM dbo.order_lines
WHERE shipped_qty IS NOT NULL;

-- 4.8 On time in full (OTIF)
-- Step 1 checks if every line was shipped in full. Step 2 joins that to the on time flag.
-- Result: 29.18% on time, 53.24% in full and only 15.19% both
WITH full_cte AS
(
    SELECT sales_order_id,
        MIN(CASE WHEN shipped_qty >= ordered_qty THEN 1 ELSE 0 END) AS in_full
    FROM dbo.order_lines
    GROUP BY sales_order_id
)
SELECT
    COUNT(*) AS measured_orders,
    CAST(SUM(s.on_time) * 100.0 / COUNT(*) AS DECIMAL(5,2)) AS on_time_pct,
    CAST(SUM(f.in_full) * 100.0 / COUNT(*) AS DECIMAL(5,2)) AS in_full_pct,
    CAST(SUM(s.on_time * f.in_full) * 100.0 / COUNT(*) AS DECIMAL(5,2)) AS otif_pct
FROM dbo.shipments AS s
INNER JOIN full_cte AS f
    ON s.sales_order_id = f.sales_order_id
WHERE s.on_time IS NOT NULL;


-- ============================================================
-- SECTION 5 - SUPPLIERS AND PURCHASING
-- ============================================================
-- Problem: Are suppliers delivering to us on time?

-- 5.1 Purchasing overview
-- Result: 6,500 purchase orders from 60 suppliers, worth $1.99B
SELECT
    COUNT(DISTINCT po_id) AS total_purchase_orders,
    COUNT(DISTINCT supplier_id) AS total_suppliers,
    SUM(value_aud) AS total_value_aud
FROM dbo.purchases;

-- 5.2 Supplier on time overview
-- Result: 28.55% on time, and receipts arrive 4.99 days after the expected date on average
SELECT
    COUNT(on_time) AS measured_receipts,
    CAST(SUM(on_time) * 100.0 / COUNT(on_time) AS DECIMAL(5,2)) AS on_time_pct,
    CAST(AVG(days_late * 1.0) AS DECIMAL(5,2)) AS avg_days_late
FROM dbo.purchases;

-- 5.3 The 10 suppliers with the lowest on time rate
-- Result: Summit Supply 24 is the lowest at 23.43%
SELECT TOP 10
    s.supplier_name,
    COUNT(p.on_time) AS measured_receipts,
    CAST(SUM(p.on_time) * 100.0 / COUNT(p.on_time) AS DECIMAL(5,2)) AS on_time_pct,
    CAST(AVG(p.days_late * 1.0) AS DECIMAL(5,2)) AS avg_days_late,
    SUM(p.value_aud) AS value_aud
FROM dbo.purchases AS p
INNER JOIN dbo.suppliers AS s
    ON p.supplier_id = s.supplier_id
GROUP BY s.supplier_name
ORDER BY on_time_pct;

-- 5.4 Supplier results by supplier category
-- Result: Strategic suppliers are the lowest at 25.09%
SELECT
    s.supplier_category,
    COUNT(p.on_time) AS measured_receipts,
    CAST(SUM(p.on_time) * 100.0 / COUNT(p.on_time) AS DECIMAL(5,2)) AS on_time_pct,
    CAST(SUM(p.rejected_qty) * 100.0 / SUM(p.received_qty) AS DECIMAL(5,2)) AS rejected_pct
FROM dbo.purchases AS p
INNER JOIN dbo.suppliers AS s
    ON p.supplier_id = s.supplier_id
GROUP BY s.supplier_category
ORDER BY on_time_pct;

-- 5.5 Purchases that do not follow a contract
-- Result: 24.75% of the purchase value does not follow a contract
SELECT
    contract_compliant_flag,
    COUNT(*) AS total_lines,
    SUM(value_aud) AS value_aud,
    CAST(SUM(value_aud) * 100.0 / (SELECT SUM(value_aud) FROM dbo.purchases) AS DECIMAL(5,2)) AS pct_of_value
FROM dbo.purchases
GROUP BY contract_compliant_flag
ORDER BY value_aud DESC;

-- 5.6 Purchase value by currency
SELECT
    currency,
    COUNT(*) AS total_lines,
    SUM(value_aud) AS value_aud
FROM dbo.purchases
GROUP BY currency
ORDER BY value_aud DESC;


-- ============================================================
-- SECTION 6 - INVENTORY
-- ============================================================
-- Problem: Where is stock running out, and where is money stuck in stock?
-- Stock is counted every week. I use the last count (24 June 2026) for the current position.

-- 6.1 Current stock position
-- Result: 550 positions worth $26.7M, with 46 out of stock and 147 below safety stock
SELECT
    COUNT(*) AS stock_positions,
    SUM(i.stock_value) AS stock_value,
    SUM(CASE WHEN i.on_hand_qty = 0 THEN 1 ELSE 0 END) AS out_of_stock,
    SUM(CASE WHEN i.on_hand_qty < p.safety_stock THEN 1 ELSE 0 END) AS below_safety_stock
FROM dbo.inventory AS i
INNER JOIN dbo.products AS p
    ON i.product_id = p.product_id
WHERE i.snapshot_date = (SELECT MAX(snapshot_date) FROM dbo.inventory);

-- 6.2 Current stock position by warehouse
-- Result: Perth Plant is the worst, with 34.55% of its positions below safety stock
SELECT
    w.warehouse_name,
    COUNT(*) AS stock_positions,
    SUM(i.stock_value) AS stock_value,
    CAST(SUM(CASE WHEN i.on_hand_qty < p.safety_stock THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS DECIMAL(5,2)) AS pct_below_safety
FROM dbo.inventory AS i
INNER JOIN dbo.products AS p
    ON i.product_id = p.product_id
INNER JOIN dbo.warehouses AS w
    ON i.warehouse_id = w.warehouse_id
WHERE i.snapshot_date = (SELECT MAX(snapshot_date) FROM dbo.inventory)
GROUP BY w.warehouse_name
ORDER BY pct_below_safety DESC;

-- 6.3 How long the stock has been sitting still
-- Result: 165 positions worth $8.03M have not moved for over 180 days
WITH age_cte AS
(
    SELECT stock_value, days_since_moved,
        CASE
            WHEN days_since_moved <= 30 THEN '0-30 days'
            WHEN days_since_moved <= 90 THEN '31-90 days'
            WHEN days_since_moved <= 180 THEN '91-180 days'
            ELSE 'Over 180 days'
        END AS age_band
    FROM dbo.inventory
    WHERE snapshot_date = (SELECT MAX(snapshot_date) FROM dbo.inventory)
)
SELECT
    age_band,
    COUNT(*) AS stock_positions,
    SUM(stock_value) AS stock_value
FROM age_cte
GROUP BY age_band
ORDER BY MIN(days_since_moved);

-- 6.4 The 10 most valuable stock positions that have not moved for over 180 days
SELECT TOP 10
    w.warehouse_name,
    p.product_name,
    i.on_hand_qty,
    i.stock_value,
    i.days_since_moved
FROM dbo.inventory AS i
INNER JOIN dbo.products AS p
    ON i.product_id = p.product_id
INNER JOIN dbo.warehouses AS w
    ON i.warehouse_id = w.warehouse_id
WHERE i.snapshot_date = (SELECT MAX(snapshot_date) FROM dbo.inventory)
  AND i.days_since_moved > 180
ORDER BY i.stock_value DESC;

-- 6.5 Out of stock rate over time
-- Result: it stays between 6.82% and 8.91% every month, so it is a constant problem
SELECT
    YEAR(snapshot_date) AS stock_year,
    MONTH(snapshot_date) AS stock_month,
    COUNT(*) AS stock_counts,
    CAST(SUM(CASE WHEN on_hand_qty = 0 THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS DECIMAL(5,2)) AS out_of_stock_pct
FROM dbo.inventory
GROUP BY YEAR(snapshot_date), MONTH(snapshot_date)
ORDER BY stock_year, stock_month;


-- ============================================================
-- SECTION 7 - DEMAND AND FORECAST
-- ============================================================
-- Problem: Can we trust the forecast?

-- 7.1 Put the forecast and the real demand side by side
-- I group demand to one row for each month, warehouse and product first, so it matches the forecast.
-- Cancelled orders are not counted as demand.
IF OBJECT_ID('dbo.forecast_check', 'U') IS NOT NULL DROP TABLE dbo.forecast_check;
GO

WITH demand_cte AS
(
    SELECT
        YEAR(o.order_date) AS order_year,
        MONTH(o.order_date) AS order_month,
        o.warehouse_id,
        l.product_id,
        SUM(l.ordered_qty) AS actual_qty
    FROM dbo.orders AS o
    INNER JOIN dbo.order_lines AS l
        ON o.sales_order_id = l.sales_order_id
    WHERE o.order_status != 'Cancelled'
    GROUP BY YEAR(o.order_date), MONTH(o.order_date), o.warehouse_id, l.product_id
)
SELECT
    f.forecast_month,
    f.warehouse_id,
    f.product_id,
    f.forecast_qty,
    COALESCE(d.actual_qty, 0) AS actual_qty,
    ABS(f.forecast_qty - COALESCE(d.actual_qty, 0)) AS error_qty
INTO dbo.forecast_check
FROM dbo.forecast AS f
LEFT JOIN demand_cte AS d
    ON YEAR(f.forecast_month) = d.order_year
    AND MONTH(f.forecast_month) = d.order_month
    AND f.warehouse_id = d.warehouse_id
    AND f.product_id = d.product_id;
GO

-- 7.2 Forecast overview
-- Result: the forecast is 14.23% too low and the error is 67.50% of real demand
SELECT
    SUM(forecast_qty) AS forecast_units,
    SUM(actual_qty) AS actual_units,
    CAST((SUM(forecast_qty) - SUM(actual_qty)) * 100.0 / SUM(actual_qty) AS DECIMAL(6,2)) AS difference_pct,
    CAST(SUM(error_qty) * 100.0 / SUM(actual_qty) AS DECIMAL(6,2)) AS error_pct
FROM dbo.forecast_check;

-- 7.3 Forecast error by product category
SELECT
    p.category,
    SUM(f.forecast_qty) AS forecast_units,
    SUM(f.actual_qty) AS actual_units,
    CAST(SUM(f.error_qty) * 100.0 / SUM(f.actual_qty) AS DECIMAL(6,2)) AS error_pct
FROM dbo.forecast_check AS f
INNER JOIN dbo.products AS p
    ON f.product_id = p.product_id
GROUP BY p.category
ORDER BY error_pct DESC;

-- 7.4 Demand by month compared with the month before
WITH monthly_cte AS
(
    SELECT YEAR(o.order_date) AS order_year, MONTH(o.order_date) AS order_month,
        SUM(l.ordered_qty) AS total_units
    FROM dbo.orders AS o
    INNER JOIN dbo.order_lines AS l
        ON o.sales_order_id = l.sales_order_id
    WHERE o.order_status != 'Cancelled'
    GROUP BY YEAR(o.order_date), MONTH(o.order_date)
),
previous_cte AS
(
    SELECT order_year, order_month, total_units,
        LAG(total_units) OVER (ORDER BY order_year, order_month) AS previous_month
    FROM monthly_cte
)
SELECT order_year, order_month, total_units, previous_month,
    CAST((total_units - previous_month) * 100.0 / previous_month AS DECIMAL(6,2)) AS change_pct
FROM previous_cte
ORDER BY order_year, order_month;


-- ============================================================
-- SECTION 8 - PRODUCTION AND RETURNS
-- ============================================================
-- Problem: Is production making what was planned, and why do customers send goods back?

-- 8.1 Production overview (completed orders only)
-- Result: 89.30% of the plan was made, with 3.58% scrap
SELECT
    COUNT(*) AS completed_orders,
    SUM(planned_qty) AS planned_units,
    SUM(good_qty) AS good_units,
    CAST(SUM(good_qty) * 100.0 / SUM(planned_qty) AS DECIMAL(5,2)) AS plan_met_pct,
    CAST(SUM(scrap_qty) * 100.0 / SUM(good_qty + scrap_qty) AS DECIMAL(5,2)) AS scrap_pct
FROM dbo.production
WHERE production_status = 'Completed';

-- 8.2 Production orders that started late
-- Result: 1,225 of 1,800 orders started late, which is 68.06%
SELECT
    COUNT(*) AS total_orders,
    SUM(CASE WHEN actual_start_date > planned_start_date THEN 1 ELSE 0 END) AS started_late,
    CAST(SUM(CASE WHEN actual_start_date > planned_start_date THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS DECIMAL(5,2)) AS started_late_pct
FROM dbo.production;

-- 8.3 Downtime by reason
-- Result: the five reasons are almost equal, so there is no single cause
SELECT
    downtime_reason,
    COUNT(*) AS total_events,
    CAST(SUM(downtime_minutes) / 60.0 AS DECIMAL(10,1)) AS total_hours,
    CAST(SUM(downtime_minutes) * 100.0 / (SELECT SUM(downtime_minutes) FROM dbo.downtime) AS DECIMAL(5,2)) AS pct_of_time
FROM dbo.downtime
GROUP BY downtime_reason
ORDER BY total_hours DESC;

-- 8.4 Returns overview
-- Result: 1,039 returns, which is 17.59% of shipments
SELECT
    (SELECT COUNT(*) FROM dbo.returned_goods) AS total_returns,
    (SELECT COUNT(*) FROM dbo.shipments) AS total_shipments,
    CAST((SELECT COUNT(*) FROM dbo.returned_goods) * 100.0 / (SELECT COUNT(*) FROM dbo.shipments) AS DECIMAL(5,2)) AS return_pct;

-- 8.5 Returns by reason
-- Result: Late Delivery is the most common reason with 196 returns
SELECT
    return_reason,
    COUNT(*) AS total_returns,
    SUM(return_qty) AS units_returned
FROM dbo.returned_goods
GROUP BY return_reason
ORDER BY total_returns DESC;


-- ============================================================
-- SECTION 9 - VIEWS
-- ============================================================
-- Problem: The same numbers are needed again and again. How do I avoid writing the query every time?
-- Why views: they save a query under a name, so Power BI and the stored procedures can reuse it.

-- 9.1 Delivery view (one row for each shipment)
IF OBJECT_ID('dbo.vw_delivery', 'V') IS NOT NULL
    DROP VIEW dbo.vw_delivery;
GO
CREATE VIEW dbo.vw_delivery AS
SELECT
    s.shipment_id, s.sales_order_id, o.customer_segment, o.order_priority,
    s.warehouse_id, w.warehouse_name, c.carrier_name, s.transport_mode, s.shipment_status,
    o.order_date, s.ship_date, s.requested_delivery_date, s.delivery_date,
    s.freight_cost, s.days_late, s.on_time, s.bad_dates
FROM dbo.shipments AS s
INNER JOIN dbo.orders AS o
    ON s.sales_order_id = o.sales_order_id
INNER JOIN dbo.warehouses AS w
    ON s.warehouse_id = w.warehouse_id
INNER JOIN dbo.carriers AS c
    ON s.carrier_id = c.carrier_id;
GO

-- 9.2 Current stock view (the last weekly count)
IF OBJECT_ID('dbo.vw_current_stock', 'V') IS NOT NULL
    DROP VIEW dbo.vw_current_stock;
GO
CREATE VIEW dbo.vw_current_stock AS
SELECT
    i.snapshot_date, i.warehouse_id, w.warehouse_name, i.product_id, p.product_name, p.category,
    i.on_hand_qty, p.safety_stock, p.reorder_point, i.stock_value, i.days_since_moved
FROM dbo.inventory AS i
INNER JOIN dbo.products AS p
    ON i.product_id = p.product_id
INNER JOIN dbo.warehouses AS w
    ON i.warehouse_id = w.warehouse_id
WHERE i.snapshot_date = (SELECT MAX(snapshot_date) FROM dbo.inventory);
GO

-- 9.3 Supplier scorecard view (one row for each supplier)
IF OBJECT_ID('dbo.vw_supplier_scorecard', 'V') IS NOT NULL
    DROP VIEW dbo.vw_supplier_scorecard;
GO
CREATE VIEW dbo.vw_supplier_scorecard AS
SELECT
    s.supplier_id, s.supplier_name, s.supplier_category, s.risk_score,
    COUNT(p.on_time) AS measured_receipts,
    CAST(SUM(p.on_time) * 100.0 / COUNT(p.on_time) AS DECIMAL(5,2)) AS on_time_pct,
    CAST(AVG(p.days_late * 1.0) AS DECIMAL(5,2)) AS avg_days_late,
    CAST(SUM(p.rejected_qty) * 100.0 / SUM(p.received_qty) AS DECIMAL(5,2)) AS rejected_pct,
    SUM(p.value_aud) AS value_aud
FROM dbo.suppliers AS s
INNER JOIN dbo.purchases AS p
    ON s.supplier_id = p.supplier_id
GROUP BY s.supplier_id, s.supplier_name, s.supplier_category, s.risk_score;
GO

-- 9.4 Warehouse summary view (one row for each warehouse)
IF OBJECT_ID('dbo.vw_warehouse_summary', 'V') IS NOT NULL
    DROP VIEW dbo.vw_warehouse_summary;
GO
CREATE VIEW dbo.vw_warehouse_summary AS
SELECT
    w.warehouse_id, w.warehouse_name,
    d.on_time_pct,
    d.total_freight,
    s.stock_value,
    s.out_of_stock,
    s.below_safety_stock
FROM dbo.warehouses AS w
LEFT JOIN (
    SELECT warehouse_id,
        CAST(SUM(on_time) * 100.0 / COUNT(on_time) AS DECIMAL(5,2)) AS on_time_pct,
        SUM(freight_cost) AS total_freight
    FROM dbo.shipments
    GROUP BY warehouse_id
) AS d
    ON w.warehouse_id = d.warehouse_id
LEFT JOIN (
    SELECT warehouse_id,
        SUM(stock_value) AS stock_value,
        SUM(CASE WHEN on_hand_qty = 0 THEN 1 ELSE 0 END) AS out_of_stock,
        SUM(CASE WHEN on_hand_qty < safety_stock THEN 1 ELSE 0 END) AS below_safety_stock
    FROM dbo.vw_current_stock
    GROUP BY warehouse_id
) AS s
    ON w.warehouse_id = s.warehouse_id;
GO

-- 9.5 KPI summary view (all the main numbers in one row)
IF OBJECT_ID('dbo.vw_kpi_summary', 'V') IS NOT NULL
    DROP VIEW dbo.vw_kpi_summary;
GO
CREATE VIEW dbo.vw_kpi_summary AS
SELECT
    (SELECT COUNT(*) FROM dbo.orders) AS total_orders,
    (SELECT SUM(line_value) FROM dbo.order_lines) AS order_value,
    (SELECT CAST(SUM(on_time) * 100.0 / COUNT(on_time) AS DECIMAL(5,2)) FROM dbo.shipments) AS delivery_on_time_pct,
    (SELECT CAST(SUM(shipped_qty) * 100.0 / SUM(ordered_qty) AS DECIMAL(5,2)) FROM dbo.order_lines WHERE shipped_qty IS NOT NULL) AS fill_rate_pct,
    (SELECT CAST(SUM(on_time) * 100.0 / COUNT(on_time) AS DECIMAL(5,2)) FROM dbo.purchases) AS supplier_on_time_pct,
    (SELECT SUM(stock_value) FROM dbo.vw_current_stock) AS stock_value,
    (SELECT COUNT(*) FROM dbo.vw_current_stock WHERE on_hand_qty < safety_stock) AS below_safety_stock,
    (SELECT CAST(SUM(error_qty) * 100.0 / SUM(actual_qty) AS DECIMAL(6,2)) FROM dbo.forecast_check) AS forecast_error_pct;
GO

-- 9.6 Check that the delivery view has every shipment
-- Result: 5,907 in both
SELECT
    (SELECT COUNT(*) FROM dbo.shipments) AS shipments_in_table,
    (SELECT COUNT(*) FROM dbo.vw_delivery) AS shipments_in_view;
GO


-- ============================================================
-- SECTION 10 - STORED PROCEDURES
-- ============================================================
-- Problem: How can someone who does not know SQL get the report?
-- Why stored procedures: the report is saved in the database, so anyone can run it with one line.

-- 10.1 Supply chain summary report
IF OBJECT_ID('dbo.GetSupplyChainSummary', 'P') IS NOT NULL
    DROP PROCEDURE dbo.GetSupplyChainSummary;
GO
CREATE PROCEDURE dbo.GetSupplyChainSummary AS
BEGIN
    -- Query 1: the main numbers
    SELECT *
    FROM dbo.vw_kpi_summary;

    -- Query 2: each warehouse
    SELECT *
    FROM dbo.vw_warehouse_summary
    ORDER BY warehouse_id;

    -- Query 3: the 5 suppliers with the lowest on time rate
    SELECT TOP 5 *
    FROM dbo.vw_supplier_scorecard
    ORDER BY on_time_pct;
END
GO

-- 10.2 Report for one warehouse
-- The parameter lets you choose the warehouse. If you leave it out, it uses W01 (Perth).
IF OBJECT_ID('dbo.GetWarehouseReport', 'P') IS NOT NULL
    DROP PROCEDURE dbo.GetWarehouseReport;
GO
CREATE PROCEDURE dbo.GetWarehouseReport @warehouse_id VARCHAR(10) = 'W01' AS
BEGIN
    IF EXISTS (SELECT 1 FROM dbo.warehouses WHERE warehouse_id = @warehouse_id)
    BEGIN
        -- Query 1: the warehouse numbers
        SELECT *
        FROM dbo.vw_warehouse_summary
        WHERE warehouse_id = @warehouse_id;

        -- Query 2: the 10 products furthest below their safety stock, to reorder first
        SELECT TOP 10
            product_name, category, on_hand_qty, safety_stock,
            safety_stock - on_hand_qty AS units_short
        FROM dbo.vw_current_stock
        WHERE warehouse_id = @warehouse_id
          AND on_hand_qty < safety_stock
        ORDER BY units_short DESC;
    END
    ELSE
    BEGIN
        PRINT('Warehouse not found. Use W01, W02, W03, W04 or W05.');
    END
END
GO

-- 10.3 Run the warehouse report
EXEC dbo.GetWarehouseReport;
EXEC dbo.GetWarehouseReport @warehouse_id = 'W03';
GO


-- ============================================================
-- SECTION 11 - CONCLUSIONS
-- ============================================================
-- Problem: Where is the supply chain performing poorly, why, and what should be done?

-- 11.1 Run the supply chain summary
-- The conclusions below come from this report and from Sections 3 to 8.
EXEC dbo.GetSupplyChainSummary;
GO

-- 11.2 Stock that has not moved for over 180 days, as a share of all stock
-- Result: $8.03M, which is 30.04% of the stock value
SELECT
    SUM(stock_value) AS slow_stock_value,
    CAST(SUM(stock_value) * 100.0 / (SELECT SUM(stock_value) FROM dbo.vw_current_stock) AS DECIMAL(5,2)) AS pct_of_stock
FROM dbo.vw_current_stock
WHERE days_since_moved > 180;

-- ------------------------------------------------------------
-- 11.3 WHAT I FOUND
-- ------------------------------------------------------------
-- Answer to the main question:
-- Both ends of the chain are late: 70.82% of customer deliveries and 71.45% of supplier receipts.
-- Customer deliveries are late mainly because customers give us about 9 days and we take about 12.
-- A poor forecast and stock in the wrong places are problems too.
-- The data does not prove that these or the late suppliers cause the late deliveries.
--
-- 1. Most deliveries are late.
--    Only 29.18% arrive on or before the requested date.
--    The late ones are 4.55 days late on average.
--
-- 2. The delivery promise is too short.
--    Customers give us 8.95 days on average, but we take 11.76 days.
--    That is 3.36 days to ship and 8.39 days in transit.
--
-- 3. It is not one bad carrier or warehouse.
--    The 4 warehouses that ship to customers are between 28.50% and 29.50% on time.
--    The best carrier reaches 33.79%, and its target is 91%.
--
-- 4. Quantity is a smaller problem than time.
--    97.77% of the ordered units are shipped, but only 53.24% of orders are complete.
--    Only 15.19% of orders are both on time and in full.
--
-- 5. Suppliers are late too.
--    Only 28.55% of supplier receipts arrive on time.
--    Strategic suppliers are the lowest group at 25.09%.
--
-- 6. The stock is in the wrong places.
--    147 of the 550 stock positions are below safety stock and 46 are at zero.
--    At the same time, $8.03M of stock (30.04%) has not moved for over 180 days.
--
-- 7. The forecast does not match demand.
--    It is 14.23% too low in total, and the error is 67.50% of real demand.

-- ------------------------------------------------------------
-- 11.4 WHAT I RECOMMEND
-- ------------------------------------------------------------
-- 1. Promise customers about 12 days until shipping and transit get faster.
-- 2. Look at transit time first, because it is the longest part of the delivery.
-- 3. Start supplier reviews with the 10 suppliers in 5.3.
-- 4. Reorder the products below safety stock, starting with the ones at zero.
-- 5. Stop buying the products that have not moved for over 180 days, and sell down the stock.
-- 6. Fix the forecast before using it to plan purchases.
-- 7. Fix the 30 products where the reorder point is lower than the safety stock.

-- ------------------------------------------------------------
-- 11.5 WHAT THIS DATA CANNOT TELL US
-- ------------------------------------------------------------
-- 1. The data is artificial, so these results are not about a real company.
-- 2. The purchases are worth $1.99B but the customer orders are worth only $728.9M.
--    A real company could not work like that, so I do not calculate profit.
-- 3. The purchase prices look the same size in every currency, so I do not compare prices.
-- 4. 538 shipments have impossible dates, so they are left out of the on time numbers.

-- ============================================================
-- END OF SCRIPT
-- ============================================================
