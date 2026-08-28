# VR-ARM x86 无 ROS 仿真部署文档

本文将 `S100 S600 XR - RoboOrchard - Piper SOP` 和 `HoloBrain开发记录` 中的 XR 流程整理为一套适用于 x86_64 Ubuntu 主机的仿真部署方案。

这套方案保留原流程的逻辑链路：

~~~text
Pico/VR Companion App
        |
        v
XRoboToolkit PC Service -> xrobotoolkit SDK/Pybind -> X7S Placo Teleop -> MeshCat
~~~

当前版本**不依赖 ROS 2**，也**不会连接或控制 Piper 真实机械臂**。真实机械臂部署使用同一项目下的 `x86-real-deploy`，需要单独完成 CAN、Piper SDK 和控制输出验收。

## 1. 与原 SOP 的关系

原 SOP 主要面向 S100/S600 ARM 环境，并包含 Docker、ROS 2、Piper CAN 和双臂启动链路。x86 仿真只取其中与 XR 仿真有关的部分：

- 保留 PC Service、XR SDK、手柄数据和 Placo/MeshCat 仿真链路；
- 使用 Ubuntu 22.04 amd64 容器隔离 ARM 与 x86 的依赖差异；
- 不修改目标机宿主机 apt，也不要求 sudo；
- 不启动 ROS 2 节点，不加载 Piper 控制器，不发送 `JointCtrl` 或 `GripperCtrl`；
- Pico 自动发现不可用时，使用 Companion App 手动填写目标 IP。

原始参考文件：

~~~text
D:\repo\VR-ARM\S100 S600 XR - RoboOrchard - Piper SOP\S100 S600 XR - RoboOrchard - Piper SOP.md
D:\repo\VR-ARM\HoloBrain开发记录\HoloBrain开发记录.md
~~~

## 2. 目标环境和目录

已验证目标机：

| 项目 | 值 |
| --- | --- |
| 主机 | `kangjie.xu@10.112.140.208` |
| 系统 | Ubuntu 26.04 x86_64 |
| 权限 | 无 sudo；用户可使用 Docker |
| 容器镜像 | `vr-arm-x86:ubuntu22.04` |
| 容器名 | `vr-arm-x86` |
| 容器网络 | `network_mode: host` |
| PC Service | TCP `63901` |
| SDK 连接 | 本机 TCP `60061` |
| MeshCat | 从日志动态选择，常见为 `7000` |

目标机目录：

~~~text
/home/kangjie.xu/VR-ARM/
├── deploy/       # 本文所述脚本和 Compose 文件
├── downloads/    # 固定版本的 deb 和源码归档
├── src/          # 解出的 Pybind 和 Teleop 源码
├── build/        # 可写的构建副本
├── venv/         # 容器内 Python 虚拟环境
└── logs/         # PC Service、Xvfb 和仿真日志
~~~

本地脚本镜像：

~~~text
D:\repo\VR-ARM\x86-sim-deploy\
~~~

本地目录中的部署文件已从目标机 `/home/kangjie.xu/VR-ARM/deploy` 同步，并与远端脚本逐项校验一致。不要把 `deploy/` 移到项目根目录之外，否则 `compose.yaml` 中的相对挂载路径会失效。

## 3. 固定版本和输入文件

所有版本和归档校验值记录在 [`versions.env`](versions.env)：

| 组件 | 固定值 |
| --- | --- |
| 基础镜像 | `ubuntu:22.04` |
| XRoboToolkit Pybind | `c64ccf6acd577a333e03b66fafe8efeeceb511b1` |
| XRoboToolkit Teleop | `79e5cb8a56e3455515ce1b476e993c764ec58739` |
| PC Service 包 | `XRoboToolkit_PC_Service_1.0.0_ubuntu_22.04_amd64.deb` |
| PC Service 包 SHA256 | `61961067eb4b41f81ed7cae35f4690dbb0ddfefb329a12b24e0b90ebc46ada91` |

Docker 构建上下文是 `downloads/`，因此必须存在：

~~~text
/home/kangjie.xu/VR-ARM/downloads/XRoboToolkit_PC_Service_1.0.0_ubuntu_22.04_amd64.deb
~~~

源码解压后至少需要：

~~~text
/home/kangjie.xu/VR-ARM/src/XRoboToolkit-PC-Service-Pybind
/home/kangjie.xu/VR-ARM/src/XRoboToolkit-Teleop-Sample-Python
~~~

源码归档应按 `versions.env` 中的 commit 和 SHA256 固定；不要在运行时依赖 GitHub `master`。

