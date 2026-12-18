extends Node
## Asker eğitimi (Kışla + manpower), garnizonlar, haritada hareket eden ordular ve savaş çözümü.

signal army_spawned(army_id: int)
signal army_removed(army_id: int)
signal city_captured(city_id: int, new_owner: int, old_owner: int)

const BASE_SPEED: float = 230.0          # piksel / ay (hız çarpanı 1.0 birim için)
const FORT_BASE: float = 15.0
const FORT_PER_BARRACKS: float = 8.0
const DEFENDER_BONUS: float = 1.25
const CAPITAL_FORT: float = 20.0
const MAX_TRAIN_QUEUE: int = 3

const MOBILIZATION: Array[Dictionary] = [
	{ "name": "Barış Düzeni", "manpower": 1.0, "cap": 1.0, "industry": 1.0, "gold": 1.0, "food": 1.0, "stability": 0.0,
		"desc": "Olağan düzen." },
	{ "name": "Kısmi Seferberlik", "manpower": 1.7, "cap": 1.5, "industry": 0.94, "gold": 0.95, "food": 1.0, "stability": -3.0,
		"desc": "İşgücü üretimi ×1.7, tavan ×1.5; sanayi −%6, altın −%5, istikrar −3." },
	{ "name": "Genel Seferberlik", "manpower": 2.6, "cap": 2.2, "industry": 0.85, "gold": 0.85, "food": 0.92, "stability": -8.0,
		"desc": "İşgücü ×2.6, tavan ×2.2; sanayi −%15, altın −%15, gıda −%8, istikrar −8. Savaş + Zorunlu Askerlik gerekir." },
]
const UNIT_UPKEEP_RATE: float = 0.015     # birlik altın maliyetinin aylık oranı
const DEMOBILIZE_RETURN: float = 0.7      # terhiste geri dönen işgücü

var armies: Dictionary = {}   # id -> { id, owner, units, pos, from, to, speed }
var mobilization: Dictionary = {}   # f -> 0..2
var exhaustion: Dictionary = {}     # f -> 0..100 savaş yorgunluğu
var templates: Dictionary = {}      # f -> [{ name, units }]
var _next_id: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	GameManager.month_passed.connect(_on_month)


func reset() -> void:
	mobilization.clear()
	exhaustion.clear()
	templates.clear()
	for id: int in armies.keys():
		army_removed.emit(id)
	armies.clear()
	_next_id = 0


# --- Güç hesapları ---------------------------------------------------------------

func units_count(units: Dictionary) -> int:
	var n: int = 0
	for u: String in units:
		n += units[u]
	return n


func power_attack(units: Dictionary, f: int) -> float:
	var p: float = 0.0
	for u: String in units:
		p += units[u] * float(GameManager.units[u]["attack"])
	return p * (1.0 + TechManager.bonus(f, "attack_mult")) * combined_mult(units)


## Birleşik silah bonusu: piyade+topçu, zırh+piyade/mekanize, çok yönlü tümen.
func combined_mult(units: Dictionary) -> float:
	var inf: float = float(units.get("infantry", 0))
	var art: float = float(units.get("artillery", 0))
	var tank: float = float(units.get("tank", 0))
	var mech: float = float(units.get("mech", 0))
	var m: float = 1.0
	if inf > 0.0 and art > 0.0:
		var r: float = art / (inf + art)
		if r >= 0.15 and r <= 0.5:
			m += 0.10
	if tank > 0.0 and (mech + inf) > 0.0 and tank / (tank + mech + inf) >= 0.25:
		m += 0.15
	if mech > 0.0 and art > 0.0:
		m += 0.05
	var kinds: int = 0
	for u: String in units:
		if int(units[u]) > 0:
			kinds += 1
	if kinds >= 4:
		m += 0.05
	return minf(m, 1.25)


func combined_text(units: Dictionary) -> String:
	var parts: PackedStringArray = []
	var inf: float = float(units.get("infantry", 0))
	var art: float = float(units.get("artillery", 0))
	var tank: float = float(units.get("tank", 0))
	var mech: float = float(units.get("mech", 0))
	if inf > 0.0 and art > 0.0 and art / (inf + art) >= 0.15 and art / (inf + art) <= 0.5:
		parts.append("Piyade-topçu +%10")
	if tank > 0.0 and (mech + inf) > 0.0 and tank / (tank + mech + inf) >= 0.25:
		parts.append("Zırhlı yarma +%15")
	if mech > 0.0 and art > 0.0:
		parts.append("Mekanize ateş desteği +%5")
	var kinds: int = 0
	for u: String in units:
		if int(units[u]) > 0:
			kinds += 1
	if kinds >= 4:
		parts.append("Çok yönlü tümen +%5")
	return ", ".join(parts)


