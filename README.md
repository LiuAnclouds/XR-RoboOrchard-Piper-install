# XR RoboOrchard Piper Install - x86

本分支用于在 x86_64 Ubuntu 主机上部署 XRoboToolkit、RoboOrchard、X7S 仿真和 Piper 单臂真机控制。运行环境使用 Ubuntu 22.04 Docker 容器。

## 1. 主机准备

主机需要安装 Git、Docker Engine 和 Docker Compose Plugin：

```bash
uname -m
git --version
docker version
docker compose version
```

获取代码并创建运行目录：

```bash
git clone -b x86 https://github.com/LiuAnclouds/XR-RoboOrchard-Piper-install.git ~/VR-ARM
cd ~/VR-ARM
mkdir -p downloads src build logs venv
```

下载 x86 PC Service：

```bash
curl -L --fail \
  -o downloads/XRoboToolkit_PC_Service_1.0.0_ubuntu_22.04_amd64.deb \
  https://github.com/XR-Robotics/XRoboToolkit-PC-Service/releases/download/v1.0.0/XRoboToolkit_PC_Service_1.0.0_ubuntu_22.04_amd64.deb
```

## 2. X7S 仿真

### 2.1 准备源码

```bash
cd ~/VR-ARM
curl -L --fail \
  -o downloads/pybind-c64ccf6.tar.gz \
  https://github.com/XR-Robotics/XRoboToolkit-PC-Service-Pybind/archive/c64ccf6acd577a333e03b66fafe8efeeceb511b1.tar.gz
curl -L --fail \
  -o downloads/teleop-79e5cb8.tar.gz \
  https://github.com/XR-Robotics/XRoboToolkit-Teleop-Sample-Python/archive/79e5cb8a56e3455515ce1b476e993c764ec58739.tar.gz
mkdir -p src/XRoboToolkit-PC-Service-Pybind
mkdir -p src/XRoboToolkit-Teleop-Sample-Python
tar -xzf downloads/pybind-c64ccf6.tar.gz \
  -C src/XRoboToolkit-PC-Service-Pybind \
  --strip-components=1
tar -xzf downloads/teleop-79e5cb8.tar.gz \
  -C src/XRoboToolkit-Teleop-Sample-Python \
  --strip-components=1
```

### 2.2 安装环境

```bash
cd ~/VR-ARM
bash deploy/build-image.sh
docker compose -f deploy/compose.yaml up -d
docker compose -f deploy/compose.yaml exec -T vr-arm \
  bash /workspace/deploy/install-env.sh
```

### 2.3 启动仿真

设置头显可访问的服务 IP。`服务IP` 替换为实际地址：

```bash
cd ~/VR-ARM
export VR_ARM_PUBLIC_IP=服务IP
docker compose -f deploy/compose.yaml up -d
docker compose -f deploy/compose.yaml exec -it vr-arm bash
```

在容器终端 1 启动虚拟显示：

```bash
mkdir -p /workspace/logs /tmp/vr-arm-runtime
chmod 700 /tmp/vr-arm-runtime
Xvfb :99 -screen 0 1280x720x24 \
  > /workspace/logs/xvfb.log 2>&1 &
```

继续在容器终端 1 启动 PC Service：

```bash
cd /opt/apps/roboticsservice
./RoboticsServiceProcess
```

在主机终端 2 进入容器：

```bash
cd ~/VR-ARM
docker compose -f deploy/compose.yaml exec -it vr-arm bash
```

启动 X7S Placo 仿真：

```bash
source /workspace/venv/bin/activate
cd /workspace/build/teleop
python -u scripts/simulation/teleop_x7s_placo.py
```

终端会打印 MeshCat 端口。浏览器访问：

```text
http://服务IP:MeshCat端口/static/
```

## 3. Piper 单臂真机

真机目录使用固定版本的 RoboOrchard、Piper SDK、XR Pybind 和 Piper URDF。URDF 末端为 `link6`，活动关节为 `joint1` 至 `joint6`。

