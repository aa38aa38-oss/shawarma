# 末日沙威瑪 (Doomsday Shawarma，舊名「沙威瑪斬」) — 給 Claude 的專案說明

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
- **注意：** Godot 4.3 的 `draw_primitive` 連續呼叫會沿用第一張貼圖，貼圖一律走批次：`_b_tex`／`_b_slab`／`_b_ellipse` 收集頂點，`_b_flush` 一次送出（貼圖拼在 `_build_atlas` 的大圖裡）。
- **效能：** 不要一塊一次 `canvas_item_add_triangle_array`、`draw_circle`、`draw_colored_polygon`（網頁會嚴重掉幀）；圓點用 `_ellipse`／`_dot`。文字要彈跳用 `_text` 的 `sc` 參數縮放，不要每幀換字級。
- 中文字型是文泉驛正黑的子集 (`game/assets/font.ttf`)；**改了畫面上的中文字要跑 `python3 tools/make_font.py`**（它掃描 `game/scripts/*.gd` 裡用到的字）。在 Windows 上沒有文泉驛字型時，改用任何 OFL/GPL 授權的中文字型（例如 Noto Sans TC）並修改 make_font.py 的路徑。

## 美術流程

- 原始圖放 `art_src/`，跑 `python3 tools/import_art.py` 轉成 `game/assets/` 與 `game/assets/art.json`。
  - 主角：`art_src/hero/<動作>.png`，洋紅 #FF00FF 背景會自動去背；一張圖可橫排多格，會自動切開、找腳底對齊。
  - 動作：idle, run, jump, fall, slash1, slash2, slash3, upslash, dash, hurt, die, win（缺的會自動替代）。
  - 沙威瑪：`art_src/shawarma/meat_surface.png`、`meat_raw.png`、`core.png`（攤平、左右無縫）。
  - 開場故事：`art_src/story/story_1`～`story_6`（16:9，png/jpg）。
  - 招式特效：`art_src/fx/fire|ice|thunder|wind`（純黑底，遊戲裡加亮疊上去）。
  - 黏在一起的 sprite sheet 用 `art_src/hero/config.json` 指定 `"frames"` 格數。
- **完整的 Gemini 提示詞在 `ART_GUIDE.md`**；`tools/gemini_art.py` 裡也有故事圖與肉貼圖的英文提示詞可直接複製。
- 使用者要用 **Chrome 裡的 Gemini 網頁 (gemini.google.com) 生圖**（透過 Claude in Chrome），生好下載後放進 `art_src/` 對應檔名。
- 使用者提供過兩張真實沙威瑪照片當參考（直立、一片片薄雞肉疊起來、頂端插檸檬、旁邊有加熱器）；照片沒有放進 repo（有別人的浮水印），需要時請使用者再提供。

## 建置與測試

```
python3 tools/import_art.py
python3 tools/make_sfx.py     # 打擊音效、警報、地鳴 (改了才需要跑)
python3 tools/make_font.py
godot --headless --path game --import
godot --headless --path game --export-release "Web" ../docs/index.html
godot --headless --path game --fixed-fps 60 --disable-vsync --quit-after 90000 -- --autoplay   # 電腦自己玩，印出每根沙威瑪花幾秒
```

- 網址加 `?autoplay` 是展示模式。
- 本機測試網頁版：在 `docs/` 開 `python -m http.server 8765`，瀏覽器開 http://localhost:8765。

## 目前平衡與幀率（2026-12-05 大改版後實測）

- 電腦自己玩：前四段約 17 / 19 / 24 / 22 秒，地球段約 55 秒，合計 140 秒（不含劇情與轉場）。真人會比較久，尚未實測。原本目標約 8 分鐘，使用者要求各段沙威瑪數量減半後不再追這個時間。
- 這台電腦：原生版平均 140～260 FPS（只有載入第一幀約 90ms）；網頁版在內建瀏覽器小視窗穩定 60 FPS。手機未實測。

## 新增的檔案與素材

- `game/scripts/mobs.gd` 飛行小沙威瑪與道具；`game/scripts/earth.gd` 地球決戰與世界地標 `LANDMARKS`。
- 段落設定在 `main.gd` 的 `SEGMENTS`，結局文字在 `ENDING`。
- `art_src/` 的 bg、props、mob、ending、landmarks 都由 `tools/import_art.py` 轉進 `game/assets/`。
- Gemini 洋紅背景圖有時會在上方多出半透明重影，提示詞加上「no reflections, no ghost copies, cel-shaded, crisp outlines」可避免。

## 載入速度與小 BOSS 暴走 (2026-12-05)

- 手機載入曾經很慢：素材包 21MB。大張插圖改有損壓縮匯入後約 6MB。**新增圖片後要跑** `godot --headless --path game --import`、`python tools/compress_assets.py`、再 `--import` 一次 (hero/ 保持無損)。
- 開機畫面 `game/assets/splash.png` 由 `python tools/make_splash.py` 產生；下載百分比寫在 `export_presets.cfg` 的 `html/head_include`。
- 每段最後一根 (`can_rage`) 肉削到開打時的 55% 會暴走：肉暴增一輪、轉更快、長更快、甩肉片打人 (`_start_rage`／`_fling`，肉片可以砍掉)。地球在削穿地表後暴走。
- 開場穿插三張網路流傳的圖 (`art_src/meme/`，有他人浮水印與出處；使用者 2026-12-05 決定直接用原圖，勿裁掉浮水印)。
- 電腦自己玩合計約 158 秒；本機網頁版內建瀏覽器約 59 FPS；原生第 4 段平均 158 FPS。手機幀率未實測。

