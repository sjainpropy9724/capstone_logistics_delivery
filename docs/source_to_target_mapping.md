# Source-to-Target Mapping and Solution Design

## 1. Solution design (short)

```text
data/*.csv  (read-only originals)
   |
   |-- Python (pandas): src/prepare_shipments.py
   |      validate -> derive fields -> flag bad rows
   |      -> data/processed/shipments_clean.csv + quality_report.md
   |
   |-- Databricks (Unity Catalog, catalog: logistics)
          staging.*_raw  (raw landing, 1:1 with CSVs)
             -> analytics.dim_warehouse, dim_carrier, fact_shipments  (sql/01_build_analytics.sql)
                -> KPI queries Q1-Q9 (sql/02_kpi_queries.sql)
                   -> Databricks AI/BI dashboard + Genie
Tests: tests/test_sources.py (pytest), run locally and in GitHub Actions (.github/workflows/ci.yml)
```

Design choices:
- Original CSVs are never modified.
- `staging` holds raw data; `analytics` holds the curated model (dimensions plus one fact table).
- The same business rules are implemented in Python and in SQL and cross-checked (1,100 shipments, 70 in transit, 573 on time of 1,030 completed).
- No credentials are stored in the repository.

## 2. Source files and keys

| Source | Grain | Primary key | Foreign keys |
|---|---|---|---|
| `shipments.csv` (1,100 rows) | one row per shipment | `shipment_id` | `warehouse_id` -> warehouses, `carrier` -> carriers |
| `warehouses.csv` (500+ rows) | one row per warehouse | `warehouse_id` | - |
| `carriers.csv` (500+ rows) | one row per carrier | `carrier` | - |

## 3. Source to staging (raw landing, no transformation)

| Source file | Staging table | Row count rule |
|---|---|---|
| `shipments.csv` | `logistics.staging.shipments_raw` | equals source (1,100) |
| `warehouses.csv` | `logistics.staging.warehouses_raw` | equals source |
| `carriers.csv` | `logistics.staging.carriers_raw` | equals source |

Types inferred by Databricks: dates as `date`, distances and days as `bigint`, weight and cost as `double`, everything else `string`.

## 4. Staging to analytics

### dim_warehouse (grain: one row per warehouse, PK `warehouse_id`)
| Target column | Source | Rule |
|---|---|---|
| warehouse_id | warehouses_raw.warehouse_id | direct, `SELECT DISTINCT` |
| warehouse_name | warehouses_raw.warehouse_name | direct |
| region | warehouses_raw.region | direct |
| manager | warehouses_raw.manager | direct |

### dim_carrier (grain: one row per carrier, PK `carrier_id`)
| Target column | Source | Rule |
|---|---|---|
| carrier_id | carriers_raw.carrier | renamed |
| service_type | carriers_raw.service_type | direct |
| base_cost | carriers_raw.base_cost | direct |
| contract_sla_hours | carriers_raw.contact_sla_hours | renamed (source column name is misspelled) |

### fact_shipments (grain: one row per shipment, PK `shipment_id`; FK `warehouse_id`, FK `carrier_id`)
| Target column | Source | Rule |
|---|---|---|
| shipment_id | shipments_raw.shipment_id | direct |
| order_date | shipments_raw.order_date | direct |
| order_month | shipments_raw.order_date | `date_trunc('MONTH', order_date)` |
| warehouse_id | shipments_raw.warehouse_id | direct, FK to `dim_warehouse` |
| carrier_id | shipments_raw.carrier | renamed, FK to `dim_carrier` |
| destination_city | shipments_raw.destination_city | direct |
| distance_km | shipments_raw.distance_km | direct |
| weight_kg | shipments_raw.weight_kg | direct |
| shipping_cost | shipments_raw.shipping_cost | direct |
| status | shipments_raw.status | direct (Delivered, Delayed, In Transit, Returned) |
| promised_days | shipments_raw.promised_days | direct |
| actual_days | shipments_raw.actual_days | direct |
| delivery_date | shipments_raw.delivery_date | direct (NULL for in-transit) |
| is_in_transit | status, delivery_date | `status = 'In Transit' OR delivery_date IS NULL` |
| is_late | actual_days, promised_days | `actual_days > promised_days`; NULL if in transit |
| delay_days | actual_days, promised_days | `GREATEST(actual_days - promised_days, 0)`; NULL if in transit |
| cost_per_km | shipping_cost, distance_km | `shipping_cost / distance_km` |
| is_returned | status | `status = 'Returned'` |

## 5. Python mapping (`src/prepare_shipments.py`)

| Input | Output | Notes |
|---|---|---|
| `data/shipments.csv`, `warehouses.csv`, `carriers.csv` | `data/processed/shipments_clean.csv` | same derived fields as `fact_shipments`, plus `dq_issues` and `is_valid` flags |
| validation results | `data/processed/quality_report.md` | counts per check, null counts, late-delivery summary |

## 6. Data quality rules

| Rule | Python | SQL | Result |
|---|---|---|---|
| Unique shipment IDs | yes | yes | 0 duplicates |
| Positive distance, weight and cost | yes | yes | 0 violations |
| Valid warehouse and carrier references | yes | yes | 0 orphans |
| Valid status values | yes | - | 0 invalid |
| Delivery date not before order date | yes | - | 0 violations |
| Non-negative delay | yes (test) | yes | 0 violations |
| In-transit handled without deleting rows | yes | yes | 70 kept |
| Row counts reconciled | yes | yes | 1,100 at every layer |

## 7. Business rules and assumptions
- Late delivery: `actual_days > promised_days`. The `status = 'Delayed'` value is not used for the late flag.
- Completed shipments: not in transit. In-transit shipments have a source `actual_days` value that is treated as an estimate and excluded from late and delay metrics.
- Cost per km is the weighted ratio `SUM(cost) / SUM(distance)`.
- Short-haul shipments (under 30 km, 17 rows) carry flat-style charges and are excluded from cost-per-km rankings but kept in total cost.
- Return rate is returned shipments divided by all shipments.