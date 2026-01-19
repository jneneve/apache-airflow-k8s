import os
from datetime import datetime
from typing import Any

import boto3
import fitz
import pandas as pd
from airflow import DAG
from airflow.models import Variable
from airflow.providers.standard.operators.python import PythonOperator
from botocore.exceptions import ClientError

S3_SOURCE_BUCKET_NAME = os.environ["S3_SOURCE_BUCKET"]
S3_TARGET_BUCKET_NAME = os.environ["S3_TARGET_BUCKET"]
S3_INPUT_PREFIX_TEMPLATE = "pdf/{year}/{month}/{day}/"
S3_OUTPUT_KEY_TEMPLATE = "parquet/{year}/{month}/{day}/{file_name}"
AIRFLOW_VARIABLE_YEAR = Variable.get("YEAR", default_var=str(datetime.now().year))
AIRFLOW_VARIABLE_MONTH = Variable.get(
    "MONTH", default_var=str(datetime.now().month).zfill(2)
)
AIRFLOW_VARIABLE_DAY = Variable.get("DAY", default_var=str(datetime.now().day).zfill(2))


def _get_s3_keys(s3_client: Any, bucket: str, prefix: str) -> list[str]:
    try:
        keys = []
        print("Retrieving S3 keys...")
        response = s3_client.list_objects_v2(Bucket=bucket, Prefix=prefix)
        for obj in response.get("Contents", []):
            keys.append(obj["Key"])
        print(f"Retrieved {len(keys)} keys from S3")
        return keys
    except ClientError as e:
        print(f"Error retrieving S3 keys: {e}")
        return []


def _get_s3_objects(s3_client: Any, bucket: str, keys: list[str]) -> list[bytes]:
    objects = []
    print("Retrieving S3 objects...")
    for key in keys:
        try:
            response = s3_client.get_object(Bucket=bucket, Key=key)
            objects.append({"Key": key, "Body": response["Body"].read()})
        except ClientError as e:
            print(f"Error retrieving S3 object {key}: {e}")
    print(f"Retrieved {len(objects)} objects from S3")
    return objects


def _extract_pdf_metrics(pdf_content: bytes) -> dict[str, Any]:
    try:
        doc = fitz.open(stream=pdf_content, filetype="pdf")
        page_count = doc.page_count
        word_count = sum(len(page.get_textpage().extractWORDS()) for page in doc)
        figure_count = sum(len(page.get_images(full=True)) for page in doc)
        return {
            "page_count": page_count,
            "word_count": word_count,
            "figure_count": figure_count,
        }
    except Exception as e:
        print(f"Error extracting PDF metrics: {e}")
        return {}


def _upload_s3_object(s3_client: Any, bucket: str, key: str, data: bytes) -> None:
    try:
        print("Uploading S3 object...")
        s3_client.put_object(Bucket=bucket, Key=key, Body=data)
        print(f"Successfully uploaded S3 object {key} to bucket {bucket}")
    except ClientError as e:
        print(f"Error uploading S3 object {key}: {e}")
        raise


def extract_metrics():
    print("Starting metrics extraction process...")
    s3_client = boto3.client("s3")
    s3_prefix = S3_INPUT_PREFIX_TEMPLATE.format(
        year=AIRFLOW_VARIABLE_YEAR,
        month=AIRFLOW_VARIABLE_MONTH,
        day=AIRFLOW_VARIABLE_DAY,
    )
    s3_keys = _get_s3_keys(s3_client, S3_SOURCE_BUCKET_NAME, s3_prefix)
    s3_objects = _get_s3_objects(s3_client, S3_SOURCE_BUCKET_NAME, s3_keys)
    metrics = []
    for obj in s3_objects:
        pdf_metrics = _extract_pdf_metrics(obj["Body"])
        metrics.append({"Key": obj["Key"], **pdf_metrics})
    df = pd.DataFrame(metrics)
    s3_key = S3_OUTPUT_KEY_TEMPLATE.format(
        year=AIRFLOW_VARIABLE_YEAR,
        month=AIRFLOW_VARIABLE_MONTH,
        day=AIRFLOW_VARIABLE_DAY,
        file_name="metrics.parquet",
    )
    parquet_buffer = df.to_parquet(index=False)
    _upload_s3_object(s3_client, S3_TARGET_BUCKET_NAME, s3_key, parquet_buffer)
    print("Metrics extraction process completed.")


with DAG(dag_id="extract_metrics_dag", start_date=None, schedule=None) as dag:
    extract_metrics_task = PythonOperator(
        task_id="extract_metrics",
        python_callable=extract_metrics,
    )
