#!/usr/bin/env bash
set -euo pipefail

deploy_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
cd "${deploy_dir}"

docker build \
    --network host \
    --build-arg "HOST_UID=$(id -u)" \
    --build-arg "HOST_GID=$(id -g)" \
    --tag "${VR_ARM_REAL_IMAGE:-vr-arm-real:ubuntu22.04-ros-humble}" \
    --file Dockerfile \
    .
