extends RefCounted
## 飛行小沙威瑪 (會撲過來) 與可以吃的沙威瑪道具。畫法與判定都在這裡，m = main

const FLY_R := 30.0
const FOOD_HEAL := 4.0
const GOLD_MAX := 3          # 同時最多幾隻黃金沙威瑪

var m                      # main.gd
var flyers: Array = []
var items: Array = []
var spawn_t := 2.0
var golds: Array = []
var gold_t := 2.0


func _init(main) -> void:
	m = main


func clear() -> void:
	flyers.clear()
	items.clear()
	spawn_t = 2.0
	golds.clear()
	gold_t = 2.0


## 走到邊緣繞著轉時，畫面上的東西一起往後移
func shift(dx: float) -> void:
	for g in golds:
		g["p"] = Vector2(g["p"]) + Vector2(dx * 0.5, 0)
	for f in flyers:
		f["p"] = Vector2(f["p"]) + Vector2(dx, 0)
		f["home"] = Vector2(f["home"]) + Vector2(dx * 0.4, 0)
	for it in items:
		it["p"] = Vector2(it["p"]) + Vector2(dx * 0.35, 0)


func spawn_flyer(big := false) -> void:
	var side := -1.0 if randf() < 0.5 else 1.0
	var p := Vector2(m.CX + side * 560.0, m.cam_y + randf_range(90, 230))
	flyers.append({"p": p, "v": Vector2.ZERO, "st": "in", "t": 0.0, "hp": 5 if big else 2, "big": big,
		"home": Vector2(m.CX + side * randf_range(150, 330), 0), "dy": randf_range(-190, -120), "flash": 0.0, "n": 0, "ph": randf() * TAU})
	m._play("dash", -14.0, 0.6, 0.2)


func drop_item(p: Vector2, kind: String) -> void:
	items.append({"p": p, "v": Vector2(randf_range(-90, 90), -420.0), "k": kind, "life": 12.0 if kind == "food" else 18.0})


## every <= 0 表示這一段沒有飛行敵人
func update(dt: float, every: float, can_spawn: bool) -> void:
	if every > 0.0 and can_spawn:
		spawn_t -= dt
		if spawn_t <= 0.0:
			spawn_t = every * randf_range(0.8, 1.25)
			if flyers.size() < 4:
				spawn_flyer(randf() < 0.14)
	var target: Vector2 = m.p_pos + Vector2(0, -55)
	_update_gold(dt, can_spawn, target)
	for f in flyers:
		f["t"] = float(f["t"]) + dt
		f["flash"] = float(f["flash"]) - dt
		var p: Vector2 = f["p"]
		match String(f["st"]):
			"in":
				var want := Vector2(Vector2(f["home"]).x, minf(m.p_pos.y + float(f["dy"]), m.cam_y + 300.0) + sin(float(f["t"]) * 5.0 + float(f["ph"])) * 14.0)
				p = p.lerp(want, 1.0 - exp(-dt * 3.2))
				if float(f["t"]) > 1.5:
					f["st"] = "warn"
					f["t"] = 0.0
					m._play("core", -16.0, 1.9, 0.15)
			"warn":
				p += Vector2(sin(float(f["t"]) * 60.0) * 90.0 * dt, -30.0 * dt)
				if float(f["t"]) > 0.6:
					f["st"] = "dive"
					f["t"] = 0.0
					f["v"] = (target - p).normalized() * (430.0 if bool(f["big"]) else 500.0)
			"dive":
				p += Vector2(f["v"]) * dt
				if p.distance_to(target) < (52.0 if bool(f["big"]) else 38.0):
					m._hurt(3.0 if bool(f["big"]) else 2.0, p.x)
				var floor_y: float = m.floor_at(p.x)
				if p.y > floor_y - 20.0:
					p.y = floor_y - 20.0
					f["t"] = 9.0
				if float(f["t"]) > 0.85:
					f["n"] = int(f["n"]) + 1
					f["st"] = "in" if int(f["n"]) < 3 else "out"
					f["t"] = 0.0
					f["home"] = Vector2(m.CX + randf_range(-330, 330), 0)
			"hit":
				p += Vector2(f["v"]) * dt
				f["v"] = Vector2(f["v"]) * maxf(0.0, 1.0 - dt * 7.0)
				if float(f["t"]) > 0.28:
					f["st"] = "in"
					f["t"] = 0.4
			"out":
				p += Vector2(signf(p.x - m.CX + 0.1) * 380.0, -220.0) * dt
				if float(f["t"]) > 2.0:
					f["dead"] = true
		f["p"] = p
	flyers = flyers.filter(func(f): return not f.has("dead"))

	for it in items:
		var p: Vector2 = it["p"]
		var v: Vector2 = it["v"]
		it["life"] = float(it["life"]) - dt
		var d := target - p
		if d.length() < 105.0 and float(it["life"]) < (11.5 if it["k"] == "food" else 17.5):
			v = d.normalized() * 520.0          # 靠近就吸過來
		else:
			v.y = minf(v.y + 900.0 * dt, 620.0)
		p += v * dt
		var floor_y: float = m.floor_at(p.x) - 18.0
		if p.y > floor_y and v.y > 0.0:
			p.y = floor_y
			v = Vector2(v.x * 0.5, -v.y * 0.35 if v.y > 120.0 else 0.0)
		p.x = clampf(p.x, 40.0, 920.0)
		it["p"] = p
		it["v"] = v
		if p.distance_to(target) < 44.0:
			it["life"] = -1.0
			_eat(String(it["k"]), p)
	items = items.filter(func(it): return float(it["life"]) > 0.0)


