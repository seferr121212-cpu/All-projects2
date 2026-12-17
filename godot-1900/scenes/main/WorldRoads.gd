extends Node2D
## Şehirler arası ulaşım ağı: il merkezleri grafiği üzerinden (dağlar pahalı) en ucuz yollar.
## Görünüm çağla değişir: 1900 toprak yol, Dünya Savaşları çağında asfalt, sonra çift şeritli otoyol.
## Çok kullanılan ana hatlara demiryolu eşlik eder. Üzerinde atlı arabalar / kamyonlar ve trenler gider.

const TERRAIN_COST: Dictionary = { "plain": 1.0, "river": 1.3, "forest": 1.5, "mountain": 3.5 }
const LINKS_PER_CITY: int = 3
const SEG_SAMPLES: int = 10

var _edges: Dictionary = {}          # "a_b" -> { a: Vector2, b: Vector2, ctrl: Vector2, use: int }
var _paths: Array = []               # [{ pts: PackedVector2Array, cum: PackedFloat32Array, len: float, rail: bool }]
var _era: int = -1
var _anim: Node2D


func _ready() -> void:
	z_index = -1
	_build()
	_anim = Node2D.new()
	_anim.name = "Traffic"
	_anim.draw.connect(_draw_traffic)
	add_child(_anim)
	GameManager.month_passed.connect(func(_y: int, _m: int) -> void:
		if TechManager.get_era_index() != _era:
			queue_redraw())


func _process(_delta: float) -> void:
	_anim.queue_redraw()


# --- Ağ ----------------------------------------------------------------------------------

func _build() -> void:
	var provs: Array = BorderManager.provinces
	if provs.is_empty():
		return
	# Her şehrin başkent ili
	var cap: Dictionary = {}   # city_id -> province id
	for p: Dictionary in provs:
		if p.get("capital", false):
			cap[int(p["city"])] = int(p["id"])
	var cids: Array = cap.keys()
	var pairs: Dictionary = {}
	for a: int in cids:
		var d: Dictionary = _dijkstra(int(cap[a]))
		var near: Array = []
		for b: int in cids:
			if b != a and d["dist"].has(int(cap[b])):
				near.append([float(d["dist"][int(cap[b])]), b])
		near.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
		for k: int in mini(LINKS_PER_CITY, near.size()):
			var b: int = near[k][1]
			var key: String = "%d_%d" % [mini(a, b), maxi(a, b)]
			if pairs.has(key):
				continue
			var chain: Array[int] = [int(cap[b])]
			while chain[0] != int(cap[a]):
				chain.push_front(int(d["prev"][chain[0]]))
			pairs[key] = [a, b, chain]
	for key: String in pairs:
		var a: int = pairs[key][0]
		var b: int = pairs[key][1]
		var chain: Array = pairs[key][2]
		var pts: Array[Vector2] = [Vector2(EconomyManager.cities[a]["pos"])]
		for pid: int in chain:
			pts.append(provs[pid]["center"])
		pts.append(Vector2(EconomyManager.cities[b]["pos"]))
		for i: int in range(1, pts.size()):
			var ek: String = _edge_key(pts[i - 1], pts[i])
			if not _edges.has(ek):
				var mid: Vector2 = (pts[i - 1] + pts[i]) * 0.5
				var n: Vector2 = (pts[i] - pts[i - 1]).orthogonal().normalized()
				var bend: float = (float(hash(ek) % 1000) / 1000.0 - 0.5) * 0.35 * pts[i].distance_to(pts[i - 1])
				_edges[ek] = { "a": pts[i - 1], "b": pts[i], "ctrl": mid + n * bend, "use": 0 }
			_edges[ek]["use"] = int(_edges[ek]["use"]) + 1
		_paths.append({ "nodes": pts })
	# Animasyon yolları: kenar eğrilerinden örneklenmiş çizgiler
	for path: Dictionary in _paths:
		var nodes: Array = path["nodes"]
		var line: PackedVector2Array = PackedVector2Array()
		var trunk: int = 0
		for i: int in range(1, nodes.size()):
			var e: Dictionary = _edges[_edge_key(nodes[i - 1], nodes[i])]
			var fwd: bool = (e["a"] as Vector2).is_equal_approx(nodes[i - 1])
			var seg: PackedVector2Array = _curve(e)
			if not fwd:
				seg.reverse()
			for j: int in seg.size():
				if j == 0 and not line.is_empty():
					continue
				line.append(seg[j])
			if int(e["use"]) >= 2:
				trunk += 1
		var cum: PackedFloat32Array = PackedFloat32Array([0.0])
		for j: int in range(1, line.size()):
			cum.append(cum[j - 1] + line[j].distance_to(line[j - 1]))
		path["pts"] = line
		path["cum"] = cum
		path["len"] = cum[cum.size() - 1]
		path["rail"] = trunk * 2 >= nodes.size() - 1


