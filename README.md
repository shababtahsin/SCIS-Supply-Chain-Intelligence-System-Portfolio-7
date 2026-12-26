# Supply Chain Performance Analysis (SCIS)

**Author:** Shah Tahsin

**Tools:** Microsoft SQL Server (T-SQL) | SSMS

**Data:** Artificial data for a made-up company, Southern Cross Industrial Supply

---

## 1. Project Overview

Southern Cross Industrial Supply buys, makes, stores and delivers industrial products. Its customers are getting their orders late, and nobody knows which part of the supply chain is causing it.

This project answers one question:

> **Where is the supply chain performing poorly, why is it happening, and how big is the problem?**

I loaded 17 CSV files (159,322 rows) into SQL Server, cleaned them, and followed the problem from customer orders back to deliveries, suppliers, stock, forecasting and production.

### Business Questions

- How much is being ordered, and how much of it is cancelled or waiting?
- Are orders delivered on time and in full, and if not, why?
- Are suppliers delivering to us on time?
- Where is stock running out, and where is money stuck in stock?
- Can we trust the forecast?
- Is production making what was planned, and why do customers send goods back?

### The Short Answer

Customers give the company about 9 days to deliver, but delivery takes about 12. That is the main reason 70.82% of measured deliveries are late. It happens across every carrier and every warehouse that ships to customers, so replacing one of them would not fix it.

---

## 2. Key Performance Indicators

| Metric | Result |
|---|---:|
| Customer Orders | 9,000 |
| Total Order Value | $728.9M |
| Deliveries On Time | 29.18% |
| Orders Delivered In Full | 53.24% |
| Orders On Time and In Full (OTIF) | 15.19% |
| Fill Rate on Shipped Orders | 97.77% |
| Supplier Receipts On Time | 28.55% |
| Current Stock Value | $26.7M |
| Stock Positions Below Safety Stock | 147 of 550 |
| Stock Not Moved for Over 180 Days | $8.03M |
| Forecast Error | 67.50% |
| Production Plan Met | 89.30% |

All values are in Australian dollars. The definitions are in Section 6.

---

## 3. SQL Analysis

### How the Data Moves

```mermaid
flowchart LR
    A[17 CSV files] --> B[Raw tables]
    B --> C[Quality checks]
    C --> D[Clean tables]
    D --> E[Analysis]
    E --> F[Views and stored procedures]
    F --> G[Conclusions]
```

The raw tables are never changed, so every cleaned table can be checked against the original data.

### SQL Workflow

| Section | Analysis |
|---|---|
| 0 | Database Setup and Data Import |
| 1 | Data Quality and Profiling |
| 2 | Data Cleaning and Transformation |
| 3 | Orders and Sales |
| 4 | Delivery Performance |
| 5 | Suppliers and Purchasing |
| 6 | Inventory |
| 7 | Demand and Forecast |
| 8 | Production and Returns |
| 9 | Views |
| 10 | Stored Procedures |
| 11 | Conclusions |

### SQL Techniques

- BULK INSERT and raw tables
- Data cleaning and type conversion
- Joins across several tables
- CASE statements
- GROUP BY and HAVING
- Subqueries and CTEs
- Window functions (ROW_NUMBER, DENSE_RANK and LAG)
- Views
- Stored procedures

### Example 1: Why Deliveries Are Late

```sql
SELECT
    CAST(AVG(DATEDIFF(day, o.order_date, s.requested_delivery_date) * 1.0) AS DECIMAL(5,2)) AS days_customer_gives,
    CAST(AVG(DATEDIFF(day, o.order_date, s.ship_date) * 1.0) AS DECIMAL(5,2)) AS days_to_ship,
    CAST(AVG(DATEDIFF(day, s.ship_date, s.delivery_date) * 1.0) AS DECIMAL(5,2)) AS days_in_transit,
    CAST(AVG(DATEDIFF(day, o.order_date, s.delivery_date) * 1.0) AS DECIMAL(5,2)) AS total_days_taken
FROM dbo.shipments AS s
INNER JOIN dbo.orders AS o
    ON s.sales_order_id = o.sales_order_id
WHERE s.on_time IS NOT NULL;
```

| Days Customer Gives | Days to Ship | Days in Transit | Total Days Taken |
|---:|---:|---:|---:|
| 8.95 | 3.36 | 8.39 | 11.76 |

### Example 2: On Time In Full (OTIF)

```sql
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
```

| Measured Orders | On Time | In Full | Both |
|---:|---:|---:|---:|
| 5,239 | 29.18% | 53.24% | 15.19% |

### Example 3: Stored Procedures

```sql
EXEC dbo.GetSupplyChainSummary;
EXEC dbo.GetWarehouseReport @warehouse_id = 'W03';
```

The first one returns the main KPIs, a summary of each warehouse and the five suppliers with the lowest on time rate. The second one returns a report for one warehouse, with the products to reorder first.

