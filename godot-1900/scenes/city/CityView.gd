class_name CityView
extends CanvasLayer
## Şehir planlama ekranı: izometrik ızgara, yol / bölge / bina araçları, buldozer, bilgi katmanları,
## RCI talebi ve şehir istatistikleri. Dünya zamanı akmaya devam eder.

signal closed

const TW: float = 64.0
const TH: float = 32.0
const TILE_PPM: float = 64.0 / (8.0 * 1.41421356)   # sprite ölçeği: ızgara kare kenarı 8 m
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const CATEGORIES: Array = [
	["Yollar & Bölgeler", ["road", "zone_r", "zone_c", "zone_i", "dezone", "bulldoze"]],
	["Hizmetler", ["b:police", "b:fire_station", "b:school", "b:hospital", "b:park", "b:university", "b:barracks"]],
	["Ulaşım", ["road", "avenue", "b:tram_stop", "b:transit_depot", "b:metro_station", "b:train_station", "line:tram", "line:metro", "line:rail"]],
	["Altyapı", ["b:coal_plant", "b:water_tower", "b:power_plant", "b:solar_farm", "b:harbor"]],
	["Üretim", ["b:farm", "b:factory", "b:mega_factory", "b:arms_factory", "b:market", "b:bank", "b:finance_center", "b:research_lab", "b:data_center"]],
]
const TOOLS: Dictionary = {
	"road": ["Yol", "Sürükleyerek yol çiz (kare başı 2 altın). Binalar yola bitişik olmalı.", "p_road"],
	"zone_r": ["Konut bölgesi", "Sürükleyerek alan seç. Talep varsa evler kendiliğinden yükselir; hizmet ve park ile gelişir.", "p_res1_0"],
	"zone_c": ["Ticaret bölgesi", "Dükkân ve ofisler: altın üretir, iş sağlar.", "p_com1_0"],
	"zone_i": ["Sanayi bölgesi", "Atölye ve fabrikalar: sanayi üretir ama çevresini kirletir.", "p_ind1_0"],
	"dezone": ["Bölgeyi kaldır", "Seçilen alandaki bölgelemeyi ve bölge binalarını kaldırır.", ""],
	"avenue": ["Bulvar", "Sürükleyerek sokakları bulvara çevir: 2,4 kat kapasite (kare başı 6 altın, İçten Yanmalı Motor).", ""],
	"line:tram": ["Tramvay / otobüs hattı", "Durakları sırayla tıkla; sağ tık veya Enter ile hattı tamamla. Yollar üzerinden gider, depo gerekir.", "p_tram_stop"],
	"line:metro": ["Metro hattı", "Metro istasyonlarını sırayla tıkla; yer altından gider, yollara yük bindirmez.", "p_metro_station"],
	"line:rail": ["Banliyö hattı", "Garları sırayla tıkla; geniş kapsama ve sanayiye yük taşımacılığı.", "p_train_station"],
	"bulldoze": ["Buldozer", "Yol, bina ve bölge binalarını yıkar (ana binalar ekonomiden de düşer).", ""],
}
const OVERLAYS: Array = [["", "Normal"], ["lv", "Arazi değeri"], ["pollution", "Kirlilik"], ["police", "Güvenlik"],
	["fire", "İtfaiye"], ["health", "Sağlık"], ["education", "Eğitim"], ["park", "Park"],
	["traffic", "Trafik"], ["transit", "Toplu taşıma"]]

var city_id: int = -1
var hud: Node
var tool: String = ""
var overlay: String = ""

var _bg: ColorRect
var _board: Node2D
var _objs: Node2D
var _ghost: Sprite2D
var _sprites: Dictionary = {}       # oid -> Sprite2D
var _hover: Vector2i = Vector2i(-1, -1)
var _drag_from: Vector2i = Vector2i(-1, -1)
var _panning: bool = false
var _preview: Array[Vector2i] = []
var _preview_ok: bool = true
var _tip: Label
var _info_box: VBoxContainer
var _stats_box: VBoxContainer
var _tool_box: VBoxContainer
var _items: GridContainer
var _cat: int = 0
var _tiles: Array = []
var _timer: float = 0.0
var _selected_oid: int = 0
var _sel_card: PanelContainer
var _tex_cache: Dictionary = {}
var _anim: Node2D
var _line_draft: Array = []          # hat çizerken seçilen durak oid'leri
const CAR_COLORS: Array[Color] = [Color("e5e7eb"), Color("1f2937"), Color("b91c1c"), Color("1d4ed8"), Color("ca8a04"), Color("166534")]


func _ready() -> void:
	layer = 5
	_bg = ColorRect.new()
	_bg.color = Color("16202b")
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_bg.gui_input.connect(_on_input)
	add_child(_bg)
	_board = Node2D.new()
	_board.draw.connect(_draw_board)
	add_child(_board)
	_anim = Node2D.new()
	_anim.draw.connect(_draw_anim)
	_board.add_child(_anim)
	_objs = Node2D.new()
	_objs.y_sort_enabled = true
	_board.add_child(_objs)
	_ghost = Sprite2D.new()
	_ghost.modulate = Color(1, 1, 1, 0.55)
	_ghost.z_index = 10
	_board.add_child(_ghost)
	_build_hud()
	CityPlanner.plan_changed.connect(func(cid: int) -> void:
		if cid == city_id:
			_rebuild_sprites()
			_board.queue_redraw()
			_refresh_stats())
	MilitaryManager.city_captured.connect(func(cid: int, _n: int, _o: int) -> void:
		if cid == city_id and not CityPlanner.has_plan(cid):
			close())


func open(cid: int) -> void:
	city_id = cid
	visible = true
	tool = ""
	_selected_oid = 0
	_sel_card.visible = false
	var vs: Vector2 = get_viewport().get_visible_rect().size
	_board.scale = Vector2(0.62, 0.62)
	_board.position = vs * 0.5 + Vector2(60, -40) - _iso(Vector2(CityPlanner.N, CityPlanner.N) * 0.5) * _board.scale.x
	_rebuild_sprites()
	_board.queue_redraw()
	_refresh_stats()
	_show_category(_cat)


func close() -> void:
	visible = false
	tool = ""
	closed.emit()


# --- Koordinatlar ------------------------------------------------------------------------

func _iso(t: Vector2) -> Vector2:
	return Vector2((t.x - t.y) * TW * 0.5, (t.x + t.y) * TH * 0.5)