func power_defense(units: Dictionary, f: int) -> float:
	var p: float = 0.0
	for u: String in units:
		p += units[u] * float(GameManager.units[u]["defense"])
	return p * (1.0 + TechManager.bonus(f, "defense_mult")) * combined_mult(units)


func city_defense(city_id: int) -> float:
	var c: Dictionary = EconomyManager.cities[city_id]
	var fort: float = FORT_BASE + FORT_PER_BARRACKS * int(c["buildings"].get("barracks", 0))
	if DiplomacyManager.main_city(int(c["owner"])) == city_id:
		fort += CAPITAL_FORT   # başkent surları
	var d: float = (power_defense(c["garrison"], c["owner"]) + fort + NavalManager.coastal_defense(city_id)) * DEFENDER_BONUS
	if c["stability"] < 25.0:
		d *= 0.8
	return d


func faction_power(f: int) -> float:
	var p: float = 0.0
	for id: int in EconomyManager.cities_of(f):
		p += power_attack(EconomyManager.cities[id]["garrison"], f)
	for a: Dictionary in armies.values():
		if a["owner"] == f:
			p += power_attack(a["units"], f)
	return p + BorderManager.front_power(f)


func garrison_text(units: Dictionary) -> String:
	return garrison_text_of(units, GameManager.units)


func garrison_text_of(units: Dictionary, defs: Dictionary) -> String:
	var parts: PackedStringArray = []
	for u: String in units:
		parts.append("%d %s" % [units[u], defs[u]["name"]])
	return ", ".join(parts) if not parts.is_empty() else "boş"


# --- Seferberlik, terhis, bakım, yorgunluk ---------------------------------------

func mob_level(f: int) -> int:
	return int(mobilization.get(f, 0))


func mob(f: int, key: String) -> float:
	return float(MOBILIZATION[mob_level(f)][key])


func can_mobilize(f: int, level: int) -> String:
	if level < 0 or level > 2:
		return "Geçersiz"
	if level == mob_level(f):
		return "Zaten bu düzeyde"
	if level == 2 and not DiplomacyManager.is_at_war_any(f):
		return "Genel seferberlik yalnız savaşta"
	if level == 2 and not TechManager.has(f, "conscription"):
		return "Gerekli: Zorunlu Askerlik"
	return ""


func set_mobilization(f: int, level: int) -> String:
	var err: String = can_mobilize(f, level)
	if err != "":
		return err
	mobilization[f] = level
	EconomyManager.invalidate()
	if f == GameManager.PLAYER_ID:
		GameManager.notify("📯 %s ilan edildi." % MOBILIZATION[level]["name"], "war" if level > 0 else "good")
	return ""


## Terhis (sivilleştirme): birlikleri dağıtıp işgücüne ve nüfusa geri kazandırır.
func demobilize(city_id: int, uid: String, n: int) -> String:
	var c: Dictionary = EconomyManager.cities.get(city_id, {})
	if c.is_empty() or int(c["garrison"].get(uid, 0)) <= 0:
		return "Birlik yok"
	n = mini(n, int(c["garrison"][uid]))
	c["garrison"][uid] -= n
	if c["garrison"][uid] <= 0:
		c["garrison"].erase(uid)
	var mp: float = float(GameManager.units[uid]["cost"]["manpower"]) * n * DEMOBILIZE_RETURN
	c["manpower"] += mp
	c["pop"] += mp * 400.0
	EconomyManager.invalidate()
	EconomyManager.city_changed.emit(city_id)
	if c["owner"] == GameManager.PLAYER_ID:
		GameManager.notify("%s: %d %s terhis edildi (+%d işgücü)." % [c["name"], n, GameManager.units[uid]["name"], roundi(mp)], "good")
	return ""


func unit_upkeep(f: int, units: Dictionary) -> float:
	var u: float = 0.0
	for k: String in units:
		u += units[k] * float(GameManager.units[k]["cost"]["gold"]) * UNIT_UPKEEP_RATE
	return u * maxf(0.3, 1.0 + TechManager.bonus(f, "upkeep_mult"))


