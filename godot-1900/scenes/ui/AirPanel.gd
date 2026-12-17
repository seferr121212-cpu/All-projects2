extends BasePanel
## Hava Kuvvetleri [H]: hava üsleri ve uçak üretimi, hava grupları ve görevleri, hava sahaları ve üstünlük.

const ROLE_NAMES: Dictionary = { "fighter": "Avcı", "cas": "Yakın destek", "strategic": "Bombardıman", "naval": "Deniz saldırı" }
const ROLE_COLORS: Dictionary = { "fighter": Color("60a5fa"), "cas": Color("fbbf24"), "strategic": Color("f87171"), "naval": Color("38bdf8") }


func _ready() -> void:
	_setup("Hava Kuvvetleri", "u_air", 960, 600, ["Üsler & Üretim", "Hava Grupları", "Hava Sahası"])
	AirManager.changed.connect(func() -> void:
		if visible:
			_refresh())


func _signature() -> String:
	var p: int = GameManager.PLAYER_ID
	var s: String = "%d|%d|%d" % [GameManager.total_months(), AirManager.plane_count(p), roundi(EconomyManager.faction_totals(p)["gold"] / 40.0)]
	for w: Dictionary in AirManager.wings_of(p):
		s += "|%d:%d:%s:%d:%d" % [w["id"], w["n"], w["mission"], w["region"], w["base"]]
	return s


func _build(b: VBoxContainer) -> void:
	var p: int = GameManager.PLAYER_ID
	if not AirManager.has_aviation(p):
		var c: VBoxContainer = UIKit.card(b, "Havacılık henüz yok", Color("94a3b8"), "u_air")
		UIKit.hint(c, "Hava kuvvetleri kurmak için Dünya Savaşları çağındaki \"Havacılık\" teknolojisini araştır (Teknoloji paneli, T). Sonra şehirlerde hava üssü inşa edip avcı ve bombardıman uçakları üretebilirsin.")
		_roadmap(b)
		return
	_summary(b)
	match _tab:
		0: _bases(b)
		1: _wings(b)
		2: _airspace(b)


func _summary(b: VBoxContainer) -> void:
	var p: int = GameManager.PLAYER_ID
	var g: GridContainer = UIKit.grid(b, 4)
	UIKit.stat(g, "a_fighter", "UÇAK", "%d" % AirManager.plane_count(p), Color.WHITE, "Üslerdeki tüm uçaklar")
	UIKit.stat(g, "a_jet_fighter", "HAVA GÜCÜ", "%d" % roundi(AirManager.strength(p)), Color("60a5fa"))
	UIKit.stat(g, "a_base", "HAVA ÜSSÜ", "%d" % AirManager.bases_of(p).size(), Color("a3e635"))
	UIKit.stat(g, "r_gold", "BAKIM", UIKit.cost_text(AirManager.upkeep(p), "/ay"), UIKit.BAD, "Uçak bakımı göreve göre değişir; üs seviyesi başına +1")


# --- Üsler & Üretim ---------------------------------------------------------------------

