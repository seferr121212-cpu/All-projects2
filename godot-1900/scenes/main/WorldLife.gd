extends Node2D
## Haritadaki gündelik hayat: limanlar arasında ticaret gemileri, kıyıda balıkçı tekneleri,
## fabrika bacalarından tüten duman, yakın bakışta kuş sürüleri ve çağla gelen uçaklar.
## Ekran dışındakiler çizilmez; oyun duraklayınca her şey durur.

const WORLD: Rect2 = Rect2(0, 0, 8000, 4800)
## Kıtanın çevresindeki açık deniz halkası: gemiler kıyıdan bu halkaya çıkıp çevresinde dolaşır.
const RING: Rect2 = Rect2(-430, -410, 8860, 5620)
const SHIP_SPEED: float = 70.0
const WIND: Vector2 = Vector2(14.0, -3.0)

var ship_positions: PackedVector2Array = PackedVector2Array()   # gece ışıkları için
var plane_positions: PackedVector2Array = PackedVector2Array()

var _t: float = 0.0
var _routes: Array = []        # [{ pts, cum, len, ships: [phase...] , kind }]
var _boats: Array = []         # [{ port: Vector2, out: Vector2, seed }]
var _flocks: Array = []        # [{ pos, vel, n, seed }]
var _planes: Array = []        # [{ a, b, t, dur, jet }]
var _sig: String = ""
var _soft: Texture2D
var _zoom: float = 0.5
var _view: Rect2
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _plane_wait: float = 2.0


func _ready() -> void:
	z_index = 6
	_rng.seed = 1900
	var g: GradientTexture2D = GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.width = 48
	g.height = 48
	var gr: Gradient = Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	gr.add_point(0.45, Color(1, 1, 1, 0.55))
	g.gradient = gr
	_soft = g
	GameManager.month_passed.connect(func(_y: int, _m: int) -> void: _rebuild_routes())
	BorderManager.changed.connect(_rebuild_routes)
	_rebuild_routes()


func _cities() -> Array:
	var root: Node = get_parent().get_node_or_null("Cities")
	return root.get_children() if root else []


# --- Deniz yolları -----------------------------------------------------------------------

func _rebuild_routes() -> void:
	var ports: Dictionary = NavalManager.ports
	var ids: Array = ports.keys()
	ids.sort()
	var pairs: Array = []
	for i: int in ids.size():
		for j: int in range(i + 1, ids.size()):
			var a: int = ids[i]
			var b: int = ids[j]
			var fa: int = int(EconomyManager.cities[a]["owner"])
			var fb: int = int(EconomyManager.cities[b]["owner"])
			if fa == fb or DiplomacyManager.routes_of(fa).has(fb):
				pairs.append([a, b, true])
	# Ticaret anlaşması az olsa da denizler boş kalmasın: komşu limanlar arası kabotaj.
	if pairs.size() < 5:
		for i: int in ids.size():
			var a: int = ids[i]
			var b: int = ids[(i + 1) % ids.size()]
			if a != b and not DiplomacyManager.is_at_war(int(EconomyManager.cities[a]["owner"]), int(EconomyManager.cities[b]["owner"])):
				pairs.append([mini(a, b), maxi(a, b), false])
	var sig: String = str(pairs) + str(TechManager.get_era_index())
	if sig == _sig:
		return
	_sig = sig
	_routes.clear()
	var seen: Dictionary = {}
	for pr: Array in pairs:
		var key: String = "%d_%d" % [pr[0], pr[1]]
		if seen.has(key):
			continue
		seen[key] = true
		var pts: PackedVector2Array = _sea_path(ports[pr[0]], ports[pr[1]])
		var cum: PackedFloat32Array = PackedFloat32Array([0.0])
		for k: int in range(1, pts.size()):
			cum.append(cum[k - 1] + pts[k].distance_to(pts[k - 1]))
		var n: int = 2 if pr[2] else 1
		var ships: Array = []
		for s: int in n:
			ships.append({ "d": _rng.randf() * cum[cum.size() - 1], "dir": 1 if s % 2 == 0 else -1, "kind": _rng.randi() % 3 })
		_routes.append({ "pts": pts, "cum": cum, "len": cum[cum.size() - 1], "ships": ships })
	_boats.clear()
	for cid: int in ids:
		var p: Vector2 = ports[cid]
		var out: Vector2 = (p - Vector2(EconomyManager.cities[cid]["pos"])).normalized()
		for k: int in 3:
			_boats.append({ "port": p + out * (90.0 + 50.0 * k) + out.orthogonal() * (k - 1) * 80.0, "seed": float(cid * 7 + k) })


