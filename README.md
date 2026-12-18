# PedalCity AWS Data Pipeline

A cloud-native, end-to-end ETL pipeline built on AWS to ingest, clean, validate, and analyze bike-share station and trip data from the PedalCity bike-share program.

## Project Overview

PedalCity processes raw station and trip data through Amazon S3, AWS Glue, Step Functions, and Amazon Athena. Glue jobs clean and validate the inputs, route failed and unmatched records to quarantine locations, and expose clean and quarantine outputs through the AWS Glue Data Catalog for Athena validation.

## Architecture

```text
┌──────────────────────────────────────┐
│              Amazon S3               │
│  pedalcity-dataops-jhu-ale-11142026  │
│  ├── raw/stations/                   │
│  ├── raw/trips/                      │
│  ├── clean/stations/                 │
│  ├── clean/trips/                    │
│  └── quarantine/                     │
│      ├── failed_quality/             │
│      └── orphan_stations/            │
└──────────────────┬───────────────────┘
                   │
┌──────────────────▼───────────────────┐
│               AWS Glue               │
│  ├── pedalcity-clean-stations        │
│  ├── pedalcity-clean-trips           │
│  └── Crawlers → Glue Data Catalog    │
│                  Database: pedalcity │
└──────────────────┬───────────────────┘
                   │
┌──────────────────▼───────────────────┐
│          AWS Step Functions          │
│       pedalcity-etl-pipeline         │
│ CleanStations → CleanTrips           │
│ → AthenaValidation → ReadAthena     │
│ → CheckStationNulls                  │
│ → PipelineSucceeded / PipelineFailed │
└──────────────────┬───────────────────┘
                   │
┌──────────────────▼───────────────────┐
│             Amazon Athena            │
│ Workgroup: pedalcity-workgroup       │
│ Validates tables in pedalcity        │
└──────────────────────────────────────┘

Step Functions failures → CloudWatch alarm → SNS notification
```

## Repository Structure

```text
pedalcity-aws-data-pipeline/
├── glue/
│   ├── clean_stations.py                 # Cleans raw station data
│   └── clean_trips.py                    # Cleans raw trip data
├── step-functions/
│   ├── pedalcity-etl-pipeline.json       # State machine definition
│   └── README.md                         # Athena validation prerequisites/details
├── cloudwatch/
│   ├── alarms.md                         # Alarm documentation
│   └── alarms.json                       # Alarm JSON definition
└── README.md
```

## AWS Resources

### Amazon S3

| Bucket | Purpose |
|---|---|
| `pedalcity-dataops-jhu-ale-11142026` | Central data lake for raw, clean, and quarantined data |

Folder layout:

```text
pedalcity-dataops-jhu-ale-11142026/
├── raw/
│   ├── stations/                         # Source station data
│   └── trips/                            # Source trip data
├── clean/
│   ├── stations/                         # Cleaned station data
│   └── trips/                            # Cleaned trip data
└── quarantine/
    ├── failed_quality/                   # Records failing quality checks
    └── orphan_stations/                  # Trips without a matching station
```

### AWS Glue Jobs

| Job Name | Glue Version | Worker Type | Workers | Description |
|---|---|---:|---:|---|
| `pedalcity-clean-stations` | 6.0 | G.1X | 10 | Cleans and validates raw station data |
| `pedalcity-clean-trips` | 6.0 | G.1X | 10 | Cleans and validates raw trip data |

**Glue IAM role:** `AWSGlueServiceRole-PedalCity`

### AWS Glue Crawlers and Data Catalog

| Crawler Name | Purpose |
|---|---|
| `pedalcity-raw-crawler` | Catalogs raw S3 data |
| `pedalcity-failed-quality-crawler` | Catalogs failed-quality records |
| `pedalcity-orphan-stations-crawler` | Catalogs orphan station records |

| Database | Description |
|---|---|
| `pedalcity` | Central metadata catalog for PedalCity tables, including clean and quarantine outputs |

#### Glue Data Catalog Table Details

Column types below identify the columns referenced in the repository's Glue jobs and Athena SQL. Physical types may be updated by the Glue crawler; verify the final types in the Athena `DESCRIBE` or Glue table schema when the source file format changes.

