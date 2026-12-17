extends Node2D
## Gece ışıkları: ayrı bir CanvasLayer'da (follow_viewport) durur, böylece dünyayı karartan
## CanvasModulate'ten etkilenmez ve karanlıkta gerçekten parlar. Toplamalı karışım.
## Şehir binaları (çağla gaz lambasından neon-LED'e), yol lambaları, gemi ve uçak seyir ışıkları.

var night: float = 0.0          # 0 gündüz .. 1 gece (WorldMap ayarlar)
var map: Node2D                 # WorldMap

var _glow: Texture2D
var _lamps: PackedVector2Array = PackedVector2Array()
var _lamps_era: int = -1
var _t: float = 0.0


func _ready() -> void:
	var g: GradientTexture2D = GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.width = 64
	g.height = 64
	var gr: Gradient = Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.add_point(0.18, Color(1, 1, 1, 0.65))
	gr.add_point(0.5, Color(1, 1, 1, 0.16))
	gr.set_color(gr.get_point_count() - 1, Color(1, 1, 1, 0))
	g.gradient = gr
	_glow = g
	var m: CanvasItemMaterial = CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m


func _process(delta: float) -> void:
	_t += delta
	visible = night > 0.01
	if visible:
		queue_redraw()


func _view() -> Rect2:
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam == null:
		return Rect2()
	var vs: Vector2 = get_viewport_rect().size / cam.zoom
	return Rect2(cam.get_screen_center_position() - vs * 0.5, vs).grow(120.0)


func _g(p: Vector2, r: float, col: Color) -> void:
	draw_texture_rect(_glow, Rect2(p - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.2)), false, col)


func _draw() -> void:
	if map == null:
		return
	var view: Rect2 = _view()
	var cam: Camera2D = get_viewport().get_camera_2d()
	var zoom: float = cam.zoom.x if cam else 0.5
	var era: int = TechManager.get_era_index()
	var a: float = night
	var warm: Color = [Color(1.0, 0.62, 0.28), Color(1.0, 0.72, 0.38), Color(1.0, 0.82, 0.55), Color(0.95, 0.9, 0.8)][mini(era, 3)]
	var power: float = [0.75, 0.88, 1.0, 1.1][mini(era, 3)]
	var far_k: float = clampf(0.3 / zoom, 1.0, 3.0)   # uzaktan bakınca ışıklar birleşip parlasın
	# Şehirler
	for c: Node in map.get_node("Cities").get_children():
		var city: City = c as City
		var cp: Vector2 = city.global_position
		if not view.grow(400).has_point(cp):
			continue
		var halo: float = city._extent.x * 1.25
		var hc: Color = warm
		hc.a = 0.42 * a * power
		_g(cp + Vector2(0, -10), halo, hc)
		var n: int = 0
		for lp: Vector3 in city.light_points:
			n += 1
			# Pencereler hafifçe titreşsin
			var flick: float = 0.85 + 0.15 * sin(_t * 1.3 + float(n) * 2.1)
			var col: Color = warm
			if era >= 3 and n % 5 == 0:
				col = Color(0.6, 0.8, 1.0)   # modern: mavi-beyaz ekran/LED ışıkları
			col.a = clampf(lp.z * 0.95 * a * power * flick, 0.0, 1.0)
			_g(cp + Vector2(lp.x, lp.y), (18.0 + 14.0 * lp.z) * minf(far_k, 1.8), col)
	# Yol lambaları (asfalt çağından itibaren)
	if era >= 1:
		if _lamps_era != era:
			_lamps_era = era
			var roads: Node = map.get_node_or_null("Roads")
			_lamps = roads.call("lamp_points", 150.0 if era >= 2 else 260.0) if roads else PackedVector2Array()
		var lc: Color = Color(1.0, 0.7, 0.35) if era < 3 else Color(1.0, 0.88, 0.7)
		lc.a = 0.5 * a
		var lr: float = 9.0 * minf(far_k, 2.2)
		for p: Vector2 in _lamps:
			if view.has_point(p):
				_g(p, lr, lc)
	var life: Node = map.get_node_or_null("Life")
	if life:
		# Gemi fenerleri
		var sc: Color = Color(1.0, 0.92, 0.7, 0.75 * a)
		for p: Vector2 in life.get("ship_positions"):
			if view.has_point(p):
				_g(p + Vector2(0, -6), 10.0 * minf(far_k, 2.0), sc)
		# Uçak seyir ışıkları (yanıp söner)
		var blink: float = 1.0 if fmod(_t, 1.2) < 0.15 else 0.35
		for p: Vector2 in life.get("plane_positions"):
			if view.has_point(p):
				_g(p, 9.0 * minf(far_k, 2.0), Color(1.0, 0.3, 0.25, a * blink))
				_g(p + Vector2(4, 0), 5.0 * minf(far_k, 2.0), Color(0.6, 1.0, 0.7, a * 0.6))