func _ring_param(p: Vector2) -> float:
	var r: Rect2 = RING
	var q: Vector2 = Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
	# En yakın kenara yapıştır
	var dl: float = absf(q.x - r.position.x)
	var dr: float = absf(r.end.x - q.x)
	var dt: float = absf(q.y - r.position.y)
	var db: float = absf(r.end.y - q.y)
	var m: float = minf(minf(dl, dr), minf(dt, db))
	if m == dt:
		return q.x - r.position.x
	if m == dr:
		return r.size.x + (q.y - r.position.y)
	if m == db:
		return r.size.x + r.size.y + (r.end.x - q.x)
	return 2.0 * r.size.x + r.size.y + (r.end.y - q.y)


func _ring_point(s: float) -> Vector2:
	var r: Rect2 = RING
	var per: float = 2.0 * (r.size.x + r.size.y)
	s = fposmod(s, per)
	if s < r.size.x:
		return r.position + Vector2(s, 0)
	s -= r.size.x
	if s < r.size.y:
		return Vector2(r.end.x, r.position.y + s)
	s -= r.size.y
	if s < r.size.x:
		return Vector2(r.end.x - s, r.end.y)
	s -= r.size.x
	return Vector2(r.position.x, r.end.y - s)


func _sea_path(a: Vector2, b: Vector2) -> PackedVector2Array:
	var per: float = 2.0 * (RING.size.x + RING.size.y)
	var sa: float = _ring_param(a)
	var sb: float = _ring_param(b)
	var fwd: float = fposmod(sb - sa, per)
	var dir: float = 1.0 if fwd <= per * 0.5 else -1.0
	var total: float = fwd if dir > 0.0 else per - fwd
	var pts: PackedVector2Array = PackedVector2Array([a])
	# Kıyıdan açılırken hafif kavis
	var steps: int = maxi(2, int(total / 260.0))
	for k: int in steps + 1:
		var s: float = sa + dir * total * float(k) / float(steps)
		var p: Vector2 = _ring_point(s)
		# Köşeleri yumuşat: halkanın içine doğru çek
		var c: Vector2 = RING.get_center()
		p = p.lerp(c, 0.03 + 0.02 * sin(s * 0.004))
		pts.append(p)
	pts.append(b)
	return pts


func _along(r: Dictionary, d: float) -> Array:
	var cum: PackedFloat32Array = r["cum"]
	var pts: PackedVector2Array = r["pts"]
	d = clampf(d, 0.0, float(r["len"]))
	var i: int = cum.bsearch(d)
	i = clampi(i, 1, pts.size() - 1)
	var seg: float = maxf(cum[i] - cum[i - 1], 0.001)
	var t: float = (d - cum[i - 1]) / seg
	return [pts[i - 1].lerp(pts[i], t), (pts[i] - pts[i - 1]).normalized()]


# --- Güncelleme --------------------------------------------------------------------------

func _process(delta: float) -> void:
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam == null:
		return
	_zoom = cam.zoom.x
	var vs: Vector2 = get_viewport_rect().size / cam.zoom
	_view = Rect2(cam.get_screen_center_position() - vs * 0.5, vs).grow(200.0 / _zoom * 0.5)
	if GameManager.paused or GameManager.ended:
		queue_redraw()
		return
	var spd: float = sqrt(float(GameManager.speed))
	_t += delta * spd
	for r: Dictionary in _routes:
		for sh: Dictionary in r["ships"]:
			sh["d"] = fposmod(float(sh["d"]) + delta * spd * SHIP_SPEED, float(r["len"]) * 2.0)
	_update_flocks(delta * spd)
	_update_planes(delta * spd)
	queue_redraw()


func _ship_state(r: Dictionary, sh: Dictionary) -> Array:
	# Gidiş-dönüş: 0..len gidiş, len..2len dönüş (karşı şeritte)
	var L: float = r["len"]
	var d: float = float(sh["d"])
	var back: bool = d > L
	var at: Array = _along(r, L * 2.0 - d if back else d)
	var dir: Vector2 = -at[1] if back else at[1]
	var lane: Vector2 = dir.orthogonal() * 34.0
	# Limanda yavaşla (giriş/çıkış)
	return [at[0] + lane, dir]


