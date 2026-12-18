class_name MainHUD
extends CanvasLayer
## Üst bar (kaynaklar, tarih, hız), alt komuta çubuğu (paneller), sağ bilgi paneli (şehir/il)
## ve bildirimler. Paneller UIKit kartlarıyla kurulur: paragraf yerine ikon, çubuk ve kutucuk.

const TECH_PANEL: GDScript = preload("res://scenes/ui/TechPanel.gd")
const DIPLOMACY_PANEL: GDScript = preload("res://scenes/ui/DiplomacyPanel.gd")
const BORDER_PANEL: GDScript = preload("res://scenes/ui/BorderPanel.gd")
const MILITARY_PANEL: GDScript = preload("res://scenes/ui/MilitaryPanel.gd")
const ECONOMY_PANEL: GDScript = preload("res://scenes/ui/EconomyPanel.gd")
const TUTORIAL: GDScript = preload("res://scenes/ui/Tutorial.gd")
const STATS_PANEL: GDScript = preload("res://scenes/ui/StatsPanel.gd")
const AIR_PANEL: GDScript = preload("res://scenes/ui/AirPanel.gd")
const LOG_PANEL: GDScript = preload("res://scenes/ui/LogPanel.gd")
const PAUSE_MENU: GDScript = preload("res://scenes/ui/PauseMenu.gd")
const MINIMAP: GDScript = preload("res://scenes/ui/Minimap.gd")
const ALERTS: GDScript = preload("res://scenes/ui/Alerts.gd")
var dock_buttons: Dictionary = {}   # panel adı → alt çubuk düğmesi
const EVENT_POPUP: PackedScene = preload("res://scenes/ui/EventPopup.tscn")
const END_SCREEN: PackedScene = preload("res://scenes/ui/EndScreen.tscn")
const LEVEL_COLORS: Dictionary = {
	"info": Color("e5e7eb"), "good": Color("86efac"), "bad": Color("fca5a5"),
	"war": Color("f87171"), "event": Color("fcd34d"),
}
const MAX_TOASTS: int = 6
const SIDE_WIDTH: float = 430.0

@onready var _res_labels: Dictionary = {
	"food": %FoodLabel, "industry": %IndustryLabel, "gold": %GoldLabel, "science": %ScienceLabel,
}
@onready var _era_label: Label = %EraLabel
@onready var _date_label: Label = %DateLabel
@onready var _tax_option: OptionButton = %TaxOption
@onready var _pause_button: Button = %PauseButton
@onready var _speed_buttons: Dictionary = { 1: %Speed1Button, 2: %Speed2Button, 4: %Speed4Button }
@onready var _city_panel: PanelContainer = %CityPanel
@onready var _content: VBoxContainer = %CityContent
@onready var _toasts: VBoxContainer = %Toasts

var _panels: Dictionary = {}        # ad -> panel
var _event_popup: PanelContainer
var _end_screen: Control

var _shown_city: City = null
var _shown_province: int = -1
var _panel_tween: Tween
var _tiles: Array = []              # UIKit.tile kayıtları
var _dyn: Array[Callable] = []      # periyodik güncellenen etiketler
var _city_tab: int = 0
var _dyn_timer: float = 0.0
var _manpower_label: Label
var _backdrop: ColorRect
var _pause_menu: Control
var _minimap: Control
var _log_btn: Button
var _log_badge: Label
var _alerts: Control


func _ready() -> void:
	_panels = {
		"economy": ECONOMY_PANEL.new(), "tech": TECH_PANEL.new(), "military": MILITARY_PANEL.new(),
		"border": BORDER_PANEL.new(), "diplomacy": DIPLOMACY_PANEL.new(),
		"stats": STATS_PANEL.new(), "log": LOG_PANEL.new(), "air": AIR_PANEL.new(),
	}
	# Pencere açıkken haritayı karartan, tıklanınca pencereyi kapatan perde
	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.02, 0.03, 0.05, 0.45)
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.visible = false
	_backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			_close_panels())
	add_child(_backdrop)
	for k: String in _panels:
		add_child(_panels[k])
	_event_popup = EVENT_POPUP.instantiate()
	_end_screen = END_SCREEN.instantiate()
	add_child(_event_popup)
	add_child(_end_screen)

	_style_hud()
	_build_dock()
	for level: Dictionary in EconomyManager.TAX_LEVELS:
		_tax_option.add_item(level["name"])
	_tax_option.select(1)
	_tax_option.item_selected.connect(func(i: int) -> void: EconomyManager.set_tax_level(GameManager.PLAYER_ID, i))

	_pause_button.pressed.connect(func() -> void: GameManager.set_paused(not GameManager.paused))
	for s: int in _speed_buttons:
		(_speed_buttons[s] as Button).pressed.connect(func() -> void: GameManager.set_speed(s))
	%TechButton.visible = false
	%DiplomacyButton.visible = false

	BorderManager.changed.connect(func() -> void:
		if _shown_province >= 0:
			_rebuild_province_panel())
	GameManager.date_changed.connect(func(_y: float) -> void: _refresh_date())
	GameManager.speed_changed.connect(func(_s: int) -> void: _refresh_speed_buttons())
	GameManager.paused_changed.connect(func(_p: bool) -> void: _refresh_speed_buttons())
	GameManager.notification.connect(_toast)
	GameManager.game_ended.connect(func(won: bool, title: String, text: String) -> void:
		_end_screen.show_result(won, title, text))
	EconomyManager.resources_changed.connect(_refresh_resources)
	EconomyManager.city_changed.connect(func(id: int) -> void:
		if _shown_city and _shown_city.city_id == id:
			_rebuild_city_panel())
	TechManager.tech_researched.connect(func(f: int, _t: String) -> void:
		if f == GameManager.PLAYER_ID and _shown_city:
			_rebuild_city_panel())
	EventManager.choice_requested.connect(func(ev: Dictionary) -> void: _event_popup.show_event(ev))

	_refresh_date()
	_refresh_speed_buttons()
	_refresh_resources()


