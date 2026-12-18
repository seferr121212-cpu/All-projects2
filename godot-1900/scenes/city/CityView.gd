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
	["Yollar & Bölgeler", ["road", "avenue", "highway", "zone_r", "zone_c", "zone_i", "dezone", "bulldoze"]],
	["Hizmetler", ["b:police", "b:fire_station", "b:school", "b:hospital", "b:park", "b:university", "b:barracks"]],
	["Ulaşım", ["b:tram_stop", "b:transit_depot", "b:metro_station", "b:train_station", "b:ferry_pier", "b:airport", "b:parking_lot", "b:parking_garage"]],
	["Hatlar", ["line:tram", "line:metro", "line:rail", "line:ferry"]],
	["Çöp & Afet", ["b:landfill", "b:incinerator", "b:recycling", "b:cemetery", "b:crematorium", "b:disaster_center"]],
	["Semtler", ["district", "undistrict"]],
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
	"highway": ["Otoyol", "Sürükleyerek otoyol çiz (kare başı 16 altın, Lojistik). Çok yüksek kapasite, uzun yolculukları üstlenir; binalara erişim vermez, sokakla bağla. Harita kenarına ulaşırsa bölgesel ticaret +%10. Yanındaki konutlarda gürültü.", ""],
	"line:tram": ["Tramvay / otobüs hattı", "Durakları sırayla tıkla; sağ tık veya Enter ile hattı tamamla. Yollar üzerinden gider, depo gerekir.", "p_tram_stop"],
	"line:metro": ["Metro hattı", "Metro istasyonlarını sırayla tıkla; yer altından gider, yollara yük bindirmez.", "p_metro_station"],
	"line:ferry": ["Vapur hattı", "İskeleleri sırayla tıkla; vapurlar deniz üzerinden gider (kıyı şehri).", "p_ferry_pier"],
	"line:rail": ["Banliyö hattı", "Garları sırayla tıkla; geniş kapsama ve sanayiye yük taşımacılığı.", "p_train_station"],
	"district": ["Semt boya", "Sürükleyerek seçili semte kare ekle. Semtlere ayrı politika uygulanır (sağdaki semt listesi).", ""],
	"undistrict": ["Semtten çıkar", "Sürükleyerek kareleri semtlerden çıkar.", ""],
	"bulldoze": ["Buldozer", "Yol, bina ve bölge binalarını yıkar (ana binalar ekonomiden de düşer).", ""],
}
const OVERLAYS: Array = [["", "Normal"], ["lv", "Arazi değeri"], ["pollution", "Kirlilik"], ["police", "Güvenlik"],
	["fire", "İtfaiye"], ["health", "Sağlık"], ["education", "Eğitim"], ["park", "Park"],
	["traffic", "Trafik"], ["transit", "Toplu taşıma"], ["parking", "Otopark"], ["noise", "Gürültü"],
	["garbage", "Çöp"], ["death", "Cenaze"], ["disaster", "Afet"], ["district", "Semtler"]]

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
var _readonly: bool = false          # yabancı şehir: yalnız inceleme
var _seg: Control
var _drop_btn: Button
var _auto_btn: Button
var _ro_label: Label
var _tex_cache: Dictionary = {}
var _anim: Node2D
var _fx: Node2D
var _lots: Node2D
var _roads: Node2D
var _road_sig: String = ""
var _sand: Dictionary = {}
var _depth: Dictionary = {}
var _cv: CanvasItem                 # şu an çizilen katman
var _trees: Node2D
const MARGIN: int = 14              # ızgara çevresindeki kırsal alan (kare)
const GRASS_TINT: Color = Color(0.78, 0.95, 0.62)
var _district_sel: int = 0
var _line_draft: Array = []          # hat çizerken seçilen durak oid'leri
const CAR_COLORS: Array[Color] = [Color("e5e7eb"), Color("1f2937"), Color("b91c1c"), Color("1d4ed8"), Color("ca8a04"), Color("166534")]


func _ready() -> void:
	layer = 5
	_bg = ColorRect.new()
	_bg.color = Color("1e2a24")
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_bg.gui_input.connect(_on_input)
	add_child(_bg)
	_board = Node2D.new()
	_board.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_board.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_board.draw.connect(_draw_terrain)
	add_child(_board)
	_anim = Node2D.new()
	_anim.draw.connect(_draw_anim)
	_board.add_child(_anim)
	_lots = Node2D.new()
	_lots.draw.connect(_draw_board)
	_board.add_child(_lots)
	_board.move_child(_lots, 0)
	_roads = Node2D.new()
	_roads.draw.connect(_draw_roads)
	_board.add_child(_roads)
	_board.move_child(_roads, 1)
	_fx = Node2D.new()
	_fx.draw.connect(_draw_fx)
	_board.add_child(_fx)
	_objs = Node2D.new()
	_objs.y_sort_enabled = true
	_board.add_child(_objs)
	_trees = Node2D.new()
	_trees.y_sort_enabled = true
	_objs.add_child(_trees)
	_ghost = Sprite2D.new()
	_ghost.modulate = Color(1, 1, 1, 0.55)
	_ghost.z_index = 10
	_board.add_child(_ghost)
	var vig: TextureRect = TextureRect.new()
	var gt: GradientTexture2D = GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.05, 1.05)
	var g: Gradient = Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.set_color(1, Color(0.02, 0.04, 0.03, 0.55))
	g.add_point(0.55, Color(0, 0, 0, 0))
	gt.gradient = g
	gt.width = 256
	gt.height = 256
	vig.texture = gt
	vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vig)
	_build_hud()
	CityPlanner.plan_changed.connect(func(cid: int) -> void:
		if cid == city_id:
			_rebuild_sprites()
			_rebuild_trees(false)
			_lots.queue_redraw()
			_redraw_roads_if_changed()
			_fx.queue_redraw()
			_refresh_stats())
	MilitaryManager.city_captured.connect(func(cid: int, _n: int, _o: int) -> void:
		if cid == city_id and visible:
			if CityPlanner.has_plan(cid):
				open(cid)   # sahiplik değişti: düzenleme/inceleme kipini yenile
			else:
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
	_rebuild_trees(true)
	_board.queue_redraw()
	_lots.queue_redraw()
	_road_sig = ""
	_redraw_roads_if_changed()
	_fx.queue_redraw()
	_readonly = not CityPlanner.is_mine(cid)
	_seg.visible = not _readonly
	_items.visible = not _readonly
	_drop_btn.visible = not _readonly
	_auto_btn.visible = not _readonly
	_ro_label.visible = _readonly
	_ro_label.text = "🔍 Yabancı şehir • sahibi: %s — yalnız inceleme, yapay zekâ belediyesi yönetiyor" % DiplomacyManager.get_faction_name(CityPlanner.owner_of(cid))
	_update_auto_btn()
	_refresh_stats()
	_show_category(_cat)
	_show_lines()


func _update_auto_btn() -> void:
	var on: bool = CityPlanner.is_auto(city_id)
	_auto_btn.set_pressed_no_signal(on)
	_auto_btn.text = "🤖 Otomatik belediye: %s" % ("AÇIK" if on else "kapalı")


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

func _draw_terrain() -> void:
	var p: Dictionary = CityPlanner.plan_of(city_id)
	if p.is_empty():
		return
	_cv = _board
	_cache_coast(p)
	var n: int = CityPlanner.N
	var era: int = TechManager.get_era_index()
	var grass: Texture2D = _jpg("forrest_ground_01")
	var sand: Texture2D = _jpg("coast_sand_01")
	var fog: Color = _bg.color
	# Zemin: şehir ızgarası + çevresindeki kırsal alan (uzaklaştıkça sise karışır)
	for x: int in range(-MARGIN, n + MARGIN):
		for y: int in range(-MARGIN, n + MARGIN):
			var t: Vector2i = Vector2i(x, y)
			var ct: Vector2i = Vector2i(clampi(x, 0, n - 1), clampi(y, 0, n - 1))
			var out: float = float(maxi(maxi(-x, x - n + 1), maxi(-y, y - n + 1)))
			var fade: float = clampf(out / float(MARGIN), 0.0, 1.0)
			var h: float = float(hash(t) & 255) / 255.0
			if p["water"].has(ct):
				continue
			var col: Color = GRASS_TINT.lerp(GRASS_TINT.darkened(0.12), h * 0.6)
			var tex: Texture2D = grass
			if _sand.has(ct) and out < 1.0:
				tex = sand
				col = Color(1.0, 0.95, 0.85)
			col = col.lerp(fog, fade * fade * 0.85)
			_tex_quad(t, Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), col, tex, 0.25)
	# Su (kıyıya yakın açık, açıkta koyu; köpük çizgisi)
	for x: int in range(-MARGIN, n + MARGIN):
		for y: int in range(-MARGIN, n + MARGIN):
			var t: Vector2i = Vector2i(x, y)
			var ct: Vector2i = Vector2i(clampi(x, 0, n - 1), clampi(y, 0, n - 1))
			if not p["water"].has(ct):
				continue
			var out: float = float(maxi(maxi(-x, x - n + 1), maxi(-y, y - n + 1)))
			var depth: float = float(_depth.get(ct, 1.0))
			var col: Color = Color("3d8fb0").lerp(Color("1d5577"), depth).lerp(fog, clampf(out / float(MARGIN), 0.0, 1.0) * 0.8)
			_cv.draw_colored_polygon(_diamond(t), col)
			var hh: int = hash(t)
			if hh % 3 == 0:
				var c: Vector2 = _iso(Vector2(t) + Vector2(0.2 + float(hh & 7) / 14.0, 0.3 + float((hh >> 3) & 7) / 14.0))
				_cv.draw_line(c, c + Vector2(9, 0), Color(1, 1, 1, 0.18), 1.2)
			if out < 1.0:
				for d: Vector2i in DIRS:
					var nb: Vector2i = t + d
					if CityPlanner.in_grid(nb) and not p["water"].has(nb):
						var e: PackedVector2Array = _edge(t, d, 0.0)
						_cv.draw_line(e[0], e[1], Color(1, 1, 1, 0.55), 2.0)
						var e2: PackedVector2Array = _edge(t, d, 0.18)
						_cv.draw_line(e2[0], e2[1], Color(1, 1, 1, 0.18), 1.5)
