
DROP TABLE IF EXISTS dbo.fact_marketing_spend;
DROP TABLE IF EXISTS dbo.fact_orders;
DROP TABLE IF EXISTS dbo.dim_month;
DROP TABLE IF EXISTS dbo.dim_platform;
DROP TABLE IF EXISTS dbo.dim_date;
DROP TABLE IF EXISTS dbo.dim_channel;
DROP TABLE IF EXISTS dbo.dim_category;
GO


CREATE TABLE dbo.dim_category (
    category_key   INT IDENTITY(1,1) PRIMARY KEY,
    category_name  NVARCHAR(100) NOT NULL UNIQUE
);
GO

CREATE TABLE dbo.dim_channel (
    channel_key    INT IDENTITY(1,1) PRIMARY KEY,
    channel_name   NVARCHAR(100) NOT NULL UNIQUE
);
GO

CREATE TABLE dbo.dim_platform (
    platform_key   INT IDENTITY(1,1) PRIMARY KEY,
    platform_name  NVARCHAR(100) NOT NULL UNIQUE
);
GO

CREATE TABLE dbo.dim_date (
    date_key       INT PRIMARY KEY,        
    full_date      DATE NOT NULL,
    year           INT NOT NULL,
    month          INT NOT NULL,
    month_name     NVARCHAR(20) NOT NULL,
    quarter        INT NOT NULL,
    year_month     CHAR(7) NOT NULL         
);
GO


CREATE TABLE dbo.dim_month (
    month_key      INT IDENTITY(1,1) PRIMARY KEY,
    year_month     CHAR(7) NOT NULL UNIQUE,  
    year           INT NOT NULL,
    month          INT NOT NULL,
    month_name     NVARCHAR(20) NOT NULL
);
GO



INSERT INTO dbo.dim_category (category_name)
SELECT DISTINCT primary_category
FROM dbo.Orders
ORDER BY primary_category;
GO

INSERT INTO dbo.dim_channel (channel_name)
SELECT DISTINCT channel
FROM dbo.Orders
ORDER BY channel;
GO

INSERT INTO dbo.dim_platform (platform_name)
SELECT DISTINCT platform
FROM dbo.Marketing_Spend
ORDER BY platform;
GO


DECLARE @min_order_date DATE, @max_order_date DATE;
SELECT @min_order_date = MIN(order_date), @max_order_date = MAX(order_date)
FROM dbo.Orders;

;WITH DateSeq AS (
    SELECT @min_order_date AS d
    UNION ALL
    SELECT DATEADD(DAY, 1, d) FROM DateSeq
    WHERE d < @max_order_date
)
INSERT INTO dbo.dim_date (date_key, full_date, year, month, month_name, quarter, year_month)
SELECT
    CONVERT(INT, FORMAT(d, 'yyyyMMdd'))          AS date_key,
    d                                             AS full_date,
    YEAR(d)                                       AS year,
    MONTH(d)                                      AS month,
    DATENAME(MONTH, d)                            AS month_name,
    DATEPART(QUARTER, d)                          AS quarter,
    FORMAT(d, 'yyyy-MM')                          AS year_month
FROM DateSeq
OPTION (MAXRECURSION 0);
GO

INSERT INTO dbo.dim_month (year_month, year, month, month_name)
SELECT DISTINCT
    ms.month                                                  AS year_month,
    CAST(LEFT(ms.month, 4) AS INT)                            AS year,
    CAST(RIGHT(ms.month, 2) AS INT)                           AS month,
    DATENAME(MONTH, DATEFROMPARTS(CAST(LEFT(ms.month,4) AS INT), CAST(RIGHT(ms.month,2) AS INT), 1))
FROM dbo.Marketing_Spend ms
ORDER BY 1;
GO


CREATE TABLE dbo.fact_orders (
    order_id          NVARCHAR(20) PRIMARY KEY,  
    date_key          INT NOT NULL REFERENCES dbo.dim_date(date_key),
    category_key      INT NOT NULL REFERENCES dbo.dim_category(category_key),
    channel_key       INT NOT NULL REFERENCES dbo.dim_channel(channel_key),
    gross_revenue     DECIMAL(12,2),
    net_revenue       DECIMAL(12,2),
    discount_amount   DECIMAL(12,2),
    shipping_cost     DECIMAL(12,2),
    product_cost      DECIMAL(12,2),
    platform_fee      DECIMAL(12,2),
    transaction_fee   DECIMAL(12,2),
    refund_amount     DECIMAL(12,2),
    profit            DECIMAL(12,2),
    is_returned       BIT
);
GO

