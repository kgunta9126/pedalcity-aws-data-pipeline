# Run the PedalCity Airflow DAG locally

This optional setup runs Apache Airflow on your computer and connects it to AWS. It is separate from the existing [`airflow/`](../README.md) DAG setup, which documents the repository's MWAA-oriented workflow.

> **AWS costs and access:** Airflow itself runs locally, but the DAG starts AWS Glue jobs and crawlers and runs Athena queries. Those AWS services and S3 storage may incur charges. Use an AWS identity with only the permissions needed for this pipeline, and never commit AWS access keys or secrets.

## Prerequisites

- Python 3.10 or 3.11 and `venv`.
- An AWS account with the pipeline's S3 bucket, Glue job and crawlers, Glue Data Catalog tables, and Athena configured.
- AWS credentials available locally, preferably through an AWS CLI profile or IAM Identity Center (`aws configure sso`).

The DAG uses the sample bucket `pedalcity-dataops-jhu-ale-11142026` and region `us-east-1`. Update the bucket name and Athena output location in `dags/pedalcity_pipeline_dag.py` if your deployment uses different values. Confirm the job name, crawler names, database, and table names match your deployed resources before triggering it.

## Install Airflow

From the repository root, create and activate a virtual environment:

```sh
python3 -m venv .venv-airflow
source .venv-airflow/bin/activate
```

On Windows PowerShell, use `py -3.10 -m venv .venv-airflow` and activate it with `.venv-airflow\\Scripts\\Activate.ps1`.

Install pinned versions using the official Airflow constraints file for your Python version. This avoids incompatible dependency upgrades:

```sh
PYTHON_VERSION="$(python -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")')"
pip install -r airflow/local-setup/requirements.txt \\
  --constraint "https://raw.githubusercontent.com/apache/airflow/constraints-2.8.0/constraints-${PYTHON_VERSION}.txt"
```

Set Airflow's home directory and point it at this setup's DAG folder:

```sh
export AIRFLOW_HOME="$PWD/.airflow"
export AIRFLOW__CORE__DAGS_FOLDER="$PWD/airflow/local-setup/dags"
airflow db init
```

For Windows PowerShell, set the same variables with `$env:AIRFLOW_HOME="$PWD/.airflow"` and `$env:AIRFLOW__CORE__DAGS_FOLDER="$PWD/airflow/local-setup/dags"`.

Create a local Airflow admin user (choose a unique password):

```sh
airflow users create \
  --username admin \
  --password 'REPLACE_WITH_A_STRONG_LOCAL_PASSWORD' \
  --firstname Admin \
  --lastname User \
  --role Admin \
  --email admin@pedalcity.com
```

## Configure AWS credentials

The DAG uses the Airflow connection ID `aws_default`. For a local profile, set its `aws_profile` extra without entering long-lived keys in the UI:

1. In a separate terminal, activate the same virtual environment and set the same `AIRFLOW_HOME` and DAG-folder environment variables.
2. Open `http://localhost:8080`, then go to **Admin → Connections** and edit or add `aws_default`.
3. Set **Connection Type** to **Amazon Web Services**. In **Extra**, use `{"region_name":"us-east-1","profile_name":"YOUR_AWS_PROFILE"}`. Replace the profile name with the one configured on your computer.
4. Check that the selected AWS identity can list/read the source S3 prefixes, start and inspect the named Glue job and crawlers, run/get Athena query results, and access the Athena results location.

If you use IAM Identity Center or another credential provider, authenticate with the AWS CLI first and configure the connection according to your provider. Avoid putting access keys in this repository or in shell history. Check the active identity with `aws sts get-caller-identity --profile YOUR_AWS_PROFILE`.

## Start Airflow and run the DAG

Use two terminals, both with the virtual environment activated and the Airflow environment variables set.

Terminal 1:

```sh
airflow webserver --port 8080
```

Terminal 2:

```sh
airflow scheduler
```

Then:

1. Visit `http://localhost:8080` and sign in with the local admin user.
2. Find `pedalcity_data_pipeline` and enable it.
3. Select **Trigger DAG** to run it manually.
4. Inspect the task logs and confirm that the sensors, Glue job, crawlers, and Athena validation all succeed.

The DAG waits for matching CSV files under `raw/trips/` and `raw/stations/`, starts the Glue ETL job, runs the failed-quality and orphan-stations crawlers in parallel, and then runs an Athena query that counts the three output tables.

## Troubleshooting and cleanup

- **DAG import error:** Confirm the virtual environment is active and both pinned packages installed; check the DAG import errors in the Airflow UI.
- **S3 sensor timeout:** Verify the bucket, region, AWS profile, permissions, and that matching `.csv` objects exist under both prefixes.
- **Glue/Athena errors:** Verify the configured resource and catalog names, IAM permissions, and Athena output location.
- **Stop Airflow:** Press `Ctrl+C` in both terminals. Remove the local environment and metadata with `rm -rf .venv-airflow .airflow` when you no longer need them (PowerShell: `Remove-Item -Recurse -Force .venv-airflow, .airflow`).

Do not commit `.venv-airflow/`, `.airflow/`, Airflow logs, or local AWS credentials.
