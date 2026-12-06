# Label Studio 集成指南

> 这一章解决的是整个搭建过程中**最麻烦、最容易卡住**的部分：
> 三个 ML 后端写好了、跑起来了，但前端死活看不到「预标注」按钮。
>
> 本文的每一步都在真机验证过。

---

## 一、问题现象

ML 后端本身是健康的：

```bash
curl -s http://127.0.0.1:9091/health
# {"model_class":"YoloImagePreannotator","status":"UP"}
```

但打开标注页面，**右上角没有「预标注」（Pre-annotate）按钮**。

---

## 二、根因：两处数据不同步

Label Studio 的 ML 后端配置存在 SQLite 两张表里：

```sql
ml_mlbackend                                  -- 后端地址
ml_models_modelinterface_associated_projects  -- 项目 ↔ 后端 关联
```

**本项目遇到的具体问题：**

| 问题 | 表现 |
|---|---|
| URL 是旧 IP | 数据库里存的是 `172.23.174.103`，那是上一版 WSL 的 IP，早已不存在 |
| 关联表为空 | 后端配进去了，但**从未挂到任何项目上** |

两个问题叠加，前端自然找不到后端。

---

## 三、最容易踩的坑：容器里的 127.0.0.1

这是本次排查里耗时最久的一个点。

```
宿主机 WSL                     Docker 容器（label-studio）
  127.0.0.1:9091                127.0.0.1:9091
      ↑                              ↑
   真实的后端                    容器自己 —— 什么都没有
```

**在容器内部，`127.0.0.1` 指向容器自身，不是宿主机。**

必须改用 docker0 网关地址 `172.17.0.1`：

```bash
# 先确认网关
ip addr show docker0 | grep inet
# inet 172.17.0.1/16 brd 172.17.255.255 scope global docker0

# 从容器内验证连通性
docker exec label-studio curl -s http://172.17.0.1:9091/health
# {"model_class":"YoloImagePreannotator","status":"UP"}
```

> 只要这一条不通，后面所有配置都是白费功夫。

---

## 四、修复：数据库权限的坑

数据库文件属主是 `1001:root`：

```bash
ls -l /label-studio/data/label_studio.sqlite3
# -rw-r--r-- 1 1001 root ... label_studio.sqlite3
```

WSL 侧（普通用户）直接改会 `Permission denied`，**必须进容器内部用 root 改**。

### 4.1 拷贝脚本进容器

```bash
docker cp backend/integration/fix_ml_backends.py label-studio:/tmp/fix_ml.py
docker exec label-studio python /tmp/fix_ml.py
```

### 4.2 脚本做的事

`backend/integration/fix_ml_backends.py` 的完整逻辑：

```python
import sqlite3, shutil

DB  = "/label-studio/data/label_studio.sqlite3"
BAK = DB + ".bak-before-fix"

# 1. 先备份 —— 万一改错可以回滚
shutil.copy2(DB, BAK)

con = sqlite3.connect(DB)
cur = con.cursor()

# 2. 打印修改前的状态，方便对照
cur.execute("SELECT id, title, url FROM ml_mlbackend ORDER BY id")
for r in cur.fetchall():
    print(f"  id={r[0]} {r[1]!r} -> {r[2]}")

# 3. 把 127.0.0.1 全部换成 docker0 网关
cur.execute("""
    UPDATE ml_mlbackend
    SET url = REPLACE(url, '127.0.0.1', '172.17.0.1')
    WHERE url LIKE '%127.0.0.1%'
""")

con.commit()
```

### 4.3 建立项目关联

URL 修好之后，还要把后端挂到项目上。`backend/integration/link_backends.py`：

```python
import sqlite3

DB = "/label-studio/data/label_studio.sqlite3"
con = sqlite3.connect(DB)
cur = con.cursor()

# (backend_id, project_id) —— 按你的实际情况填
LINKS = [(5, 2), (6, 6), (7, 1)]

for backend_id, project_id in LINKS:
    # 先查重，避免重复插入
    cur.execute("""
        SELECT 1 FROM ml_models_modelinterface_associated_projects
        WHERE modelinterface_id = ? AND project_id = ?
    """, (backend_id, project_id))
    if cur.fetchone():
        print(f"  已存在: backend {backend_id} <-> project {project_id}")
        continue
    cur.execute("""
        INSERT INTO ml_models_modelinterface_associated_projects
        (modelinterface_id, project_id) VALUES (?, ?)
    """, (backend_id, project_id))
    print(f"  ✅ 关联: backend {backend_id} <-> project {project_id}")

con.commit()
```

