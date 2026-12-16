class_name BasePanel
extends PanelContainer
## Ortak pencere: başlık, sekmeler, kaydırılabilir gövde ve değişince yeniden kurulma.

var _body: VBoxContainer
var _tab: int = 0
var _tab_bar: HBoxContainer
var _sig: String = "-"
var _timer: float = 0.0
var _tiles: Array = []


func _setup(title: String, icon_name: String, w: float, h: float, tabs: Array = []) -> void:
	var v: VBoxContainer = UIKit.window(self, title, icon_name, w, h)
	if not tabs.is_empty():
		_tab_bar = UIKit.tab_bar(v, tabs, 0, func(i: int) -> void:
			_tab = i
			redraw())
	_body = UIKit.scroll(v)


func toggle() -> void:
	visible = not visible
	if visible:
		redraw()


func show_tab(i: int) -> void:
	_tab = i
	if _tab_bar and i < _tab_bar.get_child_count():
		(_tab_bar.get_child(i) as Button).button_pressed = true
	redraw()


func redraw() -> void:
	_sig = "-"
	_refresh()


func _process(delta: float) -> void:
	if not visible:
		return
	_timer += delta
	if _timer > 0.5:
		_timer = 0.0
		_refresh()
		UIKit.refresh_tiles(_tiles)


func _refresh() -> void:
	var s: String = str(_tab) + "|" + _signature()
	if s == _sig:
		return
	_sig = s
	UIKit.clear(_body)
	_tiles.clear()
	_build(_body)
	UIKit.refresh_tiles(_tiles)


## Alt sınıflar: içerik değiştiğinde değişen kısa bir metin.
func _signature() -> String:
	return str(GameManager.total_months())


func _build(_b: VBoxContainer) -> void:
	pass
