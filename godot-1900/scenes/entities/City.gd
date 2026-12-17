class_name City
extends Node2D
## Haritadaki şehir-devlet görseli. Nüfus, inşa edilen binalar ve çağa göre değişir:
## 1900'de tuğla evler ve duman, 2026'da gökdelenler ve güneş panelleri.

const CLICK_RADIUS: float = 170.0
const SPRITE_SCALE: float = 0.8
## Dünya haritasında şehir dokusu: şehir planının her karesi 16 px'lik izometrik kareye çizilir.
const UTW: float = 26.0
const PLAN_TILE_PPM: float = 64.0 / (8.0 * 1.41421356)
const BUILDING_BOOST: float = 1.45   # harita ölçeğinde binalar okunur olsun

@onready var _ring: Line2D = $SelectionRing
@onready var _label: Label = $NameLabel
@onready var _smoke: CPUParticles2D = $Smoke

var city_id: int = -1
var city_name: String = ""

var _ring_tween: Tween
var _era: int = -1
var _sprite: Sprite2D
var _urban: Node2D                 # y-sıralı plan binaları
var _ground: Node2D                # yollar ve arsalar
var _usprites: Dictionary = {}     # oid -> Sprite2D
var _extent: Vector2 = Vector2(196, 98)
var _urban_dirty: bool = false
var _urban_wait: float = 0.0
## Canlı dünya katmanları için (yerel koordinat): baca dumanı, gece ışıkları, havalimanı.
var smoke_points: PackedVector2Array = PackedVector2Array()
var light_points: PackedVector3Array = PackedVector3Array()   # (x, y, parlaklık)
var airport_point: Vector2 = Vector2.INF


func setup(id: int, display_name: String) -> void:
	city_id = id
	city_name = display_name
	if is_node_ready():
		refresh()


func _ready() -> void:
	var bg: StyleBoxFlat = UITheme.box(Color(0.05, 0.07, 0.1, 0.78), 9, Color(1, 1, 1, 0.12), 1, 10, 2)
	_label.add_theme_stylebox_override("normal", bg)
	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color(0.8, 0.8, 0.8, 0.5))
	grad.set_color(1, Color(0.6, 0.6, 0.6, 0.0))
	_smoke.color_ramp = grad
	var soft: GradientTexture2D = GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.width = 32
	soft.height = 32
	var sg: Gradient = Gradient.new()
	sg.set_color(0, Color(1, 1, 1, 1))
	sg.set_color(1, Color(1, 1, 1, 0))
	soft.gradient = sg
	_smoke.texture = soft
	_smoke.scale_amount_min = 0.5
	_smoke.scale_amount_max = 1.1
	GameManager.paused_changed.connect(func(p: bool) -> void: _smoke.speed_scale = 0.0 if p else 1.0)
	GameManager.month_passed.connect(func(_y: int, _m: int) -> void:
		if TechManager.get_era_index() != _era:
			refresh())
	refresh()
	EconomyManager.city_changed.connect(func(cid: int) -> void:
		if cid == city_id:
			refresh())
	CityPlanner.plan_changed.connect(func(cid: int) -> void:
		if cid == city_id:
			_urban_dirty = true)
	# Belirme animasyonu.
	scale = Vector2.ZERO
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
		.tween_property(self, "scale", Vector2.ONE, 0.5)


func _process(delta: float) -> void:
	_urban_wait -= delta
	if _urban_dirty and _urban_wait <= 0.0:
		_urban_dirty = false
		_urban_wait = 0.5
		_rebuild_urban()
	# Uzaklaşınca etiket okunur kalsın (ters ölçek).
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam:
		var k: float = clampf(1.0 / cam.zoom.x, 1.0, 4.2)
		_label.pivot_offset = Vector2(_label.size.x * 0.5, 0)
		_label.scale = Vector2(k, k)


func owner_id() -> int:
	return int(EconomyManager.cities.get(city_id, {}).get("owner", city_id))


func is_player() -> bool:
	return owner_id() == GameManager.PLAYER_ID


func owner_color() -> Color:
	return DiplomacyManager.factions.get(owner_id(), {}).get("color", Color.WHITE)


