extends BasePanel
## Ordu & Donanma [K]: kuvvet özeti, seferberlik, savaş yorgunluğu, filo görevleri,
## deniz hâkimiyeti, deniz ticareti ve harekâttaki ordular.


func _ready() -> void:
	_setup("Ordu & Donanma", "unit_tank", 940, 600, ["Genel", "Donanma", "Harekât", "İkmal", "Komutanlar", "Tümenler"])
	for sig: Signal in [NavalManager.changed, GeneralManager.changed, SupplyManager.changed]:
		sig.connect(func() -> void:
			if visible:
				_refresh())


func _signature() -> String:
	var p: int = GameManager.PLAYER_ID
	return "%d|%d|%s|%d|%s|%d" % [GameManager.total_months(), MilitaryManager.mob_level(p),
		str(MilitaryManager.total_units(p)), MilitaryManager.armies.size(), str(NavalManager.fleet(p)), roundi(EconomyManager.faction_totals(p)["gold"] / 50.0)] \
		+ "|%s|%s|%d" % [str(GeneralManager.of(p)), str(MilitaryManager.templates_of(p)), int(SupplyManager.show_map)]


func _build(b: VBoxContainer) -> void:
	match _tab:
		0: _general(b)
		1: _navy(b)
		2: _ops(b)
		3: _supply(b)
		4: _generals(b)
		5: _divisions(b)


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


# --- İkmal ------------------------------------------------------------------------------------