## 4. 从 0 准备一台新机器

下面步骤适用于另一台全新的 x86_64 Ubuntu 主机。宿主机需要已经安装 Docker 和 Docker Compose；如果 Docker 尚未安装，需要管理员先完成系统级安装。后续仿真安装不需要 sudo。

先确认架构和 Docker：

~~~bash
uname -m
docker version
docker compose version
~~~

`uname -m` 应为 `x86_64`。创建工作目录：

~~~bash
mkdir -p ~/VR-ARM/{deploy,downloads,src,build,logs,venv}
~~~

### 4.1 推荐：复制已经验证过的固定输入

最省事的方式是从当前已验证机器复制 `downloads/` 和两个源码目录，再把本地 `x86-sim-deploy/` 内容放入新机器的 `deploy/`：

~~~bash
scp -r kangjie.xu@10.112.140.208:/home/kangjie.xu/VR-ARM/downloads/. ~/VR-ARM/downloads/
scp -r kangjie.xu@10.112.140.208:/home/kangjie.xu/VR-ARM/src/XRoboToolkit-PC-Service-Pybind ~/VR-ARM/src/
scp -r kangjie.xu@10.112.140.208:/home/kangjie.xu/VR-ARM/src/XRoboToolkit-Teleop-Sample-Python ~/VR-ARM/src/
~~~

`build/`、`venv/` 和 `logs/` 不要从旧机器复制，保持为空，让新机器重新构建。PC Service 包应为：

~~~text
~/VR-ARM/downloads/XRoboToolkit_PC_Service_1.0.0_ubuntu_22.04_amd64.deb
~~~

### 4.2 需要重新下载时

也可以从固定 commit 下载源码归档。不要使用 `master`：

~~~bash
cd ~/VR-ARM
curl -L --fail -o downloads/pybind-c64ccf6.tar.gz \
  https://github.com/XR-Robotics/XRoboToolkit-PC-Service-Pybind/archive/c64ccf6acd577a333e03b66fafe8efeeceb511b1.tar.gz
curl -L --fail -o downloads/teleop-79e5cb8.tar.gz \
  https://github.com/XR-Robotics/XRoboToolkit-Teleop-Sample-Python/archive/79e5cb8a56e3455515ce1b476e993c764ec58739.tar.gz
curl -L --fail -o downloads/XRoboToolkit_PC_Service_1.0.0_ubuntu_22.04_amd64.deb \
  https://github.com/XR-Robotics/XRoboToolkit-PC-Service/releases/download/v1.0.0/XRoboToolkit_PC_Service_1.0.0_ubuntu_22.04_amd64.deb
~~~

校验下载文件：

~~~bash
cd ~/VR-ARM
sha256sum downloads/pybind-c64ccf6.tar.gz
sha256sum downloads/teleop-79e5cb8.tar.gz
sha256sum downloads/XRoboToolkit_PC_Service_1.0.0_ubuntu_22.04_amd64.deb
~~~

输出应分别匹配 `versions.env` 中的 `PYBIND_ARCHIVE_SHA256`、`TELEOP_ARCHIVE_SHA256` 和 `SERVICE_DEB_SHA256`。解压到脚本要求的目录：

~~~bash
mkdir -p src/XRoboToolkit-PC-Service-Pybind src/XRoboToolkit-Teleop-Sample-Python
tar -xzf downloads/pybind-c64ccf6.tar.gz -C src/XRoboToolkit-PC-Service-Pybind --strip-components=1
tar -xzf downloads/teleop-79e5cb8.tar.gz -C src/XRoboToolkit-Teleop-Sample-Python --strip-components=1
~~~

### 4.3 安装和启动

把部署目录准备好后，完整安装和启动只有以下命令：

~~~bash
cd ~/VR-ARM
bash deploy/install.sh
bash deploy/start.sh
~~~

以后重新启动只执行 `bash deploy/start.sh`，停止执行 `bash deploy/stop.sh`。

## 5. 部署脚本清单

脚本保持在 `deploy/` 根目录，是因为 Compose 会将该目录只读挂载到容器 `/workspace/deploy`。

