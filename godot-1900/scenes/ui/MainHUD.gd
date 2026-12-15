class_name MainHUD
extends CanvasLayer
## Üst bar (kaynaklar, tarih, hız) ve şehir bilgi paneli.

const RESOURCE_ICONS: Dictionary = { "food": "🌾", "industry": "🏭", "gold": "💰", "science": "🔬" }

@onready var _res_labels: Dictionary = {
	"food": %FoodLabel, "industry": %IndustryLabel, "gold": %GoldLabel, "science": %ScienceLabel,
}
@onready var _date_label: Label = %DateLabel
@onready var _pause_button: Button = %PauseButton
@onready var _speed_buttons: Dictionary = {
	1: %Speed1Button, 2: %Speed2Button, 4: %Speed4Button,
}
@onready var _city_panel: PanelContainer = %CityPanel
@onready var _city_name: Label = %CityNameLabel
@onready var _owner_label: Label = %OwnerLabel
@onready var _info_label: Label = %InfoLabel
@onready var _production_label: Label = %ProductionLabel
@onready var _close_button: Button = %CloseButton

var _shown_city: City = null
var _panel_tween: Tween


func _ready() -> void:
	_pause_button.pressed.connect(func() -> void: GameManager.set_paused(not GameManager.paused))
	for s: int in _speed_buttons:
		(_speed_buttons[s] as Button).pressed.connect(func() -> void: GameManager.set_speed(s))
	_close_button.pressed.connect(hide_city)

	GameManager.date_changed.connect(func(_y: float) -> void: _refresh_date())
	GameManager.speed_changed.connect(func(_s: int) -> void: _refresh_speed_buttons())
	GameManager.paused_changed.connect(func(_p: bool) -> void: _refresh_speed_buttons())
	EconomyManager.resources_changed.connect(_refresh_resources)

	_refresh_date()
	_refresh_speed_buttons()
	_refresh_resources()


func bind_map(map: Node) -> void:
	map.city_selected.connect(show_city)
	map.selection_cleared.connect(hide_city)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		GameManager.set_paused(not GameManager.paused)
		get_viewport().set_input_as_handled()


func show_city(city: City) -> void:
	_shown_city = city
	_refresh_city_panel()
	if not _city_panel.visible:
		_city_panel.visible = true
		_city_panel.modulate.a = 0.0
		if _panel_tween:
			_panel_tween.kill()
		_panel_tween = create_tween()
		_panel_tween.tween_property(_city_panel, "modulate:a", 1.0, 0.2)


func hide_city() -> void:
	_shown_city = null
	_city_panel.visible = false


func _refresh_city_panel() -> void:
	if _shown_city == null:
		return
	var c: City = _shown_city
	_city_name.text = c.city_name
	_city_name.add_theme_color_override("font_color", c.city_color.lightened(0.3))
	_owner_label.text = "Oyuncu" if c.is_player else "Yapay Zeka"
	_info_label.text = "Nüfus: %s\nİdeoloji: %s" % [_format_number(c.population), c.get_ideology_name()]
	var rates: Dictionary = EconomyManager.get_city_rates(c.city_id)
	var lines: Array[String] = []
	for res: String in EconomyManager.RESOURCES:
		lines.append("%s %s: %.1f/sn" % [RESOURCE_ICONS[res], EconomyManager.RESOURCE_NAMES[res], rates[res]])
	_production_label.text = "\n".join(lines)


func _refresh_date() -> void:
	_date_label.text = GameManager.get_date_string()


func _refresh_speed_buttons() -> void:
	_pause_button.set_pressed_no_signal(GameManager.paused)
	for s: int in _speed_buttons:
		(_speed_buttons[s] as Button).set_pressed_no_signal(not GameManager.paused and GameManager.speed == s)


func _refresh_resources() -> void:
	var totals: Dictionary = EconomyManager.get_player_totals()
	for res: String in EconomyManager.RESOURCES:
		(_res_labels[res] as Label).text = "%s %s: %s" % [
			RESOURCE_ICONS[res], EconomyManager.RESOURCE_NAMES[res], _format_number(int(totals[res]))]
	_refresh_city_panel()


func _format_number(value: int) -> String:
	var s: String = str(absi(value))
	var out: String = ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if value < 0 else "") + s + out
