extends RefCounted
## 大招「多重影分身之術」：吃到 3 個金色沙威瑪後發動，
## 畫面上同時出現 12 隻奇異果 (本尊 + 11 個分身) 瘋狂砍殺。m = main

const CLONES := 11
const DUR := 5.0
const ANIMS := ["slash1", "slash2", "slash3", "upslash", "spin", "dashslash", "icefall"]

var m
var active := false
var t := 0.0
var clones: Array = []
var fx_t := 0.0
var core_t := 0.0
var sweep_t := 0.0


func _init(main) -> void:
	m = main


func clear() -> void:
	active = false
	clones.clear()


func start() -> void:
	active = true
	t = 0.0
	fx_t = 0.0
	core_t = 0.5
	sweep_t = 0.0
	clones.clear()
	for k in CLONES:
		var c := {"p": m.p_pos, "from": m.p_pos, "to": m.p_pos, "k": 1.0, "dur": 0.3, "wait": k * 0.04, "anim": ANIMS[k % ANIMS.size()], "f": 1.0, "clock": randf() * 3.0}
		clones.append(c)
		_poof(m.p_pos + Vector2(0, -50))
	m.shake = 16.0
	m.flash_screen = 0.22
	m.hitstop = 0.35
	m.zoom = 0.1
	m._play("siren", -6.0, 1.8)
	m._play("finish", 0.0, 1.2)


func _poof(p: Vector2) -> void:
	for k in 3:
		m._particle("steam", p + Vector2(randf_range(-18, 18), randf_range(-18, 18)), Vector2(randf_range(-60, 60), randf_range(-70, 10)), Color(0.9, 1.0, 0.95, 0.55), randf_range(10, 18), 0.5)


## 分身下一個要衝過去的位置
func _pick(k: int) -> Vector2:
	if m.earth:
		var x := randf_range(110.0, 850.0)
		return Vector2(x, m.floor_at(x) - randf_range(4.0, 170.0))
	var s: Shawarma = m.shaw
	if s == null:
		return Vector2(randf_range(150.0, 810.0), m.cam_y + randf_range(180.0, 460.0))
	var side := -1.0 if (k + int(t * 5.0)) % 2 == 0 else 1.0
	var top := maxf(s.top + 30.0, m.cam_y + 130.0)
	var bottom := minf(s.bot + 22.0, m.cam_y + 520.0)
	return Vector2(s.cx + side * randf_range(0.15, 1.7) * s.r_max, randf_range(top, maxf(top + 40.0, bottom)))


func _target_x() -> float:
	return m.shaw.cx if m.shaw else m.CX


func update(dt: float) -> void:
	if not active:
		return
	t += dt
	if t >= DUR:
		for c in clones:
			_poof(Vector2(c["p"]) + Vector2(0, -50))
		clear()
		m._play("dash", -4.0, 0.8)
		return
	m.p_inv_t = maxf(m.p_inv_t, 0.8)
	m.drops.clear()
	m.waves.clear()
	m.flung.clear()
	for k in clones.size():
		var c: Dictionary = clones[k]
		c["clock"] = float(c["clock"]) + dt
		if float(c["wait"]) > 0.0:
			c["wait"] = float(c["wait"]) - dt
			continue
		c["k"] = float(c["k"]) + dt / float(c["dur"])
		if float(c["k"]) >= 1.0:
			c["from"] = c["p"]
			c["to"] = _pick(k) + Vector2(0, 40)
			c["k"] = 0.0
			c["dur"] = randf_range(0.2, 0.36)
			c["anim"] = ANIMS[randi() % ANIMS.size()]
			var dx: float = _target_x() - Vector2(c["to"]).x
			c["f"] = 1.0 if dx >= 0.0 else -1.0
			if randf() < 0.45:
				var cp: Vector2 = Vector2(c["to"]) + Vector2(float(c["f"]) * 30.0, -55)
				m._slash_fx(cp, randf_range(55, 85), randf_range(-2.4, 0.4), randf_range(2.4, 4.0) * float(c["f"]), randf_range(16, 26), 0.16)
		var q := 1.0 - pow(1.0 - minf(1.0, float(c["k"])), 3.0)
		var before: Vector2 = c["p"]
		c["p"] = Vector2(c["from"]).lerp(Vector2(c["to"]), q)
		if before.distance_to(c["p"]) > 38.0 and randf() < 0.3:
			m._cut((before + Vector2(c["p"])) * 0.5 + Vector2(0, -50), (Vector2(c["p"]) - before).angle(), 150.0, 5.0, 0.14)
	_damage(dt)


