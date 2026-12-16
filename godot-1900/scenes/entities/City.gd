class_name City
extends Node2D
## Haritadaki şehir-devlet görseli. Nüfus, inşa edilen binalar ve çağa göre değişir:
## 1900'de tuğla evler ve duman, 2026'da gökdelenler ve güneş panelleri.

const CLICK_RADIUS: float = 170.0
const SPRITE_SCALE: float = 0.8

@onready var _ring: Line2D = $SelectionRing
@onready var _label: Label = $NameLabel
@onready var _smoke: CPUParticles2D = $Smoke

var city_id: int = -1
var city_name: String = ""

var _ring_tween: Tween
var _era: int = -1
var _sprite: Sprite2D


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
	_smoke.emitting = false   # fabrika bacaları artık sprite içinde
	_smoke.position = Vector2(-12, -200)
	_update_sprite()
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
		pts.append(Vector2(cos(a) * 196.0, sin(a) * 98.0))
	draw_polyline(pts, Color(col, 0.85), 3.0, true)
	var pole_base: Vector2 = Vector2(-176, 10)
	draw_line(pole_base, pole_base + Vector2(0, -64), Color("d8dde6"), 2.5)
	draw_colored_polygon(PackedVector2Array([
		pole_base + Vector2(0, -64), pole_base + Vector2(30, -54), pole_base + Vector2(0, -44)]), col)