| 文件 | 作用 |
| --- | --- |
| `Dockerfile` | 构建 Ubuntu 22.04 amd64 运行镜像并解包 PC Service |
| `compose.yaml` | 创建 host network、host IPC 的 `vr-arm-x86` 容器 |
| `build-image.sh` | 使用 `downloads/` 构建固定镜像 |
| `install-env.sh` | 创建 Python venv、编译安装 Pybind、安装 Teleop 和 Placo 依赖 |
| `start-service.sh` | 启动 Xvfb 和 `RoboticsServiceProcess` |
| `start-sim.sh` | 启动 `teleop_x7s_placo.py` |
| `verify.sh` | 检查导入、进程、PC Service 端口和 MeshCat 页面 |
| `install.sh` | 一次性完成镜像构建、容器创建和 Python 环境安装 |
| `start.sh` | 一次性启动 PC Service、仿真并执行验收 |
| `stop.sh` | 停止并移除当前 Compose 容器 |
| `versions.env` | 记录源版本、归档和包 SHA256 |

脚本同步校验值记录在 [`scripts.sha256`](scripts.sha256)。在 Linux 目标机上可从 `deploy/` 目录执行：

~~~bash
cd /home/kangjie.xu/VR-ARM/deploy
sha256sum -c scripts.sha256
~~~

日常使用只需要两个入口：

首次部署执行一次：

~~~bash
cd /home/kangjie.xu/VR-ARM
bash deploy/install.sh
~~~

以后启动仿真：

~~~bash
cd /home/kangjie.xu/VR-ARM
bash deploy/start.sh
~~~

停止环境：

~~~bash
cd /home/kangjie.xu/VR-ARM
bash deploy/stop.sh
~~~

后面的分节保留底层命令，主要用于首次排错或需要单独重启某一层时使用。

## 6. 构建镜像

以下命令在目标机执行。当前用户没有 sudo，因此所有操作都通过 Docker 完成。

~~~bash
cd /home/kangjie.xu/VR-ARM
bash deploy/build-image.sh
~~~

如果仅构建阶段需要临时代理，代理只通过当前命令传入，不写入脚本或 Compose：

~~~bash
cd /home/kangjie.xu/VR-ARM
VR_ARM_BUILD_PROXY=http://proxy-host:port bash deploy/build-image.sh
~~~

构建完成后创建容器：

~~~bash
docker compose -f deploy/compose.yaml up -d
docker ps --filter name=vr-arm-x86
~~~

容器的默认命令是 `sleep infinity`，这只是保持环境在线，不代表 PC Service 或仿真已经运行。

## 7. 安装 Python 环境

首次创建容器后执行：

~~~bash
cd /home/kangjie.xu/VR-ARM
docker compose -f deploy/compose.yaml exec vr-arm bash /workspace/deploy/install-env.sh
~~~

脚本会完成：

1. 创建 `/workspace/venv`；
2. 从 PC Service 包复制 SDK 头文件和 x86_64 动态库；
3. 编译安装 `XRoboToolkit-PC-Service-Pybind`；
4. 将 Teleop 源码复制到可写的 `/workspace/build/teleop` 并以 editable 模式安装；
5. 安装 NumPy、SciPy、MuJoCo、MeshCat、Placo、Tyro 和 CPU 版 PyTorch；
6. 执行基础 Python import 检查。

如果下载依赖时需要代理，只给本次 `exec` 命令传入：

~~~bash
docker compose -f deploy/compose.yaml exec \
  -e http_proxy=http://proxy-host:port \
  -e https_proxy=http://proxy-host:port \
  vr-arm bash /workspace/deploy/install-env.sh
~~~

## 8. 启动仿真

### 7.1 启动 PC Service

~~~bash
cd /home/kangjie.xu/VR-ARM
docker compose -f deploy/compose.yaml exec vr-arm bash /workspace/deploy/start-service.sh
~~~

脚本会：

- 检查 `RoboticsServiceProcess` 的动态库依赖；
- 启动虚拟显示器 `Xvfb :99`；
- 启动 `/opt/apps/roboticsservice/RoboticsServiceProcess`；
- 将日志写入 `logs/robotics-service.log` 和 `logs/xvfb.log`。

### 7.2 启动 X7S Placo 仿真

~~~bash
cd /home/kangjie.xu/VR-ARM
docker compose -f deploy/compose.yaml exec vr-arm bash /workspace/deploy/start-sim.sh
~~~

仿真日志写入：

~~~text
/home/kangjie.xu/VR-ARM/logs/x7s-placo.log
~~~

MeshCat 会选择第一个可用端口，因此必须使用日志或 `verify.sh` 输出的实际地址，不要固定写死 `7004`：

~~~text
http://10.112.140.208:7000/static/
~~~

### 7.3 自动验收