func _bases(b: VBoxContainer) -> void:
	var p: int = GameManager.PLAYER_ID
	for cid: int in EconomyManager.cities_of(p):
		var c: Dictionary = EconomyManager.cities[cid]
		var lvl: int = AirManager.base_level(cid)
		var card: VBoxContainer = UIKit.card(b, "%s  %s" % [c["name"], UIKit.pips(lvl, AirManager.BASE_MAX)],
			Color("a3e635") if lvl > 0 else Color("64748b"), "a_base")
		var top: HBoxContainer = HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		card.add_child(top)
		if lvl > 0:
			UIKit.bar(top, float(AirManager.planes_at(cid) + AirManager.queued_at(cid)) / maxf(1.0, AirManager.capacity(cid)),
				Color("60a5fa"), "Hangar %d + %d üretimde / %d" % [AirManager.planes_at(cid), AirManager.queued_at(cid), AirManager.capacity(cid)])
		else:
			var l: Label = UIKit.label(top, "Hava üssü yok", 13, UIKit.DIM)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var building: int = int(c.get("airbase_build", 0))
		if building > 0:
			UIKit.chip(top, "🏗 inşa: %d ay" % building, UIKit.WARN)
		elif lvl < AirManager.BASE_MAX:
			var cost: Dictionary = AirManager.base_cost(cid)
			var bt: Button = UIKit.button(top, ("Üs kur" if lvl == 0 else "Seviye %d" % (lvl + 1)) + "  (%d⚙ %d🪙)" % [roundi(cost["industry"]), roundi(cost["gold"])],
				func() -> String:
					var e: String = AirManager.build_base(cid)
					redraw()
					return e, "Her seviye %d uçak barındırır ve şehrin hava savunmasını artırır. %d ay sürer." % [AirManager.BASE_CAPACITY, AirManager.BASE_MONTHS])
			bt.disabled = AirManager.can_build_base(cid) != ""
		if lvl <= 0:
			continue
		# Üretim kuyruğu
		for q: Dictionary in c.get("air_queue", []):
			UIKit.bar_row(card, "%d × %s" % [q["n"], GameManager.aircraft[q["type"]]["name"]],
				1.0 - float(q["remaining"]) / maxf(1.0, float(q["total"])), Color("60a5fa"), "%d ay" % int(q["remaining"]))
		# Uçak üretim kartları
		var tg: GridContainer = UIKit.grid(card, 3, 6)
		for t: String in GameManager.aircraft:
			if not AirManager.is_unlocked(p, t):
				continue
			var d: Dictionary = GameManager.aircraft[t]
			var cost: Dictionary = AirManager.plane_cost(p, t)
			UIKit.tile(tg, "a_" + t, "%d × %s" % [AirManager.BATCH, d["name"]],
				"%s • %d⚙ %d🪙 • %d ay" % [ROLE_NAMES[d["role"]], roundi(cost["industry"]), roundi(cost["gold"]), int(d["months"])],
				"%s\nHava %d • Yer %d • Bomba %d • Deniz %d • Savunma %d • Menzil %d km" % [d["description"],
					int(d["air"]), int(d["ground"]), int(d["strat"]), int(d["naval"]), int(d["defense"]), roundi(float(d["range"]) / 4.0)],
				func() -> String: return AirManager.can_build_plane(cid, t),
				func() -> String: return AirManager.queue_plane(cid, t), _tiles, redraw)
	_roadmap(b)


func _roadmap(b: VBoxContainer) -> void:
	var p: int = GameManager.PLAYER_ID
	var locked: Array = []
	for t: String in GameManager.aircraft:
		if not AirManager.is_unlocked(p, t):
			locked.append(t)
	if locked.is_empty():
		return
	var c: VBoxContainer = UIKit.card(b, "Gelecek uçaklar", Color("94a3b8"))
	var f: HFlowContainer = HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 6)
	c.add_child(f)
	for t: String in locked:
		var req: String = GameManager.aircraft[t]["requires_tech"]
		var h: HBoxContainer = HBoxContainer.new()
		h.tooltip_text = GameManager.aircraft[t]["description"]
		f.add_child(h)
		var ic: TextureRect = UIKit.icon(h, "a_" + t, 32)
		ic.modulate = Color(1, 1, 1, 0.55)
		UIKit.label(h, "%s\n🔒 %s" % [GameManager.aircraft[t]["name"], TechManager.techs[req]["name"] if TechManager.techs.has(req) else req], 11, UIKit.DIM)


# --- Hava grupları ----------------------------------------------------------------------