func _style_hud() -> void:
	var top: StyleBoxFlat = UITheme.box(Color(0.06, 0.08, 0.11, 0.95), 0, UITheme.BORDER, 0, 0, 0)
	top.border_width_bottom = 2
	$TopBar.add_theme_stylebox_override("panel", top)
	var side: StyleBoxFlat = UITheme.box(Color(0.05, 0.07, 0.10, 0.96), 0, UITheme.BORDER, 0, 0, 0)
	side.border_width_left = 2
	_city_panel.add_theme_stylebox_override("panel", side)
	_city_panel.offset_left = -SIDE_WIDTH
	_city_panel.offset_bottom = -92.0
	_content.add_theme_constant_override("separation", 8)
	# İşgücü göstergesi
	var gold: Label = _res_labels["science"]
	_manpower_label = Label.new()
	_manpower_label.mouse_filter = Control.MOUSE_FILTER_PASS
	gold.get_parent().add_child(_manpower_label)
	gold.get_parent().move_child(_manpower_label, gold.get_index() + 1)
	for res: String in _res_labels:
		_pill(_res_labels[res], "r_" + res, UIKit.RES_COLORS[res])
	_pill(_manpower_label, "r_manpower", UIKit.RES_COLORS["manpower"])
	(_res_labels["food"].get_parent().get_parent() as Node).get_parent().add_theme_constant_override("separation", 6)
	_date_label.add_theme_color_override("font_color", UITheme.GOLD)
	_date_label.add_theme_font_size_override("font_size", 18)
	var dst: StyleBoxFlat = UITheme.box(Color(0.98, 0.75, 0.15, 0.1), 8, Color(0.98, 0.75, 0.15, 0.45), 1, 12, 3)
	_date_label.add_theme_stylebox_override("normal", dst)
	_date_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_era_label.add_theme_color_override("font_color", Color("a5b4cf"))
	_era_label.add_theme_font_size_override("font_size", 13)
	_era_label.add_theme_stylebox_override("normal", UITheme.box(Color(1, 1, 1, 0.05), 8, Color(1, 1, 1, 0.1), 1, 10, 3))
	$TopBar.custom_minimum_size.y = 50
	var tb: StyleBoxFlat = UITheme.box(Color(0.045, 0.06, 0.09, 0.97), 0, Color(0.98, 0.75, 0.15, 0.35), 0, 0, 0)
	tb.border_width_bottom = 2
	tb.shadow_color = Color(0, 0, 0, 0.35)
	tb.shadow_size = 6
	$TopBar.add_theme_stylebox_override("panel", tb)
	# Yan panel: kenarlardan ayrık, yuvarlak köşeli kart
	var side2: StyleBoxFlat = UITheme.box(Color(0.05, 0.07, 0.10, 0.96), 12, UITheme.BORDER, 1, 0, 0)
	side2.shadow_color = Color(0, 0, 0, 0.4)
	side2.shadow_size = 10
	_city_panel.add_theme_stylebox_override("panel", side2)
	_city_panel.offset_right = -8.0
	_city_panel.offset_top = 58.0
	_city_panel.offset_left = -SIDE_WIDTH - 8.0
	_toasts.offset_right = 400.0
	_toasts.offset_bottom = -96.0
	_toasts.offset_top = -380.0


## Üst çubuktaki kaynak hapı: ikon + renkli değer, ince çerçeveli kutu içinde.
func _pill(lbl: Label, icon_name: String, col: Color) -> void:
	var row: Node = lbl.get_parent()
	var idx: int = lbl.get_index()
	var pc: PanelContainer = PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UITheme.box(Color(col.r, col.g, col.b, 0.08), 8, Color(col.r, col.g, col.b, 0.28), 1, 8, 2))
	pc.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(pc)
	row.move_child(pc, idx)
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	pc.add_child(h)
	var tex: Texture2D = Art.icon(icon_name)
	if tex:
		var ic: TextureRect = TextureRect.new()
		ic.texture = tex
		ic.custom_minimum_size = Vector2(24, 24)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(ic)
	row.remove_child(lbl)
	h.add_child(lbl)
	lbl.add_theme_color_override("font_color", col.lightened(0.1))
	lbl.add_theme_font_size_override("font_size", 15)
	pc.tooltip_text = lbl.tooltip_text


func _add_bar_icon(lbl: Label, name: String) -> void:
	var tex: Texture2D = Art.icon(name)
	if tex == null:
		return
	var icon_rect: TextureRect = TextureRect.new()
	icon_rect.texture = tex
	icon_rect.custom_minimum_size = Vector2(26, 26)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lbl.get_parent().add_child(icon_rect)
	lbl.get_parent().move_child(icon_rect, lbl.get_index())


## Alt komuta çubuğu: büyük ikonlu düğmeler.
func _build_dock() -> void:
	var dock: PanelContainer = PanelContainer.new()
	var st: StyleBoxFlat = UITheme.box(Color(0.05, 0.07, 0.10, 0.94), 12, UITheme.BORDER, 1, 8, 6)
	dock.add_theme_stylebox_override("panel", st)
	dock.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	dock.grow_horizontal = Control.GROW_DIRECTION_END
	dock.grow_vertical = Control.GROW_DIRECTION_BEGIN
	dock.offset_left = 10.0
	dock.offset_bottom = -8.0
	dock.offset_top = -8.0
	add_child(dock)
	_dock = dock
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	dock.add_child(h)
	var items: Array = [
		["economy", "Ekonomi", "r_gold", "E"], ["tech", "Teknoloji", "r_science", "T"],
		["military", "Ordu & Donanma", "unit_tank", "K"], ["air", "Hava Kuvvetleri", "u_air", "H"], ["border", "Sınırlar", "f_bunker", "B"],
		["diplomacy", "Diplomasi", "n_globe", "F"], ["stats", "İstatistik", "u_stats", "I"],
	]
	for it: Array in items:
		var b: Button = Button.new()
		b.text = String(it[1])
		b.tooltip_text = "%s [%s]" % [it[1], it[3]]
		b.custom_minimum_size = Vector2(96, 72)
		b.add_theme_font_size_override("font_size", 12)
		var tex: Texture2D = Art.icon(String(it[2]))
		if tex:
			b.icon = tex
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			b.add_theme_constant_override("icon_max_width", 40)
		var key: String = it[0]
		b.pressed.connect(func() -> void: _toggle_panel(key))
		h.add_child(b)
		dock_buttons[key] = b


