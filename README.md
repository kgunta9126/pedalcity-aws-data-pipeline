# PedalCity AWS Data Pipeline

An end-to-end AWS ETL pipeline for cleaning and validating bike-share station and trip data. AWS Glue processes the data, Step Functions coordinates the jobs, and CloudWatch and SNS provide monitoring and failure notifications.

## Architecture

```text
EventBridge Scheduler (daily at 06:00 UTC)
                 │
                 ▼
Step Functions: pedalcity-etl-pipeline
        ┌────────┴────────┐
        ▼                 ▼
Clean stations        Clean trips
        └────────┬────────┘
                 ▼
     Amazon S3 cleaned and quarantine outputs
                 │
                 ▼
 CloudWatch monitoring → SNS notifications
```

The state machine runs the station job before the trips job. The trips job validates trip fields, checks station references, and routes records to the appropriate S3 output zones.

## Repository structure

```text
pedalcity-aws-data-pipeline/
├── README.md
├── glue/
│   ├── clean_stations.py             # Glue station job script
│   └── clean_trips.py                # Glue trip validation and routing script
├── step-functions/
│   └── pedalcity-etl-pipeline.json   # Sequential state machine definition
├── cloudwatch/
│   ├── alarms.md                     # Alarm documentation
│   └── alarms.json                   # CloudWatch alarm configuration
├── glue_jobs/                        # Existing deployment Glue job scripts
├── sql/                              # Athena queries
├── docs/                             # Project documentation
├── airflow/                          # Optional Airflow orchestration
├── terraform/                        # Terraform deployment guide and files
├── cloudformation/                   # CloudFormation deployment guide and files
├── cdk/                              # AWS CDK app and guide
└── cli/                              # AWS CLI deployment guide and files
```

## Pipeline resources

### AWS Glue jobs

| Job name | Script | Purpose |
|---|---|---|
| `pedalcity-clean-stations` | [`glue/clean_stations.py`](glue/clean_stations.py) | Reads the stations table from the Glue Data Catalog. |
| `pedalcity-clean-trips` | [`glue/clean_trips.py`](glue/clean_trips.py) | Validates trips, separates failed-quality records, and identifies trips with unmatched stations. |

### AWS Step Functions

| State machine | Definition | Behavior |
|---|---|---|
| `pedalcity-etl-pipeline` | [`step-functions/pedalcity-etl-pipeline.json`](step-functions/pedalcity-etl-pipeline.json) | Runs station cleaning, then trip cleaning; retries task failures and routes exhausted failures to `PipelineFailed`. |

Each task has a one-hour timeout and a retry policy with a 60-second initial interval, three maximum attempts, and a backoff rate of 2.

### CloudWatch alarms

- [`cloudwatch/alarms.md`](cloudwatch/alarms.md) documents the Glue job failure alarm.
- [`cloudwatch/alarms.json`](cloudwatch/alarms.json) contains its JSON configuration, including its metric, dimensions, threshold, and SNS action.

Check the alarm's configured metric dimensions and SNS topic ARN against the AWS resources in your account before deploying or updating it.

## Pipeline flow

1. EventBridge Scheduler starts `pedalcity-etl-pipeline` daily at 06:00 UTC.
2. Step Functions runs `pedalcity-clean-stations`.
3. If station cleaning succeeds, Step Functions runs `pedalcity-clean-trips`.
4. The trip job applies data-quality checks for `trip_id`, `station_id`, and `duration_min`, then checks station references.
5. The trip job writes outputs to S3:
   - Valid trips with known stations: `cleaned/trips/`
   - Records failing quality checks: `quarantine/failed_quality/`
   - Valid trips with unmatched stations: `quarantine/orphan_stations/`
6. CloudWatch alarms can notify the configured SNS topic when the configured Glue failure metric breaches its threshold.

## AWS services

- **AWS Glue** — PySpark ETL jobs and Data Catalog
- **AWS Step Functions** — Sequential workflow orchestration
- **Amazon EventBridge Scheduler** — Daily pipeline trigger
- **Amazon S3** — Raw, cleaned, and quarantine data storage
- **Amazon CloudWatch** — Logs, metrics, and alarms
- **Amazon SNS** — Alarm notifications
- **AWS X-Ray** — State machine tracing, if enabled in the deployed configuration
- **Amazon Athena** — SQL queries over cataloged data

## Deployment options

Choose one deployment method for each environment. These options can manage overlapping AWS resources and should not be applied together to the same resources.

| Option | Best for | Guide |
|---|---|---|
| Terraform | Infrastructure as code | [terraform/](terraform/README.md) |
| AWS CloudFormation | AWS-native infrastructure as code | [cloudformation/](cloudformation/README.md) |
| AWS CDK (Python) | Defining infrastructure with Python | [cdk/](cdk/README.md) |
| AWS CLI | Scripted, repeatable setup | [cli/](cli/README.md) |
| Apache Airflow | Optional workflow orchestration | [airflow/](airflow/README.md) |
| AWS Console | Manual setup and learning | Configure resources in the AWS Console. |

Review each deployment guide and the target AWS account's resource names, IAM permissions, region, bucket, alarm dimensions, and SNS topic before deploying. AWS resources may incur charges.

## Deployment region

The documented AWS region is `us-east-1` (N. Virginia). Confirm the region used by your own deployment before applying configuration.

## Further documentation

- [Challenges and lessons learned](docs/challenges.md)
