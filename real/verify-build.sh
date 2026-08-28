#!/usr/bin/env bash
set -euo pipefail

set +u
source /workspace/build/real-env.sh
set -u

python - <<'PY'
import piper_sdk
import ikpy
import pydantic
import xrobotoolkit_sdk
print("Python SDK imports: OK")
print("get_latest_message:", hasattr(xrobotoolkit_sdk, "get_latest_message"))
if not hasattr(xrobotoolkit_sdk, "get_latest_message"):
    raise SystemExit("patched xrobotoolkit_sdk is missing get_latest_message")
PY

command -v tmux >/dev/null
bash -n /workspace/deploy/scripts/tmux_start.sh
bash -n /workspace/deploy/scripts/tmux_stop.sh

for package in robo_orchard_pico_msg_ros2 robo_orchard_piper_msg_ros2 robo_orchard_teleop_msg_ros2 robo_orchard_piper_ros2 robo_orchard_teleop_ros2; do
    ros2 pkg prefix "${package}" >/dev/null || {
        echo "ROS package is unavailable: ${package}" >&2
        exit 1
    }
done

for entrypoint in \
    /workspace/build/ros2/install/lib/robo_orchard_piper_ros2/single_ctrl \
    /workspace/build/ros2/install/lib/robo_orchard_teleop_ros2/pico_bridge \
    /workspace/build/ros2/install/lib/robo_orchard_teleop_ros2/piper_pico_vr_teleop; do
    test -x "${entrypoint}"
    head -n 1 "${entrypoint}" | grep -q '^#!/workspace/venv/bin/python'
done

test -f "${PIPER_URDF_PATH}"
echo "ROS 2 real-arm build verification: OK"
