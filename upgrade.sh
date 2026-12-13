#!/usr/bin/env bash

set -Eeuo pipefail

readonly ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
export ROOT_DIR

readonly MAX_PARALLEL_JOBS=2

readonly UPGRADE_SCRIPTS=(
    "development/upgrade.sh"
    "reading/upgrade.sh"
    "internet/browser/upgrade.sh"
    "multimedia/upgrade.sh"
    "security/upgrade.sh"
    "productivity/upgrade.sh"
    "utilities/upgrade.sh"
)

declare -A JOBS=()

LOG_DIR=$(mktemp -d "${TMPDIR:-/tmp}/upgrade.XXXXXX")
trap 'rm -rf -- "$LOG_DIR"' EXIT

validate_upgrade_scripts() {
    local script

    for script in "${UPGRADE_SCRIPTS[@]}"; do
        [[ -f "$ROOT_DIR/$script" ]] || {
            echo "ERROR: Upgrade script not found: $script" >&2
            return 1
        }
    done
}

wait_for_job() {
    local pid="" status=0 script log_file

    if wait -n -p pid "${!JOBS[@]}"; then
        status=0
    else
        status=$?
    fi

    if [[ -z "${pid:-}" || -z "${JOBS[$pid]+present}" ]]; then
        echo "ERROR: Could not identify completed upgrade job" >&2
        return 1
    fi

    script="${JOBS[$pid]}"
    unset 'JOBS[$pid]'

    log_file="$LOG_DIR/${script//\//_}.log"

    if ((status != 0)); then
        echo "ERROR: $script failed (exit $status)" >&2
        cat -- "$log_file" >&2
        return 1
    fi

    echo "SUCCESS: $script completed"
}

run_parallel_upgrades() {
    local script pid failed=0

    validate_upgrade_scripts || return 1

    for script in "${UPGRADE_SCRIPTS[@]}"; do
        echo "Starting: $script"

        bash "$ROOT_DIR/$script" 2>&1 |
           tee "$LOG_DIR/${script//\//_}.log" &

        pid=$!
        JOBS["$pid"]="$script"

        if ((${#JOBS[@]} >= MAX_PARALLEL_JOBS)); then
            wait_for_job || failed=1
        fi
    done

    while ((${#JOBS[@]})); do
        wait_for_job || failed=1
    done

    ((failed == 0)) || {
        echo "ERROR: One or more upgrades failed" >&2
        return 1
    }
}

main() {

    if ((BASH_VERSINFO[0] < 5 ||
         (BASH_VERSINFO[0] == 5 && BASH_VERSINFO[1] < 1))); then
        echo "ERROR: Bash 5.1 or newer is required" >&2
        return 1
    fi

    run_parallel_upgrades || return 1

    echo "SUCCESS: All upgrades completed successfully"
}

main "$@"
