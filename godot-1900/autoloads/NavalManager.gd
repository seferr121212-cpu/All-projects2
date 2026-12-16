extends Node
## Donanma: kıyı şehirleri ve limanlar, gemi inşası, filo görevleri, deniz savaşları,
## deniz ticareti, abluka, ticaret akını ve çıkarma harekâtı.
##
## Her devletin tek bir filosu vardır; filo bir göreve atanır:
##  • Limanda: kıyı şehirlerini savunur (kıyı savunmasına filo gücü eklenir), bakım yarıya iner.
##  • Ticaret koruma: kendi deniz ticaretini akınlara ve ablukaya karşı korur.
##  • Abluka (savaştaki hedef): hedef filoyu yenerse hedefin deniz ticareti ve liman gelirleri çöker.
##  • Ticaret akını: hedefin deniz ticaretinden altın çalar (denizaltılar en etkili).
##  • Çıkarma desteği: deniz hâkimiyeti sağlanırsa ordular denizden hedefin kıyı şehirlerine taşınır.

signal changed
signal naval_battle(pos: Vector2, a: int, b: int)

const MISSIONS: Dictionary = {
	"port": { "name": "Limanda", "upkeep": 0.5, "target": false,
		"desc": "Kıyı şehirlerini savunur (+filo savunmasının %25'i), bakım yarı fiyat." },
	"escort": { "name": "Ticaret Koruma", "upkeep": 1.0, "target": false,
		"desc": "Deniz ticaretini akın ve ablukaya karşı korur." },
	"blockade": { "name": "Abluka", "upkeep": 1.2, "target": true,
		"desc": "Hedef filoyu yenerse hedefin deniz ticareti −%70, kıyı şehirleri altın −%20, gıda −%10." },
	"raid": { "name": "Ticaret Akını", "upkeep": 1.1, "target": true,
		"desc": "Hedefin deniz ticaretinden altın çalar; denizaltılar en etkilisi, muhripler karşı koyar." },
	"invasion": { "name": "Çıkarma Desteği", "upkeep": 1.3, "target": true,
		"desc": "Deniz hâkimiyeti kurulursa ordular denizden hedefin kıyı şehirlerine çıkarma yapar." },
}
const MISSION_ORDER: Array[String] = ["port", "escort", "blockade", "raid", "invasion"]
const MAX_SHIP_QUEUE: int = 2
const UPKEEP_RATE: float = 0.02          # gemi altın maliyetinin aylık oranı
const COAST_DEF_SHARE: float = 0.25
const SEA_ROUTE_MULT: float = 1.4

var ports: Dictionary = {}       # city_id -> Vector2 (limandaki filo konumu)
var fleets: Dictionary = {}      # f -> { ships, mission, target, base }
var blockaded: Dictionary = {}   # f -> ablukayı uygulayan
var supremacy: Dictionary = {}   # "a>b" -> true (a, b'ye karşı deniz hâkimiyetinde)
var raid_loss: Dictionary = {}   # f -> bu ay akınla kaybedilen altın

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	GameManager.month_passed.connect(_on_month)


func setup(data: Dictionary, city_of_map: Array) -> void:
	ports.clear()
	fleets.clear()
	blockaded.clear()
	supremacy.clear()
	raid_loss.clear()
	var ps: Array = data.get("ports", [])
	for k: int in ps.size():
		if ps[k] != null and k < city_of_map.size():
			ports[int(city_of_map[k])] = Vector2(float(ps[k][0]), float(ps[k][1]))
	for f: int in GameManager.CITY_COUNT:
		fleets[f] = { "ships": {}, "mission": "port", "target": -1, "base": -1 }
	for cid: int in EconomyManager.cities:
		EconomyManager.cities[cid]["ship_queue"] = []


func is_coastal(city_id: int) -> bool:
	return ports.has(city_id)


func coastal_cities(f: int) -> Array[int]:
	var out: Array[int] = []
	for cid: int in EconomyManager.cities_of(f):
		if ports.has(cid):
			out.append(cid)
	return out


func has_navy_access(f: int) -> bool:
	return not coastal_cities(f).is_empty()


func fleet(f: int) -> Dictionary:
	if not fleets.has(f):
		fleets[f] = { "ships": {}, "mission": "port", "target": -1, "base": -1 }
	return fleets[f]


func ship_count(f: int) -> int:
	return MilitaryManager.units_count(fleet(f)["ships"])