### 3.1 安装 ROS 2 和真机环境

```bash
cd ~/VR-ARM
mkdir -p real/sources real/build real/logs real/venv
bash real/scripts/prepare_sources.sh
bash real/scripts/verify_sources.sh
export VR_ARM_UID=$(id -u)
export VR_ARM_GID=$(id -g)
bash real/build-image.sh
docker compose -f real/compose.yaml up -d
docker compose -f real/compose.yaml exec -T vr-arm-real \
  bash /workspace/deploy/install-env.sh
docker compose -f real/compose.yaml exec -T vr-arm-real \
  bash /workspace/deploy/verify-build.sh
```

### 3.2 启动 PC Service

在主机终端 1 执行：

```bash
cd ~/VR-ARM
docker compose -f real/compose.yaml up -d
docker compose -f real/compose.yaml exec -it vr-arm-real bash
```

在容器内执行：

```bash
source /workspace/build/real-env.sh
mkdir -p /workspace/logs /tmp/vr-arm-real-runtime
chmod 700 /tmp/vr-arm-real-runtime
Xvfb :99 -screen 0 1280x720x24 \
  > /workspace/logs/xvfb.log 2>&1 &
cd /workspace/build/roboticsservice/opt/apps/roboticsservice
./RoboticsServiceProcess
```

### 3.3 启动右臂状态与控制节点

确认 CAN 接口名称和状态：

```bash
ip -details link show can_right
```

在主机终端 2 进入容器：

```bash
cd ~/VR-ARM
docker compose -f real/compose.yaml exec -it vr-arm-real bash
```

启动右臂节点。该命令不会自动使能机械臂：

```bash
source /workspace/build/real-env.sh
ros2 run robo_orchard_piper_ros2 single_ctrl --ros-args \
  -r __ns:=/robot/right \
  -p can_port:=can_right \
  -p auto_enable_arm_ctrl:=false \
  -p gripper_exist:=true \
  -p enable_mit_ctrl:=false
```

### 3.4 启动 VR 数据桥

在主机终端 3 进入容器：

```bash
cd ~/VR-ARM
docker compose -f real/compose.yaml exec -it vr-arm-real bash
```

启动 Pico 数据桥：

```bash
source /workspace/build/real-env.sh
ros2 run robo_orchard_teleop_ros2 pico_bridge --ros-args \
  -r __ns:=/pico_bridge
```

### 3.5 启动右臂 VR Teleop

在主机终端 4 进入容器：

```bash
cd ~/VR-ARM
docker compose -f real/compose.yaml exec -it vr-arm-real bash
```

启动 Teleop：

```bash
source /workspace/build/real-env.sh
ros2 run robo_orchard_teleop_ros2 piper_pico_vr_teleop --ros-args \
  -r __ns:=/pico_bridge \
  -p urdf_path:=/workspace/deploy/assets/urdf/piper_no_gripper_description.urdf \
  -p ee_link_name:=link6
```

### 3.6 使能右臂

机械臂固定、工作空间无人并且急停可立即触达后，在主机终端 5 执行：

```bash
cd ~/VR-ARM
docker compose -f real/compose.yaml exec -it vr-arm-real bash
```

```bash
source /workspace/build/real-env.sh
ros2 service call /robot/right/enable_ctrl \
  std_srvs/srv/Trigger "{}"
```

当前固定源码使用右 Grip 长按进入右臂 Teleop，松开 Grip 停止输出。右手柄 A 长按对应 reset；上述启动命令未配置 `right_reset_service`，因此不会执行自动回零。

## 4. 停止

先松开 Grip，再在 Teleop、VR bridge、右臂节点和 PC Service 所在终端依次按 `Ctrl-C`。最后在主机执行：

```bash
cd ~/VR-ARM
docker compose -f real/compose.yaml down
docker compose -f deploy/compose.yaml down
```
