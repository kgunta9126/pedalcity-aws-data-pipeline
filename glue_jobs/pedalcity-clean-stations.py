import sys

from awsglue.utils import getResolvedOptions
from awsglue.context import GlueContext
from awsglue.dynamicframe import DynamicFrame
from awsglue.job import Job
from pyspark.context import SparkContext
from pyspark.sql.functions import col

args = getResolvedOptions(sys.argv, ["JOB_NAME", "OUTPUT_BUCKET"])
sc = SparkContext()
glue_context = GlueContext(sc)
spark = glue_context.spark_session
job = Job(glue_context)
job.init(args["JOB_NAME"], args)

# Read raw station records from the Glue Data Catalog.
source_stations = glue_context.create_dynamic_frame.from_catalog(
    database="pedalcity",
    table_name="stations",
    transformation_ctx="source_stations",
)

# Remove records that cannot be used as station references.
stations_df = source_stations.toDF()
clean_stations_df = stations_df.filter(col("station_id").isNotNull())
clean_stations = DynamicFrame.fromDF(
    clean_stations_df, glue_context, "clean_stations"
)

# Write cleaned station data to the configured pipeline bucket.
glue_context.write_dynamic_frame.from_options(
    frame=clean_stations,
    connection_type="s3",
    connection_options={
        "path": f"s3://{args['OUTPUT_BUCKET']}/cleaned/stations/",
        "partitionKeys": [],
    },
    format="glueparquet",
    format_options={"compression": "snappy"},
    transformation_ctx="write_clean_stations",
)

job.commit()
