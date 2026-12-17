extends Node
## Hava Kuvvetleri (HOI4 tarzı): hava üsleri, uçak üretimi, hava grupları, hava sahaları ve görevler.
##
## • Hava sahası: her şehrin çevresindeki iller bir hava sahasıdır (bölge kimliği = şehir kimliği).
## • Hava üssü: şehirde 1–3 seviye; her seviye ÜS_KAPASİTESİ uçak barındırır. Uçaklar üste üretilir.
## • Hava grubu: aynı üsteki aynı tip uçaklar. Gruba görev ve hedef hava sahası verilir; hedef menzil içinde olmalı.
## • Görevler: Üste (kendi sahasını korur), Hava Üstünlüğü, Yakın Hava Desteği, Stratejik Bombardıman,
##   Önleme, Deniz Saldırısı.
## • Her ay, savaştaki devletlerin aynı sahadaki uçakları çarpışır; hava üstünlüğü (%0–100) hesaplanır.
##   Üstünlük ve yakın destek o sahadaki kara savaşlarına çarpan verir; bombardıman şehir sanayisini,
##   binalarını ve istikrarını vurur; deniz saldırısı limandaki ya da ablukadaki filoları batırır.
## • Hava savunması tahkimatı ve Radar teknolojisi düşman uçaklarını düşürür (hayalet uçaklar az etkilenir).

signal changed
signal air_battle(pos: Vector2, a: int, b: int)
signal city_bombed(city_id: int, by: int, damage: float)

const MISSIONS: Dictionary = {
	"base": { "name": "Üste", "icon": "🛬", "target": "", "air_w": 0.5, "upkeep": 0.6,
		"desc": "Üssün bulunduğu şehrin hava sahasını korur; bakım ucuz." },
	"superiority": { "name": "Hava Üstünlüğü", "icon": "✈", "target": "any", "air_w": 1.0, "upkeep": 1.0,
		"desc": "Sahadaki düşman uçaklarıyla çarpışır. Üstünlük kara savaşlarına ±%10 ve bombardımana etki eder." },
	"cas": { "name": "Yakın Hava Desteği", "icon": "💥", "target": "any", "air_w": 0.25, "upkeep": 1.1,
		"desc": "Sahadaki kara savaşlarına +%30'a kadar saldırı/savunma; düşman üstünlüğünde kayıplar artar." },
	"strategic": { "name": "Stratejik Bombardıman", "icon": "💣", "target": "enemy", "air_w": 0.2, "upkeep": 1.2,
		"desc": "Düşman şehrinin sanayisini, altınını ve istikrarını vurur, bina yıkabilir." },
	"intercept": { "name": "Önleme", "icon": "🎯", "target": "any", "air_w": 0.8, "upkeep": 1.0,
		"desc": "Sahaya giren bombardıman ve yakın destek uçaklarını avlar (onlara karşı ×2)." },
	"naval": { "name": "Deniz Saldırısı", "icon": "⚓", "target": "any", "air_w": 0.2, "upkeep": 1.1,
		"desc": "Sahadaki limanda bekleyen ya da kıyıyı abluka eden düşman filolarını vurur." },
}
const MISSION_ORDER: Array[String] = ["base", "superiority", "cas", "strategic", "intercept", "naval"]
const BASE_CAPACITY: int = 24          # seviye başına uçak
const BASE_MAX: int = 3
const BASE_COST: Dictionary = { "industry": 60.0, "gold": 45.0 }
const BASE_MONTHS: int = 3
const BATCH: int = 4                   # bir üretim siparişi = 4 uçak
const MAX_AIR_QUEUE: int = 3
const UPKEEP_RATE: float = 0.025       # uçak altın maliyetinin aylık oranı
const BASE_UPKEEP: float = 1.0         # üs seviyesi başına

var wings: Dictionary = {}       # id -> { id, owner, type, n, base, mission, region, xp }
var superiority: Dictionary = {} # region(city id) -> { f: 0..1 }
var cas_power: Dictionary = {}   # region -> { f: güç }
var bombed: Dictionary = {}      # city id -> { by, dmg }  (bu ay)
var battles: Dictionary = {}     # region -> [a, b, la, lb] (bu ay)
var _next_id: int = 1

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	GameManager.month_passed.connect(_on_month)


func reset() -> void:
	wings.clear()
	superiority.clear()
	cas_power.clear()
	bombed.clear()
	battles.clear()
	_next_id = 1


