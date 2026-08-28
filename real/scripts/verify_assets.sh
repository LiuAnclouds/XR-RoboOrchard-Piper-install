#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
deploy_dir=$(cd "${script_dir}/.." && pwd)
source "${deploy_dir}/versions.env"

sha256_check() {
    local expected=$1
    local path=$2
    [[ -f "${path}" ]] || { echo "Missing artifact: ${path}" >&2; exit 1; }
    local actual
    actual=$(sha256sum "${path}" | awk '{print tolower($1)}')
    [[ "${actual}" == "${expected}" ]] || {
        echo "SHA256 mismatch for ${path}" >&2
        echo "expected=${expected}" >&2
        echo "actual=${actual}" >&2
        exit 1
    }
    echo "SHA256 OK: ${path} (${actual})"
}

sha256_check "${URDF_SHA256}" "${deploy_dir}/${URDF_RELATIVE_PATH}"
sha256_check "${PYBIND_PATCH_SHA256}" "${deploy_dir}/${PYBIND_PATCH_RELATIVE_PATH}"

urdf="${deploy_dir}/${URDF_RELATIVE_PATH}"
for link in base_link link1 link2 link3 link4 link5 link6; do
    grep -Eq "name=\"${link}\"" "${urdf}" || {
        echo "URDF is missing link ${link}" >&2
        exit 1
    }
done
for joint in joint1 joint2 joint3 joint4 joint5 joint6; do
    grep -Eq "name=\"${joint}\"" "${urdf}" || {
        echo "URDF is missing joint ${joint}" >&2
        exit 1
    }
done
if grep -Eq 'gripper_base' "${urdf}"; then
    echo "URDF unexpectedly contains gripper_base" >&2
    exit 1
fi

echo "URDF structure OK: ee_link=link6, joints=joint1..joint6"
