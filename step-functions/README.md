# Step Functions Athena validation

The state machine runs the station-cleaning Glue job, then the trip-cleaning job, and then submits one Athena query in `pedalcity-workgroup`. Athena returns a single row containing:

1. The count of `pedalcity.stations` rows with a null `station_id`.
2. The total row count in `pedalcity.trips`.
3. The row count in `pedalcity.quarantine_orphan_stations`.
4. The row count in `pedalcity.quarantine_failed_quality`.

The state machine fails if Athena cannot run/read the query or if the null `station_id` count is nonzero. The remaining counts are included in the Athena result and are available in the execution output; no pass/fail thresholds are imposed for them because the pipeline has no configured expected-volume or quarantine thresholds.

## Deployment prerequisites

- The four named tables must exist in the `pedalcity` Glue Data Catalog database before the Athena step runs. Ensure the clean and quarantine outputs are cataloged after the Glue jobs, or otherwise keep their table metadata current.
- `pedalcity-workgroup` must exist and have a query-results S3 location configured.
- The Step Functions execution role needs permission to start Athena queries and retrieve their status/results, plus access to the workgroup's Athena results location. The Athena execution identity also needs Glue Catalog and source-data access.
- Update the table names or workgroup in the state machine if your deployment uses different names.

Any Glue or Athena task failure, and a nonzero null-station count, routes to `PipelineFailed`.
