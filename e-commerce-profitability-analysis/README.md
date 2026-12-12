# BrightCart — E-Commerce Profitability Analysis

An end-to-end analytics project that reports order profitability by product category and sales channel, and measures marketing efficiency separately by platform. Built with **T-SQL (SQL Server)** for data modeling and **Power BI** for reporting.

## Business Scenario

This portfolio case study asks three questions about an e-commerce business:

- Which product categories and sales channels are actually profitable, once real costs are factored in?
- How efficient is marketing spend, by platform (ROAS, CPC, CPA)?
- How does monthly profit trend against monthly marketing investment?

## Data Sources

| File | Rows | Grain | Notes |
|---|---|---|---|
| `orders.xlsx` | 2,000 | 1 row per order | order date, channel, category, revenue, costs, fees, returns, profit |
| `marketing_spend.xlsx` | 144 | 1 row per platform per month | spend, impressions, clicks, conversions, revenue attributed |
| `products.xlsx` | 207 SKUs | 1 row per product | category, sub-category, unit cost, selling price — **not used**: no `product_id` key links it to `orders.xlsx`, so it can't be joined into the model |

## Data Model

A star schema was built in SQL Server:

- **Fact tables:** `fact_orders` (one row per order, linked to a daily date dimension), `fact_marketing_spend` (one row per platform and month)
- **Dimension tables:** `dim_category`, `dim_channel`, `dim_date`, `dim_month`, `dim_platform`

`fact_marketing_spend` is deliberately joined through its own `dim_month` (not `dim_date`), because it has monthly grain while the orders are at order grain — joining a monthly fact directly to a daily dimension on a shared "year-month" column would fan out every SUM() across all days in that month.

Four reporting views wrap the model for BI consumption:

- `vw_category_profitability`
- `vw_channel_profitability`
- `vw_marketing_roi`
- `vw_monthly_profit_vs_marketing`

See [`dw_schema.sql`](./sql/dw_schema.sql) for table/dimension creation and [`dw_views.sql`](./sql/dw_views.sql) for the reporting views.

## Dashboard

Built in Power BI Desktop, two pages:

**Overview** — 4 KPI cards (Total Profit, Total Revenue, Overall Profit Margin %, Total Marketing Spend), Profit by Category, Profit by Channel

**Marketing & Trend** — Overall ROAS card, ROAS by Platform, monthly Order Profit vs. Marketing Spend trend line

Key DAX measures (in a dedicated `_Measures` table):

```dax
Total Profit = SUM(vw_category_profitability[profit])
Total Revenue = SUM(vw_category_profitability[gross_revenue])
Overall Profit Margin % = DIVIDE([Total Profit], [Total Revenue], 0)
Total Marketing Spend = SUM(vw_marketing_roi[total_spend])
Overall ROAS = DIVIDE(SUM(vw_marketing_roi[revenue_attributed]), SUM(vw_marketing_roi[total_spend]), 0)
```

## Key Findings

- **Website** and **Mobile App** are by far the most profitable channels; Marketplace and Social Commerce trail well behind.
- **Electronics** leads category profit in absolute dollars, though not necessarily the highest margin — see the dashboard for the margin-vs-volume trade-off across categories.
- Marketing efficiency (ROAS) varies meaningfully by platform — see the Marketing & Trend page for the platform ranking.

## Methodology Notes & Limitations

- **Marketing spend could not be reconciled to order-level profit.** `marketing_spend.xlsx` reports platform spend of 503,506.14 compared with gross order revenue of 277,969.13 in the bundled workbooks. A shared order-to-marketing attribution key is absent. This means marketing cost is analyzed on its own (platform-to-platform ROAS/CPC/CPA comparisons) rather than blended into the per-order profit figure — treating the two as directly reconcilable would have produced a misleading blended number.
- **Partial-month data at both ends of the date range:** January 2024 has only 2 orders, and January 2026 has only 3 orders with no matching marketing spend row — both look like the dataset simply starts/cuts off mid-month. These months are included as-is; be cautious reading too much into single-month spikes at either edge of the monthly trend chart.
- **`products.xlsx` is unused** — no shared key with `orders.xlsx`, so product/SKU-level detail isn't reflected in this model.
- **`region` and `payment_method`** (present in the raw `orders.xlsx`) were not carried into the star schema — out of scope for the current set of views.

## Reproduce the report

1. In a disposable SQL Server database, import `data/orders.xlsx` and `data/marketing_spend.xlsx` into `dbo.Orders` and `dbo.Marketing_Spend`. Match column names to the schema script. Import the month as YYYY-MM text, order dates as dates, and monetary fields as numeric values.
2. Run [the schema script](./sql/dw_schema.sql) and then [the reporting views](./sql/dw_views.sql) in SSMS. The scripts drop and rebuild their reporting tables and views. Keep the input tables separate.
3. Check that the fact tables contain 2,000 orders and 144 month-platform rows. The supplied workbooks have unique keys at both grains.
4. Open [the Power BI report](./Power_BI/BrightCart_Profitability_Dashboard.pbix) in Power BI Desktop. To refresh, configure the SQL Server and database for the four views in Data Source Settings.

## SQL Server verification

A SQL Server 2025 rebuild reconciled 2,000 orders and 144 month-platform records. Gross order revenue was 277,969.13, order profit was 56,333.83, and platform spend was 503,506.14. Workbook aggregates matched the reporting views across eight categories, four channels, six platforms, and 25 order months.

Install Python 3.10+, ODBC Driver 18 for SQL Server and the dependencies below. Run the verifier from this project directory with Windows authentication and permission to create a database on a local development instance. It creates a uniquely named database and removes it when verification finishes.

~~~powershell
python -m pip install -r tests/requirements.txt
python tests/verify_warehouse.py --server '.\SQLEXPRESS'
~~~

### Power BI Desktop captures

The two pages below were captured from the published report in standard Power BI Desktop. The original PBIX remains compatible with its Report Server Desktop edition.

![BrightCart Overview with revenue, profit, spend, and category and channel charts](docs/screenshots/overview.jpg)

![Marketing and Trend with platform ROAS and monthly order profit and spend](docs/screenshots/marketing-and-trend.jpg)

## Power BI verification

The existing Power BI Desktop report refreshed successfully against its local SQL Server data source. The refreshed model returned revenue of 277,969.13, order profit of 56,333.83, and marketing spend of 503,506.14. Margin (20.2662%) and ROAS (16.1798×) also matched ratios independently calculated from workbook totals.

Run the following in DAX query view after refreshing.

~~~dax
EVALUATE
ROW(
    "Gross revenue", [Total Revenue],
    "Order profit", [Total Profit],
    "Marketing spend", [Total Marketing Spend],
    "Profit margin", [Overall Profit Margin %],
    "ROAS", [Overall ROAS]
)
~~~

Each workbook matches the earlier project CSV field for field. The upstream publisher and redistribution terms remain unverified. See [data provenance and marketing attribution](docs/DATA_PROVENANCE.md) for fingerprints, evidence, and interpretation limits.

The case-study framing follows the [Analyst Builder project catalog](https://analystbuilder.com/projects). SQL verification and the [Persian interview guide](docs/INTERVIEW_GUIDE_FA.md) were developed with AI assistance.

## Tools

SQL Server / SSMS · T-SQL · Power BI Desktop · DAX

