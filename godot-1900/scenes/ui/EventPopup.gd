extends PanelContainer
## Seçim gerektiren tarihsel olay penceresi. Açıkken oyun duraklar.

var _title: Label
var _text: Label
var _options: VBoxContainer
var _event: Dictionary = {}


func _ready() -> void:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.12, 0.16, 0.97)
	style.set_corner_radius_all(6)
	add_theme_stylebox_override("panel", style)
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	add_child(margin)
	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 22)
	_title.add_theme_color_override("font_color", Color("fbbf24"))
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_title)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_text)
	_options = VBoxContainer.new()
	_options.add_theme_constant_override("separation", 6)
	vbox.add_child(_options)


func show_event(ev: Dictionary) -> void:
	_event = ev
	_title.text = ev["title"]
	_text.text = ev["text"]
	for child: Node in _options.get_children():
		child.queue_free()
	for i: int in ev["choices"].size():
		var opt: Dictionary = ev["choices"][i]
		var btn: Button = Button.new()
		btn.text = "%s\n%s" % [opt["label"], opt["text"]]
		btn.disabled = not EconomyManager.can_afford(GameManager.PLAYER_ID, opt.get("cost", {}))
		btn.pressed.connect(func() -> void: _choose(i))
		_options.add_child(btn)
	visible = true
	GameManager.set_paused(true)


func _choose(index: int) -> void:
	var err: String = EventManager.resolve_choice(_event, index)
	if err != "":
		GameManager.notify(err, "bad")
		return
	visible = false
	GameManager.set_paused(false)