func _draw_board() -> void:
	var p: Dictionary = CityPlanner.plan_of(city_id)
	if p.is_empty():
		return
	_cv = _lots
	var era: int = TechManager.get_era_index()
	var grass: Texture2D = _jpg("forrest_ground_01")
	# Parseller: dolu bölgeler ve bina alanları
	var lawn: Texture2D = grass
	var paving: Texture2D = _jpg("concrete_wall_007")
	var gravel: Texture2D = _jpg("dry_ground_01")
	for oid: int in p["objs"]:
		var o: Dictionary = p["objs"][oid]
		var sz: int = int(o["size"])
		var tex: Texture2D = paving
		var col: Color = Color(0.92, 0.9, 0.86)
		if o["kind"] == "z":
			match String(o["id"]):
				"r":
					tex = lawn
					col = GRASS_TINT.lightened(0.08) if int(o["level"]) == 1 else Color(0.85, 0.84, 0.8)
					if int(o["level"]) > 1:
						tex = paving
				"i":
					tex = gravel
					col = Color(0.75, 0.74, 0.72)
		elif o["id"] in ["park", "farm", "solar_farm"]:
			tex = lawn
			col = GRASS_TINT.lightened(0.12)
		var a: Vector2 = Vector2(o["pos"])
		var q: PackedVector2Array = [_iso(a + Vector2(0.04, 0.04)), _iso(a + Vector2(sz - 0.04, 0.04)), _iso(a + Vector2(sz - 0.04, sz - 0.04)), _iso(a + Vector2(0.04, sz - 0.04))]
		_cv.draw_colored_polygon(q, col, _uvs(q, a, 0.25, sz), tex)
		q.append(q[0])
		_cv.draw_polyline(q, Color(0, 0, 0, 0.18), 1.0)
	# Boş bölgeler: hafif renk + kesikli sınır
	for t: Vector2i in p["zones"]:
		if p["occ"].has(t):
			continue
		var zc: Color = CityPlanner.ZONES[p["zones"][t]]["color"]
		_cv.draw_colored_polygon(_diamond(t, 0.1), Color(zc.r, zc.g, zc.b, 0.16))
		var d: PackedVector2Array = _diamond(t, 0.1)
		for k: int in 4:
			_cv.draw_dashed_line(d[k], d[(k + 1) % 4], Color(zc.r, zc.g, zc.b, 0.75), 1.2, 3.0)


## Yollar: doku, kaldırım, şerit çizgileri, yaya geçitleri; kenardaki yollar haritadan dışarı uzar.
func _draw_roads() -> void:
	var p: Dictionary = CityPlanner.plan_of(city_id)
	if p.is_empty():
		return
	_cv = _roads
	var era: int = TechManager.get_era_index()
	var n: int = CityPlanner.N
	var asphalt: Texture2D = _jpg("asphalt_04")
	var dirt: Texture2D = _jpg("coast_sand_01")
	var walk: Texture2D = _jpg("concrete_wall_007")
	var fog: Color = _bg.color
	var tiles: Dictionary = {}
	for t: Vector2i in p["roads"]:
		tiles[t] = int(p["roads"][t])
		# Kenara değen yollar şehir dışına (gri tonla sise doğru) devam eder.
		for d: Vector2i in DIRS:
			var nb: Vector2i = t + d
			if not CityPlanner.in_grid(nb) and not p["water"].has(t):
				for k: int in MARGIN:
					tiles[nb + d * k] = int(p["roads"][t])
	for t: Vector2i in tiles:
		var lvl: int = tiles[t]
		var out: float = float(maxi(maxi(-t.x, t.x - n + 1), maxi(-t.y, t.y - n + 1)))
		var fade: float = clampf(out / float(MARGIN), 0.0, 1.0)
		var conn: Array[Vector2i] = []
		for d: Vector2i in DIRS:
			if tiles.has(t + d):
				conn.append(d)
		if era == 0 and lvl < 2:
			_tex_quad(t, Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Color(0.78, 0.68, 0.55).lerp(fog, fade * 0.8), dirt, 0.25)
			for d: Vector2i in DIRS:
				if not conn.has(d):
					var e: PackedVector2Array = _edge(t, d, 0.03)
					_cv.draw_line(e[0], e[1], Color(0.3, 0.38, 0.2, 0.5 * (1.0 - fade)), 2.0)
			continue
		var acol: Color = Color(0.55, 0.56, 0.58).lerp(fog, fade * 0.8)
		if lvl == 3:
			_draw_highway_tile(t, tiles, Color(0.42, 0.43, 0.45).lerp(fog, fade * 0.8), asphalt, fade)
			continue
		_tex_quad(t, Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), acol, asphalt, 0.5)
		# Kaldırımlar (yolu olmayan kenarlarda)
		var sw: float = 0.13 if lvl < 2 else 0.08
		for d: Vector2i in DIRS:
			if conn.has(d):
				continue
			var a: Vector2
			var b: Vector2
			var c: Vector2
			var e: Vector2
			match d:
				Vector2i(-1, 0):
					a = Vector2(0, 0); b = Vector2(0, 1); c = Vector2(sw, 1); e = Vector2(sw, 0)
				Vector2i(1, 0):
					a = Vector2(1, 0); b = Vector2(1, 1); c = Vector2(1 - sw, 1); e = Vector2(1 - sw, 0)
				Vector2i(0, -1):
					a = Vector2(0, 0); b = Vector2(1, 0); c = Vector2(1, sw); e = Vector2(0, sw)
				_:
					a = Vector2(0, 1); b = Vector2(1, 1); c = Vector2(1, 1 - sw); e = Vector2(0, 1 - sw)
			_tex_quad(t, a, b, c, e, Color(0.88, 0.87, 0.84).lerp(fog, fade * 0.8), walk, 0.5)
			var tt: Vector2 = Vector2(t)
			_cv.draw_line(_iso(tt + c), _iso(tt + e), Color(0.35, 0.35, 0.36, 0.7 * (1.0 - fade)), 1.0)
		if fade > 0.6:
			continue
		var ctr: Vector2 = Vector2(t) + Vector2(0.5, 0.5)
		var straight: bool = conn.size() == 2 and conn[0] == -conn[1]
		if conn.size() >= 3:
			# Kavşak: yaya geçitleri
			for d: Vector2i in conn:
				var dv: Vector2 = Vector2(d)
				var side: Vector2 = Vector2(-dv.y, dv.x)
				for k: int in 5:
					var off: float = -0.32 + k * 0.16
					var p0: Vector2 = ctr + dv * 0.36 + side * off
					_cv.draw_line(_iso(p0 - dv * 0.06), _iso(p0 + dv * 0.06), Color(0.95, 0.95, 0.92, 0.85), 2.0)
		elif straight or conn.size() == 1:
			var dv2: Vector2 = Vector2(conn[0])
			if lvl >= 2:
				# Bulvar: yeşil orta refüj + şerit çizgileri
				var side2: Vector2 = Vector2(-dv2.y, dv2.x)
				var m0: Vector2 = ctr - dv2 * 0.5
				var m1: Vector2 = ctr + dv2 * 0.5
				_cv.draw_colored_polygon(PackedVector2Array([_iso(m0 - side2 * 0.05), _iso(m1 - side2 * 0.05), _iso(m1 + side2 * 0.05), _iso(m0 + side2 * 0.05)]), Color("5a8a3a"))
				for so: float in [-0.25, 0.25]:
					_cv.draw_dashed_line(_iso(m0 + side2 * so), _iso(m1 + side2 * so), Color(1, 1, 1, 0.7), 1.0, 4.0)
			else:
				_cv.draw_dashed_line(_iso(ctr - dv2 * 0.5), _iso(ctr + dv2 * 0.5), Color(0.98, 0.85, 0.3, 0.85), 1.3, 5.0)
		elif conn.size() == 2:
			# Viraj: ince orta çizgi
			_cv.draw_line(_iso(ctr + Vector2(conn[0]) * 0.5), _iso(ctr), Color(0.98, 0.85, 0.3, 0.6), 1.2)
			_cv.draw_line(_iso(ctr), _iso(ctr + Vector2(conn[1]) * 0.5), Color(0.98, 0.85, 0.3, 0.6), 1.2)


