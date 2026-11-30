resource "aws_athena_workgroup" "pedalcity" {
  name = "pedalcity-workgroup"

  configuration {
    enforce_workgroup_configuration = true

    result_configuration {
      output_location = "s3://${aws_s3_bucket.pedalcity.id}/athena-results/"
    }
  }
}
