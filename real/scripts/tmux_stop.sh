#!/usr/bin/env bash
set -euo pipefail

usage() {
    echo "Usage: tmux_stop.sh --side left|right"
}

side=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --side)
            side=${2:-}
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

session="vr-arm-${side}"
if tmux has-session -t "${session}" 2>/dev/null; then
    tmux kill-session -t "${session}"
fi

if [[ -f /workspace/logs/xvfb.pid ]]; then
    xvfb_pid=$(< /workspace/logs/xvfb.pid)
    if [[ "${xvfb_pid}" =~ ^[0-9]+$ ]]; then
        kill "${xvfb_pid}" 2>/dev/null || true
    fi
    rm -f /workspace/logs/xvfb.pid
fi

echo "Stopped tmux session: ${session}"
