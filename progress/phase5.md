# Phase 5 - Git, Tests and CI/CD (Progress Notes)

## Objective
Commit scripts, SQL and documentation to Git, write tests for unique shipment IDs, valid dimensions, non-negative delay and the correct late flag, and run the tests locally and with GitHub Actions.

## Git repository
- Remote: GitHub repository `capstone_logistics_delivery`, branch `main`.
- Repository contents: `.github/workflows/ci.yml`, `data/`, `docs/`, `progress/`, `screenshots/`, `sql/`, `src/`, `tests/`, `README.md`, `requirements.txt`, `.gitignore`.
- `.gitignore` excludes generated and local files (`data/processed/`, `__pycache__/`, `.pytest_cache/`). The three source CSVs in `data/` are committed, because the tests read them.
- Original CSVs were never modified.

### Commit history (one commit per phase)
| Commit | Message | CI run |
|---|---|---|
| f982ebf | Phase 2: data quality checks, derived fields and tests | #1, passed |
| a445174 | Phase 3: KPIs checked, analytics done, necessary screenshots taken | #2, passed |
| 556c1f1 | Phase 4: Dashboard made on Databricks and Recommendations attached | #4, passed |
| 9c8e6c5 | Phase 5: README, source-to-target mapping and final documentation | #5, passed |

## Automated tests (`tests/test_sources.py`)
Run with `python -m pytest`. 10 tests, all passing.

| Test | What it checks |
|---|---|
| `test_minimum_row_counts` | every source file has at least 500 rows |
| `test_shipment_ids_are_unique` | no duplicate `shipment_id` |
| `test_warehouse_references_are_valid` | every `warehouse_id` exists in warehouses |
| `test_carrier_references_are_valid` | every carrier exists in carriers |
| `test_status_values_are_valid` | status is Delivered, Delayed, In Transit or Returned |
| `test_numeric_fields_are_positive` | distance, weight and cost are positive |
| `test_delay_days_non_negative` | `delay_days` is never negative |
| `test_is_late_matches_rule_for_delivered` | `is_late` equals `actual_days > promised_days` for completed shipments |
| `test_in_transit_rows_kept_with_unknown_outcome` | no rows deleted; in-transit rows have null `is_late` and `delay_days` |
| `test_cost_per_km_is_positive` | `cost_per_km` is positive |

The four checks named in the README (unique IDs, valid dimensions, non-negative delay, correct late flag) are all covered. Tests run the pipeline functions on the raw CSVs in `data/`, so they work in CI without any generated files.

## CI pipeline (`.github/workflows/ci.yml`)
- Trigger: every push and pull request.
- Runner: `ubuntu-latest`, Python 3.11.
- Steps: checkout, set up Python, `pip install -r requirements.txt` (pandas, numpy, pytest), `pytest -q`.
- Result: all workflow runs shown as passed (green) on GitHub Actions. Screenshot saved for deliverable 8.

## Final checks before submission
- [x] Scripts, SQL and documentation committed with meaningful messages
- [x] Tests written for unique IDs, valid dimensions, non-negative delay and correct late flag
- [x] Tests pass locally (10 passed)
- [x] GitHub Actions runs pass
- [x] `.gitignore` and `requirements.txt` in place
- [x] README explains how to reproduce the solution
- [x] Source-to-target mapping and solution design written (`docs/source_to_target_mapping.md`)
- [x] Screenshots saved (reconciliation, KPI output, dashboard, Genie, GitHub Actions)
- [x] Final commit pushed and CI run green 
- [x] Date-parsing warning confirmed gone (`format="ISO8601"`)

## Deliverables map
| # | Deliverable | Where |
|---|---|---|
| 1 | Source-to-target mapping and solution design | `docs/source_to_target_mapping.md` |
| 2 | Python scripts for validation and transformation | `src/prepare_shipments.py` |
| 3 | SQL DDL, loading, transformation and analytical queries | `sql/01_build_analytics.sql`, `sql/02_kpi_queries.sql` |
| 4 | Curated analytical layer with documented grain and keys | `logistics.analytics` tables; documented in the README and mapping |
| 5 | At least 5 KPIs and 3 business recommendations | dashboard, `progress/phase3.md`, `progress/phase4.md`, README |
| 6 | Git repository with README and `.gitignore` | repository root |
| 7 | CI pipeline that installs dependencies and runs tests | `.github/workflows/ci.yml` |
| 8 | Screenshots of successful execution | `screenshots/` |

## Project status
All five phases are complete.