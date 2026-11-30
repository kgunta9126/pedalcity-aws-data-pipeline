from aws_cdk import (
    CfnOutput,
    CfnParameter,
    Stack,
    aws_athena as athena,
    aws_glue as glue,
    aws_iam as iam,
    aws_s3 as s3,
)
from constructs import Construct


class PedalCityStack(Stack):
    def __init__(self, scope: Construct, construct_id: str, **kwargs) -> None:
        super().__init__(scope, construct_id, **kwargs)

        bucket_name = CfnParameter(
            self,
            "BucketName",
            type="String",
            description="Globally unique S3 bucket name for the pipeline",
        )
        database_name = "pedalcity"
        bucket = s3.Bucket(
            self,
            "PedalCityBucket",
            bucket_name=bucket_name.value_as_string,
            block_public_access=s3.BlockPublicAccess.BLOCK_ALL,
            encryption=s3.BucketEncryption.S3_MANAGED,
            versioned=True,
        )
        database = glue.CfnDatabase(
            self,
            "PedalCityDatabase",
            catalog_id=self.account,
            database_input=glue.CfnDatabase.DatabaseInputProperty(
                name=database_name,
            ),
        )

        glue_role = iam.Role(
            self,
            "PedalCityGlueRole",
            assumed_by=iam.ServicePrincipal("glue.amazonaws.com"),
            managed_policies=[
                iam.ManagedPolicy.from_aws_managed_policy_name(
                    "service-role/AWSGlueServiceRole"
                )
            ],
        )
        bucket.grant_read_write(glue_role)

        glue.CfnJob(
            self,
            "PedalCityGlueJob",
            name="pedalcity-data-quality-pipeline",
            role=glue_role.role_arn,
            glue_version="4.0",
            worker_type="G.1X",
            number_of_workers=2,
            command=glue.CfnJob.JobCommandProperty(
                name="glueetl",
                python_version="3",
                script_location=bucket.s3_url_for_object(
                    "scripts/pedalcity-clean-trips.py"
                ),
            ),
            default_arguments={
                "--job-language": "python",
                "--OUTPUT_BUCKET": bucket.bucket_name,
                "--TempDir": bucket.s3_url_for_object("tmp/"),
                "--enable-metrics": "true",
                "--enable-job-insights": "true",
            },
        )

        crawler_targets = {
            "RawTrips": ("pedalcity-raw-trips-crawler", "raw/trips/", None),
            "RawStations": ("pedalcity-raw-stations-crawler", "raw/stations/", None),
            "CleanTrips": ("pedalcity-clean-trips-crawler", "cleaned/trips/", None),
            "FailedQuality": (
                "pedalcity-failed-quality-crawler",
                "quarantine/failed_quality/",
                "quarantine_",
            ),
            "OrphanStations": (
                "pedalcity-orphan-stations-crawler",
                "quarantine/orphan_stations/",
                "quarantine_",
            ),
        }
        for logical_id, (crawler_name, prefix, table_prefix) in crawler_targets.items():
            crawler = glue.CfnCrawler(
                self,
                logical_id,
                name=crawler_name,
                database_name=database_name,
                role=glue_role.role_arn,
                table_prefix=table_prefix,
                targets=glue.CfnCrawler.TargetsProperty(
                    s3_targets=[
                        glue.CfnCrawler.S3TargetProperty(
                            path=bucket.s3_url_for_object(prefix)
                        )
                    ]
                ),
            )
            crawler.add_dependency(database)

        athena.CfnWorkGroup(
            self,
            "PedalCityAthenaWorkgroup",
            name="pedalcity-workgroup",
            work_group_configuration=athena.CfnWorkGroup.WorkGroupConfigurationProperty(
                result_configuration=athena.CfnWorkGroup.ResultConfigurationProperty(
                    output_location=bucket.s3_url_for_object("athena-results/")
                )
            ),
        )

        CfnOutput(self, "PipelineBucketName", value=bucket.bucket_name)
        CfnOutput(self, "GlueDatabaseName", value=database_name)
