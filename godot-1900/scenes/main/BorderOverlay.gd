extends Node2D
## İl ve devlet sınırlarının çizimi: sahip rengiyle yarı saydam bölge dolgusu, çift çizgili
## uluslararası sınırlar (savaştakiler kırmızı), ince il sınırları, tahkimat kalkanları,
## cephe ordusu sancakları ve sınır muharebesi parlamaları.

const FILL_ALPHA: float = 0.08
const GLOW_ALPHA: float = 0.34
const WAR_COLOR: Color = Color(0.85, 0.12, 0.1, 0.9)

var selected: int = -1:
	set(v):
		selected = v
		queue_redraw()

var _fills: Array[Polygon2D] = []
var _lines_root: Node2D
var _sig: String = ""
var _zoom_bucket: int = -99
var _zoom: float = 1.0
var _flashes: Array[Dictionary] = []   # { pos, t, def }
var _font: Font
var _dash: Texture2D


func _ready() -> void:
	_font = ThemeDB.fallback_font
	var img: Image = Image.create(24, 4, false, Image.FORMAT_RGBA8)
	for x: int in 24:
		for y: int in 4:
			img.set_pixel(x, y, Color(1, 1, 1, 1.0 if x < 13 else 0.0))
	_dash = ImageTexture.create_from_image(img)
	for p: Dictionary in BorderManager.provinces:
		var poly: Polygon2D = Polygon2D.new()
		poly.polygon = p["poly"]
		poly.antialiased = false
		add_child(poly)
		_fills.append(poly)
	_lines_root = Node2D.new()
	add_child(_lines_root)
	BorderManager.changed.connect(_on_changed)
	BorderManager.border_battle.connect(func(pos: Vector2, d: bool) -> void:
		_flashes.append({ "pos": pos, "t": 0.0, "def": d }))
	_on_changed()


func _process(delta: float) -> void:
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam:
		_zoom = cam.zoom.x
		var bucket: int = roundi(log(_zoom) / log(2.0) * 2.0)
		if bucket != _zoom_bucket:
			_zoom_bucket = bucket
			_rebuild_lines()
			queue_redraw()
	if not _flashes.is_empty():
		for f: Dictionary in _flashes:
			f["t"] += delta
		_flashes = _flashes.filter(func(f: Dictionary) -> bool: return f["t"] < 2.0)
		queue_redraw()


func _faction_color(f: int) -> Color:
	return DiplomacyManager.factions[f]["color"] if f >= 0 else Color.GRAY


func _on_changed() -> void:
	var sig: String = ""
	for i: int in BorderManager.provinces.size():
		sig += str(BorderManager.owner_of(i)) + ","
	for f: int in DiplomacyManager.alive_factions():
		sig += "w" + str(DiplomacyManager.enemies_of(f))
	if sig != _sig:
		_sig = sig
		for i: int in _fills.size():
			var c: Color = _faction_color(BorderManager.owner_of(i))
			_fills[i].color = Color(c.r, c.g, c.b, FILL_ALPHA)
		_rebuild_lines()
	queue_redraw()


## Ekranda sabit kalınlık için dünya birimine çevrilmiş genişlik.
func _w(px: float) -> float:
	return px / clampf(_zoom, 0.15, 1.0)