## Garnizon ve hareket hâlindeki orduların aylık altın bakımı.
func army_upkeep(f: int) -> float:
	var u: float = 0.0
	for cid: int in EconomyManager.cities_of(f):
		u += unit_upkeep(f, EconomyManager.cities[cid]["garrison"])
	for a: Dictionary in armies.values():
		if a["owner"] == f:
			u += unit_upkeep(f, a["units"])
	return u


func total_units(f: int) -> Dictionary:
	var out: Dictionary = {}
	for cid: int in EconomyManager.cities_of(f):
		for u: String in EconomyManager.cities[cid]["garrison"]:
			out[u] = out.get(u, 0) + EconomyManager.cities[cid]["garrison"][u]
	for a: Dictionary in armies.values():
		if a["owner"] == f:
			for u: String in a["units"]:
				out[u] = out.get(u, 0) + a["units"][u]
	for key: String in BorderManager.fronts:
		if int(key.split(">")[0]) == f:
			var fu: Dictionary = BorderManager.fronts[key]["units"]
			for u: String in fu:
				out[u] = out.get(u, 0) + fu[u]
	return out


func record_loss(f: int, n: int) -> void:
	if n > 0 and f >= 0:
		exhaustion[f] = minf(100.0, float(exhaustion.get(f, 0.0)) + n * 0.35)


func get_exhaustion(f: int) -> float:
	return float(exhaustion.get(f, 0.0))


# --- Eğitim ----------------------------------------------------------------------

func unit_cost(f: int, uid: String) -> Dictionary:
	var base: Dictionary = GameManager.units[uid]["cost"]
	var mod: float = GameManager.get_ideology_modifier(DiplomacyManager.get_ideology(f), "unit_cost") \
			* FinanceManager.policy_mult(f, "unit_cost")
	return { "industry": float(base["industry"]) * mod, "gold": float(base["gold"]) * mod }


func train_months(f: int, uid: String) -> int:
	var mod: float = GameManager.get_ideology_modifier(DiplomacyManager.get_ideology(f), "military_production")
	return maxi(1, ceili(float(GameManager.units[uid]["months"]) / mod))


## Boş string = sıraya alındı; aksi halde sebep.
func can_train(city_id: int, uid: String) -> String:
	var c: Dictionary = EconomyManager.cities.get(city_id, {})
	if c.is_empty() or not GameManager.units.has(uid):
		return "Geçersiz"
	if GameManager.units[uid].get("hidden", false):
		return "Hava Kuvvetleri panelinden üretilir"
	var f: int = c["owner"]
	if not TechManager.is_unit_unlocked(f, uid):
		return "Teknoloji gerekli"
	if int(c["buildings"].get("barracks", 0)) <= 0:
		return "Kışla gerekli"
	if c["train_queue"].size() >= MAX_TRAIN_QUEUE:
		return "Eğitim kuyruğu dolu"
	if c["manpower"] < float(GameManager.units[uid]["cost"]["manpower"]) - 0.001:
		return "Yetersiz işgücü"
	if not EconomyManager.can_afford(f, unit_cost(f, uid)):
		return "Yetersiz kaynak"
	return ""


# --- Tümen şablonları ----------------------------------------------------------------

const DEFAULT_TEMPLATES: Array = [
	{ "name": "Piyade Tümeni", "units": { "infantry": 6 } },
	{ "name": "Topçu Destekli Piyade", "units": { "infantry": 4, "artillery": 2 } },
	{ "name": "Zırhlı Tümen", "units": { "tank": 3, "mech": 2, "artillery": 1 } },
]
const TEMPLATE_MAX_UNITS: int = 12
const TEMPLATE_MAX: int = 6


func templates_of(f: int) -> Array:
	if not templates.has(f):
		templates[f] = DEFAULT_TEMPLATES.duplicate(true)
	return templates[f]


func template_cost(f: int, units: Dictionary) -> Dictionary:
	var out: Dictionary = { "industry": 0.0, "gold": 0.0, "manpower": 0.0, "months": 0 }
	for u: String in units:
		var c: Dictionary = unit_cost(f, u)
		out["industry"] += float(c.get("industry", 0.0)) * int(units[u])
		out["gold"] += float(c.get("gold", 0.0)) * int(units[u])
		out["manpower"] += float(GameManager.units[u]["cost"]["manpower"]) * int(units[u])
		out["months"] = maxi(int(out["months"]), train_months(f, u) + 1)
	return out


