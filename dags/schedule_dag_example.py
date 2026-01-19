from datetime import datetime, timedelta

from airflow import DAG
from airflow.providers.standard.operators.python import PythonOperator


def schedule_dag_example():
    print("This is a placeholder for the schedule_dag_example DAG.")


with DAG(
    dag_id="schedule_dag_example",
    start_date=datetime(2026, 1, 15),
    schedule=timedelta(minutes=1),
) as dag:
    schedule_dag_example_task = PythonOperator(
        task_id="schedule_dag_example_task",
        python_callable=schedule_dag_example,
    )
