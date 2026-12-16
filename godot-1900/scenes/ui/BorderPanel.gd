extends BasePanel
## Sınır Güvenliği [B]: her komşu için cephe kartı — gerginlik, istihbarat, tehdit, sınır
## ordusu, mevzilenme, duruş, takviye / geri çekme ve ikonlu toplu tahkimat.


func _ready() -> void:
	_setup("Sınır Güvenliği", "f_bunker", 940, 620)
	BorderManager.changed.connect(func() -> void:
		if visible:
			_refresh())


func _signature() -> String:
	var p: int = GameManager.PLAYER_ID
	var sig: String = str(roundi(EconomyManager.faction_totals(p)["gold"] / 20.0))
	for g: int in BorderManager.neighbors_of(p):
		sig += "|%d:%d:%d" % [g, roundi(BorderManager.get_tension(p, g)), BorderManager.intel(p, g)]
		if BorderManager.has_front(p, g):
			var fr: Dictionary = BorderManager.front(p, g)
			sig += ":%s:%d:%d" % [str(fr["units"]), fr["stance"], roundi(float(fr["entrench"]) * 100.0)]
		sig += str(DiplomacyManager.is_at_war(p, g)) + str(roundi(BorderManager.threat(p, g) / 10.0))
	for pid: int in BorderManager.builds:
		sig += "b%d" % pid
	return sig


func _build(b: VBoxContainer) -> void:
	var p: int = GameManager.PLAYER_ID
	if not BorderManager.active:
		UIKit.hint(b, "Bu haritada il verisi yok.")
		return
	var g: GridContainer = UIKit.grid(b, 4)
	UIKit.stat(g, "unit_infantry", "SINIR BİRLİKLERİ", str(BorderManager.front_units_total(p)))
	UIKit.stat(g, "r_gold", "AYLIK BAKIM", UIKit.cost_text(BorderManager.upkeep(p)), UIKit.BAD)
	UIKit.stat(g, "f_bunker", "SINIR GÜCÜ", UIKit.fmt(BorderManager.front_power(p)))
	UIKit.stat(g, "", "İNŞA HALİNDE", str(BorderManager.builds.size()), UIKit.WARN)
	UIKit.hint(b, "Haritada bir ile tıklayarak tek tek tahkimat kurabilirsin. İstihbarat kapsaması olmayan sınırdan gelen baskın savunmayı %25 düşürür.")
	var nbs: Array[int] = BorderManager.neighbors_of(p)
	if nbs.is_empty():
		UIKit.hint(b, "Kara sınırın yok.")
	for nb: int in nbs:
		_front_card(b, p, nb)


func _front_card(b: VBoxContainer, p: int, g: int) -> void:
	var col: Color = DiplomacyManager.factions[g]["color"]
	var war: bool = DiplomacyManager.is_at_war(p, g)
	var ps: Array[int] = BorderManager.border_provinces(p, g)
	var c: VBoxContainer = UIKit.card(b, "", UIKit.BAD if war else col)
	var chips: HFlowContainer = UIKit.header(c, DiplomacyManager.get_faction_name(g), "%d sınır ili" % ps.size(), col)
	if war:
		UIKit.chip(chips, "SAVAŞ", UIKit.BAD)
	elif DiplomacyManager.is_allied(p, g):
		UIKit.chip(chips, "İttifak", UIKit.GOOD)
	else:
		UIKit.chip(chips, "Barış", UIKit.DIM)
	var intel: int = BorderManager.intel(p, g)
	UIKit.chip(chips, "İstihbarat %d  %s" % [intel, "KÖR" if intel == 0 else ("kısmi" if intel < 4 else "tam")],
		UIKit.BAD if intel == 0 else (UIKit.WARN if intel < 4 else UIKit.GOOD), "Kapsama 4 ve üzeri: düşman gücü kesin görünür.")
	var tens: float = BorderManager.get_tension(p, g)
	UIKit.bar_row(c, "Gerginlik", tens / 100.0, UIKit.GOOD if tens < 35.0 else (UIKit.WARN if tens < 70.0 else UIKit.BAD), "%d%%" % roundi(tens))
	var fr: Dictionary = BorderManager.front(p, g) if BorderManager.has_front(p, g) else {}
	UIKit.bar_row(c, "Mevzilenme", float(fr.get("entrench", 0.0)), Color("60a5fa"), "%d%%" % roundi(float(fr.get("entrench", 0.0)) * 100.0))
	var sg: GridContainer = UIKit.grid(c, 3)
	UIKit.stat(sg, "", "DÜŞMAN TEHDİDİ", BorderManager.threat_text(p, g), UIKit.BAD)
	UIKit.stat(sg, "f_bunker", "SAVUNMA GÜCÜMÜZ", UIKit.fmt(BorderManager.front_defense(p, g)), UIKit.GOOD)
	var units: Dictionary = fr.get("units", {})
	UIKit.stat(sg, "unit_infantry", "SINIR ORDUSU", MilitaryManager.garrison_text(units) if not units.is_empty() else "yok",
		Color.WHITE if not units.is_empty() else UIKit.DIM)
	# Duruş + takviye
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	c.add_child(row)
	UIKit.label(row, "Duruş", 12, UIKit.DIM)
	var names: Array = []
	var tips: Array = []
	for s: Dictionary in BorderManager.STANCES:
		names.append(s["name"])
		tips.append(s["desc"])
	var seg: HBoxContainer = UIKit.segmented(row, names, int(fr.get("stance", 1)), func(i: int) -> void:
		BorderManager.set_stance(p, g, i)
		redraw(), tips)
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var home: int = BorderManager._home_city(p, g)
	var home_name: String = EconomyManager.cities[home]["name"] if home >= 0 else "-"
	UIKit.button(row, "+ Takviye (%s ½)" % home_name, func() -> String:
		var e: String = BorderManager.assign(p, g, home, 0.5) if home >= 0 else "Şehir yok"
		redraw()
		return e, "En yakın şehrin garnizonunun yarısını bu sınıra gönderir.", "unit_infantry")
	UIKit.button(row, "Geri çek", func() -> String:
		var e: String = BorderManager.withdraw(p, g, 1.0)
		redraw()
		return e, "Sınır birliklerini en yakın şehre döndürür.")
	# Toplu tahkimat
	UIKit.label(c, "TOPLU TAHKİMAT (tüm sınır illerine +1 seviye)", 11, UIKit.DIM)
	var tg: GridContainer = UIKit.grid(c, 4, 4)
	for t: String in BorderManager.FORT_ORDER:
		var d: Dictionary = BorderManager.FORTS[t]
		var avg: float = BorderManager._avg_level(p, g, t)
		var cost: Dictionary = BorderManager.fort_cost(t, 0)
		UIKit.tile(tg, "f_" + t, d["name"], "ort. %.1f / %d  •  ~%d sanayi %d altın" % [avg, int(d["max"]), roundi(cost["industry"]), roundi(cost["gold"])],
			"%s\n%s\nSüre: %d ay. Maliyet seviye ile artar." % [d["name"], d["desc"], int(d["months"])],
			func() -> String:
				if String(d["tech"]) != "" and not TechManager.has(p, d["tech"]):
					return "Gerekli: " + String(TechManager.techs[d["tech"]]["name"])
				if avg >= float(d["max"]):
					return "En üst seviye"
				return "",
			func() -> String: return BorderManager.fortify_border(p, g, t), _tiles, redraw)