func can_train_template(city_id: int, idx: int) -> String:
	var c: Dictionary = EconomyManager.cities.get(city_id, {})
	if c.is_empty():
		return "Geçersiz"
	var f: int = c["owner"]
	var ts: Array = templates_of(f)
	if idx < 0 or idx >= ts.size():
		return "Şablon yok"
	var units: Dictionary = ts[idx]["units"]
	if units_count(units) == 0:
		return "Şablon boş"
	if int(c["buildings"].get("barracks", 0)) <= 0:
		return "Kışla gerekli"
	for u: String in units:
		if not TechManager.is_unit_unlocked(f, u) or GameManager.units[u].get("hidden", false):
			return "Kilitli birlik: %s" % GameManager.units[u]["name"]
	if c["train_queue"].size() >= MAX_TRAIN_QUEUE:
		return "Eğitim kuyruğu dolu"
	var cost: Dictionary = template_cost(f, units)
	if float(c["manpower"]) < float(cost["manpower"]) - 0.001:
		return "Yetersiz işgücü (%d)" % roundi(cost["manpower"])
	if not EconomyManager.can_afford(f, { "industry": cost["industry"], "gold": cost["gold"] }):
		return "Yetersiz kaynak"
	return ""


## Tüm tümen tek seferde eğitilir (en uzun birlik süresi + 1 ay).
func train_template(city_id: int, idx: int) -> String:
	var err: String = can_train_template(city_id, idx)
	if err != "":
		return err
	var c: Dictionary = EconomyManager.cities[city_id]
	var f: int = c["owner"]
	var t: Dictionary = templates_of(f)[idx]
	var cost: Dictionary = template_cost(f, t["units"])
	EconomyManager.spend(f, { "industry": cost["industry"], "gold": cost["gold"] })
	c["manpower"] -= float(cost["manpower"])
	c["train_queue"].append({ "unit": t["units"].keys()[0], "units": t["units"].duplicate(), "name": t["name"],
		"remaining": int(cost["months"]), "total": int(cost["months"]) })
	EconomyManager.city_changed.emit(city_id)
	return ""


func queue_train(city_id: int, uid: String) -> String:
	var err: String = can_train(city_id, uid)
	if err != "":
		return err
	var c: Dictionary = EconomyManager.cities[city_id]
	EconomyManager.spend(c["owner"], unit_cost(c["owner"], uid))
	c["manpower"] -= float(GameManager.units[uid]["cost"]["manpower"])
	c["train_queue"].append({ "unit": uid, "remaining": train_months(c["owner"], uid) })
	EconomyManager.city_changed.emit(city_id)
	return ""


func _on_month(_y: int, _m: int) -> void:
	# Ortadan kalkan devletin yoldaki orduları dağılır.
	for id: int in armies.keys():
		if not DiplomacyManager.is_alive(int(armies[id]["owner"])):
			_remove_army(id)
	for f: int in DiplomacyManager.alive_factions():
		var e: float = get_exhaustion(f)
		var wars: int = DiplomacyManager.enemies_of(f).size()
		e = e + 0.2 * wars - 0.1 if wars > 0 else e - 2.0
		exhaustion[f] = clampf(e, 0.0, 100.0)
		if mob_level(f) == 2 and wars == 0:
			mobilization[f] = 1
			EconomyManager.invalidate()
			if f == GameManager.PLAYER_ID:
				GameManager.notify("Barış: genel seferberlik kısmi seferberliğe indirildi.", "info")
	for id: int in EconomyManager.cities:
		var c: Dictionary = EconomyManager.cities[id]
		if c["train_queue"].is_empty():
			continue
		var item: Dictionary = c["train_queue"][0]
		item["remaining"] -= 1
		if item["remaining"] <= 0:
			c["train_queue"].pop_front()
			if item.has("units"):
				for u: String in item["units"]:
					c["garrison"][u] = c["garrison"].get(u, 0) + int(item["units"][u])
				if c["owner"] == GameManager.PLAYER_ID:
					GameManager.notify("%s: %s hazır (%d birlik)." % [c["name"], item["name"], units_count(item["units"])], "good")
			else:
				var uid: String = item["unit"]
				c["garrison"][uid] = c["garrison"].get(uid, 0) + 1
				if c["owner"] == GameManager.PLAYER_ID:
					GameManager.notify("%s: %s eğitildi." % [c["name"], GameManager.units[uid]["name"]], "good")
		EconomyManager.city_changed.emit(id)


