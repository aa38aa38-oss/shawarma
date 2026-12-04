# 沙威瑪斬 (Shawarma Slash) — 給 Claude 的專案說明

這個專案原本在雲端工作階段開發，現在搬到使用者的 Windows 電腦：
`C:\Users\aa37a\Downloads\shawarma`。接下來要「大改特改」，並用使用者 Chrome 裡的 Gemini 生圖。

## 遊戲概念（使用者的設計）

- 2D 動作，風格參考洛克人 X4。主角是傑洛造型的柯基狗、拿綠色光劍（來自使用者的 kiwi-Legend 專案）。
- 敵人是會自轉、會自己長肉的沙威瑪。內心是「沙威核」。砍肉速度要大於長肉速度，砍光肉露出沙威核後打爆它。
- 用 2D 偽 3D 讓主角能繞著沙威瑪「六面」砍（沒有 3D 模型）。
- 一關有很多根沙威瑪依序上場，最後是 BOSS；每根不要砍太久（約 6～10 秒）。
- 要能用 GitHub Pages 網址直接玩（手機也要能玩，有觸控按鈕）。

## 技術

- 引擎：**Godot 4.3**（GL Compatibility），網頁匯出用 *no-threads* 模板（GitHub Pages 不需要特殊 header）。
- `game/` Godot 專案；`docs/` 匯出的網頁版（GitHub Pages 從 `/docs` 發佈）。
- `game/scripts/main.gd`：流程、主角、繪圖、特效、HUD、開場故事、自動遊玩 bot。
- `game/scripts/shawarma.gd`：一根沙威瑪（24 直條 × 4～6 列肉格子、生長、被砍、投影 `pp()`）。
- 偽 3D：每一直條角度 a → 螢幕 x = cx + r·sin(a)，明暗 cos(a)。肉貼圖是「攤平的圓柱表面」，每直條貼對應的 u 範圍。
- **注意：** Godot 4.3 的 `draw_primitive` 連續呼叫會沿用第一張貼圖，貼圖四邊形一律用 `RenderingServer.canvas_item_add_triangle_array`（見 `_quad_tex`）。
- 中文字型是文泉驛正黑的子集 (`game/assets/font.ttf`)；**改了畫面上的中文字要跑 `python3 tools/make_font.py`**（它掃描 `game/scripts/*.gd` 裡用到的字）。在 Windows 上沒有文泉驛字型時，改用任何 OFL/GPL 授權的中文字型（例如 Noto Sans TC）並修改 make_font.py 的路徑。

## 美術流程

- 原始圖放 `art_src/`，跑 `python3 tools/import_art.py` 轉成 `game/assets/` 與 `game/assets/art.json`。
  - 主角：`art_src/hero/<動作>.png`，洋紅 #FF00FF 背景會自動去背；一張圖可橫排多格，會自動切開、找腳底對齊。
  - 動作：idle, run, jump, fall, slash1, slash2, slash3, upslash, dash, hurt, die, win（缺的會自動替代）。
  - 沙威瑪：`art_src/shawarma/meat_surface.png`、`meat_raw.png`、`core.png`（攤平、左右無縫）。
  - 開場故事：`art_src/story/story_1.png`～`story_4.png`（16:9）。
- **完整的 Gemini 提示詞在 `ART_GUIDE.md`**；`tools/gemini_art.py` 裡也有故事圖與肉貼圖的英文提示詞可直接複製。
- 使用者要用 **Chrome 裡的 Gemini 網頁 (gemini.google.com) 生圖**（透過 Claude in Chrome），生好下載後放進 `art_src/` 對應檔名。
- 使用者提供過兩張真實沙威瑪照片當參考（直立、一片片薄雞肉疊起來、頂端插檸檬、旁邊有加熱器）；照片沒有放進 repo（有別人的浮水印），需要時請使用者再提供。

## 建置與測試

```
python3 tools/import_art.py
python3 tools/make_font.py
godot --headless --path game --import
godot --headless --path game --export-release "Web" ../docs/index.html
godot --headless --path game --fixed-fps 60 --disable-vsync --quit-after 90000 -- --autoplay   # 電腦自己玩，印出每根沙威瑪花幾秒
```

- 網址加 `?autoplay` 是展示模式。
- 本機測試網頁版：在 `docs/` 開 `python -m http.server 8765`，瀏覽器開 http://localhost:8765。

## 目前平衡（bot 實測）

一般沙威瑪 6～10 秒、BOSS 13～17 秒；三關約 55 / 78 / 94 秒。

## Git

- 主要分支：`claude/quirky-ritchie-b8c5zj`（GitHub Pages 也指向它的 `/docs`）。
- commit 訊息用中文。

## 使用者回饋紀錄（已處理）

1. 沙威瑪太高砍不到 → 變矮、空中斬範圍往上延伸。
2. 光劍特效要帥 → 新月形三層刀光 + 殘影 + 命中閃光。
3. 肉要像真的 → 薄片疊層、凹凸邊緣、蛋形輪廓、頂端檸檬（等 Gemini 正式貼圖）。
4. 背景大樓要跟著沙威瑪轉的方向動 → 已同向且同速，使用者還沒確認。
5. 開場故事圖要用 Gemini 生 → 遊戲裡 4 格故事已做好（目前用遊戲畫面代替），等圖。
