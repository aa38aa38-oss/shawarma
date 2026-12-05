extends Node2D
## 末日沙威瑪 —— 偽 3D 旋轉沙威瑪 + 2D 動作
##
## 一關 = 一串沙威瑪排隊上場，最後是巨無霸 BOSS。
## 每根沙威瑪：砍光肉 → 沙威核露出 → 打爆 → 下一根滑進來。
## 沙威瑪用「攤平的肉貼圖」貼在一條條直條上，轉起來就是真的在轉。

const DrawerScript := preload("res://scripts/drawer.gd")
const ShawarmaScript := preload("res://scripts/shawarma.gd")
const MobsScript := preload("res://scripts/mobs.gd")
const EarthScript := preload("res://scripts/earth.gd")
const UltScript := preload("res://scripts/ultimate.gd")
const ExtraScript := preload("res://scripts/extra.gd")
const SKIP_RECT := Rect2(776, 8, 176, 54)    # 手機看故事時的「跳過」鈕
const GOLD_NEED := 3

const W := 960.0
const H := 540.0
const CX := 480.0
const FLOOR_Y := 476.0
const CYL_BOT := 452.0
const NCOL := Shawarma.NCOL
const STEP := Shawarma.STEP
const ROW_H := Shawarma.ROW_H
const ZONE := 70.0        # 主角能自由走動的範圍，超過就繞著沙威瑪轉
const P_HP_MAX := 20.0
const SLASH_DMG := 30.0
const ATTACK_T := 0.2
const QUAKE_CD := 3.0
const DPAD := Vector2(88, 366)       # 十字鍵中心塊的左上角
const DPAD_CELL := 72.0

## 招式 (操作參考洛克人 X4 傑洛：方向鍵 + 攻擊 = 不同招)
## dur 動作時間、hits 判定時間點、dmg 每下傷害倍率、core 每下打沙威核幾點
const MOVES := {
	"rise": {"name": "炎龍昇天！", "anim": "upslash", "dur": 0.46, "hits": [0.04, 0.15, 0.27], "dmg": 0.65, "core": 1, "col": "fire"},
	"spin": {"name": "旋月輪！", "anim": "spin", "dur": 0.40, "hits": [0.03, 0.15, 0.27], "dmg": 0.5, "core": 1, "col": "green"},
	"ice": {"name": "冰牙落！", "anim": "icefall", "dur": 1.5, "hits": [], "dmg": 0.5, "core": 1, "col": "ice"},
	"rush": {"name": "疾風突！", "anim": "dashslash", "dur": 0.34, "hits": [0.03, 0.15], "dmg": 1.0, "core": 1, "col": "wind"},
	"quake": {"name": "雷震爆！", "anim": "quake", "dur": 0.55, "hits": [0.16, 0.32], "dmg": 1.7, "core": 3, "col": "gold"},
}
const BLADE := {
	"green": [Color(0.1, 0.9, 0.35, 0.55), Color(0.4, 1.0, 0.5, 1.0), Color(1, 1, 1, 1)],
	"fire": [Color(0.95, 0.15, 0.02, 0.6), Color(1.0, 0.6, 0.1, 1.0), Color(1, 1, 0.8, 1)],
	"ice": [Color(0.1, 0.35, 1.0, 0.55), Color(0.45, 0.85, 1.0, 1.0), Color(1, 1, 1, 1)],
	"wind": [Color(0.0, 0.7, 0.7, 0.5), Color(0.55, 1.0, 0.85, 1.0), Color(1, 1, 1, 1)],
	"gold": [Color(0.8, 0.4, 0.0, 0.55), Color(1.0, 0.85, 0.2, 1.0), Color(1, 1, 0.9, 1)],
}

## 只有一關，分三段。queue 裡 ":s" 小根、":l" 大根；flyers = 幾秒飛來一隻小沙威瑪 (0 = 沒有)
const SEGMENTS := [
	{"name": "夜市入口", "diff": 1.0, "dir": 1, "bg": "entrance", "cov": 42.0, "flyers": 5.5,
		"queue": ["chicken:s", "chicken", "beef", "beef:l"]},
	{"name": "攤王廣場", "diff": 1.35, "dir": -1, "bg": "plaza", "cov": 87.0, "flyers": 4.0,
		"queue": ["boss"], "gift": GOLD_NEED},
	{"name": "地球沙威瑪", "diff": 1.4, "dir": 1, "bg": "space", "cov": 99.0, "flyers": 4.0, "earth": true,
		"queue": []},
]
const P_LIVES := 2
const LIVES_MAX := 5

## 結局：餅皮新世界 (圖片放 assets/ending/ending_1.png ~ ending_6.png)
const ENDING := [
	{"head": "地球，炸了。", "text": "英雄奇異果抱著斷掉的光劍，漂在宇宙裡。", "sfx": "rumble", "shake": 7.0},
	{"head": "一片寂靜", "text": "「……我是不是砍得太認真了。」", "sfx": "", "shake": 0.0},
	{"head": "就在此時", "text": "一張前所未見的超巨大餅皮，緩緩飄了過來。", "sfx": "slam", "shake": 3.0},
	{"head": "捲起來", "text": "碎片、洋蔥、番茄、蒜味白醬——全部捲進去。", "sfx": "finish", "shake": 8.0},
	{"head": "夜市第三攤", "text": "地球重生了。老闆抬起頭：「少年仔，要不要來一份？」", "sfx": "", "shake": 0.0},
	{"head": "那天晚上", "text": "……月亮，開始自轉了。", "sfx": "siren", "shake": 2.0},
]

## 開場：災難片預告。img = assets/ 底下的圖；cam = 鏡頭運動樣式；
## card = 圖鑑頁 (整張原圖放左邊、字放右邊)，hold = 打完字後停幾秒
const STORY := [
	{"img": "story/story_1", "cam": 0, "head": "西元 2026 年", "text": "這座城市，迎來了最後一個平靜的夜晚。", "sfx": "", "shake": 0.0},
	{"img": "story/story_2", "cam": 1, "head": "晚上 11 點 47 分", "text": "夜市第三攤的沙威瑪，拒絕打烊。", "sfx": "rumble", "shake": 7.0},
	{"img": "meme/endless", "card": true, "hold": 4.0, "head": "永遠切不完", "text": "老闆切了三天三夜。\n肉串，一公分都沒有變細。", "sfx": "slam", "shake": 4.0},
	{"img": "meme/farm", "card": true, "hold": 3.5, "head": "全球新物種？", "text": "郊區驚現沙威瑪養殖場。\n牠們……長出腳了。", "sfx": "siren", "shake": 5.0},
	{"img": "story/story_3", "cam": 2, "head": "72 小時後", "text": "全市百分之八十七的面積，已被沙威瑪覆蓋壟罩。", "sfx": "siren", "shake": 2.0},
	{"img": "story/story_4", "cam": 3, "head": "軍方全面應戰", "text": "「報告指揮官……弟兄們真的吃不下了。」", "sfx": "slam", "shake": 3.0},
	{"img": "meme/anatomy", "card": true, "hold": 8.0, "head": "機密解剖圖", "text": "科學家緊急公開研究成果。\n弱點只有一個：沙威核。", "sfx": "slam", "shake": 3.0},
	{"img": "story/story_5", "cam": 4, "head": "沙威核不毀，肉就不停", "text": "就在人類即將放棄晚餐之際，英雄奇異果，拔出了光劍。", "sfx": "slam", "shake": 3.0},
	{"img": "story/story_6", "cam": 5, "head": "拯救世界", "text": "砍爆所有亂長的沙威瑪。確實破壞沙威核。一根都不能留！", "sfx": "finish", "shake": 9.0},
]
const STORY_TITLE_T := 3.2     # 最後的大標題停多久

## 黑色幽默
const NEWS := [
	"市長呼籲市民保持冷靜，並自備餅皮",
	"氣象局：明日局部地區降下蒜味白醬，請攜帶雨具",
	"房仲：被沙威瑪包住的套房，現在標榜「附伙食」",
	"專家表示沙威瑪不具攻擊性，隨後被沙威瑪壓住受訪",
	"本市減肥中心宣布無限期停業",
	"股市收盤：餅皮類股連續十七根漲停",
	"學生歡呼停課，三小時後表示想吃飯糰",
	"沙威瑪發言人：我們只是想被好好吃完",
	"衛生局提醒：掉在地上超過三秒的沙威瑪視同建築物",
	"最後一位素食者呼籲大家看看他有多先見之明",
]
const CORE_LINES := ["我只是想被吃完……", "再讓我長一層就好", "你砍的是別人的宵夜！", "老闆說不能浪費食物", "加辣嗎？加辣嗎？", "我還有房貸要長"]
const EPITAPHS := ["「來世想當飯糰」", "「記得……加醬……」", "「老闆，我下班了」", "「至少我很大根」", "「我不後悔長這麼胖」"]
const GIRTH_LINES := ["它又胖了一圈", "它沒有打算停下來", "已超出建築法規"]
const SLASH_WORDS := ["唰！", "削！", "嚓！", "啪沙！", "片！"]
const GAMEOVER_LINES := ["你被熱情款待到動彈不得。", "遺言是：「不用加大，謝謝。」", "沙威瑪表示：歡迎再度光臨。"]

const ANIM_FALLBACK := {
	"run": "idle", "fall": "jump", "jump": "idle", "slash2": "slash1", "slash3": "slash1", "slash1": "idle",
	"upslash": "jump", "hurt": "idle", "win": "idle", "dash": "run", "die": "idle",
	"spin": "slash1", "icefall": "fall", "dashslash": "slash1", "quake": "slash1",
}

var font: Font
var anims := {}           # action -> {"frames": [{tex, ax, ay}], "fps"}
var meat_tex: Texture2D
var raw_tex: Texture2D
var core_tex: Texture2D
var sfx := {}
var bgm: AudioStreamPlayer

var world: Node2D
var bg_layer: Node2D
const A_MEAT := 0
const A_RAW := 1
const A_CORE := 2
const A_WHITE := 3
const A_DOT := 4
var atlas_tex: Texture2D
var atlas_uv: Array = []
var dot_tex: Texture2D
var b_pts := PackedVector2Array()
var b_cols := PackedColorArray()
var b_uvs := PackedVector2Array()
var b_idx := PackedInt32Array()
var slab_idx: Array = []
var sfx_pool: Array = []
var sfx_next := 0
var shaw_layer: Node2D
var glow_layer: Node2D
var fx_back: Node2D
var fx_front: Node2D
var fx_add: Node2D
var hud: Node2D
var player_spr: Sprite2D

var state := "title"      # title / story / play / clear / gameover / ending
var story_i := 0
var story_chars := 0.0
var story_imgs: Array = []
var stage := 0
var t := 0.0
var state_t := 0.0
var stage_time := 0.0
var total_time := 0.0
var hitstop := 0.0
var tap := false

var shaw: Shawarma = null
var shaw_idx := 0
var shaw_state := "arrive"  # arrive / fight / explode
var shaw_t := 0.0
var phi := 0.0

var score := 0
var combo := 0
var combo_t := 0.0
var best_combo := 0

var p_pos := Vector2(CX, FLOOR_Y)
var p_vel := Vector2.ZERO
var p_face := 1
var p_floor := true
var p_hp := P_HP_MAX
var p_attack_t := 0.0
var p_attack_cd := 0.0
var p_combo := 0
var p_combo_t := 0.0
var p_move := ""             # 目前招式："" = 一般三連斬
var p_attack_dur := ATTACK_T
var p_hits: Array = []        # 還沒打出的判定時間點
var p_air_rise := true        # 空中只能昇天一次
var p_ice_t := 0.0
var quake_cd := 0.0
var vfx: Array = []           # 大型招式特效 (Gemini 圖，用加亮疊上去)
var vfx_tex := {}
var pillars: Array = []
var blade_col := "green"
var last_move := ["", 0.0]
var p_dash_t := 0.0
var p_dash_cd := 0.0
var p_hurt_t := 0.0
var p_inv_t := 0.0
var anim_key := ""
var anim_t := 0.0
var ghost_t := 0.0

var drops: Array = []
var waves: Array = []
var wave_t := 0.0
var particles: Array = []
var ghosts: Array = []
var arcs: Array = []
var popups: Array = []
var grease_t := 2.0
var steam_t := 0.0
var shake := 0.0
var flash_screen := 0.0
var banner := ""
var banner_sub := ""
var banner_t := 0.0
var sfx_cd := {}
var mobs                       # 飛行小沙威瑪 + 道具
var ult                        # 大招：多重影分身
var p_gold := 0                # 吃到幾個金色沙威瑪
var music := {}
var rotate_t := 0.0
var extra                      # 背景下載的第二包素材
var extra_wait := 0.0
var touch_root: Node2D         # 虛擬搖桿 (只在打鬥時出現)
var skip_req := false
var rotate_wait := false       # 手機還是直的，先暫停
var earth = null               # 最終戰的地球 (其他段落是 null)
var cam_y := 0.0               # 鏡頭高度 (往上跳會跟上去)
var p_lives := P_LIVES
var tex_cache := {}
var story_mode := "intro"      # intro / end
var ending_imgs: Array = []
var turn_i := 0
var slabs: Array = []          # 削下來的肉片
var flung: Array = []          # 暴走時甩出來打人的肉片
var fling_t := 0.0
var pile: Array = []           # 堆在地上的肉片
var cuts: Array = []           # 砍過的白色斬線
var slab_shapes: Array = []
var zoom := 0.0                # 鏡頭打擊推近
var slow_t := 0.0              # 斬殺慢動作
var big_t := 0.0               # 「斬！」大字
var carved := 0.0              # 削下來的肉 (公斤)
var coverage := 31.0           # 全市沙威瑪覆蓋率 %
var news_x := 0.0
var news_i := 0
var core_line := ""
var girth_step := 0
var over_line := ""
var story_hold := 0.0
var word_n := 0

var autoplay := false   # 測試用：--autoplay 或網址 ?autoplay 讓電腦自己玩
var bot_t := 0.0
var log_t := 0.0


# ==================================================================
# 初始化
# ==================================================================
func _ready() -> void:
	randomize()
	_setup_input()
	font = load("res://assets/font.ttf")
	_load_art()
	for n in ["slash", "hit", "jump", "hurt", "boom", "core", "splat", "dash", "slice", "heavy", "finish", "siren", "rumble", "slam"]:
		sfx[n] = load("res://assets/sfx_%s.wav" % n)

	for k in 16:
		var ap := AudioStreamPlayer.new()
		add_child(ap)
		sfx_pool.append(ap)

	world = Node2D.new()
	add_child(world)
	bg_layer = _make_drawer(world, _draw_bg)
	shaw_layer = _make_drawer(world, _draw_shawarma)
	glow_layer = _make_drawer(world, _draw_glow)
	glow_layer.material = _add_material()
	fx_back = _make_drawer(world, _draw_fx_back)
	player_spr = Sprite2D.new()
	player_spr.centered = false
	player_spr.scale = Vector2(0.5, 0.5)
	world.add_child(player_spr)
	fx_front = _make_drawer(world, _draw_fx_front)
	fx_add = _make_drawer(world, _draw_fx_add)
	fx_add.material = _add_material()

	var hud_cl := CanvasLayer.new()
	hud_cl.layer = 5
	add_child(hud_cl)
	hud = _make_drawer(hud_cl, _draw_hud)
	_setup_touch()

	bgm = AudioStreamPlayer.new()
	music = {"main": load("res://assets/bgm.ogg")}
	bgm.stream = music["main"]
	bgm.volume_db = -9.0
	add_child(bgm)
	bgm.finished.connect(bgm.play)

	for k in 6:
		var shp := _make_slab_shape()
		slab_shapes.append(shp)
		slab_idx.append(Geometry2D.triangulate_polygon(shp))
	_build_atlas()
	mobs = MobsScript.new(self)
	ult = UltScript.new(self)
	# 開場就把圖全部載好，遊戲中途才不會頓一下
	for n in ["bg/entrance", "props/stall_a", "props/stall_b", "props/truck_a", "props/truck_b",
			"props/heater", "mob/flyer", "mob/item_food", "mob/item_big"]:
		tex_opt(n)
	extra = ExtraScript.new()      # 後面段落的圖和音樂在背景載入
	add_child(extra)
	extra.setup(self)
	news_x = W
	news_i = randi() % NEWS.size()
	autoplay = "--autoplay" in OS.get_cmdline_user_args()
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("window.location.search", true)
		autoplay = autoplay or (q is String and "autoplay" in q)
	_to_title()


func _load_art() -> void:
	for n in ["fire", "ice", "thunder", "wind"]:
		var fp := "res://assets/fx/%s.png" % n
		if ResourceLoader.exists(fp):
			vfx_tex[n] = load(fp)
	meat_tex = load("res://assets/shawarma/meat_surface.png")
	raw_tex = load("res://assets/shawarma/meat_raw.png")
	core_tex = load("res://assets/shawarma/core.png")
	for page in STORY:
		story_imgs.append(tex_opt(String(page["img"])))
	ending_imgs.resize(ENDING.size())      # 由 extra.gd 載入
	var f := FileAccess.open("res://assets/art.json", FileAccess.READ)
	var data: Dictionary = JSON.parse_string(f.get_as_text())
	var hero: Dictionary = data["hero"]
	for action in hero:
		var a: Dictionary = hero[action]
		var frames: Array = []
		for fr in a["frames"]:
			frames.append({"tex": load("res://assets/" + String(fr["file"])), "ax": float(fr["ax"]), "ay": float(fr["ay"])})
		anims[action] = {"frames": frames, "fps": float(a["fps"])}


func tex_opt(n: String) -> Texture2D:
	if not tex_cache.has(n):
		var p := "res://assets/%s.png" % n
		tex_cache[n] = load(p) if ResourceLoader.exists(p) else null
	return tex_cache[n]


func floor_at(x: float) -> float:
	return earth.floor_at(x) if earth else FLOOR_Y


func _add_material() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m


func _make_drawer(parent: Node, f: Callable) -> Node2D:
	var d: Node2D = DrawerScript.new()
	d.fn = f
	parent.add_child(d)
	return d


func _setup_input() -> void:
	_bind("move_left", [KEY_LEFT, KEY_A], [JOY_BUTTON_DPAD_LEFT])
	_bind("move_right", [KEY_RIGHT, KEY_D], [JOY_BUTTON_DPAD_RIGHT])
	_bind("up", [KEY_UP, KEY_W], [JOY_BUTTON_DPAD_UP])
	_bind("down", [KEY_DOWN, KEY_S], [JOY_BUTTON_DPAD_DOWN])
	_bind("jump", [KEY_Z, KEY_SPACE, KEY_K], [JOY_BUTTON_A])
	_bind("attack", [KEY_X, KEY_J], [JOY_BUTTON_X])
	_bind("dash", [KEY_C, KEY_L, KEY_SHIFT], [JOY_BUTTON_B, JOY_BUTTON_RIGHT_SHOULDER])
	_bind("start", [KEY_ENTER, KEY_KP_ENTER], [JOY_BUTTON_START])


