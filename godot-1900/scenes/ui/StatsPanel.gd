extends BasePanel
## İstatistik ve sıralama (I): devletlerin puan tablosu ve zaman içindeki gelişim grafikleri.
## Geçmiş, oyun boyunca 3 ayda bir örneklenir.

const METRICS: Array = [
	["score", "Puan"], ["pop", "Nüfus"], ["gold", "Hazine"], ["income", "Gelir/ay"],
	["power", "Askeri güç"], ["tech", "Teknoloji"], ["cities", "Şehir"],
]

var history: Array = []     # [{ t: float(yıl), v: { f: {metric: value} } }]
var _metric: int = 0


func _ready() -> void:
	_setup("İstatistik ve Sıralama", "u_stats", 940, 600, ["Sıralama", "Grafikler"])
	GameManager.month_passed.connect(func(_y: int, m: int) -> void:
		if m % 3 == 0:
			_sample())
	_sample.call_deferred()


static func snapshot(f: int) -> Dictionary:
	var pop: float = 0.0
	for cid: int in EconomyManager.cities_of(f):
		pop += float(EconomyManager.cities[cid]["pop"])
	var gold: float = float(EconomyManager.faction_totals(f)["gold"])
	var income: float = float(EconomyManager.faction_rates(f)["gold"])
	var power: float = MilitaryManager.faction_power(f) + NavalManager.strength(f) + AirManager.strength(f) * 0.6
	var tech: int = TechManager.researched_count(f)
	var cities: int = EconomyManager.cities_of(f).size()
	var score: float = pop / 40000.0 + cities * 12.0 + tech * 4.0 + power / 12.0 + gold / 250.0 + maxf(income, 0.0) * 1.5
	return { "score": score, "pop": pop, "gold": gold, "income": income, "power": power, "tech": float(tech), "cities": float(cities) }


func _sample() -> void:
	if EconomyManager.cities.is_empty():
		return
	var v: Dictionary = {}
	for f: int in GameManager.CITY_COUNT:
		if DiplomacyManager.is_alive(f):
			v[f] = snapshot(f)
	history.append({ "t": GameManager.game_year, "v": v })
	if history.size() > 600:
		history.pop_front()


func _signature() -> String:
	return str(GameManager.total_months() / 3) + ":" + str(_metric)


func _fmt(key: String, x: float) -> String:
	match key:
		"pop":
			return "%.2fM" % (x / 1_000_000.0) if x >= 1_000_000.0 else "%dK" % roundi(x / 1000.0)
		"income":
			return "%+.1f" % x
		"tech", "cities":
			return str(roundi(x))
	return UIKit.fmt(x)


func _build(b: VBoxContainer) -> void:
	if _tab == 0:
		_ranking(b)
	else:
		_graphs(b)


