"""Rebuild high-quality circular Rambo face assets for dialogue UI."""
from __future__ import annotations

import base64
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(r"C:\Users\super\OneDrive\Desktop\bella_game_try3")
SRC = ROOT / "art/export/rambo-portrait-source.png"
if not SRC.exists():
    SRC = Path(
        r"C:\Users\super\.cursor\projects\c-Users-super-OneDrive-Desktop-bella-game-try3"
        r"\assets\c__Users_super_AppData_Roaming_Cursor_User_workspaceStorage_empty-window_images"
        r"\image-b6b5e8f9-231b-4a99-9ab3-46d1e5fe28da.png"
    )

OUT_PNG = ROOT / "art/export/rambo-portrait.png"
OUT_RGBA = ROOT / "src/client/RamboPortraitPixels.luau"
OUT_MOSAIC = ROOT / "src/client/RamboPortraitMosaic.luau"

SIZE = 96  # EditableImage / pixel buffer size
MOSAIC_SIZE = 56
MOSAIC_COLORS = 64


def make_circle(src: Path, size: int) -> Image.Image:
    im = Image.open(src).convert("RGBA")
    w, h = im.size
    # Focus crop on face (upper center of frame)
    side = int(min(w, h) * 0.88)
    left = max(0, (w - side) // 2)
    top = max(0, int(h * 0.02))
    if top + side > h:
        top = max(0, h - side)
    crop = im.crop((left, top, left + side, top + side)).resize(
        (size, size), Image.Resampling.LANCZOS
    )
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).ellipse((1, 1, size - 2, size - 2), fill=255)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(crop, (0, 0))
    out.putalpha(mask)
    return out


circle = make_circle(SRC, SIZE)
circle.save(OUT_PNG)
print("png", OUT_PNG, OUT_PNG.stat().st_size)

# Full RGBA module for EditableImage
raw = circle.tobytes()
b64 = base64.b64encode(raw).decode("ascii")
chunks = [b64[i : i + 90] for i in range(0, len(b64), 90)]
chunk_src = ",\n\t".join(f'"{c}"' for c in chunks)
OUT_RGBA.write_text(
    f"""--!strict
-- Auto-generated {SIZE}x{SIZE} RGBA Rambo face. Do not hand-edit.
-- Source: art/export/rambo-portrait.png

return table.freeze({{
\twidth = {SIZE},
\theight = {SIZE},
\tchunks = table.freeze({{
\t{chunk_src},
\t}}),
}})
""",
    encoding="utf-8",
    newline="\n",
)
print("rgba module", OUT_RGBA, OUT_RGBA.stat().st_size)

# Higher-quality mosaic fallback
mosaic_img = circle.resize((MOSAIC_SIZE, MOSAIC_SIZE), Image.Resampling.LANCZOS).convert("RGB")
quant = mosaic_img.quantize(colors=MOSAIC_COLORS, method=Image.Quantize.MEDIANCUT)
palette_raw = quant.getpalette()[: MOSAIC_COLORS * 3]
indexes = bytes(quant.getdata())
palette_entries = []
for i in range(MOSAIC_COLORS):
    r, g, b = palette_raw[i * 3 : i * 3 + 3]
    palette_entries.append(f"\t\t{{ {r}, {g}, {b} }}")
b64m = base64.b64encode(indexes).decode("ascii")
mchunks = [b64m[i : i + 90] for i in range(0, len(b64m), 90)]
mchunk_src = ",\n\t".join(f'"{c}"' for c in mchunks)
OUT_MOSAIC.write_text(
    f"""--!strict
-- Auto-generated {MOSAIC_SIZE}x{MOSAIC_SIZE} Rambo face mosaic fallback. Do not hand-edit.

return table.freeze({{
\tsize = {MOSAIC_SIZE},
\tpalette = table.freeze({{
{",".join(chr(10) + e for e in palette_entries)},
\t}}),
\tchunks = table.freeze({{
\t{mchunk_src},
\t}}),
}})
""",
    encoding="utf-8",
    newline="\n",
)
print("mosaic module", OUT_MOSAIC, OUT_MOSAIC.stat().st_size)

# preview
circle.resize((256, 256), Image.Resampling.NEAREST).save(
    ROOT / "art/export/rambo-portrait-preview-256.png"
)
