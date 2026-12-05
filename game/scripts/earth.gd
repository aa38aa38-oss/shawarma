extends RefCounted
## 最終戰：整顆地球就是一大根沙威瑪。
## 圓周切成 N 欄，每欄有肉量 0~100；削完一層露出下一層 (地表 → 地函 → 地心沙威核)。

const N := 72
const STEP := TAU / N
const RADII := [680.0, 590.0, 500.0]       # 地表外緣、地函外緣、沙威核
const NAMES := ["地表", "地函", "地心沙威核"]
const GROW := [0.7, 0.9]
const CORE_HP := 130
const HIT_K := 0.75
const CX := 480.0
const CY := 1156.0                         # 圓心 (地表滿肉時，最高點剛好在地板高度)

var meat := PackedFloat32Array()
var flash := PackedFloat32Array()
var rnd := PackedFloat32Array()
var layer := 0                             # 0 地表, 1 地函, 2 地心
var rot := 0.0
var spin := 0.2
var rage := false                          # 削穿地表後暴走
var rage_k := 0.0
var core_hp := CORE_HP
var core_flash := 0.0
var t := 0.0
var lm_r := PackedFloat32Array()           # 每個地標目前站的高度

## 地球轉一圈 = 環遊世界。[圖檔, 名稱, 畫面高度]，從台灣出發一路往西
const LANDMARKS := [
	["taipei101", "台灣・台北101", 170.0], ["station", "台灣・台北車站", 100.0], ["yushan", "台灣・玉山", 118.0],
	["shrine", "日本・神社", 108.0], ["fuji", "日本・富士山", 108.0], ["buddha", "中國・四川樂山大佛", 140.0],
	["greatwall", "中國・萬里長城", 105.0], ["potala", "西藏・布達拉宮", 112.0], ["taj", "印度・泰姬瑪哈陵", 118.0],
	["petra", "約旦・佩特拉古城", 122.0], ["pyramid", "埃及・金字塔與人面獅身", 100.0], ["colosseum", "義大利・羅馬競技場", 100.0],
	["pisa", "義大利・比薩斜塔", 145.0], ["eiffel", "法國・巴黎鐵塔", 175.0], ["towerbridge", "英國・倫敦塔橋", 108.0],
	["bigben", "英國・大笨鐘", 165.0], ["arctic", "北極圈", 95.0], ["liberty", "美國・自由女神像", 170.0],
	["canyon", "美國・大峽谷", 100.0], ["chichen", "墨西哥・奇琴伊察金字塔", 100.0], ["cruise", "大西洋・豪華郵輪", 95.0],
	["redeemer", "巴西・里約大耶穌像", 150.0], ["machu", "祕魯・馬丘比丘", 112.0], ["penguin", "南極・企鵝", 105.0],
]


func _init() -> void:
	meat.resize(N)
	flash.resize(N)
	rnd.resize(N)
	for i in N:
		rnd[i] = randf()
		flash[i] = 0.0
	_fill()
	lm_r.resize(LANDMARKS.size())
	for k in LANDMARKS.size():
		lm_r[k] = _lm_target(k)


func _fill() -> void:
	for i in N:
		meat[i] = clampf(86.0 + 14.0 * sin(i * 0.7 + layer * 2.0) + randf_range(-8, 8), 55.0, 100.0)


func col_radius(i: int) -> float:
	if layer >= 2:
		return RADII[2]
	i = posmod(i, N)
	return lerpf(RADII[layer + 1], RADII[layer], meat[i] / 100.0)


## 螢幕角度 a (0 = 正上方) 對到第幾欄
func col_at(a: float) -> float:
	return (a - rot) / STEP


func angle_of(i: int) -> float:
	return fposmod(i * STEP + rot + PI, TAU) - PI


func point(r: float, a: float) -> Vector2:
	return Vector2(CX + r * sin(a), CY - r * cos(a))


## 地面高度
func floor_at(x: float) -> float:
	var dx := clampf(x - CX, -480.0, 480.0)
	var r: float = RADII[mini(layer, 2)]
	for pass_i in 2:
		var a := asin(dx / r)
		var f := col_at(a) - 0.5
		var i := int(floor(f))
		r = lerpf(col_radius(i), col_radius(i + 1), f - floor(f))
	return CY - sqrt(maxf(0.0, r * r - dx * dx))