| Table | Data held | Purpose | Columns | Athena/Glue data type |
|---|---|---|---|---|
| `pedalcity.stations` | Station reference records | Provides valid station identifiers used to determine whether a trip belongs to a known station. The station-cleaning job removes rows with a null `station_id`. | `station_id` | `string` |
| `pedalcity.trips` | Bike-share trip records | Stores trips that pass required-field and positive-duration quality checks and match an existing station. | `trip_id`, `station_id`, `duration_min` | `trip_id: string`; `station_id: string`; `duration_min: double` |
| `pedalcity.quarantine_orphan_stations` | Trips that pass quality checks but do not match a cataloged station | Holds unmatched trip records for investigation so they do not enter the clean-trip output. | `trip_id`, `station_id`, `duration_min` | `trip_id: string`; `station_id: string`; `duration_min: double` |
| `pedalcity.quarantine_failed_quality` | Trips that fail one or more data-quality checks | Holds rejected trip records and identifies the rule failures for correction and monitoring. | `trip_id`, `station_id`, `duration_min`, `is_invalid_duration`, `DataQualityRulesFail`, `DataQualityEvaluationResult`, `failed_rules` | `trip_id: string`; `station_id: string`; `duration_min: double`; `is_invalid_duration: boolean`; `DataQualityRulesFail: array<string>`; `DataQualityEvaluationResult: string`; `failed_rules: string` |

The trip data-quality rules require `trip_id` and `station_id` to be populated and `duration_min` to be greater than zero. Trips meeting those rules and matching a station are written to `trips`; unmatched trips are written to `quarantine_orphan_stations`; and trips failing quality rules are written to `quarantine_failed_quality`.

### AWS Step Functions

| State Machine | Type | Description |
|---|---|---|
| `pedalcity-etl-pipeline` | STANDARD | Runs the Glue jobs, then performs Athena validation |

Execution flow:

```text
START
  │
  ▼
CleanStations (pedalcity-clean-stations)
  │ Retry: 3 attempts, 60-second interval, 2x backoff
  ▼
CleanTrips (pedalcity-clean-trips)
  │ Retry: 3 attempts, 60-second interval, 2x backoff
  ▼
AthenaValidation
  │ Start Athena query in pedalcity-workgroup
  ▼
ReadAthenaValidation
  │ Retrieve query results
  ▼
CheckStationNulls
  ├── 0 null station IDs → PipelineSucceeded
  └── Any other result or execution error → PipelineFailed
```

### Amazon Athena Validation

After both Glue jobs complete, the state machine submits a query against the `pedalcity` Glue Data Catalog database using the `pedalcity-workgroup` workgroup. The query returns the following validation metrics:

```sql
SELECT
  (SELECT COUNT(*) FROM pedalcity.stations WHERE station_id IS NULL) AS null_station_ids,
  (SELECT COUNT(*) FROM pedalcity.trips) AS trip_count,
  (SELECT COUNT(*) FROM pedalcity.quarantine_orphan_stations) AS orphan_trip_count,
  (SELECT COUNT(*) FROM pedalcity.quarantine_failed_quality) AS failed_quality_count;
```

The state machine fails if the query fails or if `null_station_ids` is nonzero. The trip and quarantine counts are included in the query results for visibility; no acceptable-volume or quarantine thresholds are configured, so those counts do not currently determine success or failure.

The referenced Catalog tables must exist and be current before validation runs. Ensure the clean and quarantine outputs have been cataloged by the applicable crawlers, or otherwise update the Catalog metadata after each run. Athena query results are written to `s3://pedalcity-dataops-jhu-ale-11142026/athena-results/`.

### Step Functions IAM Role

The `pedalcity-etl-pipeline` execution role needs the following permissions. Resource scopes should be restricted to this pipeline's jobs, workgroup, Catalog resources, S3 location, SNS topic, and logging resources where possible.

