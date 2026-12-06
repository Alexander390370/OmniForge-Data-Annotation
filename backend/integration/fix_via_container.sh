#!/bin/bash
# 在容器内部修数据库（容器内是 root，有权限）
set -e

docker start label-studio >/dev/null 2>&1
sleep 5

docker exec label-studio python - <<'PY'
import sqlite3
import shutil
import os

DB = "/label-studio/data/label_studio.sqlite3"
BAK = DB + ".bak-before-fix"
if not os.path.exists(BAK):
    shutil.copy2(DB, BAK)
    print(f"备份 -> {BAK}")
else:
    print(f"备份已存在 -> {BAK}")

con = sqlite3.connect(DB)
cur = con.cursor()

print("\n=== 修复前 ===")
cur.execute("SELECT id, title, url FROM ml_mlbackend ORDER BY id")
for r in cur.fetchall():
    print(f"  id={r[0]} {r[1]!r} -> {r[2]}")

FIX = {
    5: "http://127.0.0.1:9091",
    6: "http://127.0.0.1:9092",
    7: "http://127.0.0.1:8400",
    8: "http://127.0.0.1:8400",
}
for bid, url in FIX.items():
    cur.execute("UPDATE ml_mlbackend SET url = ? WHERE id = ?", (url, bid))

con.commit()

print("\n=== 修复后 ===")
cur.execute("SELECT id, title, url FROM ml_mlbackend ORDER BY id")
for r in cur.fetchall():
    print(f"  id={r[0]} {r[1]!r} -> {r[2]}")

print("\n=== 关联表结构 ===")
cur.execute("PRAGMA table_info(ml_models_modelinterface_associated_projects)")
cols = [r[1] for r in cur.fetchall()]
print(f"  列: {cols}")

print("\n=== 当前关联 ===")
cur.execute("SELECT * FROM ml_models_modelinterface_associated_projects")
rows = cur.fetchall()
if rows:
    for r in rows:
        print(f"  {r}")
else:
    print("  (无)")

print("\n=== 项目列表 ===")
cur.execute("SELECT id, title FROM project ORDER BY id")
for r in cur.fetchall():
    print(f"  project {r[0]}: {r[1]!r}")

con.close()
print("\n完成")
PY
