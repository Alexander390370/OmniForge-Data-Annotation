# 完整部署指南

> 从零到能用的全流程。每一步都有验证命令，出错能立刻定位。
>
> 环境基准：Windows 11 + WSL2 (Ubuntu) + Docker + RTX 4060 Laptop 8GB

---

## 阶段 0：环境检查

### 0.1 必备组件

```powershell
# Windows 侧
wsl --version                    # 需要 WSL 2.x
docker --version                 # 需要 Docker Desktop 或 WSL 内 Docker
nvidia-smi                       # 需要能看到 GPU
```

```bash
# WSL 内部
python --version                 # 3.10
nvidia-smi                       # 确认 WSL 能直通 GPU
```

### 0.2 GPU 直通验证

WSL 里的 `nvidia-smi` 必须能出结果。如果报错：

```bash
# 检查驱动
ls /usr/lib/wsl/lib/nvidia-smi
# 如果没有，需要在 Windows 侧装 NVIDIA 驱动（不用装 WSL 内的驱动）
```

---

## 阶段 1：部署 Label Studio

### 1.1 启动容器

```bash
docker run -d \
  --name label-studio \
  -p 18082:8080 \
  -v ~/label_studio_data:/label-studio/data \
  --restart unless-stopped \
  heartexlabs/label-studio:latest
```

> 映射到 `18082` 而不是 `8080`，是为了后面通过 `netsh portproxy` 暴露到 LAN 时留出层次。

### 1.2 验证

```bash
docker ps | grep label-studio
curl -s -o /dev/null -w "%{http_code}\n" http://127.0.0.1:18082/
# 200 或 302 都算正常
```

### 1.3 首次设置

浏览器打开 `http://127.0.0.1:18082`，创建管理员账号。

> ⚠️ **记下邮箱和密码**，后面调 API 要用。

---

## 阶段 2：部署 AI 后端

### 2.1 创建 conda 环境

```bash
conda create -n ls_ml python=3.10 -y
conda activate ls_ml
```

### 2.2 安装依赖

三个后端共用一套基础环境：

```bash
pip install label-studio-ml flask gunicorn

# 图像
pip install ultralytics opencv-python-headless

# 音频
pip install faster-whisper

# 文本（走 HTTP，只需 requests）
pip install requests
```

### 2.3 逐后端启动

**图像后端（YOLO26m）**

```bash
cd backend/my_image_backend
label-studio-ml start . -p 9091
```

验证：

```bash
curl -s http://127.0.0.1:9091/health
# {"model_class":"YoloImagePreannotator","status":"UP"}
```

**音频后端（faster-whisper-large-v3）**

```bash
cd backend/my_audio_backend
label-studio-ml start . -p 9092
```

首次启动会自动下载模型（3.09 GB），**需要代理或镜像**。

**文本后端（Qwopus / Ollama）**

文本后端不自己跑模型，而是调用外部推理服务：

```bash
# 方式 A：llama.cpp（推荐，63 tok/s）
bash scripts/wsl/start-local-model.sh

# 方式 B：Ollama（兜底）
ollama serve
ollama pull qwen2.5:7b-instruct-q4_K_M
```

然后启动后端：

```bash
cd backend/my_text_backend
label-studio-ml start . -p 8400
```

---

## 阶段 3：显存管理

8GB 卡跑不了三个，用 `ai-manager.sh` 管理：

```bash
chmod +x scripts/wsl/ai-manager.sh

./scripts/wsl/ai-manager.sh vision   # 图像 + 音频（4579 MiB）
./scripts/wsl/ai-manager.sh text     # 文本独占（5648 MiB）
./scripts/wsl/ai-manager.sh status   # 查看当前状态
./scripts/wsl/ai-manager.sh stop     # 全停
```

### 实测显存占用

| 组合 | 显存 | 可用 |
|---|---|---|
| 图像 + 音频 | 4579 MiB | ✅ |
| 文本单独 | 5648 MiB | ✅ |
| 三个同时 | > 8 GB | ❌ OOM |

---

## 阶段 4：进程保活

### 4.1 为什么 `nohup &` 不行

`nohup xxx &` 启动的进程会**跟着 wsl 会话一起被杀**。当最后一个 `wsl.exe` 调用返回，WSL VM 会被回收。

### 4.2 正确做法：setsid

```bash
setsid bash -c "your_command" > log 2>&1 < /dev/null &
disown
```

`setsid` 创建新会话，彻底脱离父进程组。实测隔夜仍存活。

### 4.3 现成的封装

```bash
bash scripts/wsl/start-detached.sh
```

### 4.4 试过但失败的方案

| 方案 | 结果 |
|---|---|
| `nohup &` | ❌ 随 wsl 会话被杀 |
| `systemctl --user` | ❌ DBus socket `/run/user/1000/bus` 不存在 |
| `.wslconfig` 加 `vmIdleTimeout=-1` | ❌ WSL 2.5.9 不识别该配置 |

### 4.5 WSL Keepalive（备选）

```bash
bash scripts/wsl/keepalive.sh
```

或者从 Windows 侧定期 ping：

```powershell
scripts\windows\ls-daemon.ps1    # 看门狗，容器挂了自动重启
```

---

## 阶段 5：暴露到局域网

### 5.1 为什么需要额外一跳

