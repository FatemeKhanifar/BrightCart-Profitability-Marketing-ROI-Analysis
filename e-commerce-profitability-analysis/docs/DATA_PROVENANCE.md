# BrightCart data provenance

The published Excel workbooks correspond to CSVs retained with an earlier revision of this project. A value-by-value review on 12 December 2026 confirmed matching column names, ordered business keys and cell values in all three pairs. Date fields were compared as ISO calendar dates and amounts as decimal values. The earlier analysis records importing three source files into SQL Server via SSMS.

| Workbook | Business key | Rows | SHA-256 |
| --- | --- | ---: | --- |
| `orders.xlsx` | `order_id` | 2,000 | `0533a4ff5a308a18ce2ac2b385b0d45ba672d069003a5861215363d071b65f46` |
| `marketing_spend.xlsx` | `month`, `platform` | 144 | `79ec479b070c39ed3de67b2141c71b212459cdd135ceef9ef08417f809621d58` |
| `products.xlsx` | `product_id` | 207 | `9792086724ac5d2e3a022ca837aa09f496501545014ef8b6037855f3b9c34619` |

The CSV copies, prior notes, and workbook contents do not establish the upstream publisher, collection dates, whether the records are synthetic, or redistribution rights. The [Analyst Builder project catalog](https://analystbuilder.com/projects) documents the guided project idea. The exact workbook source remains unconfirmed. The current report uses `orders.xlsx` and `marketing_spend.xlsx`. The unjoined product workbook has been removed from the current branch and its fingerprint is retained here for provenance.

## Marketing attribution

Order profit measures revenue, returns and costs reported in the order file. Marketing spend and platform-attributed revenue are available at platform-month grain. The files have no order identifier, touchpoint history or cross-platform attribution rule in common. A shared month supports side-by-side trends only.

- ROAS divides total platform-attributed revenue by total platform spend. CPC and CPA divide total spend by total clicks and conversions. These use ratios of sums and return an undefined result when the denominator is zero.
- Attributed revenue cannot be reconciled to order revenue. Cross-platform overlap, attribution windows, conversion deduplication and incrementality are unknown. Treat the results as platform-reported efficiency.
- January 2026 has three orders and no marketing records. A blank marketing value means unavailable for that month.

AI assistance was used to compare the workbook and CSV copies and document the findings.