func contains_point(world_point: Vector2) -> bool:
	var d: Vector2 = world_point - global_position
	var r: Vector2 = Vector2(maxf(CLICK_RADIUS, _extent.x), maxf(CLICK_RADIUS * 0.6, _extent.y))
	return (d.x * d.x) / (r.x * r.x) + (d.y * d.y) / (r.y * r.y) <= 1.0


func set_selected(selected: bool) -> void:
	if _ring_tween:
		_ring_tween.kill()
	_ring.visible = selected
	if selected:
		_ring.modulate.a = 1.0
		_ring_tween = create_tween().set_loops()
		_ring_tween.tween_property(_ring, "modulate:a", 0.35, 0.6)
		_ring_tween.tween_property(_ring, "modulate:a", 1.0, 0.6)


func refresh() -> void:
	_era = TechManager.get_era_index()
	var col: Color = owner_color()
	var c: Dictionary = EconomyManager.cities.get(city_id, {})
	var garrison: int = MilitaryManager.units_count(c.get("garrison", {}))
	_label.text = "%s%s%s" % ["★ " if is_player() else "", city_name, "   ⚔ %d" % garrison if garrison > 0 else ""]
	_label.add_theme_color_override("font_color", col.lightened(0.45))
	_label.reset_size()
	_label.position.x = -_label.size.x * 0.5
	_smoke.emitting = false   # fabrika bacaları artık sprite içinde
	_smoke.position = Vector2(-12, -200)
	_update_sprite()
	_rebuild_urban()
	queue_redraw()


# --- Çizim -------------------------------------------------------------------------

func _update_sprite() -> void:
	var c: Dictionary = EconomyManager.cities.get(city_id, {})
	var score: float = 3.0
	if not c.is_empty():
		score = EconomyManager.building_count(c) + float(c["pop"]) / 150000.0
	var level: int = 0 if score < 5.0 else (1 if score < 10.0 else 2)
	var path: String = "res://assets/sprites/city_%d_%d.png" % [clampi(_era, 0, 3), level]
	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(_sprite)
		move_child(_sprite, 0)
	_sprite.texture = load(path)
	var key: String = path.get_file().get_basename()
	if Art.meta(key).is_empty():
		_sprite.scale = Vector2(0.8, 0.8)
		_sprite.offset = Vector2(0, -127)
	else:
		_sprite.scale = Vector2(SPRITE_SCALE, SPRITE_SCALE)
		_sprite.offset = Art.ground_offset(key)


func _draw() -> void:
	var col: Color = owner_color()
	# Fraksiyon rengi: zemin halkası + bayrak
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in 41:
		var a: float = TAU * i / 40.0
		pts.append(Vector2(cos(a) * _extent.x, sin(a) * _extent.y))
	draw_polyline(pts, Color(col, 0.55), 2.0, true)
	var pole_base: Vector2 = Vector2(-_extent.x * 0.9, 10)
	draw_line(pole_base, pole_base + Vector2(0, -64), Color("d8dde6"), 2.5)
	draw_colored_polygon(PackedVector2Array([
		pole_base + Vector2(0, -64), pole_base + Vector2(30, -54), pole_base + Vector2(0, -44)]), col)


# --- Şehir dokusu (plan) -------------------------------------------------------------------

func _uloc(t: Vector2) -> Vector2:
	return Vector2((t.x - t.y) * UTW * 0.5, (t.x + t.y - CityPlanner.N) * UTW * 0.25)


func _udiamond(t: Vector2i, inset: float = 0.0) -> PackedVector2Array:
	var tt: Vector2 = Vector2(t)
	return PackedVector2Array([_uloc(tt + Vector2(inset, inset)), _uloc(tt + Vector2(1.0 - inset, inset)),
		_uloc(tt + Vector2(1.0 - inset, 1.0 - inset)), _uloc(tt + Vector2(inset, 1.0 - inset))])


