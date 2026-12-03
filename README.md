# PedalCity AWS Data Pipeline

A cloud-native, end-to-end ETL data pipeline built on AWS to ingest, clean, validate, and analyze bike-share station and trip data from the PedalCity bike-share program.

## Project Overview

PedalCity is a bike-share analytics project that processes raw station and trip data through a fully automated AWS pipeline. The pipeline handles data ingestion into Amazon S3, cleaning and transformation through AWS Glue, orchestration through AWS Step Functions, data cataloging through Glue Crawlers, and monitoring through Amazon CloudWatch and Amazon SNS alerts.

## Architecture

```text
┌──────────────────────────────────────┐
│              Amazon S3               │
│  pedalcity-dataops-jhu-ale-11142026  │
│  ├── raw/stations/                   │
│  ├── raw/trips/                      │
│  ├── clean/stations/                 │
│  ├── clean/trips/                    │
│  └── failed-quality/                 │
└──────────────────┬───────────────────┘
                   │
┌──────────────────▼───────────────────┐
│               AWS Glue               │
│  ├── pedalcity-clean-stations        │
│  └── pedalcity-clean-trips           │
└──────────────────┬───────────────────┘
                   │
┌──────────────────▼───────────────────┐
│          AWS Step Functions          │
│       pedalcity-etl-pipeline         │
│  Sequential orchestration with retry │
└──────────────────┬───────────────────┘
                   │
       ┌───────────┼───────────┐
       │           │           │
┌──────▼─────┐ ┌───▼────────┐ ┌▼──────────────┐
│Glue Crawlers│ │CloudWatch │ │    SNS       │
│- Raw        │ │Execution  │ │Pipeline Alerts│
│- Failed     │ │failure    │ └──────────────┘
│  quality    │ │alarm      │
│- Orphan     │ └───────────┘
│  stations   │
└──────┬───────┘
       │
┌──────▼───────────────────────────────┐
│          AWS Glue Data Catalog       │
│  Database: pedalcity                 │
└──────────────────────────────────────┘
```

## Repository Structure

```text
pedalcity-aws-data-pipeline/
├── glue/
│   ├── clean_stations.py                 # Cleans raw station data
│   └── clean_trips.py                    # Cleans raw trip data
├── step-functions/
│   └── pedalcity-etl-pipeline.json       # State machine definition
├── cloudwatch/
│   ├── alarms.md                         # Alarm documentation
│   └── alarms.json                       # Alarm JSON definition
└── README.md
```

## AWS Resources

### Amazon S3

| Bucket | Purpose |
|---|---|
| `pedalcity-dataops-jhu-ale-11142026` | Central data lake for raw, clean, and failed-quality data |

#### Folder structure

```text
pedalcity-dataops-jhu-ale-11142026/
├── raw/
│   ├── stations/                         # Raw station data
│   └── trips/                            # Raw trip data
├── clean/
│   ├── stations/                         # Cleaned station data
│   └── trips/                            # Cleaned trip data
└── failed-quality/                       # Records failing quality checks
```

### AWS Glue Jobs

| Job Name | Glue Version | Worker Type | Workers | Description |
|---|---|---|---|---|
| `pedalcity-clean-stations` | 6.0 | G.1X | 10 | Cleans and validates raw station data |
| `pedalcity-clean-trips` | 6.0 | G.1X | 10 | Cleans and validates raw trip data |

**IAM role:** `AWSGlueServiceRole-PedalCity`

### AWS Glue Crawlers

| Crawler Name | Purpose |
|---|---|
| `pedalcity-raw-crawler` | Catalogs raw S3 data in the Glue Data Catalog |
| `pedalcity-failed-quality-crawler` | Catalogs records that failed data-quality checks |
| `pedalcity-orphan-stations-crawler` | Catalogs orphan station records |

### AWS Glue Data Catalog

| Database | Description |
|---|---|
| `pedalcity` | Central metadata catalog for PedalCity tables |

### AWS Step Functions

| State Machine | Type | Description |
|---|---|---|
| `pedalcity-etl-pipeline` | STANDARD | Orchestrates Glue jobs sequentially with retry logic |

#### Execution flow

```text
START
  │
  ▼
CleanStations (pedalcity-clean-stations)
  │  Retry: 3 times, 60-second interval, 2x backoff
  ▼  Success
CleanTrips (pedalcity-clean-trips)
  │  Retry: 3 times, 60-second interval, 2x backoff
  ▼  Success
END

Any failure → PipelineFailed
```

### Amazon CloudWatch

| Alarm Name | Metric | Namespace | Threshold | Description |
|---|---|---|---|---|
| `pedalcity-execution-failed` | `ExecutionsFailed` | `AWS/States` | > 1 failed execution | Fires when the Step Functions pipeline execution fails |

### Amazon SNS

| Topic Name | Description |
|---|---|
| `pedalcity-pipeline-alerts` | Sends an email notification when the CloudWatch alarm fires |

## Orchestration Strategy

The pipeline uses a layered orchestration approach:

1. **Data storage (S3)** — Raw data lands in S3 under `raw/`. Cleaned data is written to `clean/`, while records that fail quality checks go to `failed-quality/`.
2. **Transformation (AWS Glue)** — Two Glue jobs handle cleaning and validation. Both run on Glue 6.0 with G.1X workers.
3. **Orchestration (AWS Step Functions)** — The state machine runs the station job first, then the trip job. Built-in retry logic handles transient failures through three retries with exponential backoff.
4. **Data cataloging (Glue Crawlers and Data Catalog)** — Crawlers catalog S3 data into the `pedalcity` Glue database, making it available for querying through Amazon Athena.
5. **Monitoring (Amazon CloudWatch and SNS)** — A CloudWatch alarm watches for Step Functions execution failures. On an alarm state, SNS sends an email alert to the team.

## Changelog

### December 3, 2026

- Fixed the Glue job name typo: `padalcity-clean-stations` → `pedalcity-clean-stations`
- Deleted the duplicate `pedalcity-clean-stations-copy` job
- Updated the state machine definition to reference the corrected job name
- Created the `pedalcity-execution-failed` CloudWatch alarm for Step Functions
- Created the `pedalcity-pipeline-alerts` SNS topic for email notifications
- Documented the complete project in this repository

### November 2026

- Created S3 bucket `pedalcity-dataops-jhu-ale-11142026`
- Created Glue jobs `pedalcity-clean-stations` and `pedalcity-clean-trips`
- Created Glue crawlers for raw, failed-quality, and orphan-stations data
- Created the `pedalcity` Glue Data Catalog database
- Created the `pedalcity-etl-pipeline` Step Functions state machine