func _bind(action: String, keys: Array, joys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	for b in joys:
		var j := InputEventJoypadButton.new()
		j.button_index = b
		InputMap.action_add_event(action, j)


func _setup_touch() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	touch_root = Node2D.new()
	layer.add_child(touch_root)
	if DisplayServer.is_touchscreen_available():
		var mid := Sprite2D.new()
		mid.texture = load("res://assets/dpad_center.png")
		mid.centered = false
		mid.position = DPAD
		mid.scale = Vector2.ONE * (DPAD_CELL / 128.0)
		touch_root.add_child(mid)
	var defs := [
		["left", "move_left", Vector2(DPAD.x - DPAD_CELL, DPAD.y)],
		["right", "move_right", Vector2(DPAD.x + DPAD_CELL, DPAD.y)],
		["up", "up", Vector2(DPAD.x, DPAD.y - DPAD_CELL)],
		["down", "down", Vector2(DPAD.x, DPAD.y + DPAD_CELL)],
		["attack", "attack", Vector2(728, 424)],
		["jump", "jump", Vector2(838, 424)],
		["dash", "dash", Vector2(838, 316)],
	]
	for d in defs:
		var b := TouchScreenButton.new()
		b.texture_normal = load("res://assets/btn_%s.png" % d[0])
		b.action = d[1]
		b.position = d[2]
		b.scale = Vector2.ONE * (DPAD_CELL / 128.0 if String(d[1]) in ["move_left", "move_right", "up", "down"] else 0.8)
		b.passby_press = true
		b.visibility_mode = TouchScreenButton.VISIBILITY_TOUCHSCREEN_ONLY
		touch_root.add_child(b)


func _input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed:
		if state == "story" and SKIP_RECT.has_point(event.position):
			skip_req = true
		else:
			tap = true


# ==================================================================
# 流程
# ==================================================================
func _to_title() -> void:
	bgm.stop()
	ult.clear()
	state = "title"
	state_t = 0.0
	flung.clear()
	slabs.clear()
	pile.clear()
	cuts.clear()
	coverage = 87.0
	earth = null
	cam_y = 0.0
	stage = 0
	mobs.clear()
	shaw = ShawarmaScript.new()
	shaw.setup("beef", 1.0)
	shaw.cx = CX + 120.0
	shaw.spin_speed = 0.6
	phi = 0.0
	p_pos = Vector2(CX - 250, FLOOR_Y)
	p_face = 1
	p_vel = Vector2.ZERO


func _start_game() -> void:
	stage = 0
	p_lives = P_LIVES
	total_time = 0.0
	score = 0
	p_gold = 0
	best_combo = 0
	carved = 0.0
	_start_stage(0)


func _start_stage(s: int) -> void:
	stage = s
	var seg: Dictionary = SEGMENTS[s]
	state = "play"
	state_t = 0.0
	stage_time = 0.0
	drops.clear()
	waves.clear()
	flung.clear()
	slabs.clear()
	pile.clear()
	cuts.clear()
	vfx.clear()
	pillars.clear()
	mobs.clear()
	ult.clear()
	p_move = ""
	p_attack_t = 0.0
	quake_cd = 0.0
	coverage = float(seg["cov"])
	_music("earth" if seg.get("earth", false) else "main")
	cam_y = 0.0
	phi = 0.0
	p_face = int(seg["dir"])
	p_pos = Vector2(CX - 40.0 * p_face, FLOOR_Y)
	p_vel = Vector2.ZERO
	p_hp = P_HP_MAX
	p_inv_t = 0.0
	p_hurt_t = 0.0
	grease_t = 3.0
	wave_t = 4.0
	combo = 0
	if seg.get("earth", false):
		earth = EarthScript.new()
		shaw = null
		shaw_state = "fight"
		shaw_t = 0.0
		p_pos = Vector2(CX, FLOOR_Y - 60.0)
		p_floor = false
		p_inv_t = 2.0
		_banner("最終戰：地球沙威瑪", "整顆地球都是肉。削穿它，破壞地心沙威核！", 3.0)
		_play("siren", -4.0)
		_play("rumble", 0.0)
		shake = 10.0
	else:
		earth = null
		_spawn_shawarma(0)
		if seg.has("gift"):
			p_gold = 0
			mobs.gift_gold(int(seg["gift"]))
			_banner("攤王登場：巨無霸沙威瑪！", "先吃下三個黃金沙威瑪，開砍！", 2.2)
		else:
			_banner("第 %d 段" % (s + 1), "%s　共 %d 根沙威瑪" % [seg["name"], seg["queue"].size()], 2.2)


func _spawn_shawarma(i: int) -> void:
	shaw_idx = i
	var seg: Dictionary = SEGMENTS[stage]
	var spec: PackedStringArray = String(seg["queue"][i]).split(":")
	shaw = ShawarmaScript.new()
	shaw.setup(spec[0], float(seg["diff"]), spec[1] if spec.size() > 1 else "")
	shaw.cx = CX + 720.0 * int(seg["dir"])
	shaw.can_rage = i == seg["queue"].size() - 1
	flung.clear()
	shaw_state = "arrive"
	shaw_t = 0.0
	girth_step = 0
	waves.clear()
	if shaw.is_boss:
		_banner("攤王登場！", shaw.title, 2.0)
		shake = 6.0
	elif spec[0] == "tower":
		_banner("通天沙威瑪！", "一直跳上去砍！", 1.6)


func _banner(a: String, b: String = "", d: float = 2.0) -> void:
	banner = a
	banner_sub = b
	banner_t = d


## 換背景音樂；同一首正在播就不重來
func load_extra_audio() -> void:
	for pair in [["earth", "res://assets/music_boss.ogg"], ["ending", "res://assets/music_epic.ogg"]]:
		if ResourceLoader.exists(pair[1]):
			music[pair[0]] = load(pair[1])


func _music(n: String) -> void:
	if not music.has(n):
		n = "main"
	if bgm.playing and bgm.stream == music[n]:
		return
	bgm.stop()
	bgm.stream = music[n]
	bgm.volume_db = -9.0 if n == "main" else -6.0
	bgm.play()


func _play(n: String, vol := 0.0, pitch := 1.0, cd := 0.0) -> void:
	if cd > 0.0:
		if float(sfx_cd.get(n, 0.0)) > t:
			return
		sfx_cd[n] = t + cd
	var p: AudioStreamPlayer = sfx_pool[sfx_next]
	sfx_next = (sfx_next + 1) % sfx_pool.size()
	p.stream = sfx[n]
	p.volume_db = vol
	p.pitch_scale = pitch
	p.play()


# ==================================================================
# 主迴圈
# ==================================================================
func _process(delta: float) -> void:
	if OS.has_feature("web"):
		rotate_t -= delta
		if rotate_t <= 0.0:
			rotate_t = 0.25
			rotate_wait = JavaScriptBridge.eval("window.__rotateWait === true", true) == true
		if rotate_wait:
			tap = false
			return
	var dt := minf(delta, 1.0 / 20.0)
	t += dt
	banner_t -= dt
	flash_screen -= dt
	big_t -= dt
	zoom = move_toward(zoom, 0.0, dt * 0.22)
	_update_news(dt)
	if autoplay:
		_bot(dt)
	var confirm := Input.is_action_just_pressed("start") or Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("jump") or tap
	tap = false

	_update_camera(dt)
	if hitstop > 0.0:
		hitstop -= dt
	else:
		var real_dt := dt
		if slow_t > 0.0:
			slow_t -= real_dt
			dt *= 0.5
		state_t += dt
		match state:
			"title":
				shaw.update(dt)
				shaw.events.clear()
				_meat_fx(dt)
				if confirm:
					bgm.stop()
					story_mode = "intro"
					state = "story"
					_story_page(0)
			"story":
				_update_story(dt, confirm)
			"play":
				stage_time += dt
				_update_play(dt)
			"clear":
				_update_player(dt)
				mobs.update(dt, 0.0, false)
				if state_t > 2.4 and not extra.ready_ok and extra_wait < 25.0:
					extra_wait += dt
					_banner("下一段加熱中……", "網路比較慢，請稍等一下", 0.5)
				elif state_t > 2.4:
					state = "turn"
					state_t = 0.0
					turn_i = stage + 1
					_play("dash", 0.0, 0.5)
					_play("rumble", -8.0, 1.6)
			"turn":
				if state_t > 1.9:
					_start_stage(turn_i)
			"boom":
				_update_boom(dt)
			"gameover":
				if shaw:
					shaw.update(dt)
					shaw.events.clear()
				p_vel.y += 1500.0 * dt
				p_pos.y = minf(floor_at(p_pos.x), p_pos.y + p_vel.y * dt)
				if state_t > 1.2 and confirm:
					score = int(score * 0.5)
					p_lives = P_LIVES
					_start_stage(stage)
			"ending":
				if state_t > 2.0 and confirm:
					_to_title()
		_update_fx(dt)

	shake = maxf(0.0, shake - dt * 30.0)
	var jolt := Vector2(randf_range(-shake, shake), randf_range(-shake, shake)) if shake > 0.0 else Vector2.ZERO
	world.scale = Vector2.ONE * (1.0 + zoom)
	world.position = jolt - Vector2(0.0, cam_y) * (1.0 + zoom) - Vector2(CX, 340.0) * zoom
	touch_root.visible = state == "play" or state == "clear" or state == "turn" or state == "gameover"
	_update_player_sprite(dt)
	# 標題與開場故事整個蓋住戰場，底下就不用畫了
	world.visible = state != "title" and state != "story" and state != "turn" and state != "ending"
	if world.visible:
		for n in [bg_layer, shaw_layer, glow_layer, fx_back, fx_front, fx_add]:
			n.queue_redraw()
	hud.queue_redraw()


func _update_camera(dt: float) -> void:
	var want := 0.0
	if state != "title":
		want = minf(0.0, p_pos.y - 270.0)
		if earth:
			# 地球段：鏡頭往下看，地面抬到畫面中下方 (越接近地心抬越高)，跳高時照樣跟上去
			var ground: float = EarthScript.CY - EarthScript.RADII[mini(earth.layer, 2)]
			want = minf(ground - (300.0 if earth.layer >= 2 else 345.0), p_pos.y - 230.0)
	cam_y = lerpf(cam_y, want, 1.0 - exp(-dt * 8.0))


func _pages() -> Array:
	return STORY if story_mode == "intro" else ENDING


func _story_page(i: int) -> void:
	if i == 0:
		skip_req = false
	story_i = i
	story_chars = 0.0
	story_hold = 0.0
	state_t = 0.0
	if i >= _pages().size():
		# 大標題砸下來
		shake = 16.0
		flash_screen = 0.2
		_play("slam", 2.0)
		return
	var page: Dictionary = _pages()[i]
	shake = float(page["shake"])
	if String(page["sfx"]) != "":
		_play(String(page["sfx"]), -2.0)
	else:
		_play("slam", -8.0, 0.8)


func _update_story(dt: float, confirm: bool) -> void:
	if skip_req or Input.is_action_just_pressed("dash"):
		skip_req = false
		_story_done()
		return
	if story_i >= _pages().size():
		if state_t > STORY_TITLE_T or (confirm and state_t > 0.8):
			_story_done()
		return
	var page: Dictionary = _pages()[story_i]
	var txt: String = page["text"]
	if state_t > 0.5:
		story_chars += dt * 18.0
	if float(page["shake"]) >= 7.0 and state_t < 2.0:
		shake = maxf(shake, 3.0)
	if story_chars >= txt.length():
		story_hold += dt
	if confirm and state_t > 0.25:
		if story_chars < txt.length():
			story_chars = txt.length()
		else:
			_story_page(story_i + 1)
	elif story_hold > float(page.get("hold", 2.6)):
		_story_page(story_i + 1)


func _story_done() -> void:
	if story_mode == "intro":
		_start_game()
	else:
		state = "ending"
		state_t = 0.0


func _update_news(dt: float) -> void:
	news_x -= 85.0 * dt
	var w := font.get_string_size("【SNN 快訊】" + NEWS[news_i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	if news_x < -w:
		news_x = W
		news_i = (news_i + 1) % NEWS.size()


func _update_play(dt: float) -> void:
	_update_player(dt)
	coverage = minf(99.9, coverage + dt * 0.22)
	combo_t -= dt
	if combo_t <= 0.0:
		combo = 0
	shaw_t += dt

	mobs.update(dt, float(SEGMENTS[stage]["flyers"]), shaw_state == "fight")
	if state != "play":
		return
	ult.update(dt)
	if state != "play":
		return
	if earth:
		_update_earth(dt)
	else:
		_update_shawarma(dt)
		if state != "play":
			return

	# 震波
	for w in waves:
		w["x"] += float(w["dir"]) * 330.0 * dt
		if p_pos.y > floor_at(p_pos.x) - 24.0 and absf(float(w["x"]) - p_pos.x) < 20.0:
			_hurt(2.0 if earth else 3.0, float(w["x"]) - float(w["dir"]) * 10.0)
	waves = waves.filter(func(w): return float(w["x"]) > -40.0 and float(w["x"]) < W + 40.0)

	_update_flung(dt)
	if state != "play":
		return

	# 熱油滴
	if shaw_state == "fight" and shaw:
		grease_t -= dt
		if grease_t <= 0.0:
			grease_t = shaw.grease * randf_range(0.7, 1.3)
			drops.append({"x": shaw.cx + randf_range(-0.8, 0.8) * shaw.r_max, "y": shaw.top - 4.0, "vy": 0.0, "warn": 0.7})
	for d in drops:
		if float(d["warn"]) > 0.0:
			d["warn"] = float(d["warn"]) - dt
			continue
		d["vy"] = float(d["vy"]) + 900.0 * dt
		d["y"] = float(d["y"]) + float(d["vy"]) * dt
		var dp := Vector2(float(d["x"]), float(d["y"]))
		if dp.distance_to(p_pos + Vector2(0, -50)) < 30.0:
			_hurt(2.0, dp.x)
			d["dead"] = true
		elif dp.y >= floor_at(dp.x):
			d["dead"] = true
			for k in 6:
				_particle("juice", Vector2(dp.x, floor_at(dp.x)), Vector2(randf_range(-120, 120), randf_range(-200, -60)), Color(1.0, 0.75, 0.2), 3.0, 0.4)
			_play("splat", -12.0, randf_range(0.9, 1.2), 0.1)
	drops = drops.filter(func(d): return not d.has("dead"))


## 一般段落：一根沙威瑪
func _update_shawarma(dt: float) -> void:
	match shaw_state:
		"arrive":
			# 沙威瑪從右邊沿著烤爐軌道滑進來
			var k := clampf(shaw_t / 0.45, 0.0, 1.0)
			shaw.cx = CX + 720.0 * pow(1.0 - k, 3.0) * int(SEGMENTS[stage]["dir"])
			shaw.update(dt)
			shaw.events.clear()
			if k >= 1.0:
				shaw_state = "fight"
				shaw_t = 0.0
				shake = 3.0
				shaw.rage_from = shaw.ratio()
				_play("splat", -6.0, 0.5)
		"fight":
			shaw.update(dt)
			_handle_events()
			_meat_fx(dt)
			var step := int((shaw.girth - 1.0) / 0.09)
			if step > girth_step and not shaw.core_phase:
				girth_step = step
				_popup(GIRTH_LINES[mini(step - 1, GIRTH_LINES.size() - 1)], Vector2(shaw.cx, shaw.top - 44), Color(1.0, 0.7, 0.35), 22)
				shaw.punch(1.0 if randf() < 0.5 else -1.0, 240.0)
				shake = maxf(shake, 4.0)
				_play("rumble", -10.0, 1.5)
			if shaw.can_rage and not shaw.rage and not shaw.core_phase and shaw.ratio() < shaw.rage_from * 0.55:
				_start_rage()
			if shaw.rage and not shaw.core_phase:
				fling_t -= dt
				if fling_t <= 0.0:
					fling_t = 1.25 if shaw.is_boss else 1.5
					_fling(3 if shaw.is_boss else 2)
			if not shaw.core_phase:
				if shaw.ratio() < (0.11 if shaw.nrow > 7 else 0.06):
					_burn_scraps()
					_enter_core()
			else:
				shaw.core_t -= dt
				if shaw.is_boss:
					wave_t -= dt
					if wave_t <= 0.0:
						wave_t = 1.9
						waves.append({"x": CX - shaw.r_core, "dir": -1.0})
						waves.append({"x": CX + shaw.r_core, "dir": 1.0})
						_play("splat", -4.0, 0.6)
				if shaw.core_t <= 0.0:
					shaw.core_phase = false
					waves.clear()
					for i in shaw.meat.size():
						shaw.meat[i] = 30.0
						shaw.fresh[i] = 1.0
						shaw.bulge[i] = 1.0
					shaw.girth_bonus += 0.08
					shaw.punch(1.0, 420.0)
					_banner("肉又長回來了！", "而且比剛剛更大。", 1.6)
					shake = 8.0
					_play("splat", 0.0, 0.7)
		"explode":
			if shaw_t > 0.6:
				if shaw_idx + 1 < SEGMENTS[stage]["queue"].size():
					_spawn_shawarma(shaw_idx + 1)
				else:
					_stage_clear()
				return


## 最終戰：地球
func _update_earth(dt: float) -> void:
	earth.update(dt)
	if earth.advance_if_cleared():
		shake = 22.0
		flash_screen = 0.25
		hitstop = 0.14
		slow_t = 0.5
		_play("finish", 2.0, 0.7)
		_play("rumble", 2.0)
		for k in 40:
			var x := randf_range(40, 920)
			_slab(Vector2(x, floor_at(x) - randf_range(0, 60)), Vector2(randf_range(-420, 420), randf_range(-800, -200)), randf_range(26, 50))
		mobs.drop_item(Vector2(CX - 180, cam_y + 120), "food")
		mobs.drop_item(Vector2(CX + 180, cam_y + 120), "food")
		if earth.layer == 1:
			earth.rage = true
			fling_t = 2.0
			_banner("地球暴走！", "削穿地表！它開始狂轉、甩肉攻擊！", 2.4)
		else:
			mobs.drop_item(Vector2(CX, cam_y + 100), "big")
			_banner("地心沙威核 露出！", "「地球老闆說：不能浪費食物！」", 2.6)
		wave_t = 3.0
	if earth.rage:
		fling_t -= dt
		if fling_t <= 0.0:
			fling_t = 2.3
			_fling(2)
	# 地函噴發：從兩邊衝過來的熱浪
	if earth.layer >= 1:
		wave_t -= dt
		if wave_t <= 0.0:
			wave_t = 5.0 if earth.layer == 1 else 3.6
			var side := -1.0 if randf() < 0.5 else 1.0
			waves.append({"x": CX + side * 500.0, "dir": -side})
			_play("splat", -4.0, 0.5)
	grease_t -= dt
	if grease_t <= 0.0:
		grease_t = randf_range(0.9, 1.7)
		drops.append({"x": randf_range(180, 780), "y": cam_y - 20.0, "vy": 0.0, "warn": 0.7})
	# 地表一直冒蒸氣
	steam_t -= dt
	if steam_t <= 0.0:
		steam_t = 0.1
		var x := randf_range(60, 900)
		_particle("steam", Vector2(x, floor_at(x) - 4.0), Vector2(randf_range(-20, 20), randf_range(-60, -30)), Color(1, 0.9, 0.8, 0.1), randf_range(8, 15), 1.4)


## 打到一半：加速旋轉、加速長肉、把肉片甩出來
func _start_rage() -> void:
	shaw.rage = true
	for i in shaw.meat.size():
		shaw.meat[i] = minf(Shawarma.MEAT_MAX, shaw.meat[i] + 14.0) if shaw.meat[i] > 0.0 else 20.0
		shaw.fresh[i] = 1.0
		shaw.bulge[i] = 1.0
	fling_t = 0.6
	shake = 14.0
	zoom = 0.09
	flash_screen = 0.15
	hitstop = 0.12
	shaw.punch(1.0, 480.0)
	_banner("沙威瑪暴走！", "轉更快、長更快——小心甩出來的肉片！", 1.8)
	_play("siren", -4.0, 1.3)
	_play("rumble", 0.0, 1.4)


## 甩出 n 片肉，用拋物線飛向主角附近 (第一片瞄準本人)
func _fling(n: int) -> void:
	if ult.active:
		return
	var aim := p_pos + Vector2(0, -45)
	for k in n:
		var to := aim
		if k > 0:
			to.x += (1.0 if k % 2 == 1 else -1.0) * randf_range(130, 230)
		var from: Vector2
		var tint := Color.WHITE
		if earth:
			var x := CX + (-1.0 if randf() < 0.5 else 1.0) * randf_range(230, 430)
			from = Vector2(x, floor_at(x) - 20.0)
		else:
			var side := -1.0 if (k + int(t * 3.0)) % 2 == 0 else 1.0
			from = Vector2(shaw.cx + side * shaw.r_max, clampf(to.y - randf_range(20, 90), shaw.top + 10.0, shaw.bot - 40.0))
			tint = shaw.tint
		var fly := randf_range(0.8, 0.95)
		var g := 900.0
		var v := (to - from - Vector2(0, 0.5 * g * fly * fly)) / fly
		flung.append({"p": from, "v": v, "g": g, "age": 0.0, "to": to.x, "s": 64.0, "rot": randf() * TAU, "vr": 15.0,
			"shape": randi() % slab_shapes.size(), "u": randf_range(0.0, 0.8), "w": randf_range(0.0, 0.7), "c": tint})
	_play("dash", -4.0, 0.7, 0.1)


func _update_flung(dt: float) -> void:
	for f in flung:
		f["age"] = float(f["age"]) + dt
		var v := Vector2(f["v"]) + Vector2(0, float(f["g"]) * dt)
		var p := Vector2(f["p"]) + v * dt
		f["v"] = v
		f["p"] = p
		f["rot"] = float(f["rot"]) + float(f["vr"]) * dt
		if randf() < dt * 22.0:
			_particle("juice", p, Vector2(randf_range(-60, 60), randf_range(-60, 40)), Color(1.0, 0.72, 0.2, 0.9), 2.6, 0.35)
		if float(f["age"]) > 0.25 and p.distance_to(p_pos + Vector2(0, -50)) < 38.0:
			f["dead"] = true
			_hurt(2.0, p.x - v.x * 0.1)
			if state != "play":
				break
		elif v.y > 0.0 and p.y > floor_at(p.x) - 8.0:
			f["dead"] = true
			for k in 5:
				_particle("juice", Vector2(p.x, floor_at(p.x)), Vector2(randf_range(-150, 150), randf_range(-240, -60)), Color(1.0, 0.75, 0.2), 3.0, 0.4)
			_play("splat", -11.0, randf_range(1.0, 1.3), 0.1)
	flung = flung.filter(func(f): return not f.has("dead"))


## 甩過來的肉片可以直接砍掉
func _cut_flung(rect: Rect2) -> void:
	var n := flung.size()
	for f in flung:
		var p := Vector2(f["p"])
		if float(f["age"]) > 0.08 and rect.grow(24.0).has_point(p):
			f["dead"] = true
			score += 150
			_particle("impact", p, Vector2.ZERO, Color.WHITE, 24.0, 0.15)
			_cut(p, randf_range(-0.6, 0.6), 130.0, 6.0, 0.16)
			for k in 2:
				_slab(p, Vector2(randf_range(-260, 260), randf_range(-320, -90)), randf_range(20, 28))
	flung = flung.filter(func(f): return not f.has("dead"))
	if flung.size() < n:
		combo += n - flung.size()
		combo_t = 1.2
		best_combo = maxi(best_combo, combo)
		hitstop = maxf(hitstop, 0.025)
		shake = maxf(shake, 5.0)
		_play("slice", -2.0, 1.35, 0.05)


## 吃到金色沙威瑪：集滿 3 個就發大招
func _eat_gold(p: Vector2) -> void:
	p_gold += 1
	score += 1000
	_play("core", -2.0, 2.0)
	for k in 16:
		_particle("spark", p, Vector2.from_angle(TAU * k / 16.0) * 260.0, Color(1.0, 0.88, 0.25), 3.5, 0.45)
	if p_gold >= GOLD_NEED:
		p_gold = 0
		banner_t = 0.0
		ult.start()
	else:
		_popup("黃金沙威瑪 %d / %d" % [p_gold, GOLD_NEED], p + Vector2(0, -50), Color(1.0, 0.9, 0.3), 26, 1.2)


func _earth_destroyed() -> void:
	ult.clear()
	flung.clear()
	state = "boom"
	state_t = 0.0
	total_time += stage_time
	score += 20000 + p_lives * 5000
	drops.clear()
	waves.clear()
	mobs.clear()
	hitstop = 0.3
	slow_t = 1.2
	shake = 28.0
	flash_screen = 0.35
	big_t = 1.4
	zoom = 0.14
	_play("finish", 3.0, 0.6)
	_play("rumble", 3.0, 0.7)
	bgm.stop()


## 地球炸裂
func _update_boom(dt: float) -> void:
	p_vel.y = lerpf(p_vel.y, -90.0, dt)
	p_pos.y += p_vel.y * dt
	p_floor = false
	earth.update(dt)
	earth.spin = minf(2.4, earth.spin + dt * 0.8)
	shake = maxf(shake, 9.0 + state_t * 3.0)
	for k in 3:
		var x := randf_range(0, 960)
		var y := floor_at(x) - randf_range(-40, 40)
		_slab(Vector2(x, y), Vector2((x - CX) * randf_range(0.6, 1.8), randf_range(-900, -250)), randf_range(24, 60))
		_particle("spark", Vector2(x, y), Vector2(randf_range(-300, 300), randf_range(-700, -100)), Color(1.0, randf_range(0.5, 0.9), 0.2), 4.0, 0.7)
	if randf() < dt * 5.0:
		flash_screen = 0.12
		_play("boom", -6.0, randf_range(0.6, 1.0), 0.15)
	if state_t > 3.6:
		slabs.clear()
		particles.clear()
		_music("ending")
		story_mode = "end"
		state = "story"
		earth = null
		cam_y = 0.0
		_story_page(0)


func _burn_scraps() -> void:
	# 剩下的碎肉直接烤焦掉，不用滿場找小肉芽
	for c in NCOL:
		for r in shaw.nrow:
			var i := c * shaw.nrow + r
			if shaw.meat[i] > 0.0:
				shaw.meat[i] = 0.0
				var a := shaw.col_angle(c, phi) + STEP * 0.5
				if cos(a) > 0.0:
					for k in 3:
						_particle("smoke", shaw.pp(shaw.r_core + 10.0, a, shaw.row_y(r) + ROW_H * 0.5), Vector2(randf_range(-30, 30), randf_range(-90, -40)), Color(0.25, 0.2, 0.18, 0.6), 8.0, 0.9)


func _enter_core() -> void:
	shaw.core_phase = true
	shaw.core_t = shaw.core_time_max
	shaw.core_hp = shaw.core_hp_max
	wave_t = 1.8
	shake = 9.0
	zoom = 0.07
	slow_t = 0.12
	core_line = CORE_LINES[randi() % CORE_LINES.size()]
	_banner("沙威核 露出！", "趁現在，確實破壞它！", 1.1)
	_play("core", 0.0, 0.7)


func _shawarma_destroyed() -> void:
	flung.clear()
	shaw.core_phase = false
	shaw_state = "explode"
	shaw_t = 0.0
	waves.clear()
	shake = 20.0 if shaw.is_boss else 13.0
	hitstop = 0.22 if shaw.is_boss else 0.1
	slow_t = 0.6 if shaw.is_boss else 0.18
	zoom = 0.14 if shaw.is_boss else 0.09
	big_t = 1.3 if shaw.is_boss else 0.8
	flash_screen = 0.2
	coverage = maxf(1.0, coverage - (9.0 if shaw.is_boss else 2.5))
	_play("finish", 2.0 if shaw.is_boss else 0.0, 0.85 if shaw.is_boss else 1.05)
	var c := Vector2(shaw.cx, (shaw.top + shaw.bot) * 0.5)
	_cut(c, -0.65, shaw.r_max * 4.2, 16.0, 0.7)
	_cut(c, 0.65, shaw.r_max * 4.2, 16.0, 0.8)
	for k in (46 if shaw.is_boss else 24):
		var sp := Vector2(randf_range(-520, 520), randf_range(-680, -80))
		_slab(c + Vector2(randf_range(-shaw.r_max, shaw.r_max) * 0.8, randf_range(-90, 90)), sp, randf_range(26, 52))
	var n := 70 if shaw.is_boss else 34
	for k in n:
		var a := randf() * TAU
		var sp := randf_range(100, 560)
		var v := Vector2(cos(a), sin(a)) * sp + Vector2(0, -150)
		var p := c + Vector2(randf_range(-30, 30), randf_range(-(shaw.bot - shaw.top) * 0.4, (shaw.bot - shaw.top) * 0.4))
		match k % 3:
			0: _particle("spark", p, v, Color(1.0, randf_range(0.5, 0.9), 0.2), 4.0, randf_range(0.4, 0.9))
			1: _particle("chunk", p, v, Color.WHITE, randf_range(14, 26), randf_range(0.8, 1.4))
			_: _particle("juice", p, v, Color(0.95, 0.65, 0.2), randf_range(3, 6), randf_range(0.6, 1.0))
	# 速度獎勵 + 回血 (吃一口沙威瑪)
	var par := 25.0 if shaw.is_boss else 9.0
	var bonus := int(maxf(0.0, par - shaw.life_t) * 100.0) + (3000 if shaw.is_boss else 500)
	score += bonus
	# 掉出可以吃的沙威瑪道具
	mobs.drop_item(c, "food")
	if shaw.is_boss:
		mobs.drop_item(c + Vector2(-40, 0), "food")
		mobs.drop_item(c + Vector2(40, 0), "food")
		mobs.drop_item(c, "big")
	elif (shaw.kind == "tower" and randf() < 0.3) or randf() < 0.07:
		mobs.drop_item(c, "big")
	var msg := "斬殺！ +%d" % bonus
	if shaw.life_t < par * 0.6:
		msg = "神速斬殺！ +%d" % bonus
	_popup(msg, Vector2(shaw.cx, shaw.top - 20), Color(1, 0.9, 0.3), 26)
	_popup("沙威瑪遺言：" + EPITAPHS[randi() % EPITAPHS.size()], Vector2(CX, cam_y + 150), Color(1, 1, 1), 19, 1.8)


func _stage_clear() -> void:
	ult.clear()
	flung.clear()
	state = "clear"
	state_t = 0.0
	total_time += stage_time
	shaw = null
	waves.clear()
	drops.clear()
	_banner("段落清除！", "時間 %s　前方轉角 → %s" % [_fmt_time(stage_time), SEGMENTS[stage + 1]["name"]], 2.4)


func _hurt(dmg: float, from_x: float) -> void:
	if p_inv_t > 0.0 or state != "play":
		return
	p_hp -= dmg
	p_inv_t = 1.1
	p_hurt_t = 0.3
	combo = 0
	var dir := 1.0 if p_pos.x >= from_x else -1.0
	p_vel = Vector2(dir * 260.0, -260.0)
	p_floor = false
	shake = 6.0
	_play("hurt")
	if p_hp <= 0.0 and p_lives > 0:
		p_lives -= 1
		p_hp = P_HP_MAX
		p_inv_t = 2.4
		flash_screen = 0.2
		_popup("命 -1　再站起來！", p_pos + Vector2(0, -140), Color(1.0, 0.6, 0.5), 28, 1.6)
		_play("slam", -4.0, 1.4)
	elif p_hp <= 0.0:
		p_hp = 0.0
		state = "gameover"
		over_line = GAMEOVER_LINES[randi() % GAMEOVER_LINES.size()]
		state_t = 0.0
		p_attack_t = 0.0
		p_dash_t = 0.0
		_play("boom", -4.0, 1.3)


# ------------------------------------------------------------------
# 主角
# ------------------------------------------------------------------

func _update_player(dt: float) -> void:
	p_attack_cd -= dt
	p_attack_t -= dt
	p_combo_t -= dt
	p_dash_cd -= dt
	p_inv_t -= dt
	p_hurt_t -= dt
	quake_cd -= dt
	if p_hurt_t > 0.0 or p_attack_t <= 0.0:
		p_move = ""
		p_hits.clear()
	var control := p_hurt_t <= 0.0
	var dir := 0.0
	if control:
		dir = Input.get_axis("move_left", "move_right")
	if dir != 0.0 and p_attack_t <= 0.0:
		p_face = 1 if dir > 0.0 else -1

	if control and Input.is_action_just_pressed("dash") and p_dash_cd <= 0.0:
		p_dash_t = 0.26
		p_dash_cd = 0.42
		_play("dash", -6.0)

	if p_hurt_t > 0.0:
		p_vel.x = move_toward(p_vel.x, 0.0, 900.0 * dt)
	elif p_move == "rush":
		p_vel.x = p_face * 640.0 * clampf(p_attack_t / p_attack_dur * 1.6, 0.2, 1.0)
		_ghost(dt, Color(0.4, 1.0, 0.9))
	elif p_move == "quake":
		p_vel.x = 0.0
	elif p_move == "ice":
		p_vel.x = dir * 110.0
	elif p_dash_t > 0.0:
		p_dash_t -= dt
		p_vel.x = p_face * 540.0
		_ghost(dt, Color(0.3, 1.0, 0.6))
	else:
		p_vel.x = dir * 235.0

	# 空中可以一直跳，不限次數
	if control and Input.is_action_just_pressed("jump"):
		if p_floor:
			p_vel.y = -610.0
			p_floor = false
			_play("jump", -4.0)
		else:
			p_vel.y = -540.0
			p_air_rise = true
			_play("jump", -6.0, 1.3, 0.06)
			for k in 6:
				var a := TAU * k / 6.0
				_particle("spark", p_pos, Vector2(cos(a) * 140, sin(a) * 40), Color(0.5, 1.0, 0.6), 3.0, 0.22)
	if Input.is_action_just_released("jump") and p_vel.y < -220.0:
		p_vel.y *= 0.5

	if p_move == "ice":
		p_vel.y = 880.0
	elif p_move == "spin" and p_vel.y > 0.0:
		p_vel.y = minf(p_vel.y + 500.0 * dt, 120.0)   # 旋轉中滯空
	else:
		p_vel.y += 1500.0 * dt
	p_pos.y += p_vel.y * dt
	if p_pos.y < -1000.0:
		p_pos.y = -1000.0
		p_vel.y = maxf(p_vel.y, 0.0)
	var ground := floor_at(p_pos.x)
	# 地球表面高低不平：貼著地走
	var stick: bool = earth != null and p_floor and p_vel.y >= 0.0 and ground - p_pos.y < 36.0
	if p_pos.y >= ground or stick:
		p_pos.y = ground
		p_vel.y = 0.0
		p_floor = true
		p_air_rise = true
		if p_move == "ice":
			_ice_land()
	else:
		p_floor = false

	# 走到邊緣 → 視角繞著沙威瑪 (或地球) 轉
	var nx := p_pos.x + p_vel.x * dt
	var lo := CX - ZONE
	var hi := CX + ZONE
	var old_phi := phi
	var over := 0.0
	if nx > hi:
		over = nx - hi
		nx = hi
	elif nx < lo:
		over = nx - lo
		nx = lo
	p_pos.x = nx
	if over != 0.0:
		if earth:
			earth.rot -= over / 600.0
			phi += over / 600.0
		else:
			phi += over / (shaw.r_max if shaw else 120.0)
		mobs.shift(-(phi - old_phi) * 150.0)
		for f in flung:
			f["p"] = Vector2(f["p"]) + Vector2(-(phi - old_phi) * 150.0, 0)
		for d in pile:
			var q := Vector2(d["p"])
			q.x = fposmod(q.x - (phi - old_phi) * 150.0 + 60.0, W + 120.0) - 60.0
			d["p"] = q

	if p_move != "" and state == "play":
		_update_move(dt)

	if control and state == "play" and p_move != "ice":
		if (Input.is_action_just_pressed("attack") and p_attack_cd <= 0.0) or (Input.is_action_pressed("attack") and p_attack_cd <= -0.05):
			_do_attack()


func _ghost(dt: float, col: Color) -> void:
	ghost_t -= dt
	if ghost_t <= 0.0:
		ghost_t = 0.035
		ghosts.append({"p": p_pos, "fr": _anim_frame(), "f": p_face, "life": 0.25, "c": col})


func _do_attack() -> void:
	var up := Input.is_action_pressed("up")
	var down := Input.is_action_pressed("down")
	if down and not p_floor:
		_start_move("ice")
	elif down and p_floor and quake_cd <= 0.0:
		_start_move("quake")
	elif up and (p_floor or p_air_rise):
		_start_move("rise")
	elif p_dash_t > 0.0 and p_floor:
		_start_move("rush")
	elif not p_floor:
		_start_move("spin")
	else:
		_ground_combo()


func _ground_combo() -> void:
	p_move = ""
	blade_col = "green"
	p_combo = (p_combo % 3) + 1 if p_combo_t > 0.0 else 1
	p_combo_t = 0.5
	p_attack_dur = ATTACK_T
	p_attack_t = ATTACK_T
	p_attack_cd = 0.14
	var f := float(p_face)
	var big := p_combo == 3
	var mid := p_pos + Vector2(f * 30.0, -75.0)
	var rect: Rect2
	var ang: float = [0.62, -0.5, 0.04][p_combo - 1] * f
	if big:
		# 第 3 段：迴旋大斬
		rect = Rect2(p_pos.x - 150.0, p_pos.y - 190.0, 300.0, 195.0)
		_slash_fx(p_pos + Vector2(0, -80.0), 115.0, -PI * 0.5, TAU * 0.95 * f, 34.0, 0.26)
		_vfx("wind", p_pos + Vector2(f * 40.0, -85.0), 300.0, 0.22, 0.0)
		flash_screen = maxf(flash_screen, 0.05)
	else:
		var w := 135.0
		var x0 := p_pos.x - 20.0 if p_face > 0 else p_pos.x + 20.0 - w
		rect = Rect2(x0, p_pos.y - 158.0, w, 160.0)
		if p_combo == 1:
			_slash_fx(mid, 88.0, -PI * 0.5 - 0.5 * f if p_face > 0 else -PI * 0.5 + 0.5, 2.9 * f, 24.0, 0.18)
		else:
			_slash_fx(mid + Vector2(0, -6), 84.0, PI * 0.5 + 0.2 if p_face > 0 else PI * 0.5 - 0.2, -2.9 * f, 22.0, 0.18)
	_play("slash", -6.0, 0.85 if big else randf_range(1.0, 1.2))
	_strike(rect, 1.8 if big else 1.0, big, 2 if big else 1, ang + randf_range(-0.1, 0.1))


func _start_move(m: String) -> void:
	var info: Dictionary = MOVES[m]
	p_move = m
	p_combo = 0
	p_combo_t = 0.0
	blade_col = String(info["col"])
	p_attack_dur = float(info["dur"])
	p_attack_t = p_attack_dur
	p_attack_cd = p_attack_dur * 0.9
	p_hits = (info["hits"] as Array).duplicate()
	p_dash_t = 0.0
	var f := float(p_face)
	var colors: Array = BLADE[blade_col]
	if m != String(last_move[0]) or t - float(last_move[1]) > 1.5:
		_popup(String(info["name"]), p_pos + Vector2(-f * 70.0, -150.0), (colors[1] as Color).lightened(0.35), 26, 0.6)
		last_move = [m, t]
	zoom = maxf(zoom, 0.04)
	match m:
		"rise":
			p_air_rise = false
			p_vel.y = -640.0
			p_floor = false
			_slash_fx(p_pos + Vector2(f * 10.0, -110.0), 100.0, PI * 0.9 if p_face > 0 else PI * 0.1, PI * 1.25 * f, 34.0, 0.3)
			_vfx("fire", p_pos + Vector2(f * 45.0, -140.0), 330.0, 0.55, 0.0, Vector2(f * 30.0, -320.0))
			_play("heavy", -3.0, 1.25)
		"spin":
			p_vel.y = minf(p_vel.y, -160.0)
			_slash_fx(p_pos + Vector2(0, -65.0), 92.0, -PI * 0.5, TAU * 1.0 * f, 15.0, 0.22)
			_play("slash", -3.0, 0.75)
		"ice":
			p_vel = Vector2(0, 880.0)
			p_ice_t = 0.0
			_vfx("ice", p_pos + Vector2(0, -40.0), 230.0, 0.4, PI, Vector2(0, 500.0))
			_play("dash", -2.0, 1.4)
		"rush":
			_vfx("wind", p_pos + Vector2(f * 120.0, -65.0), 390.0, 0.34, 0.0, Vector2(f * 420.0, 0.0))
			_cut(p_pos + Vector2(f * 150.0, -65.0), 0.0, 460.0, 9.0, 0.24)
			p_inv_t = maxf(p_inv_t, 0.3)
			_play("dash", 0.0, 0.8)
		"quake":
			quake_cd = QUAKE_CD
			p_inv_t = maxf(p_inv_t, 0.6)
			slow_t = maxf(slow_t, 0.12)
			_play("rumble", -4.0, 1.8)


func _update_move(dt: float) -> void:
	var info: Dictionary = MOVES[p_move]
	var el := p_attack_dur - p_attack_t
	var f := float(p_face)
	match p_move:
		"rise":
			for k in 2:
				_particle("spark", p_pos + Vector2(randf_range(-20, 45) * f, randf_range(-150, -20)), Vector2(randf_range(-60, 60), randf_range(-240, -60)), Color(1.0, randf_range(0.25, 0.75), 0.05), randf_range(3.0, 6.0), randf_range(0.2, 0.45))
		"ice":
			p_ice_t -= dt
			_ghost(dt, Color(0.45, 0.8, 1.0))
			_particle("spark", p_pos + Vector2(randf_range(-22, 22), randf_range(-100, 0)), Vector2(randf_range(-80, 80), randf_range(-420, -200)), Color(0.65, 0.92, 1.0), 4.0, 0.22)
			if p_ice_t <= 0.0:
				p_ice_t = 0.07
				_strike(Rect2(p_pos.x - 45.0, p_pos.y - 60.0, 90.0, 105.0), float(info["dmg"]), false, int(info["core"]), PI * 0.5 + randf_range(-0.2, 0.2))
		"rush":
			_particle("spark", p_pos + Vector2(-f * 20.0, randf_range(-120, -10)), Vector2(-f * randf_range(500, 800), 0), Color(0.6, 1.0, 0.9), 2.5, 0.16)
	while not p_hits.is_empty() and el >= float(p_hits[0]):
		p_hits.pop_front()
		var rect := Rect2()
		var ang := 0.0
		match p_move:
			"rise":
				rect = Rect2(p_pos.x - 75.0, p_pos.y - 240.0, 150.0, 240.0)
				ang = -PI * 0.5 + randf_range(-0.25, 0.25)
				_play("slash", -6.0, 1.3)
			"spin":
				rect = Rect2(p_pos.x - 115.0, p_pos.y - 180.0, 230.0, 230.0)
				ang = randf() * PI
				_slash_fx(p_pos + Vector2(0, -65.0), 90.0 + randf() * 20.0, randf() * TAU, TAU * 0.3 * f, 11.0, 0.14)
			"rush":
				rect = Rect2(p_pos.x - (30.0 if p_face > 0 else 200.0), p_pos.y - 130.0, 230.0, 125.0)
				ang = randf_range(-0.12, 0.12)
				_slash_fx(p_pos + Vector2(f * 50.0, -65.0), 90.0, -PI * 0.5 if p_face > 0 else -PI * 0.5, PI * 1.1 * f, 24.0, 0.2)
			"quake":
				rect = Rect2(p_pos.x - 190.0, p_pos.y - 270.0, 380.0, 280.0)
				ang = -PI * 0.5 + randf_range(-0.5, 0.5)
				_quake_burst()
		_strike(rect, float(info["dmg"]), p_move == "quake", int(info["core"]), ang)


func _quake_burst() -> void:
	shake = 16.0
	flash_screen = maxf(flash_screen, 0.12)
	zoom = maxf(zoom, 0.08)
	_play("finish", -5.0, 1.45)
	var n := pillars.size()
	for k in range(-2, 3):
		pillars.append({"x": p_pos.x + k * 78.0 + randf_range(-14, 14) + (36.0 if n > 0 else 0.0), "life": 0.36 - absf(k) * 0.03, "max": 0.36, "w": 30.0 - absf(k) * 4.0})
	_vfx("thunder", p_pos + Vector2(0, -150.0), 400.0, 0.34, 0.0)
	for k in 26:
		_particle("spark", p_pos + Vector2(randf_range(-30, 30), -5), Vector2(randf_range(-520, 520), randf_range(-560, -40)), Color(1.0, 0.9, 0.35), 3.5, randf_range(0.25, 0.55))


func _ice_land() -> void:
	p_move = ""
	p_hits.clear()
	p_attack_t = 0.12
	p_attack_cd = 0.16
	shake = maxf(shake, 12.0)
	flash_screen = maxf(flash_screen, 0.06)
	_play("heavy", 0.0, 1.35)
	_vfx("ice", p_pos + Vector2(0, -65.0), 300.0, 0.4, 0.0)
	_slash_fx(p_pos + Vector2(0, -8.0), 110.0, PI, PI, 24.0, 0.24)
	for k in 24:
		_particle("shard", p_pos + Vector2(randf_range(-40, 40), -6), Vector2(randf_range(-380, 380), randf_range(-420, -60)), Color(0.7, 0.93, 1.0), randf_range(6, 14), randf_range(0.35, 0.7))
	_strike(Rect2(p_pos.x - 140.0, p_pos.y - 130.0, 280.0, 135.0), 1.3, true, 1, -PI * 0.5)


## 一次攻擊判定：砍肉、打沙威核、打擊感全部在這裡
func _strike(rect: Rect2, mult: float, big: bool, core_dmg: int, ang: float) -> void:
	if state == "play":
		_cut_flung(rect)
	var flyers_hit: int = mobs.hit(rect, big)
	if flyers_hit > 0:
		combo += flyers_hit
		combo_t = 1.2
		best_combo = maxi(best_combo, combo)
		hitstop = maxf(hitstop, 0.025)
		shake = maxf(shake, 6.0)
		_play("slice", -1.0, 1.2, 0.05)
	if state != "play" or shaw_state != "fight" or (shaw == null and earth == null):
		return
	var hits: Array = earth.hit(rect, SLASH_DMG * mult) if earth else shaw.hit(rect, SLASH_DMG * mult, phi)
	var removed := 0.0
	var n_imp := 0
	var center := Vector2.ZERO
	var n_slab := 0
	for h in hits:
		var cc: Vector2 = h[0]
		removed += float(h[1])
		center += cc
		if n_imp < 3:
			n_imp += 1
			_particle("impact", cc + Vector2(randf_range(-8, 8), randf_range(-8, 8)), Vector2.ZERO, Color.WHITE, 26.0 if big else 18.0, 0.16)
		# 醬汁噴出 + 一整片肉被削下來
		_particle("juice", cc, Vector2(randf_range(-90, 90) + p_face * 120.0, randf_range(-300, -60)), Color(1.0, 0.8, 0.3, 0.9), randf_range(2.0, 3.5), randf_range(0.3, 0.6))
		_particle("spark", cc, Vector2(randf_range(80, 420) * p_face, randf_range(-260, 160)), Color(1.0, 0.95, 0.7), 2.5, randf_range(0.1, 0.22))
		if n_slab < (9 if big else 4) and randf() < 0.75:
			n_slab += 1
			var out := signf(cc.x - (shaw.cx if shaw else CX) + p_face * 30.0)
			_slab(cc, Vector2(out * randf_range(90, 330) + p_face * 90.0, randf_range(-430, -140)), randf_range(24, 40) * (1.3 if big else 1.0))
	if hits.size() > 0:
		center /= hits.size()
		_cut(center, ang, 300.0 if big else 190.0, 11.0 if big else 6.5, 0.24 if big else 0.16)
		if big:
			_cut(center + Vector2(0, 22), ang + 0.16 * p_face, 250.0, 6.0, 0.2)
		if shaw:
			shaw.punch(p_face, 480.0 if big else 230.0)
		zoom = maxf(zoom, 0.055 if big else 0.018)
		carved += removed * 0.012
		coverage = maxf(1.0, coverage - removed * 0.0006)
		word_n += 1
		if big or word_n % 5 == 0:
			_popup(SLASH_WORDS[randi() % SLASH_WORDS.size()], center + Vector2(p_face * randf_range(40, 100), randf_range(-60, -10)), Color(1, 1, 0.85), 40 if big else 27, 0.45)
		combo += 1
		combo_t = 1.2
		best_combo = maxi(best_combo, combo)
		score += int(removed * (1.0 + combo / 20.0))
		hitstop = 0.055 if big else (0.0 if p_move != "" else 0.022)
		shake = maxf(shake, 10.0 if big else 4.5)
		var rise := minf(0.35, combo * 0.012)
		if big:
			flash_screen = maxf(flash_screen, 0.07)
			_play("heavy", 0.0, randf_range(0.92, 1.08))
		else:
			_play("slice", -1.0, randf_range(0.9, 1.05) + rise, 0.05)
	if earth:
		var cp = earth.core_hit(rect)
		if cp != null:
			earth.core_hp -= core_dmg
			earth.core_flash = 0.1
			_core_fx(cp, big, ang)
			if earth.core_hp <= 0:
				earth.core_hp = 0
				_earth_destroyed()
	elif shaw.core_phase and rect.intersects(shaw.core_rect()):
		shaw.core_hp -= core_dmg
		shaw.core_flash = 0.1
		shaw.punch(p_face, 300.0)
		_core_fx(rect.intersection(shaw.core_rect()).get_center(), big, ang)
		if shaw.core_hp <= 0:
			_shawarma_destroyed()


## 打中沙威核的手感
func _core_fx(hp: Vector2, big: bool, ang: float) -> void:
	hitstop = maxf(hitstop, 0.06 if big else 0.025)
	shake = maxf(shake, 11.0 if big else 7.0)
	zoom = maxf(zoom, 0.06)
	combo += 1
	combo_t = 1.2
	_play("core", -2.0, randf_range(0.9, 1.1))
	_particle("impact", hp, Vector2.ZERO, Color.WHITE, 34.0, 0.2)
	_cut(hp, ang + randf_range(-0.3, 0.3), 220.0, 9.0, 0.2)
	for k in 14:
		_particle("spark", hp, Vector2(randf_range(-420, 420), randf_range(-420, 180)), Color(1, 0.9, 0.4), 3.0, 0.35)


func _vfx(kind: String, p: Vector2, size: float, life: float, rot: float, v := Vector2.ZERO) -> void:
	if vfx_tex.has(kind):
		vfx.append({"k": kind, "p": p, "s": size, "life": life, "max": life, "rot": rot, "f": p_face, "v": v})


# ------------------------------------------------------------------
# 特效
# ------------------------------------------------------------------
func _particle(kind: String, p: Vector2, v: Vector2, col: Color, size: float, life: float) -> void:
	if particles.size() > 280:
		return
	var d := {"k": kind, "p": p, "v": v, "c": col, "s": size, "life": life, "max": life, "rot": randf() * TAU, "vr": randf_range(-10, 10)}
	if kind == "chunk":
		d["reg"] = Rect2(randf_range(0, 980), randf_range(0, 360), randf_range(28, 44), randf_range(22, 34))
	particles.append(d)


func _popup(s: String, p: Vector2, col: Color, size: int, life := 1.2) -> void:
	popups.append({"s": s, "p": p, "c": col, "size": size, "life": life, "max": life})


## 斬線：穿過肉的一道白光
func _cut(c: Vector2, ang: float, ln: float, w: float, life: float) -> void:
	cuts.append({"c": c, "d": Vector2.from_angle(ang), "len": ln, "w": w, "life": life, "max": life})


## 一片削下來的肉的外形 (上下波浪邊、兩頭尖)
func _make_slab_shape() -> PackedVector2Array:
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	var n := 7
	for k in n + 1:
		var u := float(k) / n
		var thick := sin(PI * u) * 0.24 + 0.03
		var bend := -sin(PI * u) * 0.12
		var wob := randf_range(-0.04, 0.04)
		top.append(Vector2(u - 0.5, bend - thick + wob))
		if k > 0 and k < n:
			bottom.append(Vector2(u - 0.5, bend + thick + randf_range(-0.04, 0.04)))
	bottom.reverse()
	top.append_array(bottom)
	return top


func _slab(p: Vector2, v: Vector2, size: float) -> void:
	if slabs.size() > 64:
		return
	var tint: Color = shaw.tint if shaw else Color.WHITE
	slabs.append({"p": p, "v": v, "s": size, "rot": randf_range(-0.6, 0.6), "vr": randf_range(-12, 12), "shape": randi() % slab_shapes.size(),
		"u": randf_range(0.0, 0.8), "w": randf_range(0.0, 0.7), "c": tint, "bounce": 0, "life": 1.6, "floor": floor_at(p.x) + randf_range(0, 22)})


func _b_slab(d: Dictionary, alpha: float) -> void:
	var si := int(d["shape"])
	var shape: PackedVector2Array = slab_shapes[si]
	var idx: PackedInt32Array = slab_idx[si]
	var xf := Transform2D(float(d["rot"]), Vector2(d["p"])).scaled_local(Vector2.ONE * float(d["s"]))
	var c: Color = d["c"]
	c.a = alpha
	var edge := Color(0.55, 0.24, 0.05, alpha)
	var r: Rect2 = atlas_uv[A_MEAT]
	var white: Vector2 = Rect2(atlas_uv[A_WHITE]).get_center()
	var u := float(d["u"])
	var w := float(d["w"])
	# 先墊一層稍大的深色當外框，再蓋上肉
	for layer in 2:
		var n := b_pts.size()
		for q in shape:
			if layer == 0:
				b_pts.append(xf * Vector2(q.x * 1.05, (q.y + 0.08) * 1.22 - 0.08))
				b_cols.append(edge)
				b_uvs.append(white)
			else:
				b_pts.append(xf * q)
				b_cols.append(c)
				b_uvs.append(r.position + r.size * Vector2(clampf(u + (q.x + 0.5) * 0.18, 0.0, 1.0), clampf(w + (q.y + 0.4) * 0.3, 0.0, 1.0)))
		for t_i in idx:
			b_idx.append(n + t_i)


func _meat_fx(dt: float) -> void:
	if shaw == null:
		return
	# 旋轉時從兩側邊緣甩出肉汁
	var rate := absf(shaw.spin_speed) * shaw.ratio() * (22.0 if shaw.is_boss else 14.0)
	var n := int(rate * dt + randf())
	for k in n:
		var side := -1.0 if randf() < 0.5 else 1.0
		var r := randi() % shaw.nrow
		var c := int(round((side * PI * 0.5 - shaw.spin + phi) / STEP)) % NCOL
		c = (c + NCOL) % NCOL
		var i := c * shaw.nrow + r
		if shaw.meat[i] < 15.0:
			continue
		var y := shaw.row_y(r) + randf() * ROW_H
		var p := Vector2(shaw.cx + side * shaw.radius(shaw.meat[i], r), y)
		_particle("juice", p, Vector2(side * randf_range(60, 200), randf_range(-150, 10)), Color(0.8, 0.48, 0.12, 0.85), randf_range(1.6, 2.8), randf_range(0.4, 0.8))
	# 蒸氣
	steam_t -= dt
	if steam_t <= 0.0:
		steam_t = 0.09
		_particle("steam", Vector2(shaw.cx + randf_range(-0.7, 0.7) * shaw.r_max, shaw.top), Vector2(randf_range(-10, 10), randf_range(-45, -25)), Color(1, 1, 1, 0.1), randf_range(8, 14), randf_range(1.2, 1.8))


func _handle_events() -> void:
	for e in shaw.events:
		var c: int = e[1]
		var r: int = e[2]
		var a := shaw.col_angle(c, phi) + STEP * 0.5
		if cos(a) < 0.1:
			continue
		var p := shaw.pp(shaw.radius(shaw.meat[c * shaw.nrow + r], r), a, shaw.row_y(r) + ROW_H * 0.5)
		match String(e[0]):
			"spill":
				_slab(p, Vector2(sin(a) * randf_range(40, 130), randf_range(-60, 20)), randf_range(24, 38))
				_play("splat", -18.0, 1.4, 0.2)
			"sprout":
				# 肉芽冒出來：噗滋
				for k in 6:
					_particle("pink", p, Vector2(randf_range(-80, 80), randf_range(-160, -40)), Color(1.0, 0.92, 0.72), 3.5, 0.4)
				_play("splat", -16.0, 1.7, 0.12)
			"swell":
				for k in 2:
					_particle("juice", p + Vector2(randf_range(-8, 8), 0), Vector2(randf_range(-30, 30), randf_range(-60, 0)), Color(0.95, 0.6, 0.18), 2.5, 0.5)
			"drip":
				var bp := Vector2(p.x, shaw.bot + 4)
				for k in 3:
					_particle("juice", bp, Vector2(randf_range(-50, 50), randf_range(-90, -30)), Color(0.9, 0.6, 0.18), 2.0, 0.3)
	shaw.events.clear()


func _update_fx(dt: float) -> void:
	for p in particles:
		var k: String = p["k"]
		var g := 900.0
		if k == "steam" or k == "smoke":
			g = -30.0
			p["s"] = float(p["s"]) + dt * 18.0
		elif k == "chunk":
			g = 1000.0
		elif k == "impact":
			g = 0.0
		p["v"] = Vector2(p["v"]) + Vector2(0, g * dt)
		p["p"] = Vector2(p["p"]) + Vector2(p["v"]) * dt
		p["rot"] = float(p["rot"]) + float(p["vr"]) * dt
		p["life"] = float(p["life"]) - dt
		var pf := FLOOR_Y + (300.0 if earth else 6.0)
		if Vector2(p["p"]).y > pf and g > 0.0:
			p["p"] = Vector2(Vector2(p["p"]).x, pf)
			p["v"] = Vector2(Vector2(p["v"]).x * 0.4, -Vector2(p["v"]).y * 0.25)
			p["vr"] = float(p["vr"]) * 0.5
	particles = particles.filter(func(p): return float(p["life"]) > 0.0)
	for g in ghosts:
		g["life"] = float(g["life"]) - dt
	ghosts = ghosts.filter(func(g): return float(g["life"]) > 0.0)
	for a in arcs:
		a["life"] = float(a["life"]) - dt
	arcs = arcs.filter(func(a): return float(a["life"]) > 0.0)
	for p in popups:
		p["life"] = float(p["life"]) - dt
		p["p"] = Vector2(p["p"]) + Vector2(0, -40.0 * dt)
	popups = popups.filter(func(p): return float(p["life"]) > 0.0)
	for v in vfx:
		v["life"] = float(v["life"]) - dt
		v["p"] = Vector2(v["p"]) + Vector2(v["v"]) * dt
		v["v"] = Vector2(v["v"]) * maxf(0.0, 1.0 - dt * 4.0)
	vfx = vfx.filter(func(v): return float(v["life"]) > 0.0)
	for q in pillars:
		q["life"] = float(q["life"]) - dt
	pillars = pillars.filter(func(q): return float(q["life"]) > 0.0)
	for c in cuts:
		c["life"] = float(c["life"]) - dt
	cuts = cuts.filter(func(c): return float(c["life"]) > 0.0)
	for d in slabs:
		var v := Vector2(d["v"]) + Vector2(0, 1150.0 * dt)
		var p := Vector2(d["p"]) + v * dt
		d["rot"] = float(d["rot"]) + float(d["vr"]) * dt
		d["life"] = float(d["life"]) - dt
		if p.y > float(d["floor"]) and v.y > 0.0:
			p.y = float(d["floor"])
			if int(d["bounce"]) == 0:
				d["bounce"] = 1
				v = Vector2(v.x * 0.35, -v.y * 0.22)
				d["vr"] = float(d["vr"]) * 0.3
			else:
				# 落定：堆在地上
				d["rot"] = randf_range(-0.25, 0.25)
				d["done"] = true
				if earth == null:
					pile.append(d)
		d["p"] = p
		d["v"] = v
	slabs = slabs.filter(func(d): return not d.has("done") and float(d["life"]) > 0.0)
	while pile.size() > 56:
		pile.pop_front()


# ------------------------------------------------------------------
# 主角動畫
# ------------------------------------------------------------------

func _resolve_anim(key: String) -> String:
	var k := key
	for n in 6:
		if anims.has(k):
			return k
		k = String(ANIM_FALLBACK.get(k, "idle"))
	return "idle"


func _player_action() -> String:
	if state == "gameover":
		return "die"
	if p_hurt_t > 0.0:
		return "hurt"
	if p_attack_t > 0.0:
		if p_move != "":
			return String(MOVES[p_move]["anim"])
		return "slash%d" % maxi(1, p_combo) if p_combo > 0 else "slash1"
	if p_dash_t > 0.0:
		return "dash"
	if not p_floor:
		return "jump" if p_vel.y < 0.0 else "fall"
	if state == "clear":
		return "win"
	if absf(p_vel.x) > 1.0:
		return "run"
	return "idle"


func _anim_frame() -> Dictionary:
	var want := _player_action()
	var key := _resolve_anim(want)
	var a: Dictionary = anims[key]
	var frames: Array = a["frames"]
	var n := frames.size()
	var idx := 0
	if want == "spin":
		idx = int(anim_t * 20.0) % n
	elif want == "icefall":
		idx = mini(n - 1, int(anim_t / 0.08))
	elif want.begins_with("slash") or want in ["upslash", "dashslash", "quake"]:
		idx = clampi(int((1.0 - p_attack_t / p_attack_dur) * n), 0, n - 1)
	elif want == "die":
		idx = mini(n - 1, int(anim_t * float(a["fps"])))
	else:
		idx = int(anim_t * float(a["fps"])) % n
	return frames[clampi(idx, 0, n - 1)]


func _update_player_sprite(dt: float) -> void:
	player_spr.visible = state != "title" and state != "story" and state != "turn" and state != "ending"
	var want := _player_action()
	if want != anim_key:
		anim_key = want
		anim_t = 0.0
	anim_t += dt
	var fr := _anim_frame()
	var tx: Texture2D = fr["tex"]
	player_spr.texture = tx
	player_spr.flip_h = p_face < 0
	var ax := float(fr["ax"]) if p_face > 0 else 1.0 - float(fr["ax"])
	player_spr.offset = Vector2(-ax * tx.get_width(), -float(fr["ay"]) * tx.get_height())
	player_spr.position = p_pos
	player_spr.rotation = 0.0
	if p_move == "spin" and not anims.has("spin"):
		player_spr.position = p_pos + Vector2(0, -55) + Vector2(0, 55).rotated(anim_t * 22.0 * p_face)
		player_spr.rotation = anim_t * 22.0 * p_face
	# 沒有跑步圖時用彈跳代替
	if want == "run" and not anims.has("run"):
		player_spr.position.y -= absf(sin(t * 14.0)) * 4.0
	var blink := p_inv_t > 0.0 and int(t * 20.0) % 2 == 0 and state == "play"
	player_spr.modulate = Color(1, 0.55, 0.55) if p_hurt_t > 0.0 else Color(1, 1, 1, 0.35 if blink else 1.0)


# ==================================================================
# 繪圖工具
# ==================================================================
## 把很多小四邊形合成「一次」繪圖。
## 沙威瑪、遠景巨瑪、削下來的肉片都是上千個小貼圖塊，一塊一次繪圖在手機/網頁上會嚴重掉幀。
## 作法：把肉、生肉、沙威核、白色、圓點拼成一張大圖，所有頂點收集起來一次送出。

func _build_atlas() -> void:
	var srcs := [meat_tex, raw_tex, core_tex]
	var w := 1024
	var h := 400
	var gap := 4
	var total_h := (h + gap) * 3 + 136
	var img := Image.create(w, total_h, false, Image.FORMAT_RGBA8)
	atlas_uv.clear()
	for k in 3:
		var src: Image = (srcs[k] as Texture2D).get_image()
		if src.is_compressed():
			src.decompress()
		src.convert(Image.FORMAT_RGBA8)
		if src.get_width() != w or src.get_height() != h:
			src.resize(w, h)
		var y := k * (h + gap)
		img.blit_rect(src, Rect2i(0, 0, w, h), Vector2i(0, y))
		atlas_uv.append(Rect2(0.5 / w, (y + 0.5) / total_h, (w - 1.0) / w, (h - 1.0) / total_h))
	var sy := (h + gap) * 3
	img.fill_rect(Rect2i(0, sy, 64, 64), Color.WHITE)
	atlas_uv.append(Rect2(24.0 / w, (sy + 24.0) / total_h, 16.0 / w, 16.0 / total_h))
	var dot := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var d := Vector2(x - 63.5, y - 63.5).length()
			dot.set_pixel(x, y, Color(1, 1, 1, clampf(63.0 - d, 0.0, 1.0)))
	img.blit_rect(dot, Rect2i(0, 0, 128, 128), Vector2i(80, sy))
	atlas_uv.append(Rect2(80.0 / w, float(sy) / total_h, 128.0 / w, 128.0 / total_h))
	atlas_tex = ImageTexture.create_from_image(img)
	dot.resize(40, 40, Image.INTERPOLATE_LANCZOS)
	dot_tex = ImageTexture.create_from_image(dot)


func _b_add(pts: Array, cols: Array, uvs: Array) -> void:
	var n := b_pts.size()
	for k in 4:
		b_pts.append(pts[k])
		b_cols.append(cols[k])
		b_uvs.append(uvs[k])
	b_idx.append_array([n, n + 1, n + 2, n, n + 2, n + 3])


## 貼圖四邊形 (上下兩色)
func _b_tex(layer: int, pts: Array, ct: Color, cb: Color, u0: float, u1: float, v0: float, v1: float) -> void:
	var r: Rect2 = atlas_uv[layer]
	if u1 > 1.0:
		u0 -= u1 - 1.0
		u1 = 1.0
	var xa := r.position.x + r.size.x * u0
	var xb := r.position.x + r.size.x * u1
	var ya := r.position.y + r.size.y * clampf(v0, 0.0, 1.0)
	var yb := r.position.y + r.size.y * clampf(v1, 0.0, 1.0)
	_b_add(pts, [ct, ct, cb, cb], [Vector2(xa, ya), Vector2(xb, ya), Vector2(xb, yb), Vector2(xa, yb)])


## 純色四邊形
func _b_quad(pts: Array, col: Color) -> void:
	var c: Vector2 = Rect2(atlas_uv[A_WHITE]).get_center()
	_b_add(pts, [col, col, col, col], [c, c, c, c])


func _b_ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var r: Rect2 = atlas_uv[A_DOT]
	_b_add([c + Vector2(-rx, -ry), c + Vector2(rx, -ry), c + Vector2(rx, ry), c + Vector2(-rx, ry)], [col, col, col, col],
		[r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


func _b_line(a: Vector2, b: Vector2, col: Color, w: float) -> void:
	var n := (b - a).orthogonal().normalized() * w * 0.5
	_b_quad([a + n, b + n, b - n, a - n], col)


func _b_flush(ci: CanvasItem) -> void:
	if b_idx.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), b_idx, b_pts, b_cols, b_uvs, PackedInt32Array(), PackedFloat32Array(), atlas_tex.get_rid())
	b_pts.clear()
	b_cols.clear()
	b_uvs.clear()
	b_idx.clear()


func _quad(ci: CanvasItem, pts: Array, col: Color) -> void:
	ci.draw_primitive(PackedVector2Array(pts), PackedColorArray([col, col, col, col]), PackedVector2Array())


const QUAD_IDX := [0, 1, 2, 0, 2, 3]


func _quad_grad(ci: CanvasItem, a: Vector2, b: Vector2, c: Vector2, d: Vector2, ct: Color, cb: Color) -> void:
	ci.draw_primitive(PackedVector2Array([a, b, c, d]), PackedColorArray([ct, ct, cb, cb]), PackedVector2Array())


func _ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color) -> void:
	ci.draw_texture_rect(dot_tex, Rect2(c.x - rx, c.y - ry, rx * 2.0, ry * 2.0), false, col)


func _dot(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	_ellipse(ci, c, r, r, col)


func _text(ci: CanvasItem, s: String, x: float, y: float, size: int, col: Color, outline := 6, ocol := Color(0, 0, 0, 0.9), sc := 1.0) -> void:
	var pos := Vector2(x - 480.0, y)
	if sc != 1.0:
		ci.draw_set_transform(Vector2(x, y), 0.0, Vector2(sc, sc))
		pos = Vector2(-480.0, 0.0)
	if outline > 0:
		ci.draw_string_outline(font, pos, s, HORIZONTAL_ALIGNMENT_CENTER, 960.0, size, outline, ocol)
	ci.draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_CENTER, 960.0, size, col)
	if sc != 1.0:
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 遠方佔據城市的巨大沙威瑪：覆蓋率越高越大，還會一直呼吸

# ------------------------------------------------------------------
# 背景：夜晚街頭的沙威瑪攤
# ------------------------------------------------------------------

func _draw_far(ci: CanvasItem, tx: Texture2D, scroll: float, y: float) -> void:
	var w := float(tx.get_width())
	var x := fposmod(-scroll, w) - w
	while x < W + 20.0:
		if x + w > -20.0:
			ci.draw_texture(tx, Vector2(x, y))
		x += w


## 遠景是一張手繪夜市圖 (左右可接)，攤販和餐車在中景用比較快的速度捲動
func _draw_bg(ci: CanvasItem) -> void:
	var seg: Dictionary = SEGMENTS[stage]
	var space: bool = earth != null
	var far := tex_opt("bg/" + String(seg["bg"]))
	ci.draw_rect(Rect2(-30, cam_y - 30.0, W + 60, H + 90), Color(0.02, 0.01, 0.06) if space else Color(0.055, 0.035, 0.11))
	# 往上跳時看到的星星
	if space or cam_y < -4.0:
		for k in 46:
			var sx := fposmod(k * 137.5 - phi * 20.0, W)
			var sy := cam_y + fposmod(k * 71.3 - cam_y * 0.2, H)
			ci.draw_rect(Rect2(sx, sy, 2, 2), Color(1, 1, 1, 0.25 + 0.2 * sin(t * 2.0 + k)))
	if space:
		if far:
			_draw_far(ci, far, phi * 60.0, cam_y)
		# 大氣層光暈
		ci.draw_arc(Vector2(CX, 1156.0), 700.0, -PI * 0.5 - 0.9, -PI * 0.5 + 0.9, 48, Color(1.0, 0.65, 0.3, 0.14), 40.0)
		return
	var by := cam_y * 0.72
	if far:
		_draw_far(ci, far, phi * 100.0, by)
	else:
		_quad_grad(ci, Vector2(-20, by), Vector2(W + 20, by), Vector2(W + 20, FLOOR_Y), Vector2(-20, FLOOR_Y), Color(0.05, 0.03, 0.12), Color(0.36, 0.12, 0.22))
	# 中景：攤販與餐車
	var names := ["props/stall_a", "props/truck_a", "props/stall_b", "props/truck_b"]
	var gap := 430.0
	var span := gap * 4.0
	for k in 4:
		var tx := tex_opt(names[(k + stage) % 4])
		if not tx:
			continue
		var h := minf(215.0, 340.0 * tx.get_height() / tx.get_width())
		var w := h * tx.get_width() / tx.get_height()
		var x := fposmod(k * gap + 30.0 - phi * 150.0 + 420.0, span) - 420.0
		if x < W + 20.0 and x + w > -20.0:
			ci.draw_texture_rect(tx, Rect2(x, FLOOR_Y - h - 2.0, w, h), false, Color(0.74, 0.7, 0.76))
	# 烤爐
	if shaw:
		var ht := tex_opt("props/heater")
		var hh := shaw.bot - shaw.top + 96.0
		var hw := maxf(330.0, shaw.r_max * 2.7)
		var r := Rect2(CX - hw * 0.5, FLOOR_Y - hh, hw, hh)
		if ht:
			ci.draw_texture_rect(ht, r, false, Color(0.9, 0.88, 0.88))
		else:
			ci.draw_rect(r, Color(0.14, 0.12, 0.14, 0.9))
			var y := r.position.y + 24.0
			while y < FLOOR_Y - 20.0:
				var fl := 0.75 + 0.25 * sin(t * 6.0 + y)
				ci.draw_rect(Rect2(r.position.x + 18, y, hw - 36, 8), Color(1.0, 0.6, 0.18, 0.75 * fl))
				y += 44.0
	# 地板：夜市路面
	_quad_grad(ci, Vector2(-20, FLOOR_Y), Vector2(W + 20, FLOOR_Y), Vector2(W + 20, H + 20), Vector2(-20, H + 20), Color(0.27, 0.22, 0.25), Color(0.1, 0.08, 0.11))
	ci.draw_line(Vector2(0, FLOOR_Y), Vector2(W, FLOOR_Y), Color(1.0, 0.75, 0.45, 0.8), 2)
	var foff := fposmod(-phi * 150.0, 80.0)
	for k in range(-8, 9):
		var x0 := CX + k * 80.0 + foff
		ci.draw_line(Vector2(x0, FLOOR_Y), Vector2(CX + (x0 - CX) * 1.9, H), Color(0, 0, 0, 0.3), 2)
	for y in [FLOOR_Y + 18.0, FLOOR_Y + 42.0]:
		ci.draw_line(Vector2(0, y), Vector2(W, y), Color(0, 0, 0, 0.25), 2)


# ------------------------------------------------------------------
# 沙威瑪本體 (貼圖)
# ------------------------------------------------------------------

func _draw_shawarma(ci: CanvasItem) -> void:
	if earth:
		earth.draw(self, ci)
		return
	var s := shaw
	if s == null or (state == "play" and shaw_state == "explode"):
		return
	var cx := s.cx
	# 底盤 + 烤叉 + 吊架
	_ellipse(ci, Vector2(cx, s.bot + 10), s.r_max + 24, (s.r_max + 24) * Shawarma.ELL + 4, Color(0, 0, 0, 0.35))
	_ellipse(ci, Vector2(cx, s.bot + 6), s.r_max + 18, (s.r_max + 18) * Shawarma.ELL, Color(0.24, 0.25, 0.3))
	_ellipse(ci, Vector2(cx, s.bot + 1), s.r_max + 14, (s.r_max + 14) * Shawarma.ELL, Color(0.52, 0.54, 0.6))
	# 烤叉與木把手
	ci.draw_rect(Rect2(cx - 6, s.top - 62, 12, 66), Color(0.55, 0.52, 0.5))
	ci.draw_rect(Rect2(cx - 6, s.top - 62, 4, 66), Color(0.9, 0.86, 0.8))
	ci.draw_rect(Rect2(cx - 24, s.top - 72, 48, 12), Color(0.42, 0.25, 0.13))

	var deco: Array = []      # 泡泡與刀痕畫在肉的上面
	var order: Array = []
	for c in NCOL:
		var a0 := s.col_angle(c, phi)
		order.append([cos(a0 + STEP * 0.5), c, a0])
	order.sort_custom(func(x, y): return x[0] < y[0])

	# 頂面
	var capcol := PackedColorArray([Color(0.93, 0.62, 0.22)])
	var capc := Vector2(cx + s.kx, s.top)
	for c in NCOL:
		var a0 := c * STEP + s.spin - phi
		var r0 := s.cell_radius(c * s.nrow)
		ci.draw_primitive(PackedVector2Array([capc, s.pp(r0, a0, s.top), s.pp(r0, a0 + STEP, s.top)]), capcol, PackedVector2Array())
	_ellipse(ci, capc, s.r_core * 0.9, s.r_core * 0.9 * Shawarma.ELL, Color(1.0, 0.76, 0.34))
	# 頂端插一顆檸檬 / 番茄 / 辣椒 (真的沙威瑪攤會這樣放)
	var top_col := Color(1.0, 0.82, 0.15)
	if s.kind == "beef":
		top_col = Color(0.9, 0.2, 0.12)
	elif s.kind == "spicy":
		top_col = Color(0.95, 0.1, 0.05)
	var tr := 20.0 if s.is_boss else 15.0
	var tp := capc + Vector2(0, -tr + 4)
	if s.kind == "spicy":
		_ellipse(ci, tp + Vector2(0, -4), 7, tr + 2, top_col)
		ci.draw_line(tp + Vector2(0, -tr - 4), tp + Vector2(4, -tr - 12), Color(0.2, 0.6, 0.15), 4)
	else:
		_ellipse(ci, tp, tr, tr * 0.92, top_col.darkened(0.25))
		_ellipse(ci, tp + Vector2(-1.5, -1.5), tr - 2.5, tr * 0.92 - 2.5, top_col)
		_ellipse(ci, tp + Vector2(-tr * 0.35, -tr * 0.4), tr * 0.28, tr * 0.2, Color(1, 1, 0.9, 0.85))
	ci.draw_rect(Rect2(tp.x - 3, tp.y - tr - 16, 6, 12), Color(0.8, 0.82, 0.88))

	var pulse := 0.5 + 0.5 * sin(t * (10.0 if s.core_phase else 3.0))
	var vtot := 6.0 * ROW_H   # 貼圖高度代表 6 列
	for item in order:
		var cm: float = item[0]
		if cm < -0.3:
			continue
		var c: int = item[1]
		var a0: float = item[2]
		var a1 := a0 + STEP
		var am := a0 + STEP * 0.5
		var light := 0.55 + 0.55 * clampf(cos(am + 0.45), 0.0, 1.0)
		var u0 := float(c) / NCOL
		var u1 := float(c + 1) / NCOL
		# 沙威核
		var core_col := Color(light, light, light)
		if s.core_phase:
			core_col = core_col.lerp(Color(1.0, 0.55, 0.3), 0.3 + 0.3 * pulse)
			if s.core_flash > 0.0:
				core_col = Color(1.6, 1.6, 1.6)
		var ct := s.top
		while ct < s.bot - 1.0:
			var cb := minf(s.bot, ct + vtot)
			_b_tex(A_CORE, [s.pp(s.r_core, a0, ct), s.pp(s.r_core, a1, ct), s.pp(s.r_core, a1, cb), s.pp(s.r_core, a0, cb)], core_col, core_col, u0, u1, 0.0, (cb - ct) / vtot)
			ct = cb

		for r in s.nrow:
			var i := c * s.nrow + r
			var m := s.meat[i]
			var yt := s.row_y(r)
			var yb := yt + ROW_H
			if yb < cam_y - 60.0 or yt > cam_y + H + 40.0:
				continue
			var v0 := (r % 6) * ROW_H / vtot
			var v1 := v0 + ROW_H / vtot
			if m <= 0.0:
				if s.seed_t[i] > 0.0 and cm > 0.0:
					# 肉芽在核上蠢蠢欲動
					var sp := s.seed_t[i] / s.seed_delay
					var ym := (yt + yb) * 0.5
					var wob := sin(t * 18.0 + s.rnd[i] * 9.0) * 2.0 * sp
					var rr := s.r_core + 2.0 + 4.0 * sp
					var sc := Color(1, 1, 0.95, 0.3 + 0.6 * sp)
					_b_tex(A_RAW, [s.pp(rr, a0 + STEP * 0.15, ym - 10 * sp - wob), s.pp(rr, a1 - STEP * 0.15, ym - 10 * sp + wob), s.pp(rr, a1 - STEP * 0.15, ym + 10 * sp), s.pp(rr, a0 + STEP * 0.15, ym + 10 * sp)], sc, sc, u0, u1, v0, v1)
				continue
			var rad := s.cell_radius(i)
			var tt := m / Shawarma.MEAT_MAX
			var col := Color(s.tint.r * light, s.tint.g * light, s.tint.b * light)
			if s.flash[i] > 0.0:
				col = col.lerp(Color(1.4, 1.3, 1.2), 0.5)
			var raw_a := maxf(s.fresh[i], (1.0 - tt) * 0.55)
			var raw_col := Color(light, light, light, raw_a)
			# 上方那格比較薄 → 露出這格頂面 (切面，用生肉圖)
			if r > 0:
				var ra := s.cell_radius(i - 1)
				if ra < rad - 0.5:
					var tc := Color(light * 1.1, light, light)
					_b_tex(A_RAW, [s.pp(ra, a0, yt), s.pp(ra, a1, yt), s.pp(rad, a1, yt), s.pp(rad, a0, yt)], tc, tc, u0, u1, v0, v0 + 0.04)
			# 旁邊那格比較薄 → 露出側面
			var nc := (c + 1) % NCOL if am < 0.0 else (c - 1 + NCOL) % NCOL
			var sa := a1 if am < 0.0 else a0
			var rn := s.cell_radius(nc * s.nrow + r)
			if rn < rad - 0.5:
				var side_c := Color(light * 0.9, light * 0.72, light * 0.55)
				_b_tex(A_RAW, [s.pp(rn, sa, yt), s.pp(rad, sa, yt), s.pp(rad, sa, yb), s.pp(rn, sa, yb)], side_c, side_c, u0, u0 + 0.12, v0, v1)
			# 正面：一片一片疊起來的薄肉，邊緣凹凸不平 (參考真的沙威瑪)
			var c1 := (c + 1) % NCOL
			var shh := ROW_H / Shawarma.SLICES
			var jag_amp := 7.0 * clampf(tt * 1.5, 0.2, 1.0)
			var prev0 := 0.0
			var prev1 := 0.0
			for k in Shawarma.SLICES:
				var kk := r * Shawarma.SLICES + k
				var j0 := s.slice_jag(c, kk)
				var j1 := s.slice_jag(c1, kk)
				var r0 := rad + j0 * jag_amp
				var r1 := rad + j1 * jag_amp
				var ys := yt + k * shh
				var ye := ys + shh
				var vs := v0 + (v1 - v0) * k / Shawarma.SLICES
				var ve := vs + (v1 - v0) / Shawarma.SLICES
				var br := 1.0 + (j0 + j1) * 0.18
				var ctop := Color(col.r * br * 1.1, col.g * br * 1.08, col.b * br * 1.0)   # 上緣烤得酥脆金黃
				var cbot := Color(col.r * br * 0.86, col.g * br * 0.74, col.b * br * 0.6)  # 下緣是片與片之間的陰影
				# 這片比上一片凸出來 → 看得到它的頂面
				if k > 0 and (r0 > prev0 + 1.0 or r1 > prev1 + 1.0):
					_b_quad([s.pp(minf(prev0, r0), a0, ys), s.pp(minf(prev1, r1), a1, ys), s.pp(r1, a1, ys), s.pp(r0, a0, ys)], ctop.lightened(0.12))
				var sl := [s.pp(r0, a0, ys), s.pp(r1, a1, ys), s.pp(r1, a1, ye), s.pp(r0, a0, ye)]
				_b_tex(A_MEAT, sl, ctop, cbot, u0, u1, vs, ve)
				if raw_a > 0.03:
					_b_tex(A_RAW, sl, Color(light * 1.05, light, light, raw_a), Color(light * 0.9, light * 0.82, light * 0.74, raw_a), u0, u1, vs, ve)
				prev0 = r0
				prev1 = r1
			if cm > 0.3:
				# 生肉表面冒泡泡 (長肉中)
				if s.fresh[i] > 0.25:
					for k in 2:
						var ph := fmod(t * 0.9 + s.rnd[i] * 3.0 + k * 0.5, 1.0)
						var bp := s.pp(rad + 1.0, a0 + STEP * (0.25 + 0.5 * fmod(s.rnd[i] * (k + 3.7), 1.0)), yt + ROW_H * (0.3 + 0.4 * k))
						deco.append([bp, 1.5 + 3.5 * ph, Color(1, 0.95, 0.85, (1.0 - ph) * s.fresh[i] * 0.55)])
				# 刀痕
				if s.cut[i] > 0.0:
					var cp := s.pp(rad + 1.0, am, (yt + yb) * 0.5)
					deco.append([cp, 0.0, Color(1, 0.85, 0.7, s.cut[i] * 5.0)])

	_b_flush(ci)
	for q in deco:
		var p: Vector2 = q[0]
		if float(q[1]) > 0.0:
			_dot(ci, p, float(q[1]), q[2])
		else:
			ci.draw_line(p + Vector2(-14, -10), p + Vector2(14, 10), q[2], 3.0)

	# 往下流的肉汁
	for d in s.drips:
		var c: int = d["c"]
		var a := s.col_angle(c, phi) + STEP * 0.5
		if cos(a) < 0.15:
			continue
		var y := float(d["y"])
		var r := clampi(int((y - s.top) / ROW_H), 0, s.nrow - 1)
		var rad := s.cell_radius(c * s.nrow + r) + 1.5
		var p := s.pp(rad, a, y)
		var ln := float(d["len"])
		# 蒜味白醬往下流
		_ellipse(ci, p, 2.8, ln * 0.5, Color(1.0, 0.98, 0.9, 0.95))
		ci.draw_line(p + Vector2(0, -ln * 0.9), p, Color(1.0, 0.97, 0.86, 0.75), 2.2)

	# 沙威核的眼睛
	if s.core_phase:
		var es := 1.0 if s.is_boss else 0.7
		var ec := Vector2(cx + s.kx * 0.5, clampf(cam_y + 340.0, s.top + 60.0, s.bot - 60.0) if s.nrow > 7 else (s.top + s.bot) * 0.5 + Shawarma.ELL * s.r_core)
		_ellipse(ci, ec, 46 * es, 30 * es, Color(0.1, 0.02, 0.02))
		_ellipse(ci, ec, 40 * es, 24 * es, Color(1, 0.95, 0.8) if s.core_flash <= 0.0 else Color(1, 0.3, 0.3))
		var look := clampf((p_pos.x - cx) / 200.0, -1.0, 1.0)
		var iris := ec + Vector2(look * 20.0 * es, clampf((p_pos.y - 60 - ec.y) / 200.0, -1, 1) * 8.0 * es)
		_ellipse(ci, iris, 15 * es, 15 * es, Color(0.85, 0.1, 0.05))
		_ellipse(ci, iris, 6 * es, 9 * es, Color(0.05, 0, 0))
		ci.draw_line(ec + Vector2(-46, -40) * es, ec + Vector2(-8, -28) * es, Color(0.1, 0.02, 0.02), 6 * es)
		ci.draw_line(ec + Vector2(46, -40) * es, ec + Vector2(8, -28) * es, Color(0.1, 0.02, 0.02), 6 * es)


## 加亮層：油亮反光、烤爐映在邊緣的橘光、沙威核發光

func _draw_glow(ci: CanvasItem) -> void:
	var s := shaw
	if s == null or (state == "play" and shaw_state == "explode"):
		return
	var pulse := 0.5 + 0.5 * sin(t * (10.0 if s.core_phase else 3.0))
	for c in NCOL:
		var a0 := s.col_angle(c, phi)
		var a1 := a0 + STEP
		var am := a0 + STEP * 0.5
		var cm := cos(am)
		if cm < 0.0:
			continue
		var spec := pow(maxf(0.0, cos(am + 0.55)), 14.0) * 0.18
		var rim := pow(clampf(1.0 - cm, 0.0, 1.0), 4.0) * 0.55
		for r in s.nrow:
			var i := c * s.nrow + r
			var yt := s.row_y(r)
			if yt + ROW_H < cam_y - 60.0 or yt > cam_y + H + 40.0:
				continue
			if s.meat[i] <= 0.0:
				if s.core_phase:
					var g := Color(0.6, 0.25, 0.05) * (0.3 + 0.4 * pulse) * cm
					_b_quad([s.pp(s.r_core, a0, yt), s.pp(s.r_core, a1, yt), s.pp(s.r_core, a1, yt + ROW_H), s.pp(s.r_core, a0, yt + ROW_H)], g)
				continue
			var rad := s.cell_radius(i)
			var pts := [s.pp(rad, a0, yt), s.pp(rad, a1, yt), s.pp(rad, a1, yt + ROW_H), s.pp(rad, a0, yt + ROW_H)]
			var gl := Color(spec * 1.0, spec * 0.85, spec * 0.6) + Color(rim, rim * 0.4, rim * 0.05)
			if s.rage:
				gl += Color(0.3, 0.05, 0.0) * s.rage_k * (0.55 + 0.45 * sin(t * 13.0))
			if s.bulge[i] > 0.0:
				gl += Color(0.22, 0.18, 0.08) * s.bulge[i]
			_b_quad(pts, gl)
			# 油花閃光
			if s.rnd[i] > 0.6 and cm > 0.4:
				var tw := pow(maxf(0.0, sin(t * 3.0 + s.rnd[i] * 40.0)), 8.0)
				if tw > 0.05:
					var gp := s.pp(rad + 1.0, a0 + STEP * s.rnd[i], yt + ROW_H * fmod(s.rnd[i] * 7.3, 1.0))
					var gc := Color(1, 0.9, 0.6, 1) * tw * 0.9
					ci.draw_line(gp + Vector2(-5, 0), gp + Vector2(5, 0), gc, 1.5)
					ci.draw_line(gp + Vector2(0, -5), gp + Vector2(0, 5), gc, 1.5)
	_b_flush(ci)
	if s.rage:
		# 高速旋轉的風切線
		var h := s.bot - s.top
		for k in 6:
			var yy := s.top + h * fposmod(k * 0.173 + 0.07, 1.0)
			var a0 := fposmod(t * (9.0 + k) + k * 2.1, TAU)
			var line := PackedVector2Array()
			for j in 7:
				var a := a0 + j * 0.2
				line.append(Vector2(s.cx + (s.r_max + 14.0 + k * 3.0) * sin(a), yy + (s.r_max + 14.0) * Shawarma.ELL * cos(a)))
			ci.draw_polyline(line, Color(1.0, 0.6, 0.25, 0.55 * s.rage_k), 3.0)
		if not s.core_phase and fling_t < 0.45 and int(t * 14.0) % 2 == 0:
			for side in [-1.0, 1.0]:
				_text(ci, "！", s.cx + side * (s.r_max + 30.0), maxf(s.top + 40.0, cam_y + 150.0), 46, Color(1.0, 0.35, 0.1), 8, Color(1, 1, 0.8))


# ------------------------------------------------------------------
# 特效層
# ------------------------------------------------------------------

func _draw_fx_back(ci: CanvasItem) -> void:
	for d in pile:
		_b_slab(d, 1.0)
	_b_flush(ci)
	for g in ghosts:
		var fr: Dictionary = g["fr"]
		var tx: Texture2D = fr["tex"]
		var f := float(g["f"])
		ci.draw_set_transform(Vector2(g["p"]), 0.0, Vector2(0.5 * f, 0.5))
		var gc: Color = g.get("c", Color(0.3, 1.0, 0.6))
		gc.a = float(g["life"]) * 2.4
		ci.draw_texture(tx, Vector2(-float(fr["ax"]) * tx.get_width(), -float(fr["ay"]) * tx.get_height()), gc)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for d in drops:
		var x := float(d["x"])
		var y := float(d["y"])
		if float(d["warn"]) > 0.0:
			var s := 1.0 - float(d["warn"]) / 0.7
			_ellipse(ci, Vector2(x, y + 4), 4 + 5 * s, 3 + 6 * s, Color(1.0, 0.8, 0.2, 0.8))
			ci.draw_line(Vector2(x, y + 14), Vector2(x, floor_at(x)), Color(1, 0.8, 0.2, 0.12 * s), 10)
		else:
			_ellipse(ci, Vector2(x, y - 8), 6, 12, Color(1.0, 0.7, 0.1, 0.5))
			_ellipse(ci, Vector2(x, y), 9, 11, Color(1.0, 0.85, 0.3))
			_ellipse(ci, Vector2(x - 3, y - 3), 3, 4, Color(1, 1, 0.9))
	for w in waves:
		var x := float(w["x"])
		var fy := floor_at(x)
		for k in 3:
			var hh := 46.0 - k * 12.0
			ci.draw_line(Vector2(x - float(w["dir"]) * k * 8.0, fy), Vector2(x - float(w["dir"]) * k * 8.0, fy - hh), Color(1.0, 0.5 + k * 0.2, 0.15, 0.9 - k * 0.25), 7.0 - k * 2.0)
	for p in particles:
		var k: String = p["k"]
		if k == "steam" or k == "smoke":
			var c: Color = p["c"]
			c.a *= clampf(float(p["life"]) / float(p["max"]) * 1.5, 0.0, 1.0)
			_dot(ci, Vector2(p["p"]), float(p["s"]), c)


func _draw_fx_front(ci: CanvasItem) -> void:
	mobs.draw(ci)
	ult.draw(ci)
	for d in slabs:
		_b_slab(d, clampf(float(d["life"]) * 3.0, 0.0, 1.0))
	# 甩過來打人的肉片：紅熱外圈 + 落點警示，要跟一般碎肉分得出來
	for f in flung:
		var to := float(f["to"])
		var blink := 0.5 + 0.5 * sin(t * 18.0)
		_b_ellipse(Vector2(to, floor_at(to) + 2.0), 40.0, 11.0, Color(1.0, 0.1, 0.05, 0.45 + 0.4 * blink))
		_b_ellipse(Vector2(f["p"]), 46.0, 42.0, Color(1.0, 0.08, 0.02, 0.55))
		_b_ellipse(Vector2(f["p"]), 31.0, 28.0, Color(1.0, 0.93, 0.35, 0.8))
	_b_flush(ci)
	for f in flung:
		_b_slab(f, 1.0)
	for p in particles:
		if p["k"] == "chunk":
			var reg: Rect2 = p["reg"]
			_b_slab({"p": p["p"], "rot": p["rot"], "s": float(p["s"]) * 1.5, "shape": int(reg.position.x) % slab_shapes.size(),
				"u": reg.position.x / 1500.0, "w": reg.position.y / 600.0, "c": Color.WHITE}, clampf(float(p["life"]) / float(p["max"]) * 2.0, 0.0, 1.0))
	_b_flush(ci)
	for p in particles:
		var k: String = p["k"]
		var al := clampf(float(p["life"]) / float(p["max"]) * 2.0, 0.0, 1.0)
		var pos := Vector2(p["p"])
		var s := float(p["s"])
		if k == "juice":
			# 亮晶晶的肉汁滴：沿著速度方向拉長
			var v := Vector2(p["v"])
			var c: Color = p["c"]
			c.a = al
			var dir := v.normalized() if v.length() > 1.0 else Vector2.DOWN
			var ln := clampf(v.length() * 0.02, 1.0, 3.0)
			ci.draw_line(pos - dir * s * ln, pos, c, s)
			_dot(ci, pos, s * 0.55, c)
			_dot(ci, pos - Vector2(s * 0.2, s * 0.2), s * 0.22, Color(1, 0.95, 0.8, al * 0.9))
		elif k == "shard":
			var d := Vector2.from_angle(Vector2(p["v"]).angle())
			var side := Vector2(-d.y, d.x) * s * 0.3
			var c: Color = p["c"]
			c.a = al
			ci.draw_primitive(PackedVector2Array([pos + d * s, pos + side, pos - d * s, pos - side]), PackedColorArray([c, c, c, c]), PackedVector2Array())
		elif k == "pink":
			var c: Color = p["c"]
			c.a = al
			_dot(ci, pos, s, c)
	for p in popups:
		var a := clampf(float(p["life"]) * 4.0, 0.0, 1.0)
		var c: Color = p["c"]
		c.a = a
		var age := float(p["max"]) - float(p["life"])
		var pop := 1.0 + maxf(0.0, 1.0 - age / 0.09) * 0.7
		_text(ci, String(p["s"]), Vector2(p["p"]).x, Vector2(p["p"]).y, int(p["size"]), c, 7, Color(0.25, 0.06, 0.0, 0.9 * a), pop)
	if shaw and state == "play" and shaw_state == "fight" and shaw.core_phase:
		# 沙威核的求饒
		var tw := font.get_string_size(core_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 26.0
		var bx := clampf(shaw.cx + shaw.r_core + 10.0, 0.0, W - tw - 70.0)
		var by := shaw.top + 6.0 + sin(t * 8.0) * 2.0
		ci.draw_rect(Rect2(bx, by, tw, 34), Color(1, 1, 1, 0.95))
		ci.draw_rect(Rect2(bx, by, tw, 34), Color(0.1, 0.05, 0.05), false, 2.5)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(bx + 12, by + 33), Vector2(bx + 30, by + 33), Vector2(bx - 8, by + 52)]), Color(1, 1, 1, 0.95))
		ci.draw_string(font, Vector2(bx + 13, by + 24), core_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.15, 0.05, 0.05))