func _tile_at(screen: Vector2) -> Vector2i:
	var l: Vector2 = (screen - _board.position) / _board.scale.x
	var fx: float = l.y / TH + l.x / TW
	var fy: float = l.y / TH - l.x / TW
	return Vector2i(floori(fx), floori(fy))


func _diamond(t: Vector2i, inset: float = 0.0, size: int = 1) -> PackedVector2Array:
	var a: Vector2 = Vector2(t) + Vector2(inset, inset)
	var b: float = size - inset * 2.0
	return PackedVector2Array([_iso(a), _iso(a + Vector2(b, 0)), _iso(a + Vector2(b, b)), _iso(a + Vector2(0, b))])


# --- Çizim ----------------------------------------------------------------------------------

func _draw_board() -> void:
	var p: Dictionary = CityPlanner.plan_of(city_id)
	if p.is_empty():
		return
	var n: int = CityPlanner.N
	var era: int = TechManager.get_era_index()
	# Zemin
	for x: int in n:
		for y: int in n:
			var t: Vector2i = Vector2i(x, y)
			var h: int = hash(t) & 255
			var col: Color
			if p["water"].has(t):
				col = Color("2b6a8f").lerp(Color("2f7aa0"), float(h) / 255.0)
			else:
				col = Color("5d8a3c").lerp(Color("6a9644"), float(h) / 255.0)
				if (x + y) % 2 == 0:
					col = col.darkened(0.03)
			_board.draw_colored_polygon(_diamond(t), col)
	# Bölgeler
	for t: Vector2i in p["zones"]:
		var zc: Color = CityPlanner.ZONES[p["zones"][t]]["color"]
		var built: bool = p["occ"].has(t)
		_board.draw_colored_polygon(_diamond(t, 0.08), Color(zc.r, zc.g, zc.b, 0.12 if built else 0.32))
		if not built:
			var d: PackedVector2Array = _diamond(t, 0.08)
			d.append(d[0])
			_board.draw_polyline(d, Color(zc.r, zc.g, zc.b, 0.7), 1.2)
	# Yollar
	var road_col: Color = Color("8a7458") if era == 0 else Color("3d4248")
	var mark: Color = Color(0.9, 0.85, 0.6, 0.55) if era == 0 else Color(0.95, 0.85, 0.35, 0.8)
	for t: Vector2i in p["roads"]:
		var av: bool = int(p["roads"][t]) >= 2
		_board.draw_colored_polygon(_diamond(t), road_col.darkened(0.25) if not av else Color("9ca3af"))
		_board.draw_colored_polygon(_diamond(t, 0.07 if not av else 0.04), road_col if not av else road_col.darkened(0.15))
	for t: Vector2i in p["roads"]:
		var c: Vector2 = _iso(Vector2(t) + Vector2(0.5, 0.5))
		var any: bool = false
		for d: Vector2i in DIRS:
			if p["roads"].has(t + d):
				any = true
				var e: Vector2 = _iso(Vector2(t) + Vector2(0.5, 0.5) + Vector2(d) * 0.5)
				if int(p["roads"][t]) >= 2:
					_board.draw_line(c, e, Color(0.85, 0.85, 0.8, 0.9), 2.2)
				elif era == 0:
					_board.draw_line(c, e, mark, 1.0)
				else:
					_board.draw_dashed_line(c, e, mark, 1.4, 4.0)
		if not any:
			_board.draw_circle(c, 2.0, mark)
	# Katman
	if overlay == "traffic":
		var tr: Dictionary = p.get("traffic", {})
		for t: Vector2i in p["roads"]:
			var cg: float = float(tr.get(t, 0.0))
			var col: Color = Color(0.2, 0.85, 0.35).lerp(Color(1.0, 0.85, 0.1), clampf(cg / 0.8, 0.0, 1.0))
			if cg > 0.8:
				col = Color(1.0, 0.85, 0.1).lerp(Color(0.9, 0.1, 0.1), clampf((cg - 0.8) / 0.6, 0.0, 1.0))
			_board.draw_colored_polygon(_diamond(t, 0.1), Color(col.r, col.g, col.b, 0.75))
	elif overlay != "":
		_draw_overlay(p)
	_draw_lines(p)
	# Önizleme
	if not _preview.is_empty():
		var pc: Color = Color(0.3, 1.0, 0.4, 0.45) if _preview_ok else Color(1.0, 0.3, 0.3, 0.45)
		if tool == "bulldoze":
			pc = Color(1.0, 0.45, 0.2, 0.45)
		for t: Vector2i in _preview:
			if CityPlanner.in_grid(t):
				_board.draw_colored_polygon(_diamond(t, 0.04), pc)
	elif CityPlanner.in_grid(_hover):
		var d2: PackedVector2Array = _diamond(_hover)
		d2.append(d2[0])
		_board.draw_polyline(d2, Color(1, 1, 1, 0.6), 1.5)
	# Seçili nesne
	if _selected_oid != 0 and p["objs"].has(_selected_oid):
		var o: Dictionary = p["objs"][_selected_oid]
		var d3: PackedVector2Array = _diamond(o["pos"], 0.0, int(o["size"]))
		d3.append(d3[0])
		_board.draw_polyline(d3, Color("fde047"), 2.5)
		var sv: String = String(CityPlanner.pdef(String(o["id"])).get("service", ""))
		if sv != "":
			_draw_radius(o, Color("fde047"))


func _draw_radius(o: Dictionary, col: Color) -> void:
	var d: Dictionary = CityPlanner.pdef(String(o["id"]))
	var r: float = float(d.get("radius", 0.0))
	var ctr: Vector2 = Vector2(o["pos"]) + Vector2(o["size"], o["size"]) * 0.5
	var pts: PackedVector2Array = []
	for i: int in 49:
		var a: float = TAU * i / 48.0
		pts.append(_iso(ctr + Vector2(cos(a), sin(a)) * r))
	_board.draw_polyline(pts, col, 2.0)


func _draw_overlay(p: Dictionary) -> void:
	for oid: int in p["objs"]:
		var o: Dictionary = p["objs"][oid]
		if o["kind"] == "b":
			var sv: String = String(CityPlanner.pdef(String(o["id"])).get("service", ""))
			if sv == overlay and o["done"]:
				_draw_radius(o, Color(0.4, 0.8, 1.0, 0.9))
			if overlay == "transit" and CityPlanner.pdef(String(o["id"])).has("transit"):
				_draw_radius(o, CityPlanner.LINE_KINDS[CityPlanner.pdef(String(o["id"]))["transit"]]["color"])
			continue
		var col: Color = _overlay_color(o)
		if col.a > 0.0:
			_board.draw_colored_polygon(_diamond(o["pos"], 0.0), Color(col.r, col.g, col.b, 0.55))


