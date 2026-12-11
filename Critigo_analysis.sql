
-- =====================================================================
-- CITIGO - MOI PHAN LA 1 SCRIPT: viet phan lam sach 1 lan, chay het cac cau trong phan do
-- CACH DUNG:
--   1) Chon (boi den) TOAN BO 1 phan, tu dong "PHAN ..." den het phan do, roi bam Run
--   2) BigQuery chay lan luot tung lenh. Cac lenh SELECT co nut "View results" de xem ket qua
--   3) Dung chi boi den 1 cau le: bang tam chi ton tai trong luc script chay
-- Du lieu doc tu: jda-k1.citigo_sales (fact_sales, dim_product, dim_product_subcategory,
--                 dim_sales_territory, dim_customer)
-- Luu y: file chua duoc chay thu tren BigQuery that.
-- =====================================================================
 
 
-- #####################################################################
-- PHAN SCRIPT: PHAN 2. KIEM TRA CHAT LUONG DU LIEU (lam truoc khi phan tich)
-- #####################################################################
 
-- Buoc chuan bi: tao 2 bang tam (chi ton tai trong luc script chay, KHONG can quyen tao bang)
CREATE OR REPLACE TEMP TABLE v_sales_clean AS
SELECT
  SalesOrderNumber                                                    AS order_number,
  SalesOrderLineNumber                                                AS line_number,
  PARSE_DATE('%Y%m%d', CAST(OrderDateKey AS STRING))                  AS order_date,
  ProductKey                                                          AS product_key,
  CustomerKey                                                         AS customer_key,
  SalesTerritoryKey                                                   AS territory_key,
  SAFE_CAST(CAST(OrderQuantity AS STRING) AS INT64)                   AS quantity,
  SAFE_CAST(REPLACE(CAST(UnitPrice AS STRING), ',', '.') AS NUMERIC)         AS unit_price,
  SAFE_CAST(REPLACE(CAST(TotalProductCost AS STRING), ',', '.') AS NUMERIC)  AS total_cost,
  SAFE_CAST(REPLACE(CAST(TaxAmount AS STRING), ',', '.') AS NUMERIC)         AS tax_amount,
  SAFE_CAST(REPLACE(CAST(SalesAmount AS STRING), ',', '.') AS NUMERIC)       AS sales_amount
FROM `jda-k1.citigo_sales.fact_sales`;
 
CREATE OR REPLACE TEMP TABLE v_sales_full AS
SELECT
  f.*,
  f.sales_amount - f.total_cost                         AS profit,
  EXTRACT(YEAR FROM f.order_date)                       AS yr,
  EXTRACT(QUARTER FROM f.order_date)                    AS qtr,
  EXTRACT(MONTH FROM f.order_date)                      AS mth,
  DATE_TRUNC(f.order_date, MONTH)                       AS month_start,
  -- san pham
  p.ProductName                                         AS product_name,
  TRIM(p.ProductLine)                                   AS product_line,
  p.Color                                               AS color,
  SAFE_CAST(REPLACE(CAST(p.ListPrice AS STRING), ',', '.') AS FLOAT64) AS list_price,
  sc.ProductSubcategoryName                             AS subcategory,
  sc.Product_Category                                   AS category,      -- neu loi: doi ten cot theo PHAN 0
  -- khu vuc
  t.SalesTerritoryRegion                                AS region,
  t.SalesTerritoryCountry                               AS country,
  t.SalesTerritoryGroup                                 AS territory_group,
  -- khach hang
  c.Gender                                              AS gender,
  c.MaritalStatus                                       AS marital_status,
  c.Education                                           AS education,
  c.Occupation                                          AS occupation,
  c.CommuteDistance                                     AS commute_distance,
  SAFE_CAST(CAST(c.NumberCarsOwned AS STRING) AS INT64) AS cars_owned,
  SAFE_CAST(CAST(c.TotalChildren AS STRING) AS INT64)   AS total_children,
  SAFE_CAST(CAST(c.BirthYear AS STRING) AS INT64)       AS birth_year,
  SAFE_CAST(REGEXP_REPLACE(CAST(c.YearlyIncome AS STRING), r'[^0-9.]', '') AS FLOAT64) AS yearly_income
FROM v_sales_clean f
LEFT JOIN `jda-k1.citigo_sales.dim_product`             p  ON f.product_key   = p.ProductKey
LEFT JOIN `jda-k1.citigo_sales.dim_product_subcategory` sc ON p.ProductSubcategoryKey = sc.ProductSubcategoryKey
LEFT JOIN `jda-k1.citigo_sales.dim_sales_territory`     t  ON f.territory_key = t.SalesTerritoryKey
LEFT JOIN `jda-k1.citigo_sales.dim_customer`            c  ON f.customer_key  = c.CustomerKey;
 
-- 2a. So dong, khoang ngay, so cot so bi NULL (neu null_numeric > 0 => loi dau phay/kieu du lieu)
SELECT COUNT(*) AS total_rows,
       COUNT(DISTINCT order_number) AS orders,
       MIN(order_date) AS first_date,
       MAX(order_date) AS last_date,
       COUNTIF(unit_price IS NULL OR total_cost IS NULL OR sales_amount IS NULL) AS null_numeric
FROM v_sales_clean;
 
-- 2b. Khoa mo coi: ca 3 so phai = 0
SELECT COUNTIF(p.ProductKey IS NULL)          AS orphan_product,
       COUNTIF(c.CustomerKey IS NULL)         AS orphan_customer,
       COUNTIF(t.SalesTerritoryKey IS NULL)   AS orphan_territory
FROM v_sales_clean f
LEFT JOIN `jda-k1.citigo_sales.dim_product`         p ON f.product_key   = p.ProductKey
LEFT JOIN `jda-k1.citigo_sales.dim_customer`        c ON f.customer_key  = c.CustomerKey
LEFT JOIN `jda-k1.citigo_sales.dim_sales_territory` t ON f.territory_key = t.SalesTerritoryKey;
 
-- 2c. Dong bi trung (order_number + line_number): ket qua phai rong
SELECT order_number, line_number, COUNT(*) AS n
FROM v_sales_clean GROUP BY 1, 2 HAVING COUNT(*) > 1;
 
-- 2d. Dong ban hang khong co category (san pham khong thuoc nhom nao)
SELECT COUNT(*) AS rows_without_category, SUM(sales_amount) AS revenue_without_category
FROM v_sales_full WHERE category IS NULL;
 
