output "pipeline_bucket_name" {
  description = "S3 bucket used by the pipeline."
  value       = aws_s3_bucket.pedalcity.bucket
}

output "glue_database_name" {
  description = "Glue Data Catalog database name."
  value       = aws_glue_catalog_database.pedalcity.name
}

output "glue_job_name" {
  description = "Glue ETL job name."
  value       = aws_glue_job.pedalcity_pipeline.name
}

output "athena_workgroup_name" {
  description = "Athena workgroup name."
  value       = aws_athena_workgroup.pedalcity.name
}
