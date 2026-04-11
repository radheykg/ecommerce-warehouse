# Ecommerce Data Warehouse

A production-grade **ELT data pipeline** and **analytics platform** built with **Snowflake**, **dbt**, and **Streamlit in Snowflake (SiS)**.

Transforms raw Brazilian e-commerce data (Olist) into a fully modeled analytics warehouse with a 6-page interactive dashboard and an AI-powered natural language query agent — deployed entirely within Snowflake.

![Dashboard Preview](image/image.png)

---

## Tech Stack

| Layer | Technology |
|-------|-----------|
| Cloud Data Warehouse | Snowflake |
| Transformation | dbt-core + dbt-snowflake |
| Visualization | Streamlit in Snowflake (SiS) |
| AI / LLM | Snowflake Cortex Complete (mistral-large) |
| Packages | dbt_utils, dbt_expectations, dbt_date |
| Language | SQL, Jinja, Python |

---

## Architecture

```
  CSV Files ──► Snowflake External Stage ──► COPY INTO
                                                │
                                                ▼
                ┌──────────────────────────────────────────────┐
                │              Snowflake Cloud                 │
                │                                              │
                │   RAW ──► STAGING ──► INTERMEDIATE ──► MART  │
                │            (views)      (views)      (tables)│
                │                                        │     │
                │   Streams ──► Dynamic Tables            │     │
                │   (CDC)       (auto-refresh 10min)     │     │
                │                                        │     │
                │   Tasks  ──► Stored Procedures          │     │
                │   (cron)     (DQ health check)         │     │
                │                                        ▼     │
                │                              ┌──────────────┐│
                │                              │  Streamlit   ││
                │                              │  Dashboard   ││
                │                              │  (6 pages)   ││
                │                              └──────────────┘│
                │                              ┌──────────────┐│
                │   Cortex Complete ──────────► │   AI Agent   ││
                │   (mistral-large)             │  (NL → SQL)  ││
                │                              └──────────────┘│
                └──────────────────────────────────────────────┘
```

---

## Dashboard Preview

The Streamlit app is deployed natively inside Snowflake (Streamlit in Snowflake) — no external hosting required. It reads directly from the `MART` schema using Snowpark sessions.

### Executive Summary
KPI cards, revenue trend with 3M moving average, new vs returning customers, cumulative revenue.

![Executive Summary](image/image.png)

### Customer Segmentation (RFM)
RFM segment distribution pie chart, revenue by segment, recency vs monetary scatter plot.

![Customer Segments](image/image2.png)

### Seller Scorecard
Gold/Silver/Bronze/At-Risk tier cards, composite score histogram, SLA vs review score scatter.

![Seller Scorecard](image/image3.png)

### Delivery Performance
Avg fulfillment days, bottleneck stage distribution, fulfillment time histogram.

![Delivery Performance](image/image4.png)

---

## AI Agent — Natural Language to SQL

A separate Streamlit app (`agent_app.py`) powered by **Snowflake Cortex Complete** (`mistral-large`) lets users query the warehouse in plain English. The agent:

1. Takes a natural language question (e.g., *"What was the total revenue by month?"*)
2. Generates a Snowflake SQL query using LLM with full schema context
3. Executes the query and displays results as a table + auto-generated chart

![AI Agent — Natural Language to SQL](image/image%205.png)

**How it works:**
- Uses `SNOWFLAKE.CORTEX.COMPLETE('mistral-large', ...)` to convert questions to SQL
- Schema context includes 6 mart tables with all column names and types
- Deployed as a standalone Streamlit in Snowflake app
- Includes 10 pre-built example questions in the sidebar

**Example questions:**
- *"Which category has the highest revenue?"*
- *"How many gold-tier sellers are there?"*
- *"Show me month-over-month revenue growth"*
- *"Compare revenue across Brazilian seasons"*
- *"Top 10 sellers by composite score"*

---

## Project Structure