## 全部分身一起砍：肉整根一起削 (不分正反面)
func _damage(dt: float) -> void:
	if m.state != "play":
		return
	sweep_t -= dt
	if sweep_t <= 0.0:
		sweep_t = 0.35
		m.mobs.hit(Rect2(0, m.cam_y, 960, 540), true)
	if m.shaw_state != "fight":
		return
	fx_t -= dt
	var burst := fx_t <= 0.0
	if burst:
		fx_t = 0.07
		var p := _pick(randi() % CLONES)
		m._particle("impact", p, Vector2.ZERO, Color.WHITE, randf_range(20, 34), 0.16)
		m._cut(p, randf_range(-1.2, 1.2), randf_range(180, 300), randf_range(6, 11), 0.2)
		m._slab(p, Vector2(randf_range(-460, 460), randf_range(-620, -120)), randf_range(24, 46))
		m._particle("juice", p, Vector2(randf_range(-300, 300), randf_range(-360, 40)), Color(1.0, 0.78, 0.25), 3.5, 0.5)
		m.shake = maxf(m.shake, 7.0)
		m.combo += 1
		m.combo_t = 1.2
		m.best_combo = maxi(m.best_combo, m.combo)
		m._play("slice", -3.0, randf_range(0.9, 1.5), 0.06)
	core_t -= dt
	if m.earth:
		var e = m.earth
		if e.layer < 2:
			for i in e.N:
				var before: float = e.meat[i]
				e.meat[i] = maxf(0.0, before - 14.0 * dt)
				m.score += int(before - e.meat[i])
			if burst:
				e.flash[randi() % e.N] = 0.1
		elif core_t <= 0.0:
			core_t = 0.14
			e.core_hp -= 1
			e.core_flash = 0.08
			if e.core_hp <= 0:
				e.core_hp = 0
				clear()
				m._earth_destroyed()
		return
	var s: Shawarma = m.shaw
	if s == null:
		return
	if not s.core_phase:
		var removed := 0.0
		for i in s.meat.size():
			if s.meat[i] > 0.0:
				var before := s.meat[i]
				s.meat[i] = maxf(0.0, before - 26.0 * dt)
				removed += before - s.meat[i]
		m.score += int(removed)
		m.carved += removed * 0.012
		if burst:
			var j := randi() % s.meat.size()
			s.flash[j] = 0.1
			s.cut[j] = 0.2
			s.punch(1.0 if randf() < 0.5 else -1.0, 160.0)
	elif core_t <= 0.0:
		core_t = 0.55
		s.core_hp -= 1
		s.core_flash = 0.1
		s.punch(1.0, 300.0)
		m._core_fx(Vector2(s.cx + randf_range(-30, 30), clampf(m.cam_y + 340.0, s.top + 40.0, s.bot - 30.0)), true, randf_range(-1.0, 1.0))
		if s.core_hp <= 0:
			m._shawarma_destroyed()


func draw(ci: CanvasItem) -> void:
	if not active:
		return
	for k in clones.size():
		var c: Dictionary = clones[k]
		if float(c["wait"]) > 0.0:
			continue
		var a: Dictionary = m.anims[m._resolve_anim(String(c["anim"]))]
		var frames: Array = a["frames"]
		var fr: Dictionary = frames[int(float(c["clock"]) * 16.0) % frames.size()]
		var tx: Texture2D = fr["tex"]
		var f := float(c["f"])
		var tint := [Color(1, 1, 1, 0.95), Color(0.75, 1.15, 0.85, 0.85), Color(0.8, 0.95, 1.3, 0.85)][k % 3] as Color
		ci.draw_set_transform(Vector2(c["p"]), 0.0, Vector2(0.46 * f, 0.46))
		ci.draw_texture(tx, Vector2(-float(fr["ax"]) * tx.get_width(), -float(fr["ay"]) * tx.get_height()), tint)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 招式名稱與剩餘時間 (畫在 HUD)
func draw_hud(ci: CanvasItem) -> void:
	if not active:
		return
	var a := clampf((DUR - t) * 3.0, 0.0, 1.0)
	if t < 1.5:
		var punch := 1.0 + maxf(0.0, 0.22 - t) * 6.0
		ci.draw_rect(Rect2(0, 160, 960, 112), Color(0.02, 0.12, 0.06, 0.66))
		ci.draw_rect(Rect2(0, 160, 960, 4), Color(0.5, 1.0, 0.6, 0.9))
		ci.draw_rect(Rect2(0, 268, 960, 4), Color(0.5, 1.0, 0.6, 0.9))
		m._text(ci, "多重影分身之術！", 480, 232, 62, Color(0.8, 1.0, 0.75), 14, Color(0.02, 0.25, 0.08), punch)
		m._text(ci, "十二隻奇異果，一起開飯", 480, 262, 18, Color(1, 1, 1), 5)
	ci.draw_rect(Rect2(330, 492, 300, 12), Color(0, 0, 0, 0.7 * a))
	ci.draw_rect(Rect2(332, 494, 296.0 * (1.0 - t / DUR), 8), Color(0.45, 1.0, 0.55, a))
