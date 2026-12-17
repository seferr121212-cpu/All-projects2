extends Node
## Devlet maliyesi: bütçe dökümü, ekonomi politikası, kredi/faiz ve kaynak piyasası.

signal changed

const POLICIES: Dictionary = {
	"mixed": { "name": "Karma Ekonomi", "desc": "Dengeli; özel bir artı veya eksi yok.", "mods": {}, "stability": 0.0 },
	"free_market": { "name": "Serbest Piyasa", "desc": "Altın +%12, piyasa makası daralır; sanayi −%3, istikrar −2.",
		"mods": { "gold": 1.12, "industry": 0.97, "spread": 0.55 }, "stability": -2.0 },
	"statist": { "name": "Devletçilik", "desc": "Sanayi +%12, birlik/gemi maliyeti −%5; altın −%8, istikrar +2.",
		"mods": { "industry": 1.12, "gold": 0.92, "unit_cost": 0.95 }, "stability": 2.0 },
	"welfare": { "name": "Sosyal Devlet", "desc": "İstikrar +6, gıda ve bilim +%5; altın −%10, işgücü −%10.",
		"mods": { "food": 1.05, "science": 1.05, "gold": 0.9, "manpower": 0.9 }, "stability": 6.0 },
	"war_economy": { "name": "Savaş Ekonomisi", "desc": "Sanayi +%20, işgücü +%20, birlik maliyeti −%15; altın −%10, gıda −%5, istikrar −4. Yalnız savaşta.",
		"mods": { "industry": 1.2, "manpower": 1.2, "unit_cost": 0.85, "gold": 0.9, "food": 0.95 }, "stability": -4.0, "war_only": true },
}
const POLICY_ORDER: Array[String] = ["mixed", "free_market", "statist", "welfare", "war_economy"]
const POLICY_COOLDOWN: int = 12
const BASE_PRICES: Dictionary = { "food": 1.0, "industry": 1.5, "science": 2.5 }
const MARKET_LOT: float = 25.0
const LOAN_RATE: float = 0.015          # aylık faiz
const LOAN_STEPS: Array[int] = [100, 250, 500]

var policy: Dictionary = {}       # f -> id
var policy_month: Dictionary = {} # f -> son değişiklik ayı
var debt: Dictionary = {}         # f -> anapara
var prices: Dictionary = {}       # kaynak -> altın fiyatı

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	GameManager.month_passed.connect(_on_month)
	reset()


func reset() -> void:
	policy.clear()
	policy_month.clear()
	debt.clear()
	prices = BASE_PRICES.duplicate()


# --- Politika ------------------------------------------------------------------------

func get_policy(f: int) -> String:
	return policy.get(f, "mixed")


func policy_mult(f: int, key: String) -> float:
	return float(POLICIES[get_policy(f)]["mods"].get(key, 1.0))


func policy_stability(f: int) -> float:
	return float(POLICIES[get_policy(f)]["stability"])


func can_set_policy(f: int, id: String) -> String:
	if not POLICIES.has(id):
		return "Geçersiz"
	if get_policy(f) == id:
		return "Zaten uygulanıyor"
	if POLICIES[id].get("war_only", false) and not DiplomacyManager.is_at_war_any(f):
		return "Yalnız savaş sırasında"
	var since: int = GameManager.total_months() - int(policy_month.get(f, -999))
	if since < POLICY_COOLDOWN:
		return "%d ay sonra değiştirilebilir" % (POLICY_COOLDOWN - since)
	return ""


func set_policy(f: int, id: String) -> String:
	var err: String = can_set_policy(f, id)
	if err != "":
		return err
	policy[f] = id
	policy_month[f] = GameManager.total_months()
	EconomyManager.invalidate()
	changed.emit()
	if f == GameManager.PLAYER_ID:
		GameManager.notify("Ekonomi politikası: %s" % POLICIES[id]["name"], "good")
	return ""


