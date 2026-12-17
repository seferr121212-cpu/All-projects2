class_name UIKit
extends RefCounted
## Arayüz yapı taşları: kart, istatistik kutusu, etiket çipi, çubuk, ikonlu eylem kutucuğu,
## bölmeli düğmeler. Paneller paragraf yerine bu parçalardan kurulur.

const DIM: Color = Color("8a97ab")
const RAISED: Color = Color("1a2230")
const SUNK: Color = Color("111722")
const GOOD: Color = Color("4ade80")
const WARN: Color = Color("fbbf24")
const BAD: Color = Color("f87171")
const RES_COLORS: Dictionary = {
	"food": Color("a3e635"), "industry": Color("fb923c"), "gold": Color("fde047"),
	"science": Color("7dd3fc"), "manpower": Color("fca5a5"),
}


static func _style(bg: Color, radius: int = 8, border: Color = Color(0, 0, 0, 0), bw: int = 0, ph: int = 10, pv: int = 8) -> StyleBoxFlat:
	return UITheme.box(bg, radius, border, bw, ph, pv)


static func label(parent: Node, text: String, size: int = 0, color: Color = Color(0, 0, 0, 0), wrap: bool = false) -> Label:
	var l: Label = Label.new()
	l.text = text
	if size > 0:
		l.add_theme_font_size_override("font_size", size)
	if color.a > 0.0:
		l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 60
	parent.add_child(l)
	return l


static func icon(parent: Node, name: String, size: int = 24) -> TextureRect:
	var t: TextureRect = TextureRect.new()
	t.texture = Art.icon(name) if name != "" else null
	t.custom_minimum_size = Vector2(size, size)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


## Başlıklı kart; içerik kutusunu döndürür.
static func card(parent: Node, title: String = "", accent: Color = Color("3b82f6"), icon_name: String = "") -> VBoxContainer:
	var pc: PanelContainer = PanelContainer.new()
	var st: StyleBoxFlat = _style(RAISED, 8, Color(1, 1, 1, 0.06), 1, 10, 8)
	st.border_width_left = 3
	st.border_color = Color(accent.r, accent.g, accent.b, 0.85)
	pc.add_theme_stylebox_override("panel", st)
	parent.add_child(pc)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pc.add_child(v)
	if title != "":
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		v.add_child(h)
		if icon_name != "" and Art.icon(icon_name):
			icon(h, icon_name, 22)
		var t: Label = label(h, title.to_upper(), 13, accent.lightened(0.35))
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v


## Panel başlığı: renk şeridi, büyük ad, alt satır ve çipler için satır döndürür.
static func header(parent: Node, title: String, subtitle: String, color: Color, icon_name: String = "") -> HFlowContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	parent.add_child(h)
	var strip: ColorRect = ColorRect.new()
	strip.color = color
	strip.custom_minimum_size = Vector2(6, 0)
	h.add_child(strip)
	if icon_name != "" and Art.icon(icon_name):
		icon(h, icon_name, 48)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	label(v, title, 24, color.lightened(0.35))
	if subtitle != "":
		label(v, subtitle, 13, DIM)
	var chips: HFlowContainer = HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 5)
	chips.add_theme_constant_override("v_separation", 4)
	v.add_child(chips)
	return chips


static func chip(parent: Node, text: String, color: Color = Color("94a3b8"), tip: String = "") -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _style(Color(color.r, color.g, color.b, 0.16), 10, Color(color.r, color.g, color.b, 0.55), 1, 8, 2))
	pc.tooltip_text = tip
	parent.add_child(pc)
	label(pc, text, 12, color.lightened(0.3))
	return pc


static func grid(parent: Node, cols: int = 2, sep: int = 6) -> GridContainer:
	var g: GridContainer = GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", sep)
	g.add_theme_constant_override("v_separation", sep)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(g)
	return g


## Küçük istatistik kutusu: ikon + gri başlık + büyük değer. Değer etiketini döndürür.
static func stat(parent: Node, icon_name: String, caption: String, value: String, color: Color = Color("e5e9f0"), tip: String = "") -> Label:
	var pc: PanelContainer = PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _style(SUNK, 6, Color(1, 1, 1, 0.05), 1, 8, 5))
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.tooltip_text = tip
	parent.add_child(pc)
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(h)
	if icon_name != "" and Art.icon(icon_name):
		icon(h, icon_name, 26)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	label(v, caption, 11, DIM)
	var val: Label = label(v, value, 16, color)
	return val


