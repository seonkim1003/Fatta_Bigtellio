from PIL import Image, ImageDraw
import base64
import pathlib

src = pathlib.Path(r"C:\Users\super\OneDrive\Desktop\bella_game_try3\art\export\rambo-portrait-source.png")
out_png = pathlib.Path(r"C:\Users\super\OneDrive\Desktop\bella_game_try3\art\export\rambo-portrait.png")
out_mod = pathlib.Path(r"C:\Users\super\OneDrive\Desktop\bella_game_try3\src\client\RamboPortraitData.luau")

im = Image.open(src).convert("RGBA")
w, h = im.size
side = int(min(w, h) * 0.92)
left = max(0, (w - side) // 2)
top = max(0, int(h * 0.02))
if top + side > h:
    top = h - side
crop = im.crop((left, top, left + side, top + side)).resize((128, 128), Image.Resampling.LANCZOS)

mask = Image.new("L", (128, 128), 0)
draw = ImageDraw.Draw(mask)
draw.ellipse((1, 1, 126, 126), fill=255)
out = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
out.paste(crop, (0, 0))
out.putalpha(mask)
out.save(out_png, "PNG")
print("wrote", out_png, "bytes", out_png.stat().st_size)

raw = out.tobytes()
b64 = base64.b64encode(raw).decode("ascii")
print("raw", len(raw), "b64", len(b64))

chunks = [b64[i : i + 100] for i in range(0, len(b64), 100)]
parts = ",\n\t".join(f'"{c}"' for c in chunks)

mod = f"""--!strict
-- Auto-generated circular Rambo face portrait (128x128 RGBA). Do not hand-edit.
-- Source: art/export/rambo-portrait.png

return table.freeze({{
\twidth = 128,
\theight = 128,
\tchunks = table.freeze({{
\t{parts},
\t}}),
}})
"""
out_mod.write_text(mod, encoding="utf-8", newline="\n")
print("wrote", out_mod, "chars", len(mod))
