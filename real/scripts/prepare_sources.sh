#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
deploy_dir=$(cd "${script_dir}/.." && pwd)
source "${deploy_dir}/versions.env"

sources_dir=${SOURCES_DIR:-${deploy_dir}/sources}
mkdir -p "${sources_dir}"

clone_at() {
    local name=$1
    local repo=$2
    local commit=$3
    local dest="${sources_dir}/${name}"

    if [[ -e "${dest}" ]]; then
        if [[ ! -d "${dest}/.git" ]]; then
            echo "Refusing to use non-git path: ${dest}" >&2
            exit 1
        fi
        if [[ -n "$(git -C "${dest}" status --porcelain)" ]]; then
            echo "Refusing to modify dirty checkout: ${dest}" >&2
            exit 1
        fi
        local current
        current=$(git -C "${dest}" rev-parse HEAD)
        if [[ "${current}" != "${commit}" ]]; then
            echo "Existing ${name} is ${current}, expected ${commit}." >&2
            echo "Remove or relocate that checkout, then rerun this script." >&2
            exit 1
        fi
        echo "${name}: ${current} (already prepared)"
        return
    fi

    git clone --no-tags --filter=blob:none "${repo}" "${dest}"
    git -C "${dest}" checkout --detach "${commit}"
    git -C "${dest}" status --short --branch
    echo "${name}: ${commit}"
}

clone_at robo_orchard "${ROBO_ORCHARD_REPO}" "${ROBO_ORCHARD_COMMIT}"
clone_at xr_pybind "${XR_PYBIND_REPO}" "${XR_PYBIND_COMMIT}"
clone_at piper_sdk "${PIPER_SDK_REPO}" "${PIPER_SDK_COMMIT}"

echo "Pinned source preparation complete: ${sources_dir}"
