"""十字鍵圖 (Game Boy / PS 手把樣式)：上下左右四塊加中心塊，拼起來是一個十字。"""
import os
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "..", "game", "assets")
S, K = 128, 4          # 成品大小、超取樣倍率
R = 26                 # 外側圓角


def arm(direction):
    n = S * K
    im = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # 先畫「上」臂：外側 (上) 圓角，靠中心的一側是平的、不描邊
    d.rounded_rectangle((0, 0, n - 1, n + R * K * 2), R * K, fill=(255, 255, 255, 190))
    d.rounded_rectangle((5 * K, 5 * K, n - 1 - 5 * K, n + R * K * 2), (R - 5) * K, fill=(24, 24, 36, 150))
    c = n / 2
    d.polygon([(c, n * 0.24), (c - n * 0.24, n * 0.64), (c + n * 0.24, n * 0.64)], fill=(255, 255, 255, 235))
    angle = {"up": 0, "left": 90, "down": 180, "right": -90}[direction]
    return im.rotate(angle).resize((S, S), Image.LANCZOS)


for name in ["up", "down", "left", "right"]:
    arm(name).save(os.path.join(OUT, "btn_%s.png" % name))

n = S * K
im = Image.new("RGBA", (n, n), (24, 24, 36, 150))
ImageDraw.Draw(im).ellipse((n * 0.3, n * 0.3, n * 0.7, n * 0.7), fill=(255, 255, 255, 40), outline=(255, 255, 255, 110), width=4 * K)
im.resize((S, S), Image.LANCZOS).save(os.path.join(OUT, "dpad_center.png"))
print("十字鍵完成")