~~~bash
cd /home/kangjie.xu/VR-ARM
docker compose -f deploy/compose.yaml exec vr-arm bash /workspace/deploy/verify.sh
~~~

通过时应至少看到：

~~~text
Python imports: OK
XR PC Service port: OK (tcp/63901)
MeshCat page: OK (http://10.112.140.208:<实际端口>/static/)
~~~

同时应存在以下进程：

~~~text
Xvfb :99
RoboticsServiceProcess
teleop_x7s_placo.py
~~~

如需确认 SDK 与 PC Service 的本地连接：

~~~bash
docker compose -f deploy/compose.yaml exec vr-arm ss -ntp
~~~

应看到 `127.0.0.1:60061` 的已建立连接。仅看到容器 `Up` 或 PID 1 的 `sleep infinity`，不能算仿真已启动。

## 9. 连接 Pico/VR

`verify.sh` 只验收 PC Service 和仿真，不会伪造或假定 Pico 已连接。Pico 连接需要现场手动完成：

1. 确保 Pico/PC 与目标机在可互通的网络中；
2. 在 XRoboToolkit Companion App 中手动填写：

   ~~~text
   10.112.140.208
   ~~~

3. 开启手柄位姿和按键数据；
4. 在仿真页面按住对应的 `Grip`；
5. 观察 MeshCat 中 X7S 的手臂是否跟随。

可以用 SDK 只读检查消息是否到达，不会发送机械臂控制命令：

~~~bash
docker compose -f deploy/compose.yaml exec vr-arm python - <<'PY'
import xrobotoolkit_sdk as xrt

xrt.init()
try:
    print("timestamp:", xrt.get_time_stamp_ns())
    print("left_pose:", xrt.get_left_controller_pose())
    print("right_pose:", xrt.get_right_controller_pose())
    print("left_grip/right_grip:", xrt.get_left_grip(), xrt.get_right_grip())
finally:
    xrt.close()
PY
~~~

没有 Pico 数据时，时间戳通常为 `0`，位姿和 Grip 通常为全零。连接成功后，时间戳应递增，位姿或按键值应随操作变化。

## 10. 停止和重新启动

停止整个仿真环境：

~~~bash
cd /home/kangjie.xu/VR-ARM
docker compose -f deploy/compose.yaml down
~~~

重新启动已有环境：

~~~bash
cd /home/kangjie.xu/VR-ARM
docker compose -f deploy/compose.yaml up -d
docker compose -f deploy/compose.yaml exec vr-arm bash /workspace/deploy/start-service.sh
docker compose -f deploy/compose.yaml exec vr-arm bash /workspace/deploy/start-sim.sh
docker compose -f deploy/compose.yaml exec vr-arm bash /workspace/deploy/verify.sh
~~~

## 11. 常见问题

### 容器是 Up，但服务没有运行

`compose.yaml` 的默认命令只是 `sleep infinity`。必须另外执行 `start-service.sh` 和 `start-sim.sh`。

### PC Service 启动时报 Qt 动态库缺失

确认容器环境中包含以下路径：

~~~text
/opt/apps/roboticsservice
/opt/apps/roboticsservice/lib
/opt/apps/roboticsservice/SDK/x64
/workspace/build/pybind/lib
~~~

这些路径已在 `Dockerfile` 和 `compose.yaml` 的 `LD_LIBRARY_PATH` 中配置。

### MeshCat 地址不是 7000

这是正常现象。MeshCat 从 7000 开始寻找空闲端口，使用 `x7s-placo.log` 或 `verify.sh` 的实际输出。

### 仿真页面正常，但手柄数据全为零

这表示 Pico 尚未向 PC Service 发送数据，或 Companion App 没有开启控制器数据。先完成第 9 节的手动 IP 和数据开关，再重复只读检查。

### 不能用 sudo

本仿真路线不需要宿主机 sudo。Docker、用户目录和容器内依赖已经足够。CAN 重命名、真实 Piper 控制器和系统级服务属于另一条实机部署流程，不能在本仿真文档中跳过权限和安全检查。

## 12. 与真实 Piper 部署的边界

本文没有完成以下事项：

- 读取或控制 `can_right` / `can_left`；
- 使能机械臂；
- 发送关节或夹爪控制帧；
- 将 VR 位姿通过 IK 转换为 Piper `joint_cmd`；
- 使用 ROS 2 或 `piper_control_compat.launch.py`。

实机部署应使用固定 URDF、固定 Piper SDK 和已应用的 Pybind patch，并先完成只读状态验收，再在现场安全条件确认后进行低幅度控制测试。
