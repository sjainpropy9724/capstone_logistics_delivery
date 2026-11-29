USE CATALOG logistics;
CREATE SCHEMA IF NOT EXISTS staging;
CREATE SCHEMA IF NOT EXISTS analytics;

-- 0. Row-count reconciliation: source vs staging (record the results)
SELECT 'shipments_raw' AS table_name, COUNT(*) AS row_count FROM logistics.staging.shipments_raw
UNION ALL SELECT 'warehouses_raw', COUNT(*) FROM logistics.staging.warehouses_raw
UNION ALL SELECT 'carriers_raw',   COUNT(*) FROM logistics.staging.carriers_raw;

-- 1. dim_warehouse | Grain: one row per warehouse | Key: warehouse_id
CREATE OR REPLACE TABLE logistics.analytics.dim_warehouse
COMMENT 'Grain: one row per warehouse. PK: warehouse_id'
AS
SELECT DISTINCT warehouse_id, warehouse_name, region, manager
FROM logistics.staging.warehouses_raw;

-- 2. dim_carrier | Grain: one row per carrier | Key: carrier_id
CREATE OR REPLACE TABLE logistics.analytics.dim_carrier
COMMENT 'Grain: one row per carrier. PK: carrier_id'
AS
SELECT DISTINCT
    carrier           AS carrier_id,
    service_type,
    base_cost,
    contact_sla_hours AS contract_sla_hours
FROM logistics.staging.carriers_raw;

-- 3. fact_shipments | Grain: one row per shipment | PK: shipment_id
--    FKs: warehouse_id -> dim_warehouse, carrier_id -> dim_carrier
--    Rules:
--      is_in_transit = status = 'In Transit' OR delivery_date IS NULL
--      is_late       = actual_days > promised_days (NULL if in transit)
--      delay_days    = GREATEST(actual_days - promised_days, 0) (NULL if in transit)
--      cost_per_km   = shipping_cost / distance_km
CREATE OR REPLACE TABLE logistics.analytics.fact_shipments
COMMENT 'Grain: one row per shipment. PK: shipment_id. FKs: warehouse_id, carrier_id'
AS
WITH base AS (
    SELECT s.*,
           (s.status = 'In Transit' OR s.delivery_date IS NULL) AS is_in_transit
    FROM logistics.staging.shipments_raw s
)
SELECT
    shipment_id,
    order_date,
    date_trunc('MONTH', order_date)                        AS order_month,
    warehouse_id,
    carrier                                                AS carrier_id,
    destination_city,
    distance_km,
    weight_kg,
    shipping_cost,
    status,
    promised_days,
    actual_days,
    delivery_date,
    is_in_transit,
    CASE WHEN is_in_transit THEN NULL
         ELSE actual_days > promised_days END              AS is_late,
    CASE WHEN is_in_transit THEN NULL
         ELSE GREATEST(actual_days - promised_days, 0) END AS delay_days,
    CASE WHEN distance_km > 0
         THEN shipping_cost / distance_km END              AS cost_per_km,
    (status = 'Returned')                                  AS is_returned
FROM base;

-- 4. Integrity and reconciliation checks 
SELECT 'staging vs fact row count diff' AS check_name,
       (SELECT COUNT(*) FROM logistics.staging.shipments_raw)
     - (SELECT COUNT(*) FROM logistics.analytics.fact_shipments) AS violations
UNION ALL
SELECT 'duplicate shipment_id', COUNT(*) - COUNT(DISTINCT shipment_id)
FROM logistics.analytics.fact_shipments
UNION ALL
SELECT 'orphan warehouse_id', COUNT(*)
FROM logistics.analytics.fact_shipments f
LEFT JOIN logistics.analytics.dim_warehouse w ON f.warehouse_id = w.warehouse_id
WHERE w.warehouse_id IS NULL
UNION ALL
SELECT 'orphan carrier_id', COUNT(*)
FROM logistics.analytics.fact_shipments f
LEFT JOIN logistics.analytics.dim_carrier c ON f.carrier_id = c.carrier_id
WHERE c.carrier_id IS NULL
UNION ALL
SELECT 'negative delay_days', COUNT(*)
FROM logistics.analytics.fact_shipments WHERE delay_days < 0
UNION ALL
SELECT 'non-positive distance/weight/cost', COUNT(*)
FROM logistics.analytics.fact_shipments
WHERE distance_km <= 0 OR weight_kg <= 0 OR shipping_cost <= 0;