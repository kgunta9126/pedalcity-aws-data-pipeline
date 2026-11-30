# AWS CLI deployment

This shell script creates the PedalCity S3 bucket, Glue database and ETL job, scoped Glue role, five crawlers, and Athena workgroup using AWS CLI commands.

## Prerequisites

- Bash and AWS CLI v2 installed.
- AWS credentials configured for the target account, with permission to create S3, IAM, Glue, and Athena resources.
- A globally unique bucket name.

Resources created in AWS may incur charges. The script is designed for a fresh deployment and is not idempotent: do not run it against resources that already exist. Review `deploy.sh` before running it.

## Deploy

From the repository root:

```sh
export AWS_REGION=us-east-1
export BUCKET_NAME=replace-with-a-globally-unique-name
bash cli/deploy.sh
```

Use the AWS region where you intend to run the pipeline. After provisioning, upload compatible trip and station files to `raw/trips/` and `raw/stations/`. Run the raw crawlers first, then the Glue job, and finally the output crawlers. The workgroup writes Athena results to `athena-results/`; the identity running queries needs S3 access to that location.

## Cleanup

The script does not automatically delete resources. Review and remove the resources through AWS Console or AWS CLI only after confirming the bucket contains no data you need. Remove Glue crawlers and job, Athena workgroup, Glue database and IAM role, then empty and delete the S3 bucket.