func _wings(b: VBoxContainer) -> void:
	var p: int = GameManager.PLAYER_ID
	var ws: Array = AirManager.wings_of(p)
	if ws.is_empty():
		UIKit.hint(b, "Hava grubun yok. \"Üsler & Üretim\" sekmesinde bir üs kur ve uçak üret; aynı üsteki aynı tip uçaklar bir grup olur.")
		return
	UIKit.hint(b, "Her gruba görev ve hedef hava sahası ver. Hedef, uçağın menzili içinde olmalı. Savaşta olmayan sahalarda çarpışma olmaz.")
	for w: Dictionary in ws:
		var d: Dictionary = GameManager.aircraft[w["type"]]
		var card: VBoxContainer = UIKit.card(b, "%d × %s" % [w["n"], d["name"]], ROLE_COLORS[d["role"]], "a_" + w["type"])
		var info: HBoxContainer = HBoxContainer.new()
		info.add_theme_constant_override("separation", 6)
		card.add_child(info)
		UIKit.chip(info, "Üs: " + EconomyManager.cities[int(w["base"])]["name"], Color("a3e635"))
		UIKit.chip(info, ROLE_NAMES[d["role"]], ROLE_COLORS[d["role"]])
		UIKit.chip(info, "Deneyim %d%%" % roundi(100.0 * float(w["xp"])), UITheme.GOLD, "Çarpıştıkça artar: +%25'e kadar güç")
		UIKit.chip(info, "Menzil %d km" % roundi(float(d["range"]) / 4.0), Color("94a3b8"))
		var st: Label = UIKit.label(info, AirManager.mission_text(w), 13, UITheme.GOLD)
		st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		# Görev seçimi
		var mg: HBoxContainer = HBoxContainer.new()
		mg.add_theme_constant_override("separation", 3)
		card.add_child(mg)
		var id: int = int(w["id"])
		for k: String in AirManager.MISSION_ORDER:
			var m: Dictionary = AirManager.MISSIONS[k]
			var bt: Button = UIKit.button(mg, "%s %s" % [m["icon"], m["name"]], func() -> String:
				var r: int = _default_target(w, k)
				var e: String = AirManager.set_mission(id, k, r)
				redraw()
				return e, m["desc"])
			bt.toggle_mode = true
			bt.button_pressed = w["mission"] == k
			bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if w["mission"] != "base":
			var th: HBoxContainer = HBoxContainer.new()
			th.add_theme_constant_override("separation", 6)
			card.add_child(th)
			UIKit.label(th, "HEDEF SAHA", 11, UIKit.DIM)
			var ob: OptionButton = OptionButton.new()
			ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ob.add_theme_font_size_override("font_size", 13)
			th.add_child(ob)
			var opts: Array[int] = []
			for cid: int in EconomyManager.cities:
				if AirManager.can_assign(w, w["mission"], cid) == "":
					opts.append(cid)
			for cid: int in opts:
				var o: int = int(EconomyManager.cities[cid]["owner"])
				var tag: String = " ⚔" if DiplomacyManager.is_at_war(p, o) else (" (biz)" if o == p else "")
				ob.add_item("%s — %s%s  • üstünlük %%%d" % [EconomyManager.cities[cid]["name"], DiplomacyManager.get_faction_name(o), tag, roundi(100.0 * AirManager.sup(p, cid))])
				if cid == int(w["region"]):
					ob.select(ob.item_count - 1)
			ob.item_selected.connect(func(i: int) -> void:
				var e: String = AirManager.set_mission(id, w["mission"], opts[i])
				if e != "":
					GameManager.notify(e, "bad")
				redraw())
		# Üs değiştir / hurda
		var bh: HBoxContainer = HBoxContainer.new()
		bh.add_theme_constant_override("separation", 6)
		card.add_child(bh)
		for cid: int in AirManager.bases_of(p):
			if cid != int(w["base"]):
				UIKit.button(bh, "↪ " + EconomyManager.cities[cid]["name"], func() -> String:
					var e: String = AirManager.rebase(id, cid)
					redraw()
					return e, "Grubu bu üsse taşı (aynı tip varsa birleşir)")
		var sp: Control = Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bh.add_child(sp)
		UIKit.button(bh, "Hurdaya ayır (4)", func() -> String:
			var e: String = AirManager.scrap(id, 4)
			redraw()
			return e, "4 uçağı sök: altın maliyetinin %20'si geri gelir")


## Görev için makul ilk hedef: mevcut hedef geçerliyse o; değilse düşmanın en yakın şehri; yoksa üs.
func _default_target(w: Dictionary, mission: String) -> int:
	if mission == "base":
		return int(w["base"])
	if AirManager.can_assign(w, mission, int(w["region"])) == "" and int(w["region"]) != int(w["base"]):
		return int(w["region"])
	var p: int = int(w["owner"])
	var best: int = -1
	var bd: float = INF
	for cid: int in EconomyManager.cities:
		if AirManager.can_assign(w, mission, cid) != "":
			continue
		var war: bool = DiplomacyManager.is_at_war(p, int(EconomyManager.cities[cid]["owner"]))
		var d: float = AirManager.region_pos(int(w["base"])).distance_to(AirManager.region_pos(cid)) * (1.0 if war else 3.0)
		if d < bd:
			bd = d
			best = cid
	return best


# --- Hava sahası -------------------------------------------------------------------------

