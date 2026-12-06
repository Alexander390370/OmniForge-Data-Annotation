import sqlite3
import os
import shutil

DB = "/label-studio/data/label_studio.sqlite3"
BAK = DB + ".bak-before-fix"

# 备份
shutil.copy2(DB, BAK)
print(f"备份 -> {BAK}")

con = sqlite3.connect(DB)
cur = con.cursor()

print("\n=== 修复前 ===")
cur.execute("SELECT id, title, url FROM ml_mlbackend ORDER BY id")
for r in cur.fetchall():
    print(f"  id={r[0]} {r[1]!r} -> {r[2]}")

# 修正映射：
#   id=5 yolo     -> 9091 (yolo26m)
#   id=6 SMALL    -> 9092 (whisper-large-v3)
#   id=7 ollama   -> 8400 (Qwopus llama.cpp)
#   id=8 ollama   -> 保留或删除（重复）
FIX = {
    5: "http://127.0.0.1:9091",
    6: "http://127.0.0.1:9092",
    7: "http://127.0.0.1:8400",
}

for bid, url in FIX.items():
    cur.execute("UPDATE ml_mlbackend SET url = ? WHERE id = ?", (url, bid))
    print(f"  更新 id={bid} -> {url}")

# id=8 是重复的 ollama，指向同一个 8400 也行，或者删掉
cur.execute("UPDATE ml_mlbackend SET url = ? WHERE id = 8", ("http://127.0.0.1:8400",))
print("  更新 id=8 -> http://127.0.0.1:8400 (备用)")

con.commit()

print("\n=== 修复后 ===")
cur.execute("SELECT id, title, url FROM ml_mlbackend ORDER BY id")
for r in cur.fetchall():
    print(f"  id={r[0]} {r[1]!r} -> {r[2]}")

# 查看项目关联表结构
print("\n=== 项目关联表结构 ===")
cur.execute("PRAGMA table_info(ml_models_modelinterface_associated_projects)")
for r in cur.fetchall():
    print(f"  {r[1]} ({r[2]})")

print("\n=== 当前关联 ===")
cur.execute("SELECT * FROM ml_models_modelinterface_associated_projects")
rows = cur.fetchall()
if rows:
    for r in rows:
        print(f"  {r}")
else:
    print("  (无)")

con.close()
print("\n完成")