func _supply(b: VBoxContainer) -> void:
	var p: int = GameManager.PLAYER_ID
	var g: GridContainer = UIKit.grid(b, 4)
	var depots: int = 0
	for cid: int in EconomyManager.cities_of(p):
		depots += SupplyManager.depot_level(cid)
	UIKit.stat(g, "b_depot", "İKMAL MENZİLİ", "%d km" % roundi(SupplyManager.range_of(p) / 4.0), Color("a3e635"),
		"Demiryolları, İçten Yanmalı Motor (kamyon) ve Lojistik teknolojileri menzili uzatır.")
	UIKit.stat(g, "b_depot", "LOJİSTİK MERKEZİ", "%d seviye" % depots, Color.WHITE)
	var avg: float = SupplyManager.avg_army_ratio(p)
	UIKit.stat(g, "unit_infantry", "ORDU İKMALİ", "%d%%" % roundi(avg * 100.0), _rc(avg), "Hareketteki orduların ortalama ikmal oranı")
	UIKit.stat(g, "", "MEVSİM", "Kış −%15" if SupplyManager.winter_mult() < 1.0 else "Normal", UIKit.WARN if SupplyManager.winter_mult() < 1.0 else UIKit.DIM)
	var tb: Button = UIKit.button(b, ("🗺 İkmal haritasını gizle" if SupplyManager.show_map else "🗺 İkmal haritasını göster") + "  [Y]", func() -> String:
		SupplyManager.show_map = not SupplyManager.show_map
		SupplyManager.changed.emit()
		return "", "İllerin ikmal değeri, lojistik merkezleri ve ordulara giden ikmal kolları")
	tb.toggle_mode = true
	tb.button_pressed = SupplyManager.show_map
	UIKit.hint(b, "İkmal oranı %100'ün altına düşen ordunun saldırısı azalır (en fazla −%50); %50'nin altında her ay erir. Tank ve mekanize birlikler piyadeden 2 kat fazla ikmal ister. Düşman toprağında ikmal −%40, düşman hava üstünlüğünde ikmal yolları bombalanır.")
	# Ordular
	var ac: VBoxContainer = UIKit.card(b, "Ordularımızın ikmali", Color("3b82f6"), "unit_infantry")
	var any: bool = false
	for a: Dictionary in MilitaryManager.armies.values():
		if int(a["owner"]) != p:
			continue
		any = true
		var r: float = SupplyManager.army_ratio(a)
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		ac.add_child(h)
		var l: Label = UIKit.label(h, "→ %s" % EconomyManager.cities[a["to"]]["name"], 13)
		l.custom_minimum_size.x = 150
		var bar: ProgressBar = UIKit.bar(h, r, _rc(r), "İkmal %d%%  •  ihtiyaç %d  •  %s" % [roundi(r * 100.0), roundi(SupplyManager.need(a["units"])),
			MilitaryManager.garrison_text(a["units"])])
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not any:
		UIKit.hint(ac, "Hareket hâlinde ordu yok.")
	# Cepheler
	var fc: VBoxContainer = UIKit.card(b, "Cephe ikmali", Color("f87171"), "f_trench")
	var anyf: bool = false
	for e: int in BorderManager.neighbors_of(p):
		if not BorderManager.has_front(p, e) or BorderManager.front(p, e)["units"].is_empty():
			continue
		anyf = true
		var r2: float = SupplyManager.front_ratio(p, e)
		var h2: HBoxContainer = HBoxContainer.new()
		h2.add_theme_constant_override("separation", 8)
		fc.add_child(h2)
		var l2: Label = UIKit.label(h2, "%s sınırı" % DiplomacyManager.get_faction_name(e), 13)
		l2.custom_minimum_size.x = 150
		var b2: ProgressBar = UIKit.bar(h2, r2, _rc(r2), "İkmal %d%%  •  %d birlik  •  savunma ×%.2f" % [roundi(r2 * 100.0),
			MilitaryManager.units_count(BorderManager.front(p, e)["units"]), 0.7 + 0.3 * r2])
		b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not anyf:
		UIKit.hint(fc, "Sınırlarda konuşlu birlik yok (Sınırlar paneli, B).")
	# Lojistik merkezleri
	var dc: VBoxContainer = UIKit.card(b, "Lojistik merkezleri", Color("a3e635"), "b_depot")
	for cid: int in EconomyManager.cities_of(p):
		var c: Dictionary = EconomyManager.cities[cid]
		var lv: int = SupplyManager.depot_level(cid)
		var h3: HBoxContainer = HBoxContainer.new()
		h3.add_theme_constant_override("separation", 8)
		dc.add_child(h3)
		var l3: Label = UIKit.label(h3, "%s  %s" % [c["name"], UIKit.pips(lv, SupplyManager.DEPOT_MAX)], 13)
		l3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIKit.label(h3, "ikmal gücü %.1f" % SupplyManager.hub_power(cid), 12, UIKit.DIM)
		if int(c.get("depot_build", 0)) > 0:
			UIKit.chip(h3, "🏗 %d ay" % int(c["depot_build"]), UIKit.WARN)
		elif lv < SupplyManager.DEPOT_MAX:
			var cost: Dictionary = SupplyManager.depot_cost(cid)
			var bt: Button = UIKit.button(h3, "Seviye %d  (%d🏭 %d💰)" % [lv + 1, roundi(cost["industry"]), roundi(cost["gold"])], func() -> String:
				var err: String = SupplyManager.build_depot(cid)
				redraw()
				return err, "2 ay sürer. 2. seviyeden sonrası Demiryolları ister.")
			bt.disabled = SupplyManager.can_build_depot(cid) != ""


func _rc(r: float) -> Color:
	return UIKit.GOOD if r >= 0.8 else (UIKit.WARN if r >= 0.5 else UIKit.BAD)


# --- Komutanlar --------------------------------------------------------------------------------