func _rebuild_lines() -> void:
	for c: Node in _lines_root.get_children():
		c.queue_free()
	var inset: float = _w(2.6)
	# Ülke içine doğru sönen renk bandı: sınırlar uzaktan da renkli kuşak gibi okunur.
	var glow_w: float = clampf(_w(26.0), 34.0, 150.0)
	var gv: PackedVector2Array = PackedVector2Array()
	var gc: PackedColorArray = PackedColorArray()
	for p: Dictionary in BorderManager.provinces:
		var pid: int = p["id"]
		var me: int = BorderManager.owner_of(pid)
		var poly: PackedVector2Array = p["poly"]
		var edge: Array[int] = p["edge"]
		var n: int = poly.size()
		if n < 3:
			continue
		var area: float = 0.0
		for i: int in n:
			var a: Vector2 = poly[i]
			var b: Vector2 = poly[(i + 1) % n]
			area += a.x * b.y - b.x * a.y
		var sgn: float = 1.0 if area > 0.0 else -1.0
		# Segmentleri sınıfla: "i:<sahip>" uluslararası, "p" il içi, "" çizgi yok.
		var cls: Array[String] = []
		for i: int in n:
			var nb: int = edge[i] if i < edge.size() else -1
			if nb < 0:
				cls.append("")
			elif BorderManager.owner_of(nb) != me:
				cls.append("i:%d" % BorderManager.owner_of(nb))
			elif pid < nb:
				cls.append("p")
			else:
				cls.append("")
		# Döngüyü bir sınıf değişiminden başlat ki koşular bölünmesin.
		var start: int = 0
		for i: int in n:
			if cls[i] != cls[(i - 1 + n) % n]:
				start = i
				break
		var i0: int = 0
		while i0 < n:
			var k: int = (start + i0) % n
			var c: String = cls[k]
			var run: Array[int] = [k]
			var j: int = i0 + 1
			while j < n and cls[(start + j) % n] == c:
				run.append((start + j) % n)
				j += 1
			i0 = j
			if c == "":
				continue
			var pts: PackedVector2Array = PackedVector2Array()
			var pts_in: PackedVector2Array = PackedVector2Array()
			var pts_g: PackedVector2Array = PackedVector2Array()
			for r: int in run.size() + 1:
				var vi: int = (run[0] + r) % n
				pts.append(poly[vi])
				# İçe doğru normal (komşu segmentlerin ortalaması).
				var nrm: Vector2 = Vector2.ZERO
				for s: int in [vi - 1, vi]:
					var sa: Vector2 = poly[(s + n) % n]
					var sb: Vector2 = poly[(s + 1 + n) % n]
					var d: Vector2 = (sb - sa).normalized()
					nrm += Vector2(-d.y, d.x) * sgn
				pts_in.append(poly[vi] + nrm.normalized() * inset)
				pts_g.append(poly[vi] + nrm.normalized() * glow_w)
			if c == "p":
				var dl: Line2D = _add_line(pts, _w(1.3), Color(1, 1, 1, 0.22))
				dl.texture = _dash
				dl.texture_mode = Line2D.LINE_TEXTURE_TILE
				dl.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
				dl.begin_cap_mode = Line2D.LINE_CAP_NONE
				dl.end_cap_mode = Line2D.LINE_CAP_NONE
			else:
				var other: int = int(c.substr(2))
				var war: bool = DiplomacyManager.is_at_war(me, other)
				var col: Color = _faction_color(me)
				if war:
					col = col.lerp(WAR_COLOR, 0.45)
				var c0: Color = Color(col.r, col.g, col.b, GLOW_ALPHA)
				var c1: Color = Color(col.r, col.g, col.b, 0.0)
				for q: int in range(1, pts.size()):
					gv.append_array([pts[q - 1], pts[q], pts_g[q], pts[q - 1], pts_g[q], pts_g[q - 1]])
					gc.append_array([c0, c0, c1, c0, c1, c1])
				_add_line(pts, _w(4.6), WAR_COLOR if war else Color(0.04, 0.05, 0.08, 0.6))
				_add_line(pts_in, _w(2.4), _faction_color(me).lightened(0.25))
	if not gv.is_empty():
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = gv
		arr[Mesh.ARRAY_COLOR] = gc
		var mesh: ArrayMesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi: MeshInstance2D = MeshInstance2D.new()
		mi.mesh = mesh
		_lines_root.add_child(mi)
		_lines_root.move_child(mi, 0)


func _add_line(pts: PackedVector2Array, width: float, color: Color) -> Line2D:
	var l: Line2D = Line2D.new()
	l.points = pts
	l.width = width
	l.default_color = color
	l.joint_mode = Line2D.LINE_JOINT_ROUND
	l.begin_cap_mode = Line2D.LINE_CAP_ROUND
	l.end_cap_mode = Line2D.LINE_CAP_ROUND
	l.antialiased = true
	_lines_root.add_child(l)
	return l