-- 2e. Kiem tra nam 2014 co du 12 thang khong (anh huong cach so sanh 2014 voi nam truoc)
-- KET QUA THUC TE: 2010 chi co 29-31/12; 2011-2013 du 12 thang; 2014 chi co 1-28/1 (du lieu dung o 28/01/2014)
SELECT yr, COUNT(DISTINCT mth) AS months_with_data, MIN(order_date) AS first_d, MAX(order_date) AS last_d
FROM v_sales_full GROUP BY yr ORDER BY yr;
 
 
-- #####################################################################
-- PHAN SCRIPT: OVERVIEW (Trang 1)
-- #####################################################################
 
-- Buoc chuan bi: tao 2 bang tam (chi ton tai trong luc script chay, KHONG can quyen tao bang)
CREATE OR REPLACE TEMP TABLE v_sales_clean AS
SELECT
  SalesOrderNumber                                                    AS order_number,
  SalesOrderLineNumber                                                AS line_number,
  PARSE_DATE('%Y%m%d', CAST(OrderDateKey AS STRING))                  AS order_date,
  ProductKey                                                          AS product_key,
  CustomerKey                                                         AS customer_key,
  SalesTerritoryKey                                                   AS territory_key,
  SAFE_CAST(CAST(OrderQuantity AS STRING) AS INT64)                   AS quantity,
  SAFE_CAST(REPLACE(CAST(UnitPrice AS STRING), ',', '.') AS NUMERIC)         AS unit_price,
  SAFE_CAST(REPLACE(CAST(TotalProductCost AS STRING), ',', '.') AS NUMERIC)  AS total_cost,
  SAFE_CAST(REPLACE(CAST(TaxAmount AS STRING), ',', '.') AS NUMERIC)         AS tax_amount,
  SAFE_CAST(REPLACE(CAST(SalesAmount AS STRING), ',', '.') AS NUMERIC)       AS sales_amount
FROM `jda-k1.citigo_sales.fact_sales`;
 
CREATE OR REPLACE TEMP TABLE v_sales_full AS
SELECT
  f.*,
  f.sales_amount - f.total_cost                         AS profit,
  EXTRACT(YEAR FROM f.order_date)                       AS yr,
  EXTRACT(QUARTER FROM f.order_date)                    AS qtr,
  EXTRACT(MONTH FROM f.order_date)                      AS mth,
  DATE_TRUNC(f.order_date, MONTH)                       AS month_start,
  -- san pham
  p.ProductName                                         AS product_name,
  TRIM(p.ProductLine)                                   AS product_line,
  p.Color                                               AS color,
  SAFE_CAST(REPLACE(CAST(p.ListPrice AS STRING), ',', '.') AS FLOAT64) AS list_price,
  sc.ProductSubcategoryName                             AS subcategory,
  sc.Product_Category                                   AS category,      -- neu loi: doi ten cot theo PHAN 0
  -- khu vuc
  t.SalesTerritoryRegion                                AS region,
  t.SalesTerritoryCountry                               AS country,
  t.SalesTerritoryGroup                                 AS territory_group,
  -- khach hang
  c.Gender                                              AS gender,
  c.MaritalStatus                                       AS marital_status,
  c.Education                                           AS education,
  c.Occupation                                          AS occupation,
  c.CommuteDistance                                     AS commute_distance,
  SAFE_CAST(CAST(c.NumberCarsOwned AS STRING) AS INT64) AS cars_owned,
  SAFE_CAST(CAST(c.TotalChildren AS STRING) AS INT64)   AS total_children,
  SAFE_CAST(CAST(c.BirthYear AS STRING) AS INT64)       AS birth_year,
  SAFE_CAST(REGEXP_REPLACE(CAST(c.YearlyIncome AS STRING), r'[^0-9.]', '') AS FLOAT64) AS yearly_income
FROM v_sales_clean f
LEFT JOIN `jda-k1.citigo_sales.dim_product`             p  ON f.product_key   = p.ProductKey
LEFT JOIN `jda-k1.citigo_sales.dim_product_subcategory` sc ON p.ProductSubcategoryKey = sc.ProductSubcategoryKey
LEFT JOIN `jda-k1.citigo_sales.dim_sales_territory`     t  ON f.territory_key = t.SalesTerritoryKey
LEFT JOIN `jda-k1.citigo_sales.dim_customer`            c  ON f.customer_key  = c.CustomerKey;
 
-- O1. KPI tong the
SELECT ROUND(SUM(sales_amount), 0)                                  AS revenue,
       ROUND(SUM(total_cost), 0)                                    AS cost,
       ROUND(SUM(profit), 0)                                        AS profit,
       ROUND(SAFE_DIVIDE(SUM(profit), SUM(sales_amount)), 4)        AS profit_margin,
       COUNT(DISTINCT order_number)                                 AS orders,
       COUNT(DISTINCT customer_key)                                 AS customers,
       SUM(quantity)                                                AS units,
       ROUND(SAFE_DIVIDE(SUM(sales_amount), COUNT(DISTINCT order_number)), 2) AS avg_order_value
FROM v_sales_full;
 
-- O2. Theo nam + tang truong YoY (chi 2011-2013 vi 2010 va 2014 la nam chua day du, xem 2e va O5)
WITH y AS (
  SELECT yr, SUM(sales_amount) AS revenue, SUM(profit) AS profit,
         COUNT(DISTINCT order_number) AS orders, COUNT(DISTINCT customer_key) AS customers
  FROM v_sales_full WHERE yr BETWEEN 2011 AND 2013 GROUP BY yr)
SELECT yr, ROUND(revenue, 0) AS revenue, ROUND(profit, 0) AS profit,
       ROUND(SAFE_DIVIDE(profit, revenue), 4) AS margin, orders, customers,
       ROUND(SAFE_DIVIDE(revenue - LAG(revenue) OVER (ORDER BY yr), LAG(revenue) OVER (ORDER BY yr)), 4) AS revenue_yoy,
       ROUND(SAFE_DIVIDE(profit  - LAG(profit)  OVER (ORDER BY yr), LAG(profit)  OVER (ORDER BY yr)), 4) AS profit_yoy
FROM y ORDER BY yr;
 