## 光劍刀光：粗的新月形，快速劃開再淡出 (三層：外光暈 / 綠色本體 / 白色刀芯)

func _slash_fx(c: Vector2, r: float, a0: float, sweep: float, w: float, life: float) -> void:
	life *= 1.3
	w *= 1.35
	arcs.append({"c": c, "r": r, "a0": a0, "sweep": sweep, "w": w, "life": life, "max": life, "echo": 0.0, "col": blade_col})
	# 殘影：稍微落後、大一點、比較淡
	arcs.append({"c": c, "r": r * 1.12, "a0": a0 - sweep * 0.08, "sweep": sweep, "w": w * 0.7, "life": life * 1.25, "max": life * 1.25, "echo": 1.0, "col": blade_col})


func _draw_crescent(ci: CanvasItem, a: Dictionary) -> void:
	var p := 1.0 - float(a["life"]) / float(a["max"])
	var reveal := 1.0 - pow(1.0 - clampf(p / 0.4, 0.0, 1.0), 3.0)
	var fade := 1.0 if p < 0.4 else clampf((1.0 - p) / 0.6, 0.0, 1.0)
	var tail := maxf(0.0, reveal - 0.95)
	var c: Vector2 = a["c"]
	var r := float(a["r"]) * (1.0 + 0.08 * p)
	var a0 := float(a["a0"])
	var sweep := float(a["sweep"])
	var w := float(a["w"])
	var n := 26
	for layer in 3:
		var ws: float = [2.6, 1.15, 0.42][layer]
		var base: Color = BLADE[String(a.get("col", "green"))][layer]
		if float(a.get("echo", 0.0)) > 0.0:
			base.a *= 0.35
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var idx := PackedInt32Array()
		for k in n + 1:
			var u := float(k) / n
			var tu := lerpf(tail, reveal, u)
			var ang := a0 + sweep * tu
			var th := w * ws * pow(u, 0.6) * (1.0 - pow(u, 10.0) * 0.6)
			var d := Vector2(cos(ang), sin(ang))
			# 新月：外緣在半徑上，內緣往圓心縮 → 中間最粗
			pts.append(c + d * (r + th * 0.35))
			pts.append(c + d * (r - th * 0.65))
			var col := base
			col.a *= fade * pow(u, 0.8)
			cols.append(col)
			cols.append(col)
			if k > 0:
				var i := k * 2
				idx.append_array([i - 2, i - 1, i, i - 1, i + 1, i])
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, pts, cols)
	# 刀尖的速度線
	if p < 0.5:
		var ang := a0 + sweep * reveal
		var d := Vector2(cos(ang), sin(ang))
		var tg := Vector2(-d.y, d.x) * signf(sweep)
		for j in 3:
			var o := c + d * (r + (j - 1) * w * 0.4)
			ci.draw_line(o, o - tg * (30.0 + j * 12.0) * (1.0 - p * 2.0), Color(0.8, 1.0, 0.85, 0.7 * (1.0 - p * 2.0)), 2.0)