# --- Sorgular -------------------------------------------------------------------------

func is_unlocked(f: int, type: String) -> bool:
	var req: String = GameManager.aircraft[type].get("requires_tech", "")
	return req == "" or TechManager.has(f, req)


func has_aviation(f: int) -> bool:
	return TechManager.has(f, "aviation")


func base_level(cid: int) -> int:
	return int(EconomyManager.cities.get(cid, {}).get("airbase", 0))


func bases_of(f: int) -> Array[int]:
	var out: Array[int] = []
	for cid: int in EconomyManager.cities_of(f):
		if base_level(cid) > 0:
			out.append(cid)
	return out


func wings_of(f: int) -> Array:
	var out: Array = []
	for id: int in wings:
		if int(wings[id]["owner"]) == f:
			out.append(wings[id])
	return out


func wings_at(cid: int) -> Array:
	var out: Array = []
	for id: int in wings:
		if int(wings[id]["base"]) == cid:
			out.append(wings[id])
	return out


func planes_at(cid: int) -> int:
	var n: int = 0
	for w: Dictionary in wings_at(cid):
		n += int(w["n"])
	return n


func queued_at(cid: int) -> int:
	var n: int = 0
	for q: Dictionary in EconomyManager.cities.get(cid, {}).get("air_queue", []):
		n += int(q["n"])
	return n


func capacity(cid: int) -> int:
	return base_level(cid) * BASE_CAPACITY


func plane_count(f: int) -> int:
	var n: int = 0
	for w: Dictionary in wings_of(f):
		n += int(w["n"])
	return n


func planes_by_type(f: int) -> Dictionary:
	var out: Dictionary = {}
	for w: Dictionary in wings_of(f):
		out[w["type"]] = int(out.get(w["type"], 0)) + int(w["n"])
	return out


func _eff(w: Dictionary) -> float:
	var f: int = int(w["owner"])
	return (1.0 + 0.25 * float(w["xp"])) * (1.0 + TechManager.bonus(f, "air_mult") + TechManager.bonus(f, "attack_mult") * 0.5)


func wing_stat(w: Dictionary, key: String) -> float:
	return float(GameManager.aircraft[w["type"]][key]) * int(w["n"]) * _eff(w)


## Devletin toplam hava gücü (hava + yer saldırı değerleri).
func strength(f: int) -> float:
	var s: float = 0.0
	for w: Dictionary in wings_of(f):
		s += wing_stat(w, "air") + 0.5 * wing_stat(w, "ground") + 0.5 * wing_stat(w, "strat") + 0.3 * wing_stat(w, "defense")
	return s


func upkeep(f: int) -> float:
	var u: float = 0.0
	for w: Dictionary in wings_of(f):
		u += int(w["n"]) * float(GameManager.aircraft[w["type"]]["cost"]["gold"]) * UPKEEP_RATE \
				* float(MISSIONS[w["mission"]]["upkeep"])
	for cid: int in bases_of(f):
		u += base_level(cid) * BASE_UPKEEP
	return u * maxf(0.3, 1.0 + TechManager.bonus(f, "upkeep_mult"))


func region_pos(region: int) -> Vector2:
	return EconomyManager.cities[region]["pos"] if EconomyManager.cities.has(region) else Vector2.ZERO


func region_name(region: int) -> String:
	return "%s hava sahası" % EconomyManager.cities[region]["name"] if EconomyManager.cities.has(region) else "?"


func in_range(w: Dictionary, region: int) -> bool:
	if not EconomyManager.cities.has(region) or not EconomyManager.cities.has(int(w["base"])):
		return false
	return region_pos(int(w["base"])).distance_to(region_pos(region)) <= float(GameManager.aircraft[w["type"]]["range"])


## Sahada f devletinin hava üstünlüğü (0..1). Kimse yoksa 0.5.
func sup(f: int, region: int) -> float:
	var r: Dictionary = superiority.get(region, {})
	if r.has(f):
		return float(r[f])
	for g: int in r:
		if DiplomacyManager.is_at_war(f, g) and float(r[g]) > 0.0:
			return 1.0 - float(r[g])
	return 0.5


## Kara savaşı çarpanı: hava üstünlüğü ±%10, yakın destek +%30'a kadar.
func ground_mult(f: int, region: int) -> float:
	if region < 0 or superiority.is_empty() and cas_power.is_empty():
		return 1.0
	var s: float = sup(f, region)
	var m: float = 1.0 + 0.2 * (s - 0.5)
	var cp: float = float(cas_power.get(region, {}).get(f, 0.0))
	if cp > 0.0:
		m += 0.3 * cp / (cp + 120.0) * (0.4 + 0.6 * s)
	return m


