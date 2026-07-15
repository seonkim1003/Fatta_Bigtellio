import json
from pathlib import Path
text = Path(r"C:\Users\super\OneDrive\Desktop\bella_game_try3\art\export\_sightwalls_out.txt").read_text(encoding="utf-8-sig", errors="ignore")
for line in text.splitlines():
    if not line.startswith("{"):
        print(line[:120])
        continue
    obj = json.loads(line)
    print("ID", obj.get("id"), "err", obj.get("result", {}).get("isError"))
    for part in obj.get("result", {}).get("content", []):
        if part.get("type") != "text":
            continue
        t = part["text"]
        try:
            walls = json.loads(t)
        except Exception:
            print(t[:500])
            continue
        items = list(walls.values()) if isinstance(walls, dict) else walls
        for w in sorted(items, key=lambda x: x["d"]):
            print(f"{w['d']:3d} {w['name']:22s} {w['color']:12s} sz={w['size']:18s} pos={w['pos']}")
            print("   ", w["path"])