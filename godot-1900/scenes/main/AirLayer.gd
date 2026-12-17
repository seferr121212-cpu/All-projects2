extends Node2D
## Haritadaki hava kuvvetleri: şehir yanındaki hava üsleri (pist + park etmiş uçaklar), göreve
## uçan kol uçuşları (üs → hedef saha → tur → dönüş), hava muharebelerinde it dalaşı ve izli
## mermiler, bombalanan şehirlerde patlama ve duman.

const BASE_OFFSET: Vector2 = Vector2(215, 150)
const MAX_FX: int = 90
const PLANE_TEX_SIZE: float = 128.0

var _tex: Dictionary = {}          # type -> Texture2D (yoksa null)
var _base_tex: Texture2D
var _flights: Dictionary = {}      # wing id -> { t }
var _fx: Array = []                # [{ kind, pos, t, life, ... }]
var _t: float = 0.0
var _zoom: float = 0.5
var _view: Rect2 = Rect2()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var plane_positions: PackedVector2Array = PackedVector2Array()   # gece ışıkları için


func _ready() -> void:
	z_index = 7
	_rng.randomize()
	for t: String in GameManager.aircraft:
		var path: String = "res://assets/sprites/air_%s.png" % t
		_tex[t] = load(path) if ResourceLoader.exists(path) else null
	var bp: String = "res://assets/sprites/airbase.png"
	_base_tex = load(bp) if ResourceLoader.exists(bp) else null
	AirManager.air_battle.connect(func(pos: Vector2, _a: int, _b: int) -> void:
		for i: int in 6:
			_fx.append({ "kind": "flash", "pos": pos + Vector2(_rng.randf_range(-260, 260), _rng.randf_range(-200, 120)),
				"t": -_rng.randf_range(0.0, 1.5), "life": 0.7 }))
	AirManager.city_bombed.connect(func(cid: int, _by: int, dmg: float) -> void:
		var c: Vector2 = EconomyManager.cities[cid]["pos"]
		for i: int in clampi(roundi(dmg / 15.0), 3, 10):
			if _fx.size() < MAX_FX:
				_fx.append({ "kind": "boom", "pos": c + Vector2(_rng.randf_range(-170, 170), _rng.randf_range(-110, 90)),
					"t": -_rng.randf_range(0.0, 3.0), "life": 1.1, "r": _rng.randf_range(12, 26) }))


func _process(delta: float) -> void:
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam == null:
		return
	_zoom = cam.zoom.x
	var vs: Vector2 = get_viewport_rect().size / cam.zoom
	_view = Rect2(cam.get_screen_center_position() - vs * 0.5, vs).grow(400.0)
	if GameManager.paused or GameManager.ended:
		queue_redraw()
		return
	var spd: float = sqrt(float(GameManager.speed))
	var dt: float = delta * spd
	_t += dt
	# Uçuşlar
	for id: int in _flights.keys():
		if not AirManager.wings.has(id) or AirManager.wings[id]["mission"] == "base":
			_flights.erase(id)
	for id: int in AirManager.wings:
		var w: Dictionary = AirManager.wings[id]
		if w["mission"] == "base" or int(w["n"]) <= 0:
			continue
		if not _flights.has(id):
			_flights[id] = { "t": _rng.randf() }
		var a: Vector2 = AirManager.region_pos(int(w["base"])) + BASE_OFFSET
		var b: Vector2 = AirManager.region_pos(int(w["region"]))
		var d: float = maxf(300.0, a.distance_to(b))
		var v: float = 170.0 * float(GameManager.aircraft[w["type"]]["speed"])
		var cycle: float = (2.0 * d + 2.0 * PI * 160.0) / v
		_flights[id]["t"] = fposmod(float(_flights[id]["t"]) + dt / cycle, 1.0)
	# Sürekli it dalaşı: bu ay çarpışma olan sahalarda ara ara parlama
	for r: int in AirManager.battles:
		if AirManager.battles[r].size() >= 2 and _rng.randf() < dt * 2.5:
			_fx.append({ "kind": "tracer", "pos": AirManager.region_pos(r) + Vector2(_rng.randf_range(-220, 220), _rng.randf_range(-170, 90)),
				"t": 0.0, "life": 0.5, "dir": Vector2.from_angle(_rng.randf() * TAU) })
	# Bombalanan şehirlerde süren yangın
	for cid: int in AirManager.bombed:
		if _rng.randf() < dt * 1.2 and _fx.size() < MAX_FX:
			_fx.append({ "kind": "smoke", "pos": AirManager.region_pos(cid) + Vector2(_rng.randf_range(-150, 150), _rng.randf_range(-90, 70)),
				"t": 0.0, "life": 3.0 })
	for e: Dictionary in _fx:
		e["t"] = float(e["t"]) + dt
	_fx = _fx.filter(func(e: Dictionary) -> bool: return float(e["t"]) < float(e["life"]))
	queue_redraw()


