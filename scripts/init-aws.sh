#!/bin/bash
# This script runs inside the LocalStack container, so it cannot source
# the common scripts from the host. Logging functions are defined inline.

set -euo pipefail

# Environment variables from docker-compose (sourced from .env)
readonly S3_SOURCE_BUCKET_NAME="${S3_SOURCE_BUCKET:?S3_SOURCE_BUCKET not set}"
readonly S3_TARGET_BUCKET_NAME="${S3_TARGET_BUCKET:?S3_TARGET_BUCKET not set}"

log_info() {
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] INFO: $*" >&2
}

create_s3_bucket() {
    local bucket_name="$1"
    log_info "Creating S3 bucket: ${bucket_name}"
    awslocal s3 mb "s3://${bucket_name}"
    log_info "S3 bucket ${bucket_name} created"
}

main() {
    log_info "Initializing AWS resources..."
    create_s3_bucket "${S3_SOURCE_BUCKET_NAME}"
    create_s3_bucket "${S3_TARGET_BUCKET_NAME}"
    log_info "AWS resources initialization completed."
}

main "$@"
