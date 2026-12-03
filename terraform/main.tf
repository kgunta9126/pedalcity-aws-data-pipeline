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

# Upload the repository's ETL scripts so Glue runs the checked-in versions.
resource "aws_s3_object" "glue_script" {
  bucket       = aws_s3_bucket.pedalcity.id
  key          = "scripts/pedalcity-clean-trips.py"
  source       = "${path.module}/../glue_jobs/pedalcity-clean-trips.py"
  source_hash  = filemd5("${path.module}/../glue_jobs/pedalcity-clean-trips.py")
  content_type = "text/x-python"
}

resource "aws_s3_object" "stations_glue_script" {
  bucket       = aws_s3_bucket.pedalcity.id
  key          = "scripts/pedalcity-clean-stations.py"
  source       = "${path.module}/../glue_jobs/pedalcity-clean-stations.py"
  source_hash  = filemd5("${path.module}/../glue_jobs/pedalcity-clean-stations.py")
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

resource "aws_glue_job" "clean_stations" {
  name     = "pedalcity-clean-stations"
  role_arn = aws_iam_role.glue_role.arn

  command {
    name            = "glueetl"
    script_location = "s3://${aws_s3_bucket.pedalcity.id}/${aws_s3_object.stations_glue_script.key}"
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

# The empty prefix makes cleaned trips catalog as pedalcity.trips.
resource "aws_glue_crawler" "clean_trips" {
  name          = "pedalcity-clean-trips-crawler"
  database_name = aws_glue_catalog_database.pedalcity.name
  role          = aws_iam_role.glue_role.arn

  s3_target {
    path = "s3://${aws_s3_bucket.pedalcity.id}/cleaned/trips/"
  }
}

# Keep the cleaned station output in its own Catalog table and crawler.
resource "aws_glue_crawler" "clean_stations" {
  name          = "pedalcity-clean-stations-crawler"
  database_name = aws_glue_catalog_database.pedalcity.name
  role          = aws_iam_role.glue_role.arn

  s3_target {
    path = "s3://${aws_s3_bucket.pedalcity.id}/cleaned/stations/"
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