## Katman rengi (alfa 0 = bu nesne için renk yok).
func _overlay_color(o: Dictionary) -> Color:
	if overlay == "" or o["kind"] != "z":
		return Color(0, 0, 0, 0)
	match overlay:
		"traffic":
			return Color(0, 0, 0, 0)
		"transit":
			var ts: float = float(o.get("ts", 0.0))
			return Color(1.0, 0.3, 0.25) if ts <= 0.0 else Color(0.5, 0.8, 1.0).lerp(Color(0.2, 0.4, 1.0), ts)
		"lv":
			return Color(1.0, 0.3, 0.25).lerp(Color(0.3, 1.0, 0.45), float(o.get("lv", 0.0)))
		"pollution":
			return Color(0.4, 1.0, 0.5).lerp(Color(0.55, 0.3, 0.05), clampf(float(o.get("pol", 0.0)) * 2.0, 0.0, 1.0))
		_:
			if o["id"] != "r":
				return Color(0, 0, 0, 0)
			return Color(0.3, 1.0, 0.45) if (o.get("cov", []) as Array).has(overlay) else Color(1.0, 0.3, 0.25)


func _apply_tint() -> void:
	var p: Dictionary = CityPlanner.plan_of(city_id)
	for oid: int in _sprites:
		if not p.get("objs", {}).has(oid):
			continue
		var o: Dictionary = p["objs"][oid]
		var spr: Sprite2D = _sprites[oid]
		var col: Color = _overlay_color(o)
		if overlay != "" and col.a > 0.0:
			spr.modulate = Color(1, 1, 1).lerp(col, 0.75)
		elif overlay != "":
			spr.modulate = Color(0.55, 0.55, 0.6, 0.8)
		else:
			spr.modulate = Color(1, 1, 1, 1) if o["done"] else Color(1.0, 0.8, 0.55, 0.5)


func _tex(name: String) -> Texture2D:
	if not _tex_cache.has(name):
		var path: String = "res://assets/plan/%s.png" % name
		_tex_cache[name] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[name]


func _sprite_name(o: Dictionary) -> String:
	if o["kind"] == "z":
		var k: String = { "r": "res", "c": "com", "i": "ind" }[o["id"]]
		return "p_%s%d_%d" % [k, int(o["level"]), int(o["var"]) % (3 if k == "res" else 2)]
	return "p_" + String(o["id"])


func _setup_sprite(spr: Sprite2D, name: String, pos: Vector2i, size: int) -> void:
	spr.texture = _tex(name)
	var m: Dictionary = Art.meta(name)
	var ppm: float = float(m.get("px_per_m", 12.0))
	spr.scale = Vector2.ONE * TILE_PPM / ppm
	spr.offset = Art.ground_offset(name)
	spr.position = _iso(Vector2(pos) + Vector2(size, size) * 0.5)


func _rebuild_sprites() -> void:
	var p: Dictionary = CityPlanner.plan_of(city_id)
	for oid: int in _sprites.keys():
		if not p.get("objs", {}).has(oid):
			(_sprites[oid] as Node).queue_free()
			_sprites.erase(oid)
	if p.is_empty():
		return
	for oid: int in p["objs"]:
		var o: Dictionary = p["objs"][oid]
		var spr: Sprite2D = _sprites.get(oid)
		if spr == null:
			spr = Sprite2D.new()
			_objs.add_child(spr)
			_sprites[oid] = spr
		_setup_sprite(spr, _sprite_name(o), o["pos"], int(o["size"]))
	_apply_tint()


# --- Arayüz -------------------------------------------------------------------------------

func _build_hud() -> void:
	# Sol üst: istatistik kartı
	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.box(Color(0.05, 0.07, 0.1, 0.93), 10, UITheme.BORDER, 1, 12, 10))
	card.position = Vector2(10, 58)
	card.custom_minimum_size = Vector2(330, 0)
	add_child(card)
	_stats_box = VBoxContainer.new()
	_stats_box.add_theme_constant_override("separation", 6)
	card.add_child(_stats_box)
	# Sağ üst: katman seçici
	var ov: PanelContainer = PanelContainer.new()
	ov.add_theme_stylebox_override("panel", UITheme.box(Color(0.05, 0.07, 0.1, 0.9), 10, UITheme.BORDER, 1, 8, 6))
	ov.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	ov.position = Vector2(-10, 58)
	ov.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(ov)
	var ovv: VBoxContainer = VBoxContainer.new()
	ov.add_child(ovv)
	UIKit.label(ovv, "BİLGİ KATMANI", 11, UIKit.DIM)
	var ovg: GridContainer = GridContainer.new()
	ovg.columns = 2
	ovv.add_child(ovg)
	var grp: ButtonGroup = ButtonGroup.new()
	for o: Array in OVERLAYS:
		var b: Button = Button.new()
		b.text = String(o[1])
		b.toggle_mode = true
		b.button_group = grp
		b.button_pressed = o[0] == ""
		b.add_theme_font_size_override("font_size", 12)
		var key: String = o[0]
		b.pressed.connect(func() -> void:
			overlay = key
			_apply_tint()
			_board.queue_redraw())
		ovg.add_child(b)
	# Alt: araç çubuğu
	var bar: PanelContainer = PanelContainer.new()
	bar.add_theme_stylebox_override("panel", UITheme.box(Color(0.05, 0.07, 0.1, 0.95), 12, UITheme.BORDER, 1, 10, 8))
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 10
	bar.offset_right = -10
	bar.offset_bottom = -8
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(bar)
	_tool_box = VBoxContainer.new()
	_tool_box.add_theme_constant_override("separation", 6)
	bar.add_child(_tool_box)
	var cats: Array = []
	for c: Array in CATEGORIES:
		cats.append(c[0])
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	_tool_box.add_child(top)
	var seg: HBoxContainer = UIKit.segmented(top, cats, 0, func(i: int) -> void: _show_category(i))
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.button(top, "✕ Aracı bırak", func() -> String:
		_set_tool("")
		return "", "Sağ tık veya Esc")
	UIKit.button(top, "← Dünya haritası", func() -> String:
		close()
		return "", "Esc")
	_items = GridContainer.new()
	_items.columns = 9
	_items.add_theme_constant_override("h_separation", 5)
	_items.add_theme_constant_override("v_separation", 5)
	_tool_box.add_child(_items)
	# Fare ipucu
	_tip = Label.new()
	_tip.add_theme_font_size_override("font_size", 13)
	_tip.add_theme_color_override("font_outline_color", Color.BLACK)
	_tip.add_theme_constant_override("outline_size", 4)
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tip)
	# Seçili nesne kartı
	_sel_card = PanelContainer.new()
	_sel_card.add_theme_stylebox_override("panel", UITheme.box(Color(0.05, 0.07, 0.1, 0.95), 10, Color("fde047"), 1, 12, 10))
	_sel_card.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_sel_card.offset_left = -300
	_sel_card.offset_right = -10
	_sel_card.offset_top = 290
	_sel_card.offset_bottom = -190
	_sel_card.visible = false
	add_child(_sel_card)
	_info_box = VBoxContainer.new()
	_sel_card.add_child(_info_box)


