# Citigo Sales Analysis

End-to-end analysis of a US bike and accessories company's sales (Dec 2010 – Jan 2014): **Python → BigQuery → SQL → Power BI → insights → recommendations**. Built for the Citigo Data Analyst Recruitment Test (Big Project).

## Business problem
Management lacks a clear view of how revenue and profit changed over time and which products, customers and markets drive them. The goal is to find growth drivers and weak spots, and recommend actions to grow revenue and profit in 2014–2015.

## Key findings
| Metric | Value |
|---|---|
| Total revenue / profit | $29.36M / $12.08M (margin ≈ 41%) |
| Orders / customers | 27,659 / 18,484 |
| Revenue 2011 → 2012 → 2013 | $7.08M → $5.84M (−17.4%) → $16.35M (+180%) |
| Average order value | $3,193 (2011) → $1,787 (2012) → $768 (2013) |
| Repeat customer rate | 37.1% |
| Attach rate (bike orders with add-on) | 87.6% in 2013, but add-ons ≈ 6% of revenue |

- **Growth came from volume, not value:** orders grew 6.5× in 2013 while average order value fell 57%; margin stayed stable.
- **Bikes generate ~95% of profit.** Mountain bikes grew +180% in 2013; Road margin slipped from 39.4% to 36.4%.
- **Concentration risk:** Road-150 was 78% of 2011 revenue and disappeared afterwards; the top 2 models were 53% of 2013 revenue; only 158 of 606 products sell.
- **Customers:** 12,523 new vs 4,906 returning customers in 2013; ages 30–44 bring 54% of revenue.
- **Markets:** the US (32.0%) and Australia (30.9%) generate 63% of revenue; Australia has the highest revenue per customer but the lowest add-on share.

## Recommendations (summary)
1. Raise value per order with bundles and premium add-ons.
2. Convert first-time buyers into repeat customers.
3. Grow Mountain bikes and protect Road/Touring margin.
4. Reduce product concentration and rationalize inactive SKUs.
5. Cross-sell in Australia; grow Europe and Canada.
6. Plan stock and campaigns around June and Q4.

Additional data to collect: marketing spend and channel, returns and discounts, inventory and product lifecycle dates, order-level costs, and sales after 28 Jan 2014 with targets.

## Workflow
1. **Python** – clean the raw files (comma decimals, `yyyymmdd` dates, income text) and load them into BigQuery (`jda-k1.citigo_sales`).
2. **SQL (BigQuery)** – validate data quality and answer the business questions by section (orders, product, customer, territory, growth).
3. **Power BI** – star-schema model, DAX measures, five analysis pages (Overview, Product, Customer, Territory, Growth) with navigation and insight boxes.
4. **Insights** – each insight follows: specific numbers → problem or opportunity → proposed action.
5. **Presentation** – PowerPoint with findings and recommendations.

## Data model
`f_sales` (60,398 order lines) → `d_product` → `d_product_subcategory`; `f_sales` → `d_customer`; `f_sales` → `d_sales_territory`; `f_sales` → `Calendar` (DAX date table).
See [`docs/Citigo_Data_Dictionary_Glossary.docx`](docs/Citigo_Data_Dictionary_Glossary.docx).

## Data notes and limitations
- Only 2011, 2012 and 2013 are full years. Dec 2010 has 3 days; Jan 2014 has 28 days and no bike orders (to be confirmed with the business).
- Profit is gross profit (revenue − product cost); there is no data on marketing, shipping, returns or discounts.
- Monetary values are assumed to share one currency; no conversion applied.

## Repository structure
```
├── data/        # raw source files (or links)
├── python/      # data cleaning and BigQuery loading
├── sql/         # data quality checks and business-question queries
├── powerbi/     # .pbix report
├── docs/        # presentation, test answers, data dictionary, dashboard PDF
└── images/      # dashboard screenshots
```
Power BI file: [https://drive.google.com/drive/folders/15Zt0LPvT_gG8K9TCMSZI_okngtXrEDJz?usp=sharing]

## Tools
Python, Google BigQuery, SQL, Power BI (DAX), PowerPoint.

## Author
Nguyen Tran Thao Nhi
