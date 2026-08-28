#!/usr/bin/env bash
set -euo pipefail

source /workspace/venv/bin/activate

python - <<'PY'
import xrobotoolkit_sdk
import xrobotoolkit_teleop
import meshcat
import placo

print("Python imports: OK")
PY

echo "Processes:"
for process_pattern in 'RoboticsServiceProcess' 'teleop_x7s_placo.py' 'Xvfb :99'; do
  if ! pgrep -af "${process_pattern}"; then
    echo "Required process is not running: ${process_pattern}"
    exit 1
  fi
done

echo "Relevant listening sockets:"
ss -lntup | awk '$5 ~ /:(7000|7001|7002|7003|7004|8000|63901|9090)$/ {print}'

if ! ss -lntp | awk '$4 ~ /:63901$/ {found=1} END {exit !found}'; then
  echo "XR PC Service is not listening on TCP port 63901"
  exit 1
fi

meshcat_port=$(
  sed -nE 's#.*http://127\.0\.0\.1:([0-9]+)/static/.*#\1#p' \
    /workspace/logs/x7s-placo.log | tail -n 1
)
if [[ -z "${meshcat_port}" ]]; then
  echo "Could not determine the MeshCat port from x7s-placo.log"
  exit 1
fi

meshcat_local_url="http://127.0.0.1:${meshcat_port}/static/"
if ! curl --fail --silent --show-error --max-time 5 "${meshcat_local_url}" >/dev/null; then
  echo "MeshCat page not available at ${meshcat_local_url}"
  exit 1
fi

public_ip=${VR_ARM_PUBLIC_IP:-127.0.0.1}
echo "XR PC Service port: OK (tcp/63901)"
echo "MeshCat page: OK (http://${public_ip}:${meshcat_port}/static/)"
