class_name MainHUD
extends CanvasLayer
## Üst bar, şehir paneli (inşaat/eğitim), bildirimler ve alt pencereler.

const TECH_PANEL: PackedScene = preload("res://scenes/ui/TechPanel.tscn")
const DIPLOMACY_PANEL: PackedScene = preload("res://scenes/ui/DiplomacyPanel.tscn")
const BORDER_PANEL: GDScript = preload("res://scenes/ui/BorderPanel.gd")
const EVENT_POPUP: PackedScene = preload("res://scenes/ui/EventPopup.tscn")
const END_SCREEN: PackedScene = preload("res://scenes/ui/EndScreen.tscn")
const LEVEL_COLORS: Dictionary = {
	"info": Color("e5e7eb"), "good": Color("86efac"), "bad": Color("fca5a5"),
	"war": Color("f87171"), "event": Color("fcd34d"),
}
const MAX_TOASTS: int = 7

@onready var _res_labels: Dictionary = {
	"food": %FoodLabel, "industry": %IndustryLabel, "gold": %GoldLabel, "science": %ScienceLabel,
}
@onready var _era_label: Label = %EraLabel
@onready var _date_label: Label = %DateLabel
@onready var _tax_option: OptionButton = %TaxOption
@onready var _pause_button: Button = %PauseButton
@onready var _speed_buttons: Dictionary = { 1: %Speed1Button, 2: %Speed2Button, 4: %Speed4Button }
@onready var _tech_button: Button = %TechButton
@onready var _diplomacy_button: Button = %DiplomacyButton
@onready var _city_panel: PanelContainer = %CityPanel
@onready var _content: VBoxContainer = %CityContent
@onready var _toasts: VBoxContainer = %Toasts

var _tech_panel: PanelContainer
var _diplomacy_panel: PanelContainer
var _border_panel: PanelContainer
var _shown_province: int = -1
var _event_popup: PanelContainer
var _end_screen: Control

var _shown_city: City = null
var _panel_tween: Tween
var _dyn_label: Label
var _stability_bar: ProgressBar
var _action_buttons: Array[Dictionary] = []   # { "btn": Button, "check": Callable, "label": String }


func _ready() -> void:
	_tech_panel = TECH_PANEL.instantiate()
	_diplomacy_panel = DIPLOMACY_PANEL.instantiate()
	_border_panel = BORDER_PANEL.new()
	_event_popup = EVENT_POPUP.instantiate()
	_end_screen = END_SCREEN.instantiate()
	for n: Node in [_tech_panel, _diplomacy_panel, _border_panel, _event_popup, _end_screen]:
		add_child(n)

	_style_hud()
	for level: Dictionary in EconomyManager.TAX_LEVELS:
		_tax_option.add_item(level["name"])
	_tax_option.select(1)
	_tax_option.item_selected.connect(func(i: int) -> void: EconomyManager.set_tax_level(GameManager.PLAYER_ID, i))

	_pause_button.pressed.connect(func() -> void: GameManager.set_paused(not GameManager.paused))
	for s: int in _speed_buttons:
		(_speed_buttons[s] as Button).pressed.connect(func() -> void: GameManager.set_speed(s))
	_tech_button.pressed.connect((_tech_panel as Object).call.bind("toggle"))
	_diplomacy_button.pressed.connect((_diplomacy_panel as Object).call.bind("toggle"))
	var border_button: Button = Button.new()
	border_button.text = "Sınırlar"
	border_button.tooltip_text = "Sınır güvenliği [B]"
	border_button.pressed.connect((_border_panel as Object).call.bind("toggle"))
	_diplomacy_button.get_parent().add_child(border_button)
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


const RES_COLORS: Dictionary = {
	"food": Color("a3e635"), "industry": Color("fb923c"), "gold": Color("fde047"), "science": Color("7dd3fc"),
}


