extends PanelContainer
## Sınır Güvenliği paneli [B]: her komşu için cephe — gerginlik, istihbarat, tehdit, sınır ordusu,
## mevzilenme, duruş, takviye/geri çekme ve toplu tahkimat.

var _content: VBoxContainer
var _summary: Label
var _signature: String = ""
var _timer: float = 0.0


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -560.0
	offset_right = 360.0
	offset_top = -300.0
	offset_bottom = 300.0
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	add_child(margin)
	var vbox: VBoxContainer = VBoxContainer.new()
	margin.add_child(vbox)
	var header: HBoxContainer = HBoxContainer.new()
	vbox.add_child(header)
	var title: Label = Label.new()
	title.text = "Sınır Güvenliği"
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close: Button = Button.new()
	close.text = "✕"
	close.pressed.connect(func() -> void: visible = false)
	header.add_child(close)
	_summary = Label.new()
	_summary.add_theme_color_override("font_color", Color("fbbf24"))
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_summary)
	vbox.add_child(HSeparator.new())
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 6)
	scroll.add_child(_content)
	BorderManager.changed.connect(func() -> void:
		if visible:
			_refresh())


func toggle() -> void:
	visible = not visible
	if visible:
		_signature = ""
		_refresh()


func _process(delta: float) -> void:
	if not visible:
		return
	_timer += delta
	if _timer > 0.5:
		_timer = 0.0
		_refresh()


func _refresh() -> void:
	var p: int = GameManager.PLAYER_ID
	if not BorderManager.active:
		_summary.text = "Bu haritada il verisi yok."
		return
	var gold: float = EconomyManager.faction_totals(p)["gold"]
	_summary.text = "Sınır birlikleri: %d  •  Aylık bakım: %.1f altın  •  Sınır gücü: %d\nİpucu: Haritada bir ile tıklayarak tek tek tahkimat kurabilirsin. Kapsama olmayan sınırdan gelen baskın savunmayı %%25 düşürür." % [
		BorderManager.front_units_total(p), BorderManager.upkeep(p), roundi(BorderManager.front_power(p))]
	var sig: String = str(roundi(gold / 20.0))
	for g: int in BorderManager.neighbors_of(p):
		sig += "|%d:%d:%d" % [g, roundi(BorderManager.get_tension(p, g)), BorderManager.intel(p, g)]
		if BorderManager.has_front(p, g):
			var fr: Dictionary = BorderManager.front(p, g)
			sig += ":%s:%d:%d" % [str(fr["units"]), fr["stance"], roundi(float(fr["entrench"]) * 100.0)]
		sig += str(DiplomacyManager.is_at_war(p, g)) + str(roundi(BorderManager.threat(p, g) / 10.0))
	for pid: int in BorderManager.builds:
		sig += "b%d" % pid
	if sig == _signature:
		return
	_signature = sig
	for child: Node in _content.get_children():
		child.queue_free()
	var nbs: Array[int] = BorderManager.neighbors_of(p)
	if nbs.is_empty():
		var l: Label = Label.new()
		l.text = "Kara sınırın yok."
		_content.add_child(l)
	for g: int in nbs:
		_content.add_child(_make_row(p, g))