## Kaynak oranı kutusu (ör. +4.2 / ay).
static func res_stat(parent: Node, res: String, value: float, caption: String = "", tip: String = "") -> Label:
	var col: Color = RES_COLORS.get(res, Color.WHITE)
	var name: String = caption if caption != "" else String(EconomyManager.RESOURCE_NAMES.get(res, "İşgücü"))
	return stat(parent, "r_" + res, name, "%+.1f" % value, col if value >= 0.0 else BAD, tip)


## Etiketli ilerleme çubuğu.
static func bar(parent: Node, frac: float, color: Color, text: String = "", height: int = 16) -> ProgressBar:
	var pb: ProgressBar = ProgressBar.new()
	pb.max_value = 1.0
	pb.value = clampf(frac, 0.0, 1.0)
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, height)
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.add_theme_stylebox_override("fill", _style(color, 4, Color(0, 0, 0, 0), 0, 2, 2))
	pb.add_theme_stylebox_override("background", _style(Color("0b0f16"), 4, Color(1, 1, 1, 0.08), 1, 2, 2))
	parent.add_child(pb)
	if text != "":
		var l: Label = Label.new()
		l.text = text
		l.add_theme_font_size_override("font_size", 11)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("outline_size", 3)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		pb.add_child(l)
	return pb


## Başlık + çubuk satırı.
static func bar_row(parent: Node, caption: String, frac: float, color: Color, text: String) -> ProgressBar:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	parent.add_child(h)
	var l: Label = label(h, caption, 12, DIM)
	l.custom_minimum_size.x = 92
	return bar(h, frac, color, text)


## Anahtar–değer satırı.
static func kv(parent: Node, key: String, value: String, color: Color = Color("e5e9f0"), icon_name: String = "") -> Label:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	parent.add_child(h)
	if icon_name != "" and Art.icon(icon_name):
		icon(h, icon_name, 18)
	var k: Label = label(h, key, 13, DIM)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v: Label = label(h, value, 13, color)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return v


static func hint(parent: Node, text: String) -> Label:
	return label(parent, text, 12, DIM, true)


## İkonlu eylem kutucuğu. registry'ye eklenir; refresh_tiles ile durumu güncellenir.
static func tile(parent: Node, icon_name: String, title: String, subtitle: String, tip: String,
		check: Callable, action: Callable, registry: Array, on_done: Callable = Callable()) -> Button:
	var b: Button = Button.new()
	b.custom_minimum_size = Vector2(0, 58)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.tooltip_text = tip
	b.clip_contents = true
	parent.add_child(b)
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 6
	h.offset_right = -4
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	if icon_name != "" and Art.icon(icon_name):
		icon(h, icon_name, 44)
	var v: VBoxContainer = VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var t: Label = label(v, title, 13)
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var s: Label = label(v, subtitle, 11, DIM)
	s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var r: Label = label(v, "", 11, BAD)
	r.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	r.visible = false
	b.pressed.connect(func() -> void:
		var err: String = action.call()
		if err != "":
			GameManager.notify(err, "bad")
		elif on_done.is_valid():
			on_done.call())
	registry.append({ "btn": b, "check": check, "reason": r, "title": t })
	return b


static func refresh_tiles(registry: Array) -> void:
	for e: Dictionary in registry:
		if not is_instance_valid(e["btn"]):
			continue
		var reason: String = e["check"].call()
		(e["btn"] as Button).disabled = reason != ""
		var r: Label = e["reason"]
		r.text = reason
		r.visible = reason != ""
		(e["btn"] as Button).modulate.a = 0.6 if reason != "" else 1.0


## Bölmeli seçim düğmeleri.
static func segmented(parent: Node, options: Array, current: int, on_pick: Callable, tips: Array = []) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 3)
	parent.add_child(h)
	var group: ButtonGroup = ButtonGroup.new()
	for i: int in options.size():
		var b: Button = Button.new()
		b.text = String(options[i])
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == current
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 13)
		if i < tips.size():
			b.tooltip_text = String(tips[i])
		b.pressed.connect(func() -> void: on_pick.call(i))
		h.add_child(b)
	return h


