extends Node
## Asker eğitimi (Kışla + manpower), garnizonlar, haritada hareket eden ordular ve savaş çözümü.

signal army_spawned(army_id: int)
signal army_removed(army_id: int)
signal city_captured(city_id: int, new_owner: int, old_owner: int)

const BASE_SPEED: float = 230.0          # piksel / ay (hız çarpanı 1.0 birim için)
const FORT_BASE: float = 15.0
const FORT_PER_BARRACKS: float = 8.0
const DEFENDER_BONUS: float = 1.25
const MAX_TRAIN_QUEUE: int = 3

var armies: Dictionary = {}   # id -> { id, owner, units, pos, from, to, speed }
var _next_id: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	GameManager.month_passed.connect(_on_month)


func reset() -> void:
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
	return p * (1.0 + TechManager.bonus(f, "attack_mult"))


func power_defense(units: Dictionary, f: int) -> float:
	var p: float = 0.0
	for u: String in units:
		p += units[u] * float(GameManager.units[u]["defense"])
	return p * (1.0 + TechManager.bonus(f, "defense_mult"))


func city_defense(city_id: int) -> float:
	var c: Dictionary = EconomyManager.cities[city_id]
	var fort: float = FORT_BASE + FORT_PER_BARRACKS * int(c["buildings"].get("barracks", 0))
	var d: float = (power_defense(c["garrison"], c["owner"]) + fort) * DEFENDER_BONUS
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
	var parts: PackedStringArray = []
	for u: String in units:
		parts.append("%d %s" % [units[u], GameManager.units[u]["name"]])
	return ", ".join(parts) if not parts.is_empty() else "boş"


# --- Eğitim ----------------------------------------------------------------------

func unit_cost(f: int, uid: String) -> Dictionary:
	var base: Dictionary = GameManager.units[uid]["cost"]
	var mod: float = GameManager.get_ideology_modifier(DiplomacyManager.get_ideology(f), "unit_cost")
	return { "industry": float(base["industry"]) * mod, "gold": float(base["gold"]) * mod }


func train_months(f: int, uid: String) -> int:
	var mod: float = GameManager.get_ideology_modifier(DiplomacyManager.get_ideology(f), "military_production")
	return maxi(1, ceili(float(GameManager.units[uid]["months"]) / mod))


## Boş string = sıraya alındı; aksi halde sebep.
func can_train(city_id: int, uid: String) -> String:
	var c: Dictionary = EconomyManager.cities.get(city_id, {})
	if c.is_empty() or not GameManager.units.has(uid):
		return "Geçersiz"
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
	for id: int in EconomyManager.cities:
		var c: Dictionary = EconomyManager.cities[id]
		if c["train_queue"].is_empty():
			continue
		var item: Dictionary = c["train_queue"][0]
		item["remaining"] -= 1
		if item["remaining"] <= 0:
			c["train_queue"].pop_front()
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
		"speed": BASE_SPEED * speed_factor,
	}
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
		var target_pos: Vector2 = EconomyManager.cities[a["to"]]["pos"]
		# İl değişimi: sınır geçişi → erken uyarı, mayın, sınır muharebesi.
		var pid: int = BorderManager.province_at(a["pos"])
		if pid != int(a.get("prov", -2)):
			a["prov"] = pid
			BorderManager.on_army_enter(a, pid)
			if not armies.has(id):
				continue
			target_pos = EconomyManager.cities[a["to"]]["pos"]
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
	var defense: float = city_defense(t["id"]) * _rng.randf_range(0.9, 1.1)
	var involves_player: bool = att_f == GameManager.PLAYER_ID or def_f == GameManager.PLAYER_ID
	if att > defense:
		var survivors: Dictionary = _scale(a["units"], clampf(1.0 - defense / att, 0.25, 1.0))
		t["owner"] = att_f
		t["garrison"] = survivors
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
		t["garrison"] = _scale(t["garrison"], 1.0 - loss)
		_remove_army(a["id"])
		EconomyManager.city_changed.emit(t["id"])
		if involves_player:
			GameManager.notify("🛡 %s saldırısı %s önünde püskürtüldü." % [DiplomacyManager.get_faction_name(att_f), t["name"]],
				"good" if def_f == GameManager.PLAYER_ID else "bad")
