"""Rebuild BrightCart in a temporary SQL Server database and reconcile its views."""
import argparse
from collections import defaultdict
from contextlib import closing
from decimal import Decimal
from pathlib import Path
import re
from uuid import uuid4

import pyodbc
from openpyxl import load_workbook

ROOT = Path(__file__).resolve().parents[1]
ORDERS = {
    "order_id": "nvarchar(20) PRIMARY KEY",
    "order_date": "date NOT NULL",
    "primary_category": "nvarchar(100) NOT NULL",
    "channel": "nvarchar(100) NOT NULL",
    "returned": "nvarchar(3) NOT NULL CHECK (returned IN ('Yes','No'))",
    **{name: "decimal(12,2) NOT NULL" for name in (
        "gross_revenue", "net_revenue", "discount_amount", "shipping_cost",
        "product_cost", "platform_fee", "transaction_fee", "refund_amount", "profit",
    )},
}
MARKETING = {
    "month": "char(7) NOT NULL",
    "platform": "nvarchar(100) NOT NULL",
    "spend": "decimal(12,2) NOT NULL",
    "impressions": "bigint NOT NULL",
    "clicks": "bigint NOT NULL",
    "conversions": "int NOT NULL",
    "revenue_attributed": "decimal(14,2) NOT NULL",
}


def load(cursor, table, filename, columns, key=None):
    book = load_workbook(ROOT / "data" / filename, read_only=True, data_only=True)
    try:
        values = book.active.values
        headers = next(values)
        indices = [headers.index(column) for column in columns]
        rows = [dict(zip(columns, (row[index] for index in indices), strict=True)) for row in values]
    finally:
        book.close()

    definitions = [f"[{name}] {kind}" for name, kind in columns.items()]
    if key:
        definitions.append("PRIMARY KEY ([month], [platform])")
    cursor.execute(f"CREATE TABLE dbo.{table} ({', '.join(definitions)})")
    placeholders = ", ".join("?" for _ in columns)
    cursor.executemany(f"INSERT INTO dbo.{table} VALUES ({placeholders})", [tuple(row.values()) for row in rows])
    return rows


def money(value):
    return Decimal(str(value)).quantize(Decimal("0.01"))


def grouped(rows, key, amount_fields, count=False):
    totals = defaultdict(lambda: [0] * (len(amount_fields) + count))
    for row in rows:
        result = totals[key(row)]
        for index, field in enumerate(amount_fields):
            result[index] += money(row[field])
        if count:
            result[-1] += 1
    return {group: tuple(values) for group, values in totals.items()}


def compare(cursor, query, expected, label):
    actual = {row[0]: tuple(row[1:]) for row in cursor.execute(query)}
    if actual != expected:
        differing = sorted(key for key in actual.keys() | expected.keys() if actual.get(key) != expected.get(key))
        raise ValueError(f"{label} differs for {differing[:10]}")
    print(f"{label}: reconciled {len(actual)} groups")


def verify(cursor, orders, marketing):
    counts = tuple(cursor.execute("SELECT (SELECT COUNT(*) FROM dbo.fact_orders), (SELECT COUNT(*) FROM dbo.fact_marketing_spend)").fetchone())
    if counts != (len(orders), len(marketing)):
        raise ValueError(f"Fact counts did not reconcile: {counts}")
    order_fields = ("gross_revenue", "profit")
    marketing_fields = ("spend", "revenue_attributed")
    for field, view in (("primary_category", "category"), ("channel", "channel")):
        expected = grouped(orders, lambda row: row[field], order_fields, count=True)
        compare(cursor, f"SELECT {view}_name, gross_revenue, profit, orders FROM dbo.vw_{view}_profitability", expected, view)
    compare(cursor, "SELECT platform_name, total_spend, revenue_attributed FROM dbo.vw_marketing_roi",
            grouped(marketing, lambda row: row["platform"], marketing_fields), "platform")
    orders_by_month = grouped(orders, lambda row: row["order_date"].strftime("%Y-%m"), order_fields)
    marketing_by_month = grouped(marketing, lambda row: row["month"], marketing_fields)
    monthly = {month: totals + marketing_by_month.get(month, (None, None)) for month, totals in orders_by_month.items()}
    compare(cursor, "SELECT year_month, order_gross_revenue, order_profit, total_spend, revenue_attributed FROM dbo.vw_monthly_profit_vs_marketing",
            monthly, "order month")
    print(f"Order rows: {counts[0]:,}. Marketing rows: {counts[1]:,}.")
    print(f"Gross revenue: {sum(money(row['gross_revenue']) for row in orders):,.2f}. "
          f"Order profit: {sum(money(row['profit']) for row in orders):,.2f}. "
          f"Marketing spend: {sum(money(row['spend']) for row in marketing):,.2f}.")
    print("Marketing-only months:", ", ".join(sorted(marketing_by_month.keys() - orders_by_month.keys())) or "none")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--server", default=r".\SQLEXPRESS")
    args = parser.parse_args()
    connection_string = (
        "DRIVER={ODBC Driver 18 for SQL Server};"
        f"SERVER={{{args.server.replace('}', '}}')}}};DATABASE=master;"
        "Trusted_Connection=yes;Encrypt=yes;TrustServerCertificate=yes;"
    )
    database = "BrightCart_Verify_" + uuid4().hex
    with closing(pyodbc.connect(connection_string, autocommit=True)) as connection:
        cursor = connection.cursor()
        cursor.execute(f"CREATE DATABASE [{database}]")
        try:
            cursor.execute(f"USE [{database}]")
            orders = load(cursor, "Orders", "orders.xlsx", ORDERS)
            marketing = load(cursor, "Marketing_Spend", "marketing_spend.xlsx", MARKETING, key=True)
            for name in ("dw_schema.sql", "dw_views.sql"):
                source = (ROOT / "sql" / name).read_text(encoding="utf-8-sig")
                for batch in re.split(r"^\s*GO\s*$", source, flags=re.MULTILINE | re.IGNORECASE):
                    if batch.strip():
                        cursor.execute(batch)
                        while cursor.nextset():
                            pass
            verify(cursor, orders, marketing)
        finally:
            cursor.execute("USE master")
            cursor.execute(f"DROP DATABASE [{database}]")


if __name__ == "__main__":
    main()
