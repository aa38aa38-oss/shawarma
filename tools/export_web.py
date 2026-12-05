#!/usr/bin/env python3
"""匯出網頁版 (取代直接呼叫 godot --export-release)：

  1. 主包 index.pck + 第二包 extra.pck (第一段用不到的素材)
  2. 開機圖換回壓小的版本
  3. 在 index.html 寫入各大檔的版本碼，讓手機快取住，第二次開不用重新下載

  python tools/export_web.py
"""
import hashlib, os, shutil, subprocess, sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
GAME = os.path.join(ROOT, "game")
DOCS = os.path.join(ROOT, "docs")
GODOT = os.environ.get("GODOT", "C:/Users/aa37a/tools/godot-4.3/Godot_v4.3-stable_win64_console.exe")


def godot(*args):
    r = subprocess.run([GODOT, "--headless", "--path", GAME, *args], capture_output=True, text=True, encoding="utf-8", errors="replace")
    bad = [l for l in (r.stdout + r.stderr).splitlines() if "SCRIPT ERROR" in l or "Parse Error" in l or "Export failed" in l]
    if r.returncode != 0 or bad:
        print(r.stdout[-3000:], r.stderr[-3000:])
        sys.exit("匯出失敗")


godot("--export-release", "Web", "../docs/index.html")
godot("--export-pack", "Extra", "../docs/extra.pck")
shutil.copyfile(os.path.join(GAME, "assets", "splash.png"), os.path.join(DOCS, "index.png"))

build = {}
for name in ["index.wasm", "index.pck", "extra.pck"]:
    with open(os.path.join(DOCS, name), "rb") as f:
        build[name] = hashlib.sha256(f.read()).hexdigest()[:12]
tag = "<script>window.__build={%s};window.__extraUrl='extra.pck?h=%s';</script>\n</head>" % (
    ",".join("'%s':'%s'" % kv for kv in build.items()), build["extra.pck"])
path = os.path.join(DOCS, "index.html")
html = open(path, encoding="utf-8").read()
assert "</head>" in html
open(path, "w", encoding="utf-8", newline="\n").write(html.replace("</head>", tag, 1))
for name in ["index.wasm", "index.pck", "extra.pck", "index.png"]:
    print(name, os.path.getsize(os.path.join(DOCS, name)) // 1024, "KB")