---

## 五、验证

### 5.1 从容器内部验证后端可达

```bash
for port in 8400 9091 9092; do
  echo -n "  $port: "
  docker exec label-studio curl -s --max-time 5 http://172.17.0.1:$port/health || echo "FAIL"
  echo
done
```

预期：

```
  8400: {"status":"ok","model":"qwopus"}         # 文本（可选）
  9091: {"model_class":"YoloImagePreannotator","status":"UP"}
  9092: {"model_class":"WhisperAudioPreannotator","status":"UP"}
```

### 5.2 端到端预测

`tools/e2e_image.py` 直接模拟 Label Studio 的调用：

```bash
docker exec label-studio python /tmp/e2e_image.py
```

预期输出：

```
  OK: 1 个框
    person conf=0.153 x=13.9% y=0.0% w=66.9% h=100.0%
```

### 5.3 前端确认

刷新标注页面，**右上角应出现「预标注」按钮**。

---

## 六、配套脚本一览

| 脚本 | 用途 |
|---|---|
| `fix_ml_backends.py` | 批量修正 URL（127.0.0.1 → 172.17.0.1），带备份 |
| `link_backends.py` | 建立 项目 ↔ 后端 关联，带查重 |
| `fix_gateway.py` | 单点修正网关地址 |
| `fix_via_container.sh` | 上述流程的一键封装 |
| `ls_api.py` | 走 Label Studio REST API 操作（不碰数据库） |
| `ls_inspect.py` | 只读检查：列出所有后端和关联状态 |
| `ls_token.py` | 获取/刷新 JWT token |

### 推荐顺序

```bash
# 1. 先看现状（只读，安全）
docker cp backend/integration/ls_inspect.py label-studio:/tmp/
docker exec label-studio python /tmp/ls_inspect.py

# 2. 修 URL（会自动备份）
docker cp backend/integration/fix_ml_backends.py label-studio:/tmp/
docker exec label-studio python /tmp/fix_ml_backends.py

# 3. 建关联
docker cp backend/integration/link_backends.py label-studio:/tmp/
docker exec label-studio python /tmp/link_backends.py

# 4. 验证
docker cp tools/e2e_image.py label-studio:/tmp/
docker exec label-studio python /tmp/e2e_image.py
```

---

## 七、Label Studio 1.23 的 API Token 变化

1.23 版**废弃了旧版 legacy API token**。想要用 REST API 有两种办法：

1. **JWT**（推荐）——登录取 token，见 `ls_token.py`
2. **直接改数据库**——本文走的就是这条路

如果走 API，注意 header 格式：

```python
headers = {"Authorization": f"Token {token}"}   # 不是 Bearer
```

---

## 八、回滚

脚本每次都先备份：

```bash
ls -l /label-studio/data/*.bak-before-fix
# 需要还原时
cp /label-studio/data/label_studio.sqlite3.bak-before-fix \
   /label-studio/data/label_studio.sqlite3
docker restart label-studio
```

---

## 九、检查清单

配置完成后逐项确认：

- [ ] `docker ps` 里 label-studio 是 Up 状态
- [ ] 容器内 `curl http://172.17.0.1:9091/health` 返回 UP
- [ ] 容器内 `curl http://172.17.0.1:9092/health` 返回 UP
- [ ] `ml_mlbackend` 表里没有 `127.0.0.1`
- [ ] `ml_models_modelinterface_associated_projects` 里有关联记录
- [ ] `tools/e2e_image.py` 能返回框
- [ ] `tools/e2e_audio.py` 能返回文字
- [ ] 前端页面出现「预标注」按钮

---

*本文所有命令与输出均来自 2026-12 的实机运行记录。*