func _toggle_panel(key: String) -> void:
	for k: String in _panels:
		if k != key:
			_panels[k].visible = false
	_panels[key].toggle()
	var p: Control = _panels[key]
	if p.visible:
		p.modulate.a = 0.0
		p.create_tween().tween_property(p, "modulate:a", 1.0, 0.12)


func _close_panels() -> void:
	for k: String in _panels:
		_panels[k].visible = false


func any_panel_open() -> bool:
	for k: String in _panels:
		if _panels[k].visible:
			return true
	return false


func bind_map(map: Node) -> void:
	map.city_selected.connect(show_city)
	map.selection_cleared.connect(hide_city)
	map.province_selected.connect(show_province)
	map.city_plan_requested.connect(open_city_view)
	_map = map
	_add_save_buttons()
	_pause_menu = PAUSE_MENU.new()
	_pause_menu.set("hud", self)
	add_child(_pause_menu)
	_alerts = ALERTS.new()
	var alerts: Control = _alerts
	alerts.set("hud", self)
	add_child(alerts)
	move_child(alerts, _backdrop.get_index())
	if BorderManager.active:
		_minimap = MINIMAP.new()
		_minimap.set("map", map)
		add_child(_minimap)
		move_child(_minimap, _backdrop.get_index())
	if GameManager.show_tutorial:
		GameManager.show_tutorial = false
		var tut: PanelContainer = TUTORIAL.new()
		tut.hud = self
		add_child(tut)
		GameManager.set_paused(true)
	GameManager.month_passed.connect(func(y: int, m: int) -> void:
		if m == 0 and y > int(GameManager.START_YEAR) and not GameManager.ended:
			if bool(Settings.get_value("autosave")):
				SaveGame.save(_map, "auto"))   # her ocakta otomatik kayıt
	_panels["diplomacy"].focus_city_requested.connect(func(cid: int) -> void:
		for c: Node in map.cities:
			if c.city_id == cid:
				map._camera.focus_on(c.global_position)
				_panels["diplomacy"].visible = false
				return)


var _map: Node
var _city_view: CityView
var _dock: Control


## Şehir planlama ekranını aç (yabancı şehirler yalnız incelenir).
func open_city_view(cid: int) -> void:
	if not CityPlanner.has_plan(cid):
		return
	if _city_view == null:
		_city_view = CityView.new()
		_city_view.closed.connect(_on_city_view_closed)
		get_parent().add_child(_city_view)
	layer = 10
	_city_view.open(cid)
	_toasts.offset_left = 350.0
	_toasts.offset_right = 750.0
	_toasts.offset_bottom = -190.0
	_toasts.offset_top = -470.0
	_dock.visible = false
	_city_panel.visible = false
	if _minimap:
		_minimap.visible = false
	if _alerts:
		_alerts.visible = false
	for k: String in _panels:
		_panels[k].visible = false
	if _map:
		_map._camera.set_process(false)
		_map._camera.set_process_unhandled_input(false)


func _on_city_view_closed() -> void:
	_dock.visible = true
	if _minimap:
		_minimap.visible = true
	if _alerts:
		_alerts.visible = true
	_toasts.offset_left = 12.0
	_toasts.offset_right = 400.0
	_toasts.offset_bottom = -96.0
	_toasts.offset_top = -380.0
	if _map:
		_map._camera.set_process(true)
		_map._camera.set_process_unhandled_input(true)
	if _shown_city:
		_rebuild_city_panel()
		_open_side_panel()


func is_city_view_open() -> bool:
	return _city_view != null and _city_view.visible


## Üst çubuğun sağ ucu: gece-gündüz, istatistik, bildirim geçmişi (okunmamış rozeti) ve menü.
func _add_save_buttons() -> void:
	var row: Node = _pause_button.get_parent().get_parent()
	var items: Array = [
		["", "🌓", "Gece-gündüz döngüsü [N]", _toggle_day], ["u_stats", "", "İstatistik ve sıralama [I]", func() -> void: _toggle_panel("stats")],
		["u_log", "", "Bildirim geçmişi [L]", func() -> void: _toggle_panel("log")], ["u_settings", "", "Menü: kayıt, ayarlar, kısayollar [Esc]", func() -> void: _pause_menu.open()],
	]
	for it: Array in items:
		var b: Button = Button.new()
		b.tooltip_text = String(it[2])
		b.custom_minimum_size = Vector2(38, 34)
		if String(it[0]) != "" and Art.icon(String(it[0])):
			b.icon = Art.icon(String(it[0]))
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.add_theme_constant_override("icon_max_width", 26)
		else:
			b.text = String(it[1])
		b.pressed.connect(it[3])
		row.add_child(b)
		if String(it[0]) == "u_log":
			_log_btn = b
			_log_badge = Label.new()
			_log_badge.add_theme_font_size_override("font_size", 10)
			_log_badge.add_theme_stylebox_override("normal", UITheme.box(Color("dc2626"), 7, Color(0, 0, 0, 0), 0, 4, 0))
			_log_badge.position = Vector2(22, -4)
			_log_badge.visible = false
			_log_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(_log_badge)


