# Athena validation scripts

These SQL scripts provide read-only checks for the PedalCity Glue Data Catalog database `pedalcity`:

- `ValidateCleanTrips.sql` checks clean-trip counts, required fields, positive duration, duplicate trip IDs, and station references.
- `ValidateStations.sql` checks station counts, missing IDs, and duplicate station IDs.
- `ValidateQuarantine.sql` summarizes failed-quality and orphan-station records.

Run the statements individually in Amazon Athena after the crawlers have updated the `pedalcity` catalog tables. Configure an Athena workgroup with a query-results S3 location and select the `pedalcity` database (the statements use fully qualified table names). The scripts only run `SELECT` queries; they do not change data or enforce pass/fail thresholds. They assume the catalog tables are named `trips`, `stations`, `quarantine_failed_quality`, and `quarantine_orphan_stations` and expose the columns referenced in each query.
