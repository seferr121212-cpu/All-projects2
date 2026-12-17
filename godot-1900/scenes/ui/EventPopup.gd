extends PanelContainer
## Olay kartı: tarihi olaylar (etkileriyle) ve karar gerektiren teklifler. Arkası karartılır,
## açıkken oyun durur. Seçenekler başlık + açıklama + maliyet çipleriyle kart düğmeler.

const MOD_LABELS: Dictionary = {
	"aggression_mult": ["Yapay zekâ saldırganlığı", "×"], "trade_mult": ["Ticaret geliri", "×"],
	"stability_add": ["İstikrar", "+"], "arms_gold_per_factory": ["Fabrika başına silah geliri", "+"],
	"oil_gold_mult": ["Petrol geliri", "×"], "science_mult": ["Bilim", "×"], "food_mult": ["Gıda", "×"],
	"industry_mult": ["Sanayi", "×"], "gold_mult": ["Altın", "×"], "pop_growth_mult": ["Nüfus artışı", "×"],
}

var _event: Dictionary = {}
var _dim: ColorRect
var _kind: Label
var _title: Label
var _text: Label
var _effects: HFlowContainer
var _options: VBoxContainer
var _icon: TextureRect


func _ready() -> void:
	custom_minimum_size = Vector2(600, 0)
	offset_left = -300.0
	offset_right = 300.0
	offset_top = -200.0
	offset_bottom = 120.0
	var st: StyleBoxFlat = UITheme.box(Color(0.07, 0.085, 0.12, 0.985), 14, Color("4a3a1c"), 1, 0, 0)
	st.border_width_top = 4
	st.border_color = UITheme.GOLD.darkened(0.15)
	st.shadow_color = Color(0, 0, 0, 0.6)
	st.shadow_size = 26
	add_theme_stylebox_override("panel", st)
	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.03, 0.05, 0.55)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.visible = false
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	get_parent().add_child.call_deferred(_dim)
	(func() -> void: get_parent().move_child(_dim, get_index())).call_deferred()
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	add_child(margin)
	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	vbox.add_child(head)
	_icon = UIKit.icon(head, "u_scroll", 72)
	var hv: VBoxContainer = VBoxContainer.new()
	hv.add_theme_constant_override("separation", 2)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hv)
	_kind = UIKit.label(hv, "", 12, UITheme.GOLD.darkened(0.1))
	_title = UIKit.label(hv, "", 24, UITheme.GOLD, true)
	var sep: HSeparator = HSeparator.new()
	vbox.add_child(sep)
	_text = UIKit.label(vbox, "", 16, UITheme.TEXT, true)
	_effects = HFlowContainer.new()
	_effects.add_theme_constant_override("h_separation", 6)
	_effects.add_theme_constant_override("v_separation", 4)
	vbox.add_child(_effects)
	_options = VBoxContainer.new()
	_options.add_theme_constant_override("separation", 8)
	vbox.add_child(_options)


func show_event(ev: Dictionary) -> void:
	_event = ev
	var historic: bool = ev.has("year")
	_kind.text = ("📜 TARİHİ OLAY" if historic else "✉ KARAR BEKLİYOR") + "  •  " + GameManager.get_date_string().to_upper()
	_icon.texture = Art.icon("u_scroll" if historic else "n_globe")
	_title.text = ev["title"]
	_text.text = ev["text"]
	UIKit.clear(_effects)
	UIKit.clear(_options)
	var mods: Dictionary = ev.get("mods", {})
	for k: String in mods:
		if not MOD_LABELS.has(k):
			continue
		var v: float = float(mods[k])
		var lab: Array = MOD_LABELS[k]
		var good: bool = v >= (1.0 if lab[1] == "×" else 0.0)
		if k == "aggression_mult":
			good = not good
		var txt: String = "%s %s" % [lab[0], ("×%.2f" % v) if lab[1] == "×" else ("%+.0f" % v if absf(v) >= 1.0 else "%+.1f" % v)]
		UIKit.chip(_effects, txt, UIKit.GOOD if good else UIKit.BAD)
	if historic and int(ev.get("duration", 0)) > 0:
		UIKit.chip(_effects, "Süre: %d ay" % int(ev["duration"]), Color("94a3b8"))
	_effects.visible = _effects.get_child_count() > 0
	var choices: Array = ev.get("choices", [])
	if choices.is_empty():
		_option("Anladım", "Olayın etkileri süre boyunca geçerli.", {}, func() -> void: _close())
	for i: int in choices.size():
		var opt: Dictionary = choices[i]
		var cost: Dictionary = opt.get("cost", {})
		var b: Button = _option(String(opt["label"]), String(opt.get("text", "")), cost, func() -> void: _choose(i))
		b.disabled = not EconomyManager.can_afford(GameManager.PLAYER_ID, cost)
	visible = true
	_dim.visible = true
	modulate.a = 0.0
	scale = Vector2(0.96, 0.96)
	pivot_offset = size * 0.5
	var tw: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.2)
	tw.tween_property(self, "scale", Vector2.ONE, 0.25)
	GameManager.set_paused(true)


func _option(title: String, desc: String, cost: Dictionary, action: Callable) -> Button:
	var b: Button = Button.new()
	b.custom_minimum_size = Vector2(0, 58)
	b.add_theme_stylebox_override("normal", UITheme.box(Color("162033"), 9, Color("2f4160"), 1, 14, 8))
	b.add_theme_stylebox_override("hover", UITheme.box(Color("1f2d47"), 9, UITheme.GOLD.darkened(0.2), 1, 14, 8))
	b.add_theme_stylebox_override("disabled", UITheme.box(Color("10151f"), 9, Color("1f2836"), 1, 14, 8))
	b.pressed.connect(action)
	_options.add_child(b)
	var m: MarginContainer = MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 16)
	m.add_theme_constant_override("margin_right", 14)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(m)
	var h: HBoxContainer = HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(h)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	UIKit.label(v, "▸ " + title, 16, Color.WHITE).mouse_filter = Control.MOUSE_FILTER_IGNORE
	if desc != "":
		var d: Label = UIKit.label(v, desc, 13, UITheme.TEXT_DIM)
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		d.clip_text = true
		b.tooltip_text = desc
	for r: String in cost:
		var cl: Label = UIKit.label(h, "%d %s" % [roundi(float(cost[r])), r], 13, UIKit.RES_COLORS.get(r, UITheme.GOLD))
		cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


func _choose(index: int) -> void:
	var err: String = EventManager.resolve_choice(_event, index)
	if err != "":
		GameManager.notify(err, "bad")
		return
	_close()


func _close() -> void:
	visible = false
	_dim.visible = false
	GameManager.set_paused(false)