func _update_flocks(dt: float) -> void:
	if _zoom < 0.42:
		_flocks.clear()
		return
	_flocks = _flocks.filter(func(f: Dictionary) -> bool: return _view.grow(400).has_point(f["pos"]))
	while _flocks.size() < 3:
		var side: int = _rng.randi() % 4
		var p: Vector2
		var v: Vector2 = Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(55.0, 85.0)
		match side:
			0: p = Vector2(_view.position.x - 150, _rng.randf_range(_view.position.y, _view.end.y)); v.x = absf(v.x) + 20.0
			1: p = Vector2(_view.end.x + 150, _rng.randf_range(_view.position.y, _view.end.y)); v.x = -absf(v.x) - 20.0
			2: p = Vector2(_rng.randf_range(_view.position.x, _view.end.x), _view.position.y - 150); v.y = absf(v.y) + 15.0
			_: p = Vector2(_rng.randf_range(_view.position.x, _view.end.x), _view.end.y + 150); v.y = -absf(v.y) - 15.0
		_flocks.append({ "pos": p, "vel": v, "n": _rng.randi_range(4, 8), "seed": _rng.randf() * 10.0 })
	for f: Dictionary in _flocks:
		f["vel"] = (f["vel"] as Vector2).rotated(sin(_t * 0.4 + float(f["seed"])) * 0.15 * dt)
		f["pos"] += f["vel"] * dt


func _update_planes(dt: float) -> void:
	var era: int = TechManager.get_era_index()
	if era < 1:
		_planes.clear()
		return
	var hubs: Array[Vector2] = []
	for c: Node in _cities():
		var city: City = c as City
		if city.airport_point != Vector2.INF:
			hubs.append(city.global_position + city.airport_point)
		elif era >= 2:
			hubs.append(city.global_position)
	var cap: int = [0, 2, 5, 8][mini(era, 3)]
	_plane_wait -= dt
	if hubs.size() >= 2 and _planes.size() < cap and _plane_wait <= 0.0:
		_plane_wait = _rng.randf_range(1.5, 4.0)
		var a: Vector2 = hubs[_rng.randi() % hubs.size()]
		var b: Vector2 = hubs[_rng.randi() % hubs.size()]
		if a.distance_to(b) > 800.0:
			var jet: bool = era >= 2
			_planes.append({ "a": a, "b": b, "t": 0.0, "dur": a.distance_to(b) / (260.0 if jet else 150.0), "jet": jet })
	for p: Dictionary in _planes:
		p["t"] = float(p["t"]) + dt / float(p["dur"])
	_planes = _planes.filter(func(p: Dictionary) -> bool: return float(p["t"]) < 1.0)


func _plane_alt(t: float) -> float:
	return 260.0 * smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(0.82, 1.0, t))


# --- Çizim -------------------------------------------------------------------------------

func _draw() -> void:
	var era: int = TechManager.get_era_index()
	var s: float = clampf(0.75 / _zoom, 1.6, 4.0)   # uzaktan da seçilsin
	ship_positions.clear()
	plane_positions.clear()
	_draw_smoke(era)
	# Balıkçı tekneleri (yakın bakış)
	if _zoom > 0.3:
		for b: Dictionary in _boats:
			var sd: float = b["seed"]
			var p: Vector2 = b["port"] + Vector2(sin(_t * 0.13 + sd) * 60.0, cos(_t * 0.11 + sd * 1.7) * 30.0)
			if not _view.has_point(p):
				continue
			var dir: Vector2 = Vector2(cos(_t * 0.13 + sd), -sin(_t * 0.11 + sd * 1.7) * 0.5).normalized()
			_boat(p, dir, 1.5, era)
			ship_positions.append(p)
	# Ticaret gemileri
	for r: Dictionary in _routes:
		for sh: Dictionary in r["ships"]:
			var st: Array = _ship_state(r, sh)
			var p: Vector2 = st[0]
			ship_positions.append(p)
			if not _view.has_point(p):
				continue
			_ship(p, st[1], s, era, int(sh["kind"]))
	# Kuşlar
	for f: Dictionary in _flocks:
		_flock(f)
	# Uçaklar
	for pl: Dictionary in _planes:
		var t: float = pl["t"]
		var g: Vector2 = (pl["a"] as Vector2).lerp(pl["b"], t)
		var alt: float = _plane_alt(t)
		var p: Vector2 = g + Vector2(0, -alt)
		plane_positions.append(p)
		if not _view.grow(400).has_point(p):
			continue
		_plane(pl, g, p, s * 1.25)