# --- Hareket ---------------------------------------------------------------------

## Boş string = emir verildi; aksi halde sebep.
func order_move(from_id: int, to_id: int, fraction: float = 1.0) -> String:
	var src: Dictionary = EconomyManager.cities.get(from_id, {})
	var dst: Dictionary = EconomyManager.cities.get(to_id, {})
	if src.is_empty() or dst.is_empty() or from_id == to_id:
		return "Geçersiz hedef"
	var f: int = src["owner"]
	if units_count(src["garrison"]) <= 0:
		return "Garnizon boş"
	if dst["owner"] != f and not DiplomacyManager.is_at_war(f, dst["owner"]):
		return "Saldırmak için önce savaş ilan etmelisin"
	var moved: Dictionary = _split(src["garrison"], fraction)
	if moved.is_empty():
		return "Garnizon boş"
	for u: String in moved:
		src["garrison"][u] -= moved[u]
		if src["garrison"][u] <= 0:
			src["garrison"].erase(u)
	var speed_factor: float = 99.0
	for u: String in moved:
		speed_factor = minf(speed_factor, float(GameManager.units[u]["speed"]))
	var id: int = _next_id
	_next_id += 1
	armies[id] = {
		"id": id, "owner": f, "units": moved, "pos": src["pos"], "from": from_id, "to": to_id,
		"speed": BASE_SPEED * speed_factor, "path": [],
	}
	# Çıkarma: deniz hâkimiyeti varsa ordu filo üssünden denizden taşınır.
	if dst["owner"] != f and NavalManager.can_land(f, to_id):
		var base: int = from_id if NavalManager.is_coastal(from_id) else NavalManager.base_city(f)
		armies[id]["path"] = [NavalManager.ports[base], NavalManager.ports[to_id]]
		armies[id]["amphibious"] = true
		if f == GameManager.PLAYER_ID:
			GameManager.notify("⚓ Çıkarma harekâtı başladı: %s → %s" % [src["name"], dst["name"]], "war")
	army_spawned.emit(id)
	EconomyManager.city_changed.emit(from_id)
	return ""


func _split(units: Dictionary, fraction: float) -> Dictionary:
	var out: Dictionary = {}
	for u: String in units:
		var n: int = units[u] if fraction >= 0.999 else floori(units[u] * fraction)
		if n > 0:
			out[u] = n
	if out.is_empty() and fraction > 0.0 and not units.is_empty():
		out[units.keys()[0]] = 1
	return out


func _scale(units: Dictionary, frac: float) -> Dictionary:
	var out: Dictionary = {}
	for u: String in units:
		var n: int = roundi(units[u] * frac)
		if n > 0:
			out[u] = n
	if out.is_empty() and frac > 0.2 and not units.is_empty():
		out[units.keys()[0]] = 1
	return out


func _process(delta: float) -> void:
	if armies.is_empty():
		return
	var dt: float = GameManager.game_delta(delta)
	if dt <= 0.0:
		return
	for id: int in armies.keys():
		if not armies.has(id):
			continue
		var a: Dictionary = armies[id]
		var path: Array = a.get("path", [])
		var target_pos: Vector2 = EconomyManager.cities[a["to"]]["pos"]
		if not path.is_empty():
			target_pos = path[0]
			a["at_sea"] = path.size() == 1
			if a["pos"].distance_to(target_pos) <= a["speed"] * dt * 1.6:
				a["pos"] = target_pos
				path.pop_front()
				if path.is_empty():
					a["at_sea"] = false
					a["landing"] = true
				continue
			a["pos"] = a["pos"].move_toward(target_pos, a["speed"] * dt * (1.6 if a.get("at_sea", false) else 1.0))
			continue
		# İl değişimi: sınır geçişi → erken uyarı, mayın, sınır muharebesi.
		var pid: int = BorderManager.province_at(a["pos"])
		if pid != int(a.get("prov", -2)):
			a["prov"] = pid
			BorderManager.on_army_enter(a, pid)
			if not armies.has(id):
				continue
			target_pos = EconomyManager.cities[a["to"]]["pos"]
			if not a.get("path", []).is_empty():
				continue
		var step: float = a["speed"] * dt * BorderManager.army_speed_mult(a)
		var dist: float = a["pos"].distance_to(target_pos)
		if dist <= step:
			a["pos"] = target_pos
			_arrive(a)
		else:
			a["pos"] = a["pos"].move_toward(target_pos, step)


