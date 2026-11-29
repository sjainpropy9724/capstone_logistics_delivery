## Phase 1: Data Understanding & Design Notes

### 1. Source Files Overview
- `data/shipments.csv`: Shipment-level delivery and cost records (`shipment_id`, `order_date`, `warehouse`, `carrier`, `destination_city`, `distance_km`, `weight_kg`, `shipping_cost`, `status`, `promised_days`, `actual_days`, `delivery_date`).
- `data/warehouses.csv`: Warehouse reference data (`warehouse_id`, `warehouse_name`, `region`, `manager`).
- `data/carriers.csv`: Carrier reference data (`carrier`, `service_type`, `base_cost`, `contact_sla_hours`).
- Original files in `data/` must remain unmodified.

### 2. Grain, Keys & Relationships
- **Grain (`shipments`):** One row per individual shipment (`shipment_id`).
- **Primary Keys:**
  - `shipments.shipment_id`
  - `warehouses.warehouse_id`
  - `carriers.carrier`
- **Foreign Keys (in `shipments`):**
  - `shipments.warehouse` -> `warehouses.warehouse_id`
  - `shipments.carrier` -> `carriers.carrier`

### 3. Delivery & Metric Definitions
- **Late delivery (`is_late`):** `actual_days > promised_days`.
- **Delay days (`delay_days`):** Non-negative days late (`max(actual_days - promised_days, 0)` or `0` when on time/early).
- **Cost per km (`cost_per_km`):** `shipping_cost / distance_km` (guarding against zero/missing `distance_km`).

### 4. Observed Data Quirks & Edge Cases
- **Date format:** `order_date` and `delivery_date` follow `DD-MM-YYYY`; parse explicitly with this format.
- **In-transit records:** Shipments with `status = In Transit` (or other active states) may have a blank/null `delivery_date`—retain these records rather than dropping them.
- **Status vs. delay flag:** A shipment can have `status = Delivered` while still having `actual_days > promised_days`, or have `status = Delayed` / `Returned`. Rely on `actual_days > promised_days` for consistent late-delivery classification, and inspect status values during validation.
- **Naming & text hygiene:** Note `contact_sla_hours` in `carriers.csv`, and check for extra whitespace, casing differences, invalid/non-positive numbers, or orphan foreign keys in Phase 2.

### 5. Target Layer Plan
- **Staging:** Raw/lightly typed ingestion preserving source row counts for reconciliation.
- **Analytics / Curated:** `fact_shipments`, `dim_warehouse`, and `dim_carrier` with validated keys, cleaned types, and derived KPI fields.