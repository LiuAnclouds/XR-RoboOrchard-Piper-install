#!/usr/bin/env bash
set -euo pipefail

# ROS setup reads AMENT_TRACE_SETUP_FILES before defining it when nounset is enabled.
set +u
source /opt/ros/humble/setup.bash
set -u

workspace=/workspace
deploy=/workspace/deploy
build=/workspace/build
venv_dir=/workspace/venv
service_root=${build}/roboticsservice
service_dir=${service_root}/opt/apps/roboticsservice
ros_source=/workspace/sources/robo_orchard/ros2_package
ros_src=${build}/robo_orchard_ros2
ros_build=${build}/ros2/build
ros_install=${build}/ros2/install
ros_log=${build}/ros2/log
pybind_src=/workspace/sources/xr_pybind
pybind_build=${build}/pybind
piper_src=/workspace/sources/piper_sdk

mkdir -p "${build}" "${service_root}" "${workspace}/logs"

service_deb=/workspace/downloads/XRoboToolkit_PC_Service_1.0.0_ubuntu_22.04_amd64.deb
if [[ ! -x "${service_dir}/RoboticsServiceProcess" ]]; then
    [[ -f "${service_deb}" ]] || {
        echo "Missing x86 PC Service package: ${service_deb}" >&2
        exit 1
    }
    dpkg-deb -x "${service_deb}" "${service_root}"
fi
[[ -f "${service_dir}/SDK/include/PXREARobotSDK.h" ]] || {
    echo "PC Service SDK header not found under ${service_dir}" >&2
    exit 1
}
[[ -f "${service_dir}/SDK/x64/libPXREARobotSDK.so" ]] || {
    echo "PC Service SDK library not found under ${service_dir}" >&2
    exit 1
}

python3 -m venv --system-site-packages "${venv_dir}"
source "${venv_dir}/bin/activate"
python -m pip install --upgrade pip setuptools wheel
python -m pip install numpy scipy sshkeyboard pybind11
python -m pip install torch==2.8.0 --index-url https://download.pytorch.org/whl/cpu
python -m pip install pytorch_kinematics
python -m pip install "python-can>=3.3.4" "pydantic<3" ikpy

[[ -f "${piper_src}/setup.py" ]] || {
    echo "Piper SDK source is missing: ${piper_src}" >&2
    exit 1
}
python -m pip install --no-deps --editable "${piper_src}"

rm -rf "${pybind_build}"
mkdir -p "${pybind_build}/include" "${pybind_build}/lib"
cp -a "${pybind_src}/." "${pybind_build}/"
cp "${deploy}/patches/pybind_patch.cpp" "${pybind_build}/bindings/py_bindings.cpp"
cp "${service_dir}/SDK/include/PXREARobotSDK.h" "${pybind_build}/include/"
cp "${service_dir}/SDK/x64/libPXREARobotSDK.so" "${pybind_build}/lib/"
export CMAKE_PREFIX_PATH="$(python -m pybind11 --cmakedir)${CMAKE_PREFIX_PATH:+:${CMAKE_PREFIX_PATH}}"
python -m pip install --no-build-isolation "${pybind_build}"

[[ -d "${ros_source}" ]] || {
    echo "RoboOrchard ROS source is missing: ${ros_source}" >&2
    exit 1
}
rm -rf "${ros_src}"
mkdir -p "${ros_src}"
cp -a "${ros_source}/." "${ros_src}/"

# Normalize upstream package metadata only in the writable build copy.
piper_manifest=${ros_src}/robo_orchard_piper_ros2/package.xml
sed -i 's#<name>robo_orchard_teleop_ros2</name>#<name>robo_orchard_piper_ros2</name>#' "${piper_manifest}"
sed -i '/<exec_depend>rclpy<\/exec_depend>/d' "${piper_manifest}"

teleop_manifest=${ros_src}/robo_orchard_teleop_ros2/package.xml
sed -i '/<exec_depend>robo_orchard_marvin_ros2<\/exec_depend>/d' "${teleop_manifest}"
sed -i '/<exec_depend>robo_orchard_wuji_glove_ros2<\/exec_depend>/d' "${teleop_manifest}"
sed -i '/<exec_depend>wujihand_bringup<\/exec_depend>/d' "${teleop_manifest}"

rm -rf "${ros_build}" "${ros_install}" "${ros_log}"
python -m colcon --log-base "${ros_log}" build \
    --base-paths "${ros_src}" \
    --build-base "${ros_build}" \
    --install-base "${ros_install}" \
    --merge-install \
    --symlink-install \
    --packages-up-to \
        robo_orchard_piper_ros2 \
        robo_orchard_teleop_ros2

cat > "${build}/real-env.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
set +u
source /opt/ros/humble/setup.bash
source /workspace/venv/bin/activate
source /workspace/build/ros2/install/setup.bash
set -u
export PIPER_URDF_PATH=/workspace/deploy/assets/urdf/piper_no_gripper_description.urdf
export LD_LIBRARY_PATH=/workspace/build/roboticsservice/opt/apps/roboticsservice:/workspace/build/roboticsservice/opt/apps/roboticsservice/lib:/workspace/build/roboticsservice/opt/apps/roboticsservice/SDK/x64:/workspace/build/pybind/lib${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}
EOF
chmod +x "${build}/real-env.sh"

echo "x86 real-arm environment build complete"
