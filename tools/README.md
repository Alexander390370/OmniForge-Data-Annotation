# tools/ — 测试与诊断脚本

> 这些脚本是在排查真实故障时写出来的，不是玩具。
> 按用途分成四类，全部经过实机验证。

---

## 一、端到端测试（E2E）

模拟 Label Studio 的真实调用路径，直接从容器内部发请求。

| 脚本 | 作用 | 运行方式 |
|---|---|---|
| `e2e_image.py` | 图像预标注端到端 | `docker exec label-studio python /tmp/e2e_image.py` |
| `e2e_audio.py` | 音频转写端到端 | `docker exec label-studio python /tmp/e2e_audio.py` |
| `test_predict.py` | 完整 predict 接口测试 | `python test_predict.py` |

### 为什么要在容器里跑

宿主机能 `curl` 通，不代表容器能通 —— **容器里的 `127.0.0.1` 是它自己**。

`e2e_image.py` 里写死了 `http://172.17.0.1:9091`，就是 docker0 网关。

### 预期输出

```
$ docker exec label-studio python /tmp/e2e_image.py
  OK: 1 个框
    person conf=0.153 x=13.9% y=0.0% w=66.9% h=100.0%

$ docker exec label-studio python /tmp/e2e_audio.py
  OK: 234 字
    在32岁时会想起当时多么想谈恋爱妈妈说就让她来然而在我32岁时...
```

---

## 二、后端专项测试

| 脚本 | 作用 |
|---|---|
| `test_no_think.py` | 验证 thinking 模型的 `reasoning_content` 是否与 `content` 分离 |
| `check_text_empty.py` | 检查文本后端是否返回空内容（常见于模型未加载） |
| `depcheck.py` | 检查 Python 依赖是否齐全 |
| `raw_resp.py` | 打印后端原始响应，用于排查格式问题 |

### test_no_think.py 的背景

Qwopus / Qwen3.5 是 **thinking 模型**，默认会把推理过程混进 `content`。

标注场景不能这样 —— 推理过程会污染标注文本。所以后端做了字段分离：

```json
{
  "content": "这是给标注人员看的纯结果",
  "reasoning_content": "这是模型的思考过程，前端不显示"
}
```

`test_no_think.py` 就是验证这个分离是否生效。

---

## 三、网络验证

| 脚本 | 平台 | 作用 |
|---|---|---|
| `verify_lan.ps1` | Windows | 局域网可达性测试 |
| `verify_zerotier.ps1` | Windows | ZeroTier 组网测试 |
| `hairpin_test.ps1` | Windows | NAT 回环（hairpin）行为测试 |
| `verify_from_container.sh` | WSL | 从容器内部验证后端 |
| `verify_vision_audio.sh` | WSL | 图像 + 音频双后端健康检查 |
| `manual_test.ps1` | Windows | 手动逐个端口探测 |

### 为什么用 TcpClient 而不是 Invoke-WebRequest

Windows 的系统代理会劫持 HTTP 请求。本项目环境里就踩过：

```
系统代理设置 → http://127.0.0.1:65532   （这个端口没有服务）
  ↓
所有 Invoke-WebRequest 都超时
  ↓
误判为「服务挂了」，实际服务好好的
```

`probe.ps1` 和 `verify_*.ps1` 全部改用 `TcpClient` 直连，绕开代理层。

### hairpin_test.ps1 是干嘛的

有些路由器不支持 NAT 回环 —— 你在内网用**公网 IP** 访问自己的服务会失败。

这个脚本就是测这个行为，判断该用 LAN IP 还是需要额外配置。

---

## 四、全栈检查

| 脚本 | 作用 |
|---|---|
| `final_verify.ps1` | 一次性检查：容器、端口、后端、网络、端到端 |

### final_verify.ps1 检查项

```
[1] Docker 容器状态
[2] 端口监听 (18080 / 18082 / 8400 / 9091 / 9092)
[3] 容器内后端可达性 (172.17.0.1)
[4] Label Studio HTTP 响应
[5] 数据库关联记录
[6] 端到端预标注
[7] 局域网地址输出
```

全绿就可以交付给团队用了。

---

## 使用建议

### 新环境部署后

```powershell
# 1. 全栈检查
tools\final_verify.ps1

# 2. 逐项验证
tools\verify_lan.ps1
bash tools/verify_vision_audio.sh
```

### 出故障时

```powershell
# 先看端口通不通
scripts\windows\probe.ps1

# 再看后端健康
bash tools/verify_vision_audio.sh

# 最后跑端到端
docker exec label-studio python /tmp/e2e_image.py
```

**顺序很重要**：从底层往上查，别一上来就跑 E2E。

### 改配置后

```bash
# 一定要重跑 E2E，不要只看 /health
docker exec label-studio python /tmp/e2e_image.py
```

`/health` 返回 UP 只说明进程活着，**不代表能正确预测**。

---

## 脚本设计约定

这两个约定是踩坑换来的：

1. **`.bat` 保持纯 ASCII 无 BOM**
   带 UTF-8 BOM 会让 `cmd` 解析错乱，报 `'lse' is not recognized`

2. **`.ps1` 存为 UTF-8 带 BOM**
   不带 BOM 时 PowerShell 会把中文当 ANSI，直接语法报错

---

*所有脚本均来自实际排障过程，输出示例为真机截取。*
