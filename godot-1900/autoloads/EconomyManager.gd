extends Node
## Şehir durumu: nüfus, kaynaklar, binalar, istikrar, vergi ve inşaat.
## Gıda → nüfus → işgücü (bina verimi) ve asker (manpower) zinciri burada.

signal resources_changed
signal city_changed(city_id: int)

const RESOURCES: Array[String] = ["food", "industry", "gold", "science"]
const RESOURCE_NAMES: Dictionary = {
	"food": "Gıda", "industry": "Sanayi", "gold": "Altın", "science": "Bilim",
}
const RESOURCE_ICONS: Dictionary = { "food": "🌾", "industry": "🏭", "gold": "💰", "science": "🔬" }
const SPECIALTIES: Dictionary = {
	"grain": "Tahıl Ovası", "iron": "Demir Madeni", "oil": "Petrol Yatağı", "scholars": "Bilgi Merkezi",
}
const TAX_LEVELS: Array[Dictionary] = [
	{ "name": "Düşük vergi", "mult": 0.5, "stability": 6.0 },
	{ "name": "Normal vergi", "mult": 1.0, "stability": 0.0 },
	{ "name": "Yüksek vergi", "mult": 1.6, "stability": -14.0 },
]
const WORKERS_PER_BUILDING: float = 12000.0
const WORKFORCE_SHARE: float = 0.45
const FOOD_PER_K: float = 0.008
const TAX_PER_K: float = 0.012
const MANPOWER_PER_K: float = 0.01
const MANPOWER_CAP_PER_K: float = 0.3
const BASE_POP_CAP: float = 400000.0
const POP_CAP_PER_FARM: float = 120000.0
const MAX_POP_CAP: float = 3000000.0
const MAX_QUEUE: int = 2
const CACHE_INTERVAL: float = 0.25
const EMIT_INTERVAL: float = 0.2

## city_id -> durum sözlüğü
var cities: Dictionary = {}
var tax_levels: Dictionary = {}

var _rates: Dictionary = {}
var _cache_timer: float = 0.0
var _emit_timer: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	GameManager.month_passed.connect(_on_month)


func setup_world(datas: Array) -> void:
	cities.clear()
	_rates.clear()
	tax_levels.clear()
	for d: Dictionary in datas:
		var id: int = d["id"]
		cities[id] = {
			"id": id, "name": d["name"], "owner": id, "pos": d["pos"],
			"base": d["production"], "specialty": d["specialty"],
			"pop": float(d["population"]),
			"stock": { "food": 40.0, "industry": 100.0, "gold": 100.0, "science": 0.0 },
			"manpower": 20.0, "buildings": {}, "queue": [], "stability": 65.0,
			"garrison": { "infantry": 3 }, "train_queue": [],
			"sabotage_until": -1, "starving": false, "strike": false,
		}
		tax_levels[id] = 1
	invalidate()


func reset() -> void:
	cities.clear()
	_rates.clear()
	tax_levels.clear()


func invalidate() -> void:
	_cache_timer = 0.0


# --- Sorgular -------------------------------------------------------------------

func cities_of(faction: int) -> Array[int]:
	var out: Array[int] = []
	for id: int in cities:
		if cities[id]["owner"] == faction:
			out.append(id)
	return out


func building_count(c: Dictionary) -> int:
	var n: int = 0
	for b: String in c["buildings"]:
		n += c["buildings"][b]
	return n


func slots(c: Dictionary) -> int:
	return mini(3 + int(c["pop"] / 150000.0), 14)


func manpower_cap(c: Dictionary) -> float:
	return c["pop"] / 1000.0 * MANPOWER_CAP_PER_K * MilitaryManager.mob(c["owner"], "cap")


func pop_cap(c: Dictionary) -> float:
	if CityPlanner.has_plan(int(c["id"])):   # planlı şehir: konut kapasitesi belirler
		return minf(CityPlanner.housing(int(c["id"])), MAX_POP_CAP * 1.5)
	var farms: int = c["buildings"].get("farm", 0)
	return minf(BASE_POP_CAP + farms * POP_CAP_PER_FARM, MAX_POP_CAP)