func _toggle_day() -> void:
	if _map and _map.has_method("toggle_day_cycle"):
		_map.toggle_day_cycle()


func _quick_save() -> void:
	var err: String = SaveGame.save(_map, "quick")
	GameManager.notify(err if err != "" else "Oyun kaydedildi (%s)." % GameManager.get_date_string(), "bad" if err != "" else "good")


func _quick_load() -> void:
	var err: String = SaveGame.load_game(get_tree(), "quick")
	if err != "":
		GameManager.notify(err, "bad")


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_SPACE:
			GameManager.set_paused(not GameManager.paused)
		KEY_T:
			_toggle_panel("tech")
		KEY_F:
			_toggle_panel("diplomacy")
		KEY_B:
			_toggle_panel("border")
		KEY_N:
			_toggle_day()
		KEY_I:
			_toggle_panel("stats")
		KEY_H:
			_toggle_panel("air")
		KEY_Y:
			SupplyManager.show_map = not SupplyManager.show_map
			SupplyManager.changed.emit()
		KEY_L:
			_toggle_panel("log")
		KEY_F1:
			if _pause_menu:
				_pause_menu.open("keys")
		KEY_E:
			_toggle_panel("economy")
		KEY_K:
			_toggle_panel("military")
		KEY_F5:
			_quick_save()
		KEY_F9:
			_quick_load()
		KEY_ESCAPE:
			if is_city_view_open():
				return
			if any_panel_open():
				_close_panels()
			elif _map and (_map.selected_city != null or _map.selected_province >= 0):
				_map._clear_selection()
			elif _pause_menu:
				_pause_menu.open()
		_:
			return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_backdrop.visible = any_panel_open()
	if _log_badge:
		var n: int = int(_panels["log"].get("unread"))
		_log_badge.visible = n > 0
		_log_badge.text = str(mini(n, 99))
	_fit_side_panel()
	_dyn_timer += delta
	if _dyn_timer >= 0.3 and _city_panel.visible:
		_dyn_timer = 0.0
		for c: Callable in _dyn:
			c.call()
		UIKit.refresh_tiles(_tiles)


# --- Sağ panel ----------------------------------------------------------------------

## Yan panel içeriği kadar uzar; mini harita ile çakışmaz, fazlası kaydırılır.
func _fit_side_panel() -> void:
	if not _city_panel.visible:
		return
	var vh: float = get_viewport().get_visible_rect().size.y
	var floor_px: float = (_minimap.size.y + 16.0) if (_minimap and _minimap.visible) else 92.0
	var need: float = _content.get_combined_minimum_size().y + 26.0
	var h: float = minf(need, vh - _city_panel.offset_top - floor_px)
	_city_panel.offset_bottom = -(vh - _city_panel.offset_top - h)

func show_city(city: City) -> void:
	if _shown_city != city:
		_city_tab = 0
	_shown_city = city
	_shown_province = -1
	_rebuild_city_panel()
	_open_side_panel()


func show_province(pid: int) -> void:
	_shown_city = null
	_shown_province = pid
	_rebuild_province_panel()
	_open_side_panel()


func _open_side_panel() -> void:
	if not _city_panel.visible:
		_city_panel.visible = true
		_city_panel.modulate.a = 0.0
		if _panel_tween:
			_panel_tween.kill()
		_panel_tween = create_tween()
		_panel_tween.tween_property(_city_panel, "modulate:a", 1.0, 0.2)


func hide_city() -> void:
	_shown_city = null
	_shown_province = -1
	_city_panel.visible = false


func _reset_side() -> void:
	UIKit.clear(_content)
	_tiles.clear()
	_dyn.clear()


## Etiketi periyodik güncelle.
func _live(l: Label, fn: Callable) -> void:
	_dyn.append(func() -> void:
		if is_instance_valid(l):
			l.text = fn.call())
	l.text = fn.call()


