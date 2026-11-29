-- =====================================================================
-- Phase 3: KPI and analytical queries (Databricks SQL)  -- v2
-- Definitions:
--   "completed" shipments = is_in_transit = FALSE (outcome known)
--   on_time_pct    = on-time completed / completed * 100
--   avg_delay_days = average delay_days over completed shipments
--   cost_per_km    = SUM(shipping_cost) / SUM(distance_km)  (weighted)
--   return_rate    = Returned shipments / ALL shipments * 100
--   short-haul     = distance_km < 30 (cost/km is unreliable here; see Q9)
-- =====================================================================
USE CATALOG logistics;

-- Q1. Overall KPI scorecard (unchanged)
SELECT
    COUNT(*)                                                       AS total_shipments,
    SUM(CASE WHEN is_in_transit THEN 1 ELSE 0 END)                 AS in_transit,
    ROUND(100.0 * SUM(CASE WHEN is_late = FALSE THEN 1 ELSE 0 END)
          / NULLIF(SUM(CASE WHEN is_in_transit THEN 0 ELSE 1 END), 0), 2) AS on_time_pct,
    ROUND(AVG(delay_days), 2)                                      AS avg_delay_days,
    ROUND(SUM(shipping_cost), 2)                                   AS total_shipping_cost,
    ROUND(SUM(shipping_cost) / SUM(distance_km), 4)                AS cost_per_km,
    ROUND(100.0 * SUM(CASE WHEN is_returned THEN 1 ELSE 0 END) / COUNT(*), 2) AS return_rate_pct
FROM logistics.analytics.fact_shipments;

-- Q2. Carrier performance by SERVICE TYPE (replaces carrier-level Q2:
--     individual carriers have only ~2 shipments each, too few to compare)
SELECT
    c.service_type,
    COUNT(*)                                                       AS shipments,
    ROUND(100.0 * SUM(CASE WHEN f.is_late = FALSE THEN 1 ELSE 0 END)
          / NULLIF(SUM(CASE WHEN f.is_in_transit THEN 0 ELSE 1 END), 0), 2) AS on_time_pct,
    ROUND(AVG(f.delay_days), 2)                                    AS avg_delay_days,
    ROUND(SUM(f.shipping_cost), 2)                                 AS total_cost,
    ROUND(SUM(f.shipping_cost) / SUM(f.distance_km), 4)            AS cost_per_km,
    ROUND(100.0 * SUM(CASE WHEN f.is_returned THEN 1 ELSE 0 END) / COUNT(*), 2) AS return_rate_pct
FROM logistics.analytics.fact_shipments f
JOIN logistics.analytics.dim_carrier c ON f.carrier_id = c.carrier_id
GROUP BY c.service_type
ORDER BY on_time_pct;

-- Q2b. Carrier detail (only carriers with >= 3 completed shipments)
--      If this returns no rows, lower the HAVING threshold to 2.
SELECT
    f.carrier_id,
    c.service_type,
    COUNT(*)                                                       AS shipments,
    SUM(CASE WHEN f.is_in_transit THEN 0 ELSE 1 END)               AS completed,
    ROUND(100.0 * SUM(CASE WHEN f.is_late = FALSE THEN 1 ELSE 0 END)
          / NULLIF(SUM(CASE WHEN f.is_in_transit THEN 0 ELSE 1 END), 0), 2) AS on_time_pct,
    ROUND(AVG(f.delay_days), 2)                                    AS avg_delay_days
FROM logistics.analytics.fact_shipments f
JOIN logistics.analytics.dim_carrier c ON f.carrier_id = c.carrier_id
GROUP BY f.carrier_id, c.service_type
HAVING SUM(CASE WHEN f.is_in_transit THEN 0 ELSE 1 END) >= 3
ORDER BY on_time_pct ASC NULLS LAST;

-- Q3. Warehouse performance by REGION (replaces warehouse-level Q3:
--     ~500 warehouses with 1-4 shipments each are too thin to rank)
SELECT
    w.region,
    COUNT(*)                                                       AS shipments,
    ROUND(100.0 * SUM(CASE WHEN f.is_late = FALSE THEN 1 ELSE 0 END)
          / NULLIF(SUM(CASE WHEN f.is_in_transit THEN 0 ELSE 1 END), 0), 2) AS on_time_pct,
    ROUND(AVG(f.delay_days), 2)                                    AS avg_delay_days,
    ROUND(SUM(f.shipping_cost) / SUM(f.distance_km), 4)            AS cost_per_km
FROM logistics.analytics.fact_shipments f
JOIN logistics.analytics.dim_warehouse w ON f.warehouse_id = w.warehouse_id
GROUP BY w.region
ORDER BY on_time_pct;

-- Q3b. Warehouse detail (only warehouses with >= 3 completed shipments)
SELECT
    f.warehouse_id,
    w.warehouse_name,
    w.region,
    SUM(CASE WHEN f.is_in_transit THEN 0 ELSE 1 END)               AS completed,
    ROUND(100.0 * SUM(CASE WHEN f.is_late = FALSE THEN 1 ELSE 0 END)
          / NULLIF(SUM(CASE WHEN f.is_in_transit THEN 0 ELSE 1 END), 0), 2) AS on_time_pct,
    ROUND(AVG(f.delay_days), 2)                                    AS avg_delay_days
