class_name ArmyMarker
extends Node2D
## Haritada hareket eden ordu işareti.

var army_id: int = -1
var color: Color = Color.WHITE
var count: int = 0


func _draw() -> void:
	draw_rect(Rect2(-16, -16, 32, 32), Color.BLACK)
	draw_rect(Rect2(-14, -14, 28, 28), color)
	draw_string(ThemeDB.fallback_font, Vector2(-14, 6), str(count), HORIZONTAL_ALIGNMENT_CENTER, 28, 18, Color.BLACK)


func update_from(army: Dictionary) -> void:
	position = army["pos"]
	var n: int = MilitaryManager.units_count(army["units"])
	if n != count:
		count = n
		queue_redraw()
