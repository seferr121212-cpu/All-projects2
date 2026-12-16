extends BasePanel
## Ordu & Donanma [K]: kuvvet özeti, seferberlik, savaş yorgunluğu, filo görevleri,
## deniz hâkimiyeti, deniz ticareti ve harekâttaki ordular.


func _ready() -> void:
	_setup("Ordu & Donanma", "unit_tank", 900, 600, ["Genel", "Donanma", "Harekât"])
	NavalManager.changed.connect(func() -> void:
		if visible:
			_refresh())


func _signature() -> String:
	var p: int = GameManager.PLAYER_ID
	return "%d|%d|%s|%d|%s|%d" % [GameManager.total_months(), MilitaryManager.mob_level(p),
		str(MilitaryManager.total_units(p)), MilitaryManager.armies.size(), str(NavalManager.fleet(p)), roundi(EconomyManager.faction_totals(p)["gold"] / 50.0)]


func _build(b: VBoxContainer) -> void:
	match _tab:
		0: _general(b)
		1: _navy(b)
		2: _ops(b)


func _general(b: VBoxContainer) -> void:
	var p: int = GameManager.PLAYER_ID
	var units: Dictionary = MilitaryManager.total_units(p)
	var g: GridContainer = UIKit.grid(b, 4)
	UIKit.stat(g, "unit_infantry", "TOPLAM BİRLİK", str(MilitaryManager.units_count(units)))
	UIKit.stat(g, "unit_tank", "KARA GÜCÜ", str(roundi(MilitaryManager.faction_power(p))), UIKit.WARN, "Garnizon + ordular + sınır birlikleri saldırı gücü")
	UIKit.stat(g, "ship_dreadnought", "DONANMA GÜCÜ", str(roundi(NavalManager.strength(p))), Color("38bdf8"))
	var upkeep: float = MilitaryManager.army_upkeep(p) + NavalManager.upkeep(p) + BorderManager.upkeep(p)
	UIKit.stat(g, "r_gold", "AYLIK BAKIM", UIKit.cost_text(upkeep), UIKit.BAD, "Ordu %.1f • Donanma %.1f • Sınır %.1f" % [
		MilitaryManager.army_upkeep(p), NavalManager.upkeep(p), BorderManager.upkeep(p)])

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	b.add_child(row)
	# Seferberlik
	var mc: VBoxContainer = UIKit.card(row, "Seferberlik", Color("f87171"), "r_manpower")
	mc.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lvl: int = MilitaryManager.mob_level(p)
	var names: Array = []
	var tips: Array = []
	for m: Dictionary in MilitaryManager.MOBILIZATION:
		names.append(m["name"])
		tips.append(m["desc"])
	UIKit.segmented(mc, names, lvl, func(i: int) -> void:
		var err: String = MilitaryManager.set_mobilization(p, i)
		if err != "":
			GameManager.notify(err, "bad")
		redraw(), tips)
	var m: Dictionary = MilitaryManager.MOBILIZATION[lvl]
	var mg: GridContainer = UIKit.grid(mc, 3, 4)
	_mult_stat(mg, "r_manpower", "İŞGÜCÜ", m["manpower"])
	_mult_stat(mg, "r_industry", "SANAYİ", m["industry"])
	_mult_stat(mg, "r_gold", "ALTIN", m["gold"])
	_mult_stat(mg, "r_food", "GIDA", m["food"])
	_mult_stat(mg, "r_manpower", "İŞGÜCÜ TAVANI", m["cap"])
	UIKit.stat(mg, "", "İSTİKRAR", "%+d" % roundi(m["stability"]), UIKit.BAD if m["stability"] < 0 else UIKit.GOOD)
	UIKit.hint(mc, "Terhis (sivilleştirme): şehir panelinde Ordu sekmesinden birlikleri dağıt; işgücünün %70'i geri gelir, bakım düşer.")
	# Yorgunluk
	var ec: VBoxContainer = UIKit.card(row, "Savaş yorgunluğu", Color("fbbf24"))
	ec.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ex: float = MilitaryManager.get_exhaustion(p)
	UIKit.bar(ec, ex / 100.0, UIKit.GOOD if ex < 35.0 else (UIKit.WARN if ex < 70.0 else UIKit.BAD), "%d / 100" % roundi(ex), 20)
	UIKit.kv(ec, "İstikrar etkisi", UIKit.cost_text(ex * 0.12), UIKit.BAD if ex > 0.5 else UIKit.DIM)
	UIKit.kv(ec, "Aktif savaşlar", str(DiplomacyManager.enemies_of(p).size()))
	UIKit.hint(ec, "Kayıplar ve uzun savaşlar yorgunluğu artırır; barışta ayda 2 puan azalır. Yorgun düşman barışa daha kolay yanaşır.")
	# Kuvvet dağılımı
	var dc: VBoxContainer = UIKit.card(b, "Kuvvet dağılımı", Color("94a3b8"))
	var dg: GridContainer = UIKit.grid(dc, 4, 4)
	for uid: String in GameManager.units:
		if units.get(uid, 0) > 0:
			UIKit.stat(dg, "unit_" + uid, GameManager.units[uid]["name"].to_upper(), "%d" % units[uid], Color.WHITE,
				"Bakım %.1f altın/ay" % MilitaryManager.unit_upkeep(p, { uid: units[uid] }))
	if units.is_empty():
		UIKit.hint(dc, "Hiç birliğin yok. Kışlası olan bir şehirde asker eğit.")
	var where: Dictionary = { "Garnizonlarda": 0, "Sınır cephelerinde": BorderManager.front_units_total(p), "Harekâtta": 0 }
	for cid: int in EconomyManager.cities_of(p):
		where["Garnizonlarda"] += MilitaryManager.units_count(EconomyManager.cities[cid]["garrison"])
	for a: Dictionary in MilitaryManager.armies.values():
		if a["owner"] == p:
			where["Harekâtta"] += MilitaryManager.units_count(a["units"])
	var wf: HFlowContainer = HFlowContainer.new()
	wf.add_theme_constant_override("h_separation", 6)
	dc.add_child(wf)
	for k: String in where:
		UIKit.chip(wf, "%s: %d" % [k, where[k]], Color("94a3b8"))