## 三段版與大招 (2026-12-05)

- **目前只有三段**：夜市入口 → 攤王廣場 (甩肉 BOSS) → 地球 (使用者要求從 5 段改 3 段；餐車大街、夜市屋頂移除，下面舊紀錄裡的五段已過時)。
- 黃金沙威瑪 (`mobs.gd` 的 `gold`) 在天上亂飛，碰到或砍到算吃到；集 3 個自動發「多重影分身之術」(`ultimate.gd`，本尊 + 11 分身，5 秒，無敵)。
- 音樂：一般 `bgm.wav`、地球段 `music_boss.ogg`、結局 `music_epic.ogg`；後兩首由 `python tools/make_music.py` 合成 (原創)。使用者尚未回饋是否喜歡。
- 手機：`tools/web_head.html` (直式提示、依可視範圍調整畫面、下載百分比)，改完跑 `python tools/set_web_head.py` 再匯出。iPhone 橫式裁切的修正只在模擬尺寸驗證過，待使用者實機確認。
- 十字鍵圖由 `python tools/make_dpad.py` 產生 (舊的 make_assets.py 會蓋掉，勿跑)。
- 網頁版 `draw_primitive` 貼大張背景圖會全黑，轉場用 `draw_polygon`。
- 電腦自己玩合計約 76 秒 (不含劇情與轉場)。

## 開機速度第二輪 (2026-12-05)

- **匯出網頁版改用 `python tools/export_web.py`** (不要直接 `--export-release`)：產生 `index.pck` (約 3.7MB) 與 `extra.pck` (約 2MB，第二、三段與結局素材，`extra.gd` 在背景下載)，並寫入快取版本碼。新增「後面段落才用」的素材要同時加進 `export_presets.cfg` 兩個 preset。
- 大檔用 Cache API 快取 (`tools/web_head.html`)，第二次開啟不重新下載。首次下載約 12MB，其中引擎 wasm 約 8MB；要再變小只能自行編譯精簡版引擎。
- 虛擬搖桿只在打鬥時顯示；手機故事頁右上角有「跳過」鈕。
- 使用者 2026-12-05 實機截圖顯示橫式畫面已完整。

## 第二段只剩 BOSS (2026-12-05)

- 攤王廣場 queue 只有 `boss` (core_hp 48)，`"gift": 3` 開場送 3 個黃金沙威瑪飛到主角身上，直接發大招。
- 黃金沙威瑪同時最多 3 隻 (`mobs.GOLD_MAX`)，約 2 秒補一隻；大招期間吃不到、其他的飛走，結束後約 4 秒再出現。
- 電腦自己玩：第一段約 15 秒、BOSS 約 9～11 秒、合計約 59 秒 (不含劇情與轉場)。

## 大改版企劃（2026-12-05 使用者同意）

- **動作一定要順暢**，不可再卡頓；每次改完量實戰幀率。
- 只有一關：開場故事 → 夜市入口 → 餐車大街（小型飛行沙威瑪）→ 夜市屋頂（高空）→ 攤王 → 地球沙威瑪（地表→地函→地心沙威核）→ 結局。段落之間用「方塊翻轉」大轉向轉場、換前進方向；死掉從該段開頭重來。
- 連續跳不限次數，鏡頭跟著往上。
- 沙威瑪道具：吃到補血；吃到超大型沙威瑪道具命 +1（上限 5）。
- 各段沙威瑪數量減半（使用者 2026-12-05 要求）：4 / 4 / 3 / 3（含 BOSS）。
- 地球段地表有一圈世界地標，轉一圈像環遊世界，上方顯示目前地名。
- 沙威瑪有大小；小型 1～3 刀、飛撲前有警示。
- 畫風：角色像素風；背景與沙威瑪「細緻手繪、有食慾」，台灣夜市攤販／餐車，不要機械感。圖中中文招牌由遊戲字型畫。
- 結局「餅皮新世界」：地球炸裂 → 奇異果抱斷掉的光劍漂流 → 超大餅皮捲起碎片 → 地球重生 → 回夜市老闆問要不要來一份 → 月亮開始自轉。約 6 格。

## 招式（`main.gd` 的 `MOVES`）

X 三連斬、↑+X 炎龍昇天、空中 X 旋月輪、空中 ↓+X 冰牙落、衝刺 X 疾風突、地面 ↓+X 雷震爆（冷卻 3 秒）。

## 本機環境（Windows）

Godot 4.3：`C:/Users/aa37a/tools/godot-4.3/Godot_v4.3-stable_win64_console.exe`；指令用 `python`，不是 `python3`。

## Git

- 主要分支：`claude/quirky-ritchie-b8c5zj`（GitHub Pages 也指向它的 `/docs`）。
- commit 訊息用中文。

## 使用者回饋紀錄（已處理）

- 肉不要噁心：要荒謬可愛（金黃卡通烤肉片、長肉是奶油色），不要紅色生肉、焦黑洞、黏液。
- 主角臉要照原圖（小而銳利的眼神），不要大眼萌系，眼睛也不能糊成黑塊。

1. 沙威瑪太高砍不到 → 變矮、空中斬範圍往上延伸。
2. 光劍特效要帥 → 新月形三層刀光 + 殘影 + 命中閃光。
3. 肉要像真的 → 薄片疊層、凹凸邊緣、蛋形輪廓、頂端檸檬（等 Gemini 正式貼圖）。
4. 背景大樓要跟著沙威瑪轉的方向動 → 已同向且同速，使用者還沒確認。
5. 開場故事圖要用 Gemini 生 → 遊戲裡 4 格故事已做好（目前用遊戲畫面代替），等圖。
