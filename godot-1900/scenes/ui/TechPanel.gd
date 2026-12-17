extends BasePanel
## Teknoloji [T]: çağ sekmeleri, kategori renkli teknoloji kartları (maliyet çubuğu, açtığı
## bina/birlik/gemi ikonları), araştır / kuyruğa ekle ve araştırma kuyruğu şeridi.

var _filter: String = ""


func _ready() -> void:
	var tabs: Array = []
	for e: Dictionary in TechManager.eras:
		tabs.append("%s (%d)" % [e["name"], int(e["start_year"])])
	_setup("Teknoloji", "r_science", 1000, 620, tabs)
	TechManager.tech_researched.connect(func(f: int, _t: String) -> void:
		if visible and f == GameManager.PLAYER_ID:
			redraw())


func toggle() -> void:
	visible = not visible
	if visible:
		show_tab(TechManager.get_era_index())


func _signature() -> String:
	var p: int = GameManager.PLAYER_ID
	return "%d|%d|%s|%s|%d" % [TechManager.researched_count(p), roundi(EconomyManager.faction_totals(p)["science"] / 10.0),
		",".join(TechManager.queue), _filter, TechManager.get_era_index()]


func _build(b: VBoxContainer) -> void:
	var p: int = GameManager.PLAYER_ID
	var sci: float = EconomyManager.faction_totals(p)["science"]
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	b.add_child(top)
	var g: GridContainer = UIKit.grid(top, 3)
	g.size_flags_stretch_ratio = 1.4
	UIKit.stat(g, "r_science", "BİLİM STOĞU", "%s  (%+.1f/ay)" % [UIKit.fmt(sci), EconomyManager.faction_rates(p)["science"]], UIKit.RES_COLORS["science"])
	UIKit.stat(g, "", "ARAŞTIRILAN", "%d / %d" % [TechManager.researched_count(p), TechManager.techs.size()])
	UIKit.stat(g, "", "ÇAĞ", TechManager.get_era_name(), UIKit.WARN)
	# Kategori filtresi
	var keys: Array = [""]
	var names: Array = ["Tümü"]
	for k: String in TechManager.CATEGORIES:
		keys.append(k)
		names.append(TechManager.CATEGORIES[k]["name"])
	UIKit.segmented(b, names, keys.find(_filter), func(i: int) -> void:
		_filter = keys[i]
		redraw())
	_queue_strip(b, p)
	var era: Dictionary = TechManager.eras[_tab] if _tab < TechManager.eras.size() else {}
	if era.is_empty():
		return
	if _tab > TechManager.get_era_index():
		UIKit.hint(b, "Bu çağ %d yılında açılır. Teknolojileri şimdiden kuyruğa ekleyebilirsin; zamanı gelince otomatik araştırılır." % int(era["start_year"]))
	var grid: GridContainer = UIKit.grid(b, 3, 8)
	for t: Dictionary in era["techs"]:
		if _filter != "" and String(t.get("category", "")) != _filter:
			continue
		_tech_card(grid, p, t, sci)


func _queue_strip(b: VBoxContainer, p: int) -> void:
	var c: VBoxContainer = UIKit.card(b, "Araştırma kuyruğu (%d/5)" % TechManager.queue.size(), Color("a78bfa"))
	if TechManager.queue.is_empty():
		UIKit.hint(c, "Boş. Bir teknolojide \"Kuyruğa ekle\" dersen eksik gereksinimleriyle birlikte sıraya girer; bilim yettikçe sırayla araştırılır.")
		return
	var h: HFlowContainer = HFlowContainer.new()
	h.add_theme_constant_override("h_separation", 6)
	c.add_child(h)
	for i: int in TechManager.queue.size():
		var id: String = TechManager.queue[i]
		var t: Dictionary = TechManager.techs[id]
		var col: Color = TechManager.CATEGORIES.get(t.get("category", ""), { "color": UIKit.DIM })["color"]
		var pr: float = TechManager.progress(p, id)
		var v: VBoxContainer = VBoxContainer.new()
		v.custom_minimum_size.x = 150
		h.add_child(v)
		UIKit.label(v, "%d. %s" % [i + 1, t["name"]], 13, col.lightened(0.2))
		var av: String = TechManager.availability(p, id)
		UIKit.bar(v, pr, col, av if av != "" else "%d / %d" % [mini(roundi(pr * TechManager.cost(p, id)), TechManager.cost(p, id)), TechManager.cost(p, id)], 14)
		UIKit.button(v, "✕ Çıkar", func() -> String:
			TechManager.queue.erase(id)
			redraw()
			return "")