func _mult_stat(g: GridContainer, icon_name: String, cap: String, v: float) -> void:
	var col: Color = UIKit.DIM if is_equal_approx(v, 1.0) else (UIKit.GOOD if v > 1.0 else UIKit.BAD)
	UIKit.stat(g, icon_name, cap, "×%.2f" % v, col)


func _navy(b: VBoxContainer) -> void:
	var p: int = GameManager.PLAYER_ID
	if not NavalManager.has_navy_access(p):
		UIKit.hint(b, "Kıyı şehrin yok: donanma kuramazsın. Bir kıyı şehri fethet ya da müttefik ticaretine güven.")
		return
	var fl: Dictionary = NavalManager.fleet(p)
	var g: GridContainer = UIKit.grid(b, 4)
	UIKit.stat(g, "ship_frigate", "GEMİ", str(NavalManager.ship_count(p)))
	UIKit.stat(g, "ship_dreadnought", "SALDIRI / SAVUNMA", "%d / %d" % [roundi(NavalManager.attack_power(p)), roundi(NavalManager.defense_power(p))], Color("38bdf8"))
	UIKit.stat(g, "ship_destroyer", "DENİZALTI AVI / AKIN", "%d / %d" % [roundi(NavalManager.asw_power(p)), roundi(NavalManager.raid_power(p))], Color("a78bfa"))
	UIKit.stat(g, "r_gold", "BAKIM", UIKit.cost_text(NavalManager.upkeep(p), "/ay"), UIKit.BAD)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	b.add_child(row)
	# Filo
	var fc: VBoxContainer = UIKit.card(row, "Filo", Color("38bdf8"), "ship_frigate")
	fc.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fc.get_parent().custom_minimum_size.x = 380
	var base: int = NavalManager.base_city(p)
	UIKit.kv(fc, "Üs", EconomyManager.cities[base]["name"] if base >= 0 else "—")
	if fl["ships"].is_empty():
		UIKit.hint(fc, "Filo boş. Limanı olan kıyı şehrinde (şehir paneli → Donanma) gemi inşa et.")
	for sid: String in fl["ships"]:
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		fc.add_child(h)
		UIKit.icon(h, "ship_" + sid, 40)
		var l: Label = UIKit.label(h, "%d × %s" % [fl["ships"][sid], GameManager.ships[sid]["name"]], 14)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIKit.button(h, "Hurdaya ayır", func() -> String:
			var e: String = NavalManager.scrap(p, sid, 1)
			redraw()
			return e, "1 gemiyi sök: altın maliyetinin %20'si ve işgücünün yarısı geri gelir")
	var cs: Array[int] = NavalManager.coastal_cities(p)
	if cs.size() > 1:
		var names: Array = []
		for cid: int in cs:
			names.append(EconomyManager.cities[cid]["name"])
		UIKit.label(fc, "ÜS SEÇ", 11, UIKit.DIM)
		UIKit.segmented(fc, names, cs.find(base), func(i: int) -> void:
			fl["base"] = cs[i]
			NavalManager.changed.emit()
			redraw())
	# Görev
	var mc: VBoxContainer = UIKit.card(row, "Görev", Color("fbbf24"))
	mc.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var mnames: Array = []
	var tips: Array = []
	for k: String in NavalManager.MISSION_ORDER:
		mnames.append(NavalManager.MISSIONS[k]["name"])
		tips.append(NavalManager.MISSIONS[k]["desc"])
	var cur: int = NavalManager.MISSION_ORDER.find(fl["mission"])
	var targets: Array[int] = []
	for e: int in DiplomacyManager.enemies_of(p):
		if NavalManager.has_navy_access(e):
			targets.append(e)
	var mg: GridContainer = UIKit.grid(mc, 2, 4)
	for i: int in mnames.size():
		var key: String = NavalManager.MISSION_ORDER[i]
		var bt: Button = UIKit.button(mg, mnames[i], func() -> String:
			var tgt: int = int(fl["target"]) if targets.has(int(fl["target"])) else (targets[0] if not targets.is_empty() else -1)
			var e: String = NavalManager.set_mission(p, key, tgt)
			redraw()
			return e, tips[i])
		bt.toggle_mode = true
		bt.button_pressed = i == cur
		bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.hint(mc, NavalManager.MISSIONS[fl["mission"]]["desc"])
	if NavalManager.MISSIONS[fl["mission"]]["target"]:
		UIKit.label(mc, "HEDEF", 11, UIKit.DIM)
		var tf: HFlowContainer = HFlowContainer.new()
		mc.add_child(tf)
		for e: int in targets:
			var tb: Button = UIKit.button(tf, DiplomacyManager.get_faction_name(e), func() -> String:
				var err: String = NavalManager.set_mission(p, fl["mission"], e)
				redraw()
				return err)
			tb.toggle_mode = true
			tb.button_pressed = int(fl["target"]) == e
	# Deniz hâkimiyeti
	var sc: VBoxContainer = UIKit.card(b, "Deniz dengesi", Color("a78bfa"))
	var any: bool = false
	for e: int in DiplomacyManager.alive_factions():
		if e == p or not NavalManager.has_navy_access(e):
			continue
		var war: bool = DiplomacyManager.is_at_war(p, e)
		if not war and NavalManager.ship_count(e) == 0:
			continue
		any = true
		var mine: float = NavalManager.strength(p)
		var theirs: float = NavalManager.strength(e)
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		sc.add_child(h)
		var n: Label = UIKit.label(h, DiplomacyManager.get_faction_name(e) + ("  ⚔" if war else ""), 13, UIKit.BAD if war else UIKit.DIM)
		n.custom_minimum_size.x = 130
		UIKit.bar(h, mine / maxf(1.0, mine + theirs), Color("38bdf8"), "Biz %d  —  %d onlar" % [roundi(mine), roundi(theirs)])
		var tag: String = ""
		if NavalManager.has_supremacy(p, e):
			tag = "Hâkimiyet bizde"
		elif NavalManager.is_blockaded(p) and int(NavalManager.blockaded[p]) == e:
			tag = "ABLUKADAYIZ"
		if tag != "":
			UIKit.chip(h, tag, UIKit.GOOD if tag.begins_with("Hâk") else UIKit.BAD)
	if not any:
		UIKit.hint(sc, "Rakip donanma yok.")
	# Deniz ticareti
	var tc: VBoxContainer = UIKit.card(b, "Deniz ticareti", Color("fde047"), "r_gold")
	var routes: Array[int] = DiplomacyManager.routes_of(p)
	if routes.is_empty():
		UIKit.hint(tc, "Ticaret rotan yok (Diplomasi → Ticaret). İki tarafın da limanı varsa rota deniz yolu olur: gelir ×1.4, ama abluka ve akınlara açıktır.")
	for r: int in routes:
		var sea: bool = NavalManager.is_sea_route(p, r)
		UIKit.kv(tc, "%s  (%s)" % [DiplomacyManager.get_faction_name(r), "Deniz" if sea else "Kara"], "×%.2f" % NavalManager.route_factor(p, r),
			Color("38bdf8") if sea else UIKit.DIM)
	if NavalManager.raid_loss.has(p):
		UIKit.kv(tc, "Bu ay akınlarla kayıp", "−%d altın" % roundi(NavalManager.raid_loss[p]), UIKit.BAD)
	if NavalManager.is_blockaded(p):
		UIKit.chip(tc, "Kıyıların ABLUKA altında: deniz ticareti −%70, kıyı şehirleri altın −%20", UIKit.BAD)


