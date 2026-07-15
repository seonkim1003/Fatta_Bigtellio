"""Generate a compact 48x48 indexed-color mosaic module of Rambo's face."""
from __future__ import annotations

import base64
from pathlib import Path

from PIL import Image

SRC = Path(r"C:\Users\super\OneDrive\Desktop\bella_game_try3\art\export\rambo-portrait.png")
OUT = Path(r"C:\Users\super\OneDrive\Desktop\bella_game_try3\src\client\RamboPortraitMosaic.luau")
SIZE = 48
PALETTE_SIZE = 48

im = Image.open(SRC).convert("RGBA").resize((SIZE, SIZE), Image.Resampling.LANCZOS)
# Force opaque outside? Keep alpha for circular crop in UI; mosaic uses RGB only.
# Quantize to adaptive palette for smaller module.
rgb = im.convert("RGB")
quant = rgb.quantize(colors=PALETTE_SIZE, method=Image.Quantize.MEDIANCUT)
palette_raw = quant.getpalette()[: PALETTE_SIZE * 3]
indexes = bytes(quant.getdata())

# Compact palette as Color3.fromRGB tuples
palette_entries = []
for i in range(PALETTE_SIZE):
    r, g, b = palette_raw[i * 3 : i * 3 + 3]
    palette_entries.append(f"\t\t{{ {r}, {g}, {b} }}")

# indexes as base64
b64 = base64.b64encode(indexes).decode("ascii")
chunks = [b64[i : i + 100] for i in range(0, len(b64), 100)]
chunk_src = ",\n\t".join(f'"{c}"' for c in chunks)

mod = f"""--!strict
-- Auto-generated {SIZE}x{SIZE} Rambo face mosaic. Do not hand-edit.
-- Source: art/export/rambo-portrait.png

return table.freeze({{
\tsize = {SIZE},
\tpalette = table.freeze({{
{",".join(chr(10) + e for e in palette_entries)},
\t}}),
\tchunks = table.freeze({{
\t{chunk_src},
\t}}),
}})
"""
OUT.write_text(mod, encoding="utf-8", newline="\n")
print("wrote", OUT, "bytes", OUT.stat().st_size)
