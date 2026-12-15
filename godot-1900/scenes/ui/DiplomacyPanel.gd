extends PanelContainer
## Diplomasi paneli: zafer durumu, ilişkiler, savaş/barış, ittifak, ticaret ve casusluk.

signal focus_city_requested(city_id: int)

var _content: VBoxContainer
var _victory: Label
var _signature: String = ""
var _timer: float = 0.0


func _ready() -> void:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.12, 0.16, 0.97)
	style.set_corner_radius_all(6)
	add_theme_stylebox_override("panel", style)
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	add_child(margin)
	var vbox: VBoxContainer = VBoxContainer.new()
	margin.add_child(vbox)
	var header: HBoxContainer = HBoxContainer.new()
	vbox.add_child(header)
	var title: Label = Label.new()
	title.text = "Diplomasi"
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close: Button = Button.new()
	close.text = "✕"
	close.pressed.connect(func() -> void: visible = false)
	header.add_child(close)
	_victory = Label.new()
	_victory.add_theme_color_override("font_color", Color("fbbf24"))
	vbox.add_child(_victory)
	vbox.add_child(HSeparator.new())
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 8)
	scroll.add_child(_content)


func toggle() -> void:
	visible = not visible
	if visible:
		_signature = ""
		_refresh()


func _process(delta: float) -> void:
	if not visible:
		return
	_timer += delta
	if _timer > 0.4:
		_timer = 0.0
		_refresh()


func _refresh() -> void:
	var p: int = GameManager.PLAYER_ID
	var prog: Dictionary = VictoryManager.progress(p)
	_victory.text = "Zafer yolları — Askeri: %s • Ekonomik: %s\nBilimsel: %s • Diplomatik: %s" % [
		prog["military"], prog["economic"], prog["scientific"], prog["diplomatic"]]
	var sig: String = ""
	for f: int in DiplomacyManager.alive_factions():
		sig += "%d:%d%d%d%d|" % [f, roundi(DiplomacyManager.get_relation(p, f) / 5.0),
			int(DiplomacyManager.is_at_war(p, f)), int(DiplomacyManager.is_allied(p, f)), int(DiplomacyManager.has_route(p, f))]
	sig += str(EconomyManager.cities_of(p).size()) + str(int(EconomyManager.faction_totals(p)["gold"] / 25.0))
	sig += str(TechManager.has(p, "espionage")) + str(TechManager.has(p, "railways"))
	if sig == _signature:
		return
	_signature = sig
	for child: Node in _content.get_children():
		child.queue_free()
	for f: int in DiplomacyManager.alive_factions():
		if f != p:
			_content.add_child(_make_row(f))


func _make_row(f: int) -> Control:
	var p: int = GameManager.PLAYER_ID
	var box: VBoxContainer = VBoxContainer.new()
	var info: Label = Label.new()
	var status: String = "Barış"
	if DiplomacyManager.is_at_war(p, f):
		status = "SAVAŞ"
	elif DiplomacyManager.is_allied(p, f):
		status = "İttifak"
	var tags: String = " • 📦 Ticaret" if DiplomacyManager.has_route(p, f) else ""
	var ideo_name: String = String(GameManager.get_ideology(DiplomacyManager.get_ideology(f))["name"])
	info.text = "%s  [%s]  %s%s\nİlişki: %d • Güç: %d • Şehir: %d" % [
		DiplomacyManager.get_faction_name(f), ideo_name, status, tags,
		roundi(DiplomacyManager.get_relation(p, f)), roundi(MilitaryManager.faction_power(f)),
		EconomyManager.cities_of(f).size()]
	info.add_theme_color_override("font_color", DiplomacyManager.factions[f]["color"].lightened(0.35))
	box.add_child(info)
	var actions: HBoxContainer = HBoxContainer.new()
	actions.add_theme_constant_override("separation", 4)
	box.add_child(actions)
	if DiplomacyManager.is_at_war(p, f):
		actions.add_child(_btn("Barış öner", func() -> Dictionary: return DiplomacyManager.make_peace(p, f)))
	else:
		actions.add_child(_btn("Savaş ilan et", func() -> Dictionary:
			var err: String = DiplomacyManager.declare_war(p, f)
			return { "ok": err == "", "msg": err if err != "" else "Savaş ilan edildi." }))
		if DiplomacyManager.is_allied(p, f):
			actions.add_child(_btn("İttifakı boz", func() -> Dictionary:
				DiplomacyManager.break_alliance(p, f)
				return { "ok": true, "msg": "İttifak bozuldu." }))
		else:
			actions.add_child(_btn("İttifak öner", func() -> Dictionary: return DiplomacyManager.propose_alliance(p, f)))
		actions.add_child(_btn("Ticaret (%d💰)" % int(DiplomacyManager.ROUTE_COST), func() -> Dictionary: return DiplomacyManager.propose_trade(p, f)))
	if TechManager.has(p, "espionage"):
		for op: String in DiplomacyManager.SPY_COSTS:
			actions.add_child(_btn("🕵 %s (%d)" % [DiplomacyManager.SPY_NAMES[op], int(DiplomacyManager.SPY_COSTS[op])],
				func() -> Dictionary: return DiplomacyManager.spy_op(p, f, op)))
	box.add_child(HSeparator.new())
	return box


func _btn(text: String, action: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.pressed.connect(func() -> void:
		var res: Dictionary = action.call()
		GameManager.notify(String(res["msg"]), "good" if res["ok"] else "bad")
		_signature = ""
		_refresh())
	return b