-- O3. Xu huong theo thang (ve line chart). Luu y: 12/2010 (3 ngay) va 1/2014 (28 ngay) la thang chua day du
SELECT month_start, ROUND(SUM(sales_amount), 0) AS revenue, ROUND(SUM(profit), 0) AS profit,
       COUNT(DISTINCT order_number) AS orders
FROM v_sales_full GROUP BY month_start ORDER BY month_start;
 
-- O4. Tinh mua vu: doanh thu theo thang trong nam, moi nam 1 cot (so mua vu bang 2011-2013; 2014 chi co thang 1)
SELECT mth,
       ROUND(SUM(IF(yr = 2011, sales_amount, 0)), 0) AS y2011,
       ROUND(SUM(IF(yr = 2012, sales_amount, 0)), 0) AS y2012,
       ROUND(SUM(IF(yr = 2013, sales_amount, 0)), 0) AS y2013,
       ROUND(SUM(IF(yr = 2014, sales_amount, 0)), 0) AS y2014
FROM v_sales_full GROUP BY mth ORDER BY mth;
 
-- O5. Thang 1/2014 (den 28/1) so voi cung ky 1-28/1 cua cac nam truoc (so sanh cong bang)
SELECT yr, ROUND(SUM(sales_amount), 0) AS revenue, ROUND(SUM(profit), 0) AS profit,
       COUNT(DISTINCT order_number) AS orders, COUNT(DISTINCT customer_key) AS customers
FROM v_sales_full
WHERE mth = 1 AND EXTRACT(DAY FROM order_date) <= 28
GROUP BY yr ORDER BY yr;
 
-- O6. Co cau doanh thu theo category moi thang + gia tri don trung binh
--     (kiem tra bat thuong: don tang gap doi tu 2/2013, thang 1/2014 chi ~52 / don)
SELECT month_start,
       ROUND(SUM(IF(category = 'Bikes', sales_amount, 0)), 0)       AS bikes_rev,
       ROUND(SUM(IF(category = 'Components', sales_amount, 0)), 0)  AS components_rev,
       ROUND(SUM(IF(category = 'Clothing', sales_amount, 0)), 0)    AS clothing_rev,
       ROUND(SUM(IF(category = 'Accessories', sales_amount, 0)), 0) AS accessories_rev,
       COUNTIF(category = 'Bikes')                                  AS bikes_units,
       COUNTIF(category IN ('Accessories', 'Clothing'))             AS addon_units,
       COUNT(DISTINCT order_number)                                 AS orders,
       ROUND(SAFE_DIVIDE(SUM(sales_amount), COUNT(DISTINCT order_number)), 0) AS avg_order_value
FROM v_sales_full GROUP BY month_start ORDER BY month_start;
 
 
-- #####################################################################
-- PHAN SCRIPT: DETAIL 1: SAN PHAM
-- #####################################################################
 
-- Buoc chuan bi: tao 2 bang tam (chi ton tai trong luc script chay, KHONG can quyen tao bang)
CREATE OR REPLACE TEMP TABLE v_sales_clean AS
SELECT
  SalesOrderNumber                                                    AS order_number,
  SalesOrderLineNumber                                                AS line_number,
  PARSE_DATE('%Y%m%d', CAST(OrderDateKey AS STRING))                  AS order_date,
  ProductKey                                                          AS product_key,
  CustomerKey                                                         AS customer_key,
  SalesTerritoryKey                                                   AS territory_key,
  SAFE_CAST(CAST(OrderQuantity AS STRING) AS INT64)                   AS quantity,
  SAFE_CAST(REPLACE(CAST(UnitPrice AS STRING), ',', '.') AS NUMERIC)         AS unit_price,
  SAFE_CAST(REPLACE(CAST(TotalProductCost AS STRING), ',', '.') AS NUMERIC)  AS total_cost,
  SAFE_CAST(REPLACE(CAST(TaxAmount AS STRING), ',', '.') AS NUMERIC)         AS tax_amount,
  SAFE_CAST(REPLACE(CAST(SalesAmount AS STRING), ',', '.') AS NUMERIC)       AS sales_amount
FROM `jda-k1.citigo_sales.fact_sales`;
 
CREATE OR REPLACE TEMP TABLE v_sales_full AS
SELECT
  f.*,
  f.sales_amount - f.total_cost                         AS profit,
  EXTRACT(YEAR FROM f.order_date)                       AS yr,
  EXTRACT(QUARTER FROM f.order_date)                    AS qtr,
  EXTRACT(MONTH FROM f.order_date)                      AS mth,
  DATE_TRUNC(f.order_date, MONTH)                       AS month_start,
  -- san pham
  p.ProductName                                         AS product_name,
  TRIM(p.ProductLine)                                   AS product_line,
  p.Color                                               AS color,
  SAFE_CAST(REPLACE(CAST(p.ListPrice AS STRING), ',', '.') AS FLOAT64) AS list_price,
  sc.ProductSubcategoryName                             AS subcategory,
  sc.Product_Category                                   AS category,      -- neu loi: doi ten cot theo PHAN 0
  -- khu vuc
  t.SalesTerritoryRegion                                AS region,
  t.SalesTerritoryCountry                               AS country,
  t.SalesTerritoryGroup                                 AS territory_group,
  -- khach hang
  c.Gender                                              AS gender,
  c.MaritalStatus                                       AS marital_status,
  c.Education                                           AS education,
  c.Occupation                                          AS occupation,
  c.CommuteDistance                                     AS commute_distance,
  SAFE_CAST(CAST(c.NumberCarsOwned AS STRING) AS INT64) AS cars_owned,
  SAFE_CAST(CAST(c.TotalChildren AS STRING) AS INT64)   AS total_children,
  SAFE_CAST(CAST(c.BirthYear AS STRING) AS INT64)       AS birth_year,
  SAFE_CAST(REGEXP_REPLACE(CAST(c.YearlyIncome AS STRING), r'[^0-9.]', '') AS FLOAT64) AS yearly_income
FROM v_sales_clean f
LEFT JOIN `jda-k1.citigo_sales.dim_product`             p  ON f.product_key   = p.ProductKey
LEFT JOIN `jda-k1.citigo_sales.dim_product_subcategory` sc ON p.ProductSubcategoryKey = sc.ProductSubcategoryKey
LEFT JOIN `jda-k1.citigo_sales.dim_sales_territory`     t  ON f.territory_key = t.SalesTerritoryKey
LEFT JOIN `jda-k1.citigo_sales.dim_customer`            c  ON f.customer_key  = c.CustomerKey;
 