func _style_hud() -> void:
	var top: StyleBoxFlat = UITheme.box(Color(0.06, 0.08, 0.11, 0.95), 0, UITheme.BORDER, 0, 0, 0)
	top.border_width_bottom = 2
	$TopBar.add_theme_stylebox_override("panel", top)
	var side: StyleBoxFlat = UITheme.box(Color(0.06, 0.08, 0.11, 0.95), 0, UITheme.BORDER, 0, 0, 0)
	side.border_width_left = 2
	_city_panel.add_theme_stylebox_override("panel", side)
	for res: String in _res_labels:
		var lbl: Label = _res_labels[res]
		lbl.add_theme_color_override("font_color", RES_COLORS[res])
		lbl.add_theme_font_size_override("font_size", 17)
		var tex: Texture2D = Art.icon("r_" + res)
		if tex:
			var icon_rect: TextureRect = TextureRect.new()
			icon_rect.texture = tex
			icon_rect.custom_minimum_size = Vector2(26, 26)
			icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			lbl.get_parent().add_child(icon_rect)
			lbl.get_parent().move_child(icon_rect, lbl.get_index())
	_date_label.add_theme_color_override("font_color", UITheme.GOLD)
	_date_label.add_theme_font_size_override("font_size", 20)
	_era_label.add_theme_color_override("font_color", UITheme.TEXT_DIM)


func bind_map(map: Node) -> void:
	map.city_selected.connect(show_city)
	map.selection_cleared.connect(hide_city)
	map.province_selected.connect(show_province)


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_SPACE:
			GameManager.set_paused(not GameManager.paused)
		KEY_T:
			_tech_panel.toggle()
		KEY_F:
			_diplomacy_panel.toggle()
		KEY_B:
			_border_panel.toggle()
		KEY_ESCAPE:
			_tech_panel.visible = false
			_diplomacy_panel.visible = false
			_border_panel.visible = false
		_:
			return
	get_viewport().set_input_as_handled()


# --- Şehir paneli -------------------------------------------------------------------

func show_city(city: City) -> void:
	_shown_city = city
	_shown_province = -1
	_rebuild_city_panel()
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


func _label(text: String, size: int = 0, color: Color = Color.WHITE) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if size > 0:
		l.add_theme_font_size_override("font_size", size)
	if color != Color.WHITE:
		l.add_theme_color_override("font_color", color)
	_content.add_child(l)
	return l


func _action_button(label: String, tooltip: String, check: Callable, action: Callable, icon_name: String = "") -> void:
	var b: Button = Button.new()
	b.text = label
	var tex: Texture2D = Art.icon(icon_name) if icon_name != "" else null
	if tex:
		b.icon = tex
		b.expand_icon = true
		b.custom_minimum_size.y = 46
		b.add_theme_constant_override("icon_max_width", 44)
	b.tooltip_text = tooltip
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(func() -> void:
		var err: String = action.call()
		if err != "":
			GameManager.notify(err, "bad"))
	_content.add_child(b)
	_action_buttons.append({ "btn": b, "check": check, "label": label })


func _rebuild_city_panel() -> void:
	for child: Node in _content.get_children():
		child.queue_free()
	_action_buttons.clear()
	_dyn_label = null
	_stability_bar = null
	if _shown_city == null or not EconomyManager.cities.has(_shown_city.city_id):
		return
	var id: int = _shown_city.city_id
	var c: Dictionary = EconomyManager.cities[id]
	var owner_id: int = c["owner"]
	var mine: bool = owner_id == GameManager.PLAYER_ID
	var ideo_name: String = String(GameManager.get_ideology(DiplomacyManager.get_ideology(owner_id))["name"])
	var faction_color: Color = DiplomacyManager.factions[owner_id]["color"]

	_label(c["name"], 26, faction_color.lightened(0.3))
	_label("%s  •  %s" % ["Oyuncu" if mine else DiplomacyManager.get_faction_name(owner_id), ideo_name])
	_label("Uzmanlık: %s" % EconomyManager.SPECIALTIES[c["specialty"]], 0, Color("94a3b8"))
	_dyn_label = _label("")
	_stability_bar = ProgressBar.new()
	_stability_bar.max_value = 100.0
	_stability_bar.custom_minimum_size = Vector2(0, 18)
	_content.add_child(_stability_bar)
	_content.add_child(HSeparator.new())

	if not mine:
		_build_foreign_section(id, c, owner_id)
	else:
		_build_own_section(id, c, owner_id)
	_update_city_dynamic()


