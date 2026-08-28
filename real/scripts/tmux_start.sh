#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'EOF'
Usage: tmux_start.sh --side left|right [--can CAN_INTERFACE]

Examples:
  tmux_start.sh --side right
  tmux_start.sh --side left --can can_left
EOF
}

side=""
can_port=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --side)
            side=${2:-}
            shift 2
            ;;
        --can)
            can_port=${2:-}
            shift 2
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "ERROR: unknown argument: $1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

if [[ "${side}" != "left" && "${side}" != "right" ]]; then
    echo "ERROR: --side must be left or right" >&2
    exit 2
fi
can_port=${can_port:-can_${side}}
session=vr-arm-${side}
unused_side=left
if [[ "${side}" == "left" ]]; then
    unused_side=right
fi

source /workspace/build/real-env.sh
command -v tmux >/dev/null || {
    echo "ERROR: tmux is not installed; rebuild the real image" >&2
    exit 1
}
if ! ip link show dev "${can_port}" >/dev/null 2>&1; then
    if [[ "${can_port}" == "can_${side}" ]]; then
        echo "ERROR: no CAN interface found for side ${side} (default: can_${side})." >&2
        echo "Check the interface name with: ip -brief link" >&2
        echo "Then rerun with the real interface, for example: --can can0" >&2
    else
        echo "ERROR: CAN interface does not exist: ${can_port}" >&2
    fi
    exit 1
fi
can_details=$(ip -details link show dev "${can_port}")
grep -q 'state UP' <<<"${can_details}" || {
    echo "ERROR: CAN interface is not UP: ${can_port}" >&2
    exit 1
}
grep -q 'bitrate 1000000' <<<"${can_details}" || {
    echo "ERROR: CAN interface is not configured for 1 Mbps: ${can_port}" >&2
    exit 1
}

if tmux has-session -t "${session}" 2>/dev/null; then
    echo "tmux session already exists: ${session}"
    echo "Attach with: tmux attach -t ${session}"
    exit 0
fi

for pattern in \
    '(^|/)RoboticsServiceProcess$' \
    '/robo_orchard_piper_ros2/single_ctrl' \
    '/robo_orchard_teleop_ros2/pico_bridge' \
    '/robo_orchard_teleop_ros2/piper_pico_vr_teleop'; do
    if pgrep -f "${pattern}" >/dev/null; then
        echo "ERROR: a VR-ARM process is already running: ${pattern}" >&2
        echo "Stop the existing process or tmux session first." >&2
        exit 1
    fi
done

mkdir -p /workspace/logs /tmp/vr-arm-real-runtime
chmod 700 /tmp/vr-arm-real-runtime

tmux new-session -d -s "${session}" -n service \
    "bash -lc 'source /workspace/build/real-env.sh; \
if ! pgrep -f \"Xvfb :99\" >/dev/null; then \
    Xvfb :99 -screen 0 1280x720x24 >/workspace/logs/xvfb.log 2>&1 & \
    echo \$! >/workspace/logs/xvfb.pid; \
    sleep 1; \
fi; \
cd /workspace/build/roboticsservice/opt/apps/roboticsservice; \
./RoboticsServiceProcess 2>&1 | tee -a /workspace/logs/robotics-service.log'"

tmux set-option -t "${session}" remain-on-exit on

tmux new-window -t "${session}" -n arm \
    "bash -lc 'source /workspace/build/real-env.sh; \
ros2 run robo_orchard_piper_ros2 single_ctrl --ros-args \
    -r __ns:=/robot/${side} \
    -p can_port:=${can_port} \
    -p auto_enable_arm_ctrl:=false \
    -p gripper_exist:=true \
    -p enable_mit_ctrl:=false \
    2>&1 | tee -a /workspace/logs/${side}-single-ctrl.log'"

tmux new-window -t "${session}" -n bridge \
    "bash -lc 'source /workspace/build/real-env.sh; \
ros2 run robo_orchard_teleop_ros2 pico_bridge --ros-args \
    -r __ns:=/pico_bridge \
    2>&1 | tee -a /workspace/logs/pico-bridge.log'"

tmux new-window -t "${session}" -n teleop \
    "bash -lc 'source /workspace/build/real-env.sh; \
ros2 run robo_orchard_teleop_ros2 piper_pico_vr_teleop --ros-args \
    -r __ns:=/pico_bridge \
    -r /robot/${unused_side}/joint_cmd:=/disabled/robot/${unused_side}/joint_cmd \
    -p urdf_path:=/workspace/deploy/assets/urdf/piper_no_gripper_description.urdf \
    -p ee_link_name:=link6 \
    2>&1 | tee -a /workspace/logs/${side}-piper-pico-vr-teleop.log'"

tmux select-window -t "${session}:teleop"
echo "Started tmux session: ${session}"
echo "Pairing: ${side} VR controller -> /robot/${side} -> ${can_port}"
echo "The arm is not enabled automatically."
echo "Attach with: tmux attach -t ${session}"