func _ops(b: VBoxContainer) -> void:
	var p: int = GameManager.PLAYER_ID
	var mine: int = 0
	var c1: VBoxContainer = UIKit.card(b, "Harekâttaki ordularımız", Color("3b82f6"), "unit_infantry")
	var c2: VBoxContainer = UIKit.card(b, "Bize yönelen düşman orduları", Color("f87171"))
	var incoming: int = 0
	for a: Dictionary in MilitaryManager.armies.values():
		var to: Dictionary = EconomyManager.cities[a["to"]]
		if a["owner"] == p:
			mine += 1
			_army_row(c1, a, to)
		elif to["owner"] == p:
			incoming += 1
			_army_row(c2, a, to)
	if mine == 0:
		UIKit.hint(c1, "Hareket hâlinde ordun yok. Şehrini seç, hedef şehre sağ tıkla.")
	if incoming == 0:
		UIKit.hint(c2, "Görünürde tehdit yok.")


func _army_row(parent: VBoxContainer, a: Dictionary, to: Dictionary) -> void:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	parent.add_child(h)
	var col: Color = DiplomacyManager.factions[a["owner"]]["color"]
	var strip: ColorRect = ColorRect.new()
	strip.color = col
	strip.custom_minimum_size = Vector2(4, 0)
	h.add_child(strip)
	var ic: String = ""
	if a.get("at_sea", false):
		ic = "ship_frigate"
	elif not a["units"].is_empty():
		ic = "unit_" + String(a["units"].keys()[0])
	UIKit.icon(h, ic, 30)
	var l: Label = UIKit.label(h, "%s → %s" % [EconomyManager.cities[a["from"]]["name"], to["name"]], 14)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.label(h, MilitaryManager.garrison_text(a["units"]), 12, UIKit.DIM)
	var eta: float = a["pos"].distance_to(to["pos"]) / maxf(1.0, a["speed"])
	UIKit.chip(h, "~%d ay" % ceili(eta), Color("94a3b8"))
	if a.get("amphibious", false):
		UIKit.chip(h, "Çıkarma", Color("38bdf8"))
	if a.get("retreat", false):
		UIKit.chip(h, "Geri çekiliyor", UIKit.WARN)
