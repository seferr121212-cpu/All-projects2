class_name Settings
extends RefCounted
## Kalıcı oyuncu ayarları (user://settings.cfg): ses, ekran, arayüz ölçeği, harita efektleri.

const PATH: String = "user://settings.cfg"
const DEFAULTS: Dictionary = {
	"music": 0.7, "sfx": 0.8, "fullscreen": false, "ui_scale": 1.0,
	"day_cycle": true, "clouds": true, "pan_speed": 1.0, "autosave": true,
}

static var _cfg: ConfigFile


static func _load() -> ConfigFile:
	if _cfg == null:
		_cfg = ConfigFile.new()
		_cfg.load(PATH)
	return _cfg


static func get_value(key: String) -> Variant:
	return _load().get_value("settings", key, DEFAULTS.get(key))


static func set_value(key: String, value: Variant) -> void:
	_cfg = null   # dosyayı başka yerler de yazar (öğretici bayrağı): önce taze oku
	_load().set_value("settings", key, value)
	_cfg.save(PATH)
	apply_one(key)


static func apply_all() -> void:
	for k: String in DEFAULTS:
		apply_one(k)


static func apply_one(key: String) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	match key:
		"music", "sfx":
			var am: Node = tree.root.get_node_or_null("AudioManager")
			if am and am.has_method("set_volumes"):
				am.set_volumes(float(get_value("music")), float(get_value("sfx")))
		"fullscreen":
			if DisplayServer.get_name() != "headless":
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if bool(get_value("fullscreen")) else DisplayServer.WINDOW_MODE_WINDOWED)
		"ui_scale":
			tree.root.content_scale_factor = float(get_value("ui_scale"))
		"day_cycle", "clouds", "pan_speed":
			var map: Node = tree.current_scene if tree.current_scene and tree.current_scene.has_method("apply_settings") else null
			if map == null:
				for c: Node in tree.root.get_children():
					if c.has_method("apply_settings"):
						map = c
			if map:
				map.apply_settings()
