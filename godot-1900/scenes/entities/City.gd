class_name City
extends Node2D
## Haritadaki şehir-devlet görseli. Nüfus, inşa edilen binalar ve çağa göre değişir:
## 1900'de tuğla evler ve duman, 2026'da gökdelenler ve güneş panelleri.

const CLICK_RADIUS: float = 64.0
const PLATE_HALF: Vector2 = Vector2(78, 39)
## Çağ başına: duvar rengi, çatı rengi, min/maks bina yüksekliği
const ERA_STYLE: Array[Dictionary] = [
	{ "wall": Color("a8573d"), "roof": Color("7a3b2b"), "h": Vector2(14, 26) },
	{ "wall": Color("8e8b86"), "roof": Color("5e5b57"), "h": Vector2(22, 38) },
	{ "wall": Color("9aa7b5"), "roof": Color("6b7787"), "h": Vector2(34, 58) },
	{ "wall": Color("7fb6d6"), "roof": Color("c9ecff"), "h": Vector2(44, 96) },
]

@onready var _ring: Line2D = $SelectionRing
@onready var _label: Label = $NameLabel
@onready var _smoke: CPUParticles2D = $Smoke

var city_id: int = -1
var city_name: String = ""

var _ring_tween: Tween
var _era: int = -1
var _slots: Array[Vector2] = []


func setup(id: int, display_name: String) -> void:
	city_id = id
	city_name = display_name
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = id * 7919 + 13
	# İzgara düzeninde bina yerleri (izometrik koordinat), karıştırılmış.
	for gx: int in range(-2, 3):
		for gy: int in range(-2, 3):
			if absi(gx) + absi(gy) <= 3:
				_slots.append(Vector2(gx, gy))
	for i: int in range(_slots.size() - 1, 0, -1):
		var j: int = rng.randi() % (i + 1)
		var tmp: Vector2 = _slots[i]
		_slots[i] = _slots[j]
		_slots[j] = tmp
	if is_node_ready():
		refresh()


func _ready() -> void:
	var bg: StyleBoxFlat = UITheme.box(Color(0.05, 0.07, 0.1, 0.78), 9, Color(1, 1, 1, 0.12), 1, 10, 2)
	_label.add_theme_stylebox_override("normal", bg)
	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color(0.75, 0.75, 0.75, 0.55))
	grad.set_color(1, Color(0.6, 0.6, 0.6, 0.0))
	_smoke.color_ramp = grad
	GameManager.paused_changed.connect(func(p: bool) -> void: _smoke.speed_scale = 0.0 if p else 1.0)
	GameManager.month_passed.connect(func(_y: int, _m: int) -> void:
		if TechManager.get_era_index() != _era:
			refresh())
	refresh()
	EconomyManager.city_changed.connect(func(cid: int) -> void:
		if cid == city_id:
			refresh())
	# Belirme animasyonu.
	scale = Vector2.ZERO
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
		.tween_property(self, "scale", Vector2.ONE, 0.5)


func _process(_delta: float) -> void:
	# Uzaklaşınca etiket okunur kalsın (ters ölçek).
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam:
		var k: float = clampf(1.0 / cam.zoom.x, 1.0, 2.6)
		_label.pivot_offset = Vector2(_label.size.x * 0.5, 0)
		_label.scale = Vector2(k, k)


func owner_id() -> int:
	return int(EconomyManager.cities.get(city_id, {}).get("owner", city_id))


func is_player() -> bool:
	return owner_id() == GameManager.PLAYER_ID


func owner_color() -> Color:
	return DiplomacyManager.factions.get(owner_id(), {}).get("color", Color.WHITE)


func contains_point(world_point: Vector2) -> bool:
	return global_position.distance_to(world_point) <= CLICK_RADIUS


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
	_smoke.emitting = _era <= 1
	_smoke.position = Vector2(-20, -30 - ERA_STYLE[mini(_era, 1)]["h"].x)
	queue_redraw()


# --- Çizim -------------------------------------------------------------------------

func _iso(gx: float, gy: float) -> Vector2:
	return Vector2((gx - gy) * 13.0, (gx + gy) * 6.5)


