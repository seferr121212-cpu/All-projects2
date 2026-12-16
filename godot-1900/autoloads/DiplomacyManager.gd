extends Node
## Gruplar (10 şehir-devlet), ilişkiler, savaş/barış, ittifak, ticaret rotaları ve casusluk.

const MAX_ROUTES: int = 3
const ROUTE_COST: float = 50.0
const ALLIANCE_THRESHOLD: float = 35.0
const SPY_COSTS: Dictionary = { "steal_tech": 150.0, "sabotage": 100.0, "incite": 120.0 }
const SPY_NAMES: Dictionary = {
	"steal_tech": "Teknoloji çal", "sabotage": "Sabotaj", "incite": "İsyan kışkırt",
}

var factions: Dictionary = {}   # id -> { id, name, color, ideology, alive }
var wars: Dictionary = {}       # "a_b" -> başlangıç ayı
var alliances: Dictionary = {}  # "a_b" -> true
var routes: Array[Vector2i] = []
var relations: Dictionary = {}  # "a_b" -> float

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	GameManager.month_passed.connect(_on_month)


func setup_factions(datas: Array) -> void:
	factions.clear()
	wars.clear()
	alliances.clear()
	routes.clear()
	relations.clear()
	for d: Dictionary in datas:
		factions[d["id"]] = { "id": d["id"], "name": d["name"], "color": d["color"], "ideology": d["ideology"], "alive": true }
	for a: int in factions:
		for b: int in factions:
			if a < b:
				relations[_key(a, b)] = affinity(factions[a]["ideology"], factions[b]["ideology"]) * 0.6 + _rng.randf_range(-12.0, 12.0)


func reset() -> void:
	factions.clear()
	wars.clear()
	alliances.clear()
	routes.clear()
	relations.clear()


func _key(a: int, b: int) -> String:
	return "%d_%d" % [mini(a, b), maxi(a, b)]


func affinity(ideo_a: String, ideo_b: String) -> float:
	return float(GameManager.get_ideology(ideo_a).get("affinity", {}).get(ideo_b, 0.0))


func get_ideology(f: int) -> String:
	return String(factions.get(f, {}).get("ideology", "democracy"))


func get_faction_name(f: int) -> String:
	return String(factions.get(f, {}).get("name", "?"))


func is_alive(f: int) -> bool:
	return factions.get(f, {}).get("alive", false)


func alive_factions() -> Array[int]:
	var out: Array[int] = []
	for f: int in factions:
		if factions[f]["alive"]:
			out.append(f)
	return out


func get_relation(a: int, b: int) -> float:
	return relations.get(_key(a, b), 0.0)


func add_relation(a: int, b: int, delta: float) -> void:
	if a != b:
		relations[_key(a, b)] = clampf(get_relation(a, b) + delta, -100.0, 100.0)


func is_at_war(a: int, b: int) -> bool:
	return wars.has(_key(a, b))


func is_at_war_any(f: int) -> bool:
	return not enemies_of(f).is_empty()


func is_allied(a: int, b: int) -> bool:
	return alliances.has(_key(a, b))


func has_route(a: int, b: int) -> bool:
	return routes.has(Vector2i(mini(a, b), maxi(a, b)))


func enemies_of(f: int) -> Array[int]:
	var out: Array[int] = []
	for o: int in factions:
		if o != f and is_at_war(f, o):
			out.append(o)
	return out


func allies_of(f: int) -> Array[int]:
	var out: Array[int] = []
	for o: int in factions:
		if o != f and is_allied(f, o):
			out.append(o)
	return out


func routes_of(f: int) -> Array[int]:
	var out: Array[int] = []
	for r: Vector2i in routes:
		if r.x == f:
			out.append(r.y)
		elif r.y == f:
			out.append(r.x)
	return out


func main_city(f: int) -> int:
	var owned: Array[int] = EconomyManager.cities_of(f)
	return owned.min() if not owned.is_empty() else -1


func war_months(a: int, b: int) -> int:
	return GameManager.total_months() - int(wars.get(_key(a, b), GameManager.total_months()))


## Rotalardan faction'ın ana şehrine akan altın (ay başına).
func route_income(f: int) -> float:
	var total: float = 0.0
	var my_city: int = main_city(f)
	if my_city < 0:
		return 0.0
	for p: int in routes_of(f):
		var other: int = main_city(p)
		if other < 0:
			continue
		var r: float = 2.5 + 0.02 * maxf(0.0, get_relation(f, p))
		if EconomyManager.cities[my_city]["specialty"] != EconomyManager.cities[other]["specialty"]:
			r += 2.5   # Coğrafi çeşitlilik: farklı kaynaklar ticareti değerli kılar.
		total += r * NavalManager.route_factor(f, p)   # deniz ticareti, abluka
	return total


