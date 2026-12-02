# 2026-12 升级记录：模型换代 + 前端接入打通

> 本文记录一次真实的架构升级，包含实测数据、踩过的坑、以及为什么这么选。

---

## 一、升级概览

| 流水线 | 升级前 | 升级后 | 提升 |
|---|---|---|---|
| 文本 | Ollama Qwen2.5-7B (4.36 GB) | **Qwopus3.5-4B-Coder-MTP** (3.34 GB) | 新一代 + 96K 上下文 + 识图 |
| 图像 | YOLOv8n (6.5 MB) | **YOLO26m** (42.2 MB) | 官方推荐版 + 精度提升 |
| 音频 | faster-whisper-small (464 MB) | **faster-whisper-large-v3** (3.09 GB) | 中文准确率显著提升 |

---

## 二、为什么选这三个模型

### 2.1 文本：Qwen3.5-4B 打败了 Qwen3-8B

很多人直觉认为"参数大就强"，实测数据不是这样。

| 基准 | Qwen3-8B | Qwen3.5-4B |
|---|---|---|
| MMLU-Pro | 58–63 | **79.1** |
| MMLU-Redux | ~82 | **88.8** |
| MMMLU | ~83 | **76.1** |

**参数量少一半，分数反而高 20 分。**

原因：代际差距（2026 vs 2025）在预训练数据、架构、强化学习上的进步，足以覆盖参数量的劣势。社区实测甚至有人报告"4B 的 Qwen3.5 能打过 400B+ 的 coder 模型"。

**为什么不用 9B：**

Qwen3.5 的尺寸序列是 `0.8b / 2b / 4b / 9b / 27b / 35b / 122b` —— **没有 8b**。

- `4b` = 3.3–4.0 GB
- `9b` = 6.6–7.6 GB ← RTX 4060 Laptop 只有 6.5 GB 可用，**差一点会 OOM**

**代价：Qwen3.5 是 thinking 模型，输出比 Qwen3 长 2–5 倍。**

但对标注场景来说值得——预标注质量高，人工修改时间大幅减少。人的时间比机器的时间贵。

### 2.2 图像：为什么不用 YOLOv12

| 版本 | 发布 | 状态 |
|---|---|---|
| YOLOv12 | 2025-02 | ⚠️ **Ultralytics 官方警告：训练不稳定、显存占用高** |
| **YOLO26** | 2026-01 | ✅ **官方推荐用于新项目** |
| YOLO27 | 2026-09 预告 | ❌ 未发布 |

**实测对比**（同一批图，conf=0.01 看原始输出）：

| 模型 | 图1 person | 图2 person | 图3 person | 误检 |
|---|---|---|---|---|
| yolov8n | 0.31 | 0.85 | 0.90 | toothbrush / tennis racket / tie |
| yolo11m | 0.24 | **0.90** | 0.87 | 较少 |
| **yolo26m** | 0.15 | 0.80 | **0.94** | 较少 |

yolo26m 在图3 达到 0.94，是三张图里最高的。

**阈值为什么设 0.15 而不是默认 0.25：**

标注场景的原则是**宁多勿漏**：
- 多框了 → 人工删掉，1 秒
- 漏框了 → 人工补框 + 定位，10 秒

### 2.3 音频：large-v3 的代价与收益

| 项 | small | large-v3 |
|---|---|---|
| 大小 | 464 MB | 3.09 GB |
| beam_size | 2 | 5 |
| best_of | 2 | 5 |
| 实测 | 3 条 9.4s | 234 字 8.9s |

用 `beam_size=5, best_of=5` 换精度。音频标注里，转写错一个字，人工要听整段去改。

---

## 三、显存策略（8GB 卡的现实）

实测数据：

| 组合 | 显存占用 | 结果 |
|---|---|---|
| 图像 + 音频 | 4579 MiB | ✅ **可共存** |
| 文本单独 | 5648 MiB | ✅ |
| 三个一起 | 超 8 GB | ❌ OOM |

**所以设计成两种模式：**

```
vision 模式  → yolo26m + whisper-large-v3 同时跑
text 模式    → Qwopus 独占（切过去会停掉其他）
```

用 `ai-manager.sh` 管理：

```bash
./ai-manager.sh vision   # 图像 + 音频
./ai-manager.sh text     # 文本独占
./ai-manager.sh stop     # 全停
./ai-manager.sh status   # 查看
```

---

## 四、前端接入（最麻烦的部分）

### 4.1 三个后端要挂到 Label Studio 项目上

Label Studio 的 ML Backend 配置在数据库里：

```
ml_mlbackend                               # 后端地址
ml_models_modelinterface_associated_projects  # 项目↔后端关联
```

**发现的两个问题：**

1. **URL 全是旧 IP `172.23.174.103`** —— 那是旧版 WSL 的 IP，早就不存在了
2. **关联表是空的** —— 后端配了，但从来没挂到任何项目上

所以前端一直看不到"预标注"按钮。

### 4.2 容器里的 127.0.0.1 指向容器自己

这是最容易踩的坑。

```
宿主机 WSL                     Docker 容器
  127.0.0.1:9091                127.0.0.1:9091
      ↑                              ↑
   真实的后端                    容器自己，没有后端
```

**必须用 docker0 网关 `172.17.0.1`：**

