extends Node2D
## İkmal haritası [Y]: oyuncunun illeri ikmal değerine göre (kırmızı → sarı → yeşil) boyanır,
## lojistik merkezleri işaretlenir ve hareketteki ordulara en yakın merkezden ikmal kolu çizilir.

var _depot_tex: Texture2D
var _t: float = 0.0
var _acc: float = 0.0


func _ready() -> void:
	z_index = 4
	_depot_tex = Art.icon("b_depot")
	SupplyManager.changed.connect(queue_redraw)


func _process(dt: float) -> void:
	visible = SupplyManager.show_map
	if not visible:
		return
	_t += dt
	_acc += dt
	if _acc > 0.1:
		_acc = 0.0
		queue_redraw()


static func supply_color(v: float) -> Color:
	var r: float = clampf(v, 0.0, 1.2) / 1.2
	if r < 0.5:
		return Color("ef4444").lerp(Color("facc15"), r * 2.0)
	return Color("facc15").lerp(Color("4ade80"), (r - 0.5) * 2.0)


func _draw() -> void:
	if not SupplyManager.show_map or not BorderManager.active:
		return
	var p: int = GameManager.PLAYER_ID
	var n: int = mini(BorderManager.provinces.size(), SupplyManager.prov_supply.size())
	for i: int in n:
		var pr: Dictionary = BorderManager.provinces[i]
		var f: int = BorderManager.owner_of(i)
		if f != p and not (f >= 0 and DiplomacyManager.is_at_war(p, f)):
			continue
		var v: float = SupplyManager.prov_supply[i] if f == p else SupplyManager.supply_at(p, pr["center"])
		var c: Color = supply_color(v)
		c.a = 0.42 if f == p else 0.22
		var poly: PackedVector2Array = pr["poly"]
		if poly.size() >= 3:
			draw_colored_polygon(poly, c)
			var ol: PackedVector2Array = poly.duplicate()
			ol.append(poly[0])
			draw_polyline(ol, Color(c.r, c.g, c.b, 0.8), 6.0)
	var font: Font = ThemeDB.fallback_font
	# Lojistik merkezleri
	var hubs: Array = []
	for cid: int in EconomyManager.cities_of(p):
		var cpos: Vector2 = EconomyManager.cities[cid]["pos"]
		hubs.append(cpos)
		var lv: int = SupplyManager.depot_level(cid)
		if lv <= 0:
			continue
		var at: Vector2 = cpos + Vector2(-230, 120)
		var pulse: float = 1.0 + 0.06 * sin(_t * 2.5)
		draw_circle(at, 70.0 * pulse, Color(0.05, 0.08, 0.05, 0.75))
		draw_arc(at, 70.0 * pulse, 0, TAU, 40, Color("a3e635"), 5.0)
		if _depot_tex:
			draw_texture_rect(_depot_tex, Rect2(at - Vector2(52, 52), Vector2(104, 104)), false)
		draw_string(font, at + Vector2(-40, 100), "★".repeat(lv), HORIZONTAL_ALIGNMENT_CENTER, 80, 34, Color("a3e635"))
	# İkmal kolları
	for a: Dictionary in MilitaryManager.armies.values():
		if int(a["owner"]) != p:
			continue
		var apos: Vector2 = a["pos"]
		var best: Vector2 = apos
		var bd: float = INF
		for h: Vector2 in hubs:
			var d: float = h.distance_to(apos)
			if d < bd:
				bd = d
				best = h
		var r: float = SupplyManager.army_ratio(a)
		var col: Color = supply_color(r)
		_dashed(best, apos, col, 9.0)
		draw_circle(apos + Vector2(0, -150), 46, Color(0.04, 0.05, 0.08, 0.85))
		draw_arc(apos + Vector2(0, -150), 46, -PI / 2, -PI / 2 + TAU * clampf(r, 0.0, 1.0), 32, col, 9.0)
		draw_string(font, apos + Vector2(-46, -138), "%d%%" % roundi(r * 100.0), HORIZONTAL_ALIGNMENT_CENTER, 92, 30, Color.WHITE)


func _dashed(a: Vector2, b: Vector2, col: Color, w: float) -> void:
	var len_total: float = a.distance_to(b)
	if len_total < 1.0:
		return
	var dir: Vector2 = (b - a) / len_total
	var seg: float = 60.0
	var off: float = fmod(_t * 120.0, seg * 2.0)
	var s: float = -seg * 2.0 + off
	while s < len_total:
		var s0: float = maxf(s, 0.0)
		var s1: float = minf(s + seg, len_total)
		if s1 > s0:
			draw_line(a + dir * s0, a + dir * s1, Color(0, 0, 0, 0.5), w + 6.0)
			draw_line(a + dir * s0, a + dir * s1, col, w)
		s += seg * 2.0