func _rebuild_city_panel() -> void:
	_reset_side()
	if _shown_city == null or not EconomyManager.cities.has(_shown_city.city_id):
		return
	var id: int = _shown_city.city_id
	var c: Dictionary = EconomyManager.cities[id]
	var owner_id: int = c["owner"]
	var p: int = GameManager.PLAYER_ID
	var mine: bool = owner_id == p
	var col: Color = DiplomacyManager.factions[owner_id]["color"]
	var ideo_name: String = String(GameManager.get_ideology(DiplomacyManager.get_ideology(owner_id))["name"])
	var chips: HFlowContainer = UIKit.header(_content, c["name"],
		"%s  •  %s" % ["Senin devletin" if mine else DiplomacyManager.get_faction_name(owner_id), ideo_name], col)
	UIKit.chip(chips, EconomyManager.SPECIALTIES[c["specialty"]], Color("a78bfa"), "Şehrin coğrafi uzmanlığı")
	UIKit.chip(chips, "Kıyı / Liman" if NavalManager.is_coastal(id) else "İç kara", Color("38bdf8") if NavalManager.is_coastal(id) else Color("a8a29e"))
	if id == DiplomacyManager.main_city(owner_id):
		UIKit.chip(chips, "Başkent", UIKit.WARN)
	if c["starving"]:
		UIKit.chip(chips, "AÇLIK", UIKit.BAD)
	if c["stability"] < 25.0:
		UIKit.chip(chips, "GREV", UIKit.BAD)
	if not mine:
		var st: String = "SAVAŞ" if DiplomacyManager.is_at_war(p, owner_id) else ("İttifak" if DiplomacyManager.is_allied(p, owner_id) else "Barış")
		UIKit.chip(chips, st, UIKit.BAD if st == "SAVAŞ" else (UIKit.GOOD if st == "İttifak" else Color("94a3b8")))

	# Temel göstergeler
	var g: GridContainer = UIKit.grid(_content, 2)
	_live(UIKit.stat(g, "r_manpower", "NÜFUS", ""), func() -> String:
		return "%s / %s" % [UIKit.fmt(c["pop"] / 1000.0) + "K", UIKit.fmt(EconomyManager.pop_cap(c) / 1000.0) + "K"])
	_live(UIKit.stat(g, "unit_infantry", "SAVUNMA GÜCÜ", "", UIKit.WARN, "Garnizon + kışla + kıyıdaki filo"), func() -> String:
		return str(roundi(MilitaryManager.city_defense(id))))
	if mine:
		_live(UIKit.stat(g, "r_manpower", "İŞGÜCÜ", "", UIKit.RES_COLORS["manpower"], "Asker/gemi için kullanılabilir insan gücü"), func() -> String:
			return "%d / %d" % [int(c["manpower"]), int(EconomyManager.manpower_cap(c))])
		_live(UIKit.stat(g, "b_factory", "BİNA ALANI • VERİM", ""), func() -> String:
			return "%d/%d • %d%%" % [EconomyManager.building_count(c) + c["queue"].size(), EconomyManager.slots(c),
				roundi(EconomyManager.get_city_rates(id).get("efficiency", 1.0) * 100.0)])
	var stab: ProgressBar = UIKit.bar_row(_content, "İstikrar", c["stability"] / 100.0, _stab_color(c["stability"]), "%d%%" % roundi(c["stability"]))
	_dyn.append(func() -> void:
		if is_instance_valid(stab):
			stab.value = c["stability"] / 100.0
			stab.add_theme_stylebox_override("fill", UITheme.box(_stab_color(c["stability"]), 4, Color(0, 0, 0, 0), 0, 2, 2))
			(stab.get_child(0) as Label).text = "%d%%  %s" % [roundi(c["stability"]), "GREV" if c["stability"] < 25.0 else ("Huzursuz" if c["stability"] < 45.0 else "Stabil")])

	if not mine:
		_build_foreign_city(id, c, owner_id)
		return
	# Üretim
	var prod: VBoxContainer = UIKit.card(_content, "Aylık üretim", Color("fbbf24"))
	var pg: GridContainer = UIKit.grid(prod, 3, 5)
	for res: String in ["food", "industry", "gold", "science", "manpower"]:
		var lab: Label = UIKit.res_stat(pg, res, 0.0)
		_live(lab, func() -> String:
			var r: Dictionary = EconomyManager.get_city_rates(id)
			var v: float = r.get(res, 0.0)
			lab.add_theme_color_override("font_color", UIKit.RES_COLORS[res] if v >= 0.0 else UIKit.BAD)
			return "%+.1f" % v)
	# Binalar ve kuyruklar
	var bc: VBoxContainer = UIKit.card(_content, "Binalar", Color("94a3b8"))
	var bf: HFlowContainer = HFlowContainer.new()
	bf.add_theme_constant_override("h_separation", 4)
	bc.add_child(bf)
	for bid: String in c["buildings"]:
		if GameManager.buildings[bid].get("civic", false):
			continue
		UIKit.badge_icon(bf, "b_" + bid, c["buildings"][bid], "%d× %s\n%s" % [c["buildings"][bid], GameManager.buildings[bid]["name"], GameManager.buildings[bid]["description"]])
	if c["buildings"].is_empty():
		UIKit.hint(bc, "Henüz bina yok — aşağıdan inşa et.")
	for q: Dictionary in c["queue"]:
		var total: int = EconomyManager.build_months(owner_id, q["building"])
		UIKit.bar_row(bc, GameManager.buildings[q["building"]]["name"], 1.0 - float(q["remaining"]) / maxf(1.0, total), Color("60a5fa"), "%d ay kaldı" % q["remaining"])
	for q: Dictionary in c["train_queue"]:
		var tot: int = int(q.get("total", MilitaryManager.train_months(owner_id, q["unit"])))
		var qn: String = "🎖 %s" % q["name"] if q.has("name") else String(GameManager.units[q["unit"]]["name"])
		UIKit.bar_row(bc, qn, 1.0 - float(q["remaining"]) / maxf(1.0, tot), Color("f87171"), "eğitim %d ay" % q["remaining"])
	for q: Dictionary in c.get("ship_queue", []):
		UIKit.bar_row(bc, GameManager.ships[q["ship"]]["name"], 1.0 - float(q["remaining"]) / maxf(1.0, q.get("total", 1)), Color("38bdf8"), "tersane %d ay" % q["remaining"])

	if CityPlanner.has_plan(id):
		var pc: VBoxContainer = UIKit.card(_content, "Şehir planı", Color("4ade80"))
		var st: Dictionary = CityPlanner.stats(id)
		if not st.is_empty():
			var sg: GridContainer = UIKit.grid(pc, 3, 4)
			UIKit.stat(sg, "", "KONUT", "%sK" % UIKit.fmt(st["housing"] / 1000.0), UIKit.BAD if c["pop"] > st["housing"] * 0.98 else Color.WHITE)
			UIKit.stat(sg, "", "ELEKTRİK", "%d%%" % roundi(st["power_ok"] * 100.0), UIKit.GOOD if st["power_ok"] >= 1.0 else UIKit.BAD)
			UIKit.stat(sg, "", "MUTLULUK", "%d%%" % roundi(st["happiness"] * 100.0), UIKit.GOOD if st["happiness"] >= 0.45 else UIKit.WARN)
		var own_city: bool = CityPlanner.is_mine(id)
		var pb: Button = UIKit.button(pc, "🏙  Şehri Planla" if own_city else "🔍  Şehri İncele", func() -> String:
			open_city_view(id)
			return "", ("Yollar, bölgeler, hizmet ve altyapı binaları (şehre çift tıkla)" if own_city
				else "Yapay zekâ belediyesinin kurduğu şehri gör (yalnız inceleme, şehre çift tıkla)"))
		pb.custom_minimum_size = Vector2(0, 36)
	# Sekmeler
	var tabs: Array = ["İnşa", "Ordu"]
	if NavalManager.is_coastal(id):
		tabs.append("Donanma")
	UIKit.tab_bar(_content, tabs, _city_tab, func(i: int) -> void:
		_city_tab = i
		_rebuild_city_panel())
	match _city_tab:
		0: _build_tab(id, owner_id)
		1: _army_tab(id, c, owner_id)
		2: _navy_tab(id, owner_id)
	UIKit.refresh_tiles(_tiles)


