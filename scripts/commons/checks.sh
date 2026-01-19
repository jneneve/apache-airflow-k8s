#!/bin/bash

check_container_running() {
    local container_name="$1"
    if ! docker ps --format '{{.Names}}' 2>/dev/null | grep -q "^${container_name}$"; then
        log_error "Container '${container_name}' is not running"
        return 1
    fi
    return 0
}

check_kind_cluster() {
    local cluster_name="${1:-kind}"
    if ! kind get clusters 2>/dev/null | grep -q "^${cluster_name}$"; then
        log_error "Kind cluster '${cluster_name}' not found"
        return 1
    fi
    return 0
}

check_helm_repo() {
    local repo_name="$1"
    if ! helm repo list 2>/dev/null | grep -q "$repo_name"; then
        log_error "Helm repository '${repo_name}' not configured"
        return 1
    fi
    return 0
}

check_file_exists() {
    local file_path="$1"
    if [[ ! -f "$file_path" ]]; then
        log_error "File not found: $file_path"
        return 1
    fi
    return 0
}

check_deployment_prerequisites() {
    local kind_cluster="${1:-kind}"
    local helm_repo="${2:-apache-airflow}"
    local missing_prereqs=false

    if ! check_kind_cluster "$kind_cluster"; then
        missing_prereqs=true
    fi

    if ! check_helm_repo "$helm_repo"; then
        missing_prereqs=true
    fi

    if ! check_container_running "${LOCALSTACK_CONTAINER_NAME:-}"; then
        missing_prereqs=true
    fi

    if ! check_container_running "${POSTGRES_CONTAINER_NAME:-}"; then
        missing_prereqs=true
    fi

    if [[ "$missing_prereqs" == "true" ]]; then
        log_error "Prerequisites check failed. See README.md for setup instructions"
        return 1
    fi

    log_info "All prerequisites satisfied"
    return 0
}