-- P1. Doanh thu, loi nhuan, bien loi nhuan theo category va nam
SELECT yr, category,
       ROUND(SUM(sales_amount), 0) AS revenue,
       ROUND(SUM(profit), 0) AS profit,
       ROUND(SAFE_DIVIDE(SUM(profit), SUM(sales_amount)), 4) AS margin,
       ROUND(SAFE_DIVIDE(SUM(sales_amount), SUM(SUM(sales_amount)) OVER (PARTITION BY yr)), 4) AS revenue_share
FROM v_sales_full WHERE yr BETWEEN 2011 AND 2013 GROUP BY yr, category ORDER BY yr, revenue DESC;
 
-- P2. Subcategory: xep theo loi nhuan toan ky
SELECT category, subcategory,
       ROUND(SUM(sales_amount), 0) AS revenue,
       ROUND(SUM(profit), 0) AS profit,
       ROUND(SAFE_DIVIDE(SUM(profit), SUM(sales_amount)), 4) AS margin,
       SUM(quantity) AS units
FROM v_sales_full GROUP BY category, subcategory ORDER BY profit DESC;
 
-- P3. Top 10 san pham theo doanh thu
SELECT product_name, subcategory, ROUND(SUM(sales_amount), 0) AS revenue,
       ROUND(SUM(profit), 0) AS profit, SUM(quantity) AS units
FROM v_sales_full GROUP BY product_name, subcategory ORDER BY revenue DESC LIMIT 10;
 
-- P4. 10 san pham co bien loi nhuan thap nhat
SELECT product_name, subcategory, ROUND(SUM(sales_amount), 0) AS revenue,
       ROUND(SUM(profit), 0) AS profit,
       ROUND(SAFE_DIVIDE(SUM(profit), SUM(sales_amount)), 4) AS margin
FROM v_sales_full GROUP BY product_name, subcategory
HAVING SUM(sales_amount) > 0 ORDER BY margin ASC LIMIT 10;
 
-- P5. Dong san pham (ProductLine: R=Road, M=Mountain, T=Touring, S=Standard)
SELECT product_line, ROUND(SUM(sales_amount), 0) AS revenue, ROUND(SUM(profit), 0) AS profit,
       ROUND(SAFE_DIVIDE(SUM(profit), SUM(sales_amount)), 4) AS margin
FROM v_sales_full GROUP BY product_line ORDER BY revenue DESC;
 
-- P6. Gia ban thuc te / gia niem yet (dau hieu giam gia) theo category va nam
SELECT yr, category,
       ROUND(AVG(SAFE_DIVIDE(unit_price, list_price)), 4) AS avg_price_to_list_ratio,
       COUNT(*) AS lines
FROM v_sales_full WHERE list_price > 0 AND yr BETWEEN 2011 AND 2013
GROUP BY yr, category ORDER BY category, yr;
 
 
-- #####################################################################
-- PHAN SCRIPT: DETAIL 2: KHACH HANG
-- #####################################################################
 
-- Buoc chuan bi: tao 2 bang tam (chi ton tai trong luc script chay, KHONG can quyen tao bang)
CREATE OR REPLACE TEMP TABLE v_sales_clean AS
SELECT
  SalesOrderNumber                                                    AS order_number,
  SalesOrderLineNumber                                                AS line_number,
  PARSE_DATE('%Y%m%d', CAST(OrderDateKey AS STRING))                  AS order_date,
  ProductKey                                                          AS product_key,
  CustomerKey                                                         AS customer_key,
  SalesTerritoryKey                                                   AS territory_key,
  SAFE_CAST(CAST(OrderQuantity AS STRING) AS INT64)                   AS quantity,
  SAFE_CAST(REPLACE(CAST(UnitPrice AS STRING), ',', '.') AS NUMERIC)         AS unit_price,
  SAFE_CAST(REPLACE(CAST(TotalProductCost AS STRING), ',', '.') AS NUMERIC)  AS total_cost,
  SAFE_CAST(REPLACE(CAST(TaxAmount AS STRING), ',', '.') AS NUMERIC)         AS tax_amount,
  SAFE_CAST(REPLACE(CAST(SalesAmount AS STRING), ',', '.') AS NUMERIC)       AS sales_amount
FROM `jda-k1.citigo_sales.fact_sales`;
 
CREATE OR REPLACE TEMP TABLE v_sales_full AS
SELECT
  f.*,
  f.sales_amount - f.total_cost                         AS profit,
  EXTRACT(YEAR FROM f.order_date)                       AS yr,
  EXTRACT(QUARTER FROM f.order_date)                    AS qtr,
  EXTRACT(MONTH FROM f.order_date)                      AS mth,
  DATE_TRUNC(f.order_date, MONTH)                       AS month_start,
  -- san pham
  p.ProductName                                         AS product_name,
  TRIM(p.ProductLine)                                   AS product_line,
  p.Color                                               AS color,
  SAFE_CAST(REPLACE(CAST(p.ListPrice AS STRING), ',', '.') AS FLOAT64) AS list_price,
  sc.ProductSubcategoryName                             AS subcategory,
  sc.Product_Category                                   AS category,      -- neu loi: doi ten cot theo PHAN 0
  -- khu vuc
  t.SalesTerritoryRegion                                AS region,
  t.SalesTerritoryCountry                               AS country,
  t.SalesTerritoryGroup                                 AS territory_group,
  -- khach hang
  c.Gender                                              AS gender,
  c.MaritalStatus                                       AS marital_status,
  c.Education                                           AS education,
  c.Occupation                                          AS occupation,
  c.CommuteDistance                                     AS commute_distance,
  SAFE_CAST(CAST(c.NumberCarsOwned AS STRING) AS INT64) AS cars_owned,
  SAFE_CAST(CAST(c.TotalChildren AS STRING) AS INT64)   AS total_children,
  SAFE_CAST(CAST(c.BirthYear AS STRING) AS INT64)       AS birth_year,
  SAFE_CAST(REGEXP_REPLACE(CAST(c.YearlyIncome AS STRING), r'[^0-9.]', '') AS FLOAT64) AS yearly_income
