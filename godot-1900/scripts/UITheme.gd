class_name UITheme
extends RefCounted
## Tüm oyun için ortak, koyu ve sade arayüz teması (kodla üretilir).

const BG: Color = Color("111620")
const BG_RAISED: Color = Color("1b2330")
const BORDER: Color = Color("2c3a50")
const TEXT: Color = Color("e5e9f0")
const TEXT_DIM: Color = Color("8a97ab")
const ACCENT: Color = Color("3b82f6")
const GOLD: Color = Color("fbbf24")


static func box(bg: Color, radius: int = 8, border: Color = Color(0, 0, 0, 0), border_w: int = 0, pad_h: int = 12, pad_v: int = 7) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.set_border_width_all(border_w)
	s.border_color = border
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	s.anti_aliasing = true
	return s


static func build() -> Theme:
	var t: Theme = Theme.new()
	t.default_font_size = 16

	# Etiketler
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.9))

	# Paneller
	var panel: StyleBoxFlat = box(Color(BG.r, BG.g, BG.b, 0.96), 10, BORDER, 1, 14, 12)
	panel.shadow_color = Color(0, 0, 0, 0.35)
	panel.shadow_size = 8
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "PopupPanel", panel)

	# Düğmeler
	var states: Dictionary = {
		"normal": box(BG_RAISED, 7, BORDER, 1),
		"hover": box(Color("25324a"), 7, ACCENT, 1),
		"pressed": box(Color("2554a8"), 7, ACCENT, 1),
		"hover_pressed": box(Color("2f66c9"), 7, ACCENT, 1),
		"disabled": box(Color("141a24"), 7, Color("1f2836"), 1),
		"focus": box(Color(0, 0, 0, 0), 7, Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.5), 1),
	}
	for type_name: String in ["Button", "OptionButton"]:
		for k: String in states:
			t.set_stylebox(k, type_name, states[k])
		t.set_color("font_color", type_name, TEXT)
		t.set_color("font_hover_color", type_name, Color.WHITE)
		t.set_color("font_pressed_color", type_name, Color.WHITE)
		t.set_color("font_hover_pressed_color", type_name, Color.WHITE)
		t.set_color("font_disabled_color", type_name, Color("566073"))

	# Açılır menü
	t.set_stylebox("panel", "PopupMenu", box(BG, 8, BORDER, 1, 6, 6))
	t.set_stylebox("hover", "PopupMenu", box(Color("25324a"), 5))
	t.set_stylebox("separator", "PopupMenu", StyleBoxLine.new())
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)

	# İlerleme çubuğu
	t.set_stylebox("background", "ProgressBar", box(Color("0b0f16"), 5, BORDER, 1, 4, 4))
	t.set_stylebox("fill", "ProgressBar", box(Color("4ade80"), 5, Color(0, 0, 0, 0), 0, 4, 4))
	t.set_color("font_color", "ProgressBar", Color.WHITE)

	# Ayırıcılar
	var line: StyleBoxLine = StyleBoxLine.new()
	line.color = BORDER
	line.thickness = 1
	t.set_stylebox("separator", "HSeparator", line)
	t.set_constant("separation", "HSeparator", 10)

	# Kaydırma çubukları
	for sb: String in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", sb, box(Color(0, 0, 0, 0.2), 4, Color(0, 0, 0, 0), 0, 2, 2))
		t.set_stylebox("grabber", sb, box(Color("33425c"), 4, Color(0, 0, 0, 0), 0, 3, 3))
		t.set_stylebox("grabber_highlight", sb, box(Color("4a5f84"), 4, Color(0, 0, 0, 0), 0, 3, 3))
		t.set_stylebox("grabber_pressed", sb, box(ACCENT, 4, Color(0, 0, 0, 0), 0, 3, 3))

	# İpuçları
	t.set_stylebox("panel", "TooltipPanel", box(Color("0b0f16"), 6, BORDER, 1, 10, 6))
	t.set_color("font_color", "TooltipLabel", TEXT)
	return t