func _remove_army(id: int) -> void:
	armies.erase(id)
	army_removed.emit(id)


func _arrive(a: Dictionary) -> void:
	var t: Dictionary = EconomyManager.cities[a["to"]]
	var f: int = a["owner"]
	if t["owner"] == f:
		for u: String in a["units"]:
			t["garrison"][u] = t["garrison"].get(u, 0) + a["units"][u]
		_remove_army(a["id"])
		EconomyManager.city_changed.emit(a["to"])
	elif DiplomacyManager.is_at_war(f, t["owner"]):
		_battle(a, t)
	else:
		# Barış yapıldı: en yakın kendi şehrine geri çekil.
		var home: int = _nearest_city(f, a["pos"])
		if home < 0:
			_remove_army(a["id"])
		else:
			a["to"] = home
			a["path"] = []


func _nearest_city(f: int, pos: Vector2) -> int:
	var best: int = -1
	var best_d: float = INF
	for id: int in EconomyManager.cities_of(f):
		var d: float = pos.distance_to(EconomyManager.cities[id]["pos"])
		if d < best_d:
			best_d = d
			best = id
	return best


func _battle(a: Dictionary, t: Dictionary) -> void:
	var att_f: int = a["owner"]
	var def_f: int = t["owner"]
	var att: float = power_attack(a["units"], att_f) * _rng.randf_range(0.9, 1.1)
	if a.get("landing", false):
		att *= NavalManager.landing_mult(att_f)
	var defense: float = city_defense(t["id"]) * _rng.randf_range(0.9, 1.1)
	# Hava: üstünlük ve yakın hava desteği (komutanın hava-kara koordinasyonu)
	att *= 1.0 + (AirManager.ground_mult(att_f, t["id"]) - 1.0) * GeneralManager.cas_factor(a)
	# İkmal ve komutan
	att *= SupplyManager.battle_mult(SupplyManager.army_ratio(a)) * GeneralManager.attack_mult(a)
	defense *= AirManager.ground_mult(def_f, t["id"])
	var involves_player: bool = att_f == GameManager.PLAYER_ID or def_f == GameManager.PLAYER_ID
	if att > defense:
		var survivors: Dictionary = _scale(a["units"], clampf(1.0 - defense / att * GeneralManager.loss_mult(a), 0.25, 1.0))
		record_loss(att_f, units_count(a["units"]) - units_count(survivors))
		record_loss(def_f, units_count(t["garrison"]) + 2)
		t["owner"] = att_f
		t["garrison"] = survivors
		for res: String in t["stock"]:
			t["stock"][res] = maxf(0.0, t["stock"][res])
		t["stability"] = 30.0
		t["pop"] *= 0.9
		t["queue"].clear()
		t["train_queue"].clear()
		var lost: Array = t["buildings"].keys()
		if not lost.is_empty():
			var b: String = lost[_rng.randi() % lost.size()]
			t["buildings"][b] -= 1
			if t["buildings"][b] <= 0:
				t["buildings"].erase(b)
		GeneralManager.after_battle(a, true, false)
		_remove_army(a["id"])
		DiplomacyManager.on_city_lost(def_f)
		EconomyManager.invalidate()
		EconomyManager.city_changed.emit(t["id"])
		city_captured.emit(t["id"], att_f, def_f)
		if involves_player:
			GameManager.notify("🏴 %s, %s şehrini ele geçirdi!" % [DiplomacyManager.get_faction_name(att_f), t["name"]],
				"good" if att_f == GameManager.PLAYER_ID else "bad")
	else:
		var loss: float = clampf(att / defense, 0.1, 0.9) * 0.7
		var before: int = units_count(t["garrison"])
		t["garrison"] = _scale(t["garrison"], 1.0 - loss)
		record_loss(def_f, before - units_count(t["garrison"]))
		record_loss(att_f, units_count(a["units"]))
		GeneralManager.after_battle(a, false, true)
		_remove_army(a["id"])
		EconomyManager.city_changed.emit(t["id"])
		if involves_player:
			GameManager.notify("🛡 %s saldırısı %s önünde püskürtüldü." % [DiplomacyManager.get_faction_name(att_f), t["name"]],
				"good" if def_f == GameManager.PLAYER_ID else "bad")