# --- Savaş / barış -----------------------------------------------------------------

func declare_war(a: int, b: int, joined: bool = false) -> String:
	if a == b or not is_alive(a) or not is_alive(b):
		return "Geçersiz hedef"
	if is_at_war(a, b):
		return "Zaten savaştasınız"
	alliances.erase(_key(a, b))
	_remove_route(a, b)
	wars[_key(a, b)] = GameManager.total_months()
	add_relation(a, b, -40.0)
	if a == GameManager.PLAYER_ID or b == GameManager.PLAYER_ID or not joined:
		GameManager.notify("⚔ SAVAŞ: %s → %s" % [get_faction_name(a), get_faction_name(b)], "war")
	if not joined:
		for c: int in allies_of(b):
			if c != a and not is_allied(c, a) and not is_at_war(c, a):
				declare_war(c, a, true)
		for c: int in allies_of(a):
			if c != b and not is_allied(c, b) and not is_at_war(c, b) and get_relation(c, b) < 20.0:
				declare_war(c, b, true)
	EconomyManager.invalidate()
	return ""


func make_peace(a: int, b: int) -> Dictionary:
	if not is_at_war(a, b):
		return { "ok": false, "msg": "Zaten barıştasınız." }
	var months: int = war_months(a, b)
	if months < 3:
		return { "ok": false, "msg": "Savaş çok yeni; karşı taraf barışa yanaşmıyor." }
	if b != GameManager.PLAYER_ID:
		var pa: float = MilitaryManager.faction_power(a)
		var pb: float = MilitaryManager.faction_power(b)
		if pb > pa * 1.5 and months < 36 and MilitaryManager.get_exhaustion(b) < 60.0:
			return { "ok": false, "msg": "%s üstün durumda, barışı reddetti." % get_faction_name(b) }
	wars.erase(_key(a, b))
	add_relation(a, b, 15.0)
	EconomyManager.invalidate()
	GameManager.notify("🕊 %s ile %s arasında barış sağlandı." % [get_faction_name(a), get_faction_name(b)], "good")
	return { "ok": true, "msg": "Barış sağlandı." }


# --- İttifak / ticaret ----------------------------------------------------------

func alliance_score(a: int, b: int) -> float:
	var ia: String = get_ideology(a)
	var ib: String = get_ideology(b)
	var s: float = get_relation(a, b) + affinity(ia, ib)
	s += (GameManager.get_ideology_modifier(ia, "diplomacy") - 1.0) * 40.0
	if ia == "democracy" and ib == "democracy":
		s += 20.0
	var common: int = 0
	for e: int in enemies_of(a):
		if is_at_war(b, e):
			common += 1
	return s + common * 25.0


func propose_alliance(a: int, b: int) -> Dictionary:
	if is_at_war(a, b):
		return { "ok": false, "msg": "Savaştasınız; önce barış yapın." }
	if is_allied(a, b):
		return { "ok": false, "msg": "Zaten müttefiksiniz." }
	var score: float = alliance_score(a, b)
	if score >= ALLIANCE_THRESHOLD:
		alliances[_key(a, b)] = true
		add_relation(a, b, 10.0)
		GameManager.notify("🤝 %s ve %s ittifak kurdu." % [get_faction_name(a), get_faction_name(b)], "good")
		return { "ok": true, "msg": "İttifak kuruldu!" }
	add_relation(a, b, -3.0)
	return { "ok": false, "msg": "Reddedildi (uyum %d / gereken %d)." % [roundi(score), roundi(ALLIANCE_THRESHOLD)] }


func break_alliance(a: int, b: int) -> void:
	if alliances.erase(_key(a, b)):
		add_relation(a, b, -25.0)


func propose_trade(a: int, b: int) -> Dictionary:
	if not TechManager.has(a, "railways"):
		return { "ok": false, "msg": "Ticaret rotası için Demiryolları teknolojisi gerekli." }
	if is_at_war(a, b):
		return { "ok": false, "msg": "Savaştaki devletle ticaret yapılamaz." }
	if has_route(a, b):
		return { "ok": false, "msg": "Zaten ticaret rotası var." }
	if routes_of(a).size() >= MAX_ROUTES or routes_of(b).size() >= MAX_ROUTES:
		return { "ok": false, "msg": "Rota kapasitesi dolu (en fazla %d)." % MAX_ROUTES }
	if get_relation(a, b) < -10.0:
		return { "ok": false, "msg": "İlişkiler ticaret için çok kötü." }
	if not EconomyManager.spend(a, { "gold": ROUTE_COST }):
		return { "ok": false, "msg": "Yetersiz Altın (%d gerekli)." % int(ROUTE_COST) }
	routes.append(Vector2i(mini(a, b), maxi(a, b)))
	add_relation(a, b, 5.0)
	EconomyManager.invalidate()
	GameManager.notify("📦 %s ve %s arasında ticaret rotası kuruldu." % [get_faction_name(a), get_faction_name(b)], "good")
	return { "ok": true, "msg": "Ticaret rotası kuruldu." }


