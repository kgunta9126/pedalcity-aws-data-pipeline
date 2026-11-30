# Terraform deployment for PedalCity

This directory provisions the AWS resources used by the PedalCity data-quality pipeline: a private, versioned S3 bucket, Glue catalog database and crawlers, a Glue ETL job, a scoped Glue service role, and an Athena workgroup.

## Before you start

- Install Terraform 1.5+ and configure AWS credentials for the account you intend to use.
- Choose an S3 bucket name that is globally unique. Do not commit credentials or local Terraform state.
- The Glue job expects raw trip files under `raw/trips/` and station reference files under `raw/stations/`. The source files must have a schema compatible with the ETL script.
- These resources are created in your AWS account and may incur charges. Review the plan before applying.

The bucket and Glue database are managed as Terraform resources. If you already created either resource manually, use a new name or import the existing resource into Terraform state before applying; Terraform cannot create a second resource with the same name.

## Configure and deploy

From the repository root:

```sh
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
# Edit terraform/terraform.tfvars and set a globally unique bucket_name.
terraform -chdir=terraform init
terraform -chdir=terraform fmt -check
terraform -chdir=terraform validate
terraform -chdir=terraform plan
terraform -chdir=terraform apply
```

Terraform uploads `glue_jobs/pedalcity-clean-trips.py` to the bucket and configures the Glue job to use it. The script receives the bucket name as `--OUTPUT_BUCKET`, so its output locations match the provisioned bucket.

## Run the pipeline

1. Upload the raw trip and station files to `s3://<bucket>/raw/trips/` and `s3://<bucket>/raw/stations/`.
2. In AWS Glue, run the `pedalcity-raw-trips-crawler` and `pedalcity-raw-stations-crawler` crawlers. Confirm that they create `trips` and `stations` in the configured database. The ETL job reads those catalog tables.
3. Run the Glue ETL job named `pedalcity-data-quality-pipeline` (or the value configured by `glue_job_name`).
4. Run the clean-trips, failed-quality, and orphan-stations crawlers after the job writes output files.
5. In Athena, select the `pedalcity-workgroup` workgroup and the configured database, then run the queries under `sql/`. The workgroup stores query results in the bucket's `athena-results/` prefix.

Crawler table names can depend on the layout and format of the uploaded files. Check the names in the Glue Data Catalog; adjust the SQL or crawler prefixes if they differ from the expected names.

## IAM and access notes

The Glue role uses the AWS-managed `AWSGlueServiceRole` policy and a custom S3 policy scoped to this pipeline bucket. This is intentionally narrower than `AmazonS3FullAccess`. The AWS identity running Terraform needs permission to create the listed S3, IAM, Glue, and Athena resources and to pass the Glue role to AWS Glue. Athena users also need appropriate permissions to query the Glue catalog and read the data/write query results in S3; those user permissions are not granted by the workgroup resource.

## Cleanup

To remove resources created by this configuration, run:

```sh
terraform -chdir=terraform destroy
```

The bucket is not configured for force deletion. Empty it first if you want Terraform to delete it. Review the destroy plan carefully, especially if you placed data in the bucket.