[View SQL Script](SCIS_Supply_Chain_Analysis.sql)

---

## 4. Key Findings

### 4.1 Delivery

- 3,710 of 5,239 measured deliveries were late, by 4.55 days on average.
- The four warehouses that ship to customers are between 28.50% and 29.50% on time.
- The best carrier is 33.79% on time, against a target of 91%.
- Air is 28.07% on time and Road is 29.78%, so changing transport mode would not help.

### 4.2 Suppliers

- Only 28.55% of supplier receipts arrive on time.
- Strategic suppliers are the lowest group at 25.09%.
- 24.75% of the purchase value does not follow a contract.

### 4.3 Inventory

| Time Since Stock Last Moved | Stock Positions | Stock Value |
|---|---:|---:|
| 0-30 days | 66 | $2.57M |
| 31-90 days | 147 | $7.47M |
| 91-180 days | 172 | $8.67M |
| Over 180 days | 165 | $8.03M |

- 46 stock positions are at zero and 147 are below safety stock.
- Perth Plant has the highest share below safety stock, at 34.55%.
- 30.04% of the stock value has not moved for over 180 days, so some products run out while others sit still.

### 4.4 Forecast

- The forecast is 14.23% lower than real demand in total.
- The error is 67.50% of real demand, so it is not ready to be used for planning purchases.

### 4.5 Production and Returns

- Completed production orders made 89.30% of the planned quantity, with 3.58% scrap.
- 68.06% of production orders started late.
- Late Delivery is the most common return reason, with 196 of 1,039 returns.

---

## 5. Business Recommendations

| Finding | Recommendation |
|---|---|
| Customers give 9 days, but delivery takes 12 | Promise about 12 days until shipping and transit get faster. |
| Transit takes 8.39 of the 11.76 days | Look at transit time first. |
| Supplier receipts are mostly late | Start reviews with the 10 suppliers that have the lowest on time rate. |
| 147 stock positions are below safety stock | Reorder these first, starting with the 46 at zero. |
| $8.03M of stock has not moved for over 180 days | Stop buying these products and sell down the stock. |
| The forecast error is 67.50% | Fix the forecast before using it to plan purchases. |
| 30 products have a reorder point lower than their safety stock | Correct the reorder points. |

---

## 6. Data Quality and Limitations

### What I Cleaned

| Problem | What I Did |
|---|---|
| 20 repeated order lines and 10 repeated goods receipts | Kept one copy of each |
| 20 dates written in a different format | Converted them to the correct date |
| 9 negative stock rows and 4 rows with an unknown product | Left them out |
| 8 negative purchase quantities | Changed them to null |
| 538 deliveries dated before they were sent | Left them out of the on time numbers |
| 86 supplier receipts dated before the purchase order | Left them out of the on time numbers |
| Extra spaces and small letters in order status and category | Fixed the spelling |

### Definitions

- **On time:** delivered on or before the requested date.
- **In full:** every line on the order was shipped in full.
- **Fill rate:** shipped units divided by ordered units, only for orders that have a shipment. Counting every order, including cancelled and open ones, it is 64.18%.
- **Forecast error:** the total difference between forecast and real demand, divided by real demand. Cancelled orders are not counted as demand.
- **Purchase value:** converted to AUD with the latest weekly rate on or before the purchase order date.

### Limitations

- **The data is artificial.** I generated it to practise supply chain analysis, so the results are not about a real company.
- Purchases are worth $1.99B but customer orders are worth only $728.9M. A real company could not work like that, so I did not calculate profit.
- Purchase prices look the same size in every currency, so I did not compare prices between suppliers.
- The data shows that suppliers are late and that stock runs out, but it does not prove that these cause the late customer deliveries.

---

## 7. How to Run It

1. Download the CSV files from the [data](data/) folder and put them in `C:\SCIS_DATA\`.
2. Open [SCIS_Supply_Chain_Analysis.sql](SCIS_Supply_Chain_Analysis.sql) in SQL Server Management Studio.
3. If your folder is different, press Ctrl + H and replace `C:\SCIS_DATA\` with your own path.
4. Run the script. It creates the `SCIS_Analysis` database and every table it needs.
5. Check that the row counts in step 0.5 add up to 159,322.

---

## Project Files

| Component | Link |
|---|---|
| SQL Analysis | [SQL Script](SCIS_Supply_Chain_Analysis.sql) |
| Dataset | [17 CSV files](data/) |
| Data Dictionary | [data_dictionary.md](data_dictionary.md) |

The data dictionary covers all 25 files I first generated. This analysis uses 17 of them. I left out the other 8 because they contradicted other tables or were not needed for the questions above.

---

**Shah Tahsin**

Business & Data Analyst

[GitHub Profile](https://github.com/shababtahsin)