func _update_gold(dt: float, can_spawn: bool, target: Vector2) -> void:
	if can_spawn and not m.ult.active and golds.size() < GOLD_MAX:
		gold_t -= dt
		if gold_t <= 0.0:
			gold_t = randf_range(1.8, 2.8)
			_spawn_gold()
	for g in golds:
		var p: Vector2 = g["p"]
		var v: Vector2 = g["v"]
		g["t"] = float(g["t"]) + dt
		g["turn"] = float(g["turn"]) - dt
		var gift: bool = g["gift"]
		var leaving := not gift and float(g["t"]) > 11.0
		if gift:
			# 開場送的：晃一下就自己飛到主角身上
			var wait := float(g["wait"])
			if float(g["t"]) > wait:
				v = (target - p).normalized() * minf(620.0, 160.0 + (float(g["t"]) - wait) * 700.0)
			else:
				v = Vector2(0, sin(float(g["t"]) * 9.0) * 30.0)
		else:
			if float(g["turn"]) <= 0.0:
				# 亂飛：每隔一小段時間換一個目標
				g["turn"] = randf_range(0.45, 0.9)
				var x := randf_range(110.0, 850.0)
				var low: float = minf(m.floor_at(x) - 60.0, m.cam_y + 400.0)
				g["to"] = Vector2(x, randf_range(minf(m.cam_y + 130.0, low - 40.0), low))
				if leaving:
					g["to"] = Vector2(-200.0 if p.x < m.CX else 1160.0, m.cam_y + 80.0)
			v = (v + (Vector2(g["to"]) - p) * 4.2 * dt) * (1.0 - 1.5 * dt)
			v = v.limit_length(330.0)
		p += v * dt
		g["p"] = p
		g["v"] = v
		if randf() < dt * 10.0:
			m._particle("spark", p + Vector2(randf_range(-20, 20), randf_range(-20, 20)), Vector2(0, randf_range(10, 60)), Color(1.0, 0.85, 0.3), 2.5, 0.4)
		if leaving and (p.x < -90.0 or p.x > 1050.0 or float(g["t"]) > 16.0):
			g["dead"] = true
		elif not m.ult.active and p.distance_to(target) < 58.0:
			_catch_gold(g)
	golds = golds.filter(func(g): return not g.has("dead"))


func _spawn_gold() -> void:
	var side := -1.0 if randf() < 0.5 else 1.0
	var from := Vector2(m.CX + side * 520.0, m.cam_y + randf_range(130, 300))
	golds.append({"p": from, "v": Vector2(-side * 220.0, 0), "to": from, "t": 0.0, "turn": 0.0, "gift": false})
	m._play("core", -10.0, 2.4, 0.2)