## Şehrin hava savunması: o şehrin illerindeki "aa" tahkimatı + Radar.
func aa_level(cid: int) -> float:
	var lv: float = 0.0
	if BorderManager.active:
		for p: Dictionary in BorderManager.provinces:
			if int(p["city"]) == cid:
				lv += BorderManager.level(int(p["id"]), "aa") + 0.5 * BorderManager.level(int(p["id"]), "radar")
	var c: Dictionary = EconomyManager.cities.get(cid, {})
	if not c.is_empty():
		lv += 0.5 * base_level(cid)
		lv *= 1.0 + TechManager.bonus(int(c["owner"]), "air_def_mult")
	return lv


# --- Üs ve üretim ---------------------------------------------------------------------

func base_cost(cid: int) -> Dictionary:
	var k: float = float(base_level(cid) + 1)
	return { "industry": BASE_COST["industry"] * k, "gold": BASE_COST["gold"] * k }


func can_build_base(cid: int) -> String:
	var c: Dictionary = EconomyManager.cities.get(cid, {})
	if c.is_empty():
		return "Geçersiz"
	var f: int = c["owner"]
	if not has_aviation(f):
		return "Gerekli: Havacılık"
	if int(c.get("airbase_build", 0)) > 0:
		return "İnşa sürüyor"
	if base_level(cid) >= BASE_MAX:
		return "En yüksek seviye"
	if not EconomyManager.can_afford(f, base_cost(cid)):
		return "Yetersiz kaynak"
	return ""


func build_base(cid: int) -> String:
	var err: String = can_build_base(cid)
	if err != "":
		return err
	var c: Dictionary = EconomyManager.cities[cid]
	EconomyManager.spend(c["owner"], base_cost(cid))
	c["airbase_build"] = BASE_MONTHS
	EconomyManager.city_changed.emit(cid)
	changed.emit()
	return ""


func plane_cost(f: int, type: String) -> Dictionary:
	var base: Dictionary = GameManager.aircraft[type]["cost"]
	var mod: float = GameManager.get_ideology_modifier(DiplomacyManager.get_ideology(f), "unit_cost") \
			* FinanceManager.policy_mult(f, "unit_cost")
	return { "industry": float(base["industry"]) * BATCH * mod, "gold": float(base["gold"]) * BATCH * mod }


func can_build_plane(cid: int, type: String) -> String:
	var c: Dictionary = EconomyManager.cities.get(cid, {})
	if c.is_empty() or not GameManager.aircraft.has(type):
		return "Geçersiz"
	var f: int = c["owner"]
	if not is_unlocked(f, type):
		var req: String = GameManager.aircraft[type]["requires_tech"]
		return "Gerekli: %s" % TechManager.techs[req]["name"] if TechManager.techs.has(req) else "Teknoloji gerekli"
	if base_level(cid) <= 0:
		return "Hava üssü gerekli"
	if c.get("air_queue", []).size() >= MAX_AIR_QUEUE:
		return "Üretim hattı dolu"
	if planes_at(cid) + queued_at(cid) + BATCH > capacity(cid):
		return "Üs dolu (%d)" % capacity(cid)
	if c["manpower"] < float(GameManager.aircraft[type]["cost"]["manpower"]) * BATCH - 0.001:
		return "Yetersiz işgücü"
	if not EconomyManager.can_afford(f, plane_cost(f, type)):
		return "Yetersiz kaynak"
	return ""


func queue_plane(cid: int, type: String) -> String:
	var err: String = can_build_plane(cid, type)
	if err != "":
		return err
	var c: Dictionary = EconomyManager.cities[cid]
	var f: int = c["owner"]
	EconomyManager.spend(f, plane_cost(f, type))
	c["manpower"] -= float(GameManager.aircraft[type]["cost"]["manpower"]) * BATCH
	var months: int = int(GameManager.aircraft[type]["months"])
	months = maxi(1, ceili(months / GameManager.get_ideology_modifier(DiplomacyManager.get_ideology(f), "military_production")))
	if not c.has("air_queue"):
		c["air_queue"] = []
	c["air_queue"].append({ "type": type, "n": BATCH, "remaining": months, "total": months })
	EconomyManager.city_changed.emit(cid)
	changed.emit()
	return ""