## Filonun üssü: geçerli değilse ilk kıyı şehri.
func base_city(f: int) -> int:
	var fl: Dictionary = fleet(f)
	var b: int = int(fl["base"])
	if b >= 0 and EconomyManager.cities.has(b) and EconomyManager.cities[b]["owner"] == f and ports.has(b):
		return b
	var cs: Array[int] = coastal_cities(f)
	fl["base"] = cs[0] if not cs.is_empty() else -1
	return int(fl["base"])


func attack_power(f: int) -> float:
	var p: float = 0.0
	for s: String in fleet(f)["ships"]:
		p += fleet(f)["ships"][s] * float(GameManager.ships[s]["attack"])
	return p * (1.0 + TechManager.bonus(f, "attack_mult"))


func defense_power(f: int) -> float:
	var p: float = 0.0
	for s: String in fleet(f)["ships"]:
		p += fleet(f)["ships"][s] * float(GameManager.ships[s]["defense"])
	return p * (1.0 + TechManager.bonus(f, "defense_mult"))


func strength(f: int) -> float:
	return attack_power(f) + defense_power(f)


func asw_power(f: int) -> float:
	var p: float = 0.0
	for s: String in fleet(f)["ships"]:
		p += fleet(f)["ships"][s] * float(GameManager.ships[s]["asw"]) * float(GameManager.ships[s]["defense"])
	return p * (1.0 + TechManager.bonus(f, "asw_mult"))


func raid_power(f: int) -> float:
	var p: float = 0.0
	for s: String in fleet(f)["ships"]:
		p += fleet(f)["ships"][s] * float(GameManager.ships[s]["raid"]) * float(GameManager.ships[s]["attack"])
	return p


func upkeep(f: int) -> float:
	var u: float = 0.0
	for s: String in fleet(f)["ships"]:
		u += fleet(f)["ships"][s] * float(GameManager.ships[s]["cost"]["gold"]) * UPKEEP_RATE
	var m: float = float(MISSIONS[fleet(f)["mission"]]["upkeep"])
	return u * m * maxf(0.3, 1.0 + TechManager.bonus(f, "upkeep_mult"))


func fleet_text(f: int) -> String:
	return MilitaryManager.garrison_text_of(fleet(f)["ships"], GameManager.ships)


# --- İnşa ---------------------------------------------------------------------------

func ship_cost(f: int, sid: String) -> Dictionary:
	var base: Dictionary = GameManager.ships[sid]["cost"]
	var mod: float = GameManager.get_ideology_modifier(DiplomacyManager.get_ideology(f), "unit_cost") \
			* FinanceManager.policy_mult(f, "unit_cost")
	return { "industry": float(base["industry"]) * mod, "gold": float(base["gold"]) * mod }


func can_build_ship(city_id: int, sid: String) -> String:
	var c: Dictionary = EconomyManager.cities.get(city_id, {})
	if c.is_empty() or not GameManager.ships.has(sid):
		return "Geçersiz"
	var f: int = c["owner"]
	if not ports.has(city_id):
		return "Kıyı şehri değil"
	if not TechManager.is_ship_unlocked(f, sid):
		return "Gerekli: %s" % TechManager.techs[GameManager.ships[sid]["requires_tech"]]["name"]
	if int(c["buildings"].get("harbor", 0)) <= 0:
		return "Liman gerekli"
	if c.get("ship_queue", []).size() >= MAX_SHIP_QUEUE:
		return "Tersane dolu"
	if c["manpower"] < float(GameManager.ships[sid]["cost"]["manpower"]) - 0.001:
		return "Yetersiz işgücü"
	if not EconomyManager.can_afford(f, ship_cost(f, sid)):
		return "Yetersiz kaynak"
	return ""


func queue_ship(city_id: int, sid: String) -> String:
	var err: String = can_build_ship(city_id, sid)
	if err != "":
		return err
	var c: Dictionary = EconomyManager.cities[city_id]
	EconomyManager.spend(c["owner"], ship_cost(c["owner"], sid))
	c["manpower"] -= float(GameManager.ships[sid]["cost"]["manpower"])
	var months: int = int(GameManager.ships[sid]["months"])
	months = maxi(1, ceili(months / GameManager.get_ideology_modifier(DiplomacyManager.get_ideology(c["owner"]), "military_production")))
	if not c.has("ship_queue"):
		c["ship_queue"] = []
	c["ship_queue"].append({ "ship": sid, "remaining": months, "total": months })
	EconomyManager.city_changed.emit(city_id)
	changed.emit()
	return ""