func ratio() -> float:
	if layer >= 2:
		return float(core_hp) / CORE_HP
	var s := 0.0
	for v in meat:
		s += v
	return s / (N * 90.0)


func update(dt: float) -> void:
	t += dt
	if rage:
		rage_k = move_toward(rage_k, 1.0, dt * 1.0)
	rot += spin * dt * (1.6 if layer >= 2 else 1.0) * (1.0 + 1.0 * rage_k)
	core_flash -= dt
	for k in LANDMARKS.size():
		lm_r[k] = lerpf(lm_r[k], _lm_target(k), 1.0 - exp(-dt * 5.0))
	for i in N:
		if flash[i] > 0.0:
			flash[i] -= dt
		if layer < 2 and meat[i] > 4.0:
			meat[i] = minf(100.0, meat[i] + GROW[layer] * dt * (1.0 + 0.5 * rage_k))


## 回傳 [中心點, 削掉的量, 欄號]
func hit(rect: Rect2, dmg: float) -> Array:
	var pts: Array = []
	if layer >= 2:
		return pts
	for i in N:
		if meat[i] <= 0.0:
			continue
		var a := angle_of(i) + STEP * 0.5
		if absf(a) > 0.85:
			continue
		var r := col_radius(i)
		var p := point(r, a)
		var w := r * STEP
		if Rect2(p.x - w * 0.5, p.y - 16.0, w, 70.0).intersects(rect):
			var before := meat[i]
			meat[i] = maxf(0.0, meat[i] - dmg * HIT_K)
			if meat[i] < 6.0:
				meat[i] = 0.0
			flash[i] = 0.07
			pts.append([p + Vector2(0, 8), before - meat[i], i])
	return pts


## 刀有沒有砍到露出來的沙威核
func core_hit(rect: Rect2) -> Variant:
	if layer < 2:
		return null
	var x := clampf(rect.get_center().x, rect.position.x, rect.end.x)
	var y := floor_at(x)
	if rect.end.y >= y - 8.0:
		return Vector2(x, y)
	return null


## 這一層削得差不多了嗎？是的話換下一層，回傳 true
func advance_if_cleared() -> bool:
	if layer >= 2 or ratio() > 0.2:
		return false
	layer += 1
	if layer < 2:
		_fill()
	return true


func lm_angle(k: int) -> float:
	return fposmod(rot - k * TAU / LANDMARKS.size() + PI, TAU) - PI


## 目前轉到最頂端的地標名稱
func landmark_name() -> String:
	var k := posmod(int(round(rot / (TAU / LANDMARKS.size()))), LANDMARKS.size())
	return LANDMARKS[k][1]


## 地標腳下的半徑：貼著目前的地面，肉被削掉時跟著慢慢沉下去
func _lm_target(k: int) -> float:
	if layer >= 2:
		return RADII[2]
	var f := col_at(lm_angle(k)) - 0.5
	var i := int(floor(f))
	return maxf(RADII[layer + 1] + 22.0, lerpf(col_radius(i), col_radius(i + 1), f - floor(f)))