func _build_foreign_section(id: int, c: Dictionary, owner_id: int) -> void:
	var p: int = GameManager.PLAYER_ID
	var status: String = "Barış"
	if DiplomacyManager.is_at_war(p, owner_id):
		status = "SAVAŞ"
	elif DiplomacyManager.is_allied(p, owner_id):
		status = "İttifak"
	_label("Durum: %s  •  İlişki: %d" % [status, roundi(DiplomacyManager.get_relation(p, owner_id))])
	_label("Garnizon: %s" % MilitaryManager.garrison_text(c["garrison"]))
	_label("Tahmini savunma gücü: %d" % roundi(MilitaryManager.city_defense(id)))
	_label("Bu şehre saldırmak için önce savaş ilan et; kendi şehrini seçip sağ tıkla.", 0, Color("94a3b8"))
	var b: Button = Button.new()
	b.text = "Diplomasi paneli [F]"
	b.pressed.connect((_diplomacy_panel as Object).call.bind("toggle"))
	_content.add_child(b)


func _build_own_section(id: int, c: Dictionary, owner_id: int) -> void:
	_label("İnşaat", 18, Color("fbbf24"))
	for bid: String in GameManager.buildings:
		if not TechManager.is_building_unlocked(owner_id, bid):
			continue
		var def: Dictionary = GameManager.buildings[bid]
		var cost: Dictionary = def["cost"]
		_action_button(
			"%s  (%d🏭 %d💰, %d ay)" % [def["name"], cost["industry"], cost["gold"], EconomyManager.build_months(owner_id, bid)],
			def["description"],
			func() -> String: return EconomyManager.can_build(id, bid),
			func() -> String: return EconomyManager.start_build(id, bid), "b_" + bid)
	_label("Asker Eğitimi", 18, Color("fbbf24"))
	for uid: String in GameManager.units:
		if not TechManager.is_unit_unlocked(owner_id, uid):
			continue
		var udef: Dictionary = GameManager.units[uid]
		var uc: Dictionary = MilitaryManager.unit_cost(owner_id, uid)
		_action_button(
			"%s  (%d👤 %d🏭 %d💰)" % [udef["name"], udef["cost"]["manpower"], roundi(uc["industry"]), roundi(uc["gold"])],
			"Saldırı %d • Savunma %d • Hız %.1f" % [udef["attack"], udef["defense"], udef["speed"]],
			func() -> String: return MilitaryManager.can_train(id, uid),
			func() -> String: return MilitaryManager.queue_train(id, uid), "unit_" + uid)
	_label("Sağ tık: garnizonu hedef şehre gönder (Shift = yarısı).\nHedef düşmansa ordu saldırır.", 0, Color("94a3b8"))


