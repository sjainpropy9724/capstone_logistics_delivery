# Phase 3 - SQL Analytics on Databricks (Progress Notes)

## Objective
Load the raw files into Databricks, build a curated analytics layer (shipment fact table plus warehouse and carrier dimensions), calculate the logistics KPIs, and compare carrier, warehouse and destination-city performance.

## Platform and setup
- Platform: Databricks (non-Azure), Unity Catalog
- Catalog: `logistics`
- Schemas: `staging` (raw landing) and `analytics` (curated layer)
- Raw tables loaded into `logistics.staging`: `shipments_raw`, `warehouses_raw`, `carriers_raw`
- Source files in `data/` were not modified.

### Column types inferred by Databricks
| Table | Columns |
|---|---|
| `carriers_raw` | carrier string, service_type string, base_cost bigint, contact_sla_hours bigint |
| `shipments_raw` | shipment_id string, order_date date, warehouse_id string, carrier string, destination_city string, distance_km bigint, weight_kg double, shipping_cost double, status string, promised_days bigint, actual_days bigint, delivery_date date |
| `warehouses_raw` | warehouse_id string, warehouse_name string, region string, manager string |

## Files created
- `sql/01_build_analytics.sql` builds the analytics layer and runs integrity checks.
- `sql/02_kpi_queries.sql` holds the KPI and comparison queries (Q1 to Q9).

## Curated analytics layer (documented grain and keys)
| Table | Grain | Key |
|---|---|---|
| `analytics.dim_warehouse` | one row per warehouse | PK `warehouse_id` |
| `analytics.dim_carrier` | one row per carrier | PK `carrier_id` (renamed from `carrier`) |
| `analytics.fact_shipments` | one row per shipment | PK `shipment_id`; FK `warehouse_id` to `dim_warehouse`, FK `carrier_id` to `dim_carrier` |

Derived columns in `fact_shipments` (same rules as the Python Phase 2 script):
| Column | Rule |
|---|---|
| `is_in_transit` | `status = 'In Transit'` OR `delivery_date IS NULL` |
| `is_late` | `actual_days > promised_days`; NULL if in transit |
| `delay_days` | `GREATEST(actual_days - promised_days, 0)`; NULL if in transit |
| `cost_per_km` | `shipping_cost / distance_km` |
| `is_returned` | `status = 'Returned'` |
| `order_month` | first day of the order month |

## KPI definitions
- **Completed shipments:** `is_in_transit = FALSE` (outcome known). The 70 in-transit shipments are excluded from late and delay metrics.
- **On-time %:** on-time completed shipments / completed shipments x 100
- **Average delay:** average `delay_days` over completed shipments
- **Cost per km:** `SUM(shipping_cost) / SUM(distance_km)`. This weighted ratio is used instead of an average of per-shipment ratios.
- **Return rate:** Returned shipments / all shipments x 100
- **Short-haul:** `distance_km < 30`, excluded from cost-per-km rankings only. These shipments are kept in total cost and every other KPI.

## Validation and reconciliation
- Row counts reconciled: shipments 1,100 in source, staging and `fact_shipments`.
- The integrity checks in `01_build_analytics.sql` (duplicate IDs, orphan warehouse and carrier references, negative delay, non-positive distance, weight or cost) all returned 0 violations.
- Cross-check with Python Phase 2: the Databricks totals match (1,100 shipments, 70 in transit, 573 on time out of 1,030 completed).

## Results
### Q1 - Overall scorecard
| Metric | Value |
|---|---|
| Total shipments | 1,100 |
| In transit | 70 |
| On-time % | 55.63 |
| Average delay (days) | 0.89 |
| Total shipping cost | 850,328.52 |
| Cost per km | 1.0083 |
| Return rate % | 3.27 |

### Q2 - Service type
| Service type | Shipments | On-time % | Avg delay | Total cost | Cost per km | Return rate % |
|---|---|---|---|---|---|---|
| Economy | 353 | 48.77 | 1.00 | 282,197.05 | 1.0611 | 2.83 |
| Express | 425 | 58.15 | 0.85 | 332,230.89 | 1.0080 | 3.06 |
| Standard | 322 | 59.67 | 0.81 | 235,900.58 | 0.9519 | 4.04 |

### Q3 - Warehouse region
| Region | Shipments | On-time % | Avg delay | Cost per km |
|---|---|---|---|---|
| East | 217 | 51.98 | 0.96 | 1.0167 |
| West | 203 | 54.12 | 0.94 | 1.0259 |
| North | 236 | 55.56 | 0.89 | 1.0561 |
| South | 207 | 56.19 | 0.88 | 0.9658 |
| Central | 237 | 59.82 | 0.77 | 0.9805 |