func faction_totals(faction: int) -> Dictionary:
	var totals: Dictionary = {}
	for res: String in RESOURCES:
		totals[res] = 0.0
	for id: int in cities:
		if cities[id]["owner"] == faction:
			for res: String in RESOURCES:
				totals[res] += cities[id]["stock"][res]
	return totals


func faction_rates(faction: int) -> Dictionary:
	var totals: Dictionary = {}
	for res: String in RESOURCES:
		totals[res] = 0.0
	for id: int in cities:
		if cities[id]["owner"] == faction:
			var r: Dictionary = get_city_rates(id)
			for res: String in RESOURCES:
				totals[res] += r[res]
	return totals


func get_player_totals() -> Dictionary:
	return faction_totals(GameManager.PLAYER_ID)


func get_player_rates() -> Dictionary:
	return faction_rates(GameManager.PLAYER_ID)


func can_afford(faction: int, cost: Dictionary) -> bool:
	var totals: Dictionary = faction_totals(faction)
	for res: String in cost:
		if totals.get(res, 0.0) < float(cost[res]) - 0.001:
			return false
	return true


func spend(faction: int, cost: Dictionary) -> bool:
	if not can_afford(faction, cost):
		return false
	for res: String in cost:
		var remaining: float = float(cost[res])
		for id: int in cities:
			if remaining <= 0.0:
				break
			if cities[id]["owner"] != faction:
				continue
			var have: float = cities[id]["stock"][res]
			var take: float = minf(have, remaining)
			cities[id]["stock"][res] = have - take
			remaining -= take
	resources_changed.emit()
	return true


func get_city_rates(id: int) -> Dictionary:
	if not _rates.has(id):
		if not cities.has(id):
			return { "food": 0.0, "industry": 0.0, "gold": 0.0, "science": 0.0, "manpower": 0.0 }
		_rates[id] = _compute_rates(id)
	return _rates[id]


func _compute_rates(id: int) -> Dictionary:
	var c: Dictionary = cities[id]
	var f: int = c["owner"]
	var ideo: String = DiplomacyManager.get_ideology(f)
	var ai_mult: float = 1.0 if f == GameManager.PLAYER_ID else GameManager.get_ai_bonus()
	var pop_k: float = c["pop"] / 1000.0
	var n_b: int = building_count(c)
	var eff: float = 1.0
	if n_b > 0:
		eff = clampf(c["pop"] * WORKFORCE_SHARE / (n_b * WORKERS_PER_BUILDING), 0.4, 1.0)
	var unrest: float = 0.5 if c["stability"] < 25.0 else 1.0

	var bsum: Dictionary = { "food": 0.0, "industry": 0.0, "gold": 0.0, "science": 0.0, "manpower": 0.0 }
	for b: String in c["buildings"]:
		var effects: Dictionary = GameManager.buildings[b]["effects"]
		for k: String in effects:
			bsum[k] += float(effects[k]) * c["buildings"][b]
	var base: Dictionary = c["base"]
	var gm: Node = GameManager
	var plan: Dictionary = CityPlanner.outputs(id)
	if not plan.is_empty():
		bsum["gold"] += float(plan["gold"]) / eff
		bsum["industry"] += float(plan["industry"]) / eff

	var food_prod: float = (base["food"] + bsum["food"] * eff) \
		* gm.get_ideology_modifier(ideo, "agriculture") * (1.0 + TechManager.bonus(f, "food_mult")) * ai_mult * unrest \
		* FinanceManager.policy_mult(f, "food") * MilitaryManager.mob(f, "food") * NavalManager.blockade_mult(id, "food")
	var consumption: float = pop_k * FOOD_PER_K

	var industry: float = (base["industry"] + bsum["industry"] * eff) \
		* gm.get_ideology_modifier(ideo, "industry") * (1.0 + TechManager.bonus(f, "industry_mult")) \
		* EventManager.mult("industry_mult", f) * ai_mult * unrest \
		* FinanceManager.policy_mult(f, "industry") * MilitaryManager.mob(f, "industry")
	if c["sabotage_until"] > gm.total_months():
		industry *= 0.4

	var trade_gold: float = (base["gold"] + bsum["gold"] * eff) \
		* gm.get_ideology_modifier(ideo, "trade") * gm.get_ideology_modifier(ideo, "trade_income") \
		* (1.0 + TechManager.bonus(f, "gold_mult")) * ai_mult
	if c["specialty"] == "oil":
		trade_gold *= EventManager.mult("oil_gold_mult", f)
	trade_gold *= FinanceManager.policy_mult(f, "gold") * MilitaryManager.mob(f, "gold") * NavalManager.blockade_mult(id, "gold")
	var route_gold: float = 0.0
	var is_main: bool = id == DiplomacyManager.main_city(f)
	if is_main:
		route_gold = DiplomacyManager.route_income(f)
	var tm: float = EventManager.mult("trade_mult", f) * unrest
	trade_gold *= tm
	route_gold *= tm
	var factories: int = int(c["buildings"].get("factory", 0)) + int(c["buildings"].get("mega_factory", 0))
	var arms: float = factories * EventManager.add("arms_gold_per_factory", f)
	var tax: float = pop_k * TAX_PER_K * float(TAX_LEVELS[tax_levels.get(f, 1)]["mult"]) * unrest

	var science: float = (base["science"] + bsum["science"] * eff) \
		* gm.get_ideology_modifier(ideo, "science") * (1.0 + TechManager.bonus(f, "science_mult")) * ai_mult * unrest \
		* FinanceManager.policy_mult(f, "science")

	var manpower: float = pop_k * MANPOWER_PER_K + bsum["manpower"] * eff
	if ideo == "authoritarian":
		manpower *= 1.5
	manpower *= FinanceManager.policy_mult(f, "manpower") * MilitaryManager.mob(f, "manpower") \
		* (1.0 + TechManager.bonus(f, "manpower_mult"))
	var expense: float = FinanceManager.total_expense(f) if is_main else 0.0

	return {
		"food": food_prod - consumption, "food_gross": food_prod, "consumption": consumption,
		"industry": industry, "gold": trade_gold + route_gold + tax + arms - expense, "tax": tax,
		"prod_gold": trade_gold, "route_gold": route_gold, "arms": arms, "expense": expense,
		"science": science, "manpower": manpower, "efficiency": eff,
	}