func _remove_route(a: int, b: int) -> void:
	routes.erase(Vector2i(mini(a, b), maxi(a, b)))


# --- Casusluk -------------------------------------------------------------------

func spy_op(a: int, target: int, op: String) -> Dictionary:
	if not TechManager.has(a, "espionage"):
		return { "ok": false, "msg": "İstihbarat Ağları teknolojisi gerekli." }
	if not SPY_COSTS.has(op) or not is_alive(target):
		return { "ok": false, "msg": "Geçersiz operasyon." }
	if not EconomyManager.spend(a, { "gold": float(SPY_COSTS[op]) }):
		return { "ok": false, "msg": "Yetersiz Altın (%d)." % int(SPY_COSTS[op]) }
	var chance: float = 0.45 if TechManager.has(target, "espionage") else 0.65
	if _rng.randf() > chance:
		add_relation(a, target, -25.0)
		return { "ok": false, "msg": "Casus yakalandı! İlişkiler bozuldu." }
	var city_id: int = main_city(target)
	match op:
		"steal_tech":
			var options: Array[String] = []
			for id: String in TechManager.techs:
				if TechManager.has(target, id) and not TechManager.has(a, id):
					options.append(id)
			if options.is_empty():
				return { "ok": true, "msg": "Çalınacak yeni teknoloji bulunamadı." }
			var stolen: String = options[_rng.randi() % options.size()]
			TechManager.grant_free(a, stolen)
			return { "ok": true, "msg": "Teknoloji çalındı: %s" % TechManager.techs[stolen]["name"] }
		"sabotage":
			EconomyManager.cities[city_id]["sabotage_until"] = GameManager.total_months() + 6
			EconomyManager.invalidate()
			return { "ok": true, "msg": "Fabrikalar sabote edildi (6 ay sanayi -%60)." }
		"incite":
			EconomyManager.cities[city_id]["stability"] = maxf(0.0, EconomyManager.cities[city_id]["stability"] - 20.0)
			return { "ok": true, "msg": "Halk isyana kışkırtıldı (istikrar -20)." }
	return { "ok": false, "msg": "?" }


# --- Rejim ve eleme ------------------------------------------------------------

func regime_change(f: int) -> void:
	var options: Array[String] = []
	for id: String in GameManager.ideologies:
		if id != get_ideology(f):
			options.append(id)
	var new_ideo: String = options[_rng.randi() % options.size()]
	factions[f]["ideology"] = new_ideo
	if f == GameManager.PLAYER_ID:
		GameManager.player_ideology_id = new_ideo
	GameManager.notify("🔥 İSYAN! %s'de rejim devrildi, yeni ideoloji: %s" % [
		get_faction_name(f), GameManager.get_ideology(new_ideo)["name"]], "bad" if f == GameManager.PLAYER_ID else "event")
	EconomyManager.invalidate()


func on_city_lost(old_owner: int) -> void:
	if not EconomyManager.cities_of(old_owner).is_empty():
		return
	factions[old_owner]["alive"] = false
	for o: int in factions:
		wars.erase(_key(old_owner, o))
		alliances.erase(_key(old_owner, o))
		_remove_route(old_owner, o)
	GameManager.notify("☠ %s tarih sahnesinden silindi." % get_faction_name(old_owner), "war")


func _on_month(_y: int, _m: int) -> void:
	if factions.is_empty():
		return
	for a: int in factions:
		for b: int in factions:
			if a >= b or not factions[a]["alive"] or not factions[b]["alive"]:
				continue
			var drift: float = affinity(factions[a]["ideology"], factions[b]["ideology"]) * 0.6
			var cur: float = get_relation(a, b)
			cur = move_toward(cur, drift, 0.4)
			if has_route(a, b):
				cur += 0.8
			if is_allied(a, b):
				cur += 0.5
			if is_at_war(a, b):
				cur -= 1.5
			relations[_key(a, b)] = clampf(cur, -100.0, 100.0)
