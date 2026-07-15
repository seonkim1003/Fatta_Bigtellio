import json
import base64
from pathlib import Path

src = Path(
    r"C:\Users\super\.cursor\projects\c-Users-super-OneDrive-Desktop-bella-game-try3\agent-tools\5108b60a-5f2a-4b52-955c-c7c047114474.txt"
)
out = Path(
    r"C:\Users\super\OneDrive\Desktop\bella_game_try3\art\export\rambo-dialogue-after-enable.jpg"
)

for line in src.read_text(encoding="utf-8", errors="replace").splitlines():
    if line.startswith("==="):
        print(line)
        continue
    if not line.startswith("{"):
        continue
    obj = json.loads(line)
    cid = obj.get("id")
    err = obj.get("result", {}).get("isError")
    for part in obj.get("result", {}).get("content", []):
        if part.get("type") == "text":
            text = part["text"]
            print(f"ID {cid} err={err}")
            if cid == 7:
                # console: only portrait-related lines
                for L in text.splitlines():
                    low = L.lower()
                    if any(
                        k in low
                        for k in (
                            "editable",
                            "dialogueportrait",
                            "rambo",
                            "portrait",
                            "mosaic",
                        )
                    ):
                        print(L)
            else:
                print(text[:2500])
            print("----")
        elif part.get("type") == "image":
            raw = base64.b64decode(part["data"])
            out.write_bytes(raw)
            print(f"ID {cid} saved image {len(raw)} bytes -> {out}")
