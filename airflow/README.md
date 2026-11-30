# Airflow orchestration for PedalCity

This directory contains an optional Apache Airflow DAG for orchestrating the AWS resources provisioned by this repository. It does not provision Amazon MWAA or change the existing Glue infrastructure.

## What the DAG does

`pedalcity_data_pipeline` runs daily and:

1. Waits for Parquet files under both `raw/trips/` and `raw/stations/`.
2. Runs the raw trips and raw stations crawlers so the Glue Catalog tables are current.
3. Runs `pedalcity-data-quality-pipeline` and waits for it to finish.
4. Runs the clean trips, failed quality, and orphan stations crawlers in parallel.
5. Runs an Athena count query against `pedalcity.trips` using `pedalcity-workgroup`.

These names match the Terraform deployment defaults. If you customized resource names, update the DAG constants and task configuration.

## Configure Amazon MWAA

1. Deploy the pipeline resources using one of the repository's deployment guides and upload compatible Parquet inputs to `raw/trips/` and `raw/stations/`.
2. Create or configure an MWAA environment with an Airflow version compatible with the Amazon provider in `requirements.txt`. Follow the MWAA dependency guidance and constraints for that Airflow version.
3. Upload `dags/pedalcity_pipeline_dag.py` to the environment's configured DAGs S3 bucket/prefix. Configure `requirements.txt` through the MWAA environment if required by your provider setup.
4. In Airflow, configure the `aws_default` AWS connection (or change `AWS_CONN_ID`) with credentials or a role that can access the pipeline bucket, start and inspect the named Glue crawlers and job, and run Athena queries. Prefer the MWAA execution role and temporary credentials over long-lived access keys.
5. Set the Airflow Variable `pedalcity_bucket` to the S3 bucket name created for your deployment. The Athena workgroup must be configured to write query results to an accessible S3 location.
6. Enable the DAG after confirming that the raw and output crawler names, database, job, workgroup, region, and bucket match your deployment.

The Airflow identity needs suitable S3 read/list access for the sensors, Glue permissions for starting and polling the job and crawlers, and Athena permissions to start, poll, and retrieve query results. Grant only the permissions required in your AWS account; the existing Glue service role is separate and does not automatically grant these permissions to MWAA.

## Scheduling and input behavior

The DAG uses a daily schedule. The sensors are availability checks, not new-object event triggers: if matching files remain in the prefixes, later scheduled runs may process the same inputs again. Use a new run-specific input prefix, clean/archive processed files, or change the orchestration to an event-driven design if duplicate processing is not acceptable. The sensors currently expect `*.parquet`; update their keys if your input format differs.

The crawlers for each stage are parallelized, as are the two raw crawlers. Athena validation runs after all three output crawlers complete. Airflow task retries are enabled; configure email or another notification backend in MWAA if notifications are required. The DAG itself does not configure SMTP or alert destinations.

## Local DAG check

Install Airflow and the Amazon provider using versions compatible with your target MWAA release, then run Airflow's DAG validation/import checks in that environment. MWAA dependency installation should follow AWS's documented constraints for the selected Airflow version.
