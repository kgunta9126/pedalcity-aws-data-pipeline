# AWS CDK (Python) deployment

This CDK app provisions the PedalCity pipeline's private, versioned S3 bucket, Glue database, Glue job and scoped service role, five crawlers, and Athena workgroup.

## Prerequisites

- Python 3.9 or newer, Node.js (for the AWS CDK CLI), and AWS CDK v2.
- AWS credentials configured for the account and region you intend to use.
- A globally unique S3 bucket name.

Resources created in AWS may incur charges. Review the synthesized template and deployment changes before applying.

## Install and deploy

From the repository root:

```sh
python -m venv .venv
source .venv/bin/activate
pip install -r cdk/requirements.txt
npm install -g aws-cdk
cdk bootstrap aws://ACCOUNT_ID/REGION
cdk -a "python cdk/app.py" synth \
  -c account=ACCOUNT_ID -c region=REGION
cdk -a "python cdk/app.py" deploy \
  -c account=ACCOUNT_ID -c region=REGION \
  --parameters PedalCityStack:BucketName=replace-with-a-globally-unique-name
```

After deployment, upload the ETL script using the bucket name shown in the stack outputs:

```sh
aws s3 cp glue_jobs/pedalcity-clean-trips.py \
  s3://YOUR_PIPELINE_BUCKET/scripts/pedalcity-clean-trips.py
```

Upload compatible trip and station inputs to `raw/trips/` and `raw/stations/`, run the raw crawlers, run the Glue job, and then run the output crawlers. Ensure the identity running Athena queries has access to the workgroup's `athena-results/` output location.

## Cleanup

```sh
cdk -a "python cdk/app.py" destroy \
  -c account=ACCOUNT_ID -c region=REGION
```

Empty the bucket before destroying the stack; review the data and resources before cleanup.