## Uçuş döngüsünde konum ve yön: 0–0.4 gidiş, 0.4–0.6 hedef üstünde tur, 0.6–1 dönüş.
func _flight_pos(a: Vector2, b: Vector2, t: float, phase: float) -> Array:
	var r: float = 160.0
	if t < 0.4:
		var k: float = t / 0.4
		var p: Vector2 = a.lerp(b, k)
		return [p, (b - a).normalized(), k]
	if t < 0.6:
		var ang: float = (t - 0.4) / 0.2 * TAU + phase
		var c: Vector2 = b + Vector2(0, -40)
		var p2: Vector2 = c + Vector2(cos(ang), sin(ang) * 0.6) * r
		var dir: Vector2 = Vector2(-sin(ang), cos(ang) * 0.6).normalized()
		return [p2, dir, 1.0]
	var k2: float = (t - 0.6) / 0.4
	return [b.lerp(a, k2), (a - b).normalized(), 1.0 - k2]


func _draw() -> void:
	plane_positions.clear()
	var s: float = clampf(0.75 / _zoom, 1.4, 4.2)
	var font: Font = ThemeDB.fallback_font
	# Üsler
	for cid: int in EconomyManager.cities:
		var lvl: int = AirManager.base_level(cid)
		var building: bool = int(EconomyManager.cities[cid].get("airbase_build", 0)) > 0
		if lvl <= 0 and not building:
			continue
		var bp: Vector2 = AirManager.region_pos(cid) + BASE_OFFSET
		if not _view.has_point(bp):
			continue
		var col: Color = DiplomacyManager.factions[int(EconomyManager.cities[cid]["owner"])]["color"]
		if _base_tex:
			var sz: Vector2 = _base_tex.get_size() * (0.8 + 0.12 * maxi(lvl, 1))
			draw_texture_rect(_base_tex, Rect2(bp - sz * 0.5, sz), false, Color(1, 1, 1, 0.55 if building else 1.0))
		else:
			_runway(bp, lvl, building)
		# Park etmiş uçaklar
		var k: int = 0
		for w: Dictionary in AirManager.wings_at(cid):
			if w["mission"] != "base":
				continue
			for i: int in mini(3, ceili(int(w["n"]) / 4.0)):
				var pp: Vector2 = bp + Vector2(-60 + 28 * k, 26)
				_plane(String(w["type"]), pp, Vector2(0.3, -1).normalized(), 0.9, col, false)
				k += 1
				if k >= 6:
					break
		if lvl > 0 and _zoom < 0.5:
			var n: int = AirManager.planes_at(cid)
			if n > 0:
				var lp: Vector2 = bp + Vector2(70, -40)
				draw_circle(lp, 13.0 * s * 0.6, Color(0.05, 0.07, 0.1, 0.85))
				draw_arc(lp, 13.0 * s * 0.6, 0.0, TAU, 20, col, 2.0, true)
				draw_string(font, lp + Vector2(-20, 5 * s * 0.6), "✈%d" % n, HORIZONTAL_ALIGNMENT_CENTER, 40, int(12 * s * 0.6), Color.WHITE)
	# Uçuşlar
	for id: int in _flights:
		var w: Dictionary = AirManager.wings[id]
		var a: Vector2 = AirManager.region_pos(int(w["base"])) + BASE_OFFSET
		var b: Vector2 = AirManager.region_pos(int(w["region"]))
		var col2: Color = DiplomacyManager.factions[int(w["owner"])]["color"]
		var count: int = clampi(ceili(int(w["n"]) / 4.0), 1, 4)
		var st: Array = _flight_pos(a, b, float(_flights[id]["t"]), float(id))
		var p: Vector2 = st[0]
		var dir: Vector2 = st[1]
		var alt: float = sin(clampf(float(st[2]), 0.0, 1.0) * PI * 0.5)
		if not _view.has_point(p):
			continue
		# Görev rotası (ince kesikli çizgi)
		if _zoom < 0.6:
			_dashed(a, b, Color(col2.r, col2.g, col2.b, 0.25), 2.0 * s * 0.5)
		var side: Vector2 = Vector2(-dir.y, dir.x)
		for i: int in count:
			var off: Vector2 = Vector2.ZERO
			if i > 0:
				off = -dir * 34.0 * ((i + 1) / 2) + side * 30.0 * (1 if i % 2 == 1 else -1)
			var pp: Vector2 = p + off * s * 0.5
			# gölge
			_plane(String(w["type"]), pp + Vector2(22, 46) * alt * s * 0.7, dir, s * _size(w) , Color(0, 0, 0, 0.22), true)
			_plane(String(w["type"]), pp - Vector2(0, 14) * alt, dir, s * _size(w), col2, false)
			plane_positions.append(pp)
			# jet izi
			if float(GameManager.aircraft[w["type"]]["speed"]) >= 1.5:
				draw_line(pp - dir * 18.0 * s * 0.5, pp - dir * 90.0 * s * 0.5, Color(1, 1, 1, 0.25), 3.0 * s * 0.4)
		if _zoom < 0.5:
			draw_string(font, p + Vector2(-80, 36 * s * 0.5), "%s %d" % [AirManager.MISSIONS[w["mission"]]["icon"], int(w["n"])],
				HORIZONTAL_ALIGNMENT_CENTER, 160, int(12 * s * 0.6), col2.lightened(0.45))
	# Efektler
	for e: Dictionary in _fx:
		var t: float = float(e["t"])
		if t < 0.0:
			continue
		var k: float = t / float(e["life"])
		var pos: Vector2 = e["pos"]
		match String(e["kind"]):
			"flash":
				draw_circle(pos, 14.0 * (1.0 - k) + 3.0, Color(1.0, 0.85, 0.45, 0.8 * (1.0 - k)))
				draw_arc(pos, 10.0 + 34.0 * k, 0.0, TAU, 20, Color(1, 0.6, 0.2, 0.7 * (1.0 - k)), 2.0, true)
			"tracer":
				var d2: Vector2 = e["dir"]
				var q: Vector2 = pos + d2 * 260.0 * k
				draw_line(q, q + d2 * 60.0, Color(1.0, 0.92, 0.5, 1.0 - k), 2.5)
				draw_line(q + d2.orthogonal() * 10.0, q + d2.orthogonal() * 10.0 + d2 * 40.0, Color(1.0, 0.8, 0.4, 0.7 * (1.0 - k)), 2.0)
			"boom":
				var r: float = float(e["r"])
				var f2: float = minf(1.0, k * 4.0)
				# önce parlama, sonra koyu duman topu
				draw_circle(pos + Vector2(0, -r * k), r * (0.6 + 1.2 * k), Color(0.16, 0.14, 0.12, 0.45 * (1.0 - k) * f2))
				draw_circle(pos, r * (0.5 + 0.5 * k), Color(1.0, 0.5 + 0.3 * (1.0 - k), 0.15, 0.85 * (1.0 - k) * (1.0 - k)))
				draw_circle(pos, r * 0.35 * (1.0 - k), Color(1.0, 0.95, 0.7, 0.95 * (1.0 - k)))
			"smoke":
				var sp: Vector2 = pos + Vector2(18.0 * k, -110.0 * k)
				draw_circle(sp, 16.0 + 40.0 * k, Color(0.18, 0.17, 0.16, 0.38 * (1.0 - k)))