# --- Bütçe ---------------------------------------------------------------------------

func interest(f: int) -> float:
	return float(debt.get(f, 0.0)) * LOAN_RATE * maxf(0.2, 1.0 + TechManager.bonus(f, "interest_mult"))


## Aylık giderler (altın).
func expenses(f: int) -> Dictionary:
	return {
		"army": MilitaryManager.army_upkeep(f),
		"navy": NavalManager.upkeep(f),
		"air": AirManager.upkeep(f),
		"border": BorderManager.upkeep(f),
		"interest": interest(f),
		"city": CityPlanner.upkeep(f),
	}


func total_expense(f: int) -> float:
	var t: float = 0.0
	var e: Dictionary = expenses(f)
	for k: String in e:
		t += e[k]
	return t


## Gelir kalemleri (şehir oranlarından).
func income(f: int) -> Dictionary:
	var out: Dictionary = { "tax": 0.0, "production": 0.0, "trade": 0.0, "arms": 0.0 }
	for cid: int in EconomyManager.cities_of(f):
		var r: Dictionary = EconomyManager.get_city_rates(cid)
		out["tax"] += r.get("tax", 0.0)
		out["production"] += r.get("prod_gold", 0.0)
		out["trade"] += r.get("route_gold", 0.0)
		out["arms"] += r.get("arms", 0.0)
	return out


func gross_income(f: int) -> float:
	var t: float = 0.0
	var i: Dictionary = income(f)
	for k: String in i:
		t += i[k]
	return t


# --- Kredi ---------------------------------------------------------------------------

func max_debt(f: int) -> float:
	return maxf(150.0, gross_income(f) * 20.0)


func take_loan(f: int, amount: float) -> String:
	var room: float = max_debt(f) - float(debt.get(f, 0.0))
	if room < amount - 0.01:
		return "Kredi limiti aşılıyor (kalan %d)" % maxi(0, roundi(room))
	debt[f] = float(debt.get(f, 0.0)) + amount
	var mc: int = DiplomacyManager.main_city(f)
	if mc >= 0:
		EconomyManager.cities[mc]["stock"]["gold"] += amount
	EconomyManager.invalidate()
	EconomyManager.resources_changed.emit()
	changed.emit()
	return ""


func repay(f: int, amount: float) -> String:
	var d: float = float(debt.get(f, 0.0))
	if d <= 0.0:
		return "Borç yok"
	amount = minf(amount, d)
	if not EconomyManager.spend(f, { "gold": amount }):
		return "Yetersiz altın"
	debt[f] = d - amount
	EconomyManager.invalidate()
	changed.emit()
	return ""


# --- Piyasa --------------------------------------------------------------------------

func buy_price(f: int, res: String) -> float:
	return prices[res] * (1.0 + 0.15 * policy_mult(f, "spread"))


func sell_price(f: int, res: String) -> float:
	return prices[res] * (1.0 - 0.15 * policy_mult(f, "spread"))


func buy(f: int, res: String, amount: float = MARKET_LOT) -> String:
	var cost: float = buy_price(f, res) * amount
	if not EconomyManager.spend(f, { "gold": cost }):
		return "Yetersiz altın (%d gerekli)" % ceili(cost)
	var mc: int = DiplomacyManager.main_city(f)
	EconomyManager.cities[mc]["stock"][res] += amount
	prices[res] *= 1.0 + 0.03 * amount / MARKET_LOT
	EconomyManager.resources_changed.emit()
	changed.emit()
	return ""


func sell(f: int, res: String, amount: float = MARKET_LOT) -> String:
	if not EconomyManager.spend(f, { res: amount }):
		return "Yetersiz %s" % EconomyManager.RESOURCE_NAMES[res]
	var mc: int = DiplomacyManager.main_city(f)
	EconomyManager.cities[mc]["stock"]["gold"] += sell_price(f, res) * amount
	prices[res] = maxf(BASE_PRICES[res] * 0.3, prices[res] * (1.0 - 0.03 * amount / MARKET_LOT))
	EconomyManager.resources_changed.emit()
	changed.emit()
	return ""