## 開場直接送 n 隻到面前
func gift_gold(n: int) -> void:
	for k in n:
		var p: Vector2 = m.p_pos + Vector2((k - (n - 1) * 0.5) * 120.0, -230.0 - 40.0 * (k % 2))
		golds.append({"p": p, "v": Vector2.ZERO, "to": p, "t": 0.0, "turn": 0.0, "gift": true, "wait": 0.9 + 0.35 * k})
	gold_t = 8.0
	m._play("core", -4.0, 2.2)


func _catch_gold(g: Dictionary) -> void:
	if g.has("dead"):
		return
	g["dead"] = true
	m._eat_gold(Vector2(g["p"]))
	if m.ult.active:
		gold_t = 4.0          # 大招剛放完，喘口氣再飛出來
		for o in golds:       # 其他的先飛走，免得大招一結束又馬上接下一發
			o["t"] = maxf(float(o["t"]), 12.0)
			o["turn"] = 0.0


func _draw_gold(ci: CanvasItem) -> void:
	var t: float = m.t
	var tex: Texture2D = m.tex_opt("mob/flyer")
	for g in golds:
		var p: Vector2 = g["p"]
		var pulse := 1.0 + 0.12 * sin(t * 9.0 + p.x * 0.02)
		m._ellipse(ci, p, 50.0 * pulse, 50.0 * pulse, Color(1.0, 0.82, 0.15, 0.22))
		m._ellipse(ci, p, 34.0 * pulse, 34.0 * pulse, Color(1.0, 0.95, 0.5, 0.3))
		for k in 8:
			var d := Vector2.from_angle(t * 2.2 + TAU * k / 8.0)
			ci.draw_line(p + d * 38.0, p + d * (54.0 + 8.0 * sin(t * 11.0 + k)), Color(1.0, 0.92, 0.4, 0.85), 3.0)
		if tex:
			var w := 80.0
			var h := w * tex.get_height() / tex.get_width()
			var face := 1.0 if Vector2(g["v"]).x >= 0.0 else -1.0
			ci.draw_set_transform(p, sin(t * 6.0) * 0.15, Vector2(face, 1.0 + 0.12 * sin(t * 24.0)))
			ci.draw_texture_rect(tex, Rect2(-w * 0.5, -h * 0.5, w, h), false, Color(1.9, 1.65, 0.55))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		m._text(ci, "吃我！", p.x, p.y - 48.0, 17, Color(1.0, 0.95, 0.45), 5)


func _eat(kind: String, p: Vector2) -> void:
	if kind == "big":
		m.p_lives = mini(m.p_lives + 1, m.LIVES_MAX)
		m.p_hp = m.P_HP_MAX
		m._popup("超大沙威瑪！ 命 +1", p + Vector2(0, -60), Color(1.0, 0.85, 0.25), 30, 1.6)
		m.flash_screen = maxf(m.flash_screen, 0.1)
		m._play("slam", -4.0, 1.6)
	else:
		m.p_hp = minf(m.P_HP_MAX, m.p_hp + FOOD_HEAL)
		m._popup("好吃！ HP +%d" % int(FOOD_HEAL), p + Vector2(0, -50), Color(0.55, 1.0, 0.6), 20, 0.9)
		m._play("core", -9.0, 1.7)
	for k in 12:
		var a := TAU * k / 12.0
		m._particle("spark", p, Vector2.from_angle(a) * 190.0, Color(0.6, 1.0, 0.6) if kind == "food" else Color(1.0, 0.85, 0.3), 3.0, 0.35)


## 刀光打到飛行沙威瑪。回傳打到幾隻
func hit(rect: Rect2, big: bool) -> int:
	var n := 0
	# 刀砍到黃金沙威瑪也算吃到
	for g in golds:
		if not m.ult.active and rect.grow(30.0).has_point(g["p"]):
			_catch_gold(g)
	golds = golds.filter(func(g): return not g.has("dead"))
	for f in flyers:
		if float(f["flash"]) > 0.0:
			continue
		var r := FLY_R * (1.7 if bool(f["big"]) else 1.0)
		var p: Vector2 = f["p"]
		if not rect.grow(r * 0.7).has_point(p):
			continue
		n += 1
		f["flash"] = 0.14
		f["hp"] = int(f["hp"]) - (2 if big else 1)
		f["st"] = "hit"
		f["t"] = 0.0
		f["v"] = Vector2(m.p_face * 420.0, -160.0)
		m._particle("impact", p, Vector2.ZERO, Color.WHITE, 26.0, 0.16)
		m._cut(p, randf_range(-0.5, 0.5), 150.0, 7.0, 0.18)
		if int(f["hp"]) <= 0:
			f["dead"] = true
			_burst(p, bool(f["big"]))
	flyers = flyers.filter(func(f): return not f.has("dead"))
	return n