func _airspace(b: VBoxContainer) -> void:
	var p: int = GameManager.PLAYER_ID
	UIKit.hint(b, "Hava üstünlüğü her ay sahadaki avcı gücü ve hava savunmasıyla hesaplanır. %50 üstü üstünlük kara savaşında saldırı/savunmaya +%10'a kadar katkı verir, bombardıman ve yakın desteği güçlendirir.")
	var c: VBoxContainer = UIKit.card(b, "Hava sahaları", Color("60a5fa"), "u_air")
	var cities: Array = EconomyManager.cities.keys()
	cities.sort_custom(func(a: int, bb: int) -> bool:
		var wa: bool = DiplomacyManager.is_at_war(p, int(EconomyManager.cities[a]["owner"])) or int(EconomyManager.cities[a]["owner"]) == p
		var wb: bool = DiplomacyManager.is_at_war(p, int(EconomyManager.cities[bb]["owner"])) or int(EconomyManager.cities[bb]["owner"]) == p
		return wa and not wb)
	var quiet: Array = []
	for cid: int in cities:
		var o: int = int(EconomyManager.cities[cid]["owner"])
		var war: bool = DiplomacyManager.is_at_war(p, o)
		if not war and o != p and not AirManager.superiority.has(cid):
			quiet.append(EconomyManager.cities[cid]["name"])
			continue
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		c.add_child(h)
		var n: Label = UIKit.label(h, "%s%s" % [EconomyManager.cities[cid]["name"], "  ⚔" if war else ("  ★" if o == p else "")], 13,
			UIKit.BAD if war else (UIKit.GOOD if o == p else UIKit.DIM))
		n.custom_minimum_size.x = 140
		var s: float = AirManager.sup(p, cid)
		var mine: int = 0
		var theirs: int = 0
		for id: int in AirManager.wings:
			var w: Dictionary = AirManager.wings[id]
			if AirManager.wing_region(w) == cid:
				if int(w["owner"]) == p:
					mine += int(w["n"])
				elif DiplomacyManager.is_at_war(p, int(w["owner"])):
					theirs += int(w["n"])
		var bar: ProgressBar = UIKit.bar(h, s, Color("60a5fa") if s >= 0.5 else Color("f87171"),
			"Üstünlük %%%d   •   bizim %d  /  düşman %d uçak" % [roundi(100.0 * s), mine, theirs])
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var aa: float = AirManager.aa_level(cid)
		var al: Label = UIKit.label(h, "🎯 HS %.1f" % aa, 12, UIKit.DIM)
		al.tooltip_text = "Hava savunması: il tahkimatları (Hava Savunma, Radar) + hava üssü + Radar teknolojisi"
		al.custom_minimum_size.x = 70
		if AirManager.bombed.has(cid):
			UIKit.chip(h, "💣 %d" % roundi(float(AirManager.bombed[cid]["dmg"])), UIKit.BAD, "Bu ay bombardıman hasarı")
	if not quiet.is_empty():
		UIKit.hint(c, "Sakin hava sahaları: " + ", ".join(quiet))
	# Düşman hava kuvvetleri
	var ec: VBoxContainer = UIKit.card(b, "Hava dengesi", Color("a78bfa"))
	var any: bool = false
	for e: int in DiplomacyManager.alive_factions():
		if e == p or AirManager.plane_count(e) == 0 and not DiplomacyManager.is_at_war(p, e):
			continue
		any = true
		var h2: HBoxContainer = HBoxContainer.new()
		h2.add_theme_constant_override("separation", 8)
		ec.add_child(h2)
		var war2: bool = DiplomacyManager.is_at_war(p, e)
		var nl: Label = UIKit.label(h2, DiplomacyManager.get_faction_name(e) + ("  ⚔" if war2 else ""), 13, UIKit.BAD if war2 else UIKit.DIM)
		nl.custom_minimum_size.x = 140
		var a: float = AirManager.strength(p)
		var t: float = AirManager.strength(e)
		var pb: ProgressBar = UIKit.bar(h2, a / maxf(1.0, a + t), Color("60a5fa"), "Biz %d  —  %d onlar  (%d uçak)" % [roundi(a), roundi(t), AirManager.plane_count(e)])
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not any:
		UIKit.hint(ec, "Henüz hava kuvveti olan başka devlet yok.")