### Q4 / Q5 - Destination city (7 cities)
| City | Shipments | On-time % | Avg delay | Cost per km |
|---|---|---|---|---|
| Vijayawada | 149 | 50.36 | 0.99 | 1.1556 |
| Bengaluru | 152 | 53.10 | 0.94 | 0.9635 |
| Mumbai | 150 | 56.03 | 0.93 | 1.1066 |
| Vizag | 144 | 55.40 | 0.86 | 0.9467 |
| Pune | 161 | 58.11 | 0.84 | 0.9930 |
| Hyderabad | 177 | 59.63 | 0.84 | 0.9436 |
| Chennai | 167 | 56.05 | 0.82 | 0.9845 |

Maximum delay in every city is 3 days. The "top 10 delayed destinations" requirement returns 7 rows because the data contains only 7 cities.

### Q6 / Q9 - Cost per km and the short-haul issue
| Group | Shipments | Avg distance km | Avg cost | Cost per km |
|---|---|---|---|---|
| Distance >= 30 km | 1,083 | 778.5 | 771.77 | 0.9914 |
| Distance < 30 km (short-haul) | 17 | 16.3 | 852.85 | 52.3408 |

- The top 10 cost-per-km values all come from shipments of 6 to 26 km costing roughly 600 to 1,460 each.
- Cost does not scale with distance below about 30 km, which points to flat or minimum charges.
- Result of Q6 (most expensive carrier per km, excluding short-haul, minimum 3 shipments): Carrier286 at 6.33 per km on only 3 shipments. This is a weak, low-sample result.
- Result of Q6b: Economy is the most expensive service type per km (1.0611).
- Without the short-haul exclusion, the answer was Carrier365 at 34.96 per km, which is an artefact of tiny distances.

## Key findings
1. **Economy is the weakest service type on every measure:** lowest on-time rate (48.77%), longest average delay (1.00 day) and highest cost per km (1.0611). Standard is best on all three. The gap of about 11 points on roughly 300 to 330 completed shipments per group is likely a real difference.
2. **Region differences are suggestive, not conclusive.** Central leads (59.82%) and East trails (51.98%). The gap is about 8 points on roughly 200 shipments per region. Cost per km is nearly flat across regions (0.97 to 1.06), so this is a service issue, not a cost issue.
3. **City differences are small.** On-time ranges from 50.36% (Vijayawada) to 59.63% (Hyderabad), roughly 1.6 standard errors. Treat Vijayawada and Bengaluru as "watch" cities.
4. **Delays are short.** Average delay is 0.89 days and the maximum is 3, so many late shipments are evenly spread across 1, 2 and 3 days (about 154, 151 and 152).
5. **Individual warehouses and carriers cannot be ranked reliably.** There are about 500 of each with roughly 1 to 4 shipments apiece, and many have no completed shipments. Region and service type are the valid comparison levels.
6. **Short-haul shipments distort cost per km.** 17 shipments (1.5%) carry flat-style charges.
7. **Return rate is low (3.27%, about 36 shipments).** Standard's higher rate (4.04%) is about 13 shipments against 10 for Economy, so it is too small to interpret.

## Business recommendations (draft, for Phase 4)
1. **Carrier allocation:** shift volume from Economy toward Standard or Express where promised days allow. Economy is the least reliable and the most expensive per km. Use Express for tight deadlines, since it is not meaningfully more expensive per km than Economy.
2. **Warehouse capacity:** review capacity, staffing and cut-off times at East and West warehouses, using Central as the benchmark.
3. **SLA improvement:** Late shipments are spread evenly across 1, 2 and 3 days (154, 151 and 152 shipments), so delays are not mostly minor. A what-if analysis shows that adding 1 day to promised days would lift on-time delivery from 55.6% to about 70.6%, and adding 2 days to about 85.2%. A uniform buffer only masks the problem, so fix root causes first (Economy service, East and West warehouses). As a quick interim step, add a 1-day buffer to Economy promises.
4. **Pricing (optional):** review short-haul pricing, since cost is disconnected from distance below about 30 km.

Illustrative sizing (label as estimates only):
- If Economy matched Standard's on-time rate, that is roughly 35 more on-time shipments out of the 353.
- If every Economy shipment cost what Standard does, the saving ceiling is about 23,600 (about 2.8% of total cost). The realistic saving from a partial shift is much smaller.

## Completion checklist
- [x] All source files loaded successfully
- [x] Row counts reconciled between source and staging (1,100 shipments)
- [x] Data quality checks pass (0 violations)
- [x] Curated tables created (`dim_warehouse`, `dim_carrier`, `fact_shipments`)
- [x] KPI queries produce sensible results
- [x] Carrier, warehouse and destination-city comparisons done
- [x] Top delayed destinations and most expensive carrier per km found (with caveats)
- [ ] Late shipments with `delay_days = 1` counted (optional, supports SLA recommendation)
- [x] Screenshots of reconciliation results and KPI outputs saved for deliverable 8
- [x] SQL files committed to Git