func _show_category(i: int) -> void:
	_cat = i
	UIKit.clear(_items)
	_tiles.clear()
	for key: String in CATEGORIES[i][1]:
		_tool_tile(key)
	UIKit.refresh_tiles(_tiles)


func _tool_tile(key: String) -> void:
	var title: String
	var sub: String
	var tip: String
	var icon_tex: Texture2D
	var check: Callable
	if key.begins_with("b:"):
		var bid: String = key.substr(2)
		var d: Dictionary = GameManager.buildings[bid]
		title = d["name"]
		sub = "%d san. %d alt." % [int(d["cost"]["industry"]), int(d["cost"]["gold"])]
		var pd: Dictionary = d.get("plan", {})
		tip = "%s\n%s\nAlan: %d×%d  •  %d ay" % [d["name"], d.get("description", ""), int(pd.get("size", 2)), int(pd.get("size", 2)), int(d["months"])]
		if float(pd.get("power", 0.0)) > 0.0:
			tip += "\nElektrik: +%d MW" % int(pd["power"])
		if float(pd.get("water", 0.0)) > 0.0:
			tip += "\nSu: +%d" % int(pd["water"])
		if pd.has("radius") and pd.has("service"):
			tip += "\nKapsama: %s, yarıçap %d" % [CityPlanner.SERVICE_NAMES.get(pd["service"], pd["service"]), int(pd["radius"])]
		if float(pd.get("upkeep", 0.0)) > 0.0:
			tip += "\nBakım: %.1f altın/ay" % float(pd["upkeep"])
		icon_tex = _tex("p_" + bid)
		check = func() -> String: return EconomyManager.can_build(city_id, bid)
	else:
		title = TOOLS[key][0]
		tip = TOOLS[key][1]
		sub = { "road": "2 altın/kare", "avenue": "6 altın/kare" }.get(key, "ücretsiz" if key.begins_with("zone") else "")
		icon_tex = _tex(String(TOOLS[key][2])) if TOOLS[key][2] != "" else null
		check = func() -> String: return ""
		if key == "avenue":
			check = func() -> String:
				return "" if TechManager.has(GameManager.PLAYER_ID, CityPlanner.AVENUE_TECH) else "Teknoloji: İçten Yanmalı Motor"
		elif key.begins_with("line:"):
			var lk: String = key.substr(5)
			title = CityPlanner.line_name(lk) + " hattı"
			sub = "%.2f altın/durak/ay" % float(CityPlanner.LINE_KINDS[lk]["stop_upkeep"])
			check = func() -> String:
				var pl: Dictionary = CityPlanner.plan_of(city_id)
				var n: int = 0
				for oid: int in pl.get("objs", {}):
					if CityPlanner.stop_kind(pl, oid) == lk:
						n += 1
				return "" if n >= 2 else "Önce 2 durak kur"
	var b: Button = Button.new()
	b.custom_minimum_size = Vector2(124, 78)
	b.toggle_mode = true
	b.button_pressed = tool == key
	b.tooltip_text = tip
	b.clip_contents = true
	_items.add_child(b)
	var v: VBoxContainer = VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var ic: TextureRect = TextureRect.new()
	ic.texture = icon_tex
	ic.custom_minimum_size = Vector2(0, 28)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(ic)
	if icon_tex == null:
		var sym: Label = UIKit.label(v, { "road": "═", "avenue": "☰", "dezone": "▢", "bulldoze": "⛏" }.get(key, "•"), 20)
		sym.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ic.queue_free()
	var t: Label = UIKit.label(v, title, 12)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var s: Label = UIKit.label(v, sub, 10, UIKit.DIM)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var r: Label = UIKit.label(v, "", 10, UIKit.BAD)
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	r.visible = false
	b.pressed.connect(func() -> void: _set_tool(key if tool != key else ""))
	_tiles.append({ "btn": b, "check": check, "reason": r, "title": t })


func _set_tool(t: String) -> void:
	tool = t
	_line_draft.clear()
	if t.begins_with("line:") or (t == "" and _selected_oid == 0):
		_show_lines()
	_preview.clear()
	_drag_from = Vector2i(-1, -1)
	_ghost.visible = false
	for e: Dictionary in _tiles:
		if is_instance_valid(e["btn"]):
			(e["btn"] as Button).set_pressed_no_signal(false)
	if t != "":
		for i: int in CATEGORIES[_cat][1].size():
			if CATEGORIES[_cat][1][i] == t and i < _tiles.size():
				(_tiles[i]["btn"] as Button).set_pressed_no_signal(true)
	_update_preview()
	_board.queue_redraw()


