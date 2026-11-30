-- Preview rows
SELECT * FROM pedalcity.quarantine_failed_quality LIMIT 10;

-- Count total failed rows
SELECT COUNT(*) AS total_failed FROM pedalcity.quarantine_failed_quality;

-- See which rules are failing most
SELECT failed_rules, COUNT(*) AS count
FROM pedalcity.quarantine_failed_quality
GROUP BY failed_rules
ORDER BY count DESC;
