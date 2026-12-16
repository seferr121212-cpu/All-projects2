extends BasePanel
## Diplomasi [F]: zafer ilerlemesi ve her devlet için kart (ilişki çubuğu, durum çipleri,
## güç karşılaştırması, eylemler, casusluk).

signal focus_city_requested(city_id: int)


func _ready() -> void:
	_setup("Diplomasi", "n_globe", 900, 600, ["Devletler", "Zafer"])


func _signature() -> String:
	var p: int = GameManager.PLAYER_ID
	var sig: String = ""
	for f: int in DiplomacyManager.alive_factions():
		sig += "%d:%d%d%d%d|" % [f, roundi(DiplomacyManager.get_relation(p, f) / 5.0),
			int(DiplomacyManager.is_at_war(p, f)), int(DiplomacyManager.is_allied(p, f)), int(DiplomacyManager.has_route(p, f))]
	sig += str(EconomyManager.cities_of(p).size()) + str(int(EconomyManager.faction_totals(p)["gold"] / 25.0))
	sig += str(TechManager.has(p, "espionage")) + str(TechManager.has(p, "railways"))
	return sig


func _build(b: VBoxContainer) -> void:
	if _tab == 1:
		_victory(b)
		return
	var p: int = GameManager.PLAYER_ID
	var g: GridContainer = UIKit.grid(b, 4)
	UIKit.stat(g, "", "SAVAŞTA", str(DiplomacyManager.enemies_of(p).size()), UIKit.BAD if DiplomacyManager.is_at_war_any(p) else UIKit.DIM)
	UIKit.stat(g, "", "MÜTTEFİK", str(DiplomacyManager.allies_of(p).size()), UIKit.GOOD)
	UIKit.stat(g, "r_gold", "TİCARET ROTASI", "%d / %d" % [DiplomacyManager.routes_of(p).size(), DiplomacyManager.MAX_ROUTES], UIKit.RES_COLORS["gold"])
	UIKit.stat(g, "unit_tank", "GÜCÜMÜZ", UIKit.fmt(MilitaryManager.faction_power(p)))
	for f: int in DiplomacyManager.alive_factions():
		if f != p:
			_faction_card(b, p, f)


func _faction_card(b: VBoxContainer, p: int, f: int) -> void:
	var col: Color = DiplomacyManager.factions[f]["color"]
	var c: VBoxContainer = UIKit.card(b, "", col)
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	c.add_child(h)
	var left: VBoxContainer = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(left)
	var chips: HFlowContainer = UIKit.header(left, DiplomacyManager.get_faction_name(f),
		String(GameManager.get_ideology(DiplomacyManager.get_ideology(f))["name"]), col)
	var war: bool = DiplomacyManager.is_at_war(p, f)
	if war:
		UIKit.chip(chips, "SAVAŞ  %d ay" % DiplomacyManager.war_months(p, f), UIKit.BAD)
	elif DiplomacyManager.is_allied(p, f):
		UIKit.chip(chips, "İTTİFAK", UIKit.GOOD)
	else:
		UIKit.chip(chips, "Barış", UIKit.DIM)
	if DiplomacyManager.has_route(p, f):
		UIKit.chip(chips, "Ticaret rotası", UIKit.RES_COLORS["gold"])
	if DiplomacyManager.is_at_war_any(f) and not war:
		UIKit.chip(chips, "Başka savaşta", UIKit.WARN)
	if BorderManager.active and BorderManager.border_provinces(p, f).size() > 0:
		UIKit.chip(chips, "Komşu  •  gerginlik %d%%" % roundi(BorderManager.get_tension(p, f)), UIKit.WARN)
	var rel: float = DiplomacyManager.get_relation(p, f)
	UIKit.bar_row(left, "İlişki", (rel + 100.0) / 200.0, UIKit.GOOD if rel >= 20.0 else (UIKit.WARN if rel >= -20.0 else UIKit.BAD), "%+d" % roundi(rel))
	var mine: float = MilitaryManager.faction_power(p)
	var theirs: float = MilitaryManager.faction_power(f)
	var top: float = maxf(1.0, maxf(mine, theirs))
	UIKit.bar_row(left, "Onların gücü", theirs / top, col.lightened(0.2), UIKit.fmt(theirs))
	UIKit.bar_row(left, "Bizim gücümüz", mine / top, Color("60a5fa"), UIKit.fmt(mine))
	var g: GridContainer = UIKit.grid(h, 2, 4)
	g.size_flags_horizontal = Control.SIZE_FILL
	g.custom_minimum_size.x = 250
	UIKit.stat(g, "", "ŞEHİR", str(EconomyManager.cities_of(f).size()))
	UIKit.stat(g, "", "FİLO", str(NavalManager.ship_count(f)), Color("38bdf8"))
	UIKit.stat(g, "r_science", "TEKNOLOJİ", str(TechManager.researched_count(f)), UIKit.RES_COLORS["science"])
	UIKit.stat(g, "", "YORGUNLUK", "%d%%" % roundi(MilitaryManager.get_exhaustion(f)), UIKit.WARN)
	var acts: HFlowContainer = HFlowContainer.new()
	acts.add_theme_constant_override("h_separation", 4)
	acts.add_theme_constant_override("v_separation", 4)
	c.add_child(acts)
	var done: Callable = func(res: Variant) -> Variant:
		redraw()
		return res
	if war:
		UIKit.button(acts, "Barış öner", func() -> Variant: return done.call(DiplomacyManager.make_peace(p, f)),
			"Karşı taraf yorgunsa (savaş yorgunluğu ≥60) ya da kaybediyorsa kabul eder.")
	else:
		UIKit.button(acts, "Savaş ilan et", func() -> Variant:
			var err: String = DiplomacyManager.declare_war(p, f)
			return done.call({ "ok": err == "", "msg": err if err != "" else "Savaş ilan edildi." }))
		if DiplomacyManager.is_allied(p, f):
			UIKit.button(acts, "İttifakı boz", func() -> Variant:
				DiplomacyManager.break_alliance(p, f)
				return done.call({ "ok": true, "msg": "İttifak bozuldu." }))
		else:
			UIKit.button(acts, "İttifak öner", func() -> Variant: return done.call(DiplomacyManager.propose_alliance(p, f)),
				"İlişki ve ideoloji uyumuna bağlı (puan ≥ %d)" % roundi(DiplomacyManager.ALLIANCE_THRESHOLD))
		if not DiplomacyManager.has_route(p, f):
			UIKit.button(acts, "Ticaret rotası (%d altın)" % int(DiplomacyManager.ROUTE_COST),
				func() -> Variant: return done.call(DiplomacyManager.propose_trade(p, f)),
				"Deniz yolu varsa gelir ×1.4; ablukada ×0.3.", "r_gold")
	if TechManager.has(p, "espionage"):
		for op: String in DiplomacyManager.SPY_COSTS:
			UIKit.button(acts, "%s (%d)" % [DiplomacyManager.SPY_NAMES[op], int(DiplomacyManager.SPY_COSTS[op])],
				func() -> Variant: return done.call(DiplomacyManager.spy_op(p, f, op)), "Casusluk operasyonu")
	var mc: int = DiplomacyManager.main_city(f)
	if mc >= 0:
		UIKit.button(acts, "Haritada göster", func() -> String:
			focus_city_requested.emit(mc)
			return "")