## Otoyol karesi: koyu asfalt, kenarda bariyer, ortada beton refüj, iki şeritli çizgiler.
func _draw_highway_tile(t: Vector2i, tiles: Dictionary, col: Color, asphalt: Texture2D, fade: float) -> void:
	_tex_quad(t, Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), col, asphalt, 0.5)
	var tt: Vector2 = Vector2(t)
	var ctr: Vector2 = tt + Vector2(0.5, 0.5)
	var hw: Array[Vector2i] = []
	for d: Vector2i in DIRS:
		if int(tiles.get(t + d, 0)) == 3:
			hw.append(d)
	var a_l: float = 1.0 - fade
	# Bariyerler: otoyol ya da yol olmayan kenarlarda
	for d: Vector2i in DIRS:
		if tiles.has(t + d):
			continue
		var e: PackedVector2Array = _edge(t, d, 0.04)
		_cv.draw_line(e[0] + Vector2(0, -2), e[1] + Vector2(0, -2), Color(0.85, 0.86, 0.88, a_l), 2.0)
		_cv.draw_line(e[0], e[1], Color(0.25, 0.26, 0.28, 0.6 * a_l), 1.0)
	if fade > 0.6:
		return
	var axes: Array[Vector2] = []
	if hw.has(Vector2i(1, 0)) or hw.has(Vector2i(-1, 0)):
		axes.append(Vector2(1, 0))
	if hw.has(Vector2i(0, 1)) or hw.has(Vector2i(0, -1)):
		axes.append(Vector2(0, 1))
	if axes.is_empty():
		axes.append(Vector2(1, 0))
	if axes.size() == 2:
		# Kavşak (yonca): sarı çapraz tarama
		var q: PackedVector2Array = _diamond(t, 0.18)
		_cv.draw_colored_polygon(q, Color(0.36, 0.37, 0.39))
		for k: int in 4:
			var f: float = 0.25 + k * 0.17
			_cv.draw_line(_iso(tt + Vector2(f, 0.2)), _iso(tt + Vector2(0.2, f)), Color(0.95, 0.8, 0.2, 0.7), 1.2)
		return
	var dv: Vector2 = axes[0]
	var side: Vector2 = Vector2(-dv.y, dv.x)
	var m0: Vector2 = ctr - dv * 0.5
	var m1: Vector2 = ctr + dv * 0.5
	# Orta beton refüj (Jersey bariyer)
	var w: float = 0.045
	_cv.draw_colored_polygon(PackedVector2Array([_iso(m0 - side * w), _iso(m1 - side * w), _iso(m1 + side * w), _iso(m0 + side * w)]), Color(0.78, 0.77, 0.74))
	_cv.draw_line(_iso(m0) + Vector2(0, -2.5), _iso(m1) + Vector2(0, -2.5), Color(0.92, 0.91, 0.88), 1.5)
	# Şerit çizgileri: kenarda düz, aralarda kesikli
	for sgn: float in [-1.0, 1.0]:
		_cv.draw_line(_iso(m0 + side * 0.43 * sgn), _iso(m1 + side * 0.43 * sgn), Color(1, 1, 1, 0.75), 1.0)
		_cv.draw_dashed_line(_iso(m0 + side * 0.25 * sgn), _iso(m1 + side * 0.25 * sgn), Color(1, 1, 1, 0.7), 1.0, 4.0)
	# Sokak bağlantısı: rampa oku
	for d: Vector2i in DIRS:
		if tiles.has(t + d) and int(tiles[t + d]) != 3:
			var dd: Vector2 = Vector2(d)
			var p0: Vector2 = ctr + dd * 0.15
			var p1: Vector2 = ctr + dd * 0.42
			_cv.draw_line(_iso(p0), _iso(p1), Color(1, 1, 1, 0.8), 1.6)
			var sd: Vector2 = Vector2(-dd.y, dd.x)
			_cv.draw_line(_iso(p1), _iso(p1 - dd * 0.1 + sd * 0.08), Color(1, 1, 1, 0.8), 1.6)
			_cv.draw_line(_iso(p1), _iso(p1 - dd * 0.1 - sd * 0.08), Color(1, 1, 1, 0.8), 1.6)


## Önizleme, imleç, seçim ve bilgi katmanları (sık güncellenen üst katman).
func _draw_fx() -> void:
	var p: Dictionary = CityPlanner.plan_of(city_id)
	if p.is_empty():
		return
	_cv = _fx
	if overlay == "traffic":
		var tr: Dictionary = p.get("traffic", {})
		for t: Vector2i in p["roads"]:
			var cg: float = float(tr.get(t, 0.0))
			var col: Color = Color(0.2, 0.85, 0.35).lerp(Color(1.0, 0.85, 0.1), clampf(cg / 0.8, 0.0, 1.0))
			if cg > 0.8:
				col = Color(1.0, 0.85, 0.1).lerp(Color(0.9, 0.1, 0.1), clampf((cg - 0.8) / 0.6, 0.0, 1.0))
			_cv.draw_colored_polygon(_diamond(t, 0.06), Color(col.r, col.g, col.b, 0.8))
	elif overlay != "":
		_draw_overlay(p)
	_draw_disaster_ground(p)
	if overlay == "district" or tool == "district" or tool == "undistrict":
		_draw_districts(p)
	_draw_lines(p)
	_draw_draft(p)
	if not _preview.is_empty():
		var pc: Color = Color(0.3, 1.0, 0.4, 0.45) if _preview_ok else Color(1.0, 0.3, 0.3, 0.45)
		if tool == "bulldoze":
			pc = Color(1.0, 0.45, 0.2, 0.45)
		for t: Vector2i in _preview:
			if CityPlanner.in_grid(t):
				_cv.draw_colored_polygon(_diamond(t, 0.04), pc)
	elif CityPlanner.in_grid(_hover):
		var d2: PackedVector2Array = _diamond(_hover)
		d2.append(d2[0])
		_cv.draw_polyline(d2, Color(1, 1, 1, 0.7), 1.5)
	if _selected_oid != 0 and p["objs"].has(_selected_oid):
		var o: Dictionary = p["objs"][_selected_oid]
		var d3: PackedVector2Array = _diamond(o["pos"], 0.0, int(o["size"]))
		d3.append(d3[0])
		_cv.draw_polyline(d3, Color("fde047"), 2.5)
		var sv: String = String(CityPlanner.pdef(String(o["id"])).get("service", ""))
		if sv != "":
			_draw_radius(o, Color("fde047"))


# --- Semtler ve afetler (çizim) -------------------------------------------------------------

