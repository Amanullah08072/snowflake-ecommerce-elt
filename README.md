# Snowflake E-commerce ELT Pipeline

An end-to-end ELT pipeline built on Snowflake — raw CSV files land in Amazon S3,
get staged into Snowflake via an external stage, loaded using `COPY INTO`, and
transformed in SQL for analytics. I attempted the Storage Integration + IAM
role trust approach first (the AWS-recommended production pattern) but hit a
persistent `sts:AssumeRole` issue tied to a newer AWS region; full debugging
notes are in `docs/s3_connection_steps.md`. For this PoC I used an IAM user
with access keys to keep moving, and documented the production approach as a
follow-up.

## Architecture

```
S3 (raw CSVs)
   -> External Stage (s3_stage, IAM user credentials)
   -> COPY INTO
   -> Snowflake tables (customers, products, orders, order_items, payments)
   -> Analytical SQL (joins, CTEs, window functions)
```

## Schema

| Table | Description | Rows |
|---|---|---|
| `customers` | Customer master data | 200 |
| `products` | Product catalog | 20 |
| `orders` | Order header | 500 |
| `order_items` | Line items per order | ~1200 |
| `payments` | Payment per order | ~410 |

## What's in this repo

- `sql/01_setup.sql` — database, schema, warehouse setup
- `sql/02_create_tables.sql` — table DDL
- `sql/03_s3_integration.sql` — stage + file format setup
- `sql/04_load_data.sql` — COPY INTO statements
- `sql/05_analytics_queries.sql` — 9 analytical queries (joins, CTEs, window functions)
- `data/` — sample CSV files used for this PoC
- `docs/s3_connection_steps.md` — full debugging notes, including the Storage
  Integration attempt that didn't resolve and the access-key approach that did

## Key learnings

- Snowflake is OLAP-first — foreign keys are not enforced; bulk load throughput
  matters more than row-level referential integrity
- ELT vs ETL — Snowflake's native pattern is "load raw, transform inside the
  warehouse" using SQL
- Storage Integration + IAM role trust is the production-recommended way to
  connect S3 without hardcoded credentials, but region-specific AWS
  configuration (STS activation) can still block it — see `docs/` for the
  full debugging trail
- GROUP BY vs window functions — when to aggregate down to one row per group vs
  when to preserve row-level detail

## Next steps (in progress)

- Time Travel + Zero Copy Clone
- Streams + Tasks for CDC
- Dynamic Tables for the analytics layer

## Author

Amanullah S — Data Engineer