func _make_row(p: int, g: int) -> Control:
	var box: VBoxContainer = VBoxContainer.new()
	var war: bool = DiplomacyManager.is_at_war(p, g)
	var ps: Array[int] = BorderManager.border_provinces(p, g)
	var head: Label = Label.new()
	var tens: float = BorderManager.get_tension(p, g)
	head.text = "%s  —  %s  •  %d sınır ili  •  Gerginlik %d%%" % [
		DiplomacyManager.get_faction_name(g), "SAVAŞ" if war else ("İttifak" if DiplomacyManager.is_allied(p, g) else "Barış"),
		ps.size(), roundi(tens)]
	head.add_theme_color_override("font_color", (DiplomacyManager.factions[g]["color"] as Color).lightened(0.35))
	head.add_theme_font_size_override("font_size", 17)
	box.add_child(head)
	var bar: ProgressBar = ProgressBar.new()
	bar.max_value = 100.0
	bar.value = tens
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 8)
	var bc: Color = Color("4ade80") if tens < 35.0 else (Color("fbbf24") if tens < 70.0 else Color("ef4444"))
	bar.add_theme_stylebox_override("fill", UITheme.box(bc, 3, Color(0, 0, 0, 0), 0, 2, 2))
	box.add_child(bar)

	var intel: int = BorderManager.intel(p, g)
	var info: Label = Label.new()
	var fr: Dictionary = BorderManager.front(p, g) if BorderManager.has_front(p, g) else {}
	var units: Dictionary = fr.get("units", {})
	var forts: PackedStringArray = []
	for t: String in BorderManager.FORT_ORDER:
		var avg: float = BorderManager._avg_level(p, g, t)
		if avg > 0.0:
			forts.append("%s %.1f" % [BorderManager.FORTS[t]["name"], avg])
	info.text = "İstihbarat: %d %s  •  Düşman tehdidi: %s\nSınır ordumuz: %s  •  Savunma gücü: %d  •  Mevzilenme: %d%%\nTahkimat (ort.): %s" % [
		intel, "(kör!)" if intel == 0 else ("(kısmi)" if intel < 4 else "(tam)"), BorderManager.threat_text(p, g),
		MilitaryManager.garrison_text(units), roundi(BorderManager.front_defense(p, g)),
		roundi(float(fr.get("entrench", 0.0)) * 100.0), ", ".join(forts) if not forts.is_empty() else "yok"]
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(info)

	# Duruş
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	box.add_child(row)
	var st_l: Label = Label.new()
	st_l.text = "Duruş:"
	row.add_child(st_l)
	var cur: int = int(fr.get("stance", 1))
	for i: int in BorderManager.STANCES.size():
		var sb: Button = Button.new()
		sb.text = BorderManager.STANCES[i]["name"]
		sb.toggle_mode = true
		sb.button_pressed = i == cur
		sb.tooltip_text = BorderManager.STANCES[i]["desc"]
		sb.pressed.connect(func() -> void:
			BorderManager.set_stance(p, g, i)
			_signature = ""
			_refresh())
		row.add_child(sb)
	var home: int = BorderManager._home_city(p, g)
	var home_name: String = EconomyManager.cities[home]["name"] if home >= 0 else "-"
	row.add_child(_btn("+ Takviye (%s %%50)" % home_name, "En yakın şehrin garnizonunun yarısını bu sınıra gönderir.",
		func() -> String: return BorderManager.assign(p, g, home, 0.5) if home >= 0 else "Şehir yok"))
	row.add_child(_btn("Geri çek", "Sınır birliklerini en yakın şehre döndürür.",
		func() -> String: return BorderManager.withdraw(p, g, 1.0)))

	# Toplu tahkimat
	var row2: HFlowContainer = HFlowContainer.new()
	row2.add_theme_constant_override("h_separation", 4)
	box.add_child(row2)
	for t: String in BorderManager.FORT_ORDER:
		var d: Dictionary = BorderManager.FORTS[t]
		if String(d["tech"]) != "" and not TechManager.has(p, d["tech"]):
			continue
		var c: Dictionary = BorderManager.fort_cost(t, 0)
		row2.add_child(_btn("%s ×%d" % [d["name"], ps.size()],
			"%s\nTüm sınır illerinde +1 seviye. İl başı ~%d sanayi, %d altın (seviyeyle artar), %d ay." % [
				d["desc"], roundi(c["industry"]), roundi(c["gold"]), int(d["months"])],
			func() -> String: return BorderManager.fortify_border(p, g, t)))
	box.add_child(HSeparator.new())
	return box


func _btn(text: String, tip: String, action: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.tooltip_text = tip
	b.pressed.connect(func() -> void:
		var err: String = action.call()
		if err != "":
			GameManager.notify(err, "bad")
		_signature = ""
		_refresh())
	return b
