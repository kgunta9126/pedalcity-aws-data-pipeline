#!/usr/bin/env bash
set -euo pipefail

# One-time bootstrap for a fresh deployment. Set a globally unique bucket name.
REGION="${AWS_REGION:-${AWS_DEFAULT_REGION:-us-east-1}}"
BUCKET_NAME="${BUCKET_NAME:?Set BUCKET_NAME to a globally unique S3 bucket name}"
DATABASE_NAME="${GLUE_DATABASE_NAME:-pedalcity}"
GLUE_JOB_NAME="${GLUE_JOB_NAME:-pedalcity-data-quality-pipeline}"
ROLE_NAME="${GLUE_ROLE_NAME:-AWSGlueServiceRole-pedalcity}"
SCRIPT_PATH="glue_jobs/pedalcity-clean-trips.py"
SCRIPT_KEY="scripts/pedalcity-clean-trips.py"

command -v aws >/dev/null || { echo "AWS CLI is required." >&2; exit 1; }
test -f "$SCRIPT_PATH" || { echo "Missing $SCRIPT_PATH; run this script from the repository root." >&2; exit 1; }

if [[ "$REGION" == "us-east-1" ]]; then
  aws s3api create-bucket --bucket "$BUCKET_NAME" --region "$REGION"
else
  aws s3api create-bucket \
    --bucket "$BUCKET_NAME" \
    --region "$REGION" \
    --create-bucket-configuration "LocationConstraint=$REGION"
fi
aws s3api put-public-access-block \
  --bucket "$BUCKET_NAME" \
  --public-access-block-configuration \
  'BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true'
aws s3api put-bucket-versioning \
  --bucket "$BUCKET_NAME" \
  --versioning-configuration Status=Enabled
aws s3api put-bucket-encryption \
  --bucket "$BUCKET_NAME" \
  --server-side-encryption-configuration \
  '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
cat > "$TMP_DIR/trust-policy.json" <<'JSON'
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": {"Service": "glue.amazonaws.com"},
    "Action": "sts:AssumeRole"
  }]
}
JSON
cat > "$TMP_DIR/bucket-policy.json" <<JSON
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": ["s3:GetBucketLocation", "s3:ListBucket"],
      "Resource": "arn:aws:s3:::$BUCKET_NAME"
    },
    {
      "Effect": "Allow",
      "Action": ["s3:AbortMultipartUpload", "s3:DeleteObject", "s3:GetObject", "s3:ListMultipartUploadParts", "s3:PutObject"],
      "Resource": "arn:aws:s3:::$BUCKET_NAME/*"
    }
  ]
}
JSON
aws iam create-role \
  --role-name "$ROLE_NAME" \
  --assume-role-policy-document "file://$TMP_DIR/trust-policy.json"
aws iam attach-role-policy \
  --role-name "$ROLE_NAME" \
  --policy-arn arn:aws:iam::aws:policy/service-role/AWSGlueServiceRole
aws iam put-role-policy \
  --role-name "$ROLE_NAME" \
  --policy-name PedalCityBucketAccess \
  --policy-document "file://$TMP_DIR/bucket-policy.json"
ROLE_ARN="$(aws iam get-role --role-name "$ROLE_NAME" --query 'Role.Arn' --output text)"

aws glue create-database \
  --region "$REGION" \
  --database-input "Name=$DATABASE_NAME"
aws s3 cp "$SCRIPT_PATH" "s3://$BUCKET_NAME/$SCRIPT_KEY"
aws glue create-job \
  --region "$REGION" \
  --name "$GLUE_JOB_NAME" \
  --role "$ROLE_ARN" \
  --glue-version '4.0' \
  --worker-type G.1X \
  --number-of-workers 2 \
  --command "Name=glueetl,ScriptLocation=s3://$BUCKET_NAME/$SCRIPT_KEY,PythonVersion=3" \
  --default-arguments "{\"--job-language\":\"python\",\"--OUTPUT_BUCKET\":\"$BUCKET_NAME\",\"--TempDir\":\"s3://$BUCKET_NAME/tmp/\",\"--enable-metrics\":\"true\",\"--enable-job-insights\":\"true\"}"

create_crawler() {
  local name="$1" path="$2" prefix="${3:-}"
  local prefix_arg=()
  if [[ -n "$prefix" ]]; then prefix_arg=(--table-prefix "$prefix"); fi
  aws glue create-crawler \
    --region "$REGION" \
    --name "$name" \
    --database-name "$DATABASE_NAME" \
    --role "$ROLE_ARN" \
    "${prefix_arg[@]}" \
    --targets "S3Targets=[{Path=s3://$BUCKET_NAME/$path}]"
}
create_crawler pedalcity-raw-trips-crawler raw/trips/
create_crawler pedalcity-raw-stations-crawler raw/stations/
create_crawler pedalcity-clean-trips-crawler cleaned/trips/
create_crawler pedalcity-failed-quality-crawler quarantine/failed_quality/ quarantine_
create_crawler pedalcity-orphan-stations-crawler quarantine/orphan_stations/ quarantine_

aws athena create-work-group \
  --region "$REGION" \
  --name pedalcity-workgroup \
  --configuration "ResultConfiguration={OutputLocation=s3://$BUCKET_NAME/athena-results/}"

echo "Infrastructure created in $REGION. Upload raw input files to s3://$BUCKET_NAME/raw/trips/ and s3://$BUCKET_NAME/raw/stations/."
echo "Run both raw crawlers before starting the Glue job. This script is intended for a new deployment; it does not update existing resources."
