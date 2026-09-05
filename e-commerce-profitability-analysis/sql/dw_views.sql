

DROP VIEW IF EXISTS dbo.vw_category_profitability;
DROP VIEW IF EXISTS dbo.vw_channel_profitability;
DROP VIEW IF EXISTS dbo.vw_marketing_roi;
DROP VIEW IF EXISTS dbo.vw_monthly_profit_vs_marketing;
GO


CREATE VIEW dbo.vw_category_profitability AS
SELECT
    dc.category_name,
    COUNT(*)                                             AS orders,
    SUM(f.gross_revenue)                                 AS gross_revenue,
    SUM(f.net_revenue)                                   AS net_revenue,
    SUM(f.profit)                                        AS profit,
    SUM(f.profit) / NULLIF(SUM(f.gross_revenue), 0)      AS profit_margin_pct,
    SUM(CAST(f.is_returned AS INT))                      AS returns,
    SUM(CAST(f.is_returned AS INT)) * 1.0 / COUNT(*)     AS return_rate_pct
FROM dbo.fact_orders f
JOIN dbo.dim_category dc ON dc.category_key = f.category_key
GROUP BY dc.category_name;
GO

CREATE VIEW dbo.vw_channel_profitability AS
SELECT
    dch.channel_name,
    COUNT(*)                                              AS orders,
    SUM(f.gross_revenue)                                  AS gross_revenue,
    SUM(f.net_revenue)                                    AS net_revenue,
    SUM(f.profit)                                         AS profit,
    SUM(f.profit) / NULLIF(SUM(f.gross_revenue), 0)       AS profit_margin_pct,
    SUM(f.platform_fee)                                   AS platform_fee,
    SUM(f.platform_fee) / NULLIF(SUM(f.gross_revenue), 0) AS platform_fee_pct_of_rev
FROM dbo.fact_orders f
JOIN dbo.dim_channel dch ON dch.channel_key = f.channel_key
GROUP BY dch.channel_name;
GO


CREATE VIEW dbo.vw_marketing_roi AS
SELECT
    dp.platform_name,
    SUM(fm.spend)                                            AS total_spend,
    SUM(fm.revenue_attributed)                               AS revenue_attributed,
    SUM(fm.revenue_attributed) / NULLIF(SUM(fm.spend), 0)    AS roas,
    SUM(fm.clicks)                                            AS total_clicks,
    SUM(fm.conversions)                                       AS total_conversions,
    SUM(fm.spend) / NULLIF(SUM(fm.clicks), 0)                AS cpc,
    SUM(fm.spend) / NULLIF(SUM(fm.conversions), 0)           AS cpa
FROM dbo.fact_marketing_spend fm
JOIN dbo.dim_platform dp ON dp.platform_key = fm.platform_key
GROUP BY dp.platform_name;
GO


CREATE VIEW dbo.vw_monthly_profit_vs_marketing AS
WITH monthly_orders AS (
    SELECT dd.year_month, SUM(f.profit) AS profit, SUM(f.gross_revenue) AS gross_revenue
    FROM dbo.fact_orders f
    JOIN dbo.dim_date dd ON dd.date_key = f.date_key
    GROUP BY dd.year_month
),
monthly_marketing AS (
    SELECT dm.year_month, SUM(fm.spend) AS total_spend, SUM(fm.revenue_attributed) AS revenue_attributed
    FROM dbo.fact_marketing_spend fm
    JOIN dbo.dim_month dm ON dm.month_key = fm.month_key
    GROUP BY dm.year_month
)
SELECT
    mo.year_month,
    mo.gross_revenue   AS order_gross_revenue,
    mo.profit          AS order_profit,
    mm.total_spend,
    mm.revenue_attributed
FROM monthly_orders mo
LEFT JOIN monthly_marketing mm ON mm.year_month = mo.year_month;
GO


SELECT * FROM dbo.vw_category_profitability ORDER BY profit DESC;
SELECT * FROM dbo.vw_channel_profitability ORDER BY profit DESC;
SELECT * FROM dbo.vw_marketing_roi ORDER BY roas DESC;
SELECT * FROM dbo.vw_monthly_profit_vs_marketing ORDER BY year_month;
GO
