class_name Art
extends RefCounted
## Blender ile üretilen görsellere erişim: sprite'ların zemin noktası (data/sprites.json) ve ikonlar.

static var _meta: Dictionary = {}
static var _icons: Dictionary = {}


static func meta(sprite_name: String) -> Dictionary:
	if _meta.is_empty() and FileAccess.file_exists("res://data/sprites.json"):
		_meta = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites.json"))
	return _meta.get(sprite_name, {})


## Sprite2D (centered) için offset: zemin noktası düğümün konumuna gelsin.
static func ground_offset(sprite_name: String, fallback: Vector2 = Vector2.ZERO) -> Vector2:
	var m: Dictionary = meta(sprite_name)
	if m.is_empty():
		return fallback
	var size: Array = m["size"]
	var origin: Array = m["origin"]
	return Vector2(float(size[0]) * 0.5 - float(origin[0]), float(size[1]) * 0.5 - float(origin[1]))


static func icon(icon_name: String) -> Texture2D:
	if not _icons.has(icon_name):
		var path: String = "res://assets/icons/%s.png" % icon_name
		_icons[icon_name] = load(path) if ResourceLoader.exists(path) else null
	return _icons[icon_name]
