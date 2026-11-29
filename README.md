# Project 2 - Logistics & Delivery Performance Analytics

## Business scenario
A logistics company wants to understand why deliveries are late and where shipping costs are high. This project builds a data pipeline and performance scorecard from shipment, warehouse and carrier data.

## Solution overview
1. **Python (pandas):** validate the CSVs, derive `is_late`, `delay_days` and `cost_per_km`, handle in-transit shipments, and write a cleaned dataset and quality report.
2. **Databricks SQL:** load raw files into `logistics.staging`, build a curated `logistics.analytics` layer (two dimensions and one fact table), and calculate KPIs.
3. **Dashboard:** Databricks AI/BI dashboard with KPI cards and trends, plus a Genie test.
4. **Git and CI:** tests run locally and in GitHub Actions on every push.

Details: [`docs/source_to_target_mapping.md`](docs/source_to_target_mapping.md)

## Folder structure
```text
capstone_logistics_delivery/
  .github/workflows/ci.yml   CI: install requirements, run pytest
  data/                      original CSVs (never modified)
    processed/               cleaned dataset and quality report (generated)
  docs/                      source-to-target mapping and solution design
  progress/                  phase notes (phase1 to phase4)
  screenshots/               evidence of successful execution
  sql/                       01_build_analytics.sql, 02_kpi_queries.sql
  src/prepare_shipments.py   Python validation and transformation
  tests/test_sources.py      automated tests
  requirements.txt
```

## How to reproduce
**Python and tests**
```bash
pip install -r requirements.txt
python src/prepare_shipments.py     # writes data/processed/shipments_clean.csv and quality_report.md
python -m pytest                    # 10 tests should pass
```

**Databricks**
1. Create catalog `logistics` with schemas `staging` and `analytics`.
2. Upload the three CSVs from `data/` as `staging.shipments_raw`, `staging.warehouses_raw` and `staging.carriers_raw`.
3. Run `sql/01_build_analytics.sql` (builds the analytics tables and runs integrity checks; every violation count should be 0).
4. Run the queries in `sql/02_kpi_queries.sql`.
5. Build the dashboard from datasets Q1, Q2, Q3, Q4 and Q7.

No credentials are stored in the repository; Databricks and GitHub authentication are handled by the platforms.

## Analytical model
| Table | Grain | Keys |
|---|---|---|
| `analytics.dim_warehouse` | one row per warehouse | PK `warehouse_id` |
| `analytics.dim_carrier` | one row per carrier | PK `carrier_id` |
| `analytics.fact_shipments` | one row per shipment | PK `shipment_id`; FK `warehouse_id`, `carrier_id` |

## Definitions
- **Late:** `actual_days > promised_days`.
- **Completed:** shipment is not in transit. In-transit shipments (70) are kept but excluded from late and delay metrics.
- **On-time %:** on-time completed shipments / completed shipments.
- **Average delay:** mean of `delay_days` (never negative) over completed shipments.
- **Cost per km:** total cost / total distance.
- **Return rate:** returned shipments / all shipments.

## Data quality summary
1,100 shipments loaded and reconciled at every layer. No duplicates, invalid references, non-positive values or invalid statuses. 70 in-transit shipments retained. 17 short-haul shipments (under 30 km) have flat-style charges and are excluded from cost-per-km rankings only.

## KPIs
| KPI | Value |
|---|---|
| Total shipments | 1,100 |
| On-time delivery % | 55.63 |
| Average delay (days) | 0.89 |
| Total shipping cost | 850,328.52 |
| Cost per km | 1.0083 |
| Return rate % | 3.27 |

## Key findings
- **Service type:** Economy is the weakest on all measures (48.77% on-time, 1.00 day average delay, 1.0611 cost per km). Standard is best (59.67%, 0.81 days, 0.9519).
- **Region:** Central is best (59.82% on-time), East is worst (51.98%). Cost per km is nearly flat across regions.
- **City:** On-time ranges from 50.36% (Vijayawada) to 59.63% (Hyderabad). Differences are small. Only 7 cities exist.
- **Delays:** late shipments are spread evenly across 1, 2 and 3 days (154, 151 and 152).
- **Carrier late rate:** Carrier490 has the highest late-delivery rate (100%, 6 of 6 completed shipments). Genie and the SQL query (Q8) agree.
- **Cost anomaly:** short-haul shipments distort cost per km (52.34 vs 0.99).

## Business recommendations
1. **Carrier allocation:** shift volume from Economy toward Standard or Express where promised days allow. Review Carrier490's performance.
2. **Warehouse capacity:** review capacity, staffing and cut-off times at East and West warehouses, using Central as the benchmark.
3. **SLA improvement:** a 1-day buffer would lift on-time delivery from 55.6% to about 70.6%, and 2 days to about 85.2% (what-if estimates). A uniform buffer only masks the problem, so fix root causes first and use a 1-day buffer on Economy as an interim step.
4. **Pricing (optional):** review short-haul pricing.

## Dashboard and Genie
Screenshots are in `screenshots/`. The dashboard has six KPI cards, a monthly on-time trend, service type and region charts, a city table and the recommendations. Genie answered "Which carrier has the highest late-delivery rate?" with Carrier490 at 100%, matching SQL query Q8.

## Testing and CI
`tests/test_sources.py` checks row counts, unique shipment IDs, valid warehouse and carrier references, valid statuses, positive numeric fields, non-negative delay, a correct late flag, in-transit rows kept with unknown outcome, and positive cost per km. GitHub Actions (`.github/workflows/ci.yml`) installs `requirements.txt` and runs `pytest` on every push and pull request.

## Limitations
- Individual warehouses and carriers have only 1 to 4 shipments each, so comparisons use region and service type.
- Region and city gaps are small and indicative, not conclusive.
- Carrier490's 100% late rate rests on 6 shipments.
- What-if SLA figures assume actual delivery times stay unchanged.

## Progress notes
See `progress/phase1.md` to `progress/phase4.md`.

## Completion checklist
- [x] All source files loaded successfully
- [x] Row counts reconciled between source and staging
- [x] Data quality checks pass
- [x] Curated tables created
- [x] KPI queries produce sensible results
- [x] Automated tests pass locally and in CI
- [x] README explains how to reproduce the solution