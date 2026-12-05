#!/usr/bin/env python3
"""把 art_src/ 裡的原始圖 (例如 Gemini 生的) 轉成遊戲用的素材。

  python3 tools/import_art.py

主角 art_src/hero/<動作>.png
  - 背景是洋紅色 #FF00FF (或已經是透明 PNG) 都可以，洋紅色會自動去背。
  - 一張圖裡可以橫排好幾格動作 (sprite sheet)，中間留背景空隙就會自動切開。
  - 也可以分開放：slash1_0.png、slash1_1.png ...
  - 自動找腳底位置當作對齊點，所以每格不用精準對齊。

沙威瑪 art_src/shawarma/
  meat_surface.png / meat_raw.png / core.png ：攤平的表面貼圖，左右要能無縫相接。

背景與物件
  art_src/bg/<名稱>.jpg      ：16:9 遠景 (entrance, trucks, roof, plaza, space)
  art_src/props/<名稱>.png   ：洋紅背景單一物件 (stall_a, stall_b, truck_a, truck_b, heater)
  art_src/mob/<名稱>.png     ：洋紅背景 (flyer 面向右, item_food, item_big, earthcore)
  art_src/ending/ending_1~6  ：16:9 結局插圖
  art_src/landmarks/<名稱>.png：洋紅背景的世界地標 (名稱見 game/scripts/earth.gd 的 LANDMARKS)

輸出到 game/assets/hero/、game/assets/shawarma/，以及 game/assets/art.json
"""
import os, re, json, glob
import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC = os.path.join(ROOT, "art_src")
OUT = os.path.join(ROOT, "game", "assets")

# 每個動作在畫面上的高度 (px)：以整張圖去背後的高度為準
HERO_HEIGHT = {
    "idle": 112, "run": 94, "jump": 128, "fall": 128,
    "slash1": 108, "slash2": 108, "slash3": 122, "upslash": 176,
    "dash": 150, "hurt": 112, "die": 110, "win": 120,
    "spin": 146, "icefall": 196, "dashslash": 90, "quake": 188,
}
HERO_FPS = {"idle": 6, "run": 12, "jump": 10, "fall": 10, "dash": 16, "hurt": 10, "die": 6, "win": 6}
# 可以用 art_src/hero/config.json 覆蓋，例如 {"slash3": {"height": 140}}