func _add_planes(f: int, cid: int, type: String, n: int) -> void:
	for w: Dictionary in wings_at(cid):
		if w["type"] == type and int(w["owner"]) == f:
			var tot: int = int(w["n"]) + n
			w["xp"] = float(w["xp"]) * int(w["n"]) / maxf(1.0, tot)   # yeni pilotlar deneyimi sulandırır
			w["n"] = tot
			return
	wings[_next_id] = { "id": _next_id, "owner": f, "type": type, "n": n, "base": cid,
		"mission": "base", "region": cid, "xp": 0.0 }
	_next_id += 1


## Grubu hurdaya ayır: altının %20'si geri döner.
func scrap(id: int, n: int = -1) -> String:
	if not wings.has(id):
		return "Grup yok"
	var w: Dictionary = wings[id]
	n = int(w["n"]) if n < 0 else mini(n, int(w["n"]))
	w["n"] = int(w["n"]) - n
	var c: Dictionary = EconomyManager.cities.get(int(w["base"]), {})
	if not c.is_empty():
		c["stock"]["gold"] += float(GameManager.aircraft[w["type"]]["cost"]["gold"]) * 0.2 * n
	if int(w["n"]) <= 0:
		wings.erase(id)
	changed.emit()
	return ""


## Grubu başka bir üsse taşı.
func rebase(id: int, cid: int) -> String:
	if not wings.has(id):
		return "Grup yok"
	var w: Dictionary = wings[id]
	if base_level(cid) <= 0 or int(EconomyManager.cities[cid]["owner"]) != int(w["owner"]):
		return "Hedefte hava üssü yok"
	if planes_at(cid) + int(w["n"]) > capacity(cid):
		return "Üs dolu"
	for o: Dictionary in wings_at(cid):
		if o["type"] == w["type"] and o != w:
			var tot: int = int(o["n"]) + int(w["n"])
			o["xp"] = (float(o["xp"]) * int(o["n"]) + float(w["xp"]) * int(w["n"])) / maxf(1.0, tot)
			o["n"] = tot
			wings.erase(id)
			changed.emit()
			return ""
	w["base"] = cid
	if not in_range(w, int(w["region"])):
		w["mission"] = "base"
		w["region"] = cid
	changed.emit()
	return ""


# --- Görevler ------------------------------------------------------------------------

func can_assign(w: Dictionary, mission: String, region: int) -> String:
	if not MISSIONS.has(mission):
		return "Geçersiz görev"
	if mission == "base":
		return ""
	if not EconomyManager.cities.has(region):
		return "Hedef saha seç"
	var f: int = int(w["owner"])
	var t: int = int(EconomyManager.cities[region]["owner"])
	if MISSIONS[mission]["target"] == "enemy" and not DiplomacyManager.is_at_war(f, t):
		return "Sadece savaştığın devletin şehri bombalanır"
	if not in_range(w, region):
		return "Menzil dışı (%d km)" % roundi(region_pos(int(w["base"])).distance_to(region_pos(region)) / 4.0)
	return ""


func set_mission(id: int, mission: String, region: int = -1) -> String:
	if not wings.has(id):
		return "Grup yok"
	var w: Dictionary = wings[id]
	if mission == "base":
		region = int(w["base"])
	var err: String = can_assign(w, mission, region)
	if err != "":
		return err
	w["mission"] = mission
	w["region"] = region
	changed.emit()
	return ""


func mission_text(w: Dictionary) -> String:
	var m: Dictionary = MISSIONS[w["mission"]]
	if w["mission"] == "base":
		return "%s %s" % [m["icon"], m["name"]]
	return "%s %s → %s" % [m["icon"], m["name"], EconomyManager.cities[int(w["region"])]["name"]]


## Grubun bulunduğu (uçtuğu) saha.
func wing_region(w: Dictionary) -> int:
	return int(w["base"]) if w["mission"] == "base" else int(w["region"])


# --- Aylık ----------------------------------------------------------------------------

func _on_month(_y: int, _m: int) -> void:
	if EconomyManager.cities.is_empty():
		return
	_production()
	_validate()
	for f: int in DiplomacyManager.alive_factions():
		if f != GameManager.PLAYER_ID:
			_ai(f)
	_resolve()
	changed.emit()