func _update_city_dynamic() -> void:
	if _shown_city == null or _dyn_label == null or not EconomyManager.cities.has(_shown_city.city_id):
		return
	var id: int = _shown_city.city_id
	var c: Dictionary = EconomyManager.cities[id]
	var r: Dictionary = EconomyManager.get_city_rates(id)
	var lines: Array[String] = []
	lines.append("Nüfus: %s / %s" % [_fmt(int(c["pop"])), _fmt(int(EconomyManager.pop_cap(c)))])
	lines.append("Bina alanı: %d / %d  •  Verimlilik: %d%%" % [
		EconomyManager.building_count(c) + c["queue"].size(), EconomyManager.slots(c), roundi(r.get("efficiency", 1.0) * 100.0)])
	var st: float = c["stability"]
	var st_text: String = "GREV" if st < 25.0 else ("Huzursuz" if st < 45.0 else "Stabil")
	lines.append("İstikrar: %d%% (%s)%s" % [roundi(st), st_text, "  ⚠ AÇLIK" if c["starving"] else ""])
	if c["owner"] == GameManager.PLAYER_ID:
		lines.append("")
		lines.append("Üretim / ay:")
		lines.append("🌾 Gıda %+.1f (üretim %.1f, tüketim %.1f)" % [r["food"], r["food_gross"], r["consumption"]])
		lines.append("🏭 Sanayi %+.1f   💰 Altın %+.1f   🔬 Bilim %+.1f" % [r["industry"], r["gold"], r["science"]])
		lines.append("👤 İşgücü: %d (+%.1f/ay)" % [int(c["manpower"]), r["manpower"]])
		var b_parts: PackedStringArray = []
		for bid: String in c["buildings"]:
			b_parts.append("%d× %s" % [c["buildings"][bid], GameManager.buildings[bid]["name"]])
		lines.append("")
		lines.append("Binalar: %s" % (", ".join(b_parts) if not b_parts.is_empty() else "yok"))
		for q: Dictionary in c["queue"]:
			lines.append("🔨 %s — %d ay" % [GameManager.buildings[q["building"]]["name"], q["remaining"]])
		lines.append("Garnizon: %s" % MilitaryManager.garrison_text(c["garrison"]))
		for q: Dictionary in c["train_queue"]:
			lines.append("⚔ %s eğitiliyor — %d ay" % [GameManager.units[q["unit"]]["name"], q["remaining"]])
	_dyn_label.text = "\n".join(lines)
	_stability_bar.value = st
	var bar_col: Color = Color("4ade80") if st >= 45.0 else (Color("fbbf24") if st >= 25.0 else Color("ef4444"))
	_stability_bar.add_theme_stylebox_override("fill", UITheme.box(bar_col, 5, Color(0, 0, 0, 0), 0, 4, 4))
	for entry: Dictionary in _action_buttons:
		var reason: String = entry["check"].call()
		var btn: Button = entry["btn"]
		btn.disabled = reason != ""
		btn.text = entry["label"] + (("   — " + reason) if reason != "" else "")


# --- İl paneli ------------------------------------------------------------------------

func show_province(pid: int) -> void:
	_shown_city = null
	_shown_province = pid
	_rebuild_province_panel()
	_open_side_panel()


func _rebuild_province_panel() -> void:
	for child: Node in _content.get_children():
		child.queue_free()
	_action_buttons.clear()
	_dyn_label = null
	_stability_bar = null
	var pid: int = _shown_province
	if pid < 0 or pid >= BorderManager.provinces.size():
		return
	var pr: Dictionary = BorderManager.provinces[pid]
	var p: int = GameManager.PLAYER_ID
	var o: int = BorderManager.owner_of(pid)
	var mine: bool = o == p
	var col: Color = DiplomacyManager.factions[o]["color"]
	_label(pr["name"], 22, col.lightened(0.3))
	_label("%s  •  Bağlı şehir: %s" % ["Senin ilin" if mine else DiplomacyManager.get_faction_name(o),
		EconomyManager.cities[pr["city"]]["name"]])
	var terr: Dictionary = BorderManager.TERRAIN.get(pr["terrain"], BorderManager.TERRAIN["plain"])
	_label("Arazi: %s (saldıran kara gücü ×%.2f)%s" % [terr["name"], terr["att"], "  •  Kıyı" if pr["coast"] else ""], 0, Color("94a3b8"))
	var nbs: Array[int] = BorderManager.neighbors_of_province(pid)
	var nb_names: PackedStringArray = []
	for g: int in nbs:
		nb_names.append(DiplomacyManager.get_faction_name(g) + (" (SAVAŞ)" if DiplomacyManager.is_at_war(o, g) else ""))
	_label("Sınır komşuları: %s" % (", ".join(nb_names) if not nb_names.is_empty() else "yok (iç il)"))
	var visible_info: bool = mine or BorderManager.intel(p, o) >= 2
	if not visible_info:
		_label("Tahkimat: bilinmiyor — bu sınıra karakol/radar kurarak istihbarat topla.", 0, Color("fca5a5"))
		return
	_label("İstihbarat kapsaması: %d  •  Tahkimat: %s" % [BorderManager.coverage(pid), BorderManager.fort_summary(pid)])
	if BorderManager.builds.has(pid):
		var b: Dictionary = BorderManager.builds[pid]
		_label("🔨 %s — %d ay" % [BorderManager.FORTS[b["type"]]["name"], b["remaining"]], 0, Color("fbbf24"))
	if not mine:
		return
	_content.add_child(HSeparator.new())
	_label("Tahkimat Kur", 18, Color("fbbf24"))
	for t: String in BorderManager.FORT_ORDER:
		var d: Dictionary = BorderManager.FORTS[t]
		var lvl: int = BorderManager.level(pid, t)
		var c: Dictionary = BorderManager.fort_cost(t, lvl)
		_action_button("%s %d/%d  (%d🏭 %d💰, %d ay)" % [d["name"], lvl, d["max"], roundi(c["industry"]), roundi(c["gold"]), d["months"]],
			d["desc"],
			func() -> String: return BorderManager.can_fortify(p, pid, t),
			func() -> String: return BorderManager.fortify(p, pid, t))
	_label("Sınır orduları ve duruş için: Sınırlar [B]", 0, Color("94a3b8"))
	for entry: Dictionary in _action_buttons:
		var reason: String = entry["check"].call()
		(entry["btn"] as Button).disabled = reason != ""
		(entry["btn"] as Button).text = entry["label"] + (("   — " + reason) if reason != "" else "")


