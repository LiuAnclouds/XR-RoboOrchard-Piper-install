#!/usr/bin/env bash
set -euo pipefail

service_dir=/opt/apps/roboticsservice
log_dir=/workspace/logs
runtime_dir=${XDG_RUNTIME_DIR:-/tmp/vr-arm-runtime}

mkdir -p "${log_dir}" "${runtime_dir}"
chmod 700 "${runtime_dir}"

missing=$(ldd "${service_dir}/RoboticsServiceProcess" | awk '/not found/ {print}')
if [[ -n "${missing}" ]]; then
  printf '%s\n' "${missing}"
  exit 1
fi

if ! pgrep -f "${service_dir}/RoboticsServiceProcess" >/dev/null; then
  if ! pgrep -f "Xvfb :99" >/dev/null; then
    nohup Xvfb :99 -screen 0 1280x720x24 >"${log_dir}/xvfb.log" 2>&1 &
    sleep 1
  fi

  cd "${service_dir}"
  nohup ./RoboticsServiceProcess >"${log_dir}/robotics-service.log" 2>&1 &
  echo $! >"${log_dir}/robotics-service.pid"
fi

sleep 5
pid=$(cat "${log_dir}/robotics-service.pid" 2>/dev/null || true)
if [[ -z "${pid}" ]] || ! kill -0 "${pid}" 2>/dev/null; then
  tail -n 80 "${log_dir}/robotics-service.log" || true
  exit 1
fi

echo "RoboticsServiceProcess running with PID ${pid}"
