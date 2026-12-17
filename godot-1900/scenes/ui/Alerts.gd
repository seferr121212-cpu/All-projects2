extends VBoxContainer
## Sol üstte uyarı rozetleri: dikkat isteyen durumlar (boş araştırma, huzursuzluk, bütçe/gıda açığı,
## elektrik/su yetersizliği, abluka, yaklaşan düşman ordusu). Tıklayınca ilgili panel veya şehir açılır.

var hud: Node
var _timer: float = 0.0
var _sig: String = ""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	offset_left = 10.0
	offset_top = 58.0
	add_theme_constant_override("separation", 4)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_timer += delta
	if _timer < 1.0:
		return
	_timer = 0.0
	var list: Array = _collect()
	var sig: String = str(list.map(func(a: Array) -> String: return String(a[1])))
	if sig == _sig:
		return
	_sig = sig
	for c: Node in get_children():
		c.queue_free()
	for a: Array in list:
		_add(a)


func _collect() -> Array:
	var out: Array = []   # [icon, text, color, tip, action]
	if EconomyManager.cities.is_empty():
		return out
	var p: int = GameManager.PLAYER_ID
	var rates: Dictionary = EconomyManager.faction_rates(p)
	# Düşman orduları
	for a: Dictionary in MilitaryManager.armies.values():
		var to: int = int(a["to"])
		if int(a["owner"]) != p and EconomyManager.cities.has(to) and int(EconomyManager.cities[to]["owner"]) == p:
			var cname: String = EconomyManager.cities[to]["name"]
			out.append(["🚨", "Düşman ordusu %s'ya yürüyor" % cname, Color("f87171"), "%s ordusu yolda (%d birlik)" % [DiplomacyManager.get_faction_name(a["owner"]), MilitaryManager.units_count(a["units"])], _focus.bind(to)])
			break
	var wars: Array[int] = DiplomacyManager.enemies_of(p)
	if not wars.is_empty():
		var names: Array = wars.map(func(f: int) -> String: return DiplomacyManager.get_faction_name(f))
		out.append(["⚔", "Savaştasın: " + ", ".join(names), Color("f87171"), "Ordu & Donanma panelinden harekât ve sınır birliklerini yönet", _panel.bind("military")])
	for cid: int in AirManager.bombed:
		if int(EconomyManager.cities[cid]["owner"]) == p:
			out.append(["💣", "%s bombalanıyor" % EconomyManager.cities[cid]["name"], Color("f87171"),
				"%s bombardıman yapıyor. Avcılarını bu sahaya Önleme görevine gönder, Hava Savunma tahkimatı kur." % DiplomacyManager.get_faction_name(int(AirManager.bombed[cid]["by"])),
				_panel.bind("air")])
	if NavalManager.is_blockaded(p):
		out.append(["⚓", "Limanların abluka altında", Color("fb923c"), "Kıyı şehirlerinde altın ve gıda düştü. Donanma kur ya da barış yap.", _panel.bind("military")])
	if float(rates.get("gold", 0.0)) < 0.0:
		out.append(["💰", "Bütçe açığı: %.1f altın/ay" % rates["gold"], Color("fbbf24"), "Vergiyi ayarla, bakım giderlerini azalt", _panel.bind("economy")])
	if float(rates.get("food", 0.0)) < 0.0:
		out.append(["🍞", "Gıda açığı: %.1f/ay" % rates["food"], Color("fbbf24"), "Çiftlik kur ya da ticaret rotası aç", _panel.bind("economy")])
	for cid: int in EconomyManager.cities_of(p):
		var c: Dictionary = EconomyManager.cities[cid]
		if float(c["stability"]) < 30.0:
			out.append(["🔥", "%s: huzursuzluk (%d%%)" % [c["name"], roundi(c["stability"])], Color("fb7185"), "İstikrar düşük: üretim yarıya iner, isyan çıkabilir", _focus.bind(cid)])
		var st: Dictionary = CityPlanner.stats(cid) if CityPlanner.has_plan(cid) else {}
		if not st.is_empty() and float(st.get("power_use", 0.0)) > float(st.get("power_sup", 0.0)) + 0.5:
			out.append(["⚡", "%s: elektrik yetersiz" % c["name"], Color("facc15"), "Şehir planında santral kur", _plan.bind(cid)])
		elif not st.is_empty() and float(st.get("water_use", 0.0)) > float(st.get("water_sup", 0.0)) + 0.5:
			out.append(["💧", "%s: su yetersiz" % c["name"], Color("38bdf8"), "Şehir planında su kulesi kur", _plan.bind(cid)])
	if TechManager.queue.is_empty():
		var sci: float = float(EconomyManager.faction_totals(p)["science"])
		for t: String in TechManager.available_techs(p):
			if TechManager.cost(p, t) <= sci:
				out.append(["🔬", "Araştırılabilir teknoloji var", Color("7dd3fc"), "Bilim stoğun yetiyor: Teknoloji panelinden araştır veya kuyruğa ekle", _panel.bind("tech")])
				break
	return out.slice(0, 6)


func _add(a: Array) -> void:
	var b: Button = Button.new()
	b.text = "%s  %s" % [a[0], a[1]]
	b.tooltip_text = String(a[3])
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 13)
	var col: Color = a[2]
	var st: StyleBoxFlat = UITheme.box(Color(0.06, 0.08, 0.11, 0.9), 8, Color(col.r, col.g, col.b, 0.55), 1, 10, 4)
	st.border_width_left = 4
	b.add_theme_stylebox_override("normal", st)
	var hv: StyleBoxFlat = st.duplicate()
	hv.bg_color = Color(col.r, col.g, col.b, 0.22)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_color_override("font_color", col.lightened(0.35))
	b.pressed.connect(a[4])
	add_child(b)
	b.modulate.a = 0.0
	b.create_tween().tween_property(b, "modulate:a", 1.0, 0.25)


func _panel(key: String) -> void:
	if hud:
		hud._toggle_panel(key)


func _focus(cid: int) -> void:
	if hud == null or hud._map == null:
		return
	for c: City in hud._map.cities:
		if c.city_id == cid:
			hud._map._camera.focus_on(c.global_position)
			hud._map._select_city(c)


func _plan(cid: int) -> void:
	if hud:
		hud.open_city_view(cid)