func _edge_key(a: Vector2, b: Vector2) -> String:
	var ka: String = "%d,%d" % [roundi(a.x), roundi(a.y)]
	var kb: String = "%d,%d" % [roundi(b.x), roundi(b.y)]
	return ka + "|" + kb if ka < kb else kb + "|" + ka


func _dijkstra(src: int) -> Dictionary:
	var provs: Array = BorderManager.provinces
	var dist: Dictionary = { src: 0.0 }
	var prev: Dictionary = {}
	var open: Array[int] = [src]
	var done: Dictionary = {}
	while not open.is_empty():
		var bi: int = 0
		for i: int in open.size():
			if float(dist[open[i]]) < float(dist[open[bi]]):
				bi = i
		var u: int = open.pop_at(bi)
		if done.has(u):
			continue
		done[u] = true
		for v: int in provs[u]["nb"]:
			if done.has(v):
				continue
			var w: float = (provs[u]["center"] as Vector2).distance_to(provs[v]["center"]) \
				* 0.5 * (float(TERRAIN_COST.get(provs[u]["terrain"], 1.0)) + float(TERRAIN_COST.get(provs[v]["terrain"], 1.0)))
			var nd: float = float(dist[u]) + w
			if not dist.has(v) or nd < float(dist[v]):
				dist[v] = nd
				prev[v] = u
				open.append(v)
	return { "dist": dist, "prev": prev }


func _curve(e: Dictionary) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var a: Vector2 = e["a"]
	var b: Vector2 = e["b"]
	var c: Vector2 = e["ctrl"]
	for i: int in SEG_SAMPLES + 1:
		var t: float = float(i) / SEG_SAMPLES
		out.append(a.lerp(c, t).lerp(c.lerp(b, t), t))
	return out


# --- Çizim -------------------------------------------------------------------------------

func _draw() -> void:
	_era = TechManager.get_era_index()
	# Önce demiryolları (yolun yanında, kaydırılmış)
	for ek: String in _edges:
		var e: Dictionary = _edges[ek]
		if int(e["use"]) < 2:
			continue
		var pts: PackedVector2Array = _offset(_curve(e), 13.0)
		draw_polyline(pts, Color(0.22, 0.2, 0.18, 0.85), 4.0, true)
		for i: int in range(0, pts.size() - 1):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var n: Vector2 = (b - a).orthogonal().normalized() * 4.5
			for k: int in 3:
				var m: Vector2 = a.lerp(b, (k + 0.5) / 3.0)
				draw_line(m - n, m + n, Color(0.35, 0.27, 0.18, 0.9), 1.6)
		draw_polyline(_offset(pts, 1.4), Color(0.7, 0.7, 0.72, 0.9), 1.0, true)
		draw_polyline(_offset(pts, -1.4), Color(0.7, 0.7, 0.72, 0.9), 1.0, true)
	for ek: String in _edges:
		var e: Dictionary = _edges[ek]
		var pts: PackedVector2Array = _curve(e)
		var major: bool = int(e["use"]) >= 2
		match _era:
			0:
				draw_polyline(pts, Color(0.3, 0.24, 0.15, 0.55), 9.0 if major else 7.0, true)
				draw_polyline(pts, Color(0.66, 0.55, 0.38, 0.95), 6.0 if major else 4.5, true)
			1:
				draw_polyline(pts, Color(0.2, 0.2, 0.2, 0.6), 10.0, true)
				draw_polyline(pts, Color(0.42, 0.42, 0.44), 7.5, true)
				_dashed(pts, Color(0.95, 0.9, 0.7, 0.8), 1.2, 9.0)
			_:
				var w: float = 15.0 if major else 11.0
				draw_polyline(pts, Color(0.15, 0.15, 0.16, 0.6), w + 3.0, true)
				draw_polyline(pts, Color(0.33, 0.33, 0.35), w, true)
				if major:
					draw_polyline(pts, Color(0.75, 0.74, 0.7), 1.6, true)   # orta refüj
					_dashed(_offset(pts, 3.8), Color(1, 1, 1, 0.7), 0.9, 8.0)
					_dashed(_offset(pts, -3.8), Color(1, 1, 1, 0.7), 0.9, 8.0)
				else:
					_dashed(pts, Color(1, 1, 1, 0.75), 1.0, 9.0)


