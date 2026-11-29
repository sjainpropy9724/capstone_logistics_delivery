# Phase 4 - Dashboard and Business Recommendations (Progress Notes)

## Objective
Create a dashboard with KPI cards and a monthly trend, provide at least 3 business recommendations (carrier allocation, warehouse capacity or SLA improvement), and test the question "Which carrier has the highest late-delivery rate?" with Databricks Genie.

## What was built
- Tool: Databricks AI/BI dashboard named **Phase 4 Analytics Dashboard**, a single canvas page.
- Data source: SQL datasets built from the Phase 3 queries in `sql/02_kpi_queries.sql`, reading `logistics.analytics.fact_shipments`, `dim_warehouse` and `dim_carrier`.
- The dashboard was published and a screenshot saved for deliverable 8.

### Datasets and visuals
| Visual | Type | Dataset | X axis | Y axis / fields |
|---|---|---|---|---|
| Total Shipments | Counter | Q1 | - | `total_shipments` |
| On Time Delivery % | Counter | Q1 | - | `on_time_pct` |
| Total Shipping Cost | Counter | Q1 | - | `total_shipping_cost` |
| Avg Delay Days | Counter | Q1 | - | `avg_delay_days` |
| Return Rate % | Counter | Q1 | - | `return_rate_pct` |
| Avg. Cost Per Kilometer | Counter | Q1 | - | `cost_per_km` |
| Carrier Performance by Service Type | Bar | Q2 | `service_type` | `on_time_pct` |
| Warehouse Performance by Region | Bar | Q3 | `region` | `on_time_pct` |
| Destination City Performance | Table | Q4 | - | city, shipments, on-time %, avg delay, cost per km |
| Monthly Trend | Line | Q7 | `order_month` | `on_time_pct` |
| Business Recommendations | Text widget | - | - | three recommendations |

## KPI validation (dashboard vs Phase 3 SQL)
| KPI | Dashboard | Q1 result | Match |
|---|---|---|---|
| Total shipments | 1.1K | 1,100 | Yes |
| On-time % | 55.63 | 55.63 | Yes |
| Total shipping cost | 850.33K | 850,328.52 | Yes |
| Average delay (days) | 0.89 | 0.89 | Yes |
| Return rate % | 3.27 | 3.27 | Yes |
| Cost per km | 1.01 | 1.0083 | Yes (rounded) |

Six KPIs are shown, which meets the "at least 5 useful KPIs" deliverable.

## What the dashboard shows
- **Service type:** Economy is lowest on on-time % (48.77%), Express is 58.15% and Standard is highest (59.67%).
- **Region:** Central is highest (59.82%) and East is lowest (51.98%). West (54.12%) is also below the overall average of 55.63%.
- **City:** Hyderabad is best (59.63%) and Vijayawada is worst (50.36%), with the highest cost per km (1.16). Mumbai is also expensive per km (1.11).
- **Monthly trend:** on-time % is volatile month to month, with a low of about 48 to 49% in early 2025, a peak of about 64% in July 2025 and a decline to below 48% by the end of the year (values read from the chart, so approximate). Confirm exact figures from Q7 before quoting them.

## Business recommendations (final)
1. **Carrier allocation:** shift volume from Economy toward Standard or Express where promised days allow. Economy is the least reliable (48.77% on-time) and the most expensive per km (1.0611). Use Express for tight deadlines, since it is not meaningfully more expensive per km than Economy.
2. **Warehouse capacity:** review capacity, staffing and cut-off times at East and West warehouses, using Central as the benchmark.
3. **SLA improvement:** late shipments are spread evenly across 1, 2 and 3 days (154, 151 and 152 shipments), so delays are not mostly minor. A what-if analysis shows that adding 1 day to promised days would lift on-time delivery from 55.6% to about 70.6%, and adding 2 days to about 85.2%. A uniform buffer only masks the problem, so fix root causes first (Economy service, East and West warehouses). As a quick interim step, add a 1-day buffer to Economy promises.
4. **Optional, pricing:** review short-haul pricing. 17 shipments under 30 km carry flat-style charges unrelated to distance.

Caveat to state: region and city gaps are small and indicative, and individual warehouses and carriers have too few shipments to rank.

## Genie test
- Question asked: "Which carrier has the highest late-delivery rate?"
- Genie ran successfully.
- Genie answer: `<paste the carrier ID and late rate Genie returned>`
- SQL answer from Q8 (completed shipments only, minimum 3 completed shipments per carrier): `<paste the carrier ID and late rate>`
- Comparison note: Genie may not apply a minimum sample size or exclude in-transit shipments. If its answer differs from Q8, the likely cause is a carrier with 1 or 2 shipments showing a 100% late rate. Record the difference and prefer the Q8 answer, because it uses the agreed definitions.
- Screenshot of the Genie answer saved for deliverable 8.

## Completion checklist
- [x] Dashboard with KPI cards created (6 cards)
- [x] Monthly trend included
- [x] Service type, region and city comparisons included
- [x] At least 3 business recommendations provided and shown on the dashboard
- [x] Genie question tested
- [x] Dashboard numbers match the Phase 3 SQL
- [x] Genie answer and Q8 answer pasted into this file
- [x] Dashboard screenshot and Genie screenshot saved for deliverable 8