func _stab_color(st: float) -> Color:
	return UIKit.GOOD if st >= 45.0 else (UIKit.WARN if st >= 25.0 else UIKit.BAD)


func _effects_text(effects: Dictionary) -> String:
	var parts: PackedStringArray = []
	for k: String in effects:
		parts.append("+%s %s" % [str(effects[k]), EconomyManager.RESOURCE_NAMES.get(k, "İşgücü")])
	return ", ".join(parts)


func _build_tab(id: int, owner_id: int) -> void:
	var g: GridContainer = UIKit.grid(_content, 2)
	for bid: String in GameManager.buildings:
		if not TechManager.is_building_unlocked(owner_id, bid):
			continue
		var def: Dictionary = GameManager.buildings[bid]
		if def.get("civic", false):
			continue
		if def.get("requires_coast", false) and not NavalManager.is_coastal(id):
			continue
		var cost: Dictionary = def["cost"]
		UIKit.tile(g, "b_" + bid, def["name"], "%d🏭 %d💰 • %d ay" % [cost["industry"], cost["gold"], EconomyManager.build_months(owner_id, bid)],
			"%s\n%s" % [def["name"], def["description"]],
			func() -> String: return EconomyManager.can_build(id, bid),
			func() -> String: return EconomyManager.start_build(id, bid), _tiles)


func _army_tab(id: int, c: Dictionary, owner_id: int) -> void:
	var gc: VBoxContainer = UIKit.card(_content, "Garnizon", Color("f87171"), "unit_infantry")
	if c["garrison"].is_empty():
		UIKit.hint(gc, "Garnizon boş.")
	for uid: String in c["garrison"]:
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		gc.add_child(h)
		UIKit.icon(h, "unit_" + uid, 30)
		var n: Label = UIKit.label(h, "%d × %s" % [c["garrison"][uid], GameManager.units[uid]["name"]], 14)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIKit.label(h, "%.1f💰/ay" % MilitaryManager.unit_upkeep(owner_id, { uid: c["garrison"][uid] }), 12, UIKit.DIM)
		UIKit.button(h, "Terhis 1", func() -> String: return MilitaryManager.demobilize(id, uid, 1),
			"1 birliği sivil hayata döndür: işgücünün %%70'i geri gelir, bakım düşer.")
		UIKit.button(h, "Tümü", func() -> String: return MilitaryManager.demobilize(id, uid, 9999), "Bu türün tamamını terhis et")
	UIKit.hint(gc, "Sağ tık: garnizonu hedef şehre gönder (Shift = yarısı). Düşman kıyısına çıkarma için filoyu Çıkarma Desteği görevine al.")
	# Lojistik merkezi (ikmal)
	var lv: int = SupplyManager.depot_level(id)
	var dh: HBoxContainer = HBoxContainer.new()
	dh.add_theme_constant_override("separation", 6)
	_content.add_child(dh)
	UIKit.icon(dh, "b_depot", 30)
	var dl: Label = UIKit.label(dh, "Lojistik Merkezi %s" % UIKit.pips(lv, SupplyManager.DEPOT_MAX), 13)
	dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dl.tooltip_text = "Şehir bir ikmal merkezidir; her seviye ikmal gücünü +%40 artırır. İkmal menzili teknolojilerle büyür."
	if int(c.get("depot_build", 0)) > 0:
		UIKit.chip(dh, "🏗 %d ay" % int(c["depot_build"]), UIKit.WARN)
	elif lv < SupplyManager.DEPOT_MAX:
		var dc: Dictionary = SupplyManager.depot_cost(id)
		var db: Button = UIKit.button(dh, "Kur %d🏭 %d💰" % [roundi(dc["industry"]), roundi(dc["gold"])], func() -> String:
			return SupplyManager.build_depot(id), "Lojistik Merkezi seviye %d" % (lv + 1))
		db.disabled = SupplyManager.can_build_depot(id) != ""
	# Tümen şablonları
	UIKit.label(_content, "TÜMEN EĞİT", 12, UIKit.DIM)
	var tg: GridContainer = UIKit.grid(_content, 2)
	var ts: Array = MilitaryManager.templates_of(owner_id)
	for ti: int in ts.size():
		var t: Dictionary = ts[ti]
		var tc: Dictionary = MilitaryManager.template_cost(owner_id, t["units"])
		var bonus: String = MilitaryManager.combined_text(t["units"])
		UIKit.tile(tg, "u_division", String(t["name"]), "%s • %d👤 %d🏭 %d💰 • %d ay" % [MilitaryManager.garrison_text(t["units"]),
				roundi(tc["manpower"]), roundi(tc["industry"]), roundi(tc["gold"]), int(tc["months"])],
			"%s\n%s\nTüm tümen tek seferde eğitilir. Şablonları Ordu panelinin Tümenler sekmesinde düzenle." % [t["name"], ("Birleşik silah: " + bonus) if bonus != "" else "Birleşik silah bonusu yok"],
			func() -> String: return MilitaryManager.can_train_template(id, ti),
			func() -> String: return MilitaryManager.train_template(id, ti), _tiles)
	UIKit.label(_content, "ASKER EĞİT", 12, UIKit.DIM)
	var g: GridContainer = UIKit.grid(_content, 2)
	for uid: String in GameManager.units:
		if not TechManager.is_unit_unlocked(owner_id, uid) or GameManager.units[uid].get("hidden", false):
			continue
		var udef: Dictionary = GameManager.units[uid]
		var uc: Dictionary = MilitaryManager.unit_cost(owner_id, uid)
		UIKit.tile(g, "unit_" + uid, udef["name"], "⚔%d 🛡%d • %d👤 %d🏭 %d💰" % [udef["attack"], udef["defense"], udef["cost"]["manpower"], roundi(uc["industry"]), roundi(uc["gold"])],
			"%s\nSaldırı %d • Savunma %d • Hız %.1f\nBakım: %.2f altın/ay" % [udef["name"], udef["attack"], udef["defense"], udef["speed"], MilitaryManager.unit_upkeep(owner_id, { uid: 1 })],
			func() -> String: return MilitaryManager.can_train(id, uid),
			func() -> String: return MilitaryManager.queue_train(id, uid), _tiles)


