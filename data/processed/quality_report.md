# Data Quality Report - shipments

- Rows loaded: 1100
- Rows in clean dataset: 1100 (no records deleted)
- Rows flagged invalid: 0
- In-transit shipments kept (no delivery date): 70

## Checks
- duplicate_shipment_ids: 0
- unparsed_order_dates: 0
- non_positive_distance: 0
- non_positive_weight: 0
- non_positive_cost: 0
- invalid_warehouse_refs: 0
- invalid_carrier_refs: 0
- invalid_status: 0
- delivered_before_order: 0

## Null counts per column
- shipment_id: 0
- order_date: 0
- warehouse_id: 0
- carrier: 0
- destination_city: 0
- distance_km: 0
- weight_kg: 0
- shipping_cost: 0
- status: 0
- promised_days: 0
- actual_days: 0
- delivery_date: 70

## Derived fields
- is_late = actual_days > promised_days (null when still in transit)
- delay_days = max(actual_days - promised_days, 0)
- cost_per_km = shipping_cost / distance_km

## Late-delivery summary
- Late: 457
- On time: 573
- Unknown (in transit): 70