```
ecommerce-warehouse/
│
├── image/
│   ├── image.png                           # Executive Summary screenshot
│   ├── image2.png                          # Customer Segments screenshot
│   ├── image3.png                          # Seller Scorecard screenshot
│   ├── image4.png                          # Delivery Performance screenshot
│   └── image 5.png                         # AI Agent screenshot
│
├── streamlit/
│   ├── app.py                              # 6-page Streamlit dashboard (SiS)
│   ├── agent_app.py                        # Cortex AI agent for natural language queries
│   ├── environment.yml                     # Conda dependencies for SiS
│   └── requirements.txt
│
├── snowflake/
│   ├── createdb.sql                        # CREATE DATABASE
│   ├── schema.sql                          # CREATE SCHEMA (raw, staging, intermediate, mart, snapshots)
│   ├── raw_tables_ddl.sql                  # DDL for 9 raw tables + COPY INTO from stage
│   ├── fileformat.sql                      # CSV file format
│   ├── stage.sql                           # External stage for data ingestion
│   ├── grants.sql                          # RBAC: 3 roles, 3 warehouses, least-privilege grants
│   ├── tasks.sql                           # Scheduled tasks (daily dbt run, hourly freshness, weekly DQ)
│   ├── streams_and_dynamic_tables.sql      # CDC streams + auto-refreshing dynamic tables
│   ├── stored_procedures.sql               # SP_DATA_QUALITY_REPORT() — JSON health check
│   └── cortex_analyst_semantic_model.yaml  # Semantic model for Cortex AI
│
├── dbt_project/ecommerce_project/
│   ├── dbt_project.yml
│   ├── packages.yml
│   │
│   ├── models/
│   │   ├── staging/          # 8 models — clean, cast, deduplicate raw data
│   │   ├── intermediate/     # 4 models — reusable business logic
│   │   └── marts/            # 13 models — analytics-ready facts, dims, and marts
│   │
│   ├── macros/               # 6 custom macros (incl. 2 generic tests)
│   ├── seeds/                # brazilian_states.csv, brazilian_holidays.csv
│   ├── snapshots/            # SCD Type 2 on sellers and products
│   ├── tests/                # 4 singular data quality tests
│   └── analyses/             # 3 ad-hoc analytical queries
│
└── README.md
```

---

## Data Model

### Staging Layer — 8 models (views)

| Model | Source | Key Logic |
|-------|--------|-----------|
| `stg_orders` | `olist_orders` | Type casting all timestamps to `TIMESTAMP_NTZ` |
| `stg_customers` | `olist_customers` | City normalization via `clean_city_name` macro |
| `stg_products` | `olist_products` + `olist_category_translation` | English category names via LEFT JOIN |
| `stg_payments` | `olist_order_payments` | Sequential ID preserved for composite keys |
| `stg_order_items` | `olist_order_items` | Price/freight cast to FLOAT |
| `stg_reviews` | `olist_order_reviews` | `has_comment` boolean flag, score range filter (1-5) |
| `stg_sellers` | `olist_sellers` | Deduplicated with `QUALIFY ROW_NUMBER()` |
| `stg_geolocation` | `olist_geolocation` | One row per zip code prefix |

### Intermediate Layer — 4 models (views)

| Model | Purpose |
|-------|---------|
| `int_order_payments` | Pre-aggregates payments per order — prevents fan-out joins downstream |
| `int_order_delivery_funnel` | Hours per fulfillment stage (approve → ship → transit) + bottleneck detection |
| `int_seller_performance` | Seller shipping SLA compliance per order item |
| `int_customer_seller_distance` | Haversine distance (km) between customer and seller zip codes |

### Mart Layer — 13 models (tables)

| Model | Type | Description |
|-------|------|-------------|
| `fact_orders` | Fact (incremental) | Order line items with delivery metrics, payment summary |
| `fact_payments` | Fact | Payment records with BRL→USD conversion |
| `dim_customers` | Dimension | Lifetime value, order count, region, geolocation, segment |
| `dim_products` | Dimension | Volume calc, sales stats, avg review score |
| `dim_sellers` | Dimension | Revenue, SLA metrics, region, geolocation |
| `dim_reviews` | Dimension | Sentiment label (positive/neutral/negative), response time |
| `dim_date` | Dimension | Date spine (2016–2026) with holidays, seasons, weekday flags |
| `mart_rfm_analysis` | Analytics | RFM scoring with `NTILE(5)` + segment labels (champions, at_risk, etc.) |
| `mart_cohort_retention` | Analytics | Monthly cohort retention matrix |
| `mart_monthly_revenue_kpis` | Analytics | MoM growth %, 3M moving avg, cumulative totals, new vs returning |
| `mart_product_affinity` | Analytics | Market basket analysis — support, confidence, lift per category pair |
| `mart_seller_scorecard` | Analytics | Weighted composite score (revenue 25%, SLA 30%, reviews 30%, volume 15%) with tier labels |
| `mart_category_performance` | Analytics | Category revenue trends, seasonality, ranking, review quality |

### DAG (Lineage)

```
Sources (RAW)
  │
  ├─ stg_orders ────────┬──► int_order_delivery_funnel ──► mart_seller_scorecard
  ├─ stg_customers      │                                       │
  ├─ stg_order_items ───┼──► int_seller_performance ─────────────┘
  ├─ stg_payments ──────┼──► int_order_payments
  ├─ stg_products       │        │
  ├─ stg_reviews        │        ▼
  ├─ stg_sellers        ├──► fact_orders (incremental)
  ├─ stg_geolocation    ├──► fact_payments
  │                     │
  Seeds                 ├──► dim_customers ──► mart_rfm_analysis
  ├─ brazilian_states ──┤                         │
  └─ brazilian_holidays ├──► dim_date              ▼
                        │        │          mart_cohort_retention
                        ├──► dim_products   mart_monthly_revenue_kpis
                        ├──► dim_sellers    mart_product_affinity
                        └──► dim_reviews    mart_category_performance
```