FROM v_sales_clean f
LEFT JOIN `jda-k1.citigo_sales.dim_product`             p  ON f.product_key   = p.ProductKey
LEFT JOIN `jda-k1.citigo_sales.dim_product_subcategory` sc ON p.ProductSubcategoryKey = sc.ProductSubcategoryKey
LEFT JOIN `jda-k1.citigo_sales.dim_sales_territory`     t  ON f.territory_key = t.SalesTerritoryKey
LEFT JOIN `jda-k1.citigo_sales.dim_customer`            c  ON f.customer_key  = c.CustomerKey;
 
-- C1. Khach moi vs khach cu theo nam (khach moi = nam mua don dau tien trong du lieu)
WITH first_order AS (
  SELECT customer_key, MIN(order_date) AS first_date
  FROM v_sales_full GROUP BY customer_key)
SELECT f.yr,
  COUNT(DISTINCT IF(EXTRACT(YEAR FROM fo.first_date) = f.yr, f.customer_key, NULL)) AS new_customers,
  COUNT(DISTINCT IF(EXTRACT(YEAR FROM fo.first_date) < f.yr, f.customer_key, NULL)) AS returning_customers,
  ROUND(SUM(IF(EXTRACT(YEAR FROM fo.first_date) = f.yr, f.sales_amount, 0)), 0)     AS revenue_new,
  ROUND(SUM(IF(EXTRACT(YEAR FROM fo.first_date) < f.yr, f.sales_amount, 0)), 0)     AS revenue_returning
FROM v_sales_full f JOIN first_order fo USING (customer_key)
WHERE f.yr BETWEEN 2011 AND 2013
GROUP BY f.yr ORDER BY f.yr;
 
-- C2. Ty le khach quay lai mua (>= 2 don)
WITH c AS (
  SELECT customer_key, COUNT(DISTINCT order_number) AS n_orders
  FROM v_sales_full GROUP BY customer_key)
SELECT COUNT(*) AS customers, COUNTIF(n_orders >= 2) AS repeat_customers,
       ROUND(SAFE_DIVIDE(COUNTIF(n_orders >= 2), COUNT(*)), 4) AS repeat_rate,
       ROUND(AVG(n_orders), 2) AS avg_orders_per_customer
FROM c;
 
-- C3. Doanh thu theo nhom thu nhap
SELECT CASE WHEN yearly_income < 40000  THEN '1. <40k'
            WHEN yearly_income < 70000  THEN '2. 40-70k'
            WHEN yearly_income < 100000 THEN '3. 70-100k'
            WHEN yearly_income >= 100000 THEN '4. 100k+'
            ELSE 'Unknown' END AS income_band,
       COUNT(DISTINCT customer_key) AS customers,
       ROUND(SUM(sales_amount), 0) AS revenue,
       ROUND(SAFE_DIVIDE(SUM(sales_amount), COUNT(DISTINCT customer_key)), 0) AS revenue_per_customer
FROM v_sales_full GROUP BY income_band ORDER BY income_band;
 
-- C4. Theo hoc van / nghe nghiep / gioi tinh / tinh trang hon nhan (doi cot trong GROUP BY de xem tung chieu)
SELECT occupation, COUNT(DISTINCT customer_key) AS customers,
       ROUND(SUM(sales_amount), 0) AS revenue, ROUND(SUM(profit), 0) AS profit
FROM v_sales_full GROUP BY occupation ORDER BY revenue DESC;

SELECT education, COUNT(DISTINCT customer_key) AS customers,
       ROUND(SUM(sales_amount), 0) AS revenue, ROUND(SUM(profit), 0) AS profit
FROM v_sales_full GROUP BY education ORDER BY revenue DESC;


SELECT gender, COUNT(DISTINCT customer_key) AS customers,
       ROUND(SUM(sales_amount), 0) AS revenue, ROUND(SUM(profit), 0) AS profit
FROM v_sales_full GROUP BY gender ORDER BY revenue DESC;

SELECT marital_status, COUNT(DISTINCT customer_key) AS customers,
       ROUND(SUM(sales_amount), 0) AS revenue, ROUND(SUM(profit), 0) AS profit
FROM v_sales_full GROUP BY marital_status ORDER BY revenue DESC;

SELECT commute_distance, COUNT(DISTINCT customer_key) AS customers,
       ROUND(SUM(sales_amount), 0) AS revenue, ROUND(SUM(profit), 0) AS profit
FROM v_sales_full GROUP BY commute_distance ORDER BY revenue DESC;

SELECT cars_owned, COUNT(DISTINCT customer_key) AS customers,
       ROUND(SUM(sales_amount), 0) AS revenue, ROUND(SUM(profit), 0) AS profit
FROM v_sales_full GROUP BY cars_owned ORDER BY revenue DESC;

 
-- Thu thay "occupation" bang: education / gender / marital_status / commute_distance / cars_owned
 
-- C5. Theo nhom tuoi (tinh o thoi diem 2014)
SELECT CASE WHEN 2014 - birth_year < 30 THEN '1. <30'
            WHEN 2014 - birth_year < 45 THEN '2. 30-44'
            WHEN 2014 - birth_year < 60 THEN '3. 45-59'
            WHEN birth_year IS NOT NULL THEN '4. 60+'
            ELSE 'Unknown' END AS age_group,
       COUNT(DISTINCT customer_key) AS customers, ROUND(SUM(sales_amount), 0) AS revenue
FROM v_sales_full GROUP BY age_group ORDER BY age_group;
 
-- C6. Do tap trung doanh thu: chia khach thanh 10 nhom (decile 1 = 10% khach chi nhieu nhat)
WITH cust AS (
  SELECT customer_key, SUM(sales_amount) AS rev FROM v_sales_full GROUP BY customer_key),
ranked AS (SELECT *, NTILE(10) OVER (ORDER BY rev DESC) AS decile FROM cust)
SELECT decile, COUNT(*) AS customers, ROUND(SUM(rev), 0) AS revenue,
       ROUND(SAFE_DIVIDE(SUM(rev), SUM(SUM(rev)) OVER ()), 4) AS revenue_share
FROM ranked GROUP BY decile ORDER BY decile;

-- #####################################################################
-- PHAN SCRIPT: DETAIL 3: KHU VUC
-- #####################################################################
 