func _refresh_stats() -> void:
	if city_id < 0 or not EconomyManager.cities.has(city_id):
		return
	var c: Dictionary = EconomyManager.cities[city_id]
	var s: Dictionary = CityPlanner.stats(city_id)
	if s.is_empty():
		return
	UIKit.clear(_stats_box)
	var h: HBoxContainer = HBoxContainer.new()
	_stats_box.add_child(h)
	UIKit.icon(h, "b_market", 30)
	var tv: VBoxContainer = VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	h.add_child(tv)
	UIKit.label(tv, String(c["name"]), 20, UITheme.GOLD)
	UIKit.label(tv, "Şehir planı  •  %s" % GameManager.get_date_string(), 11, UIKit.DIM)
	var g: GridContainer = UIKit.grid(_stats_box, 2, 4)
	UIKit.stat(g, "r_manpower", "NÜFUS / KONUT", "%sK / %sK" % [UIKit.fmt(c["pop"] / 1000.0), UIKit.fmt(s["housing"] / 1000.0)],
		UIKit.BAD if c["pop"] > s["housing"] * 0.98 else Color.WHITE, "Konut kapasitesi nüfus tavanıdır.")
	UIKit.stat(g, "", "İŞÇİ / İŞ", "%sK / %sK" % [UIKit.fmt(s["workers"] / 1000.0), UIKit.fmt(s["jobs"] / 1000.0)],
		UIKit.WARN if s["staff"] < 0.95 else Color.WHITE, "İş yeri işçiden fazlaysa ticaret ve sanayi tam çalışmaz.")
	UIKit.stat(g, "", "ELEKTRİK (MW)", "%d / %d" % [roundi(s["power_sup"]), roundi(s["power_use"])],
		UIKit.GOOD if s["power_ok"] >= 1.0 else UIKit.BAD, "Üretim / tüketim. Yetersizse binalar gelişmez, mutluluk düşer.")
	UIKit.stat(g, "", "SU", "%d / %d" % [roundi(s["water_sup"]), roundi(s["water_use"])],
		UIKit.GOOD if s["water_ok"] >= 1.0 else UIKit.BAD, "Su kulesi kur.")
	UIKit.stat(g, "r_gold", "TİCARET GELİRİ", "+%.1f/ay" % s["gold"], UIKit.RES_COLORS["gold"])
	UIKit.stat(g, "r_industry", "SANAYİ BÖLGESİ", "+%.1f/ay" % s["industry"], UIKit.RES_COLORS["industry"])
	UIKit.bar_row(_stats_box, "Mutluluk", s["happiness"], UIKit.GOOD if s["happiness"] >= 0.45 else UIKit.BAD,
		"%d%%  (istikrar %+.1f)" % [roundi(s["happiness"] * 100.0), s["stability"]])
	UIKit.bar_row(_stats_box, "Arazi değeri", s["lv"], Color("a78bfa"), "%d%%" % roundi(s["lv"] * 100.0))
	var tr: float = float(s.get("traffic", 0.0))
	UIKit.bar_row(_stats_box, "Trafik", clampf(tr / 1.5, 0.0, 1.0),
		UIKit.GOOD if tr < 0.7 else (UIKit.WARN if tr < 1.0 else UIKit.BAD),
		"%s  (%d tıkalı yol)" % ["akıcı" if tr < 0.7 else ("yoğun" if tr < 1.0 else "SIKIŞIK"), int(s.get("jammed", 0))])
	UIKit.bar_row(_stats_box, "Toplu taşıma", float(s.get("transit_share", 0.0)), Color("38bdf8"),
		"%d%% yolculuk  •  %sK yolcu" % [roundi(float(s.get("transit_share", 0.0)) * 100.0), UIKit.fmt(float(s.get("riders", 0.0)) / 1000.0)])
	UIKit.kv(_stats_box, "Hizmet bakımı", "−%.1f altın/ay" % s["upkeep"], UIKit.BAD)
	UIKit.label(_stats_box, "TALEP", 11, UIKit.DIM)
	for z: Array in [["r", "Konut"], ["c", "Ticaret"], ["i", "Sanayi"]]:
		var d: float = s["demand_" + z[0]]
		UIKit.bar_row(_stats_box, String(z[1]), (d + 1.0) * 0.5, CityPlanner.ZONES[z[0]]["color"] if d > 0.0 else UIKit.DIM,
			"%+d" % roundi(d * 100.0))
	var cov: Dictionary = s["coverage"]
	var chips: HFlowContainer = HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 4)
	_stats_box.add_child(chips)
	for sv: String in ["police", "fire", "health", "education", "park"]:
		var v: float = float(cov.get(sv, 0.0))
		UIKit.chip(chips, "%s %d%%" % [CityPlanner.SERVICE_NAMES[sv], roundi(v * 100.0)],
			UIKit.GOOD if v >= 0.7 else (UIKit.WARN if v >= 0.3 else UIKit.BAD), "Konutların bu hizmetle kapsanan oranı")
	if _selected_oid != 0:
		_show_selected()


func _show_selected() -> void:
	var p: Dictionary = CityPlanner.plan_of(city_id)
	if not p.get("objs", {}).has(_selected_oid):
		_selected_oid = 0
		_sel_card.visible = false
		return
	var o: Dictionary = p["objs"][_selected_oid]
	UIKit.clear(_info_box)
	_sel_card.visible = true
	if o["kind"] == "z":
		var names: Dictionary = { "r": ["Ev", "Apartman", "Konut kulesi"], "c": ["Dükkân", "Ofis binası", "İş merkezi"], "i": ["Atölye", "Fabrika", "Modern tesis"] }
		UIKit.label(_info_box, "%s  (seviye %d)" % [names[o["id"]][int(o["level"]) - 1], int(o["level"])], 17, CityPlanner.ZONES[o["id"]]["color"])
		UIKit.label(_info_box, String(CityPlanner.ZONES[o["id"]]["name"]) + " bölgesi", 12, UIKit.DIM)
		UIKit.bar_row(_info_box, "Arazi değeri", float(o.get("lv", 0.0)), Color("a78bfa"), "%d%%" % roundi(float(o.get("lv", 0.0)) * 100.0))
		UIKit.bar_row(_info_box, "Kirlilik", float(o.get("pol", 0.0)), Color("a16207"), "%d%%" % roundi(float(o.get("pol", 0.0)) * 100.0))
		var have: Array = o.get("cov", [])
		var chips: HFlowContainer = HFlowContainer.new()
		_info_box.add_child(chips)
		for sv: String in ["police", "fire", "health", "education", "park"]:
			UIKit.chip(chips, ("✔ " if have.has(sv) else "✗ ") + String(CityPlanner.SERVICE_NAMES[sv]), UIKit.GOOD if have.has(sv) else UIKit.BAD)
		var need: String = ""
		if int(o["level"]) == 1:
			need = "Gelişmek için: arazi değeri %45+, yeterli elektrik ve su."
		elif int(o["level"]) == 2:
			need = "Gelişmek için: arazi değeri %70+ ve Soğuk Savaş çağı (1955)."
		if need != "":
			UIKit.hint(_info_box, need)
	else:
		var bid: String = o["id"]
		var nm: String = "Belediye Binası" if bid == "townhall" else String(GameManager.buildings[bid]["name"])
		UIKit.label(_info_box, nm, 17, UITheme.GOLD)
		if not o["done"]:
			UIKit.label(_info_box, "İnşaat sürüyor…", 13, UIKit.WARN)
		if bid != "townhall":
			UIKit.hint(_info_box, String(GameManager.buildings[bid].get("description", "")))
			var d: Dictionary = CityPlanner.pdef(bid)
			if d.has("service"):
				UIKit.kv(_info_box, "Kapsama", "%s • yarıçap %d" % [CityPlanner.SERVICE_NAMES.get(d["service"], ""), int(d.get("radius", 0))])
			if float(d.get("power", 0.0)) != 0.0:
				UIKit.kv(_info_box, "Elektrik", "%+d MW" % int(d["power"]))
		else:
			UIKit.hint(_info_box, "Şehrin merkezi. Küçük bir jeneratör ve su deposu var (+4 MW, +4 su).")
	var sk: String = CityPlanner.stop_kind(p, _selected_oid)
	if sk != "":
		var any: bool = false
		for i: int in p.get("lines", []).size():
			var ln: Dictionary = p["lines"][i]
			if (ln["stops"] as Array).has(_selected_oid):
				_line_row(i, ln)
				any = true
		if not any:
			UIKit.hint(_info_box, "Bu durak henüz bir hatta değil. Ulaşım sekmesinden hat aracını seçip durakları sırayla tıkla.")
	if o["id"] != "townhall":
		UIKit.button(_info_box, "Yık", func() -> String:
			CityPlanner.bulldoze(city_id, [o["pos"]] as Array[Vector2i])
			_selected_oid = 0
			_sel_card.visible = false
			return "")


