extends PanelContainer
## Sağ alt köşede mini harita: Blender dünya haritası, devlet renkleri, şehirler, savaşan sınırlar,
## ordular ve kameranın gördüğü alan. Tıkla/sürükle: kamerayı oraya taşı.

const WORLD: Rect2 = Rect2(-500, -450, 9100, 5700)   # kamera sınırları
const W: float = 236.0

var map: Node2D
var _view: Control
var _bg: Texture2D
var _bg_rect: Rect2
var _polys: Array = []   # [{ pts: PackedVector2Array (minimap), pid }]
var _drag: bool = false
var _collapsed: bool = false
var _toggle: Button
var _timer: float = 0.0


func _ready() -> void:
	var st: StyleBoxFlat = UITheme.box(Color(0.05, 0.07, 0.1, 0.94), 10, UITheme.BORDER, 1, 5, 5)
	st.shadow_color = Color(0, 0, 0, 0.4)
	st.shadow_size = 6
	add_theme_stylebox_override("panel", st)
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_right = -10.0
	offset_bottom = -8.0
	offset_left = -10.0 - (W + 10.0)
	offset_top = -8.0 - (W * WORLD.size.y / WORLD.size.x + 30.0)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	add_child(v)
	var head: HBoxContainer = HBoxContainer.new()
	v.add_child(head)
	var t: Label = UIKit.label(head, "DÜNYA", 11, UITheme.TEXT_DIM)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_toggle = Button.new()
	_toggle.text = "–"
	_toggle.flat = true
	_toggle.tooltip_text = "Mini haritayı küçült/büyüt"
	_toggle.add_theme_font_size_override("font_size", 12)
	_toggle.custom_minimum_size = Vector2(22, 18)
	_toggle.pressed.connect(func() -> void:
		_collapsed = not _collapsed
		_view.visible = not _collapsed
		_toggle.text = "+" if _collapsed else "–")
	head.add_child(_toggle)
	_view = Control.new()
	_view.custom_minimum_size = Vector2(W, W * WORLD.size.y / WORLD.size.x)
	_view.clip_contents = true
	_view.draw.connect(_draw_view)
	_view.gui_input.connect(_on_input)
	_view.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_view.tooltip_text = "Tıkla: kamerayı oraya götür"
	v.add_child(_view)
	if ResourceLoader.exists("res://assets/map/world_bg.jpg") and FileAccess.file_exists("res://data/map.json"):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/map.json"))
		if data is Dictionary and data.has("bg"):
			_bg = load("res://assets/map/world_bg.jpg")
			var b: Array = data["bg"]
			_bg_rect = Rect2(float(b[0]), float(b[1]), float(b[2]), float(b[3]))
	for p: Dictionary in BorderManager.provinces:
		var pts: PackedVector2Array = PackedVector2Array()
		for q: Vector2 in p["poly"]:
			pts.append(_to_mini(q))
		if Geometry2D.triangulate_polygon(pts).size() > 0:
			_polys.append({ "pts": pts, "pid": int(p["id"]) })
	BorderManager.changed.connect(_view.queue_redraw)


func _scale() -> float:
	return W / WORLD.size.x


func _to_mini(p: Vector2) -> Vector2:
	return (p - WORLD.position) * _scale()


func _to_world(p: Vector2) -> Vector2:
	return p / _scale() + WORLD.position


func _process(delta: float) -> void:
	_timer += delta
	if _timer > 0.1 and visible and not _collapsed:
		_timer = 0.0
		_view.queue_redraw()


func _draw_view() -> void:
	var sz: Vector2 = _view.size
	_view.draw_rect(Rect2(Vector2.ZERO, sz), Color("0d2a48"))
	if _bg:
		var r: Rect2 = Rect2(_to_mini(_bg_rect.position), _bg_rect.size * _scale())
		_view.draw_texture_rect(_bg, r, false)
	# Devlet renkleri
	for e: Dictionary in _polys:
		var o: int = BorderManager.owner_of(e["pid"])
		if o < 0:
			continue
		var c: Color = DiplomacyManager.factions[o]["color"]
		_view.draw_colored_polygon(e["pts"], Color(c.r, c.g, c.b, 0.42 if o == GameManager.PLAYER_ID else 0.3))
	# Şehirler
	if map:
		for c: Node in map.get("cities"):
			var city: City = c as City
			var o: int = city.owner_id()
			var col: Color = DiplomacyManager.factions[o]["color"] if o >= 0 else Color.GRAY
			var p: Vector2 = _to_mini(city.global_position)
			var war: bool = o != GameManager.PLAYER_ID and DiplomacyManager.is_at_war(GameManager.PLAYER_ID, o)
			_view.draw_circle(p, 4.5, Color(0, 0, 0, 0.7))
			_view.draw_circle(p, 3.2, col.lightened(0.2))
			if war:
				_view.draw_arc(p, 6.5, 0, TAU, 16, Color(1, 0.25, 0.2, 0.9), 1.5, true)
			if o == GameManager.PLAYER_ID and city.city_id == DiplomacyManager.main_city(o):
				_view.draw_arc(p, 6.5, 0, TAU, 16, UITheme.GOLD, 1.5, true)
		# Hareket hâlindeki ordular
		for id: int in MilitaryManager.armies:
			var a: Dictionary = MilitaryManager.armies[id]
			if a.has("pos"):
				var ap: Vector2 = _to_mini(a["pos"])
				var ac: Color = DiplomacyManager.factions[a["owner"]]["color"]
				_view.draw_rect(Rect2(ap - Vector2(2, 2), Vector2(4, 4)), ac.lightened(0.3))
		# Kamera alanı
		var cam: Camera2D = map.get("_camera")
		if cam:
			var vs: Vector2 = get_viewport().get_visible_rect().size / cam.zoom
			var center: Vector2 = cam.get_screen_center_position()
			var r: Rect2 = Rect2(_to_mini(center - vs * 0.5), vs * _scale())
			_view.draw_rect(r, Color(1, 1, 1, 0.9), false, 1.5)
	_view.draw_rect(Rect2(Vector2.ZERO, sz), Color(1, 1, 1, 0.08), false, 1.0)


func _on_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		_drag = ev.pressed
		if ev.pressed:
			_jump(ev.position)
	elif ev is InputEventMouseMotion and _drag:
		_jump(ev.position)


func _jump(p: Vector2) -> void:
	if map == null:
		return
	var cam: Camera2D = map.get("_camera")
	if cam:
		cam.call("focus_on", _to_world(p))
