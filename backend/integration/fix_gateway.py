import sqlite3

DB = "/label-studio/data/label_studio.sqlite3"
con = sqlite3.connect(DB)
cur = con.cursor()

# 容器内 127.0.0.1 指向容器自己，必须用 docker0 网关
GATEWAY = "172.17.0.1"

print("=== 修复前 ===")
cur.execute("SELECT id, title, url FROM ml_mlbackend ORDER BY id")
for r in cur.fetchall():
    print(f"  id={r[0]} {r[1]!r} -> {r[2]}")

# 把 127.0.0.1 换成网关地址
cur.execute(
    "UPDATE ml_mlbackend SET url = REPLACE(url, '127.0.0.1', ?) WHERE url LIKE '%127.0.0.1%'",
    (GATEWAY,),
)

con.commit()

print("\n=== 修复后 ===")
cur.execute("SELECT id, title, url FROM ml_mlbackend ORDER BY id")
for r in cur.fetchall():
    print(f"  id={r[0]} {r[1]!r} -> {r[2]}")

print("\n=== 关联 ===")
cur.execute("""
    SELECT a.modelinterface_id, m.title, m.url, a.project_id, p.title
    FROM ml_models_modelinterface_associated_projects a
    JOIN ml_mlbackend m ON m.id = a.modelinterface_id
    JOIN project p ON p.id = a.project_id
    ORDER BY a.project_id
""")
for r in cur.fetchall():
    print(f"  project {r[3]} ({r[4]}) <- {r[1]!r} @ {r[2]}")

con.close()
print("\n完成")
