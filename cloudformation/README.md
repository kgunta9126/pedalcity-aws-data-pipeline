# CloudFormation deployment

This template provisions the PedalCity pipeline's private, versioned S3 bucket, Glue database, Glue job and scoped service role, five crawlers, and Athena workgroup.

## Prerequisites

- AWS CLI configured with credentials authorized to create these resources.
- An S3 bucket name that is globally unique.
- The repository's Glue ETL script at `glue_jobs/pedalcity-clean-trips.py`.

Resources created in AWS may incur charges. Review the template and stack changes before deploying. Do not reuse a bucket containing data you need to keep.

## Deploy

From the repository root, replace the example bucket name with a globally unique name:

```sh
aws cloudformation deploy \
  --template-file cloudformation/template.yaml \
  --stack-name pedalcity-data-pipeline \
  --parameter-overrides BucketName=replace-with-a-globally-unique-name \
  --capabilities CAPABILITY_IAM
```

After the stack completes, upload the ETL script to the key expected by the Glue job:

```sh
BUCKET_NAME=replace-with-a-globally-unique-name
aws s3 cp glue_jobs/pedalcity-clean-trips.py \
  "s3://${BUCKET_NAME}/scripts/pedalcity-clean-trips.py"
```

The job will not run until this script and compatible trip and station files are present. Upload raw inputs to `raw/trips/` and `raw/stations/`, run the raw crawlers, run the Glue job, and then run the output crawlers. The crawler names and job name are listed in the CloudFormation template.

The workgroup writes Athena query results to `athena-results/`. Ensure the identity running Athena queries has the necessary S3 access to that prefix.

## Cleanup

To remove the stack:

```sh
aws cloudformation delete-stack --stack-name pedalcity-data-pipeline
aws cloudformation wait stack-delete-complete --stack-name pedalcity-data-pipeline
```

Empty the S3 bucket first; CloudFormation will not delete a non-empty bucket. Review the stack and data before cleanup.