func _size(w: Dictionary) -> float:
	match String(GameManager.aircraft[w["type"]]["role"]):
		"strategic":
			return 1.15
		"fighter":
			return 0.7
	return 0.75


func _plane(type: String, p: Vector2, dir: Vector2, s: float, col: Color, shadow: bool) -> void:
	var tex: Texture2D = _tex.get(type)
	if tex:
		var sz: float = PLANE_TEX_SIZE * 0.5 * s
		draw_set_transform(p, dir.angle(), Vector2.ONE)
		var mod: Color = Color(0, 0, 0, 0.25) if shadow else Color.WHITE
		draw_texture_rect(tex, Rect2(Vector2(-sz, -sz) * 0.5, Vector2(sz, sz)), false, mod)
		if not shadow:
			# devlet rengi kuyruk işareti
			draw_circle(Vector2(-sz * 0.34, 0), sz * 0.07, col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var side: Vector2 = Vector2(-dir.y, dir.x)
	var L: float = 22.0 * s
	var pts: PackedVector2Array = PackedVector2Array([p + dir * L, p + side * L * 0.8 - dir * L * 0.1, p - dir * L * 0.5,
		p - side * L * 0.8 - dir * L * 0.1])
	draw_colored_polygon(pts, Color(0, 0, 0, 0.25) if shadow else col.lerp(Color(0.85, 0.87, 0.9), 0.4))


func _runway(p: Vector2, lvl: int, building: bool) -> void:
	var a: float = 0.55 if building else 1.0
	var rl: float = 150.0 + 30.0 * lvl
	var d: Vector2 = Vector2(1, -0.5).normalized()
	var n: Vector2 = Vector2(-d.y, d.x)
	var pts: PackedVector2Array = PackedVector2Array([p - d * rl * 0.5 - n * 12, p + d * rl * 0.5 - n * 12,
		p + d * rl * 0.5 + n * 12, p - d * rl * 0.5 + n * 12])
	draw_colored_polygon(pts, Color(0.28, 0.29, 0.31, a))
	for i: int in 8:
		var q: Vector2 = p - d * rl * 0.4 + d * rl * 0.8 * i / 7.0
		draw_line(q - d * 6, q + d * 6, Color(0.95, 0.95, 0.9, a), 2.0)
	draw_rect(Rect2(p + n * 30 - Vector2(26, 14), Vector2(52, 28)), Color(0.45, 0.42, 0.38, a))


func _dashed(a: Vector2, b: Vector2, col: Color, w: float) -> void:
	var L: float = a.distance_to(b)
	var d: Vector2 = (b - a) / maxf(1.0, L)
	var step: float = 46.0
	var off: float = fmod(_t * 60.0, step)
	var x: float = off
	while x < L:
		draw_line(a + d * x, a + d * minf(L, x + step * 0.5), col, w)
		x += step