FROM logistics.analytics.fact_shipments f
JOIN logistics.analytics.dim_warehouse w ON f.warehouse_id = w.warehouse_id
GROUP BY f.warehouse_id, w.warehouse_name, w.region
HAVING SUM(CASE WHEN f.is_in_transit THEN 0 ELSE 1 END) >= 3
ORDER BY on_time_pct ASC NULLS LAST;

-- Q4. Destination city performance (unchanged)
SELECT
    destination_city,
    COUNT(*)                                                       AS shipments,
    ROUND(100.0 * SUM(CASE WHEN is_late = FALSE THEN 1 ELSE 0 END)
          / NULLIF(SUM(CASE WHEN is_in_transit THEN 0 ELSE 1 END), 0), 2) AS on_time_pct,
    ROUND(AVG(delay_days), 2)                                      AS avg_delay_days,
    ROUND(SUM(shipping_cost) / SUM(distance_km), 4)                AS cost_per_km
FROM logistics.analytics.fact_shipments
GROUP BY destination_city
ORDER BY avg_delay_days DESC;

-- Q5. Most delayed destinations (unchanged; the data has only 7 cities,
--     so LIMIT 10 returns 7 rows)
SELECT
    destination_city,
    COUNT(*)                       AS completed_shipments,
    ROUND(AVG(delay_days), 2)      AS avg_delay_days,
    MAX(delay_days)                AS max_delay_days
FROM logistics.analytics.fact_shipments
WHERE is_in_transit = FALSE
GROUP BY destination_city
ORDER BY avg_delay_days DESC, completed_shipments DESC
LIMIT 10;

-- Q6. Most expensive carrier per km
--     Excludes short-haul (< 30 km) shipments, whose cost/km is distorted
--     by tiny distances, and requires >= 3 shipments per carrier.
--     (Those shipments are still counted in total cost everywhere else.)
SELECT
    carrier_id,
    COUNT(*)                                        AS shipments,
    ROUND(SUM(shipping_cost) / SUM(distance_km), 4) AS cost_per_km
FROM logistics.analytics.fact_shipments
WHERE distance_km >= 30
GROUP BY carrier_id
HAVING COUNT(*) >= 3
ORDER BY cost_per_km DESC
LIMIT 1;

-- Q6b. Cost per km by service type (robust version of the same question)
SELECT
    c.service_type,
    ROUND(SUM(f.shipping_cost) / SUM(f.distance_km), 4) AS cost_per_km
FROM logistics.analytics.fact_shipments f
JOIN logistics.analytics.dim_carrier c ON f.carrier_id = c.carrier_id
WHERE f.distance_km >= 30
GROUP BY c.service_type
ORDER BY cost_per_km DESC;

-- Q7. Monthly trend for the dashboard (unchanged)
SELECT
    order_month,
    COUNT(*)                                                       AS shipments,
    ROUND(100.0 * SUM(CASE WHEN is_late = FALSE THEN 1 ELSE 0 END)
          / NULLIF(SUM(CASE WHEN is_in_transit THEN 0 ELSE 1 END), 0), 2) AS on_time_pct,
    ROUND(AVG(delay_days), 2)                                      AS avg_delay_days,
    ROUND(SUM(shipping_cost), 2)                                   AS total_cost,
    ROUND(100.0 * SUM(CASE WHEN is_returned THEN 1 ELSE 0 END) / COUNT(*), 2) AS return_rate_pct
FROM logistics.analytics.fact_shipments
GROUP BY order_month
ORDER BY order_month;

-- Q8. "Which carrier has the highest late-delivery rate?"
--     Only carriers with >= 3 completed shipments (otherwise a single late
--     shipment gives a meaningless 100%). Lower to 2 if no rows come back.
SELECT
    carrier_id,
    SUM(CASE WHEN is_in_transit THEN 0 ELSE 1 END)                 AS completed,
    ROUND(100.0 * SUM(CASE WHEN is_late THEN 1 ELSE 0 END)
          / NULLIF(SUM(CASE WHEN is_in_transit THEN 0 ELSE 1 END), 0), 2) AS late_rate_pct
FROM logistics.analytics.fact_shipments
GROUP BY carrier_id
HAVING SUM(CASE WHEN is_in_transit THEN 0 ELSE 1 END) >= 3
ORDER BY late_rate_pct DESC, completed DESC
LIMIT 1;

-- Q9. Short-haul profile: justifies the 30 km rule used in Q6/Q6b
SELECT
    (distance_km < 30)                                  AS short_haul,
    COUNT(*)                                            AS shipments,
    ROUND(AVG(distance_km), 1)                          AS avg_distance_km,
    ROUND(AVG(shipping_cost), 2)                        AS avg_cost,
    ROUND(SUM(shipping_cost) / SUM(distance_km), 4)     AS cost_per_km
FROM logistics.analytics.fact_shipments
GROUP BY (distance_km < 30);