func _production() -> void:
	for cid: int in EconomyManager.cities:
		var c: Dictionary = EconomyManager.cities[cid]
		var f: int = c["owner"]
		if int(c.get("airbase_build", 0)) > 0:
			c["airbase_build"] = int(c["airbase_build"]) - 1
			if int(c["airbase_build"]) <= 0:
				c["airbase"] = base_level(cid) + 1
				c.erase("airbase_build")
				if f == GameManager.PLAYER_ID:
					GameManager.notify("🛫 %s hava üssü seviye %d hazır." % [c["name"], base_level(cid)], "good")
				EconomyManager.city_changed.emit(cid)
		var q: Array = c.get("air_queue", [])
		if q.is_empty():
			continue
		var item: Dictionary = q[0]
		item["remaining"] = int(item["remaining"]) - 1
		if int(item["remaining"]) <= 0:
			q.pop_front()
			_add_planes(f, cid, item["type"], int(item["n"]))
			if f == GameManager.PLAYER_ID:
				GameManager.notify("✈ %s üssü: %d %s hizmete girdi." % [c["name"], int(item["n"]), GameManager.aircraft[item["type"]]["name"]], "good")
		EconomyManager.city_changed.emit(cid)


func _validate() -> void:
	for id: int in wings.keys():
		var w: Dictionary = wings[id]
		var f: int = int(w["owner"])
		var b: int = int(w["base"])
		# Üs düştüyse en yakın kendi üssüne kaç; yoksa grup dağılır.
		if not EconomyManager.cities.has(b) or int(EconomyManager.cities[b]["owner"]) != f or base_level(b) <= 0:
			var best: int = -1
			var bd: float = INF
			for cid: int in bases_of(f):
				var d: float = region_pos(cid).distance_to(region_pos(b))
				if d < bd and planes_at(cid) + int(w["n"]) <= capacity(cid):
					bd = d
					best = cid
			if best < 0:
				if f == GameManager.PLAYER_ID:
					GameManager.notify("✈ Üssü düşen %d uçak kaybedildi." % int(w["n"]), "bad")
				wings.erase(id)
				continue
			w["n"] = maxi(1, roundi(int(w["n"]) * 0.7))
			w["base"] = best
			w["mission"] = "base"
			w["region"] = best
			if f == GameManager.PLAYER_ID:
				GameManager.notify("✈ Üs kaybedildi: hava grubu %s üssüne çekildi." % EconomyManager.cities[best]["name"], "bad")
			# aynı tipte grup varsa birleştir
			rebase(id, best)
			continue
		if w["mission"] != "base" and can_assign(w, w["mission"], int(w["region"])) != "":
			w["mission"] = "base"
			w["region"] = b
			if f == GameManager.PLAYER_ID:
				GameManager.notify("✈ Hava grubunun hedefi geçersizleşti, üsse döndü.", "info")


