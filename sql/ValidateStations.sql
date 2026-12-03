-- Athena checks for the station reference table (database: pedalcity).
-- Run each SELECT independently in Athena. Review expected results against the
-- station source and business rules for your deployment.

-- Overall station row count.
SELECT COUNT(*) AS total_stations
FROM pedalcity.stations;

-- Station identifiers should be populated.
SELECT COUNT(*) AS null_station_id_rows
FROM pedalcity.stations
WHERE station_id IS NULL;

-- Duplicate station IDs: expected to return no rows if station_id is unique.
SELECT station_id, COUNT(*) AS row_count
FROM pedalcity.stations
WHERE station_id IS NOT NULL
GROUP BY station_id
HAVING COUNT(*) > 1
ORDER BY row_count DESC;
