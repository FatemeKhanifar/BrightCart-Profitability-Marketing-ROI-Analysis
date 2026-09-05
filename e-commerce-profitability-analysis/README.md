# BrightCart — E-Commerce Profitability Analysis

An end-to-end analytics project that calculates true profitability for an e-commerce brand — by product category, sales channel, and marketing platform — after accounting for shipping, returns, platform fees, and marketing spend. Built with **T-SQL (SQL Server)** for data modeling and **Power BI** for reporting.

## Business Scenario

Acting as a financial analyst for an e-commerce brand ("BrightCart"), the goal was to move beyond simple gross revenue and answer:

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

- **Fact tables:** `fact_orders` (daily grain), `fact_marketing_spend` (monthly grain)
- **Dimension tables:** `dim_category`, `dim_channel`, `dim_date`, `dim_month`, `dim_platform`

`fact_marketing_spend` is deliberately joined through its own `dim_month` (not `dim_date`), because it's reported at monthly grain while orders are daily — joining a monthly fact directly to a daily dimension on a shared "year-month" column would fan out every SUM() across all days in that month.

Four reporting views wrap the model for BI consumption:

- `vw_category_profitability`
- `vw_channel_profitability`
- `vw_marketing_roi`
- `vw_monthly_profit_vs_marketing`

See [`dw_schema.sql`](./dw_schema.sql) for table/dimension creation and [`dw_views.sql`](./dw_views.sql) for the reporting views.

## Dashboard

Built in Power BI Desktop, two pages:

**Overview** — 4 KPI cards (Total Profit, Total Revenue, Overall Profit Margin %, Total Marketing Spend), Profit by Category, Profit by Channel

**Marketing ROI & Monthly Trend** — Overall ROAS card, ROAS by Platform, monthly Order Profit vs. Marketing Spend trend line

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
- Marketing efficiency (ROAS) varies meaningfully by platform — see the Marketing ROI page for the platform ranking.

## Methodology Notes & Limitations

- **Marketing spend could not be reconciled to order-level profit.** `marketing_spend.xlsx` reports company-wide totals (~$492K) roughly 2x the total revenue captured in `orders.xlsx` (~$236K), even excluding partial months. This means marketing cost is analyzed on its own (platform-to-platform ROAS/CPC/CPA comparisons) rather than blended into the per-order profit figure — treating the two as directly reconcilable would have produced a misleading blended number.
- **Partial-month data at both ends of the date range:** January 2024 has only 2 orders, and January 2026 has only 3 orders with no matching marketing spend row — both look like the dataset simply starts/cuts off mid-month. These months are included as-is; be cautious reading too much into single-month spikes at either edge of the monthly trend chart.
- **`products.xlsx` is unused** — no shared key with `orders.xlsx`, so product/SKU-level detail isn't reflected in this model.
- **`region` and `payment_method`** (present in the raw `orders.xlsx`) were not carried into the star schema — out of scope for the current set of views.

## Tools

SQL Server / SSMS · T-SQL · Power BI Desktop · DAX