func _victory(b: VBoxContainer) -> void:
	var p: int = GameManager.PLAYER_ID
	var t: Dictionary = EconomyManager.faction_totals(p)
	var rows: Array = [
		["Askeri zafer", "Tüm şehirleri ele geçir", float(EconomyManager.cities_of(p).size()) / GameManager.CITY_COUNT,
			"%d / %d şehir" % [EconomyManager.cities_of(p).size(), GameManager.CITY_COUNT], UIKit.BAD, "unit_tank"],
		["Ekonomik zafer", "%s altın ve %d ticaret rotası" % [UIKit.fmt(VictoryManager.ECONOMIC_GOLD), VictoryManager.ECONOMIC_ROUTES],
			minf(t["gold"] / VictoryManager.ECONOMIC_GOLD, float(DiplomacyManager.routes_of(p).size()) / VictoryManager.ECONOMIC_ROUTES),
			"%s altın • %d rota" % [UIKit.fmt(t["gold"]), DiplomacyManager.routes_of(p).size()], UIKit.RES_COLORS["gold"], "r_gold"],
		["Bilimsel zafer", "Füzyon Projesi'ni tamamla", 1.0 if TechManager.has(p, "fusion_project") else float(TechManager.researched_count(p)) / TechManager.techs.size(),
			"%d / %d teknoloji" % [TechManager.researched_count(p), TechManager.techs.size()], UIKit.RES_COLORS["science"], "r_science"],
		["Diplomatik zafer", "%d müttefik" % VictoryManager.DIPLOMATIC_ALLIES, float(DiplomacyManager.allies_of(p).size()) / VictoryManager.DIPLOMATIC_ALLIES,
			"%d / %d müttefik" % [DiplomacyManager.allies_of(p).size(), VictoryManager.DIPLOMATIC_ALLIES], UIKit.GOOD, "n_globe"],
	]
	for r: Array in rows:
		var c: VBoxContainer = UIKit.card(b, r[0], r[4], r[5])
		UIKit.label(c, r[1], 13, UIKit.DIM)
		UIKit.bar(c, r[2], r[4], r[3], 20)
	UIKit.hint(b, "Oyun 2026'da biter; o ana kadar kimse kazanmazsa en güçlü devlet kazanır.")
