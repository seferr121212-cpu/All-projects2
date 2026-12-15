class_name City
extends Node2D
## Haritadaki tek bir şehir-devlet görseli; durum EconomyManager'da tutulur.

const CLICK_RADIUS: float = 64.0

@onready var _body: Polygon2D = $Body
@onready var _ring: Line2D = $SelectionRing
@onready var _label: Label = $NameLabel

var city_id: int = -1
var city_name: String = ""

var _ring_tween: Tween


func setup(id: int, display_name: String) -> void:
	city_id = id
	city_name = display_name


func _ready() -> void:
	refresh()
	EconomyManager.city_changed.connect(func(cid: int) -> void:
		if cid == city_id:
			refresh())
	# Belirme animasyonu.
	scale = Vector2.ZERO
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
		.tween_property(self, "scale", Vector2.ONE, 0.5)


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
	var col: Color = owner_color()
	_body.color = col
	var c: Dictionary = EconomyManager.cities.get(city_id, {})
	var garrison: int = MilitaryManager.units_count(c.get("garrison", {}))
	_label.text = "%s%s%s" % ["★ " if is_player() else "", city_name, "  ⚔%d" % garrison if garrison > 0 else ""]
	_label.add_theme_color_override("font_color", col.lightened(0.35))