func _resolve() -> void:
	superiority.clear()
	cas_power.clear()
	bombed.clear()
	battles.clear()
	# Sahalardaki güçler
	var present: Dictionary = {}   # region -> { f: { air, cas, intercept, wings[] } }
	for id: int in wings:
		var w: Dictionary = wings[id]
		if int(w["n"]) <= 0:
			continue
		var r: int = wing_region(w)
		var f: int = int(w["owner"])
		if not present.has(r):
			present[r] = {}
		if not present[r].has(f):
			present[r][f] = { "air": 0.0, "cas": 0.0, "intercept": 0.0, "wings": [] }
		var e: Dictionary = present[r][f]
		e["wings"].append(w)
		e["air"] += wing_stat(w, "air") * float(MISSIONS[w["mission"]]["air_w"]) + wing_stat(w, "defense") * 0.15
		if w["mission"] == "cas":
			e["cas"] += wing_stat(w, "ground")
		if w["mission"] == "intercept":
			e["intercept"] += wing_stat(w, "air")
	var p: int = GameManager.PLAYER_ID
	for r: int in present:
		var fs: Dictionary = present[r]
		var owner: int = int(EconomyManager.cities[r]["owner"]) if EconomyManager.cities.has(r) else -1
		var aa: float = aa_level(r) if owner >= 0 else 0.0
		superiority[r] = {}
		cas_power[r] = {}
		for f: int in fs:
			var own: float = float(fs[f]["air"]) + (aa * 6.0 if f == owner else 0.0)
			var enemy: float = 0.0
			var enemy_int: float = 0.0
			for g: int in fs:
				if g != f and DiplomacyManager.is_at_war(f, g):
					enemy += float(fs[g]["air"]) + (aa * 6.0 if g == owner else 0.0)
					enemy_int += float(fs[g]["intercept"])
			if f != owner and owner >= 0 and DiplomacyManager.is_at_war(f, owner) and not fs.has(owner):
				enemy += aa * 6.0
			var s: float = own / maxf(1.0, own + enemy) if enemy > 0.0 else 1.0
			superiority[r][f] = s
			cas_power[r][f] = float(fs[f]["cas"])
			# Kayıplar: düşman hava gücü + önleme (bombardıman/CAS'a karşı ×2) + hava savunması
			var hostile_aa: float = aa if owner >= 0 and owner != f and DiplomacyManager.is_at_war(f, owner) else 0.0
			if enemy <= 0.0 and hostile_aa <= 0.0:
				continue
			var lost: int = 0
			for w: Dictionary in fs[f]["wings"]:
				var role: String = GameManager.aircraft[w["type"]]["role"]
				var frac: float = 0.14 * enemy / maxf(1.0, own + enemy)
				if role != "fighter" and enemy_int > 0.0:
					frac += 0.10 * enemy_int / maxf(1.0, enemy_int + float(fs[f]["air"]))
				var aa_hit: float = 0.012 * hostile_aa
				if GameManager.aircraft[w["type"]].get("stealth", false):
					aa_hit *= 0.25
					frac *= 0.6
				frac = clampf(frac + aa_hit, 0.0, 0.45)
				var ex: float = int(w["n"]) * frac
				var k: int = floori(ex) + (1 if _rng.randf() < ex - floorf(ex) else 0)
				k = mini(k, int(w["n"]))
				w["n"] = int(w["n"]) - k
				lost += k
				w["xp"] = minf(1.0, float(w["xp"]) + 0.06)
				if k > 0 and not GameManager.aircraft[w["type"]].get("crewless", false):
					MilitaryManager.record_loss(f, k)
			if lost > 0 or enemy > 0.0:
				var key: int = r
				if not battles.has(key):
					battles[key] = {}
				battles[key][f] = lost
		if battles.has(r) and battles[r].size() >= 2:
			var ks: Array = battles[r].keys()
			air_battle.emit(region_pos(r), int(ks[0]), int(ks[1]))
			if battles[r].has(p):
				var foe: int = -1
				for g: int in battles[r]:
					if g != p:
						foe = g
				GameManager.notify("✈ %s üzerinde hava muharebesi (%s). Kayıplar: %d / %d uçak. Üstünlük %%%d" % [
					EconomyManager.cities[r]["name"], DiplomacyManager.get_faction_name(foe),
					int(battles[r][p]), int(battles[r].get(foe, 0)), roundi(100.0 * sup(p, r))],
					"good" if sup(p, r) >= 0.5 else "war")
	# Görev etkileri
	for id: int in wings:
		var w: Dictionary = wings[id]
		if int(w["n"]) <= 0:
			continue
		match String(w["mission"]):
			"strategic":
				_bomb(w)
			"naval":
				_naval_strike(w)
	for id: int in wings.keys():
		if int(wings[id]["n"]) <= 0:
			wings.erase(id)
	for r: int in bombed:
		var b: Dictionary = bombed[r]
		var c: Dictionary = EconomyManager.cities[r]
		if int(b["by"]) == p or int(c["owner"]) == p:
			var dmg: float = float(b["dmg"])
			var txt: String = "💣 %s bombalandı (%s): sanayi −%d, istikrar −%d" % [c["name"], DiplomacyManager.get_faction_name(int(b["by"])),
				roundi(dmg * 0.8), roundi(minf(6.0, dmg / 25.0))]
			if not b["lost"].is_empty():
				txt += "; yıkılan: " + ", ".join(b["lost"])
			GameManager.notify(txt + ".", "good" if int(b["by"]) == p else "bad")
	if not bombed.is_empty():
		EconomyManager.invalidate()


