#!/bin/bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

# Source common scripts
source "${SCRIPT_DIR}/commons/logging.sh"
source "${SCRIPT_DIR}/commons/checks.sh"

readonly VERSION_FILE="${PROJECT_ROOT}/VERSION"
readonly VALUES_FILE="${PROJECT_ROOT}/helm/values/values-local.yaml"
readonly DOCKER_IMAGE_NAME="jdacruz/airflow-dags"
readonly KIND_CLUSTER_NAME="kind"
readonly HELM_RELEASE_NAME="airflow-release-local"
readonly HELM_NAMESPACE="airflow-namespace-local"

get_current_version() {
    check_file_exists "$VERSION_FILE" || exit 1
    cat "$VERSION_FILE" | tr -d '[:space:]'
}

get_helm_version() {
    check_file_exists "$VALUES_FILE" || exit 1
    grep -E '^\s*tag:' "$VALUES_FILE" | sed 's/^\s*tag:\s*//' | tr -d '[:space:]'
}

docker_image_exists() {
    local version="$1"
    docker image inspect "${DOCKER_IMAGE_NAME}:$version" &>/dev/null
}

update_helm_values() {
    local version="$1"
    log_info "Updating Helm values file: $VALUES_FILE"
    sed -i "s/^\( *tag: *\).*/\1$version/" "$VALUES_FILE"
    log_info "Helm values updated to version: $version"
}

build_docker_image() {
    local version="$1"
    log_info "Building Docker image: ${DOCKER_IMAGE_NAME}:$version"
    docker build -t "${DOCKER_IMAGE_NAME}:$version" "${PROJECT_ROOT}"
    log_info "Docker image built successfully: ${DOCKER_IMAGE_NAME}:$version"
}

load_image_to_kind() {
    local version="$1"
    log_info "Loading Docker image into Kind cluster: ${KIND_CLUSTER_NAME}"
    kind load docker-image "${DOCKER_IMAGE_NAME}:$version" --name "${KIND_CLUSTER_NAME}"
    log_info "Docker image loaded into Kind cluster successfully"
}

install_helm_chart() {
    log_info "Installing/Upgrading Helm chart: ${HELM_RELEASE_NAME}"
    envsubst < "$VALUES_FILE" | helm upgrade --install "${HELM_RELEASE_NAME}" apache-airflow/airflow \
        --namespace "${HELM_NAMESPACE}" \
        --create-namespace \
        -f -
    log_info "Helm chart installed/upgraded successfully: ${HELM_RELEASE_NAME}"
}

main() {
    log_info "Starting local deployment process..."
    check_deployment_prerequisites "$KIND_CLUSTER_NAME" "apache-airflow" || exit 1
    local current_version
    local helm_version
    current_version="$(get_current_version)"
    helm_version="$(get_helm_version)"
    log_info "VERSION file: $current_version"
    log_info "Helm values tag: $helm_version"
    local needs_update=false
    if [[ "$current_version" != "$helm_version" ]]; then
        log_info "Version mismatch detected (VERSION: $current_version != Helm: $helm_version)"
        needs_update=true
    fi
    if ! docker_image_exists "$current_version"; then
        log_info "Docker image ${DOCKER_IMAGE_NAME}:$current_version not found locally"
        needs_update=true
    fi
    if [[ "$needs_update" == "true" ]]; then
        update_helm_values "$current_version"
        build_docker_image "$current_version"
        load_image_to_kind "$current_version"
    else
        log_info "Version $current_version already deployed and up-to-date"
        log_info "Skipping build and load steps"
    fi
    install_helm_chart
    log_info "Local deployment process completed successfully."
}

main "$@"
