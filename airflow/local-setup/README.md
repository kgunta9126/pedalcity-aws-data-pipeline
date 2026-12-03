# Run the PedalCity Airflow DAG locally with Docker

This optional setup runs the repository's existing Airflow DAG locally in Docker and connects it to AWS. It does not provision AWS resources or change the separate Amazon MWAA setup documented in [`airflow/README.md`](../README.md).

> **AWS costs and access:** Triggering the DAG starts AWS Glue jobs and crawlers and runs Athena queries; S3 and those AWS services may incur charges. Use an AWS identity with only the permissions the pipeline needs. Do not put AWS access keys in this repository or in the Compose file.

## Prerequisites

- Docker Engine and the Docker Compose plugin (`docker compose`).
- AWS CLI configured with a profile that can access this pipeline's S3 bucket, Glue resources, and Athena. The Compose setup mounts your local `~/.aws` directory read-only.
- The deployed resource names and bucket must match the DAG. The DAG currently reads `pedalcity_bucket` from an Airflow Variable; its value must be your bucket name.

## Configure and start

From the repository root:

```sh
cd airflow/local-setup
cp .env.example .env
```

Edit `.env` and set `AIRFLOW_UID` to your host user's numeric ID (`id -u` on Linux/macOS) and `AWS_PROFILE` to the AWS CLI profile to use. `AIRFLOW_ADMIN_PASSWORD` can optionally be set to replace the local default login password. The `.env` file is ignored by Git.

Confirm that `~/.aws` contains the selected profile. On Linux/macOS, then initialize the database and create the local admin user:

```sh
docker compose up airflow-init
```

Start the services:

```sh
docker compose up -d
```

Open <http://localhost:8080>. The default local login is `airflow` / `airflow`, unless you set `AIRFLOW_ADMIN_PASSWORD` in `.env` before initialization. Change the password for any shared or non-disposable environment.

## Configure the DAG and AWS connection

1. In the Airflow UI, go to **Admin → Variables** and add `pedalcity_bucket` with the bucket name created for your deployment.
2. Go to **Admin → Connections** and edit `aws_default`. Set the connection type to **Amazon Web Services** and set Extra to `{"region_name":"us-east-1","profile_name":"YOUR_AWS_PROFILE"}`. This profile must match `AWS_PROFILE` in `.env`. The DAG uses the AWS connection and region for its S3, Glue, and Athena operations.
3. Enable `pedalcity_data_pipeline`, then trigger it manually. The repo DAG waits for raw CSV inputs, starts `pedalcity-data-quality-pipeline`, runs raw and output Glue crawlers, and validates clean and quarantine tables with Athena. Confirm all resource names and the Athena workgroup/output configuration match your AWS deployment before triggering.

Airflow runs locally, but the DAG calls real AWS services and uses your configured S3 bucket. The Docker setup installs `apache-airflow-providers-amazon==8.19.0` into the Airflow containers.

## Stop and reset

```sh
docker compose down
```

To also delete the local Airflow database and run history:

```sh
docker compose down --volumes --remove-orphans
```

Logs are stored in the ignored `logs/` directory. Do not commit `.env`, AWS credentials, Airflow logs, or database volumes. On Windows, ensure Docker Desktop can access the repository and your AWS configuration directory; adapt the AWS volume path if needed.