-- Buoc chuan bi: tao 2 bang tam (chi ton tai trong luc script chay, KHONG can quyen tao bang)
CREATE OR REPLACE TEMP TABLE v_sales_clean AS
SELECT
  SalesOrderNumber                                                    AS order_number,
  SalesOrderLineNumber                                                AS line_number,
  PARSE_DATE('%Y%m%d', CAST(OrderDateKey AS STRING))                  AS order_date,
  ProductKey                                                          AS product_key,
  CustomerKey                                                         AS customer_key,
  SalesTerritoryKey                                                   AS territory_key,
  SAFE_CAST(CAST(OrderQuantity AS STRING) AS INT64)                   AS quantity,
  SAFE_CAST(REPLACE(CAST(UnitPrice AS STRING), ',', '.') AS NUMERIC)         AS unit_price,
  SAFE_CAST(REPLACE(CAST(TotalProductCost AS STRING), ',', '.') AS NUMERIC)  AS total_cost,
  SAFE_CAST(REPLACE(CAST(TaxAmount AS STRING), ',', '.') AS NUMERIC)         AS tax_amount,
  SAFE_CAST(REPLACE(CAST(SalesAmount AS STRING), ',', '.') AS NUMERIC)       AS sales_amount
FROM `jda-k1.citigo_sales.fact_sales`;
 
CREATE OR REPLACE TEMP TABLE v_sales_full AS
SELECT
  f.*,
  f.sales_amount - f.total_cost                         AS profit,
  EXTRACT(YEAR FROM f.order_date)                       AS yr,
  EXTRACT(QUARTER FROM f.order_date)                    AS qtr,
  EXTRACT(MONTH FROM f.order_date)                      AS mth,
  DATE_TRUNC(f.order_date, MONTH)                       AS month_start,
  -- san pham
  p.ProductName                                         AS product_name,
  TRIM(p.ProductLine)                                   AS product_line,
  p.Color                                               AS color,
  SAFE_CAST(REPLACE(CAST(p.ListPrice AS STRING), ',', '.') AS FLOAT64) AS list_price,
  sc.ProductSubcategoryName                             AS subcategory,
  sc.Product_Category                                   AS category,      -- neu loi: doi ten cot theo PHAN 0
  -- khu vuc
  t.SalesTerritoryRegion                                AS region,
  t.SalesTerritoryCountry                               AS country,
  t.SalesTerritoryGroup                                 AS territory_group,
  -- khach hang
  c.Gender                                              AS gender,
  c.MaritalStatus                                       AS marital_status,
  c.Education                                           AS education,
  c.Occupation                                          AS occupation,
  c.CommuteDistance                                     AS commute_distance,
  SAFE_CAST(CAST(c.NumberCarsOwned AS STRING) AS INT64) AS cars_owned,
  SAFE_CAST(CAST(c.TotalChildren AS STRING) AS INT64)   AS total_children,
  SAFE_CAST(CAST(c.BirthYear AS STRING) AS INT64)       AS birth_year,
  SAFE_CAST(REGEXP_REPLACE(CAST(c.YearlyIncome AS STRING), r'[^0-9.]', '') AS FLOAT64) AS yearly_income
FROM v_sales_clean f
LEFT JOIN `jda-k1.citigo_sales.dim_product`             p  ON f.product_key   = p.ProductKey
LEFT JOIN `jda-k1.citigo_sales.dim_product_subcategory` sc ON p.ProductSubcategoryKey = sc.ProductSubcategoryKey
LEFT JOIN `jda-k1.citigo_sales.dim_sales_territory`     t  ON f.territory_key = t.SalesTerritoryKey
LEFT JOIN `jda-k1.citigo_sales.dim_customer`            c  ON f.customer_key  = c.CustomerKey;
 
-- T1. Doanh thu, loi nhuan, bien theo khu vuc
SELECT territory_group, country, region,
       ROUND(SUM(sales_amount), 0) AS revenue, ROUND(SUM(profit), 0) AS profit,
       ROUND(SAFE_DIVIDE(SUM(profit), SUM(sales_amount)), 4) AS margin,
       COUNT(DISTINCT customer_key) AS customers
FROM v_sales_full GROUP BY territory_group, country, region ORDER BY revenue DESC;
 
-- T2. Tang truong YoY theo quoc gia
WITH t AS (
  SELECT country, yr, SUM(sales_amount) AS revenue FROM v_sales_full WHERE yr BETWEEN 2011 AND 2013 GROUP BY country, yr)
SELECT country, yr, ROUND(revenue, 0) AS revenue,
       ROUND(SAFE_DIVIDE(revenue - LAG(revenue) OVER (PARTITION BY country ORDER BY yr),
                         LAG(revenue) OVER (PARTITION BY country ORDER BY yr)), 4) AS yoy
FROM t ORDER BY country, yr;
 
-- T3. Co cau category trong tung quoc gia
SELECT country, category, ROUND(SUM(sales_amount), 0) AS revenue,
       ROUND(SAFE_DIVIDE(SUM(sales_amount), SUM(SUM(sales_amount)) OVER (PARTITION BY country)), 4) AS share_in_country
FROM v_sales_full GROUP BY country, category ORDER BY country, revenue DESC;
 
-- T4. Gia tri don trung binh theo khu vuc
SELECT country, ROUND(SAFE_DIVIDE(SUM(sales_amount), COUNT(DISTINCT order_number)), 2) AS avg_order_value,
       COUNT(DISTINCT order_number) AS orders
FROM v_sales_full GROUP BY country ORDER BY avg_order_value DESC;
 
 
-- #####################################################################
-- PHAN SCRIPT: DETAIL 4: CO HOI TANG TRUONG (phuc vu phan Recommendation)
-- #####################################################################
 
-- Buoc chuan bi: tao 2 bang tam (chi ton tai trong luc script chay, KHONG can quyen tao bang)
CREATE OR REPLACE TEMP TABLE v_sales_clean AS
SELECT
  SalesOrderNumber                                                    AS order_number,
  SalesOrderLineNumber                                                AS line_number,
  PARSE_DATE('%Y%m%d', CAST(OrderDateKey AS STRING))                  AS order_date,
  ProductKey                                                          AS product_key,
  CustomerKey                                                         AS customer_key,
  SalesTerritoryKey                                                   AS territory_key,
  SAFE_CAST(CAST(OrderQuantity AS STRING) AS INT64)                   AS quantity,
  SAFE_CAST(REPLACE(CAST(UnitPrice AS STRING), ',', '.') AS NUMERIC)         AS unit_price,
  SAFE_CAST(REPLACE(CAST(TotalProductCost AS STRING), ',', '.') AS NUMERIC)  AS total_cost,
  SAFE_CAST(REPLACE(CAST(TaxAmount AS STRING), ',', '.') AS NUMERIC)         AS tax_amount,
  SAFE_CAST(REPLACE(CAST(SalesAmount AS STRING), ',', '.') AS NUMERIC)       AS sales_amount
