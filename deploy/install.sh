#!/usr/bin/env bash
set -euo pipefail

deploy_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
project_dir=$(cd "${deploy_dir}/.." && pwd)

cd "${project_dir}"
bash "${deploy_dir}/build-image.sh"
docker compose -f "${deploy_dir}/compose.yaml" up -d
docker compose -f "${deploy_dir}/compose.yaml" exec vr-arm bash /workspace/deploy/install-env.sh

echo "Installation complete. Run: bash deploy/start.sh"
