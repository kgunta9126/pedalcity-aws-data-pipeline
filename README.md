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

## Terraform Deployment Option

To provision and manage the AWS resources with Terraform, see the separate [Terraform deployment README](terraform/README.md). This keeps the Terraform setup and deployment steps separate from the pipeline overview.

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
│   └── pedalcity_pipeline.py
├── sql/
│   ├── failed_quality.sql
│   └── orphan_stations.sql
├── architecture/
└── docs/
    └── challenges.md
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