func _draw_fx_add(ci: CanvasItem) -> void:
	for v in vfx:
		var tx: Texture2D = vfx_tex[v["k"]]
		var k := 1.0 - float(v["life"]) / float(v["max"])
		var sz := float(v["s"]) * (0.65 + 0.5 * (1.0 - pow(1.0 - k, 3.0)))
		var al := clampf((1.0 - k) * 1.8, 0.0, 1.0)
		var h := sz * tx.get_height() / tx.get_width()
		ci.draw_set_transform(Vector2(v["p"]), float(v["rot"]), Vector2(float(v["f"]), 1.0))
		ci.draw_texture_rect(tx, Rect2(-sz * 0.5, -h * 0.5, sz, h), false, Color(al, al, al, al))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 雷震爆：從地面竄起的光柱 + 閃電
	for q in pillars:
		var f := clampf(float(q["life"]) / float(q["max"]), 0.0, 1.0)
		var x := float(q["x"])
		var base := floor_at(x)
		var w := float(q["w"]) * (0.4 + f)
		var top := base - 330.0 * minf(1.0, (1.0 - f) * 4.0 + 0.25)
		ci.draw_polygon(PackedVector2Array([Vector2(x - w, base), Vector2(x - w * 0.35, top), Vector2(x + w * 0.35, top), Vector2(x + w, base)]),
			PackedColorArray([Color(1.0, 0.7, 0.1, 0.75 * f), Color(1.0, 0.5, 0.0, 0.0), Color(1.0, 0.5, 0.0, 0.0), Color(1.0, 0.7, 0.1, 0.75 * f)]))
		var zig := PackedVector2Array()
		for j in 9:
			zig.append(Vector2(x + randf_range(-w, w) * 0.7, lerpf(base, top, j / 8.0)))
		ci.draw_polyline(zig, Color(1, 1, 0.85, f), 3.0)
		_ellipse(ci, Vector2(x, base), w * 1.6, w * 0.4, Color(1.0, 0.9, 0.4, 0.8 * f))
	for a in arcs:
		_draw_crescent(ci, a)
	for c in cuts:
		var f := float(c["life"]) / float(c["max"])
		var d := Vector2(c["d"])
		var n := Vector2(-d.y, d.x)
		var mid := Vector2(c["c"])
		var half := float(c["len"]) * 0.5 * minf(1.0, (1.0 - f) * 5.0 + 0.45)
		for layer in 2:
			var w := maxf(1.2, float(c["w"]) * f * (2.6 if layer == 0 else 1.0))
			var col := Color(0.2, 1.0, 0.45, 0.45 * f) if layer == 0 else Color(1, 1, 1, minf(1.0, f * 2.0))
			ci.draw_primitive(PackedVector2Array([mid - d * half, mid + n * w * 0.5, mid + d * half, mid - n * w * 0.5]), PackedColorArray([col, col, col, col]), PackedVector2Array())
	for p in particles:
		if p["k"] == "impact":
			# 命中的星形閃光
			var k := 1.0 - float(p["life"]) / float(p["max"])
			var pos := Vector2(p["p"])
			var sz := float(p["s"]) * (0.6 + k * 1.2)
			var al := 1.0 - k
			for j in 4:
				var ang := float(p["rot"]) + j * PI * 0.5
				var d := Vector2(cos(ang), sin(ang))
				ci.draw_line(pos - d * sz, pos + d * sz, Color(0.6, 1.0, 0.7, al * 0.8), 5.0 * al + 1.0)
				ci.draw_line(pos - d * sz * 0.6, pos + d * sz * 0.6, Color(1, 1, 1, al), 2.0)
			_dot(ci, pos, sz * 0.35 * al + 2.0, Color(1, 1, 0.9, al))
	for p in particles:
		if p["k"] == "spark":
			var c: Color = p["c"]
			c.a = clampf(float(p["life"]) / float(p["max"]) * 2.0, 0.0, 1.0)
			var v := Vector2(p["v"])
			ci.draw_line(Vector2(p["p"]), Vector2(p["p"]) - v * 0.03, c, float(p["s"]))
	if state == "play" and shaw_state == "explode" and shaw:
		var k := clampf(1.0 - shaw_t / 0.5, 0.0, 1.0)
		_dot(ci, Vector2(shaw.cx, (shaw.top + shaw.bot) * 0.5), (shaw.r_max + 80.0) * (1.2 - k * 0.6), Color(1, 0.6, 0.2, 0.5 * k))
	if flash_screen > 0.0:
		ci.draw_rect(Rect2(-40, cam_y - 40, W + 80, H + 80), Color(1, 0.9, 0.7, minf(0.8, flash_screen * 3.0)))


