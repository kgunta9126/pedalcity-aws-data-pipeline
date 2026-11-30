resource "aws_s3_bucket" "pedalcity" {
  bucket = var.bucket_name
}

resource "aws_s3_bucket_public_access_block" "pedalcity" {
  bucket                  = aws_s3_bucket.pedalcity.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "pedalcity" {
  bucket = aws_s3_bucket.pedalcity.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "pedalcity" {
  bucket = aws_s3_bucket.pedalcity.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_glue_catalog_database" "pedalcity" {
  name = var.glue_database
}

# Upload the repository's ETL script so the Glue job runs the checked-in version.
resource "aws_s3_object" "glue_script" {
  bucket       = aws_s3_bucket.pedalcity.id
  key          = "scripts/pedalcity-clean-trips.py"
  source       = "${path.module}/../glue_jobs/pedalcity-clean-trips.py"
  source_hash  = filemd5("${path.module}/../glue_jobs/pedalcity-clean-trips.py")
  content_type = "text/x-python"
}

resource "aws_glue_job" "pedalcity_pipeline" {
  name     = var.glue_job_name
  role_arn = aws_iam_role.glue_role.arn

  command {
    name            = "glueetl"
    script_location = "s3://${aws_s3_bucket.pedalcity.id}/${aws_s3_object.glue_script.key}"
    python_version  = "3"
  }

  default_arguments = {
    "--job-language"        = "python"
    "--OUTPUT_BUCKET"       = aws_s3_bucket.pedalcity.bucket
    "--TempDir"             = "s3://${aws_s3_bucket.pedalcity.id}/tmp/"
    "--enable-metrics"      = "true"
    "--enable-job-insights" = "true"
  }

  glue_version      = var.glue_version
  number_of_workers = var.number_of_workers
  worker_type       = "G.1X"

  depends_on = [aws_iam_role_policy_attachment.glue_service]
}

# These crawlers create the trips and stations catalog tables from uploaded raw data.
resource "aws_glue_crawler" "raw_trips" {
  name          = "pedalcity-raw-trips-crawler"
  database_name = aws_glue_catalog_database.pedalcity.name
  role          = aws_iam_role.glue_role.arn

  s3_target {
    path = "s3://${aws_s3_bucket.pedalcity.id}/raw/trips/"
  }
}

resource "aws_glue_crawler" "raw_stations" {
  name          = "pedalcity-raw-stations-crawler"
  database_name = aws_glue_catalog_database.pedalcity.name
  role          = aws_iam_role.glue_role.arn

  s3_target {
    path = "s3://${aws_s3_bucket.pedalcity.id}/raw/stations/"
  }
}

# The empty prefix makes the cleaned/trips output catalog as pedalcity.trips,
# matching sql/CheckCleanTrips.sql.
resource "aws_glue_crawler" "clean_trips" {
  name          = "pedalcity-clean-trips-crawler"
  database_name = aws_glue_catalog_database.pedalcity.name
  role          = aws_iam_role.glue_role.arn

  s3_target {
    path = "s3://${aws_s3_bucket.pedalcity.id}/cleaned/trips/"
  }
}

resource "aws_glue_crawler" "failed_quality" {
  name          = "pedalcity-failed-quality-crawler"
  database_name = aws_glue_catalog_database.pedalcity.name
  role          = aws_iam_role.glue_role.arn
  table_prefix  = "quarantine_"

  s3_target {
    path = "s3://${aws_s3_bucket.pedalcity.id}/quarantine/failed_quality/"
  }
}

resource "aws_glue_crawler" "orphan_stations" {
  name          = "pedalcity-orphan-stations-crawler"
  database_name = aws_glue_catalog_database.pedalcity.name
  role          = aws_iam_role.glue_role.arn
  table_prefix  = "quarantine_"

  s3_target {
    path = "s3://${aws_s3_bucket.pedalcity.id}/quarantine/orphan_stations/"
  }
}