# --- İnşaat ----------------------------------------------------------------------

func build_months(f: int, bid: String) -> int:
	var mod: float = GameManager.get_ideology_modifier(DiplomacyManager.get_ideology(f), "construction")
	return maxi(1, ceili(float(GameManager.buildings[bid]["months"]) / mod))


## Boş string = inşa edilebilir; aksi halde sebep.
func can_build(city_id: int, bid: String) -> String:
	var c: Dictionary = cities.get(city_id, {})
	if c.is_empty() or not GameManager.buildings.has(bid):
		return "Geçersiz şehir"
	var f: int = c["owner"]
	if not TechManager.is_building_unlocked(f, bid):
		return "Teknoloji gerekli"
	if GameManager.buildings[bid].get("requires_coast", false) and not NavalManager.is_coastal(city_id):
		return "Yalnız kıyı şehri"
	var planned: bool = CityPlanner.has_plan(city_id)
	if GameManager.buildings[bid].get("civic", false) and not planned:
		return "Yalnız şehir planında"
	if planned and bool(CityPlanner.pdef(bid).get("unique", false)) and CityPlanner.has_building(city_id, bid):
		return "Şehirde zaten var"
	if not planned and building_count(c) + c["queue"].size() >= slots(c):
		return "Boş alan yok"
	if c["queue"].size() >= (MAX_QUEUE + 2 if planned else MAX_QUEUE):
		return "İnşaat kuyruğu dolu"
	if not can_afford(f, GameManager.buildings[bid]["cost"]):
		return "Yetersiz kaynak"
	return ""


func start_build(city_id: int, bid: String, spot: Vector2i = Vector2i(-1, -1)) -> String:
	var err: String = can_build(city_id, bid)
	if err != "":
		return err
	var c: Dictionary = cities[city_id]
	var item: Dictionary = { "building": bid, "remaining": build_months(c["owner"], bid) }
	if CityPlanner.has_plan(city_id):
		var oid: int = CityPlanner.reserve(city_id, bid, spot)
		if oid < 0:
			return "Şehir planında yola bitişik uygun yer yok" if spot.x < 0 else "Buraya kurulamaz"
		item["plan_obj"] = oid
	spend(c["owner"], GameManager.buildings[bid]["cost"])
	c["queue"].append(item)
	city_changed.emit(city_id)
	invalidate()
	return ""


