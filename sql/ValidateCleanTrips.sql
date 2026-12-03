-- Athena checks for the cleaned trips table (database: pedalcity).
-- Run each SELECT independently in Athena. These are diagnostic checks; review
-- returned counts and thresholds for the dataset before treating them as failures.

-- Overall row count.
SELECT COUNT(*) AS total_clean_trips
FROM pedalcity.trips;

-- Required fields and positive trip duration should be present in clean output.
SELECT
    SUM(CASE WHEN trip_id IS NULL THEN 1 ELSE 0 END) AS null_trip_id_rows,
    SUM(CASE WHEN station_id IS NULL THEN 1 ELSE 0 END) AS null_station_id_rows,
    SUM(CASE WHEN duration_min IS NULL THEN 1 ELSE 0 END) AS null_duration_rows,
    SUM(CASE WHEN duration_min <= 0 THEN 1 ELSE 0 END) AS non_positive_duration_rows
FROM pedalcity.trips;

-- Duplicate trip IDs: expected to return no rows if trip_id is unique.
SELECT trip_id, COUNT(*) AS row_count
FROM pedalcity.trips
WHERE trip_id IS NOT NULL
GROUP BY trip_id
HAVING COUNT(*) > 1
ORDER BY row_count DESC;

-- Trips whose station_id does not resolve to a cataloged station.
SELECT COUNT(*) AS trips_without_matching_station
FROM pedalcity.trips t
LEFT JOIN pedalcity.stations s
    ON t.station_id = s.station_id
WHERE t.station_id IS NOT NULL
  AND s.station_id IS NULL;