| Pipeline state | Actions granted | Resource scope |
|---|---|---|
| `CleanStations`, `CleanTrips` states | `glue:StartJobRun`, `glue:GetJobRun`, `glue:GetJobRuns`, `glue:BatchStopJobRun` | `arn:aws:glue:*:*:job/pedalcity-clean-*` |
| `AthenaValidation` state | `athena:StartQueryExecution`, `athena:StopQueryExecution`, `athena:GetQueryExecution`, `athena:GetDataCatalog` | `pedalcity-workgroup`, `datacatalog/catalog`, `database/pedalcity`, `table/pedalcity/*` |
| `ReadAthenaValidation` / `CheckStationNulls` states | `athena:GetQueryResults`, `athena:GetQueryResultsS3` | `workgroup/pedalcity-workgroup`, `arn:aws:s3:::pedalcity-dataops-jhu-ale-11142026/athena-results/*` |
| Athena Catalog table access | `glue:GetDatabase`, `glue:GetTable`, `glue:GetTables`, `glue:GetPartitions` | `datacatalog/catalog`, `database/pedalcity`, `table/pedalcity/*` |
| Athena Lake Formation table access | `lakeformation:GetDataAccess` | `*` |
| Pipeline error logging | `logs:CreateLogDelivery`, `logs:PutResourcePolicy`, `logs:DescribeLogGroups`, `logs:DescribeResourcePolicies`, `logs:CreateLogStream`, `logs:PutLogEvents` | `*` |
| X-Ray tracing | `xray:PutTraceSegments`, `xray:PutTelemetryRecords` | `*` |
| `PipelineFailed` → SNS alert | `sns:Publish` | `arn:aws:sns:<region>:<account-id>:pedalcity-pipeline-alerts` |

The execution role must also allow Athena to write query results to `s3://pedalcity-dataops-jhu-ale-11142026/athena-results/`. The Athena identity may additionally need Glue Catalog and S3 permissions when Lake Formation or bucket policies enforce them.

### Amazon CloudWatch

| Alarm Name | Metric | Namespace | Threshold | Description |
|---|---|---|---|---|
| `pedalcity-execution-failed` | `ExecutionsFailed` | `AWS/States` | > 1 failed execution | Fires when the Step Functions pipeline execution fails |

### Amazon SNS

| Topic Name | Description |
|---|---|
| `pedalcity-pipeline-alerts` | Sends an email notification when the CloudWatch alarm fires |

## Orchestration Strategy

1. **Data storage (S3)** — Raw data lands under `raw/`; cleaned output is written under `clean/`, and failed or unmatched records are routed to `quarantine/`.
2. **Transformation (AWS Glue)** — The station and trip jobs clean and validate their respective inputs.
3. **Orchestration (Step Functions)** — Jobs run sequentially: stations, trips, then Athena validation. Glue tasks retry up to three times with exponential backoff; task errors route to `PipelineFailed`.
4. **Validation (Amazon Athena)** — A query checks for null station IDs and reports clean-trip and quarantine row counts. Only the null-station check is currently a pass/fail condition.
5. **Cataloging (Glue Crawlers and Data Catalog)** — Crawlers catalog S3 data in the `pedalcity` database so Athena can query the outputs. Keep output table metadata current before validation.
6. **Monitoring (CloudWatch and SNS)** — CloudWatch monitors failed Step Functions executions and sends alarm notifications through SNS.

##Step-Run Screen Shot:
<img width="1324" height="1029" alt="stepfunctions_graph (1)_edited" src="https://github.com/user-attachments/assets/b6b73fd5-147a-4126-b94b-e88ff0845625" />
## Changelog
### December 3, 2026

- Fixed the Glue job name typo: `padalcity-clean-stations` → `pedalcity-clean-stations`
- Deleted the duplicate `pedalcity-clean-stations-copy` job
- Updated the state machine definition to reference the corrected job name
- Created the `pedalcity-execution-failed` CloudWatch alarm for Step Functions
- Created the `pedalcity-pipeline-alerts` SNS topic for email notifications
- Added Athena post-cleaning validation to the Step Functions definition
- Documented the project, Athena validation prerequisites, and Step Functions IAM permissions

### November 2026

- Created S3 bucket `pedalcity-dataops-jhu-ale-11142026`
- Created Glue jobs `pedalcity-clean-stations` and `pedalcity-clean-trips`
- Created Glue crawlers for raw, failed-quality, and orphan-stations data
- Created the `pedalcity` Glue Data Catalog database
- Created the `pedalcity-etl-pipeline` Step Functions state machine
