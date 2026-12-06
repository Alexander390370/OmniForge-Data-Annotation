import sqlite3
import os

DB = os.path.expanduser("~/label_studio_data/label_studio.sqlite3")
con = sqlite3.connect(f"file:{DB}?mode=ro", uri=True)
cur = con.cursor()

print("=== ML Backend 配置 ===")
try:
    cur.execute("SELECT id, title, url, is_interactive, state FROM ml_mlbackend")
    rows = cur.fetchall()
    if rows:
        for r in rows:
            print(f"  id={r[0]} title={r[1]!r} url={r[2]!r} interactive={r[3]}")
    else:
        print("  (无)")
except Exception as e:
    print(f"  查询失败: {e}")

print("\n=== 项目列表 ===")
cur.execute("SELECT id, title, created_at FROM project ORDER BY id")
for r in cur.fetchall():
    print(f"  project {r[0]}: {r[1]!r}")

print("\n=== 项目-后端关联 ===")
try:
    cur.execute("SELECT project_id, mlbackend_id FROM ml_models_modelinterface_associated_projects")
    rows = cur.fetchall()
    if rows:
        for r in rows:
            print(f"  project {r[0]} <-> backend {r[1]}")
    else:
        print("  (无关联)")
except Exception as e:
    print(f"  无关联表: {e}")

print("\n=== 用户/Token ===")
try:
    cur.execute("SELECT id, email FROM htx_user LIMIT 10")
    for r in cur.fetchall():
        print(f"  user {r[0]}: {r[1]}")
except Exception as e:
    print(f"  失败: {e}")

try:
    cur.execute("SELECT user_id, key FROM authtoken_token LIMIT 10")
    print("\n=== API Tokens ===")
    for r in cur.fetchall():
        print(f"  user {r[0]}: {r[1]}")
except Exception as e:
    print(f"  token 查询失败: {e}")

con.close()