func _draw_landmarks(m, ci: CanvasItem) -> void:
	for k in LANDMARKS.size():
		var a := lm_angle(k)
		if absf(a) > 1.05:
			continue
		var tx: Texture2D = m.tex_opt("landmarks/" + String(LANDMARKS[k][0]))
		if not tx:
			continue
		var h: float = LANDMARKS[k][2]
		var w := h * tx.get_width() / tx.get_height()
		if w > 158.0:
			h *= 158.0 / w
			w = 158.0
		var shade := 1.0 - absf(a) * 0.3
		ci.draw_set_transform(point(lm_r[k] - 16.0, a), a, Vector2.ONE)
		ci.draw_texture_rect(tx, Rect2(-w * 0.5, -h, w, h), false, Color(shade * 0.9, shade * 0.87, shade * 0.94))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func draw(m, ci: CanvasItem) -> void:
	var low: float = RADII[2]
	# 兩輪：先畫沙威核與地函，中間插入世界地標，最後蓋上這一層的肉
	for i in N:
		var a0 := angle_of(i)
		var am := a0 + STEP * 0.5
		if absf(am) > 1.12:
			continue
		var a1 := a0 + STEP + 0.002
		var light := 1.08 - absf(am) * 0.45
		var u := fposmod(i / 12.0, 1.0)
		var u1 := u + 1.0 / 12.0
		# 沙威核
		var cc := Color(light, light * 0.95, light * 0.9)
		if layer >= 2:
			cc = cc.lerp(Color(1.5, 0.8, 0.35), 0.3 + 0.25 * sin(t * 9.0 + i))
			if core_flash > 0.0:
				cc = Color(1.9, 1.9, 1.7)
		var bands := [low, low - 90.0, low - 200.0, low - 330.0]
		for b in 3:
			var shade := cc * (1.0 - b * 0.17)
			shade.a = 1.0
			m._b_tex(m.A_CORE, [point(bands[b], a0), point(bands[b], a1), point(bands[b + 1], a1), point(bands[b + 1], a0)], shade, shade, u, u1, b * 0.22, b * 0.22 + 0.22)
		if layer >= 2:
			continue
		# 還沒輪到的下一層 (地函)：偏紅亮
		if layer == 0:
			var mc := Color(light * 0.85, light * 0.46, light * 0.3)
			m._b_tex(m.A_MEAT, [point(RADII[1], a0), point(RADII[1], a1), point(low, a1), point(low, a0)], mc, mc * 0.8 + Color(0, 0, 0, 0.2), u, u1, 0.1, 0.55)
	m._b_flush(ci)
	_draw_landmarks(m, ci)
	for i in N:
		if layer >= 2 or meat[i] <= 0.0:
			continue
		var a0 := angle_of(i)
		var am := a0 + STEP * 0.5
		if absf(am) > 1.12:
			continue
		var a1 := a0 + STEP + 0.002
		var light := 1.08 - absf(am) * 0.45
		var u := fposmod(i / 12.0, 1.0)
		var u1 := u + 1.0 / 12.0
		var base: float = RADII[layer + 1]
		var r := col_radius(i)
		var tint := Color(1.0, 0.97, 0.88) if layer == 0 else Color(1.0, 0.62, 0.42)
		var col := Color(tint.r * light, tint.g * light, tint.b * light)
		if flash[i] > 0.0:
			col = col.lerp(Color(1.7, 1.6, 1.4), 0.6)
		var thick := r - base
		var n := int(ceil(thick / 24.0))
		for k in n:
			var ra := r - thick * k / n
			var rb := r - thick * (k + 1) / n
			var j := (fposmod(sin(i * 12.9898 + k * 78.233) * 43758.5453, 1.0) - 0.5) * 9.0
			var v := fposmod(k * 0.19 + rnd[i] * 0.3, 0.78)
			var top := col * (1.1 - k * 0.04)
			var bot := col * (0.68 - k * 0.03)
			top.a = 1.0
			bot.a = 1.0
			m._b_tex(m.A_MEAT, [point(ra + (j if k > 0 else j * 0.5), a0), point(ra - j * 0.6, a1), point(rb - 3.0, a1), point(rb - 3.0, a0)], top, bot, u, u1, v, v + 0.2)
	m._b_flush(ci)
	# 地心沙威核的臉
	if layer >= 2:
		var fx: Texture2D = m.tex_opt("mob/earthcore")
		var c := Vector2(CX, CY - RADII[2] + 112.0)
		var pulse := 1.0 + 0.04 * sin(t * 8.0)
		if fx:
			var w := 230.0 * pulse
			var h := w * fx.get_height() / fx.get_width()
			ci.draw_texture_rect(fx, Rect2(c.x - w * 0.5, c.y - h * 0.5, w, h), false, Color(1.8, 1.4, 1.2) if core_flash > 0.0 else Color.WHITE)
		else:
			for s in [-1.0, 1.0]:
				m._ellipse(ci, c + Vector2(s * 70, -20), 44, 28, Color(1, 0.95, 0.8))
				m._ellipse(ci, c + Vector2(s * 62, -16), 14, 16, Color(0.7, 0.05, 0.02))