## Şehir planındaki binaları ve yolları haritaya minyatür olarak koyar; plan yoksa tek görsel kalır.
func _rebuild_urban() -> void:
	if not is_node_ready():
		return
	var p: Dictionary = CityPlanner.plan_of(city_id)
	if p.is_empty():
		if _sprite:
			_sprite.visible = true
		return
	if _sprite:
		_sprite.visible = false
	if _urban == null:
		_ground = Node2D.new()
		_ground.draw.connect(_draw_ground)
		add_child(_ground)
		move_child(_ground, 0)
		_urban = Node2D.new()
		_urban.y_sort_enabled = true
		add_child(_urban)
		move_child(_urban, 1)
	for oid: int in _usprites.keys():
		if not p["objs"].has(oid):
			(_usprites[oid] as Node).queue_free()
			_usprites.erase(oid)
	for oid: int in p["objs"]:
		var o: Dictionary = p["objs"][oid]
		var spr: Sprite2D = _usprites.get(oid)
		if spr == null:
			spr = Sprite2D.new()
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			_urban.add_child(spr)
			_usprites[oid] = spr
		var name: String = _plan_sprite(o)
		var path: String = "res://assets/plan/%s.png" % name
		if spr.get_meta("tex", "") != name:
			# Tek atlas dokusu: tüm şehir binaları toplu çizilir.
			var at: Texture2D = PlanAtlas.get_tex(name)
			var k: float = 1.0
			if at != null:
				spr.texture = at
				k = PlanAtlas.SCALE
			else:
				spr.texture = load(path) if ResourceLoader.exists(path) else null
			spr.set_meta("tex", name)
			var ppm: float = float(Art.meta(name).get("px_per_m", 12.0))
			spr.scale = Vector2.ONE * (UTW / 64.0) * PLAN_TILE_PPM / ppm * BUILDING_BOOST / k
			spr.offset = Art.ground_offset(name) * k
		var size: int = int(o["size"])
		spr.position = _uloc(Vector2(o["pos"]) + Vector2(size, size) * 0.5)
		spr.modulate = Color(1, 1, 1) if o["done"] else Color(1.0, 0.85, 0.6, 0.55)
	_collect_life_points(p)
	# Kapsam: yolların dış sınırı (halka, etiket ve tıklama alanı)
	var ex: Vector2 = Vector2(150, 75)
	for t: Vector2i in p["roads"]:
		if int(p["roads"][t]) == 3:
			continue
		var l: Vector2 = _uloc(Vector2(t) + Vector2(0.5, 0.5))
		ex = Vector2(maxf(ex.x, absf(l.x) + 18.0), maxf(ex.y, absf(l.y) + 12.0))
	_extent = Vector2(maxf(ex.x, ex.y * 2.0), maxf(ex.y, ex.x * 0.5)) * 1.08
	_ring.scale = Vector2(_extent.x / 196.0, _extent.y / 98.0)
	_label.position.y = _extent.y + 8.0
	_ground.queue_redraw()
	queue_redraw()


const SMOKE_IDS: Array[String] = ["factory", "mega_factory", "coal_plant", "power_plant", "arms_factory"]


func _collect_life_points(p: Dictionary) -> void:
	smoke_points = PackedVector2Array()
	light_points = PackedVector3Array()
	airport_point = Vector2.INF
	for oid: int in p["objs"]:
		var o: Dictionary = p["objs"][oid]
		if not o["done"]:
			continue
		var size: int = int(o["size"])
		var at: Vector2 = _uloc(Vector2(o["pos"]) + Vector2(size, size) * 0.5)
		var id: String = String(o["id"])
		var w: float = 0.6
		if o["kind"] == "z":
			var lv: int = int(o["level"])
			w = 0.35 + 0.22 * lv if id != "i" else 0.4
			if id == "i" and (oid % 2 == 0 or lv >= 2):
				smoke_points.append(at + Vector2(4, -10.0 - 5.0 * lv))
		elif id in SMOKE_IDS:
			smoke_points.append(at + Vector2(-4, -22.0 - 4.0 * size))
			w = 0.7
		elif id == "airport":
			airport_point = at
			w = 1.2
		light_points.append(Vector3(at.x, at.y - 4.0, w * (0.8 + 0.25 * size)))