```
浏览器  →  <LAN-IP>:18080  →  127.0.0.1:18082  →  容器 :8080
          ↑ netsh portproxy      ↑ Docker 端口映射
```

WSL 容器在 Windows 侧**没有监听 socket**。`localhost:18080` 能用是因为 WSL 内部转发了，但那个转发**只绑回环地址**，LAN 访问不到。

### 5.2 netsh portproxy（正确做法）

以**管理员**身份运行 PowerShell：

```powershell
netsh interface portproxy add v4tov4 `
    listenport=18080 listenaddress=0.0.0.0 `
    connectport=18082 connectaddress=127.0.0.1
```

验证：

```powershell
netsh interface portproxy show v4tov4
```

规则存在注册表里，**重启后依然有效**。

### 5.3 ⚠️ 绝对不要自己写 TCP 转发器

实测对比：

| 方案 | 单请求耗时 |
|---|---|
| `netsh portproxy` | **0.008 秒** |
| PowerShell/C# 用户态转发 | **8 秒** |

**1000 倍差距**，浏览器会直接卡死。

### 5.4 防火墙

```powershell
scripts\windows\setup-firewall.ps1
```

或者手动：

```powershell
New-NetFirewallRule -DisplayName "Label Studio" -Direction Inbound `
    -LocalPort 18080 -Protocol TCP -Action Allow
```

### 5.5 查看当前地址

局域网 IP 会随网络切换变化：

```powershell
scripts\windows\show-urls.ps1
```

输出当前的 LAN / ZeroTier 地址。

---

## 阶段 6：接入 ML 后端

**这一步最容易卡住，单独成文：见 [LABEL-STUDIO-INTEGRATION.md](./LABEL-STUDIO-INTEGRATION.md)**

核心两条：

```bash
# 1. 修正 URL（容器内的 127.0.0.1 要换成 172.17.0.1）
docker cp backend/integration/fix_ml_backends.py label-studio:/tmp/
docker exec label-studio python /tmp/fix_ml_backends.py

# 2. 建立项目关联
docker cp backend/integration/link_backends.py label-studio:/tmp/
docker exec label-studio python /tmp/link_backends.py
```

---

## 阶段 7：端到端验证

### 7.1 后端健康检查

```bash
bash tools/verify_vision_audio.sh
```

### 7.2 模拟真实调用

```bash
docker cp tools/e2e_image.py label-studio:/tmp/
docker exec label-studio python /tmp/e2e_image.py
```

预期：

```
  OK: 1 个框
    person conf=0.153 x=13.9% y=0.0% w=66.9% h=100.0%
```

```bash
docker cp tools/e2e_audio.py label-studio:/tmp/
docker exec label-studio python /tmp/e2e_audio.py
```

预期：

```
  OK: 234 字
    在32岁时会想起当时多么想谈恋爱...
```

### 7.3 网络连通性

```powershell
# 从另一台机器（同一 WiFi）
tools\verify_lan.ps1 -Host <服务器IP>
```

### 7.4 全量检查

```powershell
tools\final_verify.ps1
```

---

## 阶段 8：日常运维

### 8.1 启动

```text
scripts\windows\start_all.bat       # WSL + 容器 + 保活
scripts\windows\ai-manager.bat      # 选择 AI 后端模式
```

### 8.2 停止

```text
scripts\windows\stop_all.bat
```

### 8.3 切换后端

```text
scripts\windows\switch-backend.ps1
scripts\windows\ai-manager.bat
```

### 8.4 诊断

```powershell
scripts\windows\probe.ps1          # TCP 探测（绕过系统代理）
scripts\windows\show-urls.ps1      # 当前访问地址
```

---

## 常见故障速查

| 现象 | 原因 | 解决 |
|---|---|---|
| LAN 访问不了，localhost 正常 | WSL 转发只绑回环 | `netsh portproxy` |
| 服务显示 down 但其实正常 | `http_proxy` 指向死端口 | 用 `TcpClient` 探测，或清 `ProxyEnable` |
| 容器几分钟后自己停了 | WSL VM 随会话回收 | `setsid` 保活进程 |
| `.bat` 里报 `'lse' is not recognized` | UTF-8 BOM 破坏 cmd 解析 | **.bat 保持纯 ASCII 无 BOM** |
| `.ps1` 中文乱码或语法错误 | 缺 BOM | **.ps1 存为 UTF-8 带 BOM** |
| 预标注按钮不出现 | 后端没挂到项目 | 见集成指南 |
| `curl -C -` 卡在 0 字节 | 断点续传遇到空文件 | 去掉 `-C -` |
| 模型下载卡住 | GitHub / HF 不通 | 挂代理或用国内镜像 |
| `label-studio-ml: command not found` | conda 环境没激活 | `conda activate ls_ml` |
| CUDA out of memory | 三个后端同时跑 | 用 `ai-manager.sh` 切换模式 |

---

## 端口一览

| 端口 | 服务 |
|---|---|
| 18080 | 对外访问入口（netsh portproxy） |
| 18082 | Docker 端口映射（宿主机侧） |
| 8080 | Label Studio 容器内部 |
| 8400 | 文本后端（Qwopus / llama.cpp） |
| 9091 | 图像后端（YOLO26m） |
| 9092 | 音频后端（faster-whisper） |
| 172.17.0.1 | docker0 网关（容器访问宿主机） |

---

*本指南基于 2026-12 的真实部署记录整理，所有数字均为实测值。*
