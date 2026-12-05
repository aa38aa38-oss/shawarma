"""做開機載入畫面 game/assets/splash.png (網頁下載時顯示的那張)。"""
import os
from PIL import Image, ImageDraw, ImageFont, ImageEnhance

ROOT = os.path.join(os.path.dirname(__file__), "..")
FONT = os.environ.get("SHAWARMA_FONT", "C:/Windows/Fonts/NotoSansTC-VF.ttf")
W, H = 720, 405


def font(size):
    f = ImageFont.truetype(FONT, size)
    try:
        f.set_variation_by_name("Black")
    except Exception:
        pass
    return f


im = Image.open(os.path.join(ROOT, "art_src", "story", "story_3.jpg")).convert("RGB")
k = max(W / im.width, H / im.height)
im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
x, y = (im.width - W) // 2, (im.height - H) // 2
im = ImageEnhance.Brightness(im.crop((x, y, x + W, y + H))).enhance(0.6)
d = ImageDraw.Draw(im)


def text(s, cy, size, fill, stroke, scol):
    d.text((W / 2, cy), s, font=font(size), fill=fill, anchor="mm", stroke_width=stroke, stroke_fill=scol)


text("末日沙威瑪", 150, 92, (255, 204, 64), 9, (100, 16, 0))
text("DOOMSDAY  SHAWARMA", 218, 24, (255, 140, 90), 4, (0, 0, 0))
text("沙威瑪加熱中……", 318, 28, (255, 255, 255), 5, (0, 0, 0))
text("手機請橫著拿", 358, 20, (210, 230, 255), 4, (0, 0, 0))
out = os.path.join(ROOT, "game", "assets", "splash.png")
im.quantize(160, method=Image.MEDIANCUT, dither=Image.FLOYDSTEINBERG).save(out, optimize=True)
print(out, os.path.getsize(out) // 1024, "KB")