func _generals(b: VBoxContainer) -> void:
	var p: int = GameManager.PLAYER_ID
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	b.add_child(top)
	var info: Label = UIKit.label(top, "Komutanlar: %d / %d" % [GeneralManager.of(p).size(), GeneralManager.max_generals(p)], 14)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rb: Button = UIKit.button(top, "🎖 Komutan ata  (%d💰)" % roundi(GeneralManager.recruit_cost(p)), func() -> String:
		var err: String = GeneralManager.recruit(p)
		redraw()
		return err, "Yeni bir tuğgeneral. Sınır şehir sayısıyla artar.")
	rb.disabled = GeneralManager.can_recruit(p) != ""
	UIKit.hint(b, "Taarruz ordusundaki komutan, gönderdiğin bir sonraki orduya komuta eder (saldırı, ikmal, arazi). Cephe komutanı o sınırdaki birliklerin savunmasını ve ikmalini artırır. Muharebeler deneyim kazandırır; terfide yetenek ve özellik gelir.")
	var enemies: Array = BorderManager.neighbors_of(p)
	for gen: Dictionary in GeneralManager.of(p):
		var card: VBoxContainer = UIKit.card(b, "", UITheme.GOLD if int(gen["rank"]) >= 3 else Color("94a3b8"))
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)
		var pic: PanelContainer = PanelContainer.new()
		pic.add_theme_stylebox_override("panel", UITheme.box(Color("1a2230"), 10, DiplomacyManager.factions[p]["color"], 2, 2, 2))
		row.add_child(pic)
		UIKit.icon(pic, GeneralManager.portrait(gen), 84)
		var col: VBoxContainer = VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 3)
		row.add_child(col)
		var hh: HBoxContainer = HBoxContainer.new()
		col.add_child(hh)
		var nl: Label = UIKit.label(hh, "%s  %s" % ["★".repeat(int(gen["rank"]) + 1), GeneralManager.title(gen)], 17, UITheme.GOLD)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIKit.label(hh, "%d yaş • %d zafer / %d yenilgi" % [GeneralManager.age(gen), int(gen["wins"]), int(gen["losses"])], 12, UIKit.DIM)
		var sk: GridContainer = UIKit.grid(col, 4, 4)
		for k: Array in [["atk", "Saldırı", Color("f87171")], ["def", "Savunma", Color("60a5fa")], ["log", "Lojistik", Color("a3e635")], ["plan", "Planlama", Color("fbbf24")]]:
			var v: VBoxContainer = VBoxContainer.new()
			v.add_theme_constant_override("separation", 0)
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sk.add_child(v)
			UIKit.label(v, "%s %d" % [k[1], int(gen[k[0]])], 11, UIKit.DIM)
			UIKit.bar(v, float(gen[k[0]]) / GeneralManager.SKILL_MAX, k[2], "", 8)
		var nx: int = int(gen["rank"]) + 1
		if nx < GeneralManager.RANKS.size():
			UIKit.bar(col, float(gen["xp"]) / GeneralManager.RANK_XP[nx], Color("a78bfa"), "Deneyim %d / %d → %s" % [int(gen["xp"]), GeneralManager.RANK_XP[nx], GeneralManager.RANKS[nx]], 12)
		var tf: HFlowContainer = HFlowContainer.new()
		tf.add_theme_constant_override("h_separation", 4)
		col.add_child(tf)
		for t: String in gen["traits"]:
			UIKit.chip(tf, "%s %s" % [GeneralManager.TRAITS[t]["icon"], GeneralManager.TRAITS[t]["name"]], Color("c4b5fd"), GeneralManager.TRAITS[t]["desc"])
		if (gen["traits"] as Array).is_empty():
			UIKit.chip(tf, "Özellik yok", UIKit.DIM)
		# Görev
		var opts: Array = ["reserve", "army"]
		var names: Array = ["Yedek", "Taarruz ordusu"]
		for e: int in enemies:
			opts.append("front:%d" % e)
			names.append("Cephe: " + DiplomacyManager.get_faction_name(e) + (" ⚔" if DiplomacyManager.is_at_war(p, e) else ""))
		var id: int = int(gen["id"])
		var ah: HBoxContainer = HBoxContainer.new()
		ah.add_theme_constant_override("separation", 6)
		col.add_child(ah)
		UIKit.label(ah, "GÖREV", 11, UIKit.DIM)
		var ob: OptionButton = OptionButton.new()
		ob.add_theme_font_size_override("font_size", 13)
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ah.add_child(ob)
		for i: int in names.size():
			ob.add_item(names[i])
			if opts[i] == gen["assign"]:
				ob.select(i)
		ob.item_selected.connect(func(i: int) -> void:
			GeneralManager.set_assign(id, opts[i])
			redraw())
		UIKit.button(ah, "Görevden al", func() -> String:
			GeneralManager.dismiss(id)
			redraw()
			return "", "Komutanı emekliye ayır")


# --- Tümenler ----------------------------------------------------------------------------------