# --- Aylık ---------------------------------------------------------------------------

func _on_month(_y: int, _m: int) -> void:
	for res: String in prices:
		var base: float = BASE_PRICES[res]
		prices[res] = prices[res] + (base - prices[res]) * 0.06
		prices[res] *= _rng.randf_range(0.985, 1.015)
	for f: int in DiplomacyManager.alive_factions():
		# Savaş ekonomisi barışta sona erer.
		if POLICIES[get_policy(f)].get("war_only", false) and not DiplomacyManager.is_at_war_any(f):
			policy[f] = "mixed"
			EconomyManager.invalidate()
			if f == GameManager.PLAYER_ID:
				GameManager.notify("Barış: savaş ekonomisi sona erdi, karma ekonomiye dönüldü.", "info")
		# İflas kontrolü
		var gold: float = EconomyManager.faction_totals(f)["gold"]
		if gold < 0.0:
			var need: float = ceilf((-gold + 40.0) / 50.0) * 50.0
			if take_loan(f, need) == "":
				if f == GameManager.PLAYER_ID:
					GameManager.notify("💸 Hazine eksiye düştü: %d altın acil kredi çekildi." % roundi(need), "bad")
			else:
				var lost: int = _desertion(f)
				for cid: int in EconomyManager.cities_of(f):
					EconomyManager.cities[cid]["stability"] = maxf(0.0, EconomyManager.cities[cid]["stability"] - 3.0)
				if f == GameManager.PLAYER_ID:
					GameManager.notify("💸 İFLAS: maaşlar ödenemiyor — %d birlik firar etti, istikrar düşüyor! Terhis et veya borcu öde." % lost, "bad")
	changed.emit()


## İflasta maaşı ödenmeyen birliklerin %5'i firar eder (şehir garnizonları ve filo).
func _desertion(f: int) -> int:
	var lost: int = 0
	for cid: int in EconomyManager.cities_of(f):
		var g: Dictionary = EconomyManager.cities[cid]["garrison"]
		for uid: String in g.keys():
			var n: int = int(g[uid])
			var d: int = mini(n, maxi(1, ceili(n * 0.05))) if n > 0 else 0
			g[uid] = n - d
			lost += d
			if g[uid] <= 0:
				g.erase(uid)
	var ships: Dictionary = NavalManager.fleet(f)["ships"]
	if not ships.is_empty() and _rng.randf() < 0.25:
		var sid: String = ships.keys()[_rng.randi() % ships.size()]
		ships[sid] = int(ships[sid]) - 1
		if ships[sid] <= 0:
			ships.erase(sid)
		lost += 1
	EconomyManager.invalidate()
	return lost


func ai_manage(f: int) -> void:
	var aggr: float = AIController.aggression(f)
	var ideo: String = DiplomacyManager.get_ideology(f)
	var want: String = "mixed"
	if DiplomacyManager.is_at_war_any(f) and aggr > 0.45:
		want = "war_economy"
	elif ideo == "socialist":
		want = "welfare"
	elif ideo == "authoritarian":
		want = "statist"
	elif ideo == "democracy" or ideo == "technocrat":
		want = "free_market"
	if get_policy(f) != want and can_set_policy(f, want) == "":
		set_policy(f, want)
	# Atıl altını bilime çevir (piyasadan bilim al).
	var g: float = EconomyManager.faction_totals(f)["gold"]
	if g > 1500.0:
		for i: int in mini(6, int((g - 1200.0) / 200.0)):
			if buy(f, "science") != "":
				break
	# Fazla borcu öde.
	var d: float = float(debt.get(f, 0.0))
	if d > 0.0 and EconomyManager.faction_totals(f)["gold"] > 250.0:
		repay(f, minf(d, 150.0))