## Gemileri hurdaya ayır: altın maliyetinin %20'si ve işgücünün yarısı geri döner.
func scrap(f: int, sid: String, n: int = 1) -> String:
	var ships: Dictionary = fleet(f)["ships"]
	if int(ships.get(sid, 0)) <= 0:
		return "Gemi yok"
	n = mini(n, ships[sid])
	ships[sid] -= n
	if ships[sid] <= 0:
		ships.erase(sid)
	var b: int = base_city(f)
	if b >= 0:
		var c: Dictionary = EconomyManager.cities[b]
		c["stock"]["gold"] += float(GameManager.ships[sid]["cost"]["gold"]) * 0.2 * n
		c["manpower"] += float(GameManager.ships[sid]["cost"]["manpower"]) * 0.5 * n
	changed.emit()
	return ""


# --- Görevler ------------------------------------------------------------------------

func set_mission(f: int, mission: String, target: int = -1) -> String:
	if not MISSIONS.has(mission):
		return "Geçersiz görev"
	if MISSIONS[mission]["target"]:
		if target < 0 or not DiplomacyManager.is_at_war(f, target):
			return "Bu görev için savaşta olduğun bir hedef seç"
		if not has_navy_access(target):
			return "Hedefin kıyısı yok"
	else:
		target = -1
	if ship_count(f) == 0 and mission != "port":
		return "Filon yok"
	var fl: Dictionary = fleet(f)
	fl["mission"] = mission
	fl["target"] = target
	changed.emit()
	return ""


func mission_name(f: int) -> String:
	var fl: Dictionary = fleet(f)
	var n: String = MISSIONS[fl["mission"]]["name"]
	if int(fl["target"]) >= 0:
		n += " → " + DiplomacyManager.get_faction_name(fl["target"])
	return n


func is_blockaded(f: int) -> bool:
	return blockaded.has(f)


func has_supremacy(a: int, b: int) -> bool:
	return supremacy.has("%d>%d" % [a, b])


## Ordu a devletinden hedef şehre denizden çıkarma yapabilir mi?
func can_land(f: int, target_city: int) -> bool:
	var t: Dictionary = EconomyManager.cities.get(target_city, {})
	if t.is_empty() or not ports.has(target_city):
		return false
	var fl: Dictionary = fleet(f)
	return fl["mission"] == "invasion" and int(fl["target"]) == int(t["owner"]) and has_supremacy(f, t["owner"]) \
			and base_city(f) >= 0


## Çıkarma desteği: uçak gemisi varsa +%15 hava desteği.
func landing_mult(f: int) -> float:
	return 0.85 + (0.15 if int(fleet(f)["ships"].get("carrier", 0)) > 0 else 0.0)


## Kıyı şehrinin filo katkısı (filo limanda ise).
func coastal_defense(city_id: int) -> float:
	if not ports.has(city_id):
		return 0.0
	var f: int = EconomyManager.cities[city_id]["owner"]
	if fleet(f)["mission"] != "port":
		return 0.0
	return defense_power(f) * COAST_DEF_SHARE


# --- Ticaret --------------------------------------------------------------------------

func is_sea_route(a: int, b: int) -> bool:
	return _has_harbor(a) and _has_harbor(b)


func _has_harbor(f: int) -> bool:
	for cid: int in coastal_cities(f):
		if int(EconomyManager.cities[cid]["buildings"].get("harbor", 0)) > 0:
			return true
	return false


## f'nin p ile ticaret rotasının gelir çarpanı.
func route_factor(f: int, p: int) -> float:
	if not is_sea_route(f, p):
		return 1.0
	var m: float = SEA_ROUTE_MULT * (1.0 + TechManager.bonus(f, "sea_trade_mult"))
	if is_blockaded(f) or is_blockaded(p):
		m *= 0.3
	return m


## Kıyı şehirlerinin abluka çarpanı (altın, gıda).
func blockade_mult(city_id: int, res: String) -> float:
	if not ports.has(city_id):
		return 1.0
	var f: int = EconomyManager.cities[city_id]["owner"]
	if not is_blockaded(f):
		return 1.0
	return 0.8 if res == "gold" else 0.9


# --- Aylık ----------------------------------------------------------------------------

