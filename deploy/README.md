# VR-ARM x86 无 ROS 仿真部署

这套目录把原 S100/S600 XR 流程迁移到 x86_64 Ubuntu 主机，并使用 Ubuntu 22.04 amd64 Docker 容器运行 PC Service、XR SDK 和 X7S Placo 仿真。当前方案不依赖 ROS 2，也不连接 Piper CAN 控制器。

详细步骤、版本锁定、验收标准和 Pico 连接说明见 [`DEPLOYMENT.md`](DEPLOYMENT.md)。

## 快速启动

首次部署在目标机执行一次：

```bash
cd ~/VR-ARM
bash deploy/install.sh
```

以后启动只需要：

```bash
cd ~/VR-ARM
bash deploy/start.sh
```

停止整个仿真环境：

```bash
bash deploy/stop.sh
```

`verify.sh` 会从仿真日志中读取 MeshCat 实际端口并打印访问地址。端口不是固定值，通常类似：

```text
http://<新机器IP>:7000/static/
```

脚本版本和依赖校验信息见 [`versions.env`](versions.env)。
