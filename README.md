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

已有仓库更新到最新 `x86` 分支：

```bash
cd ~/VR-ARM
git switch x86
git pull --ff-only origin x86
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

### 3.2 配置机械臂侧和 CAN 口

先启动容器并查看 CAN 设备：

```bash
cd ~/VR-ARM
export VR_ARM_UID=$(id -u)
export VR_ARM_GID=$(id -g)
docker compose -f real/compose.yaml up -d
docker compose -f real/compose.yaml exec -T vr-arm-real \
  ip -brief link
```

默认配对如下：

| 机械臂侧 | ROS namespace | 默认 CAN | VR 手柄 |
| --- | --- | --- | --- |
| `left` | `/robot/left` | `can_left` | 左手柄 |
| `right` | `/robot/right` | `can_right` | 右手柄 |

如果接口已经是 `can_left` 和 `can_right`，分别配置为 1 Mbps：

```bash
docker compose -f real/compose.yaml exec -T vr-arm-real \
  ip link set can_left down
docker compose -f real/compose.yaml exec -T vr-arm-real \
  ip link set can_left type can bitrate 1000000
docker compose -f real/compose.yaml exec -T vr-arm-real \
  ip link set can_left up
docker compose -f real/compose.yaml exec -T vr-arm-real \
  ip link set can_right down
docker compose -f real/compose.yaml exec -T vr-arm-real \
  ip link set can_right type can bitrate 1000000
docker compose -f real/compose.yaml exec -T vr-arm-real \
  ip link set can_right up
```

如果系统显示为 `can0` 或 `can1`，不需要强制改名。将对应接口配置为 1 Mbps，并在启动时通过 `--can can0` 或 `--can can1` 显式配对。脚本不会根据 USB 枚举顺序猜测左右臂；默认接口不存在时会输出 `ERROR` 并要求你检查接口名、重新输入 `--can`。

检查最终状态：

```bash
docker compose -f real/compose.yaml exec -T vr-arm-real \
  ip -details link show can_right
```

输出应包含 `state UP`、`can state ERROR-ACTIVE` 和 `bitrate 1000000`。

### 3.3 使用 tmux 启动真机链路

控制右臂：

```bash
cd ~/VR-ARM
export ARM_SIDE=right
export CAN_PORT=can_right
docker compose -f real/compose.yaml exec -T vr-arm-real \
  bash /workspace/deploy/scripts/tmux_start.sh \
  --side "${ARM_SIDE}" \
  --can "${CAN_PORT}"
```

控制左臂：

```bash
cd ~/VR-ARM
export ARM_SIDE=left
export CAN_PORT=can_left
docker compose -f real/compose.yaml exec -T vr-arm-real \
  bash /workspace/deploy/scripts/tmux_start.sh \
  --side "${ARM_SIDE}" \
  --can "${CAN_PORT}"
```

启动命令创建四个 tmux 窗口：

| 窗口 | 进程 |
| --- | --- |
| `service` | Xvfb 和 RoboticsServiceProcess |
| `arm` | 所选侧的 `single_ctrl` 和 CAN 接口 |
| `bridge` | `pico_bridge` |
| `teleop` | `piper_pico_vr_teleop`，URDF 末端为 `link6` |

进入 tmux：

```bash
docker compose -f real/compose.yaml exec -it vr-arm-real \
  tmux attach -t "vr-arm-${ARM_SIDE}"
```

使用 `Ctrl-b` 后按 `0`、`1`、`2`、`3` 切换窗口。tmux 启动脚本不会自动使能机械臂，并会将未选择侧的控制话题重映射到 `/disabled/robot/<side>/joint_cmd`。

### 3.4 使能所选机械臂

机械臂固定、工作空间无人并且急停可立即触达后执行：

```bash
docker compose -f real/compose.yaml exec -T vr-arm-real bash -lc \
  "source /workspace/build/real-env.sh && \
  ros2 service call /robot/${ARM_SIDE}/enable_ctrl \
  std_srvs/srv/Trigger '{}'"
```

当前固定源码使用所选侧的 Grip 长按进入 Teleop，松开 Grip 停止输出。左手柄 X 和右手柄 A 长按对应 reset；tmux 流程默认不绑定 reset service，因此不会自动回零。

## 4. 停止

先松开 Grip，再停止所选侧的 tmux 会话：

```bash
cd ~/VR-ARM
docker compose -f real/compose.yaml exec -T vr-arm-real \
  bash /workspace/deploy/scripts/tmux_stop.sh \
  --side "${ARM_SIDE}"
docker compose -f real/compose.yaml down
```

停止仿真容器：

```bash
cd ~/VR-ARM
docker compose -f deploy/compose.yaml down
```