# --- Giriş ----------------------------------------------------------------------------------

func _on_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		if _panning:
			_board.position += ev.relative
			return
		var t: Vector2i = _tile_at(ev.position)
		_tip.position = ev.position + Vector2(18, 14)
		if t != _hover:
			_hover = t
			_update_preview()
			_board.queue_redraw()
	elif ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if mb.pressed:
				var z: float = clampf(_board.scale.x * (1.12 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.12), 0.3, 2.2)
				var before: Vector2 = (mb.position - _board.position) / _board.scale.x
				_board.scale = Vector2(z, z)
				_board.position = mb.position - before * z
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_panning = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed and tool.begins_with("line:") and _line_draft.size() >= 2:
				_finish_line()
			elif mb.pressed and tool != "":
				_set_tool("")
			else:
				_panning = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			var t: Vector2i = _tile_at(mb.position)
			if mb.pressed:
				if tool == "":
					_select_at(t)
				elif tool.begins_with("line:"):
					_line_click(t)
				elif tool.begins_with("b:"):
					_apply(t, t)
				else:
					_drag_from = t
					_update_preview()
			elif tool != "" and not tool.begins_with("b:") and not tool.begins_with("line:") and _drag_from != Vector2i(-1, -1):
				_apply(_drag_from, t)
				_drag_from = Vector2i(-1, -1)
				_update_preview()
			_board.queue_redraw()


func _unhandled_key_input(ev: InputEvent) -> void:
	if not visible or not (ev is InputEventKey and ev.pressed):
		return
	if (ev.keycode == KEY_ENTER or ev.keycode == KEY_KP_ENTER) and tool.begins_with("line:"):
		_finish_line()
		get_viewport().set_input_as_handled()
		return
	if ev.keycode == KEY_ESCAPE:
		if not _line_draft.is_empty():
			_line_draft.clear()
			_update_preview()
			_board.queue_redraw()
		elif tool != "":
			_set_tool("")
		else:
			close()
		get_viewport().set_input_as_handled()


func _select_at(t: Vector2i) -> void:
	var p: Dictionary = CityPlanner.plan_of(city_id)
	_selected_oid = int(p["occ"].get(t, 0))
	if _selected_oid == 0:
		_show_lines()
	else:
		_show_selected()


func _update_preview() -> void:
	_preview.clear()
	_preview_ok = true
	_ghost.visible = false
	_tip.text = ""
	if tool == "" or not CityPlanner.has_plan(city_id):
		return
	var p: Dictionary = CityPlanner.plan_of(city_id)
	if tool.begins_with("b:"):
		var bid: String = tool.substr(2)
		var size: int = int(CityPlanner.pdef(bid).get("size", 2))
		_preview = CityPlanner.footprint(_hover, size)
		var err: String = CityPlanner.can_place(city_id, bid, _hover)
		_preview_ok = err == ""
		_tip.text = err if err != "" else String(GameManager.buildings[bid]["name"])
		_setup_sprite(_ghost, "p_" + bid, _hover, size)
		_ghost.visible = true
		_ghost.modulate = Color(1, 1, 1, 0.6) if _preview_ok else Color(1, 0.5, 0.5, 0.5)
		return
	if tool.begins_with("line:"):
		_tip.text = "%s: %d durak seçildi%s" % [TOOLS[tool][0], _line_draft.size(),
			" — sağ tık/Enter ile tamamla" if _line_draft.size() >= 2 else " — durak tıkla"]
		return
	var a: Vector2i = _drag_from if _drag_from != Vector2i(-1, -1) else _hover
	if tool == "avenue":
		_preview = CityPlanner.road_path(a, _hover)
		var n2: int = 0
		for t: Vector2i in _preview:
			if p["roads"].has(t) and int(p["roads"][t]) < 2:
				n2 += 1
		_tip.text = "Bulvar: %d kare • %d altın" % [n2, roundi(n2 * CityPlanner.AVENUE_COST)]
		_preview_ok = n2 > 0 and EconomyManager.can_afford(GameManager.PLAYER_ID, { "gold": n2 * CityPlanner.AVENUE_COST })
	elif tool == "road":
		_preview = CityPlanner.road_path(a, _hover)
		var n: int = 0
		for t: Vector2i in _preview:
			if CityPlanner.in_grid(t) and not p["roads"].has(t) and not p["occ"].has(t) and not p["water"].has(t):
				n += 1
		_tip.text = "Yol: %d kare • %d altın" % [n, roundi(n * CityPlanner.ROAD_COST)]
		_preview_ok = EconomyManager.can_afford(GameManager.PLAYER_ID, { "gold": n * CityPlanner.ROAD_COST })
	else:
		_preview = CityPlanner.rect_tiles(a, _hover)
		_tip.text = "%s: %d kare" % [TOOLS[tool][0], _preview.size()]