## Küçük düğme.
static func button(parent: Node, text: String, action: Callable, tip: String = "", icon_name: String = "") -> Button:
	var b: Button = Button.new()
	b.text = text
	b.tooltip_text = tip
	b.add_theme_font_size_override("font_size", 13)
	if icon_name != "" and Art.icon(icon_name):
		b.icon = Art.icon(icon_name)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 22)
	b.pressed.connect(func() -> void:
		var res: Variant = action.call()
		if res is String and res != "":
			GameManager.notify(res, "bad")
		elif res is Dictionary:
			GameManager.notify(String(res.get("msg", "")), "good" if res.get("ok", false) else "bad"))
	parent.add_child(b)
	return b


## Sayı rozetli ikon (ör. bina sayısı).
static func badge_icon(parent: Node, icon_name: String, count: int, tip: String, size: int = 40) -> Control:
	var c: Control = Control.new()
	c.custom_minimum_size = Vector2(size, size)
	c.tooltip_text = tip
	parent.add_child(c)
	var t: TextureRect = icon(c, icon_name, size)
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if count > 1:
		var pc: PanelContainer = PanelContainer.new()
		pc.add_theme_stylebox_override("panel", _style(Color("2554a8"), 8, Color(0, 0, 0, 0), 0, 4, 0))
		pc.position = Vector2(size - 18, size - 16)
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(pc)
		label(pc, str(count), 11, Color.WHITE)
	return c


## Seviye noktaları (●●○).
static func pips(level: int, max_level: int) -> String:
	var s: String = ""
	for i: int in max_level:
		s += "●" if i < level else "○"
	return s


static func fmt(value: float) -> String:
	var v: int = roundi(value)
	var s: String = str(absi(v))
	var out: String = ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out


## Gider gösterimi: sıfırsa "—", değilse "−1.2".
static func cost_text(v: float, suffix: String = "") -> String:
	return "—" if absf(v) < 0.05 else "−%.1f%s" % [v, suffix]


static func clear(node: Node) -> void:
	for c: Node in node.get_children():
		node.remove_child(c)
		c.queue_free()


## Ortak pencere iskeleti: başlık + kapat düğmesi + sekmeler. Sekme kapsayıcısını döndürür.
static func window(panel: PanelContainer, title: String, icon_name: String, w: float, h: float) -> VBoxContainer:
	panel.visible = false
	h = minf(h, 560.0)   # üst çubuk ile alt komuta çubuğu arasına sığsın
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -w / 2.0
	panel.offset_right = w / 2.0
	panel.offset_top = -h / 2.0 - 18.0
	panel.offset_bottom = h / 2.0 - 18.0
	var pst: StyleBoxFlat = UITheme.box(Color(0.06, 0.08, 0.115, 0.985), 14, Color("2f3f58"), 1, 6, 6)
	pst.border_width_top = 3
	pst.border_color = Color("2f3f58")
	pst.shadow_color = Color(0, 0, 0, 0.5)
	pst.shadow_size = 18
	panel.add_theme_stylebox_override("panel", pst)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	panel.add_child(margin)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	margin.add_child(v)
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	v.add_child(head)
	if icon_name != "" and Art.icon(icon_name):
		var disc: PanelContainer = PanelContainer.new()
		disc.add_theme_stylebox_override("panel", _style(Color(1, 1, 1, 0.05), 22, Color(1, 1, 1, 0.12), 1, 4, 4))
		head.add_child(disc)
		icon(disc, icon_name, 36)
	var t: Label = label(head, title, 24, Color("f1f5f9"))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var close: Button = Button.new()
	close.text = "✕"
	close.tooltip_text = "Kapat [Esc]"
	close.custom_minimum_size = Vector2(36, 36)
	close.add_theme_stylebox_override("hover", _style(Color("7f1d1d"), 8, Color("ef4444"), 1))
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func() -> void: panel.visible = false)
	head.add_child(close)
	var line: ColorRect = ColorRect.new()
	line.color = Color(0.98, 0.75, 0.15, 0.35)
	line.custom_minimum_size = Vector2(0, 1)
	v.add_child(line)
	return v


static func scroll(parent: Node) -> VBoxContainer:
	var sc: ScrollContainer = ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(sc)
	var v: VBoxContainer = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	sc.add_child(v)
	return v


## Sekme çubuğu + içerik. tabs: Array[String]. on_change(index).
static func tab_bar(parent: Node, tabs: Array, current: int, on_change: Callable) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	parent.add_child(h)
	var group: ButtonGroup = ButtonGroup.new()
	for i: int in tabs.size():
		var b: Button = Button.new()
		b.text = String(tabs[i])
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == current
		b.custom_minimum_size = Vector2(0, 34)
		b.pressed.connect(func() -> void: on_change.call(i))
		h.add_child(b)
	return h