func _on_month(_y: int, _m: int) -> void:
	if fleets.is_empty():
		return
	# Tersaneler
	for cid: int in EconomyManager.cities:
		var c: Dictionary = EconomyManager.cities[cid]
		var q: Array = c.get("ship_queue", [])
		if q.is_empty():
			continue
		var item: Dictionary = q[0]
		item["remaining"] -= 1
		if item["remaining"] <= 0:
			q.pop_front()
			var f: int = c["owner"]
			var ships: Dictionary = fleet(f)["ships"]
			ships[item["ship"]] = ships.get(item["ship"], 0) + 1
			if fleet(f)["base"] < 0:
				fleet(f)["base"] = cid
			if f == GameManager.PLAYER_ID:
				GameManager.notify("⚓ %s tersanesi: %s denize indirildi." % [c["name"], GameManager.ships[item["ship"]]["name"]], "good")
		EconomyManager.city_changed.emit(cid)
	# Kıyısı kalmayan devletin filosu limansız kalır: gemiler bozulur.
	for f: int in fleets:
		var fl: Dictionary = fleets[f]
		if base_city(f) < 0 and not fl["ships"].is_empty():
			fl["ships"] = MilitaryManager._scale(fl["ships"], 0.85)
		if MISSIONS[fl["mission"]]["target"]:
			var t: int = int(fl["target"])
			if t < 0 or not DiplomacyManager.is_at_war(f, t) or not DiplomacyManager.is_alive(t):
				fl["mission"] = "port"
				fl["target"] = -1
				if f == GameManager.PLAYER_ID:
					GameManager.notify("⚓ Filo hedefi geçersizleşti, limana dönüyor.", "info")
	var prev_block: Dictionary = blockaded.duplicate()
	blockaded.clear()
	supremacy.clear()
	raid_loss.clear()
	for f: int in fleets:
		var fl: Dictionary = fleets[f]
		var t: int = int(fl["target"])
		if t < 0 or ship_count(f) == 0:
			continue
		match String(fl["mission"]):
			"blockade", "invasion":
				var won: bool = true
				if ship_count(t) > 0 and _rng.randf() < 0.6:
					won = _battle(f, t)
				elif ship_count(t) > 0:
					won = strength(f) > strength(t) * (1.15 if fleet(t)["mission"] == "port" else 1.0)
				if won:
					supremacy["%d>%d" % [f, t]] = true
					if fl["mission"] == "blockade":
						blockaded[t] = f
			"raid":
				_raid(f, t)
	for t: int in blockaded:
		if not prev_block.has(t):
			var p: int = GameManager.PLAYER_ID
			if t == p or blockaded[t] == p:
				GameManager.notify("⚓ %s, %s kıyılarını ABLUKA altına aldı!" % [
					DiplomacyManager.get_faction_name(blockaded[t]), DiplomacyManager.get_faction_name(t)],
					"bad" if t == p else "good")
	if not blockaded.is_empty() or not prev_block.is_empty():
		EconomyManager.invalidate()
	changed.emit()


## Deniz savaşı. true = a kazandı.
func _battle(a: int, b: int) -> bool:
	var pa: float = attack_power(a) * _rng.randf_range(0.85, 1.15)
	var pb: float = attack_power(b) * _rng.randf_range(0.85, 1.15)
	if fleet(b)["mission"] == "port":
		pb *= 1.15   # kıyı topçusu ve liman desteği
	if fleet(b)["mission"] == "escort" or fleet(a)["mission"] == "escort":
		pass
	var total: float = maxf(1.0, pa + pb)
	var la: int = _apply_losses(a, 0.32 * pb / total, asw_power(b))
	var lb: int = _apply_losses(b, 0.32 * pa / total, asw_power(a))
	MilitaryManager.record_loss(a, la * 2)
	MilitaryManager.record_loss(b, lb * 2)
	var a_won: bool = pa > pb
	var p: int = GameManager.PLAYER_ID
	if a == p or b == p:
		var win_name: String = DiplomacyManager.get_faction_name(a if a_won else b)
		GameManager.notify("🌊 Deniz savaşı: %s – %s. Kayıplar %d / %d gemi. Üstün taraf: %s" % [
			DiplomacyManager.get_faction_name(a), DiplomacyManager.get_faction_name(b), la, lb, win_name],
			"good" if (a_won and a == p) or (not a_won and b == p) else "war")
	var bc: int = base_city(b)
	if bc >= 0:
		naval_battle.emit(ports[bc], a, b)
	return a_won


