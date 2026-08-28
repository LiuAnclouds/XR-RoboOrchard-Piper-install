#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
deploy_dir=$(cd "${script_dir}/.." && pwd)
source "${deploy_dir}/versions.env"
sources_dir=${SOURCES_DIR:-${deploy_dir}/sources}

robo="${sources_dir}/robo_orchard"
[[ -d "${robo}/.git" ]] || { echo "Missing RoboOrchard git checkout: ${robo}" >&2; exit 1; }
actual_commit=$(git -C "${robo}" rev-parse HEAD)
[[ "${actual_commit}" == "${ROBO_ORCHARD_COMMIT}" ]] || {
    echo "RoboOrchard commit mismatch: expected ${ROBO_ORCHARD_COMMIT}, got ${actual_commit}" >&2
    exit 1
}
[[ -z "$(git -C "${robo}" status --porcelain)" ]] || {
    echo "RoboOrchard checkout is dirty: ${robo}" >&2
    exit 1
}

pico="${robo}/ros2_package/robo_orchard_teleop_ros2/robo_orchard_teleop_ros2/robot/piper/pico_vr.py"
pico_launch="${robo}/ros2_package/robo_orchard_teleop_ros2/launch/piper_pico_dagger_compat.launch.py"
single="${robo}/ros2_package/robo_orchard_piper_ros2/robo_orchard_piper_ros2/single.py"
for path in "${pico}" "${pico_launch}" "${single}"; do
    [[ -f "${path}" ]] || { echo "Missing upstream file: ${path}" >&2; exit 1; }
done
grep -q '"ee_link_name"' "${pico}" || { echo "ee_link_name parameter is absent" >&2; exit 1; }
grep -q 'PoseStamped' "${pico}" || { echo "PoseStamped subscriber is absent" >&2; exit 1; }
grep -q 'PoseStamped,.*"ee_pose"' "${single}" || {
    echo "single_ctrl does not publish PoseStamped ee_pose" >&2
    exit 1
}
grep -q '"ee_link_name": "link6"' "${pico_launch}" || {
    echo "piper_pico_dagger_compat does not select link6" >&2
    exit 1
}
if grep -q 'joint_cmd.*master/joint' "${pico_launch}"; then
    echo "Single-arm launch unexpectedly remaps joint_cmd to a master topic" >&2
    exit 1
fi

bash "${script_dir}/verify_assets.sh"
echo "Pinned source and teleop contract OK: ${ROBO_ORCHARD_COMMIT}"
