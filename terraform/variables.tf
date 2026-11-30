variable "aws_region" {
  description = "AWS region where the pipeline resources will be created."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "Globally unique S3 bucket name dedicated to this pipeline. Choose a new name or import an existing bucket into Terraform state."
  type        = string

  validation {
    condition     = length(var.bucket_name) >= 3 && length(var.bucket_name) <= 63
    error_message = "bucket_name must be between 3 and 63 characters."
  }
}

variable "glue_database" {
  description = "Glue Data Catalog database used by the crawlers and ETL job."
  type        = string
  default     = "pedalcity"
}

variable "glue_job_name" {
  description = "Name of the Glue ETL job."
  type        = string
  default     = "pedalcity-data-quality-pipeline"
}

variable "glue_version" {
  description = "AWS Glue version for the ETL job."
  type        = string
  default     = "4.0"
}

variable "number_of_workers" {
  description = "Number of G.1X workers allocated to the Glue job."
  type        = number
  default     = 2

  validation {
    condition     = var.number_of_workers >= 2
    error_message = "number_of_workers must be at least 2 for a G.1X Glue job."
  }
}