func _ranking(b: VBoxContainer) -> void:
	var rows: Array = []
	for f: int in DiplomacyManager.alive_factions():
		rows.append([f, snapshot(f)])
	rows.sort_custom(func(x: Array, y: Array) -> bool: return float(x[1]["score"]) > float(y[1]["score"]))
	var maxv: Dictionary = {}
	for r: Array in rows:
		for k: String in r[1]:
			maxv[k] = maxf(float(maxv.get(k, 0.0)), float(r[1][k]))
	var my_rank: int = 0
	for i: int in rows.size():
		if int(rows[i][0]) == GameManager.PLAYER_ID:
			my_rank = i + 1
	var top: GridContainer = UIKit.grid(b, 4)
	UIKit.stat(top, "u_trophy", "SIRALAMAN", "%d. / %d" % [my_rank, rows.size()], UITheme.GOLD)
	UIKit.stat(top, "u_stats", "PUANIN", UIKit.fmt(float(snapshot(GameManager.PLAYER_ID)["score"])), Color("93c5fd"))
	UIKit.stat(top, "r_science", "TEKNOLOJİ LİDERİ", _leader(rows, "tech"), Color("7dd3fc"))
	UIKit.stat(top, "unit_tank", "EN GÜÇLÜ ORDU", _leader(rows, "power"), Color("fca5a5"))
	# Başlık satırı
	var cols: Array = [["pop", "NÜFUS"], ["income", "GELİR/AY"], ["power", "GÜÇ"], ["tech", "TEKNOLOJİ"], ["cities", "ŞEHİR"]]
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	b.add_child(head)
	var hl: Label = UIKit.label(head, "DEVLET", 11, UIKit.DIM)
	hl.custom_minimum_size.x = 250
	for c: Array in cols:
		var l: Label = UIKit.label(head, String(c[1]), 11, UIKit.DIM)
		l.custom_minimum_size.x = 104
	UIKit.label(head, "PUAN", 11, UIKit.DIM)
	for i: int in rows.size():
		var f: int = rows[i][0]
		var s: Dictionary = rows[i][1]
		var col: Color = DiplomacyManager.factions[f]["color"]
		var me: bool = f == GameManager.PLAYER_ID
		var pc: PanelContainer = PanelContainer.new()
		var st: StyleBoxFlat = UITheme.box(Color(col.r, col.g, col.b, 0.13) if me else UIKit.RAISED, 8,
			Color(col.r, col.g, col.b, 0.8 if me else 0.25), 2 if me else 1, 10, 6)
		st.border_width_left = 5
		pc.add_theme_stylebox_override("panel", st)
		b.add_child(pc)
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		pc.add_child(h)
		var medal: Array = ["🥇", "🥈", "🥉"]
		var rk: Label = UIKit.label(h, medal[i] if i < 3 else "%d." % (i + 1), 18, UITheme.GOLD if i < 3 else UIKit.DIM)
		rk.custom_minimum_size.x = 34
		var nv: VBoxContainer = VBoxContainer.new()
		nv.add_theme_constant_override("separation", 0)
		nv.custom_minimum_size.x = 198
		h.add_child(nv)
		UIKit.label(nv, DiplomacyManager.get_faction_name(f) + ("  (sen)" if me else ""), 16, col.lightened(0.35))
		var rel: String = "Müttefik" if DiplomacyManager.is_allied(GameManager.PLAYER_ID, f) else ("Savaşta" if DiplomacyManager.is_at_war(GameManager.PLAYER_ID, f) else "")
		UIKit.label(nv, GameManager.get_ideology(DiplomacyManager.get_ideology(f))["name"] + ("  •  " + rel if rel != "" and not me else ""), 12, UIKit.DIM)
		for c: Array in cols:
			var key: String = c[0]
			var cv: VBoxContainer = VBoxContainer.new()
			cv.add_theme_constant_override("separation", 2)
			cv.custom_minimum_size.x = 104
			h.add_child(cv)
			UIKit.label(cv, _fmt(key, float(s[key])), 14)
			var m: float = maxf(float(maxv.get(key, 1.0)), 0.001)
			var bar: ProgressBar = UIKit.bar(cv, clampf(float(s[key]) / m, 0.0, 1.0), col, "", 5)
			bar.custom_minimum_size.x = 92
		UIKit.label(h, UIKit.fmt(float(s["score"])), 18, UITheme.GOLD if i == 0 else UITheme.TEXT)
	UIKit.hint(b, "Puan: nüfus, şehir sayısı, teknoloji, askeri ve deniz gücü, hazine ve gelirden hesaplanır. Ölen devletler listede yer almaz.")


func _leader(rows: Array, key: String) -> String:
	var best: int = -1
	var bv: float = -INF
	for r: Array in rows:
		if float(r[1][key]) > bv:
			bv = float(r[1][key])
			best = int(r[0])
	return DiplomacyManager.get_faction_name(best) if best >= 0 else "—"


