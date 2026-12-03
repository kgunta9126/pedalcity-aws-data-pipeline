# PedalCity AWS Data Pipeline

An end-to-end ETL pipeline built on AWS to process bike share station and trip data.

## Architecture

```text
S3 (raw data) → AWS Glue (cleaning) → S3 (clean data)
                                      ↑
                         Step Functions (orchestration)
                                      ↑
                       CloudWatch Alarm (failure monitoring)
                                      ↑
                           SNS (email alerts)
```

## Repository Structure

```text
pedalcity-aws-data-pipeline/
├── glue/
│   ├── clean_stations.py        # Glue job - cleans raw station data
│   └── clean_trips.py           # Glue job - cleans raw trip data
├── step-functions/
│   └── pedalcity-etl-pipeline.json # State machine definition
├── cloudwatch/
│   ├── alarms.md                # Alarm documentation
│   └── alarms.json              # Alarm JSON definition
└── README.md
```

## AWS Resources

### Glue Jobs

| Job Name | Script | Description |
|---|---|---|
| `pedalcity-clean-stations` | `glue/clean_stations.py` | Cleans raw station data |
| `pedalcity-clean-trips` | `glue/clean_trips.py` | Cleans raw trip data |

### Step Functions

| State Machine | Definition | Description |
|---|---|---|
| `pedalcity-etl-pipeline` | `step-functions/pedalcity-etl-pipeline.json` | Orchestrates Glue jobs sequentially |

### CloudWatch & SNS

| Resource | Description |
|---|---|
| `pedalcity-execution-failed` | Alarm — fires when Step Functions execution fails |
| `pedalcity-pipeline-alerts` | SNS topic — sends email notification on alarm |

## Pipeline Flow

1. Step Functions triggers `pedalcity-etl-pipeline`
2. Runs `pedalcity-clean-stations` first
3. On success, runs `pedalcity-clean-trips`
4. Each job retries up to 3 times on failure (60s interval, 2x backoff)
5. On any execution failure, CloudWatch alarm fires → SNS sends email alert

## Changelog

### Dec 3 2026

- Fixed typo in Glue job name: `padalcity-clean-stations` → `pedalcity-clean-stations`
- Deleted duplicate job `pedalcity-clean-stations-copy`
- Updated state machine definition to reference corrected job name
- Created CloudWatch alarm `pedalcity-execution-failed` monitoring Step Functions
- Created SNS topic `pedalcity-pipeline-alerts` for email notifications
- Added full repo documentation
