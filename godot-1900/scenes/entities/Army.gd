class_name ArmyMarker
extends Node2D
## Haritada hareket eden ordu: en güçlü birim türünün sprite'ı, bayrak, asker sayısı, hedefe kesikli yol.

const UNIT_PRIORITY: Array[String] = ["drone", "aircraft", "missile", "tank", "mech", "artillery", "cavalry", "infantry"]
## Birim sprite'ının ayak noktası (px, sprite merkezinden aşağı).
const FOOT: Dictionary = { "infantry": 41.0, "cavalry": 41.0, "tank": 22.0, "artillery": 22.0, "mech": 22.0, "missile": 43.0, "aircraft": 63.0, "drone": 138.0 }
const UNIT_SCALE: float = 0.5

var army_id: int = -1
var color: Color = Color.WHITE
var count: int = 0
var _target: Vector2 = Vector2.ZERO
var _bob: float = 0.0
var _kind: String = ""
var _sprite: Sprite2D
var _last_x: float = 0.0
var _flip: bool = false


func _ready() -> void:
	_sprite = Sprite2D.new()
	add_child(_sprite)


func _process(delta: float) -> void:
	_bob += delta * 6.0
	if _sprite and _sprite.texture:
		var air: bool = _kind == "aircraft" or _kind == "drone"
		var off: Vector2 = Art.ground_offset("ship_frigate") if _kind == "transport" \
				else Art.ground_offset("unit_" + _kind, Vector2(0, -FOOT.get(_kind, 41.0)))
		_sprite.offset = off
		_sprite.position = Vector2(0, -(22.0 if air and Art.meta("unit_" + _kind).is_empty() else 0.0) + sin(_bob) * (3.0 if air else 1.0))
	queue_redraw()


func _draw() -> void:
	draw_dashed_line(Vector2.ZERO, _target - position, Color(color.r, color.g, color.b, 0.7), 3.0, 12.0)
	var air: bool = _kind == "aircraft" or _kind == "drone"
	var sh: PackedVector2Array = PackedVector2Array()
	for i: int in 25:
		var a: float = TAU * i / 24.0
		sh.append(Vector2(cos(a) * 26.0, sin(a) * 13.0 + 2.0))
	draw_colored_polygon(sh, Color(0, 0, 0, 0.22 if air else 0.38))
	# Bayrak direği
	draw_line(Vector2(-22, 0), Vector2(-22, -64), Color("d8dde6"), 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-22, -64), Vector2(0, -57), Vector2(-22, -50)]), color)
	# Asker sayısı rozeti
	var txt: String = str(count)
	draw_circle(Vector2(26, -6), 11.0, Color(0.05, 0.07, 0.1, 0.85))
	draw_arc(Vector2(26, -6), 11.0, 0.0, TAU, 20, color, 2.0, true)
	draw_string(ThemeDB.fallback_font, Vector2(14, -0.5), txt, HORIZONTAL_ALIGNMENT_CENTER, 24, 13, Color.WHITE)


func update_from(army: Dictionary) -> void:
	var prev: Vector2 = position
	position = army["pos"]
	_target = EconomyManager.cities[army["to"]]["pos"]
	var units: Dictionary = army["units"]
	count = MilitaryManager.units_count(units)
	if absf(position.x - prev.x) > 0.01:
		_flip = position.x < prev.x
	elif _target.x != position.x:
		_flip = _target.x < position.x
	var kind: String = "infantry"
	for k: String in UNIT_PRIORITY:
		if int(units.get(k, 0)) > 0:
			kind = k
			break
	if army.get("at_sea", false):
		kind = "transport"
	if kind != _kind and _sprite:
		_kind = kind
		if kind == "transport":   # denizde: nakliye gemisi
			_sprite.texture = load("res://assets/sprites/ship_frigate.png")
			_sprite.scale = Vector2(0.36, 0.36)
		else:
			_sprite.texture = load("res://assets/sprites/unit_%s.png" % kind)
			_sprite.scale = Vector2(UNIT_SCALE, UNIT_SCALE)
	if _sprite:
		_sprite.flip_h = _flip