---

## dbt Features Demonstrated

| Feature | Implementation |
|---------|---------------|
| **Incremental materialization** | `fact_orders` — only processes new rows via `is_incremental()` |
| **SCD Type 2 snapshots** | `snap_sellers` (check strategy on city, state, zip) |
| **Custom generic tests** | `is_positive` (column > 0), `not_in_future` (no future dates) |
| **Custom schema routing** | `generate_schema_name` — uses custom schema directly (no prefix) |
| **Reusable Jinja macros** | `clean_city_name`, `brl_to_usd`, `delivery_status` |
| **Source freshness** | `loaded_at_field` on `olist_orders` with warn/error thresholds |
| **Seeds** | State→region mapping, Brazilian holiday calendar |
| **Project variables** | `date_spine_start/end`, `brl_to_usd_rate` |
| **Singular tests** | Orphan checks, positive payments, delivered orders have dates |
| **dbt packages** | `dbt_utils` (surrogate keys, date spine), `dbt_expectations` (value ranges), `dbt_date` |
| **Surrogate keys** | All dimension + fact tables via `generate_surrogate_key` |
| **Analyses** | 3 ad-hoc queries (regional delivery, geographic revenue, top categories) |

---

## Snowflake Features

| Feature | Script | Description |
|---------|--------|-------------|
| **RBAC** | `grants.sql` | 3 roles (LOADER, TRANSFORMER, ANALYST), 3 warehouses, least-privilege grants with `FUTURE` grants |
| **Streams** | `streams_and_dynamic_tables.sql` | Append-only CDC streams on orders, order_items, reviews |
| **Dynamic Tables** | `streams_and_dynamic_tables.sql` | Auto-refreshing tables (10min lag) for near-real-time customer orders and seller SLA |
| **Tasks** | `tasks.sql` | Daily dbt run (6 AM UTC), hourly freshness check, weekly DQ summary |
| **Stored Procedures** | `stored_procedures.sql` | `SP_DATA_QUALITY_REPORT()` — returns JSON with row counts, null checks, orphans, freshness, duplicates |
| **Cortex AI** | `agent_app.py` | Natural language SQL agent using `CORTEX.COMPLETE('mistral-large')` with schema context for 6 mart tables |

---

## Setup

### Prerequisites

- Snowflake account
- Python 3.8+

### 1. Snowflake Infrastructure

Run in order inside a Snowflake worksheet:

```sql
-- As ACCOUNTADMIN
SOURCE snowflake/createdb.sql;
SOURCE snowflake/schema.sql;
SOURCE snowflake/fileformat.sql;
SOURCE snowflake/stage.sql;
SOURCE snowflake/raw_tables_ddl.sql;
SOURCE snowflake/grants.sql;

-- Optional: advanced features
SOURCE snowflake/tasks.sql;
SOURCE snowflake/streams_and_dynamic_tables.sql;
SOURCE snowflake/stored_procedures.sql;
```

### 2. dbt Setup

```bash
pip install dbt-snowflake
```

Configure `~/.dbt/profiles.yml`:

```yaml
ecommerce_project:
  target: dev
  outputs:
    dev:
      type: snowflake
      account: <your_account>
      user: <your_user>
      password: <your_password>
      role: TRANSFORMER_ROLE
      database: ECOMMERCE
      warehouse: TRANSFORMING_WH
      schema: staging
      threads: 4
```

### 3. Build the Pipeline

```bash
cd dbt_project/ecommerce_project

dbt deps                    # Install packages
dbt seed                    # Load seeds (states, holidays)
dbt run                     # Build all models
dbt test                    # Run all tests
dbt snapshot                # Run SCD Type 2 snapshots
dbt source freshness        # Check raw data freshness
```

### 4. Deploy the Dashboard

Upload `streamlit/app.py` and `streamlit/environment.yml` to a Snowflake stage, then create a Streamlit app in the Snowflake UI pointing to the stage.

The app uses `snowflake.snowpark.context.get_active_session()` — no credentials needed when running inside Snowflake.

---

## Useful dbt Commands

```bash
# Selective runs
dbt run --select tag:daily
dbt run --select mart_rfm_analysis+       # Model + all downstream
dbt run --select +fact_orders             # Model + all upstream
dbt run --full-refresh                    # Rebuild incremental models

# Override variables
dbt run --vars '{date_spine_end: "2027-12-31"}'
dbt run --vars '{brl_to_usd_rate: 0.18}'

# Documentation
dbt docs generate
dbt docs serve
```

---

## Data Source

[Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) — ~100K orders from 2016–2018 across Brazilian marketplaces. Extended with simulated data through April 2026 via a custom Python script for realistic production-scale testing.

---

## License

This project is for educational and portfolio purposes.
