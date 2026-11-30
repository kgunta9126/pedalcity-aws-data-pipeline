from airflow import DAG
from airflow.providers.amazon.aws.operators.glue import GlueJobOperator
from airflow.providers.amazon.aws.operators.glue_crawler import GlueCrawlerOperator
from airflow.providers.amazon.aws.operators.athena import AthenaOperator
from airflow.providers.amazon.aws.sensors.s3 import S3KeySensor
from datetime import datetime, timedelta

DEFAULT_ARGS = {
    "owner": "pedalcity",
    "retries": 2,
    "retry_delay": timedelta(minutes=5),
}

with DAG(
    dag_id="pedalcity_data_pipeline",
    default_args=DEFAULT_ARGS,
    description="PedalCity data quality ETL pipeline",
    schedule_interval=None,  # Manual trigger; no schedule needed.
    start_date=datetime(2026, 1, 1),
    catchup=False,
    tags=["pedalcity", "glue", "etl", "data-quality"],
) as dag:
    # Confirm the source CSV files exist in S3 before starting the job.
    check_trips_csv = S3KeySensor(
        task_id="check_trips_csv_exists",
        bucket_name="pedalcity-dataops-jhu-ale-11142026",
        bucket_key="raw/trips/*.csv",
        wildcard_match=True,
        aws_conn_id="aws_default",
        timeout=300,
        poke_interval=30,
    )

    check_stations_csv = S3KeySensor(
        task_id="check_stations_csv_exists",
        bucket_name="pedalcity-dataops-jhu-ale-11142026",
        bucket_key="raw/stations/*.csv",
        wildcard_match=True,
        aws_conn_id="aws_default",
        timeout=300,
        poke_interval=30,
    )

    # Run the Glue ETL job and wait for it to finish.
    run_glue_job = GlueJobOperator(
        task_id="run_pedalcity_glue_job",
        job_name="pedalcity-data-quality-pipeline",
        region_name="us-east-1",
        aws_conn_id="aws_default",
        wait_for_completion=True,
    )

    # Refresh the quarantine tables in parallel after the ETL job.
    run_failed_crawler = GlueCrawlerOperator(
        task_id="run_failed_quality_crawler",
        config={"Name": "pedalcity-failed-quality-crawler"},
        aws_conn_id="aws_default",
        wait_for_completion=True,
    )

    run_orphan_crawler = GlueCrawlerOperator(
        task_id="run_orphan_stations_crawler",
        config={"Name": "pedalcity-orphan-stations-crawler"},
        aws_conn_id="aws_default",
        wait_for_completion=True,
    )

    # Validate the resulting Glue Catalog tables with Athena.
    validate_output = AthenaOperator(
        task_id="validate_pipeline_output",
        query="""
            SELECT 'clean_trips' AS zone, COUNT(*) AS total
            FROM pedalcity.trips
            UNION ALL
            SELECT 'failed_quality' AS zone, COUNT(*) AS total
            FROM pedalcity.quarantine_failed_quality
            UNION ALL
            SELECT 'orphan_stations' AS zone, COUNT(*) AS total
            FROM pedalcity.quarantine_orphan_stations
        """,
        database="pedalcity",
        output_location="s3://pedalcity-dataops-jhu-ale-11142026/athena-results/",
        aws_conn_id="aws_default",
    )

    [check_trips_csv, check_stations_csv] >> run_glue_job
    run_glue_job >> [run_failed_crawler, run_orphan_crawler]
    [run_failed_crawler, run_orphan_crawler] >> validate_output