func _apply(a: Vector2i, b: Vector2i) -> void:
	var err: String = ""
	match tool:
		"road":
			err = CityPlanner.build_roads(city_id, CityPlanner.road_path(a, b))
		"avenue":
			err = CityPlanner.upgrade_roads(city_id, CityPlanner.road_path(a, b))
		"zone_r", "zone_c", "zone_i":
			if CityPlanner.zone(city_id, CityPlanner.rect_tiles(a, b), tool.substr(5)) == 0:
				err = "Bölgelenecek uygun kare yok (yola en fazla 3 kare uzak, boş alan)"
		"dezone":
			CityPlanner.zone(city_id, CityPlanner.rect_tiles(a, b), "")
		"bulldoze":
			CityPlanner.bulldoze(city_id, CityPlanner.rect_tiles(a, b))
		_:
			if tool.begins_with("b:"):
				err = EconomyManager.start_build(city_id, tool.substr(2), a)
				if err == "":
					GameManager.notify("%s inşaatı başladı." % GameManager.buildings[tool.substr(2)]["name"], "good")
	if err != "":
		GameManager.notify(err, "bad")


func _process(delta: float) -> void:
	if not visible:
		return
	var pan: Vector2 = Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		pan.x += 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		pan.x -= 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		pan.y += 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		pan.y -= 1
	_board.position += pan * 700.0 * delta
	_anim.queue_redraw()
	_timer += delta
	if _timer > 0.6:
		_timer = 0.0
		_refresh_stats()
		UIKit.refresh_tiles(_tiles)


# --- Toplu taşıma -------------------------------------------------------------------------

func _line_click(t: Vector2i) -> void:
	var p: Dictionary = CityPlanner.plan_of(city_id)
	var oid: int = int(p["occ"].get(t, 0))
	var kind: String = tool.substr(5)
	if oid == 0 or CityPlanner.stop_kind(p, oid) != kind:
		GameManager.notify("Bir %s durağı/istasyonu tıkla" % CityPlanner.line_name(kind).to_lower(), "bad")
		return
	if not _line_draft.is_empty() and _line_draft[-1] == oid:
		_line_draft.pop_back()
	elif _line_draft.has(oid):
		GameManager.notify("Bu durak zaten hatta", "bad")
	else:
		_line_draft.append(oid)
	_update_preview()
	_show_lines()


func _finish_line() -> void:
	var err: String = CityPlanner.add_line(city_id, tool.substr(5), _line_draft)
	if err != "":
		GameManager.notify(err, "bad")
		return
	GameManager.notify("Yeni hat açıldı (%d durak)." % _line_draft.size(), "good")
	_line_draft.clear()
	_update_preview()
	_show_lines()
	_board.queue_redraw()


func _line_row(i: int, ln: Dictionary) -> void:
	var col: Color = CityPlanner.LINE_COLORS[int(ln["color"]) % CityPlanner.LINE_COLORS.size()]
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	_info_box.add_child(h)
	var sw: ColorRect = ColorRect.new()
	sw.color = col
	sw.custom_minimum_size = Vector2(10, 10)
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(sw)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	UIKit.label(v, "%s  •  %d durak" % [ln["name"], (ln["stops"] as Array).size()], 13, col)
	var prob: String = CityPlanner.line_problem(city_id, ln)
	UIKit.label(v, "Çalışıyor" if prob == "" else prob, 11, UIKit.GOOD if prob == "" else UIKit.BAD)
	UIKit.button(h, "Sil", func() -> String:
		CityPlanner.remove_line(city_id, i)
		_show_lines()
		return "", "Hattı kaldır")


func _show_lines() -> void:
	var p: Dictionary = CityPlanner.plan_of(city_id)
	if p.is_empty() or _info_box == null:
		return
	var lines: Array = p.get("lines", [])
	if lines.is_empty() and not tool.begins_with("line:"):
		_sel_card.visible = false
		return
	UIKit.clear(_info_box)
	_sel_card.visible = true
	UIKit.label(_info_box, "TOPLU TAŞIMA HATLARI", 12, UIKit.DIM)
	for i: int in lines.size():
		_line_row(i, lines[i])
	if tool.begins_with("line:"):
		UIKit.hint(_info_box, "Durakları sırayla tıkla (son durağa tekrar tıklamak geri alır). Sağ tık veya Enter: hattı tamamla. Esc: seçimi temizle.")
		if _line_draft.size() >= 2:
			UIKit.button(_info_box, "✔ Hattı tamamla (%d durak)" % _line_draft.size(), func() -> String:
				_finish_line()
				return "")


func _line_color(ln: Dictionary) -> Color:
	return CityPlanner.LINE_COLORS[int(ln["color"]) % CityPlanner.LINE_COLORS.size()]


## Hat güzergâhları ve durak işaretleri (zemin katmanı).
func _draw_lines(p: Dictionary) -> void:
	for ln: Dictionary in p.get("lines", []):
		var pts: Array = ln.get("path", [])
		if pts.size() < 2:
			continue
		var col: Color = _line_color(ln)
		var active: bool = CityPlanner.line_active(p, ln)
		if not active:
			col = col.darkened(0.45)
		var poly: PackedVector2Array = []
		for q: Vector2 in pts:
			poly.append(_iso(q))
		match String(ln["kind"]):
			"metro":
				for i: int in poly.size() - 1:
					_board.draw_dashed_line(poly[i], poly[i + 1], Color(col.r, col.g, col.b, 0.85), 4.0, 10.0)
			"rail":
				_board.draw_polyline(poly, Color("4b3a2a"), 7.0)
				_board.draw_polyline(poly, Color("c0c4c8"), 3.0)
				for i: int in poly.size() - 1:
					_board.draw_dashed_line(poly[i], poly[i + 1], Color("3f2d1e"), 7.0, 3.0)
				_board.draw_polyline(poly, Color(col.r, col.g, col.b, 0.8), 1.5)
			_:
				_board.draw_polyline(poly, Color(col.r, col.g, col.b, 0.8), 3.0)
		for soid: int in ln["stops"]:
			if p["objs"].has(soid):
				var o: Dictionary = p["objs"][soid]
				var c: Vector2 = _iso(Vector2(o["pos"]) + Vector2(o["size"], o["size"]) * 0.5)
				_board.draw_circle(c, 7.0, Color.WHITE)
				_board.draw_circle(c, 5.0, col)
	# Çizilmekte olan hat
	if tool.begins_with("line:") and not _line_draft.is_empty():
		var col2: Color = Color("fde047")
		var prev: Vector2 = Vector2.ZERO
		for i: int in _line_draft.size():
			var o: Dictionary = p["objs"].get(_line_draft[i], {})
			if o.is_empty():
				continue
			var c: Vector2 = _iso(Vector2(o["pos"]) + Vector2(o["size"], o["size"]) * 0.5)
			if i > 0:
				_board.draw_line(prev, c, col2, 3.0)
			_board.draw_circle(c, 8.0, col2)
			prev = c
		if CityPlanner.in_grid(_hover):
			_board.draw_dashed_line(prev, _iso(Vector2(_hover) + Vector2(0.5, 0.5)), Color(col2.r, col2.g, col2.b, 0.6), 2.0, 6.0)