func _draw() -> void:
	var col: Color = owner_color()
	var c: Dictionary = EconomyManager.cities.get(city_id, {})
	var era: int = _era if _era >= 0 else 0
	var style: Dictionary = ERA_STYLE[era]

	# Zemin plakası
	var plate: PackedVector2Array = PackedVector2Array([
		Vector2(0, -PLATE_HALF.y), Vector2(PLATE_HALF.x, 0), Vector2(0, PLATE_HALF.y), Vector2(-PLATE_HALF.x, 0)])
	draw_colored_polygon(_offset(plate, Vector2(0, 7)), Color(0, 0, 0, 0.35))
	draw_colored_polygon(plate, col.darkened(0.55).lerp(Color("2a2f38"), 0.45))
	var inner: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in plate:
		inner.append(p * 0.9)
	draw_colored_polygon(inner, Color("3a414d") if era < 2 else Color("464e5c"))
	draw_polyline(PackedVector2Array([plate[0], plate[1], plate[2], plate[3], plate[0]]), col, 3.0, true)

	# Çağa özgü zemin detayı: modern çağda yollar ve güneş panelleri
	if era >= 2:
		draw_line(_iso(-3, 0), _iso(3, 0), Color("5b6472"), 5.0)
	if era >= 3:
		for k: int in 3:
			var o: Vector2 = _iso(1.6, -2.2 + k * 0.7)
			draw_colored_polygon(PackedVector2Array([o + Vector2(0, -4), o + Vector2(10, 0), o + Vector2(0, 4), o + Vector2(-10, 0)]), Color("2b6cb0"))

	# Binalar (nüfus + inşa edilen bina sayısına göre)
	var count: int = 3
	if not c.is_empty():
		count = clampi(3 + EconomyManager.building_count(c) + int(c["pop"] / 90000.0), 3, _slots.size())
	var picks: Array[Vector2] = []
	for i: int in count:
		picks.append(_slots[i])
	picks.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x + a.y < b.x + b.y)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = city_id * 131 + era
	for slot: Vector2 in picks:
		var h: float = rng.randf_range(style["h"].x, style["h"].y)
		var big: bool = (int(slot.x) + int(slot.y)) % 2 == 0
		_draw_box(_iso(slot.x, slot.y), 10.0 if big else 8.0, h, style["wall"], style["roof"])

	# Bayrak
	var pole_base: Vector2 = Vector2(-PLATE_HALF.x * 0.62, -2)
	draw_line(pole_base, pole_base + Vector2(0, -44), Color("d8dde6"), 2.5)
	draw_colored_polygon(PackedVector2Array([
		pole_base + Vector2(0, -44), pole_base + Vector2(26, -37), pole_base + Vector2(0, -30)]), col)


func _offset(poly: PackedVector2Array, off: Vector2) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in poly:
		out.append(p + off)
	return out


## Izometrik kutu: üst yüz + sol/sağ yan yüz (farklı parlaklıkta).
func _draw_box(base: Vector2, s: float, h: float, wall: Color, roof: Color) -> void:
	var hs: float = s * 0.5
	var l: Vector2 = base + Vector2(-s, 0)
	var r: Vector2 = base + Vector2(s, 0)
	var f: Vector2 = base + Vector2(0, hs)
	var b: Vector2 = base + Vector2(0, -hs)
	var up: Vector2 = Vector2(0, -h)
	draw_colored_polygon(PackedVector2Array([l, f, f + up, l + up]), wall.darkened(0.18))
	draw_colored_polygon(PackedVector2Array([f, r, r + up, f + up]), wall.darkened(0.38))
	draw_colored_polygon(PackedVector2Array([l + up, f + up, r + up, b + up]), roof)
	# Pencere ışıkları (yüksek binalarda)
	if h > 50.0:
		for i: int in int(h / 14.0):
			var y: float = -6.0 - i * 12.0
			draw_line(f + Vector2(3, y), r + Vector2(-3, y), Color(1, 1, 0.75, 0.55), 1.5)
