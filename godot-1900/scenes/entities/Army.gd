class_name ArmyMarker
extends Node2D
## Haritada hareket eden ordu: renkli bayraklı kule işareti, asker sayısı ve hedefe kesikli yol.

var army_id: int = -1
var color: Color = Color.WHITE
var count: int = 0
var _target: Vector2 = Vector2.ZERO
var _bob: float = 0.0


func _process(delta: float) -> void:
	_bob += delta * 6.0
	queue_redraw()


func _draw() -> void:
	# Hedefe kesikli çizgi (yerel koordinat)
	draw_dashed_line(Vector2.ZERO, _target - position, Color(color.r, color.g, color.b, 0.7), 3.0, 12.0)
	# Gölge
	draw_colored_polygon(PackedVector2Array([Vector2(0, 8), Vector2(22, 17), Vector2(0, 26), Vector2(-22, 17)]), Color(0, 0, 0, 0.35))
	var y: float = sin(_bob) * 2.0
	# Gövde
	draw_colored_polygon(PackedVector2Array([Vector2(-18, y + 6), Vector2(18, y + 6), Vector2(18, y - 20), Vector2(-18, y - 20)]), color.darkened(0.15))
	draw_polyline(PackedVector2Array([Vector2(-18, y + 6), Vector2(18, y + 6), Vector2(18, y - 20), Vector2(-18, y - 20), Vector2(-18, y + 6)]), Color(0, 0, 0, 0.85), 2.5)
	draw_colored_polygon(PackedVector2Array([Vector2(-14, y - 16), Vector2(14, y - 16), Vector2(14, y - 12), Vector2(-14, y - 12)]), color.lightened(0.35))
	draw_string(ThemeDB.fallback_font, Vector2(-18, y + 2), str(count), HORIZONTAL_ALIGNMENT_CENTER, 36, 17, Color.WHITE)


func update_from(army: Dictionary) -> void:
	position = army["pos"]
	_target = EconomyManager.cities[army["to"]]["pos"]
	count = MilitaryManager.units_count(army["units"])