func set_tax_level(faction: int, level: int) -> void:
	tax_levels[faction] = clampi(level, 0, TAX_LEVELS.size() - 1)
	invalidate()


# --- Zaman -----------------------------------------------------------------------

func _process(delta: float) -> void:
	if cities.is_empty():
		return
	var dt: float = GameManager.game_delta(delta)
	if dt <= 0.0:
		return
	_cache_timer -= delta
	if _cache_timer <= 0.0:
		_rates.clear()
		_cache_timer = CACHE_INTERVAL
	for id: int in cities:
		var c: Dictionary = cities[id]
		var r: Dictionary = get_city_rates(id)
		var stock: Dictionary = c["stock"]
		stock["food"] = maxf(0.0, stock["food"] + r["food"] * dt)
		stock["industry"] += r["industry"] * dt
		stock["gold"] += r["gold"] * dt
		stock["science"] += r["science"] * dt
		c["starving"] = stock["food"] <= 0.0 and r["food"] < 0.0
		c["manpower"] = minf(maxf(manpower_cap(c), c["manpower"]), c["manpower"] + r["manpower"] * dt)
	_emit_timer += delta
	if _emit_timer >= EMIT_INTERVAL:
		_emit_timer = 0.0
		resources_changed.emit()


func _on_month(_year: int, _month: int) -> void:
	for id: int in cities:
		_month_city(id)
	invalidate()


func _month_city(id: int) -> void:
	var c: Dictionary = cities[id]
	var f: int = c["owner"]

	# İnşaat
	if not c["queue"].is_empty():
		var item: Dictionary = c["queue"][0]
		item["remaining"] -= 1
		if item["remaining"] <= 0:
			c["queue"].pop_front()
			var bid: String = item["building"]
			c["buildings"][bid] = c["buildings"].get(bid, 0) + 1
			if CityPlanner.has_plan(id):
				var oid: int = int(item.get("plan_obj", -1))
				if oid < 0:
					oid = CityPlanner.reserve(id, bid)
				if oid >= 0:
					CityPlanner.complete(id, oid)
			if f == GameManager.PLAYER_ID:
				GameManager.notify("%s: %s tamamlandı." % [c["name"], GameManager.buildings[bid]["name"]], "good")
		city_changed.emit(id)

	# Nüfus: gıda fazlası büyütür, açlık eritir.
	var rates: Dictionary = get_city_rates(id)
	if c["starving"]:
		c["pop"] *= 0.996
	elif rates["food"] > 0.0 and c["pop"] < pop_cap(c):
		c["pop"] = minf(pop_cap(c), c["pop"] * (1.0 + 0.002 * (0.5 + c["stability"] / 100.0)))

	# İstikrar
	var ideo: String = DiplomacyManager.get_ideology(f)
	var target: float = 65.0 + float(TAX_LEVELS[tax_levels.get(f, 1)]["stability"])
	if ideo == "socialist":
		target += 5.0
	if DiplomacyManager.is_at_war_any(f):
		target -= 8.0 / maxf(0.1, GameManager.get_ideology_modifier(ideo, "war_stability"))
	if c["starving"]:
		target -= 12.0
	target += EventManager.add("stability_add", f)
	target += FinanceManager.policy_stability(f) + MilitaryManager.mob(f, "stability")
	target -= MilitaryManager.get_exhaustion(f) * 0.12
	target += float(CityPlanner.outputs(id).get("stability", 0.0))
	c["stability"] = move_toward(c["stability"], clampf(target, 0.0, 100.0), 2.0)

	var is_player: bool = f == GameManager.PLAYER_ID
	if c["stability"] < 25.0 and not c["strike"]:
		c["strike"] = true
		if is_player:
			GameManager.notify("%s: fabrikalarda GREV! Üretim yarıya düştü." % c["name"], "bad")
	elif c["stability"] >= 30.0:
		c["strike"] = false
	if c["stability"] < 10.0:
		DiplomacyManager.regime_change(f)
		for cid: int in cities_of(f):
			cities[cid]["stability"] = 45.0
			cities[cid]["strike"] = false
		city_changed.emit(id)