# ------------------------------------------------------------------
# HUD
# ------------------------------------------------------------------

func _fmt_time(sec: float) -> String:
	return "%d:%04.1f" % [int(sec) / 60, fmod(sec, 60.0)]


func _draw_hud(ci: CanvasItem) -> void:
	if state == "title":
		_draw_title(ci)
		return
	if state == "story":
		_draw_story(ci)
		return
	if state == "turn":
		_draw_turn(ci)
		return
	if state == "ending":
		_draw_result(ci)
		return
	# HP
	var hx := 22.0
	var hy := 70.0
	var segs := 20
	ci.draw_rect(Rect2(hx - 5, hy - 5, 28, segs * 8 + 10), Color(0, 0, 0, 0.75))
	ci.draw_rect(Rect2(hx - 5, hy - 5, 28, segs * 8 + 10), Color(0.9, 0.9, 1.0, 0.8), false, 2.0)
	for k in segs:
		var on := k < int(ceil(p_hp / P_HP_MAX * segs))
		var y := hy + (segs - 1 - k) * 8.0
		ci.draw_rect(Rect2(hx, y, 18, 6), Color(1.0, 0.95, 0.5) if on else Color(0.2, 0.2, 0.25))
		if on:
			ci.draw_rect(Rect2(hx, y, 18, 2), Color(1, 1, 1, 0.8))
	var head: Texture2D = anims["idle"]["frames"][0]["tex"]
	var hw := float(head.get_width())
	ci.draw_texture_rect_region(head, Rect2(hx - 12, hy + segs * 8 + 8, 42, 42), Rect2(hw * 0.28, 0, hw * 0.5, hw * 0.5))

	_text(ci, "命 × %d" % p_lives, 90, 106, 19, Color(0.7, 1.0, 0.75) if p_lives > 0 else Color(1.0, 0.45, 0.35), 5)

	var qr := 1.0 - clampf(quake_cd / QUAKE_CD, 0.0, 1.0)
	ci.draw_rect(Rect2(52, 66, 112, 15), Color(0, 0, 0, 0.7))
	ci.draw_rect(Rect2(54, 68, 108 * qr, 11), Color(1.0, 0.82, 0.2) if qr >= 1.0 else Color(0.5, 0.4, 0.2))
	ci.draw_string(font, Vector2(58, 78), "↓+斬 雷震爆", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.1, 0.05, 0.0) if qr >= 1.0 else Color(1, 1, 1))

	var st: Dictionary = SEGMENTS[stage]
	_text(ci, "%d/%d　%s" % [stage + 1, SEGMENTS.size(), st["name"]], 240, 26, 17, Color(1, 1, 1), 4)
	_text(ci, "SCORE %07d" % score, 700, 26, 17, Color(1, 0.95, 0.6), 4)
	_text(ci, _fmt_time(stage_time), 700, 48, 15, Color(0.8, 1, 0.9), 4)
	_text(ci, "全市沙威瑪覆蓋率 %.1f%%" % coverage, 190, 48, 14, Color(1.0, 0.75, 0.4) if coverage < 90.0 else Color(1.0, 0.35, 0.3), 4)
	_text(ci, "已削下 %.1f 公斤" % carved, 860, 232, 15, Color(1.0, 0.9, 0.7), 4)

	# 沙威瑪排隊進度
	var q: Array = st["queue"]
	var qx := CX - q.size() * 13.0
	for i in q.size():
		var boss := String(q[i]) == "boss" or String(q[i]) == "tower"
		var rx := qx + i * 26.0 + 13.0
		var col := Color(0.3, 0.28, 0.3)
		if i > shaw_idx or (i == shaw_idx and state == "play" and shaw_state != "explode"):
			col = Color(0.75, 0.4, 0.15) if not boss else Color(0.9, 0.25, 0.15)
		if i == shaw_idx and state == "play":
			ci.draw_rect(Rect2(rx - 11, 14, 22, 30), Color(1, 1, 0.6, 0.5 + 0.3 * sin(t * 8)), false, 2.0)
		var hh := 22.0 if boss else 16.0
		ci.draw_rect(Rect2(rx - 6, 40 - hh, 12, hh), col)
		ci.draw_line(Vector2(rx, 40 - hh - 4), Vector2(rx, 42), Color(0.8, 0.8, 0.85), 1.5)

	# 目前這根的肉量 / 沙威核
	if shaw and state == "play" and shaw_state == "fight":
		var bx := CX - 150.0
		var by := 52.0
		var bw := 300.0
		ci.draw_rect(Rect2(bx - 3, by - 3, bw + 6, 18), Color(0, 0, 0, 0.75))
		if shaw.core_phase:
			var f := float(shaw.core_hp) / float(shaw.core_hp_max)
			ci.draw_rect(Rect2(bx, by, bw * f, 12), Color(1.0, 0.3, 0.15).lerp(Color(1, 1, 0.5), 0.5 + 0.5 * sin(t * 12)))
			_text(ci, "沙威核", bx - 38, by + 12, 15, Color(1, 0.6, 0.4), 4)
			_text(ci, "肉再生倒數 %.1f" % maxf(0.0, shaw.core_t), CX, by + 36, 17, Color(1, 0.85, 0.3) if shaw.core_t > 2 else Color(1, 0.3, 0.3), 5)
		else:
			var f := shaw.ratio()
			ci.draw_rect(Rect2(bx, by, bw * f, 12), Color(0.75, 0.38, 0.15))
			ci.draw_rect(Rect2(bx, by, bw * f, 4), Color(0.95, 0.6, 0.4))
			_text(ci, shaw.title, CX, by + 34, 15, Color(1, 0.85, 0.7), 4)
		_draw_minimap(ci)

	if earth:
		var bx := CX - 180.0
		ci.draw_rect(Rect2(bx - 3, 49, 366, 20), Color(0, 0, 0, 0.75))
		var col := Color(0.9, 0.55, 0.2) if earth.layer == 0 else (Color(1.0, 0.35, 0.15) if earth.layer == 1 else Color(1.0, 0.85, 0.3).lerp(Color(1, 0.3, 0.2), 0.5 + 0.5 * sin(t * 12)))
		ci.draw_rect(Rect2(bx, 52, 360.0 * clampf(earth.ratio(), 0.0, 1.0), 14), col)
		_text(ci, "第 %d 層：%s" % [earth.layer + 1, EarthScript.NAMES[earth.layer]], CX, 90, 18, Color(1, 0.9, 0.75), 5)
		_text(ci, "環遊世界　▶　" + earth.landmark_name(), CX, 118, 20, Color(0.65, 0.92, 1.0), 6)

	if combo >= 3 and state == "play":
		var sc := 1.0 + clampf(combo_t - 1.0, 0.0, 0.2) * 2.0
		_text(ci, "%d HIT" % combo, 860, 200, 28, Color(1, 0.8, 0.3), 6, Color(0, 0, 0, 0.9), sc)

	if stage == 0 and state == "play" and state_t < 9.0 and not DisplayServer.is_touchscreen_available():
		_text(ci, "X 三連斬　↑+X 炎龍昇天　空中可一直跳　跳+X 旋月輪　空中↓+X 冰牙落　衝刺+X 疾風突　地面↓+X 雷震爆", CX, 504, 14, Color(1, 1, 1, clampf(9.0 - state_t, 0, 1)), 4)
	_draw_news(ci)

	if big_t > 0.0:
		var a := clampf(big_t * 3.0, 0.0, 1.0)
		var punch_in := 1.0 + maxf(0.0, big_t - (1.0 if shaw and shaw.is_boss else 0.6)) * 3.0
		_text(ci, "斬！", CX, 250, 150, Color(1, 1, 1, a), 26, Color(0.75, 0.05, 0.0, a), punch_in)

	if banner_t > 0.0 and big_t <= 0.0:
		var a := clampf(banner_t * 2.0, 0.0, 1.0)
		_text(ci, banner, CX, 230, 44, Color(1, 0.9, 0.3, a), 10, Color(0.3, 0.05, 0, 0.9 * a))
		if banner_sub != "":
			_text(ci, banner_sub, CX, 270, 22, Color(1, 1, 1, a), 6, Color(0, 0, 0, 0.9 * a))

	# 黃金沙威瑪收集進度
	_text(ci, "影分身", 78, 134, 13, Color(1.0, 0.9, 0.5), 4)
	for k in GOLD_NEED:
		var gp := Vector2(116 + k * 20, 129)
		_dot(ci, gp, 9.0, Color(0, 0, 0, 0.75))
		_dot(ci, gp, 6.5, Color(1.0, 0.82, 0.2) if k < p_gold or ult.active else Color(0.28, 0.25, 0.3))
	ult.draw_hud(ci)

	if state == "gameover":
		ci.draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, clampf(state_t, 0, 0.6)))
		_text(ci, "GAME OVER", CX, 220, 56, Color(1, 0.3, 0.2), 10)
		_text(ci, over_line, CX, 262, 22, Color(1, 1, 1), 5)
		if state_t > 1.2:
			_text(ci, "按 X / Enter 或點擊畫面 重新挑戰這一關", CX, 310, 20, Color(1, 1, 0.6, 0.6 + 0.4 * sin(t * 6)), 5)
	elif state == "boom":
		_text(ci, "地球……炸了！", CX, 330, 40, Color(1, 0.85, 0.4, clampf(state_t - 1.2, 0, 1)), 10)