def key_out(im):
    """洋紅去背 + 去掉邊緣洋紅色溢色"""
    im = im.convert("RGBA")
    a = np.asarray(im).astype(np.float32)
    rgb, alpha = a[..., :3], a[..., 3]
    if alpha.min() < 250:  # 已經有透明背景
        return im
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    # 洋紅程度：R、B 高，G 低
    mag = np.minimum(r, b) - g
    alpha = np.clip(255 - (mag - 60) * 3.0, 0, 255)
    # 去溢色：把偏洋紅的邊緣顏色拉回來
    spill = np.clip(np.minimum(r, b) - g - 20, 0, None)
    rgb[..., 0] -= spill * 0.6
    rgb[..., 2] -= spill * 0.6
    out = np.dstack([np.clip(rgb, 0, 255), alpha]).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def split_frames(im):
    """依透明的直欄空隙切成多格"""
    a = np.asarray(im)[..., 3] > 30
    cols = a.any(axis=0)
    frames, start, gap = [], None, 0
    min_gap = max(6, im.width // 100)
    for x, filled in enumerate(cols):
        if filled:
            if start is None:
                start = x
            gap = 0
        elif start is not None:
            gap += 1
            if gap >= min_gap:
                frames.append((start, x - gap + 1))
                start, gap = None, 0
    if start is not None:
        frames.append((start, len(cols)))
    # 太窄的雜點不要
    frames = [f for f in frames if f[1] - f[0] > im.width * 0.04]
    return [im.crop((x0, 0, x1, im.height)) for x0, x1 in frames] or [im]


def split_n(im, n):
    """指定格數時：在每個等分點附近找像素最少的直欄切開 (格子黏在一起時用)"""
    cnt = (np.asarray(im)[..., 3] > 30).sum(axis=0).astype(np.float32)
    xs = np.where(cnt > 0)[0]
    x0, x1 = xs.min(), xs.max() + 1
    w = (x1 - x0) / n
    cuts = [x0]
    for k in range(1, n):
        c = x0 + k * w
        lo, hi = int(c - w * 0.3), int(c + w * 0.3)
        cuts.append(lo + int(np.argmin(cnt[lo:hi])))
    cuts.append(x1)
    return [im.crop((cuts[i], 0, cuts[i + 1], im.height)) for i in range(n)]


def despeckle(im):
    """拿掉離主體很遠的小雜點 (會害裁切框和腳底對齊點跑掉)"""
    try:
        from scipy import ndimage
    except ImportError:
        return im
    a = np.array(im)
    lab, n = ndimage.label(a[..., 3] > 30, structure=np.ones((3, 3)))
    if n < 2:
        return im
    size = ndimage.sum(np.ones(lab.shape), lab, range(1, n + 1))
    keep = np.isin(lab, np.where(size >= max(40, size.max() * 0.004))[0] + 1)
    a[..., 3][(lab > 0) & ~keep] = 0
    return Image.fromarray(a, "RGBA")


def trim(im):
    im = despeckle(im)
    a = im.split()[3].point(lambda v: 255 if v > 30 else 0)
    bb = a.getbbox()
    return im.crop(bb) if bb else im


def feet_anchor(im):
    """腳底中心：最下面 8% 有像素的地方取平均 x"""
    a = np.asarray(im)[..., 3] > 60
    rows = np.where(a.any(axis=1))[0]
    bottom = rows.max()
    band = a[max(0, bottom - int(im.height * 0.08)): bottom + 1]
    xs = np.where(band.any(axis=0))[0]
    return float(xs.mean() / im.width), float((bottom + 1) / im.height)


def import_hero(meta):
    cfg_path = os.path.join(SRC, "hero", "config.json")
    cfg = json.load(open(cfg_path, encoding="utf-8")) if os.path.exists(cfg_path) else {}
    out_dir = os.path.join(OUT, "hero")
    os.makedirs(out_dir, exist_ok=True)
    for f in glob.glob(os.path.join(out_dir, "*.png")):
        os.remove(f)
    groups = {}
    for path in sorted(glob.glob(os.path.join(SRC, "hero", "*.png")) + sorted(glob.glob(os.path.join(SRC, "hero", "*.jpg")))):
        name = os.path.splitext(os.path.basename(path))[0]
        m = re.match(r"^([a-z0-9]+?)(?:_(\d+))?$", name)
        if not m:
            print("略過 (檔名看不懂):", name)
            continue
        groups.setdefault(m.group(1), []).append(path)
    hero = {}
    for action, paths in groups.items():
        c = cfg.get(action, {})
        frames = []
        for p in paths:
            im = key_out(Image.open(p))
            frames += split_n(im, c["frames"]) if "frames" in c else split_frames(im)
        frames = [trim(f) for f in frames]
        target = c.get("height", HERO_HEIGHT.get(action, 112)) * 2  # 存 2 倍大，遊戲裡縮 0.5
        ref_h = max(f.height for f in frames)  # 同一動作用同一個縮放比例
        scale = target / ref_h
        info = []
        for i, f in enumerate(frames):
            # mul：逐格微調，讓每個動作的頭和身體跟站姿一樣大 (特效不算在身高裡)
            m = c.get("mul", [])
            k = scale * (m[min(i, len(m) - 1)] if m else 1.0)
            f = f.resize((max(1, round(f.width * k)), max(1, round(f.height * k))), Image.LANCZOS)
            ax, ay = feet_anchor(f)
            ax = c.get("ax", ax)
            fn = f"hero/{action}_{i}.png"
            f.save(os.path.join(OUT, fn))
            info.append({"file": fn, "ax": round(ax, 3), "ay": round(ay, 3)})
        hero[action] = {"frames": info, "fps": c.get("fps", HERO_FPS.get(action, 10))}
        print(f"hero {action}: {len(info)} 格")
    meta["hero"] = hero


def import_shawarma(meta):
    out_dir = os.path.join(OUT, "shawarma")
    os.makedirs(out_dir, exist_ok=True)
    for name in ["meat_surface", "meat_raw", "core"]:
        cands = glob.glob(os.path.join(SRC, "shawarma", name + ".*"))
        if not cands:
            print("缺少", name)
            continue
        im = Image.open(cands[0]).convert("RGB")
        # 統一成 1024x400；左右再做一次淡入淡出接縫，避免 Gemini 圖接不起來
        im = im.resize((1024, 400), Image.LANCZOS)
        a = np.asarray(im).astype(np.float32)
        # 無縫化：邊緣 10% 和「左右對調」的圖交叉淡化 (對調後原本的接縫跑到中間，邊緣就連續了)
        rolled = np.roll(a, a.shape[1] // 2, axis=1)
        x = np.arange(a.shape[1]) / (a.shape[1] - 1)
        w = np.clip(np.minimum(x, 1 - x) / 0.1, 0, 1)[None, :, None]
        a = a * w + rolled * (1 - w)
        Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(os.path.join(out_dir, name + ".png"))
        print("shawarma", name)


def import_fx():
    """招式特效：黑底圖，遊戲裡用加亮混合疊上去，所以黑色 = 透明"""
    out_dir = os.path.join(OUT, "fx")
    os.makedirs(out_dir, exist_ok=True)
    for path in sorted(glob.glob(os.path.join(SRC, "fx", "*.*"))):
        name = os.path.splitext(os.path.basename(path))[0]
        a = np.asarray(Image.open(path).convert("RGB")).astype(np.float32)
        a = np.clip((a - 22) * 255 / 233, 0, 255)  # 把不夠黑的底壓成全黑
        yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
        edge = np.minimum(np.minimum(xx, a.shape[1] - 1 - xx) / (a.shape[1] * 0.08), np.minimum(yy, a.shape[0] - 1 - yy) / (a.shape[0] * 0.08))
        a *= np.clip(edge, 0, 1)[..., None]  # 邊緣淡出，才不會看到方框
        im = Image.fromarray(a.astype(np.uint8))
        im.thumbnail((512, 512), Image.LANCZOS)
        im.save(os.path.join(out_dir, name + ".png"))
        print("fx", name, im.size)


def import_story():
    out_dir = os.path.join(OUT, "story")
    os.makedirs(out_dir, exist_ok=True)
    for path in sorted(glob.glob(os.path.join(SRC, "story", "story_*.*"))):
        name = os.path.splitext(os.path.basename(path))[0]
        im = Image.open(path).convert("RGB")
        im.thumbnail((960, 540), Image.LANCZOS)
        im.save(os.path.join(out_dir, name + ".png"))
        print("story", name, im.size)


def import_bg():
    """遠景：縮到畫面高度，左右鏡射接成一條可無限捲動的長圖，壓暗讓前景清楚"""
    out_dir = os.path.join(OUT, "bg")
    os.makedirs(out_dir, exist_ok=True)
    sky = np.array([14, 9, 28], np.float32)
    for path in sorted(glob.glob(os.path.join(SRC, "bg", "*.*"))):
        name = os.path.splitext(os.path.basename(path))[0]
        im = Image.open(path).convert("RGB")
        im = im.resize((round(im.width * 540 / im.height), 540), Image.LANCZOS)
        a = np.asarray(im).astype(np.float32) * 0.8
        fade = np.clip(np.arange(540) / 70.0, 0, 1)[:, None, None]   # 上緣淡進天空色 (往上跳時看得到)
        a = a * fade + sky * (1 - fade)
        a = np.concatenate([a, a[:, ::-1]], axis=1)
        out = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
        out.save(os.path.join(out_dir, name + ".png"))
        print("bg", name, out.size)


def import_cutouts(folder, heights, default_h):
    """洋紅背景的單一物件：去背、裁切、縮到實際會用到的大小"""
    out_dir = os.path.join(OUT, folder)
    os.makedirs(out_dir, exist_ok=True)
    for path in sorted(glob.glob(os.path.join(SRC, folder, "*.*"))):
        name = os.path.splitext(os.path.basename(path))[0]
        im = trim(key_out(Image.open(path)))
        h = heights.get(name, default_h)
        im = im.resize((max(1, round(im.width * h / im.height)), h), Image.LANCZOS)
        im.save(os.path.join(out_dir, name + ".png"))
        print(folder, name, im.size)


def import_stills(folder):
    out_dir = os.path.join(OUT, folder)
    os.makedirs(out_dir, exist_ok=True)
    for path in sorted(glob.glob(os.path.join(SRC, folder, "*.*"))):
        name = os.path.splitext(os.path.basename(path))[0]
        im = Image.open(path).convert("RGB")
        k = max(960 / im.width, 540 / im.height)
        im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
        x, y = (im.width - 960) // 2, (im.height - 540) // 2
        im.crop((x, y, x + 960, y + 540)).save(os.path.join(out_dir, name + ".png"))
        print(folder, name)


def import_meme():
    """網路流傳的沙威瑪圖鑑：原圖照放 (不裁切，保留浮水印與出處)"""
    out_dir = os.path.join(OUT, "meme")
    os.makedirs(out_dir, exist_ok=True)
    for path in sorted(glob.glob(os.path.join(SRC, "meme", "*.*"))):
        name = os.path.splitext(os.path.basename(path))[0]
        Image.open(path).convert("RGB").save(os.path.join(out_dir, name + ".png"))
        print("meme", name)


if __name__ == "__main__":
    meta = {}
    import_hero(meta)
    import_shawarma(meta)
    import_story()
    import_fx()
    import_bg()
    import_cutouts("props", {"heater": 560}, 440)
    import_cutouts("mob", {"earthcore": 360, "flyer": 200, "item_big": 180, "item_food": 120}, 200)
    import_cutouts("landmarks", {}, 260)
    import_stills("ending")
    import_meme()
    json.dump(meta, open(os.path.join(OUT, "art.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("寫入 art.json")
