#!/bin/bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

# Source common scripts
source "${SCRIPT_DIR}/commons/logging.sh"
source "${SCRIPT_DIR}/commons/checks.sh"

readonly VERSION_FILE="${PROJECT_ROOT}/VERSION"

get_version() {
    check_file_exists "$VERSION_FILE" || exit 1
    cat "$VERSION_FILE" | tr -d '[:space:]'
}

parse_version() {
    local version="$1"
    if [[ ! "$version" =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
        log_error "Invalid semantic version format: $version (expected: MAJOR.MINOR.PATCH)"
        exit 1
    fi
    echo "${BASH_REMATCH[1]} ${BASH_REMATCH[2]} ${BASH_REMATCH[3]}"
}

bump_version() {
    local bump_type="${1:-patch}"
    local current_version
    current_version="$(get_version)"
    read -r major minor patch <<< "$(parse_version "$current_version")"
    case "$bump_type" in
        major)
            major=$((major + 1))
            minor=0
            patch=0
            ;;
        minor)
            minor=$((minor + 1))
            patch=0
            ;;
        patch)
            patch=$((patch + 1))
            ;;
        *)
            log_error "Invalid bump type: $bump_type (expected: major, minor, or patch)"
            exit 1
            ;;
    esac
    local new_version="${major}.${minor}.${patch}"
    log_info "Bumping version: $current_version -> $new_version ($bump_type)"
    echo "$new_version" > "$VERSION_FILE"
    echo "$new_version"
}

main() {
   log_info "Starting bump version process..."
   local version_tag
   version_tag="$(bump_version "${1:-}")"
   log_info "Bump version process completed."
}

main "$@"
