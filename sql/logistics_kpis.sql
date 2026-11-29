-- Late delivery and carrier scorecard
SELECT carrier,
       COUNT(*) AS shipments,
       SUM(CASE WHEN actual_days <= promised_days THEN 1 ELSE 0 END) AS on_time_shipments,
       ROUND(100.0 * SUM(CASE WHEN actual_days <= promised_days THEN 1 ELSE 0 END) / COUNT(*), 2) AS on_time_pct,
       ROUND(AVG(shipping_cost / NULLIF(distance_km,0)), 2) AS avg_cost_per_km
FROM STAGING.SHIPMENTS
WHERE status <> 'In Transit'
GROUP BY carrier
ORDER BY on_time_pct DESC;