## Hareketli araçlar: hatlardaki tramvay/otobüs, metro ve trenler; yollardaki arabalar.
func _draw_anim() -> void:
	var p: Dictionary = CityPlanner.plan_of(city_id)
	if p.is_empty():
		return
	var time: float = Time.get_ticks_msec() / 1000.0
	var era: int = TechManager.get_era_index()
	# Arabalar (trafik yoğunluğuna göre)
	var tr: Dictionary = p.get("traffic", {})
	for t: Vector2i in tr:
		var cg: float = float(tr[t])
		if cg < 0.12:
			continue
		var axis_x: bool = p["roads"].has(t + Vector2i(1, 0)) or p["roads"].has(t + Vector2i(-1, 0))
		var dir: Vector2 = Vector2(1, 0) if axis_x else Vector2(0, 1)
		var side: Vector2 = Vector2(0, 1) if axis_x else Vector2(1, 0)
		var n: int = mini(4, 1 + int(cg * 2.5))
		var speed: float = 0.6 / (1.0 + cg * cg * 2.0)
		var h: int = hash(t)
		for k: int in n:
			var lane: float = 1.0 if k % 2 == 0 else -1.0
			var f: float = fposmod(time * speed * lane + float((h >> (k * 3)) & 63) / 63.0 + k * 0.37, 1.0)
			var pos: Vector2 = Vector2(t) + Vector2(0.5, 0.5) + dir * (f - 0.5) + side * 0.17 * lane
			if era == 0 and k % 3 == 2:
				_vehicle(pos, dir, 0.22, 0.12, Color("6b4f2e"), 3.0)   # at arabası
			else:
				_vehicle(pos, dir, 0.24, 0.13, CAR_COLORS[(h + k) % CAR_COLORS.size()], 4.0)
	# Hat araçları
	for ln: Dictionary in p.get("lines", []):
		if not CityPlanner.line_active(p, ln):
			continue
		var pts: Array = ln.get("path", [])
		if pts.size() < 2:
			continue
		var cum: Array[float] = [0.0]
		for i: int in range(1, pts.size()):
			cum.append(cum[-1] + (pts[i] as Vector2).distance_to(pts[i - 1]))
		var total: float = cum[-1]
		if total <= 0.01:
			continue
		var kind: String = ln["kind"]
		var col: Color = _line_color(ln)
		var nveh: int = clampi(int(total / 7.0) + 1, 1, 6)
		var spd: float = { "tram": 1.2, "metro": 3.0, "rail": 2.4 }[kind]
		for k: int in nveh:
			var d: float = fposmod(time * spd + total * 2.0 * k / nveh, total * 2.0)
			var fwd: bool = d <= total
			var x: float = d if fwd else total * 2.0 - d
			var cars: int = 1 if kind == "tram" else 3
			for car: int in cars:
				var xx: float = clampf(x - car * 0.55 * (1.0 if fwd else -1.0), 0.0, total)
				var seg: int = 1
				while seg < cum.size() - 1 and cum[seg] < xx:
					seg += 1
				var a: Vector2 = pts[seg - 1]
				var b: Vector2 = pts[seg]
				var sl: float = maxf(0.001, cum[seg] - cum[seg - 1])
				var pos: Vector2 = a.lerp(b, clampf((xx - cum[seg - 1]) / sl, 0.0, 1.0))
				var dv: Vector2 = (b - a).normalized()
				match kind:
					"metro":
						_vehicle(pos, dv, 0.5, 0.2, Color(col.r, col.g, col.b, 0.55), 3.0)
					"rail":
						_vehicle(pos, dv, 0.5, 0.22, Color("e5e7eb") if car > 0 else col, 6.0)
					_:
						if era >= 1:
							_vehicle(pos + Vector2(-dv.y, dv.x) * 0.1, dv, 0.45, 0.2, col, 7.0)   # otobüs
						else:
							_vehicle(pos, dv, 0.55, 0.2, Color("d6b25e").lerp(col, 0.4), 7.0)   # tramvay


## İzometrik küçük kutu: zemin konumu (kare), yön, uzunluk/genişlik (kare), yükseklik (px).
func _vehicle(pos: Vector2, dir: Vector2, length: float, width: float, col: Color, height: float) -> void:
	var f: Vector2 = dir * length * 0.5
	var s: Vector2 = Vector2(-dir.y, dir.x) * width * 0.5
	var base: PackedVector2Array = [_iso(pos - f - s), _iso(pos + f - s), _iso(pos + f + s), _iso(pos - f + s)]
	var up: Vector2 = Vector2(0, -height)
	var top: PackedVector2Array = []
	for q: Vector2 in base:
		top.append(q + up)
	_anim.draw_colored_polygon(base, Color(0, 0, 0, 0.25 * col.a))
	# Yan yüzler (ekrana bakan iki yüz)
	for i: int in 4:
		var a: Vector2 = base[i]
		var b: Vector2 = base[(i + 1) % 4]
		if (a.y + b.y) * 0.5 >= _iso(pos).y - 0.01:
			_anim.draw_colored_polygon(PackedVector2Array([a, b, b + up, a + up]), col.darkened(0.3))
	_anim.draw_colored_polygon(top, col.lightened(0.1))