func _offset(pts: PackedVector2Array, d: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in pts.size():
		var a: Vector2 = pts[maxi(0, i - 1)]
		var b: Vector2 = pts[mini(pts.size() - 1, i + 1)]
		out.append(pts[i] + (b - a).orthogonal().normalized() * d)
	return out


func _dashed(pts: PackedVector2Array, col: Color, w: float, dash: float) -> void:
	for i: int in pts.size() - 1:
		draw_dashed_line(pts[i], pts[i + 1], col, w, dash)


# --- Trafik -------------------------------------------------------------------------------

func _draw_traffic() -> void:
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam == null or _paths.is_empty():
		return
	var z: float = cam.zoom.x
	if z < 0.22:
		return
	var vis: Rect2 = Rect2(cam.get_screen_center_position() - get_viewport_rect().size * 0.5 / z,
		get_viewport_rect().size / z).grow(60.0)
	var paused: bool = GameManager.paused
	var t: float = Time.get_ticks_msec() / 1000.0 if not paused else _frozen
	if not paused:
		_frozen = t
	var era: int = TechManager.get_era_index()
	for pi: int in _paths.size():
		var path: Dictionary = _paths[pi]
		var total: float = path["len"]
		if total <= 1.0:
			continue
		var nveh: int = clampi(int(total / 700.0) + 1, 1, 4) + (1 if era >= 2 else 0)
		var speed: float = [28.0, 55.0, 85.0, 110.0][clampi(era, 0, 3)]
		for k: int in nveh:
			var fwd: bool = k % 2 == 0
			var d: float = fposmod(t * speed + total * float(k) / nveh + pi * 97.0, total)
			if not fwd:
				d = total - d
			var lane: float = 3.0 if fwd else -3.0
			var pd: Array = _at(path, d)
			var pos: Vector2 = pd[0] + (pd[1] as Vector2).orthogonal() * lane
			if not vis.has_point(pos):
				continue
			var col: Color
			var ln: float = 7.0
			if era == 0:
				col = Color(0.42, 0.28, 0.14)
			else:
				var truck: bool = (pi + k) % 3 == 0
				col = Color(0.85, 0.85, 0.82) if truck else [Color("c0392b"), Color("2e86de"), Color("f1c40f"), Color("ecf0f1")][(pi + k) % 4]
				ln = 10.0 if truck else 6.0
			_veh(pos, pd[1], ln, 4.0, col)
		# Tren
		if path["rail"]:
			var tspeed: float = [60.0, 90.0, 130.0, 180.0][clampi(era, 0, 3)]
			var head: float = fposmod(t * tspeed + pi * 311.0, total * 2.0)
			var back: bool = head > total
			if back:
				head = total * 2.0 - head
			for car: int in 5:
				var dd: float = clampf(head - car * 13.0 * (1.0 if not back else -1.0), 0.0, total)
				var pd2: Array = _at(path, dd)
				var p2: Vector2 = pd2[0] + (pd2[1] as Vector2).orthogonal() * 13.0
				if not vis.has_point(p2):
					continue
				var cc: Color = Color(0.12, 0.12, 0.13) if car == 0 else (Color(0.45, 0.2, 0.15) if era < 2 else Color(0.85, 0.87, 0.9))
				_veh(p2, pd2[1], 11.0, 5.0, cc)
				if car == 0 and era == 0:
					var puff: float = fposmod(t * 1.7, 1.0)
					_anim.draw_circle(p2 + Vector2(0, -8.0 - puff * 14.0), 3.0 + puff * 5.0, Color(0.85, 0.85, 0.85, 0.5 * (1.0 - puff)))


var _frozen: float = 0.0


func _at(path: Dictionary, d: float) -> Array:
	var cum: PackedFloat32Array = path["cum"]
	var pts: PackedVector2Array = path["pts"]
	var lo: int = 0
	var hi: int = cum.size() - 1
	while hi - lo > 1:
		var mid: int = (lo + hi) / 2
		if cum[mid] < d:
			lo = mid
		else:
			hi = mid
	var seg: float = maxf(0.001, cum[hi] - cum[lo])
	var dir: Vector2 = (pts[hi] - pts[lo]).normalized()
	return [pts[lo].lerp(pts[hi], clampf((d - cum[lo]) / seg, 0.0, 1.0)), dir]


func _veh(pos: Vector2, dir: Vector2, ln: float, w: float, col: Color) -> void:
	var f: Vector2 = dir * ln * 0.5
	var s: Vector2 = dir.orthogonal() * w * 0.5
	_anim.draw_colored_polygon(PackedVector2Array([pos - f - s + Vector2(2, 2), pos + f - s + Vector2(2, 2), pos + f + s + Vector2(2, 2), pos - f + s + Vector2(2, 2)]), Color(0, 0, 0, 0.3))
	_anim.draw_colored_polygon(PackedVector2Array([pos - f - s, pos + f - s, pos + f + s, pos - f + s]), col)
	_anim.draw_colored_polygon(PackedVector2Array([pos + f * 0.2 - s * 0.8, pos + f * 0.8 - s * 0.8, pos + f * 0.8 + s * 0.8, pos + f * 0.2 + s * 0.8]), col.lightened(0.35))


## Gece aydınlatması için yol boyunca örnek noktalar (ana hatlarda daha sık).
func lamp_points(step: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for ek: String in _edges:
		var e: Dictionary = _edges[ek]
		var pts: PackedVector2Array = _curve(e)
		var s: float = step * (0.6 if int(e["use"]) >= 2 else 1.0)
		var acc: float = s * 0.5
		for i: int in range(1, pts.size()):
			var a: Vector2 = pts[i - 1]
			var b: Vector2 = pts[i]
			var l: float = a.distance_to(b)
			while acc < l:
				out.append(a.lerp(b, acc / l))
				acc += s
			acc -= l
	return out
