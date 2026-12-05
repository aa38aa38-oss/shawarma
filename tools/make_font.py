#!/usr/bin/env python3
"""把 Noto Sans TC (OFL) 裁成只含遊戲用到的字 (網頁版才不會太大)。

字型路徑可用環境變數 SHAWARMA_FONT 指定，預設用 Windows 內建的 NotoSansTC-VF.ttf。
"""
import os, string
from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer
ROOT = os.path.join(os.path.dirname(__file__), "..")
src = "".join(open(os.path.join(ROOT, "game/scripts", f), encoding="utf-8").read() for f in os.listdir(os.path.join(ROOT, "game/scripts")) if f.endswith(".gd"))
chars = set(string.printable) | {c for c in src if ord(c) > 127} | set("←→↑↓！？…「」：，。、%")
font = TTFont(os.environ.get("SHAWARMA_FONT", "C:/Windows/Fonts/NotoSansTC-VF.ttf"))
if "fvar" in font:
    font = instancer.instantiateVariableFont(font, {"wght": 700})
opts = subset.Options()
opts.layout_features = ["*"]
sub = subset.Subsetter(opts)
sub.populate(text="".join(sorted(chars)))
sub.subset(font)
out = os.path.join(ROOT, "game/assets/font.ttf")
font.save(out)
print(len(chars), "chars ->", os.path.getsize(out), "bytes")
