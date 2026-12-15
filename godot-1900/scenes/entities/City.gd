class_name City
extends Node2D
## Haritadaki tek bir şehir-devlet: kimlik, nüfus, ideoloji ve üretim verisi.

const CLICK_RADIUS: float = 64.0

@onready var _body: Polygon2D = $Body
@onready var _ring: Line2D = $SelectionRing
@onready var _label: Label = $NameLabel

var city_id: int = -1
var city_name: String = ""
var population: int = 0
var ideology_id: String = ""
var is_player: bool = false
var city_color: Color = Color.WHITE
var base_production: Dictionary = {}

var _ring_tween: Tween


func setup(data: Dictionary) -> void:
	city_id = data["id"]
	city_name = data["name"]
	population = data["population"]
	ideology_id = data["ideology"]
	is_player = data["is_player"]
	city_color = data["color"]
	base_production = data["production"]
	if is_node_ready():
		_apply_visuals()


func _ready() -> void:
	_apply_visuals()
	# Belirme animasyonu.
	scale = Vector2.ZERO
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
		.tween_property(self, "scale", Vector2.ONE, 0.5)


func get_ideology_name() -> String:
	return String(GameManager.get_ideology(ideology_id).get("name", "?"))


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


func _apply_visuals() -> void:
	_body.color = city_color
	_label.text = ("★ " if is_player else "") + city_name
	_label.add_theme_color_override("font_color", city_color.lightened(0.35))