func _draw_districts(p: Dictionary) -> void:
	var ds: Array = p.get("districts", [])
	var dm: Dictionary = p.get("dmap", {})
	for t: Vector2i in dm:
		var i: int = int(dm[t])
		if i >= ds.size():
			continue
		var col: Color = CityPlanner.DISTRICT_COLORS[int(ds[i]["color"]) % CityPlanner.DISTRICT_COLORS.size()]
		_cv.draw_colored_polygon(_diamond(t, 0.0), Color(col.r, col.g, col.b, 0.28))
		# Semt sınırı: komşusu başka semtte olan kenarlar
		for d: Vector2i in DIRS:
			if int(dm.get(t + d, -1)) != i:
				var e: PackedVector2Array = _edge(t, d, 0.02)
				if e.size() >= 2:
					_cv.draw_line(e[0], e[1], Color(col.r, col.g, col.b, 0.95), 3.0)
	var font: Font = ThemeDB.fallback_font
	var centers: Dictionary = CityPlanner.district_centers(city_id)
	for i: int in centers:
		if i >= ds.size():
			continue
		var col2: Color = CityPlanner.DISTRICT_COLORS[int(ds[i]["color"]) % CityPlanner.DISTRICT_COLORS.size()]
		var at: Vector2 = _iso(centers[i])
		var nm: String = String(ds[i]["name"]).to_upper()
		var w: float = font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		_cv.draw_string_outline(font, at - Vector2(w * 0.5, -8), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(0, 0, 0, 0.75))
		_cv.draw_string(font, at - Vector2(w * 0.5, -8), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, col2.lightened(0.3))
		var pols: Array = ds[i]["policies"]
		if not pols.is_empty():
			var ic: String = ""
			for pol: String in pols:
				ic += String(CityPlanner.POLICIES[pol]["icon"])
			var w2: float = font.get_string_size(ic, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			_cv.draw_string(font, at - Vector2(w2 * 0.5, -30), ic, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)


## Enkaz, sel suyu ve kimyasal sızıntı (zemin).
func _draw_disaster_ground(p: Dictionary) -> void:
	for t: Vector2i in p.get("flood", {}):
		_cv.draw_colored_polygon(_diamond(t, 0.0), Color(0.25, 0.45, 0.75, 0.55))
	for t: Vector2i in p.get("spill", {}):
		_cv.draw_colored_polygon(_diamond(t, -0.6), Color(0.55, 0.85, 0.15, 0.35))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	for t: Vector2i in p.get("ruins", {}):
		_cv.draw_colored_polygon(_diamond(t, 0.06), Color(0.24, 0.21, 0.19, 0.95))
		rng.seed = t.x * 7919 + t.y * 104729
		for k: int in 9:
			var q: Vector2 = Vector2(t) + Vector2(rng.randf_range(0.15, 0.85), rng.randf_range(0.15, 0.85))
			var sp: Vector2 = _iso(q)
			var r: float = rng.randf_range(2.5, 6.0)
			_cv.draw_colored_polygon(PackedVector2Array([sp + Vector2(-r, 0), sp + Vector2(0, -r * 0.8), sp + Vector2(r, 0), sp + Vector2(0, r * 0.5)]),
				Color(0.45, 0.4, 0.36).darkened(rng.randf_range(0.0, 0.5)))
		var c0: Vector2 = _iso(Vector2(t) + Vector2(0.5, 0.5))
		_cv.draw_line(c0 + Vector2(-12, -3), c0 + Vector2(10, -9), Color(0.15, 0.1, 0.08), 2.5)
		_cv.draw_line(c0 + Vector2(-6, 4), c0 + Vector2(13, 1), Color(0.2, 0.14, 0.1), 2.0)


## Yanan binalar (alev, kıvılcım), enkaz dumanı, çöp torbaları; her karede.
func _draw_disaster_anim(p: Dictionary, time: float, vis: Rect2) -> void:
	for t: Vector2i in p.get("fires", {}):
		var c: Vector2 = _iso(Vector2(t) + Vector2(0.5, 0.5))
		if not vis.has_point(c):
			continue
		for k: int in 7:
			var ph: float = fmod(time * 1.6 + k * 0.37, 1.0)
			var x: float = sin(k * 2.1 + time * 3.0) * 10.0
			var h: float = ph * 46.0
			var r: float = (1.0 - ph) * 11.0 + 3.0
			var col: Color = Color(1.0, 0.85, 0.3).lerp(Color(0.9, 0.2, 0.05), ph)
			col.a = 0.9 * (1.0 - ph)
			_cv.draw_circle(c + Vector2(x, -h), r, col)
		for k2: int in 4:
			var ph2: float = fmod(time * 0.5 + k2 * 0.25, 1.0)
			_cv.draw_circle(c + Vector2(sin(k2 + time) * 14.0 + ph2 * 18.0, -50.0 - ph2 * 70.0), 8.0 + ph2 * 18.0,
				Color(0.15, 0.13, 0.12, 0.5 * (1.0 - ph2)))
	for t: Vector2i in p.get("ruins", {}):
		var c2: Vector2 = _iso(Vector2(t) + Vector2(0.5, 0.5))
		if not vis.has_point(c2):
			continue
		var ph3: float = fmod(time * 0.35 + (t.x * 13 + t.y * 7) * 0.1, 1.0)
		_cv.draw_circle(c2 + Vector2(ph3 * 10.0, -10.0 - ph3 * 50.0), 5.0 + ph3 * 12.0, Color(0.45, 0.43, 0.42, 0.35 * (1.0 - ph3)))
	if _board.scale.x < 0.45:
		return
	for oid: int in p["objs"]:
		var o: Dictionary = p["objs"][oid]
		if o["kind"] != "z" or float(o.get("trash", 0.0)) < CityPlanner.TRASH_BAD:
			continue
		var base: Vector2 = _iso(Vector2(o["pos"]) + Vector2(0.82, 0.55))
		if not vis.has_point(base):
			continue
		var n: int = clampi(int(float(o["trash"]) / 3.0), 1, 5)
		for k3: int in n:
			var bp: Vector2 = base + Vector2((k3 % 3) * 6.0 - 6.0, -(k3 / 3) * 5.0)
			_cv.draw_circle(bp, 4.2, Color(0.1, 0.1, 0.1))
			_cv.draw_circle(bp + Vector2(-1, -1), 3.2, Color(0.2, 0.22, 0.2))
		var fly: float = time * 4.0 + oid
		_cv.draw_circle(base + Vector2(sin(fly) * 7.0, -12.0 + cos(fly * 1.3) * 3.0), 1.2, Color(0, 0, 0, 0.8))


# --- Çizim yardımcıları -----------------------------------------------------------------

func _jpg(name: String) -> Texture2D:
	var key: String = "jpg:" + name
	if not _tex_cache.has(key):
		_tex_cache[key] = load("res://assets/textures/%s.jpg" % name)
	return _tex_cache[key]


## Kare içi dörtgen (kare-yerel köşeler 0..1), dünya ölçeğinde döşenen doku ile.
func _tex_quad(t: Vector2i, a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color, tex: Texture2D, k: float) -> void:
	var tt: Vector2 = Vector2(t)
	var pts: PackedVector2Array = [_iso(tt + a), _iso(tt + b), _iso(tt + c), _iso(tt + d)]
	var uv: PackedVector2Array = [(tt + a) * k, (tt + b) * k, (tt + c) * k, (tt + d) * k]
	_cv.draw_colored_polygon(pts, col, uv, tex)


func _uvs(q: PackedVector2Array, a: Vector2, k: float, sz: int) -> PackedVector2Array:
	return PackedVector2Array([a * k, (a + Vector2(sz, 0)) * k, (a + Vector2(sz, sz)) * k, (a + Vector2(0, sz)) * k])


## Kare kenarı (d yönündeki komşuya bakan), içeri doğru inset kadar kaydırılmış.
func _edge(t: Vector2i, d: Vector2i, inset: float) -> PackedVector2Array:
	var tt: Vector2 = Vector2(t)
	var a: Vector2
	var b: Vector2
	match d:
		Vector2i(-1, 0):
			a = Vector2(inset, 0); b = Vector2(inset, 1)
		Vector2i(1, 0):
			a = Vector2(1 - inset, 0); b = Vector2(1 - inset, 1)
		Vector2i(0, -1):
			a = Vector2(0, inset); b = Vector2(1, inset)
		_:
			a = Vector2(0, 1 - inset); b = Vector2(1, 1 - inset)
	return PackedVector2Array([_iso(tt + a), _iso(tt + b)])


func _near_water(p: Dictionary, t: Vector2i, r: int) -> bool:
	for dx: int in range(-r, r + 1):
		for dy: int in range(-r, r + 1):
			if p["water"].has(t + Vector2i(dx, dy)):
				return true
	return false


func _near_land(p: Dictionary, t: Vector2i, r: int) -> bool:
	for dx: int in range(-r, r + 1):
		for dy: int in range(-r, r + 1):
			var q: Vector2i = t + Vector2i(dx, dy)
			if CityPlanner.in_grid(q) and not p["water"].has(q):
				return true
	return false


func _draw_radius(o: Dictionary, col: Color) -> void:
	var d: Dictionary = CityPlanner.pdef(String(o["id"]))
	var r: float = float(d.get("radius", 0.0))
	var ctr: Vector2 = Vector2(o["pos"]) + Vector2(o["size"], o["size"]) * 0.5
	var pts: PackedVector2Array = []
	for i: int in 49:
		var a: float = TAU * i / 48.0
		pts.append(_iso(ctr + Vector2(cos(a), sin(a)) * r))
	_cv.draw_polyline(pts, col, 2.0)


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
			_cv.draw_colored_polygon(_diamond(o["pos"], 0.0), Color(col.r, col.g, col.b, 0.55))


## Katman rengi (alfa 0 = bu nesne için renk yok).
func _overlay_color(o: Dictionary) -> Color:
	if overlay == "" or o["kind"] != "z":
		return Color(0, 0, 0, 0)
	match overlay:
		"traffic":
			return Color(0, 0, 0, 0)
		"parking":
			if o["id"] != "c":
				return Color(0, 0, 0, 0)
			return Color(0.3, 1.0, 0.45) if o.get("park", false) else Color(1.0, 0.3, 0.25)
		"noise":
			return Color(1.0, 0.45, 0.2) if o.get("noise", false) else Color(0.3, 1.0, 0.45)
		"garbage":
			var tr: float = float(o.get("trash", 0.0))
			if tr >= CityPlanner.TRASH_BAD:
				return Color(0.9, 0.25, 0.2)
			return Color(1.0, 0.8, 0.25) if tr > 0.5 or not (o.get("cov", []) as Array).has("garbage") else Color(0.3, 1.0, 0.45)
		"death":
			if o["id"] != "r":
				return Color(0, 0, 0, 0)
			var dd: float = float(o.get("dead", 0.0))
			if dd >= CityPlanner.DEAD_BAD:
				return Color(0.9, 0.25, 0.2)
			return Color(1.0, 0.8, 0.25) if dd > 0.3 or not (o.get("cov", []) as Array).has("death") else Color(0.3, 1.0, 0.45)
		"disaster":
			return Color(0.3, 1.0, 0.45) if (o.get("cov", []) as Array).has("disaster") else Color(1.0, 0.45, 0.2)
		"district":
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
			_fx.queue_redraw())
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
	_seg = seg
	_ro_label = UIKit.label(top, "", 15, UITheme.GOLD)
	_ro_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_auto_btn = UIKit.button(top, "🤖 Otomatik belediye", func() -> String:
		CityPlanner.set_auto(city_id, not CityPlanner.is_auto(city_id))
		_update_auto_btn()
		if CityPlanner.is_auto(city_id):
			CityAI.manage(city_id)
		_show_lines()
		return "", "Açıkken bu şehri yapay zekâ belediyesi yönetir: elektrik/su, bölgeleme, yol, hizmet, trafik, toplu taşıma ve otopark kararlarını kendisi verir (kaynaklarından harcar). İstediğin zaman kapatıp elle devam edebilirsin.")
	_auto_btn.toggle_mode = true
	_drop_btn = UIKit.button(top, "✕ Aracı bırak", func() -> String:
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
	var isc: ScrollContainer = ScrollContainer.new()
	isc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sel_card.add_child(isc)
	_info_box = VBoxContainer.new()
	_info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	isc.add_child(_info_box)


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
		sub = { "road": "2 altın/kare", "avenue": "6 altın/kare", "highway": "16 altın/kare" }.get(key, "ücretsiz" if key.begins_with("zone") else "")
		icon_tex = _tex(String(TOOLS[key][2])) if TOOLS[key][2] != "" else null
		check = func() -> String: return ""
		if key == "avenue":
			check = func() -> String:
				return "" if TechManager.has(GameManager.PLAYER_ID, CityPlanner.AVENUE_TECH) else "Teknoloji: İçten Yanmalı Motor"
		elif key == "highway":
			check = func() -> String:
				return "" if TechManager.has(GameManager.PLAYER_ID, CityPlanner.HIGHWAY_TECH) else "Teknoloji: Lojistik"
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
	b.custom_minimum_size = Vector2(128, 86)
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
	ic.custom_minimum_size = Vector2(0, 36)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(ic)
	if icon_tex == null:
		var sym: Label = UIKit.label(v, { "road": "═", "avenue": "☰", "highway": "⇶", "dezone": "▢", "bulldoze": "⛏", "district": "▦", "undistrict": "⬚" }.get(key, "•"), 20)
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
	if _readonly:
		t = ""
	tool = t
	_line_draft.clear()
	if t.begins_with("line:") or (t == "" and _selected_oid == 0):
		_show_lines()
	elif t == "district" or t == "undistrict":
		_show_districts()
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
	_fx.queue_redraw()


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
	if int(s.get("highway", 0)) > 0:
		UIKit.kv(_stats_box, "Otoyol", ("bölgeye bağlı • ticaret +%10" if s.get("hw_link", false) else "kenara ve sokağa bağla"),
			UIKit.GOOD if s.get("hw_link", false) else UIKit.WARN)
	if s.get("parking_need", false) and int(s.get("n_c", 0)) > 0:
		var pk: float = float(s.get("parking", 0.0))
		UIKit.bar_row(_stats_box, "Otopark", pk, UIKit.GOOD if pk >= 0.7 else (UIKit.WARN if pk >= 0.3 else UIKit.BAD),
			"%d%% ticaret kapsanıyor" % roundi(pk * 100.0))
	if int(s.get("airports", 0)) > 0:
		UIKit.kv(_stats_box, "✈ Turizm geliri", "+%.1f altın/ay" % float(s.get("tourism", 0.0)), UIKit.GOOD)
	UIKit.bar_row(_stats_box, "Toplu taşıma", float(s.get("transit_share", 0.0)), Color("38bdf8"),
		"%d%% yolculuk  •  %sK yolcu" % [roundi(float(s.get("transit_share", 0.0)) * 100.0), UIKit.fmt(float(s.get("riders", 0.0)) / 1000.0)])
	var gp: float = float(s.get("garbage_prod", 0.0))
	var gcap: float = float(s.get("garbage_cap", 0.0))
	var gr: float = clampf(gcap / maxf(0.01, gp), 0.0, 1.0) if gp > 0.0 else 1.0
	UIKit.bar_row(_stats_box, "Çöp toplama", gr * float(s.get("garbage_cov", 0.0)), UIKit.GOOD if int(s.get("trash_bad", 0)) == 0 else (UIKit.WARN if int(s.get("trash_bad", 0)) < 5 else UIKit.BAD),
		"%d kap. / %d çöp • %d dolu" % [roundi(gcap), roundi(gp), int(s.get("trash_bad", 0))])
	if float(s.get("lf_cap", 0.0)) > 0.0:
		var lf: float = float(s["lf_fill"]) / float(s["lf_cap"])
		UIKit.bar_row(_stats_box, "Depolama alanı", lf, UIKit.GOOD if lf < 0.7 else (UIKit.WARN if lf < 0.95 else UIKit.BAD), "%d%% dolu" % roundi(lf * 100.0))
	var dp: float = float(s.get("death_prod", 0.0))
	var dcap: float = float(s.get("death_cap", 0.0))
	UIKit.bar_row(_stats_box, "Cenaze hizmeti", float(s["coverage"].get("death", 0.0)) * (clampf(dcap / maxf(0.01, dp), 0.0, 1.0) if dp > 0.0 else 1.0),
		UIKit.GOOD if int(s.get("dead_bad", 0)) == 0 else UIKit.BAD, "%d kap. / %d • %d bekleyen" % [roundi(dcap), roundi(dp), int(s.get("dead_bad", 0))])
	var pl: Dictionary = CityPlanner.plan_of(city_id)
	if int(pl.get("epidemic", 0)) > 0 or not pl.get("ruins", {}).is_empty() or not pl.get("flood", {}).is_empty():
		var ach: HFlowContainer = HFlowContainer.new()
		ach.add_theme_constant_override("h_separation", 4)
		_stats_box.add_child(ach)
		if int(pl.get("epidemic", 0)) > 0:
			UIKit.chip(ach, "🦠 Salgın: %d ay" % int(pl["epidemic"]), UIKit.BAD, "Nüfus her ay %1 azalır, mutluluk −15. Hastane ve afet merkezi kısaltır.")
		if not pl.get("ruins", {}).is_empty():
			UIKit.chip(ach, "🏚 Enkaz: %d kare" % pl["ruins"].size(), UIKit.WARN, "Birkaç ayda temizlenir; buldozerle hemen kaldırabilirsin.")
		if not pl.get("flood", {}).is_empty():
			UIKit.chip(ach, "🌊 Sel suları", Color("60a5fa"))
	if float(s.get("policy_cost", 0.0)) > 0.0:
		UIKit.kv(_stats_box, "Semt politikaları", "−%.1f altın/ay" % float(s["policy_cost"]), UIKit.WARN)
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
	for sv: String in ["police", "fire", "health", "education", "park", "disaster"]:
		var v: float = float(cov.get(sv, 0.0))
		UIKit.chip(chips, "%s %d%%" % [CityPlanner.SERVICE_NAMES[sv], roundi(v * 100.0)],
			UIKit.GOOD if v >= 0.7 else (UIKit.WARN if v >= 0.3 else UIKit.BAD), "Konutların bu hizmetle kapsanan oranı")
	if _selected_oid != 0:
		_show_selected()
	elif tool == "":
		_show_lines()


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
		if o["id"] == "c" and CityPlanner.stats(city_id).get("parking_need", false):
			UIKit.chip(chips, "✔ Otopark" if o.get("park", false) else "✗ Otopark — park yeri sorunu", UIKit.GOOD if o.get("park", false) else UIKit.BAD)
		if o.get("noise", false):
			UIKit.chip(chips, "🔊 Otoyol gürültüsü", UIKit.WARN)
		UIKit.chip(chips, ("✔ " if have.has("garbage") else "✗ ") + "Çöp toplama", UIKit.GOOD if have.has("garbage") else UIKit.BAD)
		if float(o.get("trash", 0.0)) >= CityPlanner.TRASH_BAD:
			UIKit.chip(chips, "🗑 Çöp birikti (%d)" % roundi(float(o["trash"])), UIKit.BAD, "Arazi değeri −12, kirlilik artar; salgın riski")
		if o["id"] == "r":
			UIKit.chip(chips, ("✔ " if have.has("death") else "✗ ") + "Cenaze hizmeti", UIKit.GOOD if have.has("death") else UIKit.BAD)
			if float(o.get("dead", 0.0)) >= CityPlanner.DEAD_BAD:
				UIKit.chip(chips, "⚰ Bekleyen cenaze", UIKit.BAD, "Arazi değeri −18; salgın riski")
		var di: int = CityPlanner.district_at(city_id, o["pos"])
		if di >= 0 and di < CityPlanner.districts(city_id).size():
			var dd: Dictionary = CityPlanner.districts(city_id)[di]
			UIKit.chip(chips, "▦ " + String(dd["name"]), CityPlanner.DISTRICT_COLORS[int(dd["color"]) % CityPlanner.DISTRICT_COLORS.size()])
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
			if d.has("garbage_rate") or d.has("death_rate"):
				UIKit.kv(_info_box, "Kapasite", "%d / ay" % int(d.get("garbage_rate", d.get("death_rate", 0))))
			if d.has("garbage_cap") or d.has("death_cap"):
				var fl: float = CityPlanner.landfill_fill(o)
				UIKit.bar_row(_info_box, "Doluluk", fl, UIKit.GOOD if fl < 0.7 else (UIKit.WARN if fl < 1.0 else UIKit.BAD),
					"DOLU" if fl >= 1.0 else "%d%%" % roundi(fl * 100.0))
		else:
			UIKit.hint(_info_box, "Şehrin merkezi. Küçük bir jeneratör ve su deposu (+4 MW, +4 su); belediye ekipleri çevresinden ayda 35 çöp ve 12 cenaze toplar.")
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
			_fx.queue_redraw()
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
			_fx.queue_redraw()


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
			_fx.queue_redraw()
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
	if tool == "highway":
		_preview = CityPlanner.road_path(a, _hover)
		var n3: int = CityPlanner.highway_cost(city_id, _preview)
		_tip.text = "Otoyol: %d kare • %d altın" % [n3, roundi(n3 * CityPlanner.HIGHWAY_COST)]
		_preview_ok = n3 > 0 and EconomyManager.can_afford(GameManager.PLAYER_ID, { "gold": n3 * CityPlanner.HIGHWAY_COST })
	elif tool == "avenue":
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
		"highway":
			err = CityPlanner.build_highway(city_id, CityPlanner.road_path(a, b))
		"zone_r", "zone_c", "zone_i":
			if CityPlanner.zone(city_id, CityPlanner.rect_tiles(a, b), tool.substr(5)) == 0:
				err = "Bölgelenecek uygun kare yok (yola en fazla 3 kare uzak, boş alan)"
		"dezone":
			CityPlanner.zone(city_id, CityPlanner.rect_tiles(a, b), "")
		"district":
			if CityPlanner.districts(city_id).is_empty():
				_district_sel = CityPlanner.add_district(city_id)
			_district_sel = clampi(_district_sel, 0, CityPlanner.districts(city_id).size() - 1)
			CityPlanner.paint_district(city_id, CityPlanner.rect_tiles(a, b), _district_sel)
			_show_districts()
		"undistrict":
			CityPlanner.paint_district(city_id, CityPlanner.rect_tiles(a, b), -1)
			_show_districts()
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
	_fx.queue_redraw()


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
	if _readonly:
		return
	UIKit.button(h, "Sil", func() -> String:
		CityPlanner.remove_line(city_id, i)
		_show_lines()
		return "", "Hattı kaldır")


func _show_lines() -> void:
	var p: Dictionary = CityPlanner.plan_of(city_id)
	if p.is_empty() or _info_box == null:
		return
	var lines: Array = p.get("lines", [])
	var log: Array = p.get("ai_log", [])
	var show_log: bool = not log.is_empty() and (_readonly or CityPlanner.is_auto(city_id))
	if lines.is_empty() and not tool.begins_with("line:") and not show_log:
		_sel_card.visible = false
		return
	UIKit.clear(_info_box)
	_sel_card.visible = true
	if not lines.is_empty() or tool.begins_with("line:"):
		UIKit.label(_info_box, "TOPLU TAŞIMA HATLARI", 12, UIKit.DIM)
	for i: int in lines.size():
		_line_row(i, lines[i])
	if show_log:
		UIKit.label(_info_box, "🤖 BELEDİYE KARARLARI", 12, UIKit.DIM)
		for k: int in range(log.size() - 1, maxi(-1, log.size() - 7), -1):
			var l: Label = UIKit.label(_info_box, "• " + String(log[k]), 12, Color(0.85, 0.88, 0.92))
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
					_cv.draw_dashed_line(poly[i], poly[i + 1], Color(col.r, col.g, col.b, 0.85), 4.0, 10.0)
			"ferry":
				for i: int in poly.size() - 1:
					_cv.draw_dashed_line(poly[i], poly[i + 1], Color(1, 1, 1, 0.55), 2.0, 6.0)
				_cv.draw_polyline(poly, Color(col.r, col.g, col.b, 0.35), 5.0)
			"rail":
				_cv.draw_polyline(poly, Color("4b3a2a"), 7.0)
				_cv.draw_polyline(poly, Color("c0c4c8"), 3.0)
				for i: int in poly.size() - 1:
					_cv.draw_dashed_line(poly[i], poly[i + 1], Color("3f2d1e"), 7.0, 3.0)
				_cv.draw_polyline(poly, Color(col.r, col.g, col.b, 0.8), 1.5)
			_:
				_cv.draw_polyline(poly, Color(col.r, col.g, col.b, 0.8), 3.0)
		for soid: int in ln["stops"]:
			if p["objs"].has(soid):
				var o: Dictionary = p["objs"][soid]
				var c: Vector2 = _iso(Vector2(o["pos"]) + Vector2(o["size"], o["size"]) * 0.5)
				_cv.draw_circle(c, 7.0, Color.WHITE)
				_cv.draw_circle(c, 5.0, col)

func _draw_draft(p: Dictionary) -> void:
	if tool.begins_with("line:") and not _line_draft.is_empty():
		var col2: Color = Color("fde047")
		var prev: Vector2 = Vector2.ZERO
		for i: int in _line_draft.size():
			var o: Dictionary = p["objs"].get(_line_draft[i], {})
			if o.is_empty():
				continue
			var c: Vector2 = _iso(Vector2(o["pos"]) + Vector2(o["size"], o["size"]) * 0.5)
			if i > 0:
				_cv.draw_line(prev, c, col2, 3.0)
			_cv.draw_circle(c, 8.0, col2)
			prev = c
		if CityPlanner.in_grid(_hover):
			_cv.draw_dashed_line(prev, _iso(Vector2(_hover) + Vector2(0.5, 0.5)), Color(col2.r, col2.g, col2.b, 0.6), 2.0, 6.0)


## Otoyol trafiği: her yönde iki şerit, hızlı akan arabalar ve kamyonlar. Çizilen araç sayısını döndürür.
func _highway_cars(t: Vector2i, dir: Vector2, side: Vector2, cg: float, time: float, detail: bool) -> int:
	var n: int = mini(8, 2 + int(cg * 8.0))
	var speed: float = 1.6 / (1.0 + cg * cg * 3.0)
	var h: int = hash(t)
	for k: int in n:
		var lane: float = 1.0 if k % 2 == 0 else -1.0
		var off: float = 0.15 if (k >> 1) % 2 == 0 else 0.34
		var lspd: float = speed * (1.0 if off > 0.2 else 1.25)
		var f: float = fposmod(time * lspd * lane + float((h >> (k * 2)) & 63) / 63.0 + k * 0.29, 1.0)
		var pos: Vector2 = Vector2(t) + Vector2(0.5, 0.5) + dir * (f - 0.5) + side * off * lane
		var truck: bool = (h + k) % 5 == 0
		var cc: Color = Color("e5e7eb") if truck else CAR_COLORS[(h + k) % CAR_COLORS.size()]
		var ln: float = 0.36 if truck else 0.22
		if detail:
			_vehicle(pos, dir, ln, 0.12, cc, 4.0)
		else:
			_anim.draw_colored_polygon(_car_quad(pos, dir, ln, 0.12), cc)
	return n


## Hareketli araçlar: hatlardaki tramvay/otobüs, metro ve trenler; yollardaki arabalar.
func _draw_anim() -> void:
	var p: Dictionary = CityPlanner.plan_of(city_id)
	if p.is_empty():
		return
	var time: float = Time.get_ticks_msec() / 1000.0
	var era: int = TechManager.get_era_index()
	# Arabalar (trafik yoğunluğuna göre)
	var tr: Dictionary = p.get("traffic", {})
	var vis: Rect2 = Rect2(-_board.position / _board.scale.x, get_viewport().get_visible_rect().size / _board.scale.x).grow(40.0)
	var prev_cv: CanvasItem = _cv
	_cv = _anim
	_draw_disaster_anim(p, time, vis)
	_cv = prev_cv
	var budget: int = 900
	var detail: bool = _board.scale.x >= 0.55
	for t: Vector2i in tr:
		var cg: float = float(tr[t])
		if cg < 0.12 or budget <= 0:
			continue
		if not vis.has_point(_iso(Vector2(t) + Vector2(0.5, 0.5))):
			continue
		var hwy: bool = int(p["roads"].get(t, 1)) == 3
		var axis_x: bool
		if hwy:
			axis_x = CityPlanner.is_highway(p, t + Vector2i(1, 0)) or CityPlanner.is_highway(p, t + Vector2i(-1, 0))
		else:
			axis_x = p["roads"].has(t + Vector2i(1, 0)) or p["roads"].has(t + Vector2i(-1, 0))
		var dir: Vector2 = Vector2(1, 0) if axis_x else Vector2(0, 1)
		var side: Vector2 = Vector2(0, 1) if axis_x else Vector2(1, 0)
		if hwy:
			budget -= _highway_cars(t, dir, side, cg, time, detail)
			continue
		var n: int = mini(4, 1 + int(cg * 2.5))
		var speed: float = 0.6 / (1.0 + cg * cg * 2.0)
		var h: int = hash(t)
		budget -= n
		for k: int in n:
			var lane: float = 1.0 if k % 2 == 0 else -1.0
			var f: float = fposmod(time * speed * lane + float((h >> (k * 3)) & 63) / 63.0 + k * 0.37, 1.0)
			var pos: Vector2 = Vector2(t) + Vector2(0.5, 0.5) + dir * (f - 0.5) + side * 0.17 * lane
			var cc: Color = Color("6b4f2e") if era == 0 and k % 3 == 2 else CAR_COLORS[(h + k) % CAR_COLORS.size()]
			if detail:
				_vehicle(pos, dir, 0.24, 0.13, cc, 4.0)
			else:
				_anim.draw_colored_polygon(_car_quad(pos, dir, 0.24, 0.13), cc)
	# Havalimanı: inen ve kalkan uçaklar
	for oid: int in p["objs"]:
		var ao: Dictionary = p["objs"][oid]
		if ao["id"] == "airport" and ao["done"]:
			_planes(Vector2(ao["pos"]), time + float(oid) * 3.7)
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
		var spd: float = { "tram": 1.2, "metro": 3.0, "rail": 2.4, "ferry": 0.8 }[kind]
		for k: int in nveh:
			var d: float = fposmod(time * spd + total * 2.0 * k / nveh, total * 2.0)
			var fwd: bool = d <= total
			var x: float = d if fwd else total * 2.0 - d
			var cars: int = 1 if kind == "tram" or kind == "ferry" else 3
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
					"ferry":
						_ferry(pos, dv, col)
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
	# Gövde: alt taban ile üst yüzün ekrandaki kapsayan altıgeni (koyu), üstüne tavan.
	var lo: int = 0
	for i: int in 4:
		if base[i].y > base[lo].y:
			lo = i
	var body: PackedVector2Array = [base[(lo + 3) % 4], base[lo], base[(lo + 1) % 4], top[(lo + 1) % 4], top[(lo + 2) % 4], top[(lo + 3) % 4]]
	_anim.draw_colored_polygon(body, col.darkened(0.35))
	_anim.draw_colored_polygon(top, col.lightened(0.1))


# --- Ağaçlar ------------------------------------------------------------------------------

const TREE_KINDS: Array = [
	["tree_a", Vector2(0, -68), 0.12], ["tree_a", Vector2(0, -68), 0.1], ["pine_0", Vector2(0, -72), 0.17],
	["pine_1", Vector2(0, -72), 0.17], ["pine_2", Vector2(0, -72), 0.15], ["shrub_a", Vector2(0, -30), 0.2],
]
var _outer_city: int = -2


## Ağaçlar: şehrin çevresindeki kırsalda ve ızgaradaki boş (bölgelenmemiş) karelerde.
func _rebuild_trees(outer: bool) -> void:
	var p: Dictionary = CityPlanner.plan_of(city_id)
	if p.is_empty():
		return
	var n: int = CityPlanner.N
	if outer or _outer_city != city_id:
		_outer_city = city_id
		for ch: Node in _trees.get_children():
			ch.queue_free()
		for x: int in range(-MARGIN, n + MARGIN):
			for y: int in range(-MARGIN, n + MARGIN):
				var t: Vector2i = Vector2i(x, y)
				if CityPlanner.in_grid(t):
					continue
				var ct: Vector2i = Vector2i(clampi(x, 0, n - 1), clampi(y, 0, n - 1))
				if p["water"].has(ct) or _near_water(p, ct, 1):
					continue
				if p["roads"].has(ct) and (x == ct.x or y == ct.y):
					continue   # şehir dışına uzanan yolların üstü boş kalsın
				var out: int = maxi(maxi(-x, x - n + 1), maxi(-y, y - n + 1))
				_plant(t, 0.22 + 0.25 * minf(1.0, out / 6.0), false, out)
	for ch: Node in _trees.get_children():
		if ch.has_meta("inner"):
			ch.queue_free()
	for x: int in n:
		for y: int in n:
			var t: Vector2i = Vector2i(x, y)
			if p["roads"].has(t) or p["occ"].has(t) or p["zones"].has(t) or p["water"].has(t):
				continue
			var crowd: int = 0
			for d: Vector2i in DIRS:
				if p["roads"].has(t + d) or p["occ"].has(t + d):
					crowd += 1
			_plant(t, 0.28 if crowd == 0 else 0.12, true, 0)


func _plant(t: Vector2i, density: float, inner: bool, out: int) -> void:
	var h: int = hash(t * 131 + Vector2i(city_id, 7))
	var count: int = 1 + (h & 1) + (1 if out > 3 else 0)
	for k: int in count:
		var r: float = float((h >> (k * 5 + 2)) & 1023) / 1023.0
		if r > density:
			continue
		var kind: Array = TREE_KINDS[(h >> (k * 3 + 12)) % TREE_KINDS.size()]
		if out > 8 and kind[0] == "tree_a":
			kind = TREE_KINDS[2 + (h % 3)]   # uzakta çam ormanı
		var spr: Sprite2D = Sprite2D.new()
		spr.texture = _tree_tex(kind[0])
		spr.offset = kind[1]
		var sc: float = float(kind[2]) * (0.85 + 0.3 * float((h >> (k + 20)) & 15) / 15.0)
		spr.scale = Vector2(sc * (-1.0 if (h >> (k + 9)) & 1 else 1.0), sc)
		var jx: float = 0.25 + 0.5 * float((h >> (k * 4 + 1)) & 15) / 15.0
		var jy: float = 0.25 + 0.5 * float((h >> (k * 4 + 17)) & 15) / 15.0
		spr.position = _iso(Vector2(t) + Vector2(jx, jy))
		var fade: float = clampf(float(out) / float(MARGIN), 0.0, 1.0)
		var base: Color = Color(0.62, 0.85, 0.45) if kind[0] == "tree_a" else Color(1, 1, 1)
		spr.modulate = base.lerp(_bg.color, fade * fade * 0.8)
		if inner:
			spr.set_meta("inner", true)
		_trees.add_child(spr)


func _tree_tex(name: String) -> Texture2D:
	var key: String = "tree:" + name
	if not _tex_cache.has(key):
		_tex_cache[key] = load("res://assets/sprites/%s.png" % name)
	return _tex_cache[key]


## Kıyı önbelleği: kumsal kareleri ve su derinliği (şehir başına bir kez).
func _cache_coast(p: Dictionary) -> void:
	_sand.clear()
	_depth.clear()
	var n: int = CityPlanner.N
	for x: int in n:
		for y: int in n:
			var t: Vector2i = Vector2i(x, y)
			if p["water"].has(t):
				var depth: float = 0.0
				for r: int in range(1, 5):
					if not _near_land(p, t, r):
						depth = float(r) / 4.0
				_depth[t] = depth
			elif _near_water(p, t, 1):
				_sand[t] = true


func _redraw_roads_if_changed() -> void:
	var p: Dictionary = CityPlanner.plan_of(city_id)
	var sum: int = 0
	for t: Vector2i in p.get("roads", {}):
		sum += (t.x * 73 + t.y * 31) * int(p["roads"][t])
	var sig: String = "%d:%d:%d:%d" % [city_id, TechManager.get_era_index(), p.get("roads", {}).size(), sum]
	if sig != _road_sig:
		_road_sig = sig
		_roads.queue_redraw()


func _car_quad(pos: Vector2, dir: Vector2, length: float, width: float) -> PackedVector2Array:
	var f: Vector2 = dir * length * 0.5
	var sd: Vector2 = Vector2(-dir.y, dir.x) * width * 0.5
	return PackedVector2Array([_iso(pos - f - sd), _iso(pos + f - sd), _iso(pos + f + sd), _iso(pos - f + sd)])


## Vapur: beyaz gövde, renkli şerit, arkasında köpük izi.
func _ferry(pos: Vector2, dir: Vector2, col: Color) -> void:
	var sd: Vector2 = Vector2(-dir.y, dir.x)
	for k: int in 3:
		var back: Vector2 = pos - dir * (0.45 + k * 0.25)
		_anim.draw_line(_iso(back + sd * (0.12 + k * 0.08)), _iso(back - dir * 0.2 + sd * (0.2 + k * 0.1)), Color(1, 1, 1, 0.45 - k * 0.12), 1.5)
		_anim.draw_line(_iso(back - sd * (0.12 + k * 0.08)), _iso(back - dir * 0.2 - sd * (0.2 + k * 0.1)), Color(1, 1, 1, 0.45 - k * 0.12), 1.5)
	var hull: PackedVector2Array = [_iso(pos + dir * 0.45), _iso(pos + dir * 0.2 + sd * 0.16), _iso(pos - dir * 0.4 + sd * 0.16),
		_iso(pos - dir * 0.4 - sd * 0.16), _iso(pos + dir * 0.2 - sd * 0.16)]
	var up: Vector2 = Vector2(0, -3)
	_anim.draw_colored_polygon(hull, Color("1f2937"))
	var deck: PackedVector2Array = []
	for q: Vector2 in hull:
		deck.append(q + up)
	_anim.draw_colored_polygon(deck, Color("f8fafc"))
	_vehicle(pos - dir * 0.05, dir, 0.4, 0.2, col, 5.0)


## Uçaklar: biri piste iner, diğeri kalkar (pist kare-yerel v=1.1, u: 0→5).
func _planes(origin: Vector2, time: float) -> void:
	var period: float = 16.0
	for k: int in 2:
		var ph: float = fposmod(time + k * period * 0.5, period) / period
		var u: float
		var hgt: float
		var landing: bool = k == 0
		if landing:
			# yaklaşma (−9 → 0.4, alçalarak), sonra pistte yavaşlama
			if ph < 0.55:
				var f: float = ph / 0.55
				u = lerpf(-9.0, 0.4, f)
				hgt = lerpf(90.0, 0.0, f)
			else:
				var f2: float = (ph - 0.55) / 0.45
				u = lerpf(0.4, 4.2, 1.0 - (1.0 - f2) * (1.0 - f2))
				hgt = 0.0
		else:
			# pistte hızlanma, sonra tırmanıp uzaklaşma
			if ph < 0.4:
				var f3: float = ph / 0.4
				u = lerpf(0.5, 3.6, f3 * f3)
				hgt = 0.0
			else:
				var f4: float = (ph - 0.4) / 0.6
				u = lerpf(3.6, 14.0, f4)
				hgt = lerpf(0.0, 110.0, f4 * f4)
		var gp: Vector2 = origin + Vector2(u, 1.1 + (0.0 if landing else 0.0))
		var fade: float = clampf(1.0 - maxf(0.0, maxf(-u, u - 5.0) - 4.0) / 5.0, 0.0, 1.0)
		if fade <= 0.0:
			continue
		_plane(gp, Vector2(1, 0), hgt, fade)


func _plane(gp: Vector2, dir: Vector2, hgt: float, alpha: float) -> void:
	var sd: Vector2 = Vector2(-dir.y, dir.x)
	var shape: Array = [
		[dir * 0.55, dir * 0.4 + sd * 0.06, dir * 0.05 + sd * 0.07, dir * 0.0 + sd * 0.55, -dir * 0.15 + sd * 0.55,
		 -dir * 0.12 + sd * 0.07, -dir * 0.42 + sd * 0.05, -dir * 0.5 + sd * 0.22, -dir * 0.58 + sd * 0.22, -dir * 0.55,
		 -dir * 0.58 - sd * 0.22, -dir * 0.5 - sd * 0.22, -dir * 0.42 - sd * 0.05, -dir * 0.12 - sd * 0.07,
		 -dir * 0.15 - sd * 0.55, dir * 0.0 - sd * 0.55, dir * 0.05 - sd * 0.07, dir * 0.4 - sd * 0.06]]
	var shadow: PackedVector2Array = []
	var body: PackedVector2Array = []
	for q: Vector2 in shape[0]:
		var pt: Vector2 = _iso(gp + q)
		shadow.append(pt + Vector2(hgt * 0.25, 0))
		body.append(pt + Vector2(0, -hgt - 4.0))
	_anim.draw_colored_polygon(shadow, Color(0, 0, 0, 0.28 * alpha * clampf(1.0 - hgt / 140.0, 0.2, 1.0)))
	_anim.draw_colored_polygon(body, Color(0.96, 0.97, 0.98, alpha))
	_anim.draw_polyline(body + PackedVector2Array([body[0]]), Color(0.35, 0.4, 0.5, 0.8 * alpha), 1.0)
	var tail: Vector2 = _iso(gp - dir * 0.52) + Vector2(0, -hgt - 4.0)
	_anim.draw_line(tail, tail + Vector2(0, -6), Color(0.12, 0.35, 0.67, alpha), 3.0)


# --- Semtler (yan panel) -----------------------------------------------------------------------

func _show_districts() -> void:
	if _info_box == null or not CityPlanner.has_plan(city_id):
		return
	UIKit.clear(_info_box)
	_sel_card.visible = true
	var ds: Array = CityPlanner.districts(city_id)
	UIKit.label(_info_box, "SEMTLER", 12, UIKit.DIM)
	if ds.is_empty():
		UIKit.hint(_info_box, "Henüz semt yok. \"Semt boya\" aracıyla alan seç: ilk semt otomatik açılır. Her semte ayrı politika uygulayabilirsin.")
	_district_sel = clampi(_district_sel, 0, maxi(0, ds.size() - 1))
	for i: int in ds.size():
		var d: Dictionary = ds[i]
		var col: Color = CityPlanner.DISTRICT_COLORS[int(d["color"]) % CityPlanner.DISTRICT_COLORS.size()]
		var sel: bool = i == _district_sel
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_info_box.add_child(row)
		var pick: Button = Button.new()
		pick.text = "●" if sel else "○"
		pick.add_theme_color_override("font_color", col)
		pick.tooltip_text = "Boyanacak semt olarak seç"
		pick.pressed.connect(func() -> void:
			_district_sel = i
			if tool != "district":
				_set_tool("district")
			else:
				_show_districts())
		row.add_child(pick)
		var le: LineEdit = LineEdit.new()
		le.text = String(d["name"])
		le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		le.add_theme_color_override("font_color", col.lightened(0.2))
		le.text_submitted.connect(func(t: String) -> void:
			CityPlanner.rename_district(city_id, i, t)
			_fx.queue_redraw())
		le.focus_exited.connect(func() -> void:
			CityPlanner.rename_district(city_id, i, le.text)
			_fx.queue_redraw())
		row.add_child(le)
		UIKit.button(row, "✕", func() -> String:
			CityPlanner.remove_district(city_id, i)
			_show_districts()
			_fx.queue_redraw()
			return "", "Semti kaldır (binalar kalır)")
		var info: Dictionary = CityPlanner.district_info(city_id, i)
		UIKit.label(_info_box, "%d kare • %d bina • %sK konut • değer %d%%%s" % [int(info["tiles"]), int(info["buildings"]),
			UIKit.fmt(float(info["housing"]) / 1000.0), roundi(float(info["lv"]) * 100.0),
			("  • politika −%.2f/ay" % float(info["cost"])) if float(info["cost"]) > 0.0 else ""], 11, UIKit.DIM, true)
		if not sel:
			var pf: HFlowContainer = HFlowContainer.new()
			_info_box.add_child(pf)
			for pol: String in d["policies"]:
				UIKit.chip(pf, "%s %s" % [CityPlanner.POLICIES[pol]["icon"], CityPlanner.POLICIES[pol]["name"]], col)
			continue
		var g: GridContainer = UIKit.grid(_info_box, 1, 0)
		for pol: String in CityPlanner.POLICIES:
			var pd: Dictionary = CityPlanner.POLICIES[pol]
			var cb: CheckButton = CheckButton.new()
			cb.text = "%s %s" % [pd["icon"], pd["name"]]
			cb.add_theme_font_size_override("font_size", 12)
			cb.custom_minimum_size.y = 26
			cb.button_pressed = (d["policies"] as Array).has(pol)
			cb.disabled = _readonly or not CityPlanner.policy_unlocked(city_id, pol)
			cb.tooltip_text = "%s\nMaliyet: bina başına %.3f altın/ay%s" % [pd["desc"], float(pd["cost"]),
				("\nTeknoloji: " + String(pd["tech"])) if not CityPlanner.policy_unlocked(city_id, pol) else ""]
			cb.toggled.connect(func(on: bool) -> void:
				var err: String = CityPlanner.set_policy(city_id, i, pol, on)
				if err != "":
					GameManager.notify(err, "bad")
				_fx.queue_redraw())
			g.add_child(cb)
	if not _readonly and ds.size() < CityPlanner.DISTRICT_MAX:
		UIKit.button(_info_box, "＋ Yeni semt", func() -> String:
			_district_sel = CityPlanner.add_district(city_id)
			if tool != "district":
				_set_tool("district")
			else:
				_show_districts()
			return "", "Yeni semt aç, sonra haritada sürükleyerek boya")
	var dl: Array = CityPlanner.plan_of(city_id).get("dlog", [])
	if not dl.is_empty():
		UIKit.label(_info_box, "AFET KAYDI", 12, UIKit.DIM)
		for k: int in range(dl.size() - 1, -1, -1):
			var e: Dictionary = dl[k]
			UIKit.label(_info_box, "%s %s • %s: %s" % [CityPlanner.DISASTERS[e["kind"]]["icon"], e["date"], CityPlanner.DISASTERS[e["kind"]]["name"], e["text"]], 11, Color(0.9, 0.75, 0.7), true)
