import sys
import re
from awsglue.transforms import *
from awsglue.utils import getResolvedOptions
from pyspark.context import SparkContext
from awsglue.context import GlueContext
from awsglue.job import Job
from awsglue.dynamicframe import DynamicFrame
from pyspark.sql.functions import col, when, array, lit, array_join

args = getResolvedOptions(sys.argv, ['JOB_NAME'])
sc = SparkContext()
glueContext = GlueContext(sc)
spark = glueContext.spark_session
job = Job(glueContext)
job.init(args['JOB_NAME'], args)

# Source: trips table
source_trips_node1795937847439 = glueContext.create_dynamic_frame.from_catalog(
    database="pedalcity",
    table_name="trips",
    transformation_ctx="source_trips_node1795937847439"
)

# Source: stations table
station_keys_node1795943639551 = glueContext.create_dynamic_frame.from_catalog(
    database="pedalcity",
    table_name="stations",
    transformation_ctx="station_keys_node1795943639551"
)

# Flag invalid duration
flag_duration_DF = source_trips_node1795937847439.toDF()
flag_duration_DF = flag_duration_DF.withColumn(
    "is_invalid_duration",
    when(col("duration_min").isNull() | (col("duration_min") <= 0), True).otherwise(False)
)

# Apply data quality rules
trips_DF = flag_duration_DF.withColumn(
    "DataQualityRulesFail",
    array(
        when(col("trip_id").isNull(), lit("trip_id is null")).otherwise(lit(None)),
        when(col("duration_min") <= 0, lit("duration_min <= 0")).otherwise(lit(None)),
        when(col("station_id").isNull(), lit("station_id is null")).otherwise(lit(None))
    )
).withColumn(
    "DataQualityEvaluationResult",
    when(
        col("trip_id").isNotNull() &
        (col("duration_min") > 0) &
        col("station_id").isNotNull(),
        lit("Passed")
    ).otherwise(lit("Failed"))
)

# Split into passed and failed rows
passed_DF = trips_DF.filter(col("DataQualityEvaluationResult") == "Passed")
failed_DF = trips_DF.filter(col("DataQualityEvaluationResult") != "Passed")

# Add failed_rules column to failed rows
failed_DF = failed_DF.withColumn(
    "failed_rules",
    array_join(col("DataQualityRulesFail"), "; ")
)

# Drop DataQuality columns from passed rows
passed_DF = passed_DF.drop(
    "DataQualityEvaluationResult",
    "DataQualityRulesFail",
    "is_invalid_duration"
)

# Convert stations to DF for join
station_keys_DF = station_keys_node1795943639551.toDF()

# known_stations - trips with matching station
known_stations_DF = passed_DF.join(
    station_keys_DF,
    passed_DF["station_id"] == station_keys_DF["station_id"],  # ✅
    "leftsemi"
)

# orphan_stations - trips with no matching station
orphan_stations_DF = passed_DF.join(
    station_keys_DF,
    passed_DF["station_id"] == station_keys_DF["station_id"],  # ✅
    "leftanti"
)

# Convert back to DynamicFrames for writing
known_stations_DyF = DynamicFrame.fromDF(
    known_stations_DF, glueContext, "known_stations"
)
orphan_stations_DyF = DynamicFrame.fromDF(
    orphan_stations_DF, glueContext, "orphan_stations"
)
failed_DyF = DynamicFrame.fromDF(
    failed_DF, glueContext, "failed_quality"
)

# Write clean trips
glueContext.write_dynamic_frame.from_options(
    frame=known_stations_DyF,
    connection_type="s3",
    format="glueparquet",
    connection_options={
        "path": "s3://pedalcity-dataops-jhu-ale-11142026/cleaned/trips/",
        "partitionKeys": []
    },
    transformation_ctx="write_clean_trips"
)

# Write orphan trips
glueContext.write_dynamic_frame.from_options(
    frame=orphan_stations_DyF,
    connection_type="s3",
    format="glueparquet",
    connection_options={
        "path": "s3://pedalcity-dataops-jhu-ale-11142026/quarantine/orphan_stations/",
        "partitionKeys": []
    },
    transformation_ctx="write_orphan_trips"
)

# Write failed quality trips
glueContext.write_dynamic_frame.from_options(
    frame=failed_DyF,
    connection_type="s3",
    format="glueparquet",
    connection_options={
        "path": "s3://pedalcity-dataops-jhu-ale-11142026/quarantine/failed_quality/",
        "partitionKeys": []
    },
    transformation_ctx="write_failed_trips"
)

job.commit()