func _apply_losses(f: int, frac: float, enemy_asw: float) -> int:
	var ships: Dictionary = fleet(f)["ships"]
	var n_total: int = maxi(1, ship_count(f))
	var lost: int = 0
	for s: String in ships.keys():
		var fr: float = frac
		if GameManager.ships[s].get("stealth", false):
			# Denizaltılar ancak denizaltı avcılarıyla bulunur.
			fr *= clampf(0.3 + enemy_asw / (n_total * 12.0), 0.3, 1.6)
		var ex: float = ships[s] * fr
		var k: int = floori(ex) + (1 if _rng.randf() < ex - floorf(ex) else 0)
		k = mini(k, ships[s])
		ships[s] -= k
		lost += k
		if ships[s] <= 0:
			ships.erase(s)
	return lost


func _raid(f: int, t: int) -> void:
	var rp: float = raid_power(f)
	if rp <= 0.0:
		return
	var escort: float = asw_power(t) * (1.0 if fleet(t)["mission"] == "escort" else 0.3)
	var eff: float = rp * (1.0 - minf(0.85, escort / (rp + escort + 1.0)))
	var income: float = DiplomacyManager.route_income(t) + 2.0 * coastal_cities(t).size()
	var stolen: float = minf(income * 1.5, eff * 0.12)
	var tc: int = DiplomacyManager.main_city(t)
	var fc: int = DiplomacyManager.main_city(f)
	if tc >= 0 and stolen > 0.0:
		EconomyManager.cities[tc]["stock"]["gold"] -= stolen
		raid_loss[t] = raid_loss.get(t, 0.0) + stolen
		if fc >= 0:
			EconomyManager.cities[fc]["stock"]["gold"] += stolen * 0.5
	# Eskortlar akıncılara kayıp verdirir.
	if escort > 0.0:
		var lost: int = _apply_losses(f, 0.1 * escort / (rp + escort), escort)
		MilitaryManager.record_loss(f, lost * 2)
	var p: int = GameManager.PLAYER_ID
	if (t == p or f == p) and stolen >= 1.0 and GameManager.get_month() % 3 == 0:
		GameManager.notify("🏴‍☠️ %s akıncıları %s ticaretinden %d altın kopardı." % [
			DiplomacyManager.get_faction_name(f), DiplomacyManager.get_faction_name(t), roundi(stolen)],
			"good" if f == p else "bad")


# --- Yapay zekâ ----------------------------------------------------------------------

func ai_manage(f: int) -> void:
	if fleets.is_empty() or not has_navy_access(f):
		return
	var aggr: float = AIController.aggression(f)
	# Liman yoksa kur (ticaret ve donanma için)
	for cid: int in coastal_cities(f):
		var c: Dictionary = EconomyManager.cities[cid]
		if int(c["buildings"].get("harbor", 0)) == 0 and c["queue"].is_empty() and _rng.randf() < 0.3:
			EconomyManager.start_build(cid, "harbor")
	# Gemi inşası: düşmanların filosuna göre
	var threat: float = 0.0
	for e: int in DiplomacyManager.alive_factions():
		if e != f and has_navy_access(e) and (DiplomacyManager.is_at_war(f, e) or DiplomacyManager.get_relation(f, e) < -20.0):
			threat = maxf(threat, strength(e))
	var gold_rate: float = EconomyManager.faction_rates(f)["gold"]
	var want: float = 25.0 + threat * 1.1 + aggr * 40.0
	if strength(f) < want and gold_rate > 1.0 and _rng.randf() < 0.6:
		var best: String = ""
		var best_v: float = 0.0
		for sid: String in GameManager.ships:
			for cid: int in coastal_cities(f):
				if can_build_ship(cid, sid) == "":
					var v: float = float(GameManager.ships[sid]["attack"] + GameManager.ships[sid]["defense"]) * _rng.randf_range(0.8, 1.2)
					if v > best_v:
						best_v = v
						best = sid
		if best != "":
			for cid: int in coastal_cities(f):
				if queue_ship(cid, best) == "":
					break
	# Görev
	var fl: Dictionary = fleet(f)
	if ship_count(f) == 0:
		return
	var choice: String = "escort" if not DiplomacyManager.routes_of(f).is_empty() else "port"
	var target: int = -1
	for e: int in DiplomacyManager.enemies_of(f):
		if not has_navy_access(e):
			continue
		var ratio: float = strength(f) / maxf(1.0, strength(e))
		if ratio > 1.3:
			choice = "invasion" if aggr > 0.5 and _rng.randf() < 0.5 else "blockade"
			target = e
			break
		elif raid_power(f) > 20.0:
			choice = "raid"
			target = e
	if fl["mission"] != choice or int(fl["target"]) != target:
		set_mission(f, choice, target)
