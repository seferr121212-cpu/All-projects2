extends PanelContainer
## Teknoloji ağacı paneli: çağlara göre listelenir, Bilim stoğu harcanarak araştırılır.

var _content: VBoxContainer
var _status: Label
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
	title.text = "Teknoloji Ağacı"
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_status = Label.new()
	header.add_child(_status)
	var close: Button = Button.new()
	close.text = "✕"
	close.pressed.connect(func() -> void: visible = false)
	header.add_child(close)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 4)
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
	if _timer > 0.3:
		_timer = 0.0
		_refresh()


func _refresh() -> void:
	var p: int = GameManager.PLAYER_ID
	var science: float = EconomyManager.faction_totals(p)["science"]
	_status.text = "🔬 Bilim: %d   " % int(science)
	var sig: String = str(TechManager.get_era_index())
	for id: String in TechManager.techs:
		var ok: String = TechManager.availability(p, id)
		sig += "%s%d" % [ok.left(1), 1 if ok == "" and science >= TechManager.cost(p, id) else 0]
	if sig == _signature:
		return
	_signature = sig
	for child: Node in _content.get_children():
		child.queue_free()
	for i: int in TechManager.eras.size():
		var era: Dictionary = TechManager.eras[i]
		var head: Label = Label.new()
		head.text = "%s  (%d'den itibaren)" % [era["name"], int(era["start_year"])]
		head.add_theme_font_size_override("font_size", 18)
		head.add_theme_color_override("font_color", Color("fbbf24") if i <= TechManager.get_era_index() else Color("6b7280"))
		_content.add_child(head)
		for t: Dictionary in era["techs"]:
			_content.add_child(_make_row(t, science))


func _make_row(t: Dictionary, science: float) -> Control:
	var p: int = GameManager.PLAYER_ID
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var info: Label = Label.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.text = "%s — %s" % [t["name"], t["description"]]
	row.add_child(info)
	var err: String = TechManager.availability(p, t["id"])
	if err == "Araştırıldı":
		info.add_theme_color_override("font_color", Color("4ade80"))
		var done: Label = Label.new()
		done.text = "✓"
		row.add_child(done)
	else:
		var btn: Button = Button.new()
		var cost: int = TechManager.cost(p, t["id"])
		btn.text = "%d 🔬" % cost
		btn.custom_minimum_size = Vector2(96, 0)
		if err != "":
			btn.disabled = true
			btn.tooltip_text = err
			info.add_theme_color_override("font_color", Color("6b7280"))
		elif science < cost:
			btn.disabled = true
			btn.tooltip_text = "Yetersiz Bilim"
		btn.pressed.connect(func() -> void:
			var res: String = TechManager.research(p, t["id"])
			if res != "":
				GameManager.notify(res, "bad")
			_signature = ""
			_refresh())
		row.add_child(btn)
	return row