func _bomb(w: Dictionary) -> void:
	var r: int = int(w["region"])
	var c: Dictionary = EconomyManager.cities.get(r, {})
	if c.is_empty():
		return
	var f: int = int(w["owner"])
	var s: float = sup(f, r)
	var dmg: float = wing_stat(w, "strat") * (0.35 + 0.65 * s) / (1.0 + 0.12 * aa_level(r))
	if dmg < 1.0:
		return
	c["stock"]["industry"] = maxf(0.0, float(c["stock"]["industry"]) - dmg * 0.8)
	c["stock"]["gold"] = maxf(0.0, float(c["stock"]["gold"]) - dmg * 0.3)
	c["stability"] = maxf(0.0, float(c["stability"]) - minf(6.0, dmg / 25.0))
	var destroyed: String = ""
	if _rng.randf() < clampf(dmg / 350.0, 0.0, 0.5):
		var targets: Array = []
		for b: String in ["mega_factory", "factory", "arms_factory", "power_plant", "coal_plant", "data_center", "harbor"]:
			if int(c["buildings"].get(b, 0)) > 0:
				targets.append(b)
		if not targets.is_empty():
			destroyed = targets[_rng.randi() % targets.size()]
			c["buildings"][destroyed] = int(c["buildings"][destroyed]) - 1
			if int(c["buildings"][destroyed]) <= 0:
				c["buildings"].erase(destroyed)
	var prev: Dictionary = bombed.get(r, { "by": f, "dmg": 0.0, "lost": [] })
	bombed[r] = { "by": f, "dmg": float(prev["dmg"]) + dmg, "lost": prev["lost"] }
	if destroyed != "":
		bombed[r]["lost"].append(GameManager.buildings[destroyed]["name"])
	city_bombed.emit(r, f, dmg)
	EconomyManager.city_changed.emit(r)


func _naval_strike(w: Dictionary) -> void:
	var r: int = int(w["region"])
	if not NavalManager.ports.has(r):
		return
	var f: int = int(w["owner"])
	var owner: int = int(EconomyManager.cities[r]["owner"])
	# Hedef filolar: sahadaki limanda üslenen düşman ya da bu kıyıyı abluka eden düşman.
	var targets: Array[int] = []
	for g: int in NavalManager.fleets:
		if g == f or not DiplomacyManager.is_at_war(f, g) or NavalManager.ship_count(g) == 0:
			continue
		if NavalManager.base_city(g) == r and NavalManager.fleet(g)["mission"] == "port":
			targets.append(g)
		elif int(NavalManager.fleet(g)["target"]) == owner and owner == f:
			targets.append(g)
	if targets.is_empty():
		return
	var g: int = targets[_rng.randi() % targets.size()]
	var power: float = wing_stat(w, "naval") * (0.3 + 0.7 * sup(f, r))
	var ships: Dictionary = NavalManager.fleet(g)["ships"]
	var ex: float = power / 160.0
	var k: int = mini(floori(ex) + (1 if _rng.randf() < ex - floorf(ex) else 0), NavalManager.ship_count(g))
	var sunk: Array = []
	for i: int in k:
		var keys: Array = ships.keys()
		if keys.is_empty():
			break
		var s: String = keys[_rng.randi() % keys.size()]
		ships[s] = int(ships[s]) - 1
		sunk.append(GameManager.ships[s]["name"])
		if int(ships[s]) <= 0:
			ships.erase(s)
	# Uçaksavar ateşi
	var lost: int = mini(int(w["n"]), roundi(int(w["n"]) * 0.03 * NavalManager.ship_count(g) / 4.0))
	w["n"] = int(w["n"]) - lost
	if k > 0:
		MilitaryManager.record_loss(g, k * 2)
		NavalManager.changed.emit()
		var p: int = GameManager.PLAYER_ID
		if f == p or g == p:
			GameManager.notify("⚓✈ Deniz saldırısı (%s): %s batırıldı." % [EconomyManager.cities[r]["name"], ", ".join(sunk)],
				"good" if f == p else "bad")


# --- Yapay zekâ ------------------------------------------------------------------------

func _best(f: int, role: String) -> String:
	var best: String = ""
	var bv: float = -1.0
	for t: String in GameManager.aircraft:
		var d: Dictionary = GameManager.aircraft[t]
		if d["role"] != role or not is_unlocked(f, t):
			continue
		var v: float = float(d["air"]) + float(d["ground"]) + float(d["strat"]) + float(d["naval"]) + float(d["defense"]) * 0.5
		if v > bv:
			bv = v
			best = t
	return best