INSERT INTO dbo.fact_orders (
    order_id, date_key, category_key, channel_key,
    gross_revenue, net_revenue, discount_amount, shipping_cost,
    product_cost, platform_fee, transaction_fee, refund_amount,
    profit, is_returned
)
SELECT
    o.order_id,
    CONVERT(INT, FORMAT(o.order_date, 'yyyyMMdd')) AS date_key,
    dc.category_key,
    dch.channel_key,
    o.gross_revenue, o.net_revenue, o.discount_amount, o.shipping_cost,
    o.product_cost, o.platform_fee, o.transaction_fee, o.refund_amount,
    o.profit,
    CASE WHEN o.returned = 'Yes' THEN 1 ELSE 0 END
FROM dbo.Orders o
JOIN dbo.dim_category dc  ON dc.category_name = o.primary_category
JOIN dbo.dim_channel dch  ON dch.channel_name = o.channel;
GO


CREATE TABLE dbo.fact_marketing_spend (
    month_key           INT NOT NULL REFERENCES dbo.dim_month(month_key),
    platform_key         INT NOT NULL REFERENCES dbo.dim_platform(platform_key),
    spend                DECIMAL(12,2),
    impressions          BIGINT,
    clicks               BIGINT,
    conversions          INT,
    revenue_attributed   DECIMAL(14,2),
    PRIMARY KEY (month_key, platform_key)
);
GO

INSERT INTO dbo.fact_marketing_spend (
    month_key, platform_key, spend, impressions, clicks, conversions, revenue_attributed
)
SELECT
    dm.month_key,
    dp.platform_key,
    ms.spend, ms.impressions, ms.clicks, ms.conversions, ms.revenue_attributed
FROM dbo.Marketing_Spend ms
JOIN dbo.dim_month dm    ON dm.year_month = ms.month
JOIN dbo.dim_platform dp ON dp.platform_name = ms.platform;
GO


SELECT
    (SELECT COUNT(*) FROM dbo.Orders)      AS orders_row_count,
    (SELECT COUNT(*) FROM dbo.fact_orders) AS fact_row_count;
GO

SELECT
    (SELECT COUNT(*) FROM dbo.Marketing_Spend)         AS marketing_row_count,
    (SELECT COUNT(*) FROM dbo.fact_marketing_spend)    AS fact_marketing_row_count;
GO


SELECT
    dc.category_name,
    COUNT(*)                                   AS orders,
    SUM(f.gross_revenue)                       AS gross_revenue,
    SUM(f.net_revenue)                         AS net_revenue,
    SUM(f.profit)                              AS profit,
    SUM(f.profit) / NULLIF(SUM(f.gross_revenue), 0)      AS profit_margin_pct,
    SUM(CAST(f.is_returned AS INT))            AS returns,
    SUM(CAST(f.is_returned AS INT)) * 1.0 / COUNT(*)     AS return_rate_pct
FROM dbo.fact_orders f
JOIN dbo.dim_category dc ON dc.category_key = f.category_key
GROUP BY dc.category_name
ORDER BY profit DESC;
GO


SELECT
    dch.channel_name,
    COUNT(*)                                   AS orders,
    SUM(f.gross_revenue)                       AS gross_revenue,
    SUM(f.net_revenue)                         AS net_revenue,
    SUM(f.profit)                              AS profit,
    SUM(f.profit) / NULLIF(SUM(f.gross_revenue), 0)      AS profit_margin_pct,
    SUM(f.platform_fee)                        AS platform_fee,
    SUM(f.platform_fee) / NULLIF(SUM(f.gross_revenue), 0) AS platform_fee_pct_of_rev
FROM dbo.fact_orders f
JOIN dbo.dim_channel dch ON dch.channel_key = f.channel_key
GROUP BY dch.channel_name
ORDER BY profit DESC;
GO

SELECT
    dp.platform_name,
    SUM(fm.spend)               AS total_spend,
    SUM(fm.revenue_attributed)  AS revenue_attributed,
    SUM(fm.revenue_attributed) / NULLIF(SUM(fm.spend), 0)   AS roas,
    SUM(fm.clicks)              AS total_clicks,
    SUM(fm.conversions)         AS total_conversions,
    SUM(fm.spend) / NULLIF(SUM(fm.clicks), 0)               AS cpc,
    SUM(fm.spend) / NULLIF(SUM(fm.conversions), 0)          AS cpa
FROM dbo.fact_marketing_spend fm
JOIN dbo.dim_platform dp ON dp.platform_key = fm.platform_key
GROUP BY dp.platform_name
ORDER BY roas DESC;
GO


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
LEFT JOIN monthly_marketing mm ON mm.year_month = mo.year_month
ORDER BY mo.year_month;
GO