# --- Üst bar ------------------------------------------------------------------------

func _refresh_date() -> void:
	_date_label.text = GameManager.get_date_string()
	_era_label.text = TechManager.get_era_name()


func _refresh_speed_buttons() -> void:
	_pause_button.set_pressed_no_signal(GameManager.paused)
	for s: int in _speed_buttons:
		(_speed_buttons[s] as Button).set_pressed_no_signal(not GameManager.paused and GameManager.speed == s)


func _refresh_resources() -> void:
	var totals: Dictionary = EconomyManager.get_player_totals()
	var rates: Dictionary = EconomyManager.get_player_rates()
	for res: String in EconomyManager.RESOURCES:
		var l: Label = _res_labels[res]
		var prefix: String = "" if Art.icon("r_" + res) else EconomyManager.RESOURCE_ICONS[res] + " "
		l.text = "%s%s (%+.1f)" % [prefix, _fmt(int(totals[res])), rates[res]]
		l.tooltip_text = "%s: stok ve aylık net değişim" % EconomyManager.RESOURCE_NAMES[res]
	_update_city_dynamic()
	if _shown_province >= 0:
		for entry: Dictionary in _action_buttons:
			var reason: String = entry["check"].call()
			(entry["btn"] as Button).disabled = reason != ""
			(entry["btn"] as Button).text = entry["label"] + (("   — " + reason) if reason != "" else "")


# --- Bildirimler -----------------------------------------------------------------------

func _toast(text: String, level: String) -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tc: Color = LEVEL_COLORS.get(level, Color.WHITE)
	var tstyle: StyleBoxFlat = UITheme.box(Color(0.06, 0.08, 0.11, 0.9), 8, Color(tc.r, tc.g, tc.b, 0.6), 1, 12, 6)
	tstyle.border_width_left = 4
	panel.add_theme_stylebox_override("panel", tstyle)
	var l: Label = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(380, 0)
	l.add_theme_color_override("font_color", LEVEL_COLORS.get(level, Color.WHITE))
	panel.add_child(l)
	_toasts.add_child(panel)
	while _toasts.get_child_count() > MAX_TOASTS:
		_toasts.get_child(0).queue_free()
		_toasts.remove_child(_toasts.get_child(0))
	var tw: Tween = create_tween()
	tw.tween_interval(6.0)
	tw.tween_property(panel, "modulate:a", 0.0, 1.0)
	tw.tween_callback(panel.queue_free)


func _fmt(value: int) -> String:
	var s: String = str(absi(value))
	var out: String = ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if value < 0 else "") + s + out
