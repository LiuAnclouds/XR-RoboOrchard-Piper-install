#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'EOF'
Usage: tmux_start.sh --side left|right [--can CAN_INTERFACE]

Default mapping:
  left  -> can_left
  right -> can_right

If a default is not present, inspect `ip -brief link` and pass --can.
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
session="vr-arm-${side}"
unused_side=left
if [[ "${side}" == "left" ]]; then
    unused_side=right
fi

[[ -f /workspace/build/real-env.sh ]] || {
    echo "ERROR: real environment is missing; run real/install-env.sh first" >&2
    exit 1
}
[[ -f /workspace/deploy/assets/urdf/piper_no_gripper_description.urdf ]] || {
    echo "ERROR: pinned Piper URDF is missing" >&2
    exit 1
}
source /workspace/build/real-env.sh
command -v tmux >/dev/null || {
    echo "ERROR: tmux is not installed; rebuild the real image" >&2
    exit 1
}

if ! ip link show dev "${can_port}" >/dev/null 2>&1; then
    echo "ERROR: CAN interface not found: ${can_port}" >&2
    echo "Run: ip -brief link" >&2
    echo "Then retry with the actual interface, for example: --can can0" >&2
    exit 1
fi

can_details=$(ip -details link show dev "${can_port}")
if ! grep -q 'state UP' <<<"${can_details}"; then
    echo "ERROR: CAN interface is not UP: ${can_port}" >&2
    echo "Run: ip link set ${can_port} up" >&2
    exit 1
fi
if ! grep -q 'bitrate 1000000' <<<"${can_details}"; then
    echo "ERROR: CAN interface is not configured for 1 Mbps: ${can_port}" >&2
    echo "Configure it with: ip link set ${can_port} type can bitrate 1000000" >&2
    exit 1
fi

if tmux has-session -t "${session}" 2>/dev/null; then
    echo "tmux session already exists: ${session}"
    echo "Attach with: tmux attach -t ${session}"
    exit 0
fi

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

service_ready=false
for _ in {1..15}; do
    if ss -lnt | grep -Eq ':63901[[:space:]]' && \
       ss -lnt | grep -Eq ':60061[[:space:]]'; then
        service_ready=true
        break
    fi
    sleep 1
done
if [[ "${service_ready}" != true ]]; then
    echo "ERROR: PC Service did not open TCP ports 63901 and 60061" >&2
    echo "Check the service window: tmux attach -t ${session}" >&2
    exit 1
fi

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
echo "Mapping: ${side} VR controller -> /robot/${side} -> ${can_port}"
echo "PC Service: headset TCP 63901; local SDK TCP 60061"
echo "In XRoboToolkit Companion App, use a reachable host IPv4 address, enable Control/Send/Button, then Connect."
echo "The arm is not enabled automatically."
echo "Attach with: tmux attach -t ${session}"
