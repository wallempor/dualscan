#!/usr/bin/env python3
"""Generate the 1024x1024 app icon used by the Xcode asset catalog."""
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "DualScan" / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon-1024.png"

S = 1024

img = Image.new("RGB", (S, S), "#07111E")
top = (6, 17, 30)
bottom = (10, 39, 43)
pixels = img.load()
for y in range(S):
    t = y / (S - 1)
    for x in range(S):
        u = x / (S - 1)
        k = min(1.0, max(0.0, 0.65 * t + 0.35 * u))
        pixels[x, y] = (
            int(top[0] + (bottom[0] - top[0]) * k),
            int(top[1] + (bottom[1] - top[1]) * k),
            int(top[2] + (bottom[2] - top[2]) * k),
        )

glow = Image.new("RGB", (S, S), (0, 0, 0))
ImageDraw.Draw(glow).ellipse((S * 0.18, S * 0.10, S * 0.95, S * 0.88), fill=(10, 58, 50))
glow = glow.filter(ImageFilter.GaussianBlur(S * 0.16))
img = ImageChops.screen(img, glow)

accent = (56, 217, 158)
accent_soft = (40, 160, 122)
paper = (247, 250, 252)
ink = (34, 55, 78)
ink_soft = (110, 135, 160)

shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(shadow).rounded_rectangle(
    (S * 0.27 + 9, S * 0.155 + 13, S * 0.73 + 9, S * 0.845 + 13),
    radius=26,
    fill=(0, 0, 0, 130),
)
shadow = shadow.filter(ImageFilter.GaussianBlur(19))
img = Image.alpha_composite(img.convert("RGBA"), shadow).convert("RGB")
draw = ImageDraw.Draw(img)

left, top_y, right, bottom_y = int(S * 0.27), int(S * 0.155), int(S * 0.73), int(S * 0.845)
draw.rounded_rectangle((left, top_y, right, bottom_y), radius=24, fill=paper)
draw.rounded_rectangle(
    (int(S * 0.33), int(S * 0.245), int(S * 0.48), int(S * 0.278)),
    radius=8,
    fill=accent_soft,
)

lines = [
    (0.33, 0.335, 0.62, 0.352),
    (0.33, 0.385, 0.67, 0.402),
    (0.33, 0.435, 0.60, 0.452),
    (0.33, 0.535, 0.67, 0.552),
    (0.33, 0.585, 0.64, 0.602),
    (0.33, 0.635, 0.56, 0.652),
    (0.33, 0.715, 0.51, 0.732),
]
for x1, y1, x2, y2 in lines:
    draw.rounded_rectangle(
        (int(S * x1), int(S * y1), int(S * x2), int(S * y2)),
        radius=7,
        fill=ink_soft if y1 > 0.5 else ink,
    )

margin = int(S * 0.045)
length = int(S * 0.115)
width = int(S * 0.028)
corners = (
    (left - margin, top_y - margin, 1, 1),
    (right + margin, top_y - margin, -1, 1),
    (left - margin, bottom_y + margin, 1, -1),
    (right + margin, bottom_y + margin, -1, -1),
)
for x, y, dx, dy in corners:
    end_x = x + dx * length
    end_y = y + dy * length
    draw.line((end_x, y, x + dx * width, y), fill=accent, width=width)
    draw.line((x, y, x, end_y), fill=accent, width=width)
    radius = width // 2
    for cx, cy in ((x, y), (end_x, y), (x, end_y)):
        draw.ellipse((cx - radius, cy - radius, cx + radius, cy + radius), fill=accent)

# 右下角的遥控快门按钮
cx, cy, circle_r = int(S * 0.79), int(S * 0.78), int(S * 0.072)
draw.ellipse(
    (cx - circle_r, cy - circle_r, cx + circle_r, cy + circle_r),
    fill=(8, 24, 34),
    outline=accent,
    width=int(S * 0.018),
)
inner_r = int(circle_r * 0.5)
draw.ellipse((cx - inner_r, cy - inner_r, cx + inner_r, cy + inner_r), fill=accent)

OUT.parent.mkdir(parents=True, exist_ok=True)
img.save(OUT, "PNG", optimize=True)
print(f"wrote {OUT} ({OUT.stat().st_size} bytes)")
