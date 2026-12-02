# Olist ELT Warehouse (DuckDB + dbt)

An ELT pipeline that loads the public [Olist Brazilian e-commerce dataset](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) into a local analytical warehouse, models it into a tested star-style layer with dbt, and answers business questions from the marts.

```mermaid
flowchart LR
    A[Kaggle CSVs<br/>6 files] -->|src/load_raw.py<br/>all VARCHAR + audit log| B[(DuckDB<br/>raw schema)]
    B -->|dbt staging views<br/>typing, dedupe, cleaning| C[stg_* models]
    C -->|dbt marts tables| D[fct_orders<br/>dim_customers]
    D --> E[mart_monthly_revenue<br/>mart_customer_rfm<br/>mart_delivery_reviews]
    F[GitHub Actions CI] -. runs load + dbt build + tests .-> B
```

## Why it is built this way

| Decision | Reason |
| --- | --- |
| Raw layer lands everything as `VARCHAR` | No silent coercion at ingest; bad values are caught and handled in a visible staging step |
| `raw._load_audit` table | Every load records file, row count and timestamp; the loader fails on a missing or empty file |
| Staging views / mart tables | Cheap, re-runnable cleaning layer; materialised marts for fast queries |
| Reviews deduplicated in staging | Some orders have several reviews; keeping the latest per order keeps joins 1:1 and stops fan-out |
| RFM reference date derived from the data | Output is deterministic and does not change depending on the day it is run |
| Generated sample data + CI | The whole pipeline is reproducible and tested on every push without downloading anything |

## Data quality

36 data tests (including 3 custom SQL tests) run on every `dbt build`:

- uniqueness and not-null on every key; referential integrity from items, payments and orders back to orders and customers
- accepted values for `order_status`, `review_score` (1-5) and RFM segments
- `assert_revenue_reconciles`: total revenue in `fct_orders` equals the sum of source line items
- `assert_one_row_per_order_after_joins`: catches join fan-out
- `assert_delivered_after_purchase`: no order delivered before it was bought

## Run it

```bash
python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt

# Option A - try it instantly on synthetic data with the same schema
make load-sample && make build

# Option B - real data: download the Olist CSVs from Kaggle into data/raw/
make load && make build
```

Then explore the results:

```bash
python -c "import duckdb; print(duckdb.connect('warehouse.duckdb').sql('select * from mart_delivery_reviews'))"
```

`make docs` serves the dbt documentation site with column descriptions and model lineage.

## Models

| Model | Grain | Purpose |
| --- | --- | --- |
| `fct_orders` | order | revenue, payments, delivery timing, days late, review score |
| `dim_customers` | real customer (`customer_unique_id`) | first/last order, order count, lifetime revenue |
| `mart_monthly_revenue` | month | orders, revenue, average order value, month-on-month growth |
| `mart_customer_rfm` | customer | recency/frequency/monetary scores and segment |
| `mart_delivery_reviews` | delay bucket | average review score and share of bad reviews by lateness |

## Results on the real dataset

> Run `make load && make build && make summary` on the real Kaggle data, then paste the printed numbers here (rows loaded, share of one-time customers, revenue share of the top 20% of customers, review score by delivery lateness).

## Possible extensions

- Swap DuckDB for BigQuery or Snowflake using the matching dbt adapter (models are plain SQL)
- Schedule `load` and `build` with Airflow or Prefect
- Add dbt snapshots and source freshness checks
