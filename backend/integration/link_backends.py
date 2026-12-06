import sqlite3

DB = "/label-studio/data/label_studio.sqlite3"
con = sqlite3.connect(DB)
cur = con.cursor()

# 确认后端和项目的对应关系
print("=== 后端 ===")
cur.execute("SELECT id, title, url FROM ml_mlbackend ORDER BY id")
for r in cur.fetchall():
    print(f"  id={r[0]} {r[1]!r} -> {r[2]}")

print("\n=== 项目 ===")
cur.execute("SELECT id, title FROM project ORDER BY id")
for r in cur.fetchall():
    print(f"  project {r[0]}: {r[1]!r}")

# 关联计划：
#   project 2 (图片数据项目)  <- backend 5 (yolo :9091)
#   project 6 (音频测试项目)  <- backend 6 (whisper :9092)
#   project 1 (New Project #1) <- backend 7 (Qwopus :8400)
PLAN = [
    (5, 2),   # yolo -> 图片项目
    (6, 6),   # whisper -> 音频项目
    (7, 1),   # Qwopus -> 项目1
]

print("\n=== 建立关联 ===")
for backend_id, project_id in PLAN:
    # 检查是否已存在
    cur.execute(
        "SELECT id FROM ml_models_modelinterface_associated_projects "
        "WHERE modelinterface_id = ? AND project_id = ?",
        (backend_id, project_id),
    )
    if cur.fetchone():
        print(f"  已存在: backend {backend_id} <-> project {project_id}")
        continue
    cur.execute(
        "INSERT INTO ml_models_modelinterface_associated_projects "
        "(modelinterface_id, project_id) VALUES (?, ?)",
        (backend_id, project_id),
    )
    print(f"  新建: backend {backend_id} <-> project {project_id}")

con.commit()

print("\n=== 关联结果 ===")
cur.execute("""
    SELECT a.modelinterface_id, m.title, m.url, a.project_id, p.title
    FROM ml_models_modelinterface_associated_projects a
    JOIN ml_mlbackend m ON m.id = a.modelinterface_id
    JOIN project p ON p.id = a.project_id
    ORDER BY a.project_id
""")
for r in cur.fetchall():
    print(f"  project {r[3]} ({r[4]}) <- backend {r[0]} {r[1]!r} @ {r[2]}")

con.close()
print("\n完成")
