extends BasePanel
## Bildirim geçmişi (L): oyunda olan her şeyin tarihli dökümü, türe göre süzülebilir.

const MAX: int = 250
const KINDS: Dictionary = {
	"war": ["⚔", Color("f87171")], "bad": ["⚠", Color("fca5a5")], "good": ["✔", Color("86efac")],
	"event": ["✦", Color("fcd34d")], "info": ["•", Color("cbd5e1")],
}
const FILTERS: Array = [[], ["war", "bad"], ["event", "info"], ["good"]]

var entries: Array = []    # [{ text, level, date }]
var unread: int = 0


func _ready() -> void:
	_setup("Bildirim Geçmişi", "u_log", 720, 560, ["Tümü", "Savaş & tehlike", "Olay & diplomasi", "İyi haberler"])
	GameManager.notification.connect(func(text: String, level: String) -> void:
		entries.push_front({ "text": text, "level": level, "date": GameManager.get_date_string() })
		if entries.size() > MAX:
			entries.pop_back()
		if not visible:
			unread += 1)


func toggle() -> void:
	super.toggle()
	if visible:
		unread = 0


func _signature() -> String:
	return str(entries.size()) + ":" + (str(entries[0]["text"]) if not entries.is_empty() else "")


func _build(b: VBoxContainer) -> void:
	var flt: Array = FILTERS[_tab]
	var shown: int = 0
	var last_date: String = ""
	for e: Dictionary in entries:
		if not flt.is_empty() and not flt.has(String(e["level"])):
			continue
		shown += 1
		if String(e["date"]) != last_date:
			last_date = e["date"]
			var dl: Label = UIKit.label(b, last_date.to_upper(), 11, UITheme.GOLD.darkened(0.15))
			dl.custom_minimum_size.y = 18
		var k: Array = KINDS.get(String(e["level"]), KINDS["info"])
		var col: Color = k[1]
		var pc: PanelContainer = PanelContainer.new()
		var st: StyleBoxFlat = UITheme.box(UIKit.RAISED, 6, Color(col.r, col.g, col.b, 0.45), 1, 10, 5)
		st.border_width_left = 4
		pc.add_theme_stylebox_override("panel", st)
		b.add_child(pc)
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		pc.add_child(h)
		var ic: Label = UIKit.label(h, String(k[0]), 16, col)
		ic.custom_minimum_size.x = 18
		var t: Label = UIKit.label(h, String(e["text"]), 14, col.lightened(0.25), true)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if shown == 0:
		UIKit.hint(b, "Bu türde bildirim yok.")
