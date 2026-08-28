#!/usr/bin/env bash
set -euo pipefail

deploy_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
project_dir=$(cd "${deploy_dir}/.." && pwd)

cd "${project_dir}"
docker compose -f "${deploy_dir}/compose.yaml" up -d
docker compose -f "${deploy_dir}/compose.yaml" exec vr-arm bash /workspace/deploy/start-service.sh
docker compose -f "${deploy_dir}/compose.yaml" exec vr-arm bash /workspace/deploy/start-sim.sh
docker compose -f "${deploy_dir}/compose.yaml" exec vr-arm bash /workspace/deploy/verify.sh
