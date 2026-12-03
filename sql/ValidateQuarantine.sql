-- Athena checks for records routed to quarantine tables (database: pedalcity).
-- Run each SELECT independently in Athena. Quarantine rows may be expected;
-- use these results to monitor volume and investigate the reasons.

-- Failed-quality row volume and failure reasons.
SELECT COUNT(*) AS failed_quality_rows
FROM pedalcity.quarantine_failed_quality;

SELECT failed_rules, COUNT(*) AS row_count
FROM pedalcity.quarantine_failed_quality
GROUP BY failed_rules
ORDER BY row_count DESC;

-- Orphan trip volume and station IDs without a match.
SELECT COUNT(*) AS orphan_trip_rows
FROM pedalcity.quarantine_orphan_stations;

SELECT station_id, COUNT(*) AS trip_count
FROM pedalcity.quarantine_orphan_stations
GROUP BY station_id
ORDER BY trip_count DESC;