func _burst(p: Vector2, big: bool) -> void:
	for k in (12 if big else 6):
		m._slab(p, Vector2(randf_range(-330, 330), randf_range(-480, -120)), randf_range(18, 32))
	for k in 12:
		m._particle("juice", p, Vector2(randf_range(-300, 300), randf_range(-360, 80)), Color(1.0, 0.75, 0.25), randf_range(2.5, 4.0), 0.5)
	m.score += 900 if big else 300
	m._popup("擊落！", p + Vector2(0, -30), Color(1.0, 0.9, 0.35), 24, 0.6)
	m._play("splat", -6.0, 1.1, 0.05)
	if big:
		drop_item(p, "big" if randf() < 0.25 else "food")
	elif randf() < 0.3:
		drop_item(p, "food")


func draw(ci: CanvasItem) -> void:
	var t: float = m.t
	for it in items:
		var p: Vector2 = it["p"]
		var big: bool = it["k"] == "big"
		if float(it["life"]) < 3.0 and int(t * 12.0) % 2 == 0:
			continue
		var s := 78.0 if big else 46.0
		var bob := sin(t * 5.0 + p.x * 0.05) * 3.0
		m._ellipse(ci, p + Vector2(0, bob), s * 0.72, s * 0.72, Color(1.0, 0.85, 0.3, 0.28) if big else Color(0.5, 1.0, 0.6, 0.22))
		var tx: Texture2D = m.tex_opt("mob/item_big" if big else "mob/item_food")
		if tx:
			var h := s * tx.get_height() / tx.get_width()
			ci.draw_texture_rect(tx, Rect2(p.x - s * 0.5, p.y - h * 0.5 + bob, s, h), false)
		else:
			m._ellipse(ci, p + Vector2(0, bob), s * 0.35, s * 0.45, Color(0.95, 0.75, 0.4))
			ci.draw_line(p + Vector2(-s * 0.25, bob - s * 0.3), p + Vector2(s * 0.25, bob - s * 0.3), Color(0.4, 0.8, 0.3), 6.0)
	_draw_gold(ci)
	var tex: Texture2D = m.tex_opt("mob/flyer")
	for f in flyers:
		var p: Vector2 = f["p"]
		var big: bool = f["big"]
		var w := 118.0 if big else 76.0
		var face := -1.0 if m.p_pos.x < p.x else 1.0
		var flap := 1.0 + 0.1 * sin(t * 22.0 + float(f["ph"]))
		var col := Color.WHITE
		if float(f["flash"]) > 0.0:
			col = Color(2.0, 2.0, 2.0)
		elif f["st"] == "warn" and int(t * 14.0) % 2 == 0:
			col = Color(1.6, 0.6, 0.5)
		if tex:
			var h := w * tex.get_height() / tex.get_width()
			var tilt := clampf(Vector2(f["v"]).y * 0.0008, -0.4, 0.4) * face if f["st"] == "dive" else 0.0
			ci.draw_set_transform(p, tilt, Vector2(face, flap))
			ci.draw_texture_rect(tex, Rect2(-w * 0.5, -h * 0.5, w, h), false, col)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			m._ellipse(ci, p + Vector2(-w * 0.4, -6), w * 0.22, 8.0 * flap, Color(1, 1, 1, 0.85))
			m._ellipse(ci, p + Vector2(w * 0.4, -6), w * 0.22, 8.0 * flap, Color(1, 1, 1, 0.85))
			m._ellipse(ci, p, w * 0.28, w * 0.38, Color(0.85, 0.5, 0.18) * col)
			m._ellipse(ci, p + Vector2(face * 8, -6), 5, 5, Color(0.1, 0.02, 0.02))
		if f["st"] == "warn":
			m._text(ci, "！", p.x, p.y - w * 0.5, 34, Color(1.0, 0.3, 0.15), 8, Color(1, 1, 0.8))