## 結算畫面
func _draw_result(ci: CanvasItem) -> void:
	ci.draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0))
	if ending_imgs[ENDING.size() - 1] != null:
		_cover(ci, ending_imgs[ENDING.size() - 1], 1.06, Vector2.ZERO, Color(0.45, 0.43, 0.5))
	_text(ci, "沙威核全數破壞　餅皮新世界", CX, 150, 44, Color(1, 0.9, 0.3), 10)
	_text(ci, "SCORE %d" % score, CX, 218, 32, Color(1, 0.95, 0.6), 6)
	_text(ci, "總時間 %s　最高連擊 %d　剩餘命數 %d" % [_fmt_time(total_time), best_combo, p_lives], CX, 262, 22, Color(1, 1, 1), 6)
	_text(ci, "你總共削下 %.0f 公斤的肉。老闆請你負責吃完。" % carved, CX, 302, 22, Color(0.8, 1, 0.9), 5)
	if state_t > 2.0:
		_text(ci, "按 X / Enter 或點擊畫面 回到標題", CX, 410, 20, Color(1, 1, 0.6, 0.6 + 0.4 * sin(t * 6)), 5)


## 大轉向的一個面：切成直條模擬透視
func _draw_face(ci: CanvasItem, tx: Texture2D, x0: float, x1: float, h0: float, h1: float, shade0: float, shade1: float) -> void:
	if x1 - x0 < 2.0:
		return
	var n := 8
	var ts := minf(1.0, W / tx.get_width()) if tx else 1.0
	for k in n:
		var a := float(k) / n
		var b := float(k + 1) / n
		var xa := lerpf(x0, x1, a)
		var xb := lerpf(x0, x1, b)
		var ha := lerpf(h0, h1, a) * H * 0.5
		var hb := lerpf(h0, h1, b) * H * 0.5
		var ca := lerpf(shade0, shade1, a)
		var cb := lerpf(shade0, shade1, b)
		var pts := PackedVector2Array([Vector2(xa, H * 0.5 - ha), Vector2(xb, H * 0.5 - hb), Vector2(xb, H * 0.5 + hb), Vector2(xa, H * 0.5 + ha)])
		if tx:
			# 網頁版用 draw_primitive 貼這張圖會變全黑，改用 draw_polygon
			ci.draw_polygon(pts, PackedColorArray([Color(ca, ca, ca), Color(cb, cb, cb), Color(cb, cb, cb), Color(ca, ca, ca)]),
				PackedVector2Array([Vector2(a * ts, 0), Vector2(b * ts, 0), Vector2(b * ts, 1), Vector2(a * ts, 1)]), tx)
		else:
			var base := Color(0.25, 0.13, 0.22)
			ci.draw_primitive(pts, PackedColorArray([base * ca, base * cb, base * cb, base * ca]), PackedVector2Array())


