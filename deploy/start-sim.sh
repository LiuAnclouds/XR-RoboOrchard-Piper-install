#!/usr/bin/env bash
set -euo pipefail

source /workspace/venv/bin/activate
cd /workspace/build/teleop

log_file=/workspace/logs/x7s-placo.log
pid_file=/workspace/logs/x7s-placo.pid

if [[ -f "${pid_file}" ]] && kill -0 "$(cat "${pid_file}")" 2>/dev/null; then
  echo "X7S Placo simulation is already running with PID $(cat "${pid_file}")"
  exit 0
fi

nohup python -u scripts/simulation/teleop_x7s_placo.py >"${log_file}" 2>&1 &
echo $! >"${pid_file}"

sleep 10
pid=$(cat "${pid_file}")
if ! kill -0 "${pid}" 2>/dev/null; then
  tail -n 120 "${log_file}" || true
  exit 1
fi

echo "X7S Placo simulation running with PID ${pid}"
tail -n 40 "${log_file}"
