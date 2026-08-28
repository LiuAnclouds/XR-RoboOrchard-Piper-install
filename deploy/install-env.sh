#!/usr/bin/env bash
set -euo pipefail

venv_dir=/workspace/venv
pybind_src=/workspace/src/XRoboToolkit-PC-Service-Pybind
pybind_build=/workspace/build/pybind
teleop_src=/workspace/src/XRoboToolkit-Teleop-Sample-Python
teleop_build=/workspace/build/teleop
service_dir=/opt/apps/roboticsservice

python3 -m venv "${venv_dir}"
source "${venv_dir}/bin/activate"

python -m pip install --upgrade pip setuptools wheel
python -m pip install pybind11

mkdir -p "${pybind_build}"
cp -a "${pybind_src}/." "${pybind_build}/"
mkdir -p "${pybind_build}/include" "${pybind_build}/lib"
cp "${service_dir}/SDK/include/PXREARobotSDK.h" "${pybind_build}/include/"
cp "${service_dir}/SDK/x64/libPXREARobotSDK.so" "${pybind_build}/lib/"

export CMAKE_PREFIX_PATH="$(python -m pybind11 --cmakedir)${CMAKE_PREFIX_PATH:+:${CMAKE_PREFIX_PATH}}"
python -m pip install --no-build-isolation "${pybind_build}"
mkdir -p "${teleop_build}"
cp -a "${teleop_src}/." "${teleop_build}/"
python -m pip install --editable "${teleop_build}" --no-deps
python -m pip install numpy scipy mujoco meshcat tyro placo
python -m pip install torch==2.8.0 --index-url https://download.pytorch.org/whl/cpu

python - <<'PY'
modules = [
    "xrobotoolkit_sdk",
    "xrobotoolkit_teleop",
    "mujoco",
    "meshcat",
    "tyro",
    "placo",
    "torch",
]
for name in modules:
    module = __import__(name)
    version = getattr(module, "__version__", "unknown")
    print(f"{name}: OK ({version})")
PY