## 大轉向：舊場景和新場景像方塊的兩個面一樣轉過去
func _draw_turn(ci: CanvasItem) -> void:
	var k := smoothstep(0.1, 1.0, state_t / 1.6)
	var dir := float(SEGMENTS[turn_i]["dir"])
	ci.draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0))
	var old := tex_opt("bg/" + String(SEGMENTS[turn_i - 1]["bg"]))
	var new := tex_opt("bg/" + String(SEGMENTS[turn_i]["bg"]))
	var mid := 0.28 * sin(PI * k)
	var seam := W * (1.0 - k) if dir > 0.0 else W * k
	if dir > 0.0:
		_draw_face(ci, old, 0.0, seam, 1.0 - mid * 0.4, 1.0 + mid, 1.0 - k * 0.7, 1.0 - k * 0.45)
		_draw_face(ci, new, seam, W, 1.0 + mid, 1.0 - mid * 0.4, 0.55 + k * 0.45, 0.3 + k * 0.7)
	else:
		_draw_face(ci, new, 0.0, seam, 1.0 - mid * 0.4, 1.0 + mid, 0.3 + k * 0.7, 0.55 + k * 0.45)
		_draw_face(ci, old, seam, W, 1.0 + mid, 1.0 - mid * 0.4, 1.0 - k * 0.45, 1.0 - k * 0.7)
	ci.draw_line(Vector2(seam, 0), Vector2(seam, H), Color(1.0, 0.85, 0.5, 0.8 * sin(PI * k)), 5.0)
	# 奇異果朝新方向衝刺
	var a: Dictionary = anims[_resolve_anim("run")]
	var frames: Array = a["frames"]
	var fr: Dictionary = frames[int(t * 12.0) % frames.size()]
	var tx: Texture2D = fr["tex"]
	var x := CX + dir * lerpf(-330.0, 330.0, clampf(state_t / 1.9, 0.0, 1.0))
	ci.draw_set_transform(Vector2(x, FLOOR_Y), 0.0, Vector2(0.5 * dir, 0.5))
	ci.draw_texture(tx, Vector2(-float(fr["ax"]) * tx.get_width(), -float(fr["ay"]) * tx.get_height()))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var al := clampf(state_t * 2.5, 0.0, 1.0)
	_text(ci, "大轉向！" if turn_i < SEGMENTS.size() - 1 else "衝出大氣層！", CX, 160, 56, Color(1.0, 0.85, 0.3, al), 12, Color(0.3, 0.04, 0.0, al))
	_text(ci, "下一段：%s" % SEGMENTS[turn_i]["name"], CX, 214, 28, Color(1, 1, 1, al), 8, Color(0, 0, 0, al))


