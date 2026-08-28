#!/usr/bin/env bash
set -euo pipefail

deploy_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
project_dir=$(cd "${deploy_dir}/.." && pwd)
image_name=${VR_ARM_IMAGE:-vr-arm-x86:ubuntu22.04}

build_args=(
  --network host
  --build-arg "HOST_UID=$(id -u)"
  --build-arg "HOST_GID=$(id -g)"
  --file "${deploy_dir}/Dockerfile"
  --tag "${image_name}"
)

if [[ -n "${VR_ARM_BUILD_PROXY:-}" ]]; then
  build_args+=(
    --build-arg "http_proxy=${VR_ARM_BUILD_PROXY}"
    --build-arg "https_proxy=${VR_ARM_BUILD_PROXY}"
  )
fi

docker build "${build_args[@]}" "${project_dir}/downloads"