func _draw() -> void:
	if BorderManager.provinces.is_empty():
		return
	var p: int = GameManager.PLAYER_ID
	var s: float = _w(1.0)
	# Seçili il
	if selected >= 0 and selected < BorderManager.provinces.size():
		var poly: PackedVector2Array = BorderManager.provinces[selected]["poly"]
		if Geometry2D.triangulate_polygon(poly).size() > 0:
			draw_colored_polygon(poly, Color(1, 1, 1, 0.12))
		var closed: PackedVector2Array = poly.duplicate()
		closed.append(poly[0])
		draw_polyline(closed, Color(1, 0.95, 0.6, 0.95), _w(2.5), true)
	# İl adları (yakınlaşınca)
	if _zoom > 0.55:
		for pr: Dictionary in BorderManager.provinces:
			var txt: String = pr["name"]
			var fs: int = 15
			var size: Vector2 = _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			var pos: Vector2 = pr["center"] + Vector2(-size.x / 2.0, 120.0)
			draw_string_outline(_font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.55))
			draw_string(_font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.75))
	# Tahkimat kalkanları: kendi illerin + istihbaratla görülen düşman illeri
	for pr: Dictionary in BorderManager.provinces:
		var pid: int = pr["id"]
		var o: int = BorderManager.owner_of(pid)
		var score: int = BorderManager.fort_score(pid)
		var building: bool = BorderManager.builds.has(pid)
		if score == 0 and not building:
			continue
		if o != p and BorderManager.intel(p, o) < 2:
			continue
		_draw_shield(pr["center"] + Vector2(0, -60) * s, s, _faction_color(o), str(score), building and o == p)
	# Cephe sancakları
	for key: String in BorderManager.fronts:
		var fg: PackedStringArray = key.split(">")
		var f: int = int(fg[0])
		var g: int = int(fg[1])
		var fr: Dictionary = BorderManager.fronts[key]
		var n: int = MilitaryManager.units_count(fr["units"])
		if n == 0:
			continue
		if f != p and not (g == p and BorderManager.intel(p, f) >= 1):
			continue
		var anchor: Vector2 = BorderManager.front_anchor(f, g)
		if anchor == Vector2.ZERO:
			continue
		var label: String = "%d  %d%%" % [n, roundi(float(fr["entrench"]) * 100.0)] if f == p else "~%d" % n
		_draw_banner(anchor, s, _faction_color(f), label, int(fr["stance"]))
	# Muharebe parlamaları
	for fl: Dictionary in _flashes:
		var t: float = fl["t"] / 2.0
		var col: Color = Color(1.0, 0.85, 0.3) if fl["def"] else Color(1.0, 0.3, 0.15)
		col.a = 1.0 - t
		draw_arc(fl["pos"], (30.0 + 160.0 * t) * s, 0, TAU, 40, col, 4.0 * s, true)
		draw_circle(fl["pos"], 18.0 * s * (1.0 - t), col)


func _draw_shield(pos: Vector2, s: float, col: Color, txt: String, building: bool) -> void:
	var w: float = 13.0 * s
	var h: float = 16.0 * s
	var shape: PackedVector2Array = PackedVector2Array([
		pos + Vector2(-w, -h), pos + Vector2(w, -h), pos + Vector2(w, h * 0.2),
		pos + Vector2(0, h), pos + Vector2(-w, h * 0.2)])
	draw_colored_polygon(shape, Color(0.08, 0.09, 0.12, 0.92))
	var outline: PackedVector2Array = shape.duplicate()
	outline.append(shape[0])
	draw_polyline(outline, col.lightened(0.3), 2.0 * s, true)
	var fs: int = 14
	var ts: Vector2 = _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	draw_set_transform(pos, 0.0, Vector2(s, s))
	draw_string(_font, Vector2(-ts.x / 2.0, 5.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.95, 0.75))
	draw_set_transform(Vector2.ZERO)
	if building:
		draw_arc(pos, 21.0 * s, -PI / 2.0, -PI / 2.0 + TAU * 0.7, 16, Color(1, 0.8, 0.3, 0.9), 2.0 * s, true)


func _draw_banner(pos: Vector2, s: float, col: Color, txt: String, stance: int) -> void:
	var fs: int = 15
	var ts: Vector2 = _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var w: float = ts.x + 30.0
	var rect: Rect2 = Rect2(pos + Vector2(-w / 2.0, -14.0) * s, Vector2(w, 26.0) * s)
	draw_rect(rect, Color(0.06, 0.07, 0.1, 0.9))
	var stance_col: Color = [Color(0.5, 0.75, 1.0), Color(0.95, 0.85, 0.4), Color(1.0, 0.35, 0.3)][stance]
	draw_rect(rect, stance_col, false, 2.0 * s)
	draw_rect(Rect2(rect.position, Vector2(14.0 * s, rect.size.y)), col)
	draw_set_transform(pos, 0.0, Vector2(s, s))
	draw_string(_font, Vector2(-w / 2.0 + 20.0, 6.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	draw_set_transform(Vector2.ZERO)
