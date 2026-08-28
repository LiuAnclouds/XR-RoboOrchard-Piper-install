# XR RoboOrchard Piper Install - x86

本分支面向 x86_64 Ubuntu 22.04 主机，提供两套运行方式：

- X7S Placo + VR 仿真；
- Piper 单臂真机 + VR 控制（ROS 2 Humble）。

上游 RoboOrchard、XR Pybind、Piper SDK 使用 `real/versions.env` 中的固定版本。仓库中的 URDF 固定为 `link6` 末端和 `joint1` 至 `joint6`，不依赖 GitHub master，也不修改上游三段源码。

## 1. 一次性准备

主机需要预先安装 Docker Engine、Docker Compose Plugin、Git 和 curl。确认架构：

```bash
uname -m
docker version
docker compose version
```

获取 x86 分支：

```bash
git clone -b x86 https://github.com/LiuAnclouds/XR-RoboOrchard-Piper-install.git ~/VR-ARM
cd ~/VR-ARM
mkdir -p downloads src build logs venv
```

下载 PC Service 和仿真源码：

```bash
cd ~/VR-ARM
curl -L --fail -o downloads/XRoboToolkit_PC_Service_1.0.0_ubuntu_22.04_amd64.deb \
  https://github.com/XR-Robotics/XRoboToolkit-PC-Service/releases/download/v1.0.0/XRoboToolkit_PC_Service_1.0.0_ubuntu_22.04_amd64.deb
```

```bash
cd ~/VR-ARM
curl -L --fail -o downloads/pybind-c64ccf6.tar.gz \
  https://github.com/XR-Robotics/XRoboToolkit-PC-Service-Pybind/archive/c64ccf6acd577a333e03b66fafe8efeeceb511b1.tar.gz
curl -L --fail -o downloads/teleop-79e5cb8.tar.gz \
  https://github.com/XR-Robotics/XRoboToolkit-Teleop-Sample-Python/archive/79e5cb8a56e3455515ce1b476e993c764ec58739.tar.gz
```

```bash
cd ~/VR-ARM
mkdir -p src/XRoboToolkit-PC-Service-Pybind
mkdir -p src/XRoboToolkit-Teleop-Sample-Python
tar -xzf downloads/pybind-c64ccf6.tar.gz \
  -C src/XRoboToolkit-PC-Service-Pybind --strip-components=1
tar -xzf downloads/teleop-79e5cb8.tar.gz \
  -C src/XRoboToolkit-Teleop-Sample-Python --strip-components=1
```

## 2. VR 仿真

### 安装

```bash
cd ~/VR-ARM
bash deploy/build-image.sh
docker compose -f deploy/compose.yaml up -d
docker compose -f deploy/compose.yaml exec -T vr-arm \
  bash /workspace/deploy/install-env.sh
```

### 启动

把 `服务IP` 替换为头显能够访问的主机 IPv4 地址，不要填写 Docker 网桥地址：

```bash
cd ~/VR-ARM
export VR_ARM_PUBLIC_IP=服务IP
docker compose -f deploy/compose.yaml up -d
```

终端 1：启动显示服务和 PC Service。

```bash
cd ~/VR-ARM
docker compose -f deploy/compose.yaml exec -it vr-arm bash
```

```bash
mkdir -p /workspace/logs /tmp/vr-arm-runtime
chmod 700 /tmp/vr-arm-runtime
Xvfb :99 -screen 0 1280x720x24 > /workspace/logs/xvfb.log 2>&1 &
cd /opt/apps/roboticsservice
./RoboticsServiceProcess
```

终端 2：启动 X7S 仿真。

```bash
cd ~/VR-ARM
docker compose -f deploy/compose.yaml exec -it vr-arm bash
```

```bash
source /workspace/venv/bin/activate
cd /workspace/build/teleop
python -u scripts/simulation/teleop_x7s_placo.py
```

浏览器打开程序输出的 MeshCat 地址：`http://服务IP:MeshCat端口/static/`。

### 连接头显

在 XRoboToolkit Companion App 中填写上面的 `服务IP`，打开 `Control`、`Send`、`Button`，然后点击 `Connect`。USB 连接和同一 Wi-Fi 连接都可以，头显与主机必须在同一可达网络。

PC Service 的端口含义：`63901` 是头显连接端口，`60061` 只供容器内 SDK 使用，头显端不要填写 `60061` 或 `127.0.0.1`。

查看主机可用地址：

```bash
docker compose -f deploy/compose.yaml exec -T vr-arm \
  ip -4 -brief addr
```

