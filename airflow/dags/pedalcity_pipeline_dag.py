"""Orchestrate the PedalCity Glue ETL and Athena validation pipeline.

Configure the ``pedalcity_bucket`` Airflow Variable and an AWS connection with
permissions to access S3, Glue, and Athena before enabling this DAG.
"""

from datetime import datetime, timedelta

from airflow import DAG
from airflow.providers.amazon.aws.operators.athena import AthenaOperator
from airflow.providers.amazon.aws.operators.glue import GlueJobOperator
from airflow.providers.amazon.aws.operators.glue_crawler import GlueCrawlerOperator
from airflow.providers.amazon.aws.sensors.s3 import S3KeySensor

AWS_CONN_ID = "aws_default"
AWS_REGION = "us-east-1"
GLUE_DATABASE = "pedalcity"
GLUE_WORKGROUP = "pedalcity-workgroup"

DEFAULT_ARGS = {
    "owner": "pedalcity",
    "retries": 2,
    "retry_delay": timedelta(minutes=5),
}

with DAG(
    dag_id="pedalcity_data_pipeline",
    default_args=DEFAULT_ARGS,
    description="Catalog raw CSV files, run PedalCity Glue ETL, and validate outputs.",
    schedule="@daily",
    start_date=datetime(2026, 1, 1),
    catchup=False,
    max_active_runs=1,
    tags=["pedalcity", "glue", "athena"],
) as dag:
    wait_for_trips = S3KeySensor(
        task_id="wait_for_raw_trips",
        bucket_name="{{ var.value.pedalcity_bucket }}",
        bucket_key="raw/trips/*.csv",
        wildcard_match=True,
        aws_conn_id=AWS_CONN_ID,
        region_name=AWS_REGION,
        timeout=3600,
        poke_interval=60,
        mode="reschedule",
    )

    wait_for_stations = S3KeySensor(
        task_id="wait_for_raw_stations",
        bucket_name="{{ var.value.pedalcity_bucket }}",
        bucket_key="raw/stations/*.csv",
        wildcard_match=True,
        aws_conn_id=AWS_CONN_ID,
        region_name=AWS_REGION,
        timeout=3600,
        poke_interval=60,
        mode="reschedule",
    )

    crawl_raw_trips = GlueCrawlerOperator(
        task_id="crawl_raw_trips",
        config={"Name": "pedalcity-raw-trips-crawler"},
        aws_conn_id=AWS_CONN_ID,
        region_name=AWS_REGION,
    )

    crawl_raw_stations = GlueCrawlerOperator(
        task_id="crawl_raw_stations",
        config={"Name": "pedalcity-raw-stations-crawler"},
        aws_conn_id=AWS_CONN_ID,
        region_name=AWS_REGION,
    )

    run_glue_job = GlueJobOperator(
        task_id="run_data_quality_pipeline",
        job_name="pedalcity-data-quality-pipeline",
        aws_conn_id=AWS_CONN_ID,
        region_name=AWS_REGION,
        wait_for_completion=True,
    )

    crawl_clean_trips = GlueCrawlerOperator(
        task_id="crawl_clean_trips",
        config={"Name": "pedalcity-clean-trips-crawler"},
        aws_conn_id=AWS_CONN_ID,
        region_name=AWS_REGION,
    )

    crawl_failed_quality = GlueCrawlerOperator(
        task_id="crawl_failed_quality",
        config={"Name": "pedalcity-failed-quality-crawler"},
        aws_conn_id=AWS_CONN_ID,
        region_name=AWS_REGION,
    )

    crawl_orphan_stations = GlueCrawlerOperator(
        task_id="crawl_orphan_stations",
        config={"Name": "pedalcity-orphan-stations-crawler"},
        aws_conn_id=AWS_CONN_ID,
        region_name=AWS_REGION,
    )

    validate_clean_trips = AthenaOperator(
        task_id="validate_clean_trips",
        query="SELECT COUNT(*) AS total_clean FROM trips",
        database=GLUE_DATABASE,
        workgroup=GLUE_WORKGROUP,
        aws_conn_id=AWS_CONN_ID,
        sleep_time=30,
        max_tries=20,
    )

    validate_quarantine = AthenaOperator(
        task_id="validate_quarantine",
        query="""
            SELECT 'failed_quality' AS zone, COUNT(*) AS total
            FROM quarantine_failed_quality
            UNION ALL
            SELECT 'orphan_stations' AS zone, COUNT(*) AS total
            FROM quarantine_orphan_stations
        """,
        database=GLUE_DATABASE,
        workgroup=GLUE_WORKGROUP,
        aws_conn_id=AWS_CONN_ID,
        sleep_time=30,
        max_tries=20,
    )

    [wait_for_trips, wait_for_stations] >> [crawl_raw_trips, crawl_raw_stations]
    [crawl_raw_trips, crawl_raw_stations] >> run_glue_job
    run_glue_job >> [crawl_clean_trips, crawl_failed_quality, crawl_orphan_stations]
    [crawl_clean_trips, crawl_failed_quality, crawl_orphan_stations] >> [
        validate_clean_trips,
        validate_quarantine,
    ]