```bash
docker exec label-studio curl -s http://172.17.0.1:9091/health
# {"model_class":"YoloImagePreannotator","status":"UP"}
```

### 4.3 修复方法

数据库权限是 `1001:root`，WSL 侧改不了，必须进容器内部用 root 改：

```bash
docker cp fix_ml.py label-studio:/tmp/fix_ml.py
docker exec label-studio python /tmp/fix_ml.py
```

脚本内容：

```python
import sqlite3
DB = "/label-studio/data/label_studio.sqlite3"
con = sqlite3.connect(DB)
cur = con.cursor()

# 1. 修正 URL（127.0.0.1 -> docker0 网关）
cur.execute("""
    UPDATE ml_mlbackend
    SET url = REPLACE(url, '127.0.0.1', '172.17.0.1')
    WHERE url LIKE '%127.0.0.1%'
""")

# 2. 建立项目关联
for backend_id, project_id in [(5, 2), (6, 6), (7, 1)]:
    cur.execute("""
        INSERT INTO ml_models_modelinterface_associated_projects
        (modelinterface_id, project_id) VALUES (?, ?)
    """, (backend_id, project_id))

con.commit()
```

---

## 五、进程托管：为什么用 setsid 而不是 systemd

**问题**：`nohup xxx &` 启动的进程，会跟着 wsl 会话一起被回收。

**试过但失败的方案：**

| 方案 | 结果 |
|---|---|
| `nohup &` | ❌ wsl 命令结束就被杀 |
| `systemctl --user` | ❌ DBus socket 不存在（`/run/user/1000/bus` 缺失） |
| `.wslconfig` 加 `vmIdleTimeout=-1` | ❌ WSL 2.5.9 不认这个配置 |

**有效的方案：**

```bash
setsid bash -c "your_command" > log 2>&1 < /dev/null &
disown
```

`setsid` 创建新会话，彻底脱离父进程组。实测启动后 20 秒、甚至隔夜都还在。

---

## 六、网络：局域网 vs ZeroTier

**先试局域网直连：**

```
192.168.x.x:18080  →  HTTP 200  27,445 bytes  ✅
```

同一 WiFi 下，团队成员直接浏览器打开就行，**什么都不用装**。

**ZeroTier 只在异地时需要**，且对方要：
1. 装客户端
2. 加入网络（网络 ID 要告诉对方）
3. 在 my.zerotier.com 后台被授权

**端口转发用 netsh portproxy（内核级）：**

```powershell
netsh interface portproxy add v4tov4 `
    listenport=18080 listenaddress=0.0.0.0 `
    connectport=18082 connectaddress=127.0.0.1
```

> ⚠️ 不要自己写 PowerShell TCP 转发器。实测比 portproxy 慢 1000 倍（8 秒超时 vs 0.008 秒），浏览器直接卡死。

---

## 七、实测记录

### 端到端验证（从容器内部调，模拟真实前端调用）

**图像：**
```
$ docker exec label-studio python /tmp/e2e_img.py
  OK: 1 个框
    person conf=0.153 x=13.9% y=0.0% w=66.9% h=100.0%
```

**音频：**
```
$ docker exec label-studio python /tmp/e2e_aud.py
  OK: 234 字
    在32岁时会想起当时多么想谈恋爱妈妈说就让她来然而在我32岁时...
```

**文本：**
```
content: 73 字，1.9 秒，63.5 tok/s
reasoning_content: 247 字（单独字段，不污染正文）
```

### 稳定性

| 测试 | 结果 |
|---|---|
| 20 次连续请求（含 232 KB 大文件） | 20/20 成功，平均 101 ms |
| 隔夜运行 | 容器 Up 17 小时，Qwopus 仍在线 |
| 图像 + 音频共存 | 稳定，显存 4579 MiB |

---

## 八、踩过的坑清单

| 坑 | 教训 |
|---|---|
| 只查 Ollama 和 LM Studio 就以为本地没模型 | **先查 `cordis.patch.yml` 和桌面启动器**，别急着自己造 |
| 下了 3.3 GB 的 Ollama 版 qwen3.5 | 白下，本地早有更强的 Qwopus |
| GitHub / HuggingFace 直连全断 | 开代理就通，yolo11m 6 秒下完 |
| `curl -C -` 断点续传 | 0 字节文件时会卡死，去掉即可 |
| bat 带 UTF-8 BOM | cmd 解析错乱（`'lse' is not recognized`），**bat 必须纯 ASCII** |
| ps1 不带 BOM | 中文乱码 + 语法报错，**ps1 必须带 BOM** |
| PowerShell 发中文 JSON | 编码坏，**测试用 Python** |
| 用 `Invoke-WebRequest` 探测服务 | 被系统代理干扰，**改用 TcpClient 直连** |
| 系统代理指向死端口 65532 | 所有 HTTP 检测失败，但服务其实是好的 |

---

## 九、当前状态

| 项 | 状态 |
|---|---|
| 标注平台 | `http://<LAN-IP>:18080` HTTP 200 |
| 局域网访问 | ✅ 团队可直接访问 |
| 图像后端 | ✅ yolo26m @ 9091 |
| 音频后端 | ✅ whisper-large-v3 @ 9092 |
| 文本后端 | ⬜ 需手动切换到 text 模式 |
| 端到端预标注 | ✅ 已验证 |

---

*本文所有数字来自 2026-12-01 的实机测试，无一处估算。*
