# PedalCity AWS Data Pipeline

![AWS](https://img.shields.io/badge/AWS-Glue-orange)
![PySpark](https://img.shields.io/badge/PySpark-3.x-red)
![Python](https://img.shields.io/badge/Python-3.9-blue)

## Overview

End-to-end AWS data quality ETL pipeline that ingests, validates, and routes bike-share trip data for analytics.

## Architecture

```text
Raw S3 Data
    ↓
AWS Glue ETL
    ├── Clean records → cleaned/trips/
    ├── Failed quality checks → quarantine/failed_quality/
    └── Unmatched stations → quarantine/orphan_stations/
                         ↓
                  AWS Glue Crawlers
                         ↓
                  Glue Data Catalog
                         ↓
                    Amazon Athena
```

## AWS Services Used

- AWS Glue ETL jobs and crawlers
- AWS Glue Data Catalog
- Amazon S3 data lake storage
- Amazon Athena SQL querying
- Apache Parquet columnar storage

## Deployment Options

The pipeline infrastructure can be provisioned using different approaches:

| Option | Best for | Skill level | Guide |
|---|---|---|---|
| Terraform | Multi-cloud infrastructure as code | Intermediate | [terraform/](terraform/README.md) |
| AWS CloudFormation | AWS-native infrastructure as code | Intermediate | [cloudformation/](cloudformation/README.md) |
| AWS CDK (Python) | Defining infrastructure with Python | Intermediate | [cdk/](cdk/README.md) |
| AWS CLI | Scripted setup and repeatable commands | Beginner–Intermediate | [cli/](cli/README.md) |
| AWS Console | Manual setup and learning AWS services | Beginner | Set up resources in the AWS Console |

Each infrastructure option is documented separately. Choose one deployment method for an environment; the methods manage overlapping AWS resources and should not be applied together to the same resources.

## Pipeline Logic

1. Ingest raw trip data from Amazon S3.
2. Flag invalid trip durations.
3. Apply data quality rules for `trip_id`, `station_id`, and `duration_min`.
4. Route clean records to `cleaned/trips/`.
5. Route failed records to `quarantine/failed_quality/`.
6. Route unmatched stations to `quarantine/orphan_stations/`.
7. Crawl the outputs into the AWS Glue Data Catalog.
8. Query the cataloged results with Amazon Athena.

## Repository Structure

```text
pedalcity-aws-data-pipeline/
├── README.md
├── glue_jobs/
│   └── pedalcity-clean-trips.py
├── sql/
├── docs/
├── terraform/          # Terraform deployment and guide
├── cloudformation/     # AWS CloudFormation template and guide
├── cdk/                # AWS CDK app in Python and guide
└── cli/                # AWS CLI deployment script and guide
```

## Key Concepts Demonstrated

- PySpark data transformations
- AWS Glue DynamicFrame and DataFrame handling
- Data quality validation patterns
- Referential integrity checks
- Data lakehouse architecture
- Partitioned Parquet output patterns

## Output Zones

| Zone | Purpose |
|---|---|
| Cleaned | Valid trip records ready for analytics |
| Failed quality | Records that fail configured quality rules |
| Orphan stations | Records referencing stations not present in the station reference data |

## Challenges and Lessons Learned

See [docs/challenges.md](docs/challenges.md).

AdditionalAdded Features:
Component	Status
Glue Jobs (CleanStations + CleanTrips)	✅
Step Functions Pipeline	✅
EventBridge Schedule (today 06:00 UTC)	✅
SNS Email Alerts	✅
CloudWatch Logging	✅
X-Ray Tracing	✅
CloudWatch Alarm	✅

## PedalCity ETL Pipeline — Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                        TRIGGER LAYER                           │
│                                                                 │
│          Amazon EventBridge Scheduler                           │
│          Schedule: Daily at 06:00 UTC                           │
└─────────────────────┬───────────────────────────────────────────┘
                      │ Triggers
                      ▼
┌─────────────────────────────────────────────────────────────────┐
│                     ORCHESTRATION LAYER                         │
│                                                                 │
│          AWS Step Functions                                     │
│          State Machine: pedalcity-etl-pipeline                  │
│                                                                 │
│    ┌─────────────────┐       ┌─────────────────┐               │
│    │  CleanStations  │──────▶│   CleanTrips    │               │
│    │   (Glue Job)    │       │   (Glue Job)    │               │
│    └─────────────────┘       └─────────────────┘               │
└─────────────────────┬───────────────────────────────────────────┘
                      │ Reads/Writes
                      ▼
┌─────────────────────────────────────────────────────────────────┐
│                       STORAGE LAYER                             │
│                                                                 │
│          Amazon S3                                              │
│          Raw data (input) → Cleaned data (output)               │
└─────────────────────────────────────────────────────────────────┘
                      │
                      ▼
┌─────────────────────────────────────────────────────────────────┐
│                      MONITORING LAYER                           │
│                                                                 │
│  CloudWatch Logs        X-Ray Tracing       CloudWatch Alarm    │
│  (Execution errors)     (End-to-end trace)  (ExecutionsFailed)  │
│                                    │                            │
│                                    ▼                            │
│                          SNS Topic → Email Alert                │
│                          pedalcity-pipeline-alerts              │
└─────────────────────────────────────────────────────────────────┘
```

## Component Connections

| From | To | How | Purpose |
|------|-----|-----|---------|
| **EventBridge Scheduler** | **Step Functions** | IAM Role trigger | Starts the pipeline daily at 06:00 UTC |
| **Step Functions** | **Glue Job: CleanStations** | StartJobRun state | Runs station data cleaning first |
| **Step Functions** | **Glue Job: CleanTrips** | StartJobRun state | Runs trip data cleaning after stations succeed |
| **Glue Jobs** | **Amazon S3** | Read/Write | Reads raw data, writes cleaned output |
| **Step Functions** | **CloudWatch Logs** | Log group: pedalcity-etl-pipeline | Sends ERROR-level execution logs |
| **Step Functions** | **X-Ray** | Active tracing | Sends trace data for every execution |
| **CloudWatch** | **SNS Topic** | Alarm: pedalcity-execution-failed | Triggers alert when ExecutionsFailed ≥ 1 |
| **SNS Topic** | **Email** | Subscription | Delivers failure notification to owner |


**Overview:**

# PedalCity ETL Pipeline

An automated serverless ETL pipeline built on AWS that cleans and processes bike-share data (stations and trips) on a daily schedule.

## Architecture Overview

The pipeline follows a trigger → orchestrate → process → store pattern, with full observability through logging, tracing, and alerting.

## Pipeline Steps

1. **EventBridge Scheduler** triggers the pipeline daily at 06:00 UTC
2. **AWS Step Functions** orchestrates the workflow:
   - Step 1: Run `CleanStations` Glue job
   - Step 2: Run `CleanTrips` Glue job (only if Step 1 succeeds)
3. **AWS Glue** jobs read raw data from S3, clean it, and write output back to S3

## AWS Services

- **AWS Glue** — PySpark ETL jobs for data cleaning
- **AWS Step Functions** — Workflow orchestration with sequential state machine
- **Amazon EventBridge** — Cron-based daily scheduler
- **Amazon S3** — Raw and cleaned data storage
- **Amazon CloudWatch Logs** — Execution error logging
- **Amazon CloudWatch Alarms** — Failure alerting
- **AWS X-Ray** — Distributed tracing
- **Amazon SNS** — Email notifications
- **AWS IAM** — Least-privilege execution roles

## Monitoring & Observability

| Signal | Tool | Details |
|--------|------|---------|
| Error logs | CloudWatch Logs | Log group: `pedalcity-etl-pipeline`, level: ERROR |
| Execution traces | AWS X-Ray | Active tracing enabled on state machine |
| Failure alerts | CloudWatch Alarm + SNS | Email alert when `ExecutionsFailed >= 1` |

## Deployment Region

- **AWS Region:** `us-east-1` (N. Virginia)

## Key Resources

| Resource | Name |
|----------|------|
| State Machine | `pedalcity-etl-pipeline` |
| Glue Job 1 | `CleanStations` |
| Glue Job 2 | `CleanTrips` |
| Log Group | `pedalcity-etl-pipeline` |
| SNS Topic | `pedalcity-pipeline-alerts` |
| CloudWatch Alarm | `pedalcity-execution-failed` |