func _tech_card(parent: Node, p: int, t: Dictionary, sci: float) -> void:
	var id: String = t["id"]
	var cat: Dictionary = TechManager.CATEGORIES.get(t.get("category", ""), { "name": "", "color": UIKit.DIM })
	var col: Color = cat["color"]
	var done: bool = TechManager.has(p, id)
	var av: String = TechManager.availability(p, id)
	var c: VBoxContainer = UIKit.card(parent, "", col)
	var pc: PanelContainer = c.get_parent()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if done:
		pc.add_theme_stylebox_override("panel", UITheme.box(Color("15291f"), 8, UIKit.GOOD, 1, 10, 8))
	elif av != "":
		pc.modulate = Color(1, 1, 1, 0.78)
	var head: HBoxContainer = HBoxContainer.new()
	c.add_child(head)
	var n: Label = UIKit.label(head, ("✔ " if done else "") + String(t["name"]), 15, Color.WHITE if not done else UIKit.GOOD)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.chip(head, cat["name"], col)
	UIKit.label(c, String(t["description"]), 12, UIKit.DIM, true)
	# Açtıkları
	var unlocks: HFlowContainer = HFlowContainer.new()
	unlocks.add_theme_constant_override("h_separation", 4)
	c.add_child(unlocks)
	for bid: String in t.get("unlock_buildings", []):
		UIKit.badge_icon(unlocks, "b_" + bid, 1, "Bina: " + String(GameManager.buildings[bid]["name"]), 38)
	for uid: String in t.get("unlock_units", []):
		if not GameManager.units[uid].get("hidden", false):
			UIKit.badge_icon(unlocks, "unit_" + uid, 1, "Birlik: " + String(GameManager.units[uid]["name"]), 38)
	for aid: String in GameManager.aircraft:
		if GameManager.aircraft[aid]["requires_tech"] == t["id"]:
			UIKit.badge_icon(unlocks, "a_" + aid, 1, "Uçak: " + String(GameManager.aircraft[aid]["name"]), 38)
	if t["id"] == "aviation":
		UIKit.badge_icon(unlocks, "a_base", 1, "Hava üssü", 38)
	for sid: String in t.get("unlock_ships", []):
		UIKit.badge_icon(unlocks, "ship_" + sid, 1, "Gemi: " + String(GameManager.ships[sid]["name"]), 38)
	if not t["requires"].is_empty():
		var rq: PackedStringArray = []
		for r: String in t["requires"]:
			rq.append(("✔" if TechManager.has(p, r) else "✗") + " " + String(TechManager.techs[r]["name"]))
		UIKit.label(c, "Gerekli: " + ", ".join(rq), 11, UIKit.DIM, true)
	if done:
		return
	var cost: int = TechManager.cost(p, id)
	UIKit.bar(c, sci / maxf(1.0, cost), UIKit.RES_COLORS["science"], "%s / %d bilim" % [UIKit.fmt(minf(sci, cost)), cost], 14)
	var bh: HBoxContainer = HBoxContainer.new()
	bh.add_theme_constant_override("separation", 4)
	c.add_child(bh)
	if av == "":
		var rb: Button = UIKit.button(bh, "Araştır", func() -> String:
			var e: String = TechManager.research(p, id)
			redraw()
			return e, "", "r_science")
		rb.disabled = sci < cost
	elif not av.begins_with("Gerekli"):
		UIKit.label(bh, av, 12, UIKit.WARN)
	var queued: bool = TechManager.queue.has(id)
	UIKit.button(bh, "Kuyruktan çıkar" if queued else "Kuyruğa ekle", func() -> String:
		var e: String = TechManager.enqueue(id)
		redraw()
		return e)