func _divisions(b: VBoxContainer) -> void:
	var p: int = GameManager.PLAYER_ID
	UIKit.hint(b, "Tümen şablonu, bir şehirde tek seferde eğitilen birlik bileşimidir (şehir paneli → Ordu → Tümen eğit). Doğru bileşim birleşik silah bonusu verir: piyade + %15–50 topçu +%10, en az %25 tank + piyade/mekanize +%15, mekanize + topçu +%5, 4+ birlik türü +%5 (en fazla +%25).")
	var ts: Array = MilitaryManager.templates_of(p)
	for ti: int in ts.size():
		var t: Dictionary = ts[ti]
		var units: Dictionary = t["units"]
		var bonus: String = MilitaryManager.combined_text(units)
		var card: VBoxContainer = UIKit.card(b, String(t["name"]), Color("f87171") if bonus == "" else UIKit.GOOD, "u_division")
		var nh: HBoxContainer = HBoxContainer.new()
		nh.add_theme_constant_override("separation", 6)
		card.add_child(nh)
		var le: LineEdit = LineEdit.new()
		le.text = String(t["name"])
		le.custom_minimum_size.x = 260
		le.text_submitted.connect(func(s: String) -> void:
			t["name"] = s.strip_edges() if s.strip_edges() != "" else t["name"]
			redraw())
		le.focus_exited.connect(func() -> void:
			if le.text.strip_edges() != "":
				t["name"] = le.text.strip_edges())
		nh.add_child(le)
		var cost: Dictionary = MilitaryManager.template_cost(p, units)
		var st: Label = UIKit.label(nh, "⚔ %d  🛡 %d  •  %d👤 %d🏭 %d💰  •  %d ay  •  ikmal ihtiyacı %d" % [roundi(MilitaryManager.power_attack(units, p)),
			roundi(MilitaryManager.power_defense(units, p)), roundi(cost["manpower"]), roundi(cost["industry"]), roundi(cost["gold"]),
			int(cost["months"]), roundi(SupplyManager.need(units))], 12, UIKit.DIM)
		st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIKit.button(nh, "Sil", func() -> String:
			ts.remove_at(ti)
			redraw()
			return "", "Şablonu sil")
		var ug: GridContainer = UIKit.grid(card, 4, 6)
		for uid: String in GameManager.units:
			if GameManager.units[uid].get("hidden", false):
				continue
			var locked: bool = not TechManager.is_unit_unlocked(p, uid)
			var cell: HBoxContainer = HBoxContainer.new()
			cell.add_theme_constant_override("separation", 3)
			ug.add_child(cell)
			var ic: TextureRect = UIKit.icon(cell, "unit_" + uid, 30)
			if locked:
				ic.modulate = Color(1, 1, 1, 0.35)
			var nl: Label = UIKit.label(cell, "%s\n× %d" % [GameManager.units[uid]["name"], int(units.get(uid, 0))], 11, UIKit.DIM if locked else Color.WHITE)
			nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var minus: Button = UIKit.button(cell, "−", func() -> String:
				units[uid] = int(units.get(uid, 0)) - 1
				if int(units[uid]) <= 0:
					units.erase(uid)
				redraw()
				return "")
			minus.disabled = int(units.get(uid, 0)) <= 0
			var plus: Button = UIKit.button(cell, "+", func() -> String:
				if MilitaryManager.units_count(units) >= MilitaryManager.TEMPLATE_MAX_UNITS:
					return "Tümen en fazla %d birlik" % MilitaryManager.TEMPLATE_MAX_UNITS
				units[uid] = int(units.get(uid, 0)) + 1
				redraw()
				return "", "Kilitli birlik de eklenebilir ama teknoloji gelene kadar eğitilemez")
		UIKit.chip(card, ("Birleşik silah: " + bonus) if bonus != "" else "Birleşik silah bonusu yok", UIKit.GOOD if bonus != "" else UIKit.DIM)
	if ts.size() < MilitaryManager.TEMPLATE_MAX:
		UIKit.button(b, "＋ Yeni tümen şablonu", func() -> String:
			ts.append({ "name": "Yeni Tümen %d" % (ts.size() + 1), "units": { "infantry": 4 } })
			redraw()
			return "")
