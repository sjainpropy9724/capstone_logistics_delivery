# Project 2 — Logistics & Delivery Performance Analytics

## Business scenario
A logistics company wants to understand why deliveries are late and where shipping costs are high. Build a simple data pipeline and performance scorecard using shipment, warehouse and carrier data.

## Tools and platform constraints
Use Python, SQL, Snowflake Free Trial and/or Databricks. Microsoft Fabric may be used for a dashboard. Copilot access is not needed.

## Your assignment
Complete the work in the phases below. Use the supplied CSV files as source data. Every CSV contains at least 500 data rows (excluding the header).

### Phase 1 — Data understanding
- Review shipments, warehouse and carrier files.
- Define shipment grain and identify keys.
- Identify how to classify late delivery: `actual_days > promised_days`.

### Phase 2 — Python data quality
- Load all CSVs with pandas.
- Validate unique shipment IDs, positive distance/weight/cost and valid warehouse/carrier references.
- Derive `is_late`, `delay_days` and `cost_per_km`.
- Handle missing delivery dates for shipments still in transit without deleting those records.
- Save a cleaned dataset and a short quality report.

### Phase 3 — SQL analytics
- Load raw files into Snowflake or Databricks.
- Create a shipment fact table and warehouse/carrier dimensions.
- Calculate on-time delivery %, average delay, total shipping cost, cost per km and return rate.
- Compare carrier performance, warehouse performance and destination city performance.
- Find the 10 most delayed destinations and the most expensive carrier per km.

### Phase 4 — Dashboard and business recommendations
- Create a dashboard or SQL report with KPI cards and monthly trend.
- Provide at least 3 recommendations: carrier allocation, warehouse capacity or SLA improvement.
- If Databricks Genie or Snowflake Cortex is available, test questions such as “Which carrier has the highest late-delivery rate?” Otherwise answer with SQL.

### Phase 5 — Git CI/CD
- Commit scripts, SQL and documentation to Git.
- Write tests for unique shipment IDs, valid dimensions, non-negative delay and correct late flag.
- Run tests locally and with GitHub Actions.

## Required deliverables
1. Source-to-target mapping and a short solution design.
2. Python scripts/notebook for validation and transformation.
3. SQL DDL, loading, transformation and analytical queries.
4. A curated analytical layer with documented table grain and keys.
5. At least 5 useful KPIs and 3 business recommendations.
6. Git repository with meaningful commits, README and `.gitignore`.
7. CI pipeline that installs dependencies and runs automated tests.
8. Screenshots or exported results demonstrating successful execution.

## Suggested folder structure
```text
capstone_2_logistics_delivery/
  data/
  notebooks/
  src/
  sql/
  tests/
  .github/workflows/
  README.md
  requirements.txt
```

## Working rules
- Start with the CSV files in `data/`; do not modify the originals.
- Use a separate `staging` and `analytics` schema/database layer.
- Use clear names, comments and simple reusable functions.
- Validate nulls, duplicates, data types, invalid values and referential integrity.
- Do not hardcode credentials. Use environment variables or platform secrets.
- Use the same logical model in Snowflake and Databricks; adapt only platform-specific syntax.
- Do not assume Snowflake Cortex, Databricks Genie or Fabric Copilot is enabled. Complete the core SQL/dashboard work first. Treat AI assistants as optional enhancement.

## Evaluation rubric (100 points)
| Area | Points |
|---|---:|
| Data understanding and source-to-target design | 10 |
| Python ingestion, cleaning and validation | 20 |
| SQL transformations and analytical queries | 20 |
| Snowflake / Databricks implementation | 15 |
| Dashboard, KPIs and business interpretation | 15 |
| Git, tests and CI/CD | 15 |
| Documentation and presentation | 5 |

## Completion checklist
- [x] All source files loaded successfully
- [x] Row counts reconciled between source and staging
- [x] Data quality checks pass
- [x] Curated tables created
- [x] KPI queries produce sensible results
- [x] Automated tests pass locally and in CI
- [x] README explains how to reproduce the solution
