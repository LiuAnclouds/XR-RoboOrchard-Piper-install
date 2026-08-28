# XR RoboOrchard Piper Install - x86

这条分支用于在 x86_64 Ubuntu 主机上运行 XRoboToolkit PC Service、Python SDK 和 X7S Placo 仿真。运行环境是 Ubuntu 22.04 amd64 Docker 容器，不依赖 ROS 2，也不发送真实 Piper 机械臂控制帧。

## 1. 准备主机

主机需要已经安装 Docker Engine 和 Docker Compose Plugin，并确认架构为 x86_64：

~~~bash
uname -m
docker version
docker compose version
~~~

获取代码并创建运行目录：

~~~bash
git clone -b x86 https://github.com/LiuAnclouds/XR-RoboOrchard-Piper-install.git ~/VR-ARM
cd ~/VR-ARM
mkdir -p downloads src build logs venv
~~~

## 2. 准备固定输入

下载固定版本的 PC Service、XR Pybind 和 Teleop 源码：

~~~bash
cd ~/VR-ARM
curl -L --fail -o downloads/XRoboToolkit_PC_Service_1.0.0_ubuntu_22.04_amd64.deb \
  https://github.com/XR-Robotics/XRoboToolkit-PC-Service/releases/download/v1.0.0/XRoboToolkit_PC_Service_1.0.0_ubuntu_22.04_amd64.deb
curl -L --fail -o downloads/pybind-c64ccf6.tar.gz \
  https://github.com/XR-Robotics/XRoboToolkit-PC-Service-Pybind/archive/c64ccf6acd577a333e03b66fafe8efeeceb511b1.tar.gz
curl -L --fail -o downloads/teleop-79e5cb8.tar.gz \
  https://github.com/XR-Robotics/XRoboToolkit-Teleop-Sample-Python/archive/79e5cb8a56e3455515ce1b476e993c764ec58739.tar.gz
~~~

解压到安装命令使用的目录：

~~~bash
mkdir -p src/XRoboToolkit-PC-Service-Pybind src/XRoboToolkit-Teleop-Sample-Python
tar -xzf downloads/pybind-c64ccf6.tar.gz -C src/XRoboToolkit-PC-Service-Pybind --strip-components=1
tar -xzf downloads/teleop-79e5cb8.tar.gz -C src/XRoboToolkit-Teleop-Sample-Python --strip-components=1
~~~

## 3. 安装环境

构建镜像、创建容器并安装 Python 依赖：

~~~bash
cd ~/VR-ARM
bash deploy/build-image.sh
docker compose -f deploy/compose.yaml up -d
docker compose -f deploy/compose.yaml exec -T vr-arm bash /workspace/deploy/install-env.sh
~~~

install-env.sh 会创建虚拟环境，编译安装 XR Pybind，并安装 Teleop、Placo、MeshCat 及 CPU 版 PyTorch。

## 4. 启动 PC Service

以下命令在目标主机执行。把 VR_ARM_PUBLIC_IP 改成目标主机可被头显访问的 IP：

~~~bash
cd ~/VR-ARM
export VR_ARM_PUBLIC_IP=10.112.140.208
docker compose -f deploy/compose.yaml up -d
docker compose -f deploy/compose.yaml exec -T vr-arm bash -lc '
mkdir -p /workspace/logs /tmp/vr-arm-runtime
chmod 700 /tmp/vr-arm-runtime
if ! pgrep -f "Xvfb :99" >/dev/null; then
  nohup Xvfb :99 -screen 0 1280x720x24 >/workspace/logs/xvfb.log 2>&1 &
fi
if ! pgrep -f "/opt/apps/roboticsservice/RoboticsServiceProcess" >/dev/null; then
  cd /opt/apps/roboticsservice
  nohup ./RoboticsServiceProcess >/workspace/logs/robotics-service.log 2>&1 &
fi
'
~~~

确认 PC Service 已监听：

~~~bash
ss -lntp | grep ':63901 '
~~~

## 5. 启动仿真

在另一个终端执行实际的 Python 启动命令：

~~~bash
cd ~/VR-ARM
docker compose -f deploy/compose.yaml exec -T vr-arm bash -lc \
  'source /workspace/venv/bin/activate && cd /workspace/build/teleop && python -u scripts/simulation/teleop_x7s_placo.py'
~~~

终端会打印 MeshCat 地址。浏览器使用目标主机 IP 访问，例如：

~~~text
http://10.112.140.208:7000/static/
~~~

如果端口被占用，使用终端实际打印的端口号。

## 6. 连接 Pico

在 XRoboToolkit Companion App 中填写目标主机 IP，打开 Head、Controller、Hand 和 Send，点击 Connect。连接成功后，在仿真中按住手柄 Grip，X7S 模型应随手柄运动。

真实 Piper 机械臂控制将在后续步骤中补充，当前目录不会启动 CAN 或电机控制。

## 7. 停止

停止仿真进程后关闭容器：

~~~bash
docker compose -f deploy/compose.yaml exec -T vr-arm pkill -f teleop_x7s_placo.py || true
docker compose -f deploy/compose.yaml down
~~~
