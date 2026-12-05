"""把大張插圖改成有損壓縮匯入，讓網頁版 (特別是手機) 下載量變小。

用法：先讓 Godot 產生 .import 檔 (godot --headless --path game --import)，
跑這支，再 --import 一次。新增圖片後要重跑。
角色像素圖 (hero/) 與按鈕保持無損。
"""
import glob, os, re

ASSETS = os.path.join(os.path.dirname(__file__), "..", "game", "assets")
QUALITY = {"bg": 0.82, "story": 0.82, "ending": 0.82, "meme": 0.9, "shawarma": 0.85,
           "props": 0.85, "mob": 0.88, "landmarks": 0.85, "fx": 0.82}

changed = 0
for folder, q in QUALITY.items():
    for path in glob.glob(os.path.join(ASSETS, folder, "*.png.import")):
        s = open(path, encoding="utf-8", newline="").read()
        new = re.sub(r"compress/mode=\d", "compress/mode=1", s)
        new = re.sub(r"compress/lossy_quality=[\d.]+", "compress/lossy_quality=%s" % q, new)
        if new != s:
            open(path, "w", encoding="utf-8", newline="").write(new)
            changed += 1
print("改成有損壓縮：%d 張" % changed)

# 音效用 QOA 壓縮
snd = 0
for path in glob.glob(os.path.join(ASSETS, "sfx_*.wav.import")):
    s = open(path, encoding="utf-8", newline="").read()
    new = re.sub(r"compress/mode=\d", "compress/mode=2", s)
    if new != s:
        open(path, "w", encoding="utf-8", newline="").write(new)
        snd += 1
print("音效改壓縮：%d 個" % snd)
