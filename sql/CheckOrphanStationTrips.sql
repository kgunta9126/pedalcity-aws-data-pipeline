-- Preview rows
SELECT * FROM pedalcity.quarantine_orphan_stations LIMIT 10;

-- Count total orphan rows
SELECT COUNT(*) AS total_orphans FROM pedalcity.quarantine_orphan_stations;

-- See which station_ids have no match
SELECT station_id, COUNT(*) AS trip_count
FROM pedalcity.quarantine_orphan_stations
GROUP BY station_id
ORDER BY trip_count DESC;