func _draw_minimap(ci: CanvasItem) -> void:
	var mc := Vector2(892, 110)
	var mr := 44.0
	_dot(ci, mc, mr + 10, Color(0, 0, 0, 0.55))
	for f in 6:
		var b0 := f * Shawarma.COLS_PER_FACE * STEP + shaw.spin - phi
		var b1 := b0 + Shawarma.COLS_PER_FACE * STEP
		var p0 := mc + mr * Vector2(sin(b0), cos(b0) * 0.8)
		var p1 := mc + mr * Vector2(sin(b1), cos(b1) * 0.8)
		var fm := shaw.face_meat(f)
		var col := Color(0.25, 0.22, 0.3).lerp(Color(0.85, 0.42, 0.16), fm)
		if fm <= 0.0:
			col = Color(0.3, 0.8, 0.45) if not shaw.core_phase else Color(1, 0.5, 0.2)
		ci.draw_primitive(PackedVector2Array([mc, p0, p1]), PackedColorArray([col]), PackedVector2Array())
		ci.draw_line(p0, p1, Color(1, 1, 1, 0.8), 2)
		var lc := (mc + p0 + p1) / 3.0
		_text(ci, str(f + 1), lc.x, lc.y + 6, 14, Color(1, 1, 1), 3)
	var pm := mc + Vector2(0, mr * 0.8 + 14)
	ci.draw_colored_polygon(PackedVector2Array([pm + Vector2(0, -8), pm + Vector2(-7, 4), pm + Vector2(7, 4)]), Color(0.4, 1, 0.6))


func _draw_news(ci: CanvasItem) -> void:
	ci.draw_rect(Rect2(0, 518, W, 22), Color(0.55, 0.03, 0.05, 0.92))
	ci.draw_rect(Rect2(0, 518, W, 2), Color(1, 0.85, 0.3))
	ci.draw_string(font, Vector2(news_x, 535), "【SNN 快訊】" + NEWS[news_i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 0.92))


func _cover(ci: CanvasItem, tx: Texture2D, zm: float, pan: Vector2, col: Color) -> void:
	var sc := maxf(W / tx.get_width(), H / tx.get_height()) * zm
	var sz := Vector2(tx.get_width(), tx.get_height()) * sc
	var room := (sz - Vector2(W, H)) * 0.5
	ci.draw_texture_rect(tx, Rect2(-room + Vector2(pan.x * room.x, pan.y * room.y), sz), false, col)


## 一般故事頁：滿版插圖 + 電影黑邊
func _draw_film_page(ci: CanvasItem, page: Dictionary, img, jolt: Vector2, fade: float) -> void:
	var cam := int(page.get("cam", story_i % 6))
	if img != null:
		# 鏡頭運動：推近 / 拉遠 / 搖鏡
		var q := clampf(state_t / 6.0, 0.0, 1.0)
		var zm: float = [1.04 + 0.12 * q, 1.2 - 0.14 * q, 1.18, 1.1 + 0.08 * q, 1.2 - 0.1 * q, 1.22 - 0.2 * minf(1.0, state_t * 2.5) + 0.08 * q][cam]
		var pan := Vector2.ZERO
		if cam == 2:
			pan = Vector2(0.9 - 1.8 * q, 0)
		elif cam == 3:
			pan = Vector2(0, -0.7 + 1.0 * q)
		_cover(ci, img, zm, pan + jolt * 0.04, Color(fade, fade, fade))
	if cam == 2 and story_mode == "intro":
		ci.draw_rect(Rect2(0, 0, W, H), Color(1, 0.05, 0.0, 0.1 * maxf(0.0, sin(t * 6.0))))
	# 電影黑邊
	ci.draw_rect(Rect2(0, 0, W, 62), Color(0, 0, 0))
	ci.draw_rect(Rect2(0, 430, W, 110), Color(0, 0, 0))
	var ha := clampf((state_t - 0.2) * 3.0, 0.0, 1.0)
	var slam := 1.0 + pow(maxf(0.0, 1.0 - (state_t - 0.2) / 0.18), 2.0) * 0.8 if state_t > 0.2 else 1.8
	_text(ci, String(page["head"]), CX, 112, 38, Color(1.0, 0.86, 0.4, ha), 12, Color(0, 0, 0, ha), slam)
	var txt: String = page["text"]
	var shown := txt.substr(0, int(story_chars))
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
	ci.draw_string(font, Vector2(CX - tw * 0.5, 474), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color(1, 1, 1))
	if story_chars >= txt.length():
		_text(ci, "▼", CX, 512, 14, Color(1, 0.9, 0.4, 0.5 + 0.5 * sin(t * 6)), 3)


## 圖鑑頁：原圖整張放左邊 (字才看得清楚)，標題和旁白放右邊
func _draw_card_page(ci: CanvasItem, page: Dictionary, img, jolt: Vector2, fade: float) -> void:
	var back = tex_opt("story/story_3")
	if back != null:
		_cover(ci, back, 1.1 + state_t * 0.01, Vector2.ZERO, Color(0.2 * fade, 0.14 * fade, 0.16 * fade))
	if img != null:
		var k := minf(560.0 / img.get_width(), 508.0 / img.get_height())
		var sz := Vector2(img.get_width(), img.get_height()) * k
		var pop := 1.0 + pow(maxf(0.0, 1.0 - state_t / 0.22), 2.0) * 0.45
		ci.draw_set_transform(Vector2(304, 270) + jolt * 0.5, -0.012 + 0.004 * sin(t * 1.3), Vector2.ONE * pop)
		ci.draw_rect(Rect2(-sz * 0.5 - Vector2(8, 8), sz + Vector2(16, 16)), Color(1.0, 0.93, 0.76, fade))
		ci.draw_texture_rect(img, Rect2(-sz * 0.5, sz), false, Color(1, 1, 1, fade))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var ha := clampf((state_t - 0.2) * 3.0, 0.0, 1.0)
	_text(ci, String(page["head"]), 772, 200, 44, Color(1.0, 0.86, 0.4, ha), 12, Color(0, 0, 0, ha))
	var txt: String = page["text"]
	var left := int(story_chars)
	var y := 272.0
	for line in txt.split("\n"):
		var tw := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		ci.draw_string(font, Vector2(772 - tw * 0.5, y), line.substr(0, maxi(0, left)), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1))
		left -= line.length() + 1
		y += 40.0
	if story_chars >= txt.length():
		_text(ci, "▼", 772, 400, 14, Color(1, 0.9, 0.4, 0.5 + 0.5 * sin(t * 6)), 3)


func _draw_story(ci: CanvasItem) -> void:
	ci.draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0))
	var jolt := Vector2(randf_range(-shake, shake), randf_range(-shake, shake)) if shake > 0.0 else Vector2.ZERO
	var pages := _pages()
	var imgs := story_imgs if story_mode == "intro" else ending_imgs
	if story_i >= pages.size():
		var last = imgs[pages.size() - 1]
		if last != null:
			_cover(ci, last, 1.12 + state_t * 0.03, Vector2.ZERO, Color(0.45, 0.35, 0.35))
		var k := 1.0 + pow(maxf(0.0, 1.0 - state_t / 0.22), 2.0) * 2.5
		var intro := story_mode == "intro"
		_text(ci, "末日沙威瑪" if intro else "全劇終？", CX + jolt.x, 300 + jolt.y, 130, Color(1.0, 0.8, 0.25), 24, Color(0.45, 0.06, 0.0), k)
		if state_t > 0.6:
			_text(ci, "DOOMSDAY  SHAWARMA", CX, 356, 30, Color(1, 0.55, 0.35), 8)
		if state_t > 1.2:
			_text(ci, "任務：砍爆所有沙威瑪，破壞沙威核" if intro else "感謝遊玩。月亮的肉，下次再砍。", CX, 420, 22, Color(1, 1, 1), 6)
	else:
		var page: Dictionary = pages[story_i]
		var img = imgs[story_i]
		var fade := clampf(state_t * 2.2, 0.0, 1.0)
		if page.get("card", false):
			_draw_card_page(ci, page, img, jolt, fade)
		else:
			_draw_film_page(ci, page, img, jolt, fade)
	if DisplayServer.is_touchscreen_available():
		ci.draw_rect(SKIP_RECT.grow(-9.0), Color(0, 0, 0, 0.65))
		ci.draw_rect(SKIP_RECT.grow(-9.0), Color(1, 0.85, 0.4, 0.9), false, 2.0)
		_text(ci, "跳過 ▶▶", SKIP_RECT.get_center().x, SKIP_RECT.get_center().y + 7, 19, Color(1, 0.95, 0.75), 4)
		_text(ci, "點畫面看下一幕", 480, 34, 14, Color(1, 1, 1, 0.55), 3)
	else:
		_text(ci, "點擊 / X 下一幕　　C 跳過", W - 120, 34, 14, Color(1, 1, 1, 0.65), 3)
	if flash_screen > 0.0:
		ci.draw_rect(Rect2(0, 0, W, H), Color(1, 0.95, 0.85, flash_screen * 3.5))


func _draw_title(ci: CanvasItem) -> void:
	var img = tex_opt("story/story_3")
	if img != null:
		_cover(ci, img, 1.08 + 0.04 * sin(t * 0.25), Vector2(sin(t * 0.17), 0), Color(0.75, 0.7, 0.72))
	ci.draw_rect(Rect2(0, 0, W, H), Color(0.05, 0, 0.05, 0.35))
	var bob := sin(t * 2.2) * 4.0
	_text(ci, "奇異果英雄傳 外傳", CX, 112 + bob, 26, Color(0.75, 1, 0.8), 8)
	_text(ci, "末日沙威瑪", CX, 220 + bob, 108, Color(1.0, 0.8, 0.25), 22, Color(0.4, 0.07, 0.0))
	_text(ci, "DOOMSDAY  SHAWARMA", CX, 264 + bob, 26, Color(1, 0.55, 0.35), 8)
	_text(ci, "這座城市已被沙威瑪壟罩。砍得比它長得快，破壞沙威核！", CX, 350, 21, Color(1, 1, 1), 7)
	_text(ci, "按 Enter / X 或點擊畫面 開始", CX, 428, 26, Color(1, 1, 0.5, 0.55 + 0.45 * sin(t * 5)), 8)
	_text(ci, "←→移動 Z跳 X斬 C衝刺　招式：↑+X　↓+X　跳+X　衝刺+X", CX, 470, 16, Color(0.9, 0.9, 1), 5)
	_draw_news(ci)


# ==================================================================
# 自動遊玩 (調整難度用)
# ==================================================================
func _bot(dt: float) -> void:
	bot_t += dt
	log_t += dt
	if log_t >= 5.0 and not OS.has_feature("web"):
		log_t = 0.0
		print("[bot] %s stage=%d shaw=%d/%d t=%.0f meat=%.1f%% hp=%.0f score=%d" % [state, stage + 1, shaw_idx + 1, SEGMENTS[stage]["queue"].size(), stage_time, (shaw.ratio() * 100.0 if shaw else 0.0), p_hp, score])
	if state != "play":
		if state == "ending" and not OS.has_feature("web"):
			print("[bot] ENDING total=%.1f score=%d" % [total_time, score])
			get_tree().quit()
		if state == "clear" and not OS.has_feature("web") and state_t < dt * 1.5:
			print("[bot] CLEAR stage=%d time=%.1f" % [stage + 1, stage_time])
		tap = state == "title" or state == "gameover"   # 展示模式讓故事完整播完
		return
	if shaw_state == "explode" and not shaw.has_meta("logged") and not OS.has_feature("web"):
		shaw.set_meta("logged", true)
		print("   killed %s in %.1fs" % [shaw.kind, shaw.life_t])
	Input.action_press("attack")
	if earth:
		_bot_earth()
		return
	var want := 0.0
	var high := false
	if shaw.core_phase or shaw_state != "fight":
		want = signf(CX - p_pos.x) if absf(CX - p_pos.x) > 40.0 else 0.0
		high = fmod(bot_t, 2.4) > 1.2
	else:
		# 找最近、肉最多的那一條瞄準
		var tc := 0
		var best := -1e9
		for c in NCOL:
			var cmt := 0.0
			for r in shaw.nrow:
				cmt += shaw.meat[c * shaw.nrow + r]
			if cmt <= 0.0:
				continue
			var d := absf(shaw.col_angle(c, phi) + STEP * 0.5)
			var sc := cmt - d * 120.0
			if sc > best:
				best = sc
				tc = c
		var bd := shaw.col_angle(tc, phi) + STEP * 0.5
		var tx := shaw.cx + shaw.r_max * sin(bd)
		if absf(bd) > 0.35:
			want = signf(bd)
		elif absf(tx - p_pos.x) > 12.0:
			want = signf(tx - p_pos.x)
		elif fmod(bot_t, 0.6) < 0.05:
			want = -float(p_face)
		for r in shaw.nrow:
			if shaw.meat[tc * shaw.nrow + r] > 0.0:
				high = shaw.row_y(r) < p_pos.y - 130.0
				break
	Input.action_release("move_left")
	Input.action_release("move_right")
	if want > 0.0:
		Input.action_press("move_right")
	elif want < 0.0:
		Input.action_press("move_left")
	if high:
		Input.action_press("up")
		if p_vel.y < 0.0:
			pass
		elif Input.is_action_pressed("jump"):
			Input.action_release("jump")
		elif p_floor or p_vel.y > 120.0:
			Input.action_press("jump")
	else:
		Input.action_release("up")
		Input.action_release("jump")
	# 偶爾用 ↓ 招式 (地面雷震爆 / 空中冰牙落)
	var use_down := shaw_state == "fight" and not high and ((p_floor and quake_cd <= 0.0 and want == 0.0) or (not p_floor and fmod(bot_t, 5.0) < 0.1))
	if use_down:
		Input.action_press("down")
	else:
		Input.action_release("down")


func _bot_earth() -> void:
	var go := -1.0 if fmod(bot_t, 14.0) < 12.0 else 1.0
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_press("move_right" if go > 0.0 else "move_left")
	Input.action_release("up")
	if p_floor and fmod(bot_t, 3.1) < 0.1:
		Input.action_press("jump")
	elif fmod(bot_t, 3.1) > 0.35:
		Input.action_release("jump")
	if (p_floor and quake_cd <= 0.0) or (not p_floor and p_pos.y < floor_at(p_pos.x) - 90.0):
		Input.action_press("down")
	else:
		Input.action_release("down")