FROM `jda-k1.citigo_sales.fact_sales`;
 
CREATE OR REPLACE TEMP TABLE v_sales_full AS
SELECT
  f.*,
  f.sales_amount - f.total_cost                         AS profit,
  EXTRACT(YEAR FROM f.order_date)                       AS yr,
  EXTRACT(QUARTER FROM f.order_date)                    AS qtr,
  EXTRACT(MONTH FROM f.order_date)                      AS mth,
  DATE_TRUNC(f.order_date, MONTH)                       AS month_start,
  -- san pham
  p.ProductName                                         AS product_name,
  TRIM(p.ProductLine)                                   AS product_line,
  p.Color                                               AS color,
  SAFE_CAST(REPLACE(CAST(p.ListPrice AS STRING), ',', '.') AS FLOAT64) AS list_price,
  sc.ProductSubcategoryName                             AS subcategory,
  sc.Product_Category                                   AS category,      -- neu loi: doi ten cot theo PHAN 0
  -- khu vuc
  t.SalesTerritoryRegion                                AS region,
  t.SalesTerritoryCountry                               AS country,
  t.SalesTerritoryGroup                                 AS territory_group,
  -- khach hang
  c.Gender                                              AS gender,
  c.MaritalStatus                                       AS marital_status,
  c.Education                                           AS education,
  c.Occupation                                          AS occupation,
  c.CommuteDistance                                     AS commute_distance,
  SAFE_CAST(CAST(c.NumberCarsOwned AS STRING) AS INT64) AS cars_owned,
  SAFE_CAST(CAST(c.TotalChildren AS STRING) AS INT64)   AS total_children,
  SAFE_CAST(CAST(c.BirthYear AS STRING) AS INT64)       AS birth_year,
  SAFE_CAST(REGEXP_REPLACE(CAST(c.YearlyIncome AS STRING), r'[^0-9.]', '') AS FLOAT64) AS yearly_income
FROM v_sales_clean f
LEFT JOIN `jda-k1.citigo_sales.dim_product`             p  ON f.product_key   = p.ProductKey
LEFT JOIN `jda-k1.citigo_sales.dim_product_subcategory` sc ON p.ProductSubcategoryKey = sc.ProductSubcategoryKey
LEFT JOIN `jda-k1.citigo_sales.dim_sales_territory`     t  ON f.territory_key = t.SalesTerritoryKey
LEFT JOIN `jda-k1.citigo_sales.dim_customer`            c  ON f.customer_key  = c.CustomerKey;
 
-- R1. Ty le mua kem: don co xe dap (Bikes) co mua them Accessories/Clothing khong?
WITH o AS (
  SELECT order_number, yr,
         IFNULL(LOGICAL_OR(category = 'Bikes'), FALSE) AS has_bike,
         IFNULL(LOGICAL_OR(category IN ('Accessories', 'Clothing')), FALSE) AS has_addon
  FROM v_sales_full WHERE yr BETWEEN 2011 AND 2013 GROUP BY order_number, yr)
SELECT yr, COUNTIF(has_bike) AS bike_orders,
       COUNTIF(has_bike AND has_addon) AS bike_orders_with_addon,
       ROUND(SAFE_DIVIDE(COUNTIF(has_bike AND has_addon), COUNTIF(has_bike)), 4) AS attach_rate
FROM o GROUP BY yr ORDER BY yr;
 
-- R2. Quy mo gio hang: so dong va gia tri trung binh moi don
SELECT yr, ROUND(AVG(lines), 2) AS avg_lines_per_order, ROUND(AVG(order_rev), 2) AS avg_order_value
FROM (SELECT order_number, yr, COUNT(*) AS lines, SUM(sales_amount) AS order_rev
      FROM v_sales_full WHERE yr BETWEEN 2011 AND 2013 GROUP BY order_number, yr)
GROUP BY yr ORDER BY yr;
 
-- R3. Tang truong cung ky 1-28/1: 2014 so voi 2013 theo category (nen nho 28 ngay, chi mang tinh tham khao)
WITH cutoff AS (SELECT MAX(order_date) AS max_d FROM v_sales_full)
SELECT category,
       ROUND(SUM(IF(yr = 2013, sales_amount, 0)), 0) AS rev_2013_same_period,
       ROUND(SUM(IF(yr = 2014, sales_amount, 0)), 0) AS rev_2014,
       ROUND(SAFE_DIVIDE(SUM(IF(yr = 2014, sales_amount, 0)) - SUM(IF(yr = 2013, sales_amount, 0)),
                         SUM(IF(yr = 2013, sales_amount, 0))), 4) AS growth
FROM v_sales_full CROSS JOIN cutoff
WHERE yr IN (2013, 2014)
  AND EXTRACT(DAYOFYEAR FROM order_date) <= EXTRACT(DAYOFYEAR FROM cutoff.max_d)
GROUP BY category ORDER BY growth DESC;
 
-- R3b. Tang truong ca nam: 2013 so voi 2012 theo category (2 nam day du, dang tin hon R3)
SELECT category,
       ROUND(SUM(IF(yr = 2012, sales_amount, 0)), 0) AS rev_2012,
       ROUND(SUM(IF(yr = 2013, sales_amount, 0)), 0) AS rev_2013,
       ROUND(SAFE_DIVIDE(SUM(IF(yr = 2013, sales_amount, 0)) - SUM(IF(yr = 2012, sales_amount, 0)),
                         SUM(IF(yr = 2012, sales_amount, 0))), 4) AS growth
FROM v_sales_full WHERE yr IN (2012, 2013)
GROUP BY category ORDER BY growth DESC;
 
-- R4. Subcategory giam doanh thu nhieu nhat: 2013 so voi 2012 (ca nam) - ung vien can xem lai
SELECT subcategory,
       ROUND(SUM(IF(yr = 2012, sales_amount, 0)), 0) AS rev_2012,
       ROUND(SUM(IF(yr = 2013, sales_amount, 0)), 0) AS rev_2013,
       ROUND(SUM(IF(yr = 2013, sales_amount, 0)) - SUM(IF(yr = 2012, sales_amount, 0)), 0) AS change
