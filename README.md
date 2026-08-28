# XR RoboOrchard Piper Install - x86

这是 `x86` 分支。上游根目录的 `01_build_image.sh` 到 `05_verify_install.sh` 保持不变；本分支针对 x86_64 Ubuntu、无 ROS 2 的 XR/Placo 仿真使用 `deploy/` 下的简化入口。

## 快速开始

在目标机已经安装 Docker 和 Docker Compose 的前提下：

```bash
git clone -b x86 git@github.com:LiuAnclouds/XR-RoboOrchard-Piper-install.git ~/VR-ARM
cd ~/VR-ARM
```

按 [`deploy/DEPLOYMENT.md`](deploy/DEPLOYMENT.md) 准备固定版本的 PC Service amd64 包和 Pybind/Teleop 源码后，首次安装：

```bash
bash deploy/install.sh
```

以后启动仿真：

```bash
bash deploy/start.sh
```

停止仿真：

```bash
bash deploy/stop.sh
```

这条 x86 路线不启动 ROS 2，不使能 Piper，也不发送真实机械臂控制帧。Pico/VR 连接和 MeshCat 验收步骤见部署文档。