func _plan_sprite(o: Dictionary) -> String:
	if o["kind"] == "z":
		var k: String = { "r": "res", "c": "com", "i": "ind" }[o["id"]]
		return "p_%s%d_%d" % [k, int(o["level"]), int(o["var"]) % (3 if k == "res" else 2)]
	return "p_" + String(o["id"])


## Zemin (hale, arsalar, yollar) tek bir üçgen dizisi olarak çizilir: şehir başına tek çizim çağrısı.
func _draw_ground() -> void:
	var p: Dictionary = CityPlanner.plan_of(city_id)
	if p.is_empty():
		return
	var era: int = TechManager.get_era_index()
	var pts: PackedVector2Array = PackedVector2Array()
	var cols: PackedColorArray = PackedColorArray()
	# Kentsel zemin: yolların çevresinde yumuşak toprak/beton halesi
	var halo: Color = Color(0.5, 0.46, 0.34, 0.22) if era == 0 else Color(0.5, 0.5, 0.48, 0.2)
	for t: Vector2i in p["roads"]:
		if int(p["roads"][t]) != 3:
			_quad(pts, cols, _udiamond(t, -0.6), halo)
	# Arsalar
	for oid: int in p["objs"]:
		var o: Dictionary = p["objs"][oid]
		var col: Color
		if o["kind"] == "z":
			col = { "r": Color(0.55, 0.62, 0.38), "c": Color(0.62, 0.6, 0.56), "i": Color(0.5, 0.46, 0.4) }[o["id"]]
			if era >= 2 and int(o["level"]) >= 2:
				col = col.lerp(Color(0.6, 0.6, 0.6), 0.5)
		else:
			col = Color(0.58, 0.56, 0.5)
		var size: int = int(o["size"])
		var tt: Vector2 = Vector2(o["pos"])
		_quad(pts, cols, PackedVector2Array([_uloc(tt + Vector2(0.04, 0.04)), _uloc(tt + Vector2(size - 0.04, 0.04)),
			_uloc(tt + Vector2(size - 0.04, size - 0.04)), _uloc(tt + Vector2(0.04, size - 0.04))]), col)
	# Yollar: komşu yol kareleri arasında şerit (genişlik yol türüne göre)
	var road: Color = Color(0.62, 0.53, 0.38) if era == 0 else Color(0.4, 0.4, 0.42)
	for t: Vector2i in p["roads"]:
		var lvl: int = int(p["roads"][t])
		var c0: Vector2 = _uloc(Vector2(t) + Vector2(0.5, 0.5))
		var col: Color = Color(0.26, 0.26, 0.28) if lvl == 3 else road
		var hw: float = UTW * (0.25 if lvl == 3 else (0.2 if lvl == 2 else 0.14))
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			if p["roads"].has(t + d):
				var c1: Vector2 = _uloc(Vector2(t + d) + Vector2(0.5, 0.5))
				var n: Vector2 = (c1 - c0).orthogonal().normalized() * hw
				_quad(pts, cols, PackedVector2Array([c0 - n, c1 - n, c1 + n, c0 + n]), col)
		# Kavşak düğümü (küçük eşkenar dörtgen)
		_quad(pts, cols, PackedVector2Array([c0 + Vector2(-hw * 1.2, 0), c0 + Vector2(0, -hw * 0.8),
			c0 + Vector2(hw * 1.2, 0), c0 + Vector2(0, hw * 0.8)]), col)
	if pts.is_empty():
		return
	var idx: PackedInt32Array = PackedInt32Array()
	idx.resize(pts.size() / 4 * 6)
	for q: int in pts.size() / 4:
		var b: int = q * 4
		idx[q * 6] = b
		idx[q * 6 + 1] = b + 1
		idx[q * 6 + 2] = b + 2
		idx[q * 6 + 3] = b
		idx[q * 6 + 4] = b + 2
		idx[q * 6 + 5] = b + 3
	RenderingServer.canvas_item_add_triangle_array(_ground.get_canvas_item(), idx, pts, cols)


func _quad(pts: PackedVector2Array, cols: PackedColorArray, q: PackedVector2Array, col: Color) -> void:
	pts.append_array(q)
	for i: int in 4:
		cols.append(col)