func _draw_smoke(era: int) -> void:
	if _zoom < 0.16:
		return
	var base: Color = [Color(0.22, 0.21, 0.2), Color(0.38, 0.37, 0.36), Color(0.7, 0.7, 0.7), Color(0.86, 0.87, 0.88)][mini(era, 3)]
	var alpha_k: float = [0.55, 0.45, 0.3, 0.18][mini(era, 3)]
	for c: Node in _cities():
		var city: City = c as City
		if city.smoke_points.is_empty() or not _view.has_point(city.global_position):
			continue
		var k: int = 0
		for sp: Vector2 in city.smoke_points:
			k += 1
			if k > 16:
				break
			var o: Vector2 = city.global_position + sp
			for i: int in 5:
				var age: float = fposmod(_t * 0.35 + float(i) * 0.2 + float(k) * 0.37, 1.0)
				var p: Vector2 = o + Vector2(WIND.x * age * 3.5, -70.0 * age + WIND.y * age) + Vector2(sin(age * 6.0 + k) * 5.0, 0)
				var r: float = 9.0 + 30.0 * age
				var col: Color = base
				col.a = alpha_k * (1.0 - age) * smoothstep(0.0, 0.12, age)
				draw_texture_rect(_soft, Rect2(p - Vector2(r, r * 0.8), Vector2(r, r * 0.8) * 2.0), false, col)


func _poly(pts: Array, at: Vector2, dir: Vector2, sc: float, col: Color) -> void:
	var out: PackedVector2Array = PackedVector2Array()
	var side: Vector2 = dir.orthogonal()
	for q: Vector2 in pts:
		out.append(at + (dir * q.x + side * q.y * 0.6) * sc)   # izometrik basık
	draw_colored_polygon(out, col)


func _ship(p: Vector2, dir: Vector2, s: float, era: int, kind: int) -> void:
	# Dümen suyu
	var wake: Color = Color(0.9, 0.96, 1.0, 0.35)
	draw_line(p - dir * 18.0 * s, p - dir * 60.0 * s + dir.orthogonal() * 10.0 * s, wake, 2.0 * s, true)
	draw_line(p - dir * 18.0 * s, p - dir * 60.0 * s - dir.orthogonal() * 10.0 * s, wake, 2.0 * s, true)
	var hull: Array = [Vector2(22, 0), Vector2(14, -6), Vector2(-18, -6), Vector2(-20, 0), Vector2(-18, 6), Vector2(14, 6)]
	_poly(hull, p + Vector2(1, 2) * s, dir, s, Color(0, 0, 0, 0.25))   # gölge
	var hull_col: Color = [Color(0.18, 0.16, 0.15), Color(0.45, 0.13, 0.1), Color(0.15, 0.22, 0.32)][kind]
	_poly(hull, p, dir, s, hull_col)
	var up: Vector2 = Vector2(0, -1)
	if era == 0 and kind == 2:
		# Yelkenli
		draw_line(p, p + up * 26.0 * s, Color(0.35, 0.25, 0.15), 1.5 * s)
		draw_colored_polygon(PackedVector2Array([p + up * 25.0 * s, p + up * 5.0 * s, p + (up * 7.0 + dir * 13.0) * s]), Color(0.95, 0.93, 0.85))
		return
	if era >= 2:
		# Konteyner sıraları
		var cols: Array[Color] = [Color(0.85, 0.3, 0.2), Color(0.2, 0.45, 0.8), Color(0.9, 0.7, 0.2), Color(0.3, 0.65, 0.4)]
		for i: int in 4:
			var cx: float = -12.0 + i * 7.0
			_poly([Vector2(cx, -4), Vector2(cx + 6, -4), Vector2(cx + 6, 4), Vector2(cx, 4)], p + up * 3.0 * s, dir, s, cols[(i + kind) % 4])
		_poly([Vector2(-19, -4), Vector2(-14, -4), Vector2(-14, 4), Vector2(-19, 4)], p + up * 7.0 * s, dir, s, Color(0.95, 0.95, 0.95))
	else:
		_poly([Vector2(-10, -4), Vector2(6, -4), Vector2(6, 4), Vector2(-10, 4)], p + up * 3.0 * s, dir, s, Color(0.9, 0.88, 0.82))
		var fun: Vector2 = p + (up * 8.0 - dir * 2.0) * s
		draw_line(fun, fun + up * 7.0 * s, Color(0.15, 0.12, 0.1), 3.0 * s)
		# Buhar dumanı
		for i: int in 3:
			var age: float = fposmod(_t * 0.8 + i * 0.33, 1.0)
			var sp: Vector2 = fun + up * (7.0 + age * 18.0) * s - dir * age * 22.0 * s
			var col: Color = Color(0.3, 0.3, 0.3, 0.45 * (1.0 - age)) if era == 0 else Color(0.6, 0.6, 0.6, 0.3 * (1.0 - age))
			draw_texture_rect(_soft, Rect2(sp - Vector2(5, 4) * s * (1.0 + age), Vector2(10, 8) * s * (1.0 + age)), false, col)