### 退出仿真

在仿真和 PC Service 所在终端分别按 `Ctrl-C`，然后关闭容器：

```bash
cd ~/VR-ARM
docker compose -f deploy/compose.yaml down
```

## 3. Piper 单臂真机

### 安装 ROS 2 和真机环境

以下命令会准备固定版本源码、构建 Ubuntu 22.04 + ROS 2 Humble 镜像并编译工作区：

```bash
cd ~/VR-ARM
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

`verify_sources.sh` 和 `verify-build.sh` 会检查固定提交、URDF SHA256、`link6` 末端、六个关节、PoseStamped 接口以及已构建的 ROS 2 节点。检查失败时先处理输出的 `ERROR`，不要直接替换上游源码。

### CAN 口和左右臂映射

先查看真机主机上的 CAN 接口：

```bash
cd ~/VR-ARM
docker compose -f real/compose.yaml exec -T vr-arm-real ip -brief link
```

默认配对如下：

| 机械臂 | ROS 命名空间 | 默认 CAN | VR 手柄 |
| --- | --- | --- | --- |
| 左臂 | `/robot/left` | `can_left` | 左手柄 |
| 右臂 | `/robot/right` | `can_right` | 右手柄 |

启动程序会检查接口存在、状态为 `UP` 且速率为 `1000000`。默认接口不存在时会输出 `ERROR`，不会猜测左右关系；根据 `ip -brief link` 的实际名称显式传入 `--can`。

如果 CAN 口还没有配置，请让具备网络设备权限的主机管理员配置对应接口（以下以 `can0` 为例）：

```bash
sudo ip link set can0 down
sudo ip link set can0 type can bitrate 1000000
sudo ip link set can0 up
```

### 连接头显

先在主机查看可被头显访问的 IPv4 地址：

```bash
docker compose -f real/compose.yaml exec -T vr-arm-real \
  ip -4 -brief addr
```

在 XRoboToolkit Companion App 中填写该地址，打开 `Control`、`Send`、`Button`，点击 `Connect`。真机 PC Service 同样使用 `63901` 接收头显连接，`60061` 仅供容器内 SDK 使用。

### tmux 启动右臂

确认机械臂已固定、工作空间无人且急停可立即触达。默认右臂使用 `can_right`：

```bash
cd ~/VR-ARM
docker compose -f real/compose.yaml exec -T vr-arm-real \
  bash /workspace/deploy/scripts/tmux_start.sh \
  --side right --can can_right
```

默认左臂使用 `can_left`：

```bash
docker compose -f real/compose.yaml exec -T vr-arm-real \
  bash /workspace/deploy/scripts/tmux_start.sh \
  --side left --can can_left
```

如果实际接口是 `can0`，例如右臂，显式指定：

```bash
docker compose -f real/compose.yaml exec -T vr-arm-real \
  bash /workspace/deploy/scripts/tmux_start.sh \
  --side right --can can0
```

脚本创建 `vr-arm-right` 或 `vr-arm-left` 会话，包含 PC Service、Piper 状态节点、VR 数据桥和 Teleop。进入会话查看输出：

```bash
docker compose -f real/compose.yaml exec -it vr-arm-real \
  tmux attach -t vr-arm-right
```

左臂会话名称相应改为 `vr-arm-left`。右手柄控制右臂，左手柄控制左臂；Grip 长按进入控制，松开停止。脚本不会自动使能机械臂。

### 使能机械臂

在真机容器中加载环境并使能所选侧。以下示例为右臂：

```bash
docker compose -f real/compose.yaml exec -it vr-arm-real bash
```

```bash
source /workspace/build/real-env.sh
ros2 service call /robot/right/enable_ctrl std_srvs/srv/Trigger '{}'
```

控制左臂时将服务名改为 `/robot/left/enable_ctrl`。使能后按住对应手柄 Grip 即可控制，松开 Grip 停止输出。

### 停止真机

先松开手柄 Grip，再停止对应 tmux 会话并关闭容器。以下示例为右臂：

```bash
cd ~/VR-ARM
docker compose -f real/compose.yaml exec -T vr-arm-real \
  bash /workspace/deploy/scripts/tmux_stop.sh --side right
docker compose -f real/compose.yaml down
```

停止左臂时将会话名改为 `vr-arm-left`。若启动时看到 `CAN interface not found`、`CAN interface is not UP` 或速率错误，先按错误提示检查接口名和 1 Mbps 配置，再重新执行启动命令。