func _ai(f: int) -> void:
	if not has_aviation(f):
		return
	var gold: float = float(EconomyManager.faction_totals(f)["gold"])
	var enemies: Array = DiplomacyManager.enemies_of(f)
	var at_war: bool = not enemies.is_empty()
	var cities: Array[int] = EconomyManager.cities_of(f)
	if cities.is_empty():
		return
	# 1) Üsler: başkentte bir üs; savaşta düşmana en yakın şehirde ikinci üs.
	var bases: Array[int] = bases_of(f)
	var main: int = DiplomacyManager.main_city(f)
	if bases.is_empty():
		if gold > 160.0 and main >= 0:
			build_base(main)
		return
	var target_planes: int = 4 + 3 * cities.size() + (10 if at_war else 0)
	var cap: int = 0
	for b: int in bases:
		cap += capacity(b)
	if plane_count(f) + 6 > cap and gold > 220.0:
		var pick: int = -1
		for cid: int in cities:
			if can_build_base(cid) == "" and (pick < 0 or base_level(cid) < base_level(pick)):
				pick = cid
		if pick >= 0:
			build_base(pick)
	# 2) Üretim
	if plane_count(f) < target_planes and gold > (120.0 if at_war else 260.0):
		var counts: Dictionary = {}
		for t: String in planes_by_type(f):
			var role: String = GameManager.aircraft[t]["role"]
			counts[role] = int(counts.get(role, 0)) + int(planes_by_type(f)[t])
		var want: String = "fighter"
		var n: int = maxi(1, plane_count(f))
		if float(counts.get("fighter", 0)) / n > 0.5 and _best(f, "cas") != "":
			want = "cas"
		if float(counts.get("cas", 0)) / n > 0.25 and float(counts.get("fighter", 0)) / n > 0.45 and _best(f, "strategic") != "":
			want = "strategic"
		var t: String = _best(f, want)
		if t == "":
			t = _best(f, "fighter")
		for b: int in bases:
			if t != "" and queue_plane(b, t) == "":
				break
	# 3) Görevler
	if not at_war:
		for w: Dictionary in wings_of(f):
			if w["mission"] != "base":
				set_mission(int(w["id"]), "base")
		return
	# Cephe: düşman ordusu yaklaşan kendi şehri ya da düşmanın en yakın şehri.
	var front: int = -1
	for aid: int in MilitaryManager.armies:
		var a: Dictionary = MilitaryManager.armies[aid]
		if enemies.has(int(a["owner"])) and EconomyManager.cities.has(int(a.get("to", -1))) \
				and int(EconomyManager.cities[int(a["to"])]["owner"]) == f:
			front = int(a["to"])
			break
	var origin: Vector2 = region_pos(main if main >= 0 else cities[0])
	var enemy_cities: Array[int] = []
	for e: int in enemies:
		enemy_cities.append_array(EconomyManager.cities_of(e))
	enemy_cities.sort_custom(func(a: int, b: int) -> bool:
		return region_pos(a).distance_to(origin) < region_pos(b).distance_to(origin))
	if front < 0 and not enemy_cities.is_empty():
		front = enemy_cities[0]
	# Geçen ay en çok bombalanan kendi şehri: avcılar orada önleme yapar.
	var threat: int = -1
	var tdmg: float = 0.0
	for cid: int in bombed:
		if int(EconomyManager.cities[cid]["owner"]) == f and float(bombed[cid]["dmg"]) > tdmg:
			tdmg = float(bombed[cid]["dmg"])
			threat = cid
	for w: Dictionary in wings_of(f):
		var role: String = GameManager.aircraft[w["type"]]["role"]
		var done: bool = false
		match role:
			"fighter":
				if threat >= 0:
					done = set_mission(int(w["id"]), "intercept", threat) == ""
				if not done:
					done = front >= 0 and set_mission(int(w["id"]), "superiority", front) == ""
				if not done:
					done = set_mission(int(w["id"]), "intercept", int(w["base"])) == ""
			"cas":
				done = front >= 0 and set_mission(int(w["id"]), "cas", front) == ""
			"strategic":
				var best: int = -1
				var bv: float = -1.0
				for cid: int in enemy_cities:
					var v: float = float(EconomyManager.cities[cid]["pop"]) / (1.0 + aa_level(cid))
					if v > bv and in_range(w, cid):
						bv = v
						best = cid
				done = best >= 0 and set_mission(int(w["id"]), "strategic", best) == ""
			"naval":
				for cid: int in enemy_cities:
					if NavalManager.ports.has(cid) and set_mission(int(w["id"]), "naval", cid) == "":
						done = true
						break
		if not done and w["mission"] != "base":
			set_mission(int(w["id"]), "base")