FROM v_sales_full WHERE yr IN (2012, 2013)
GROUP BY subcategory ORDER BY change ASC LIMIT 10;

-- Buoc chuan bi: tao 2 bang tam (chi ton tai trong luc script chay, KHONG can quyen tao bang)
CREATE OR REPLACE TEMP TABLE v_sales_clean AS
SELECT
  SalesOrderNumber                                                    AS order_number,
  SalesOrderLineNumber                                                AS line_number,
  PARSE_DATE('%Y%m%d', CAST(OrderDateKey AS STRING))                  AS order_date,
  ProductKey                                                          AS product_key,
  CustomerKey                                                         AS customer_key,
  SalesTerritoryKey                                                   AS territory_key,
  SAFE_CAST(CAST(OrderQuantity AS STRING) AS INT64)                   AS quantity,
  SAFE_CAST(REPLACE(CAST(UnitPrice AS STRING), ',', '.') AS NUMERIC)         AS unit_price,
  SAFE_CAST(REPLACE(CAST(TotalProductCost AS STRING), ',', '.') AS NUMERIC)  AS total_cost,
  SAFE_CAST(REPLACE(CAST(TaxAmount AS STRING), ',', '.') AS NUMERIC)         AS tax_amount,
  SAFE_CAST(REPLACE(CAST(SalesAmount AS STRING), ',', '.') AS NUMERIC)       AS sales_amount
FROM `jda-k1.citigo_sales.fact_sales`;
 
CREATE OR REPLACE TEMP TABLE v_sales_full AS
SELECT
  f.*,
  f.sales_amount - f.total_cost                         AS profit,
  EXTRACT(YEAR FROM f.order_date)                       AS yr,
  EXTRACT(QUARTER FROM f.order_date)                    AS qtr,
  EXTRACT(MONTH FROM f.order_date)                      AS mth,
  DATE_TRUNC(f.order_date, MONTH)                       AS month_start,
  -- san pham
  p.ProductName                                         AS product_name,
  TRIM(p.ProductLine)                                   AS product_line,
  p.Color                                               AS color,
  SAFE_CAST(REPLACE(CAST(p.ListPrice AS STRING), ',', '.') AS FLOAT64) AS list_price,
  sc.ProductSubcategoryName                             AS subcategory,
  sc.Product_Category                                   AS category,      -- neu loi: doi ten cot theo PHAN 0
  -- khu vuc
  t.SalesTerritoryRegion                                AS region,
  t.SalesTerritoryCountry                               AS country,
  t.SalesTerritoryGroup                                 AS territory_group,
  -- khach hang
  c.Gender                                              AS gender,
  c.MaritalStatus                                       AS marital_status,
  c.Education                                           AS education,
  c.Occupation                                          AS occupation,
  c.CommuteDistance                                     AS commute_distance,
  SAFE_CAST(CAST(c.NumberCarsOwned AS STRING) AS INT64) AS cars_owned,
  SAFE_CAST(CAST(c.TotalChildren AS STRING) AS INT64)   AS total_children,
  SAFE_CAST(CAST(c.BirthYear AS STRING) AS INT64)       AS birth_year,
  SAFE_CAST(REGEXP_REPLACE(CAST(c.YearlyIncome AS STRING), r'[^0-9.]', '') AS FLOAT64) AS yearly_income
FROM v_sales_clean f
LEFT JOIN `jda-k1.citigo_sales.dim_product`             p  ON f.product_key   = p.ProductKey
LEFT JOIN `jda-k1.citigo_sales.dim_product_subcategory` sc ON p.ProductSubcategoryKey = sc.ProductSubcategoryKey
LEFT JOIN `jda-k1.citigo_sales.dim_sales_territory`     t  ON f.territory_key = t.SalesTerritoryKey
LEFT JOIN `jda-k1.citigo_sales.dim_customer`            c  ON f.customer_key  = c.CustomerKey;


-- F1. Xe dap theo dong (subcategory) va nam: nam 2012 doanh thu xe dap giam 17%, dong nao giam?
SELECT subcategory, yr,
       ROUND(SUM(sales_amount), 0) AS revenue,
       ROUND(SUM(profit), 0)       AS profit,
       SUM(quantity)               AS units
FROM v_sales_full
WHERE category = 'Bikes' AND yr BETWEEN 2011 AND 2013
GROUP BY subcategory, yr ORDER BY subcategory, yr;
 
-- F2. Nam 2013: khach moi va khach cu mua category nao? (kiem chung: khach cu quay lai mua phu kien?)
WITH first_order AS (
  SELECT customer_key, MIN(order_date) AS first_date FROM v_sales_full GROUP BY customer_key)
SELECT IF(EXTRACT(YEAR FROM fo.first_date) = 2013, 'New', 'Returning') AS customer_type,
       f.category,
       COUNT(DISTINCT f.customer_key) AS customers,
       ROUND(SUM(f.sales_amount), 0)  AS revenue
FROM v_sales_full f JOIN first_order fo USING (customer_key)
WHERE f.yr = 2013
GROUP BY customer_type, f.category ORDER BY customer_type, revenue DESC;
 
-- F3. Nam 2013: don co xe dap va don chi mua phu kien/quan ao (giai thich vi sao AOV giam)
WITH o AS (
  SELECT order_number,
         IFNULL(LOGICAL_OR(category = 'Bikes'), FALSE) AS has_bike,
         SUM(sales_amount) AS rev
  FROM v_sales_full WHERE yr = 2013 GROUP BY order_number)
SELECT has_bike, COUNT(*) AS orders, ROUND(SUM(rev), 0) AS revenue, ROUND(AVG(rev), 0) AS avg_order_value
FROM o GROUP BY has_bike;
 
-- F4. Co cau mau xe dap (model) theo nam: vi sao 2012 so don tang 47% nhung doanh thu giam 17%? (gia tri don 3.193 -> 1.787)
SELECT REGEXP_EXTRACT(product_name, r'^([A-Za-z]+-[0-9]+)') AS model_family, yr,
       ROUND(SUM(sales_amount), 0) AS revenue,
       SUM(quantity)               AS units,
       ROUND(SAFE_DIVIDE(SUM(sales_amount), SUM(quantity)), 0) AS avg_price
FROM v_sales_full
WHERE category = 'Bikes' AND yr BETWEEN 2011 AND 2013
GROUP BY model_family, yr ORDER BY model_family, yr;





