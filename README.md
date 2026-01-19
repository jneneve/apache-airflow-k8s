# Apache Airflow on Kubernetes (Local Development)

This project provides scripts to deploy Apache Airflow on a local Kubernetes cluster using Kind (Kubernetes in Docker).

## Prerequisites

Before running the deployment scripts, ensure you have the following tools installed and configured:

### Required Tools

- **Docker**: Container runtime
- **kubectl**: Kubernetes command-line tool
- **kind**: Kubernetes in Docker
- **Helm**: Kubernetes package manager

### Setup Instructions

#### 1. Create Kind Cluster

Create a local Kubernetes cluster using Kind:

```bash
kind create cluster --image kindest/node:v1.30.13
```

Verify the cluster is running:

```bash
kind get clusters
kubectl config current-context  # Should show: kind-kind
```

#### 2. Add Apache Airflow Helm Repository

Add the official Apache Airflow Helm repository:

```bash
helm repo add apache-airflow https://airflow.apache.org
helm repo update
```

Verify the repository was added:

```bash
helm repo list
```

#### 3. Start LocalStack and PostgreSQL Containers

Load environment variables and start the containers using Docker Compose:

```bash
export $(grep -v '^#' .env.default | xargs)
docker compose up -d
```

Verify the containers are running:

```bash
docker ps --filter "name=${LOCALSTACK_CONTAINER_NAME}" --filter "name=${POSTGRES_CONTAINER_NAME}"
```

#### 4. Upload Sample Data to LocalStack S3

Upload a sample PDF file to the source bucket for testing:

```bash
aws --endpoint-url=http://localhost:4566 s3 cp data/dummy.pdf s3://${S3_SOURCE_BUCKET}/pdf/$(date +%Y)/$(date +%m)/$(date +%d)/
```

Verify the file was uploaded:

```bash
aws --endpoint-url=http://localhost:4566 s3 ls s3://${S3_SOURCE_BUCKET}/pdf/ --recursive
```

#### 5. Deploy Apache Airflow

Run the deployment script to start Apache Airflow and make it fully operational:

```bash
./scripts/deploy-local.sh
```

This script will:
- Verify all prerequisites are met
- Build the Docker image with the current version tag
- Load the image into the Kind cluster
- Install/upgrade the Airflow Helm chart

#### 6. Verify Pods Are Running

Confirm that all Airflow pods are running:

```bash
kubectl get pods -n airflow-namespace-local
```

Wait until all pods show `Running` status. This may take a few minutes on first deployment.

## Deployment Workflow

### 1. Bump Version (Optional)

To increment the application version, use the `bump-version.sh` script:

```bash
# Bump patch version (0.0.1 -> 0.0.2)
./scripts/bump-version.sh patch

# Bump minor version (0.0.2 -> 0.1.0)
./scripts/bump-version.sh minor

# Bump major version (0.1.0 -> 1.0.0)
./scripts/bump-version.sh major
```

The version is stored in the `VERSION` file and follows [Semantic Versioning](https://semver.org/).

### 2. Deploy to Local Cluster

Run the deployment script:

```bash
./scripts/deploy-local.sh
```

This script will:
- Check if the version has changed
- Update Helm values if needed
- Build Docker image with the current version tag
- Load the image into the Kind cluster
- Install/upgrade the Airflow Helm chart

### 3. Verify Deployment

Check the deployment status:

```bash
# Check pods
kubectl get pods -n airflow-namespace-local

# Check services
kubectl get svc -n airflow-namespace-local

# View Helm release
helm list -n airflow-namespace-local
```

## Configuration

- **VERSION**: Application version (SemVer format)
- **helm/values/values-local.yaml**: Helm chart values for local deployment
- **Dockerfile**: Docker image configuration

## Script Reference

- `scripts/bump-version.sh`: Increments the application version in the VERSION file
- `scripts/deploy-local.sh`: Deploys the application to the local Kind cluster
- `scripts/init-aws.sh`: Initializes AWS resources in LocalStack (runs inside container)

## Troubleshooting

### Cluster Not Found

If you see "Kind cluster 'kind' not found", create the cluster:

```bash
kind create cluster --name kind
```

### Helm Repository Not Found

If deployment fails with Helm repository errors, add the repository:

```bash
helm repo add apache-airflow https://airflow.apache.org
helm repo update
```

### Image Not Loading

If the Docker image fails to load into Kind, manually load it:

```bash
kind load docker-image jdacruz/airflow-dags:<version> --name kind
```

## Cleanup

To remove the deployment:

```bash
# Uninstall Helm release
helm uninstall airflow-release-local -n airflow-namespace-local

# Delete the Kind cluster
kind delete cluster --name kind
```
