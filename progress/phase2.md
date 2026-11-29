# Phase 2 - Python Data Quality (Progress Notes)

## Objective
Load the source CSVs with pandas, validate them, derive the analytical fields, handle in-transit shipments without deleting them, and save a cleaned dataset plus a short quality report.

## Source data
| File | Rows | Key columns |
|---|---|---|
| `shipments.csv` | 1,100 | `shipment_id` (PK), `warehouse_id` (FK), `carrier` (FK), `destination_city`, `distance_km`, `weight_kg`, `shipping_cost`, `status`, `promised_days`, `actual_days`, `order_date`, `delivery_date` |
| `warehouses.csv` | 500+ | `warehouse_id` (PK), `warehouse_name`, `region`, `manager` |
| `carriers.csv` | 500+ | `carrier` (PK), `service_type`, `base_cost`, `contract_sla_hours` |

Shipment grain: one row per shipment (`shipment_id`).
Status values: Delivered, Delayed, Returned, In Transit.

## What was built
- `src/prepare_shipments.py`
  - `load_sources()` loads the three CSVs and parses dates.
  - `validate()` runs the quality checks and returns counts.
  - `derive_fields()` adds `is_late`, `delay_days`, `cost_per_km` and `is_in_transit`.
  - `flag_bad_rows()` marks invalid rows in `dq_issues` / `is_valid` instead of deleting them.
  - `write_report()` writes the markdown quality report.
- `tests/test_sources.py` has 10 automated pytest tests.
- `.github/workflows/ci.yml` installs `requirements.txt` and runs `pytest -q` on push and pull request.
- Outputs: `data/processed/shipments_clean.csv` and `data/processed/quality_report.md`.

## Business rules and decisions
| Field | Rule |
|---|---|
| `is_late` | `actual_days > promised_days` (README definition). Null for in-transit shipments. |
| `delay_days` | `max(actual_days - promised_days, 0)`. Never negative. Null for in-transit shipments. |
| `cost_per_km` | `shipping_cost / distance_km` |
| `is_in_transit` | `status == "In Transit"` or `delivery_date` is missing |

Key decisions:
1. **In-transit shipments are kept, not deleted.** They have a source `actual_days` value, which is treated as an estimate and excluded from late and delay metrics.
2. **First run had a bug.** In-transit was initially detected only when both `actual_days` and `delivery_date` were missing. Since `actual_days` was always filled, 0 in-transit rows were found. After the fix, 70 were found.
3. **`is_late` is derived from the README rule, not from `status == "Delayed"`.** Status is still used for validation and for the Phase 3 return rate.
4. **Invalid rows are flagged, not removed.** No rows were deleted.

## Results (final quality report)
| Check | Result |
|---|---|
| Rows loaded / in clean dataset | 1,100 / 1,100 |
| Duplicate shipment IDs | 0 |
| Unparsed order dates | 0 |
| Non-positive distance / weight / cost | 0 / 0 / 0 |
| Invalid warehouse / carrier references | 0 / 0 |
| Invalid status values | 0 |
| Delivered before ordered | 0 |
| Rows flagged invalid | 0 |
| Null `delivery_date` | 70 (in-transit) |

Late-delivery summary: Late 457, On time 573, Unknown (in transit) 70. Total 1,100.

## Testing
- Command: `python -m pytest`
- Result: **10 passed**
- Tests cover row counts, unique shipment IDs, valid warehouse and carrier references, valid statuses, positive numeric fields, non-negative `delay_days`, correct `is_late` flag, in-transit rows kept with unknown outcome, and positive `cost_per_km`.
- Known warning: a pandas date-format warning. Fix by using `pd.to_datetime(..., format="ISO8601")` in `load_sources`, because the raw CSV dates are ISO (`YYYY-MM-DD`).

## Checklist
- [x] All source files loaded successfully
- [x] Data quality checks pass
- [x] Derived fields created (`is_late`, `delay_days`, `cost_per_km`)
- [x] In-transit shipments handled without deletion
- [x] Cleaned dataset and quality report saved
- [x] Tests pass locally
- [x] Date-parsing warning fixed (ISO8601)
- [x] Committed and pushed; GitHub Actions run is green (screenshot for deliverable 8)

## Phase 3 setup (started)
- Platform: Databricks (non-Azure)
- Catalog: `logistics`
- Schemas `staging` and `analytics` created
- Raw tables loaded into `staging` (shipments, warehouses, carriers)
- Next: reconcile row counts, then write the `analytics` fact and dimension tables and the KPI queries in `sql/`.