func _boat(p: Vector2, dir: Vector2, s: float, era: int) -> void:
	_poly([Vector2(8, 0), Vector2(4, -3), Vector2(-7, -3), Vector2(-7, 3), Vector2(4, 3)], p, dir, s, Color(0.55, 0.32, 0.18) if era < 2 else Color(0.92, 0.92, 0.95))
	if era < 2:
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -14) * s, p + Vector2(0, -2) * s, p + (Vector2(0, -3) + dir * 7.0) * s]), Color(0.93, 0.9, 0.8))
	draw_arc(p + Vector2(0, 2), 9.0 * s, 0.0, TAU, 12, Color(1, 1, 1, 0.18), 1.0, true)


func _flock(f: Dictionary) -> void:
	var v: Vector2 = (f["vel"] as Vector2).normalized()
	var side: Vector2 = v.orthogonal()
	var n: int = f["n"]
	for i: int in n:
		var row: int = (i + 1) / 2
		var sgn: float = 1.0 if i % 2 == 0 else -1.0
		var p: Vector2 = f["pos"] - v * row * 16.0 + side * sgn * row * 12.0
		var flap: float = sin(_t * 9.0 + float(f["seed"]) + i * 0.7) * 3.5
		var w: float = 6.0
		# Yerdeki gölge
		var g: Vector2 = p + Vector2(40, 80)
		draw_line(g - side * w, g, Color(0, 0, 0, 0.12), 1.5)
		draw_line(g, g + side * w, Color(0, 0, 0, 0.12), 1.5)
		var col: Color = Color(0.12, 0.12, 0.14, 0.9)
		draw_line(p - side * w + Vector2(0, -flap), p, col, 1.6, true)
		draw_line(p, p + side * w + Vector2(0, -flap), col, 1.6, true)


func _plane(pl: Dictionary, ground: Vector2, p: Vector2, s: float) -> void:
	var dir: Vector2 = ((pl["b"] as Vector2) - (pl["a"] as Vector2)).normalized()
	var t: float = pl["t"]
	var alt: float = _plane_alt(t)
	var jet: bool = pl["jet"]
	# Yoğuşma izi (jetlerde, seyir irtifasında)
	if jet and alt > 150.0:
		var trail: float = minf(900.0, (pl["a"] as Vector2).distance_to(ground))
		var n: int = 10
		for i: int in n:
			var a0: float = float(i) / n
			var a1: float = float(i + 1) / n
			var q0: Vector2 = p - dir * trail * a0
			var q1: Vector2 = p - dir * trail * a1
			draw_line(q0, q1, Color(1, 1, 1, 0.55 * (1.0 - a0) * smoothstep(150.0, 260.0, alt)), (1.5 + a0 * 4.0) * s, true)
	# Gölge
	var sh_size: float = 1.0 - alt / 600.0
	_plane_shape(ground + Vector2(alt * 0.25, 0), dir, s * sh_size, Color(0, 0, 0, 0.18))
	_plane_shape(p, dir, s, Color(0.95, 0.96, 0.98) if jet else Color(0.55, 0.5, 0.4))


func _plane_shape(p: Vector2, dir: Vector2, s: float, col: Color) -> void:
	var side: Vector2 = dir.orthogonal()
	var f: Callable = func(x: float, y: float) -> Vector2: return p + (dir * x + side * y) * s
	draw_colored_polygon(PackedVector2Array([f.call(14, 0), f.call(10, -1.6), f.call(-12, -1.6), f.call(-12, 1.6), f.call(10, 1.6)]), col)
	draw_colored_polygon(PackedVector2Array([f.call(3, 0), f.call(-4, -13), f.call(-7, -13), f.call(-3, 0), f.call(-7, 13), f.call(-4, 13)]), col)
	draw_colored_polygon(PackedVector2Array([f.call(-9, 0), f.call(-13, -5), f.call(-14, -5), f.call(-13, 0), f.call(-14, 5), f.call(-13, 5)]), col)
