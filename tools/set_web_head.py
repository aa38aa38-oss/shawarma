"""把 tools/web_head.html 寫進 game/export_presets.cfg 的 html/head_include。改了 web_head.html 要跑這支再匯出。"""
import os, re

ROOT = os.path.join(os.path.dirname(__file__), "..")
head = open(os.path.join(ROOT, "tools", "web_head.html"), encoding="utf-8").read().replace("\r\n", "\n")
escaped = head.replace("\\", "\\\\").replace('"', '\\"')
path = os.path.join(ROOT, "game", "export_presets.cfg")
s = open(path, encoding="utf-8").read()
s, n = re.subn(r'html/head_include="(?:[^"\\]|\\.)*"', lambda m: 'html/head_include="%s"' % escaped, s, count=1, flags=re.S)
assert n == 1
open(path, "w", encoding="utf-8").write(s)
print("head_include 已更新")