func _navy_tab(id: int, owner_id: int) -> void:
	var fc: VBoxContainer = UIKit.card(_content, "Filo", Color("38bdf8"), "ship_frigate")
	UIKit.kv(fc, "Görev", NavalManager.mission_name(owner_id))
	UIKit.kv(fc, "Gemiler", NavalManager.fleet_text(owner_id))
	UIKit.kv(fc, "Güç (saldırı / savunma)", "%d / %d" % [roundi(NavalManager.attack_power(owner_id)), roundi(NavalManager.defense_power(owner_id))])
	UIKit.button(fc, "Donanma komutası [K]", func() -> String:
		_toggle_panel("military")
		_panels["military"].call("show_tab", 1)
		return "")
	UIKit.label(_content, "TERSANE", 12, UIKit.DIM)
	var g: GridContainer = UIKit.grid(_content, 2)
	for sid: String in GameManager.ships:
		var sdef: Dictionary = GameManager.ships[sid]
		var sc: Dictionary = NavalManager.ship_cost(owner_id, sid)
		UIKit.tile(g, "ship_" + sid, sdef["name"], "⚔%d 🛡%d • %d🏭 %d💰 • %d ay" % [sdef["attack"], sdef["defense"], roundi(sc["industry"]), roundi(sc["gold"]), sdef["months"]],
			"%s\n%s\nSaldırı %d • Savunma %d • Denizaltı avı %.1f • Akın %.1f" % [sdef["name"], sdef["description"], sdef["attack"], sdef["defense"], sdef["asw"], sdef["raid"]],
			func() -> String: return NavalManager.can_build_ship(id, sid),
			func() -> String: return NavalManager.queue_ship(id, sid), _tiles)


func _build_foreign_city(id: int, c: Dictionary, owner_id: int) -> void:
	var p: int = GameManager.PLAYER_ID
	var card: VBoxContainer = UIKit.card(_content, "İstihbarat", Color("a78bfa"))
	UIKit.kv(card, "İlişki", "%d" % roundi(DiplomacyManager.get_relation(p, owner_id)),
		UIKit.GOOD if DiplomacyManager.get_relation(p, owner_id) >= 0.0 else UIKit.BAD)
	UIKit.kv(card, "Garnizon", MilitaryManager.garrison_text(c["garrison"]))
	UIKit.kv(card, "Kıyı filosu", NavalManager.fleet_text(owner_id) if NavalManager.is_coastal(id) else "—")
	if NavalManager.is_coastal(id) and NavalManager.can_land(p, id):
		UIKit.chip(card, "Çıkarma yapılabilir", UIKit.GOOD)
	UIKit.hint(_content, "Saldırmak için savaş ilan et, sonra kendi şehrini seçip bu şehre sağ tıkla.")
	UIKit.button(_content, "Diplomasi [F]", func() -> String:
		_toggle_panel("diplomacy")
		return "")


# --- İl paneli ------------------------------------------------------------------------