func _graphs(b: VBoxContainer) -> void:
	var labels: Array = []
	for m: Array in METRICS:
		labels.append(m[1])
	UIKit.segmented(b, labels, _metric, func(i: int) -> void:
		_metric = i
		redraw())
	var key: String = METRICS[_metric][0]
	var g: Control = Control.new()
	g.custom_minimum_size = Vector2(0, 380)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.draw.connect(func() -> void: _draw_graph(g, key))
	b.add_child(g)
	var legend: HFlowContainer = HFlowContainer.new()
	legend.add_theme_constant_override("h_separation", 10)
	b.add_child(legend)
	for f: int in GameManager.CITY_COUNT:
		var col: Color = DiplomacyManager.factions[f]["color"]
		var alive: bool = DiplomacyManager.is_alive(f)
		UIKit.chip(legend, ("● " if alive else "✝ ") + DiplomacyManager.get_faction_name(f), col if alive else Color("6b7280"))
	if history.size() < 2:
		UIKit.hint(b, "Grafik için veri toplanıyor: oyun ilerledikçe 3 ayda bir ölçüm alınır.")


func _draw_graph(g: Control, key: String) -> void:
	var sz: Vector2 = g.size
	var pad_l: float = 64.0
	var pad_b: float = 26.0
	var area: Rect2 = Rect2(pad_l, 8, sz.x - pad_l - 10, sz.y - pad_b - 8)
	g.draw_rect(Rect2(Vector2.ZERO, sz), UIKit.SUNK)
	if history.size() < 2:
		return
	var t0: float = float(history[0]["t"])
	var t1: float = maxf(float(history[history.size() - 1]["t"]), t0 + 0.25)
	var vmin: float = 0.0
	var vmax: float = 0.001
	for h: Dictionary in history:
		for f: int in h["v"]:
			var x: float = float(h["v"][f][key])
			vmax = maxf(vmax, x)
			vmin = minf(vmin, x)
	vmax *= 1.08
	var font: Font = ThemeDB.fallback_font
	for k: int in 5:
		var fy: float = float(k) / 4.0
		var y: float = area.end.y - area.size.y * fy
		g.draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), Color(1, 1, 1, 0.06), 1.0)
		g.draw_string(font, Vector2(4, y + 4), _fmt(key, lerpf(vmin, vmax, fy)), HORIZONTAL_ALIGNMENT_LEFT, pad_l - 8, 11, UIKit.DIM)
	var y0: int = int(t0)
	var step: int = maxi(1, int((t1 - t0) / 8.0))
	for yr: int in range(y0, int(t1) + 1, step):
		var x: float = area.position.x + area.size.x * (float(yr) - t0) / (t1 - t0)
		if x >= area.position.x:
			g.draw_line(Vector2(x, area.position.y), Vector2(x, area.end.y), Color(1, 1, 1, 0.04), 1.0)
			g.draw_string(font, Vector2(x - 14, sz.y - 6), str(yr), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UIKit.DIM)
	var order: Array = range(GameManager.CITY_COUNT)
	order.erase(GameManager.PLAYER_ID)
	order.append(GameManager.PLAYER_ID)   # oyuncu en üstte
	for f: int in order:
		var pts: PackedVector2Array = PackedVector2Array()
		for h: Dictionary in history:
			if not h["v"].has(f):
				continue
			var x: float = area.position.x + area.size.x * (float(h["t"]) - t0) / (t1 - t0)
			var y: float = area.end.y - area.size.y * (float(h["v"][f][key]) - vmin) / (vmax - vmin)
			pts.append(Vector2(x, y))
		if pts.size() < 2:
			continue
		var col: Color = DiplomacyManager.factions[f]["color"]
		var me: bool = f == GameManager.PLAYER_ID
		if not DiplomacyManager.is_alive(f):
			col = col.darkened(0.5)
		g.draw_polyline(pts, col, 3.5 if me else 1.8, true)
		g.draw_circle(pts[pts.size() - 1], 4.0 if me else 2.5, col)