func _rebuild_province_panel() -> void:
	_reset_side()
	var pid: int = _shown_province
	if pid < 0 or pid >= BorderManager.provinces.size():
		return
	var pr: Dictionary = BorderManager.provinces[pid]
	var p: int = GameManager.PLAYER_ID
	var o: int = BorderManager.owner_of(pid)
	var mine: bool = o == p
	var col: Color = DiplomacyManager.factions[o]["color"]
	var terr: Dictionary = BorderManager.TERRAIN.get(pr["terrain"], BorderManager.TERRAIN["plain"])
	var chips: HFlowContainer = UIKit.header(_content, pr["name"],
		"%s  •  %s şehrine bağlı" % ["Senin ilin" if mine else DiplomacyManager.get_faction_name(o), EconomyManager.cities[pr["city"]]["name"]], col)
	UIKit.chip(chips, terr["name"], Color("86efac"), "Saldıran kara birlikleri ×%.2f" % terr["att"])
	if pr["coast"]:
		UIKit.chip(chips, "Kıyı", Color("38bdf8"))
	var nbs: Array[int] = BorderManager.neighbors_of_province(pid)
	UIKit.chip(chips, "Sınır ili" if not nbs.is_empty() else "İç il", UIKit.WARN if not nbs.is_empty() else Color("94a3b8"))

	var visible_info: bool = mine or BorderManager.intel(p, o) >= 2
	var g: GridContainer = UIKit.grid(_content, 3)
	UIKit.stat(g, "f_radar", "KAPSAMA", str(BorderManager.coverage(pid)) if visible_info else "?", Color("7dd3fc"), "İstihbarat kapsaması: 0 ise baskına açık")
	UIKit.stat(g, "f_bunker", "TAHKİMAT", str(BorderManager.fort_score(pid)) if visible_info else "?", UIKit.WARN)
	UIKit.stat(g, "", "ARAZİ", "×%.2f" % terr["att"], Color("86efac"), "Saldıranın kara gücü çarpanı")
	if not nbs.is_empty():
		var nc: VBoxContainer = UIKit.card(_content, "Komşu devletler", Color("f87171"))
		var nf: HFlowContainer = HFlowContainer.new()
		nf.add_theme_constant_override("h_separation", 5)
		nc.add_child(nf)
		for gg: int in nbs:
			var war: bool = DiplomacyManager.is_at_war(o, gg)
			UIKit.chip(nf, DiplomacyManager.get_faction_name(gg) + ("  SAVAŞ" if war else ""), UIKit.BAD if war else DiplomacyManager.factions[gg]["color"])
	if not visible_info:
		UIKit.hint(_content, "Tahkimatlar bilinmiyor — bu sınıra karakol veya radar kurarak istihbarat topla.")
		return
	if BorderManager.builds.has(pid):
		var b: Dictionary = BorderManager.builds[pid]
		var tot: int = int(BorderManager.FORTS[b["type"]]["months"])
		UIKit.bar_row(_content, BorderManager.FORTS[b["type"]]["name"], 1.0 - float(b["remaining"]) / maxf(1.0, tot), Color("60a5fa"), "%d ay kaldı" % b["remaining"])
	UIKit.label(_content, "TAHKİMATLAR" if mine else "GÖZLENEN TAHKİMATLAR", 12, UIKit.DIM)
	var fg: GridContainer = UIKit.grid(_content, 2)
	for t: String in BorderManager.FORT_ORDER:
		var d: Dictionary = BorderManager.FORTS[t]
		var lvl: int = BorderManager.level(pid, t)
		var cst: Dictionary = BorderManager.fort_cost(t, lvl)
		var title: String = "%s %s" % [d["name"], UIKit.pips(lvl, d["max"])]
		if mine:
			UIKit.tile(fg, "f_" + t, title, "%d🏭 %d💰 • %d ay" % [roundi(cst["industry"]), roundi(cst["gold"]), d["months"]], "%s\n%s" % [d["name"], d["desc"]],
				func() -> String: return BorderManager.can_fortify(p, pid, t),
				func() -> String: return BorderManager.fortify(p, pid, t), _tiles)
		elif lvl > 0:
			UIKit.stat(fg, "f_" + t, d["name"].to_upper(), UIKit.pips(lvl, d["max"]), UIKit.WARN)
	if mine:
		UIKit.hint(_content, "Sınır orduları, duruş ve toplu tahkimat: Sınırlar [B]")
	UIKit.refresh_tiles(_tiles)


# --- Üst bar ------------------------------------------------------------------------

func _refresh_date() -> void:
	_date_label.text = GameManager.get_date_string()
	if _map and _map.has_method("season_name"):
		var sn: String = _map.season_name()
		_date_label.text = "%s %s" % [{ "Kış": "❄", "İlkbahar": "🌱", "Yaz": "☀", "Sonbahar": "🍂" }[sn], _date_label.text]
		_date_label.tooltip_text = sn
	_era_label.text = TechManager.get_era_name()


func _refresh_speed_buttons() -> void:
	_pause_button.set_pressed_no_signal(GameManager.paused)
	for s: int in _speed_buttons:
		(_speed_buttons[s] as Button).set_pressed_no_signal(not GameManager.paused and GameManager.speed == s)


func _refresh_resources() -> void:
	var p: int = GameManager.PLAYER_ID
	var totals: Dictionary = EconomyManager.get_player_totals()
	var rates: Dictionary = EconomyManager.get_player_rates()
	for res: String in EconomyManager.RESOURCES:
		var l: Label = _res_labels[res]
		l.text = "%s (%+.1f)" % [UIKit.fmt(totals[res]), rates[res]]
		l.add_theme_color_override("font_color", UIKit.RES_COLORS[res] if totals[res] >= 0.0 else UIKit.BAD)
		l.tooltip_text = "%s: stok ve aylık net değişim" % EconomyManager.RESOURCE_NAMES[res]
	if res_tip_ready():
		_res_labels["gold"].tooltip_text = "Altın: stok ve aylık net\nGelir %.1f • Gider %.1f (ordu, donanma, sınır, faiz)" % [
			FinanceManager.gross_income(p), FinanceManager.total_expense(p)]
	var mp: float = 0.0
	for cid: int in EconomyManager.cities_of(p):
		mp += EconomyManager.cities[cid]["manpower"]
	_manpower_label.text = UIKit.fmt(mp)
	_manpower_label.tooltip_text = "İşgücü (asker/gemi için)\nSeferberlik: %s" % MilitaryManager.MOBILIZATION[MilitaryManager.mob_level(p)]["name"]


func res_tip_ready() -> bool:
	return not EconomyManager.cities.is_empty()


# --- Bildirimler -----------------------------------------------------------------------

func _toast(text: String, level: String) -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tc: Color = LEVEL_COLORS.get(level, Color.WHITE)
	var tstyle: StyleBoxFlat = UITheme.box(Color(0.06, 0.08, 0.11, 0.92), 8, Color(tc.r, tc.g, tc.b, 0.6), 1, 12, 6)
	tstyle.border_width_left = 4
	panel.add_theme_stylebox_override("panel", tstyle)
	var l: Label = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(370, 0)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", LEVEL_COLORS.get(level, Color.WHITE))
	panel.add_child(l)
	_toasts.add_child(panel)
	while _toasts.get_child_count() > MAX_TOASTS:
		var old: Node = _toasts.get_child(0)
		_toasts.remove_child(old)
		old.queue_free()
	var tw: Tween = create_tween()
	tw.tween_interval(6.0)
	tw.tween_property(panel, "modulate:a", 0.0, 1.0)
	tw.tween_callback(panel.queue_free)
