extends Node
## Şehir planlama (yalnız oyuncu şehirleri): 48×48 ızgarada yollar, konut/ticaret/sanayi bölgeleri,
## hizmet ve üretim binaları. Bölgelerde talebe göre binalar kendiliğinden yükselir ve seviye atlar.
## Elektrik / su dengesi, hizmet kapsaması, kirlilik ve arazi değeri hesaplanır; sonuçlar dünya
## ekonomisine bağlanır: konut → nüfus tavanı, ticaret → altın, sanayi → sanayi, mutluluk → istikrar.

signal plan_changed(city_id: int)

const N: int = 48
const ZONES: Dictionary = {
	"r": { "name": "Konut", "color": Color("4ade80") },
	"c": { "name": "Ticaret", "color": Color("60a5fa") },
	"i": { "name": "Sanayi", "color": Color("facc15") },
}
## Bölge binaları: seviye başına konut kapasitesi / iş / elektrik / su / üretim.
const HOUSING: Array[float] = [0.0, 4000.0, 12000.0, 30000.0]
const JOBS: Dictionary = { "c": [0, 1500, 4000, 10000], "i": [0, 3000, 7000, 14000] }
const POWER_USE: Array[float] = [0.0, 1.0, 3.0, 6.0]
const WATER_USE: Array[float] = [0.0, 0.5, 1.5, 3.0]
const COM_GOLD: Array[float] = [0.0, 0.35, 0.9, 2.0]
const IND_OUT: Array[float] = [0.0, 0.6, 1.4, 2.6]
const IND_POLLUTION: Array[float] = [0.0, 0.15, 0.25, 0.3]
const ROAD_COST: float = 2.0                 # altın / kare
const ROAD_UPKEEP: float = 0.004             # altın / kare / ay
const SERVICES: Array[String] = ["police", "fire", "health", "education"]
const SERVICE_NAMES: Dictionary = { "police": "Güvenlik", "fire": "İtfaiye", "health": "Sağlık", "education": "Eğitim", "park": "Park" }

## plans[city_id] = { roads, zones, water, objs, occ, next, stats }
var plans: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	GameManager.month_passed.connect(_on_month)
	MilitaryManager.city_captured.connect(_on_captured)


func reset() -> void:
	plans.clear()


func has_plan(city_id: int) -> bool:
	return plans.has(city_id) and EconomyManager.cities.has(city_id) \
			and EconomyManager.cities[city_id]["owner"] == GameManager.PLAYER_ID


func plan_of(city_id: int) -> Dictionary:
	return plans.get(city_id, {})


static func in_grid(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < N and t.y < N


static func footprint(pos: Vector2i, size: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dx: int in size:
		for dy: int in size:
			out.append(pos + Vector2i(dx, dy))
	return out


static func pdef(bid: String) -> Dictionary:
	return GameManager.buildings.get(bid, {}).get("plan", {})


# --- Kurulum --------------------------------------------------------------------------

## Oyuncu şehirleri için başlangıç planı: mevcut nüfus ve binalardan bir kasaba kurar.
func setup_player_cities() -> void:
	for cid: int in EconomyManager.cities_of(GameManager.PLAYER_ID):
		if not plans.has(cid):
			generate(cid)


func _on_captured(city_id: int, new_owner: int, _old_owner: int) -> void:
	if new_owner == GameManager.PLAYER_ID:
		generate(city_id)
	else:
		plans.erase(city_id)
		EconomyManager.invalidate()


func _new_plan() -> Dictionary:
	return { "roads": {}, "zones": {}, "water": {}, "objs": {}, "occ": {}, "next": 1, "stats": {}, "abandon": {} }


func generate(city_id: int) -> void:
	var c: Dictionary = EconomyManager.cities[city_id]
	var p: Dictionary = _new_plan()
	plans[city_id] = p
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(city_id * 7919 + int(c["pop"]))
	# Kıyı: doğu kenarında deniz.
	if NavalManager.is_coastal(city_id):
		for y: int in N:
			var edge: int = N - 6 + int(round(sin(y * 0.35) * 1.5))
			for x: int in range(edge, N):
				p["water"][Vector2i(x, y)] = true
	var ctr: int = N / 2 - 2
	# Izgara yollar: merkezden dışa, nüfusa göre yarıçap.
	var radius: int = clampi(7 + int(c["pop"] / 60000.0), 9, 20)
	var lines: Array[int] = []
	var k: int = ctr - (radius / 6) * 6
	while k <= ctr + radius:
		if k >= ctr - radius:
			lines.append(k)
		k += 6
	for a: int in lines:
		for b: int in range(ctr - radius, ctr + radius + 1):
			_set_road(p, Vector2i(a, b))
			_set_road(p, Vector2i(b, a))
	# Belediye binası merkezde
	_place(p, "townhall", Vector2i(ctr + 2, ctr + 2), 2, true, "b")
	# Mevcut binalar
	for bid: String in c["buildings"]:
		for i: int in int(c["buildings"][bid]):
			var spot: Vector2i = find_spot(city_id, bid)
			if spot.x >= 0:
				_place(p, bid, spot, int(pdef(bid).get("size", 2)), true, "b")
	# İlk altyapı
	for bid: String in ["coal_plant", "water_tower", "water_tower", "police", "fire_station", "school", "park", "park"]:
		var spot: Vector2i = find_spot(city_id, bid)
		if spot.x >= 0:
			_place(p, bid, spot, int(pdef(bid).get("size", 1)), true, "b")
	# Bölgeler: merkeze yakın konut + ticaret, bir yanda sanayi.
	var housing_need: float = c["pop"] * 1.35
	var n_com: int = 2 + int(c["pop"] / 90000.0)
	var n_ind: int = 2 + int(c["pop"] / 90000.0)
	var tiles: Array[Vector2i] = []
	for x: int in range(ctr - radius, ctr + radius + 1):
		for y: int in range(ctr - radius, ctr + radius + 1):
			var t: Vector2i = Vector2i(x, y)
			if in_grid(t) and _free(p, t) and _near_road(p, t):
				tiles.append(t)
	var center: Vector2 = Vector2(ctr + 2, ctr + 2)
	tiles.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a).distance_squared_to(center) < Vector2(b).distance_squared_to(center))
	var housing: float = 0.0
	var ind_side: Vector2i = Vector2i(ctr - radius, ctr - radius)
	for t: Vector2i in tiles:
		var kind: String = ""
		if n_com > 0 and Vector2(t).distance_to(center) < 6.0 and rng.randf() < 0.35:
			kind = "c"
			n_com -= 1
		elif n_ind > 0 and Vector2(t).distance_to(Vector2(ind_side)) < radius * 0.8:
			kind = "i"
			n_ind -= 1
		elif housing < housing_need:
			kind = "r"
		if kind == "":
			if Vector2(t).distance_to(Vector2(ind_side)) < radius * 0.9:
				p["zones"][t] = "i"
			else:
				p["zones"][t] = "r" if rng.randf() < 0.6 else "c"
			continue
		p["zones"][t] = kind
		_place(p, kind, t, 1, true, "z", 1)
		if kind == "r":
			housing += HOUSING[1]
	# Başlangıçta elektrik ve su açığı olmasın.
	recompute(city_id)
	for i: int in 6:
		var st: Dictionary = p["stats"]
		var bid: String = ""
		if st["power_sup"] < st["power_use"] * 1.15:
			bid = "coal_plant"
		elif st["water_sup"] < st["water_use"] * 1.15:
			bid = "water_tower"
		if bid == "":
			break
		var spot: Vector2i = find_spot(city_id, bid)
		if spot.x < 0:
			break
		_place(p, bid, spot, int(pdef(bid).get("size", 1)), true, "b")
		recompute(city_id)


func _set_road(p: Dictionary, t: Vector2i) -> void:
	if in_grid(t) and not p["water"].has(t) and not p["occ"].has(t):
		p["roads"][t] = true
		p["zones"].erase(t)


func _free(p: Dictionary, t: Vector2i) -> bool:
	return in_grid(t) and not p["roads"].has(t) and not p["occ"].has(t) and not p["water"].has(t)


func _near_road(p: Dictionary, t: Vector2i) -> bool:
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if p["roads"].has(t + d):
			return true
	return false


func _footprint_ok(p: Dictionary, pos: Vector2i, size: int, coast: bool) -> String:
	var road: bool = false
	var water_adj: bool = false
	for t: Vector2i in footprint(pos, size):
		if not in_grid(t):
			return "Harita dışı"
		if p["water"].has(t):
			return "Su üzerine kurulamaz"
		if p["roads"].has(t) or p["occ"].has(t):
			return "Alan dolu"
		if _near_road(p, t):
			road = true
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(2, 0), Vector2i(0, 2)]:
			if p["water"].has(t + d):
				water_adj = true
	if not road:
		return "Yola bitişik olmalı"
	if coast and not water_adj:
		return "Kıyıya bitişik olmalı"
	return ""


## Bir binanın sığabileceği, yola bitişik en uygun kare (yoksa (-1,-1)).
func find_spot(city_id: int, bid: String) -> Vector2i:
	var p: Dictionary = plans.get(city_id, {})
	if p.is_empty():
		return Vector2i(-1, -1)
	var d: Dictionary = pdef(bid)
	var size: int = int(d.get("size", 2))
	var coast: bool = bool(d.get("coast", false))
	var ctr: Vector2 = Vector2(N / 2, N / 2)
	var dirty: bool = float(d.get("pollution", 0.0)) > 0.0 or bid == "farm"
	var best: Vector2i = Vector2i(-1, -1)
	var best_score: float = INF
	for x: int in N - size + 1:
		for y: int in N - size + 1:
			var pos: Vector2i = Vector2i(x, y)
			if _footprint_ok(p, pos, size, coast) != "":
				continue
			var dist: float = (Vector2(pos) + Vector2(size, size) * 0.5).distance_to(ctr)
			var score: float = (40.0 - dist) if dirty else dist   # kirleten ve tarlalar dışarı
			for t: Vector2i in footprint(pos, size):
				if p["zones"].has(t):
					score += 3.0
			if score < best_score:
				best_score = score
				best = pos
	return best


func _place(p: Dictionary, id: String, pos: Vector2i, size: int, done: bool, kind: String, level: int = 0) -> int:
	var oid: int = int(p["next"])
	p["next"] = oid + 1
	p["objs"][oid] = { "kind": kind, "id": id, "pos": pos, "size": size, "done": done, "level": level,
		"var": _rng.randi() % 3, "lv": 0.5 }
	for t: Vector2i in footprint(pos, size):
		p["occ"][t] = oid
	return oid


func _remove_obj(p: Dictionary, oid: int) -> void:
	var o: Dictionary = p["objs"].get(oid, {})
	if o.is_empty():
		return
	for t: Vector2i in footprint(o["pos"], int(o["size"])):
		p["occ"].erase(t)
	p["objs"].erase(oid)


# --- Oyuncu araçları -------------------------------------------------------------------

func road_path(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var x: int = a.x
	var y: int = a.y
	out.append(Vector2i(x, y))
	while x != b.x:
		x += signi(b.x - x)
		out.append(Vector2i(x, y))
	while y != b.y:
		y += signi(b.y - y)
		out.append(Vector2i(x, y))
	return out


func road_cost(city_id: int, tiles: Array[Vector2i]) -> int:
	var p: Dictionary = plans[city_id]
	var n: int = 0
	for t: Vector2i in tiles:
		if _free(p, t) or (in_grid(t) and p["zones"].has(t) and not p["occ"].has(t) and not p["roads"].has(t)):
			n += 1
	return n


func build_roads(city_id: int, tiles: Array[Vector2i]) -> String:
	var p: Dictionary = plans[city_id]
	var todo: Array[Vector2i] = []
	for t: Vector2i in tiles:
		if in_grid(t) and not p["roads"].has(t) and not p["occ"].has(t) and not p["water"].has(t):
			todo.append(t)
	if todo.is_empty():
		return "Yol yapılacak boş kare yok"
	if not EconomyManager.spend(GameManager.PLAYER_ID, { "gold": ROAD_COST * todo.size() }):
		return "Yetersiz altın (%d gerekli)" % roundi(ROAD_COST * todo.size())
	for t: Vector2i in todo:
		_set_road(p, t)
	_changed(city_id)
	return ""


func rect_tiles(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x: int in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
		for y: int in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
			if in_grid(Vector2i(x, y)):
				out.append(Vector2i(x, y))
	return out


## Bölgeleme: yalnız boş ve yola 3 kareden yakın karelere. kind "" = bölgeyi kaldır.
func zone(city_id: int, tiles: Array[Vector2i], kind: String) -> int:
	var p: Dictionary = plans[city_id]
	var n: int = 0
	for t: Vector2i in tiles:
		if p["roads"].has(t) or p["water"].has(t):
			continue
		var oid: int = int(p["occ"].get(t, 0))
		if oid != 0:
			var o: Dictionary = p["objs"][oid]
			if o["kind"] != "z" or (kind != "" and o["id"] == kind):
				continue
			_remove_obj(p, oid)   # farklı bölgeye çevrilen bina yıkılır
		if kind == "":
			if p["zones"].erase(t):
				n += 1
		elif _road_within(p, t, 3):
			p["zones"][t] = kind
			n += 1
	if n > 0:
		_changed(city_id)
	return n


func _road_within(p: Dictionary, t: Vector2i, r: int) -> bool:
	for dx: int in range(-r, r + 1):
		for dy: int in range(-r, r + 1):
			if absi(dx) + absi(dy) <= r and p["roads"].has(t + Vector2i(dx, dy)):
				return true
	return false


func can_place(city_id: int, bid: String, pos: Vector2i) -> String:
	if not has_plan(city_id):
		return "Plan yok"
	var d: Dictionary = pdef(bid)
	if d.is_empty():
		return "Bu bina planlanamaz"
	var err: String = EconomyManager.can_build(city_id, bid)
	if err != "":
		return err
	return _footprint_ok(plans[city_id], pos, int(d.get("size", 2)), bool(d.get("coast", false)))


## Ekonomi tarafı inşaatı başlatırken çağırır: yer ayırır, nesne kimliğini döndürür (-1: yer yok).
func reserve(city_id: int, bid: String, pos: Vector2i = Vector2i(-1, -1)) -> int:
	var p: Dictionary = plans[city_id]
	var d: Dictionary = pdef(bid)
	var size: int = int(d.get("size", 2))
	if pos.x < 0:
		pos = find_spot(city_id, bid)
		if pos.x < 0:
			return -1
	elif _footprint_ok(p, pos, size, bool(d.get("coast", false))) != "":
		return -1
	for t: Vector2i in footprint(pos, size):
		p["zones"].erase(t)
	var oid: int = _place(p, bid, pos, size, false, "b")
	_changed(city_id)
	return oid


func complete(city_id: int, oid: int) -> void:
	var p: Dictionary = plans.get(city_id, {})
	if p.has("objs") and p["objs"].has(oid):
		p["objs"][oid]["done"] = true
		_changed(city_id)


## Buldozer: yollar, bölge binaları ve binalar (ana binalar ekonomiden de düşer).
func bulldoze(city_id: int, tiles: Array[Vector2i]) -> int:
	var p: Dictionary = plans[city_id]
	var c: Dictionary = EconomyManager.cities[city_id]
	var n: int = 0
	for t: Vector2i in tiles:
		if p["roads"].erase(t):
			n += 1
		var oid: int = int(p["occ"].get(t, 0))
		if oid == 0:
			continue
		var o: Dictionary = p["objs"][oid]
		if o["id"] == "townhall":
			continue
		if o["kind"] == "b":
			if o["done"]:
				c["buildings"][o["id"]] = int(c["buildings"].get(o["id"], 0)) - 1
				if c["buildings"][o["id"]] <= 0:
					c["buildings"].erase(o["id"])
			else:
				for i: int in c["queue"].size():
					if int(c["queue"][i].get("plan_obj", -1)) == oid:
						c["queue"].remove_at(i)
						break
		_remove_obj(p, oid)
		n += 1
	if n > 0:
		EconomyManager.city_changed.emit(city_id)
		_changed(city_id)
	return n


func _changed(city_id: int) -> void:
	recompute(city_id)
	EconomyManager.invalidate()
	plan_changed.emit(city_id)


# --- Simülasyon --------------------------------------------------------------------------

## İstatistikleri ve her bölge binasının arazi değerini yeniden hesaplar.
func recompute(city_id: int) -> void:
	var p: Dictionary = plans.get(city_id, {})
	if p.is_empty() or not EconomyManager.cities.has(city_id):
		return
	var c: Dictionary = EconomyManager.cities[city_id]
	var s: Dictionary = {
		"housing": 0.0, "jobs_c": 0.0, "jobs_i": 0.0, "jobs_b": 0.0, "power_sup": 0.0, "power_use": 0.0,
		"water_sup": 0.0, "water_use": 0.0, "gold": 0.0, "industry": 0.0, "upkeep": 0.0,
		"n_r": 0, "n_c": 0, "n_i": 0, "lv": 0.0, "coverage": {}, "pollution": 0.0, "happiness": 0.0,
	}
	var providers: Array = []   # [center, radius, service]
	var polluters: Array = []   # [center, radius, amount]
	for oid: int in p["objs"]:
		var o: Dictionary = p["objs"][oid]
		var ctr: Vector2 = Vector2(o["pos"]) + Vector2(o["size"], o["size"]) * 0.5
		if o["kind"] == "z":
			var lvl: int = int(o["level"])
			s["power_use"] += POWER_USE[lvl]
			s["water_use"] += WATER_USE[lvl]
			match String(o["id"]):
				"r":
					s["housing"] += HOUSING[lvl]
					s["n_r"] += 1
				"c":
					s["jobs_c"] += JOBS["c"][lvl]
					s["n_c"] += 1
				"i":
					s["jobs_i"] += JOBS["i"][lvl]
					s["n_i"] += 1
					polluters.append([ctr, 4.0, IND_POLLUTION[lvl]])
			continue
		if not o["done"]:
			continue
		var d: Dictionary = pdef(String(o["id"]))
		var pw: float = float(d.get("power", 0.0))
		if pw > 0.0:
			s["power_sup"] += pw
		else:
			s["power_use"] -= pw
		var wt: float = float(d.get("water", 0.0))
		if wt > 0.0:
			s["water_sup"] += wt
		else:
			s["water_use"] -= wt
		s["jobs_b"] += float(d.get("jobs", 0.0))
		s["upkeep"] += float(d.get("upkeep", 0.0))
		if d.has("service"):
			providers.append([ctr, float(d.get("radius", 8.0)), String(d["service"])])
		if float(d.get("pollution", 0.0)) > 0.0:
			polluters.append([ctr, float(d.get("radius", 5.0)), float(d["pollution"])])
	if p["objs"].has(1) and p["objs"][1]["id"] == "townhall":
		s["power_sup"] += 4.0   # belediyenin küçük jeneratörü
		s["water_sup"] += 4.0
	s["upkeep"] += p["roads"].size() * ROAD_UPKEEP
	var power_ok: float = clampf(s["power_sup"] / maxf(0.01, s["power_use"]), 0.0, 1.0) if s["power_use"] > 0.0 else 1.0
	var water_ok: float = clampf(s["water_sup"] / maxf(0.01, s["water_use"]), 0.0, 1.0) if s["water_use"] > 0.0 else 1.0
	s["power_ok"] = power_ok
	s["water_ok"] = water_ok
	# Arazi değeri ve kapsama (bölge binaları için)
	var cov_count: Dictionary = { "police": 0, "fire": 0, "health": 0, "education": 0, "park": 0 }
	var lv_sum: float = 0.0
	var pol_sum: float = 0.0
	var res_pop_w: float = 0.0
	var happy_sum: float = 0.0
	for oid: int in p["objs"]:
		var o: Dictionary = p["objs"][oid]
		if o["kind"] != "z":
			continue
		var t: Vector2 = Vector2(o["pos"]) + Vector2(0.5, 0.5)
		var cov: Dictionary = {}
		for pr: Array in providers:
			if t.distance_to(pr[0]) <= pr[1]:
				cov[pr[2]] = true
		var pol: float = 0.0
		for pl: Array in polluters:
			var dd: float = t.distance_to(pl[0])
			if dd <= pl[1]:
				pol += pl[2] * (1.0 - dd / pl[1])
		pol = minf(pol, 1.0)
		var lv: float = 0.25
		for sv: String in SERVICES:
			if cov.has(sv):
				lv += 0.12
		if cov.has("park"):
			lv += 0.15
		if o["id"] == "r":
			lv -= pol * 0.5
		else:
			lv -= pol * 0.15
		lv *= 0.7 + 0.3 * minf(power_ok, water_ok)
		lv = clampf(lv, 0.0, 1.0)
		o["lv"] = lv
		o["pol"] = pol
		o["cov"] = cov.keys()
		lv_sum += lv
		if o["id"] == "r":
			for sv: String in cov:
				cov_count[sv] += 1
			var w: float = HOUSING[int(o["level"])]
			res_pop_w += w
			happy_sum += w * (lv - pol * 0.3)
			pol_sum += pol
	var n_z: int = s["n_r"] + s["n_c"] + s["n_i"]
	s["lv"] = lv_sum / maxf(1.0, n_z)
	for sv: String in cov_count:
		s["coverage"][sv] = float(cov_count[sv]) / maxf(1.0, s["n_r"])
	s["pollution"] = pol_sum / maxf(1.0, s["n_r"])
	s["happiness"] = happy_sum / maxf(1.0, res_pop_w)
	# Çalışanlar ve iş yerleri
	var workers: float = c["pop"] * 0.5
	var jobs: float = s["jobs_c"] + s["jobs_i"] + s["jobs_b"]
	var staff: float = clampf(workers / maxf(1.0, jobs), 0.0, 1.0)
	s["workers"] = workers
	s["jobs"] = jobs
	s["staff"] = staff
	var util: float = (0.6 + 0.4 * power_ok) * (0.8 + 0.2 * water_ok) * staff
	for oid: int in p["objs"]:
		var o: Dictionary = p["objs"][oid]
		if o["kind"] != "z":
			continue
		var lvl: int = int(o["level"])
		if o["id"] == "c":
			s["gold"] += COM_GOLD[lvl] * (0.7 + 0.6 * float(o["lv"])) * util
		elif o["id"] == "i":
			s["industry"] += IND_OUT[lvl] * util
	# Talep (−1..1)
	var pop: float = c["pop"]
	s["demand_r"] = clampf((pop / maxf(1.0, s["housing"]) - 0.8) * 2.5 + (jobs - workers) / maxf(1.0, workers) * 0.6, -1.0, 1.0)
	s["demand_c"] = clampf((pop * 0.12 - s["jobs_c"]) / maxf(1.0, pop * 0.12), -1.0, 1.0)
	s["demand_i"] = clampf((pop * 0.2 - s["jobs_i"]) / maxf(1.0, pop * 0.2) + 0.15, -1.0, 1.0)
	# İstikrara etkisi
	var stab: float = clampf((s["happiness"] - 0.45) * 22.0, -8.0, 8.0)
	if power_ok < 0.9:
		stab -= (1.0 - power_ok) * 8.0
	if water_ok < 0.9:
		stab -= (1.0 - water_ok) * 8.0
	s["stability"] = stab
	p["stats"] = s


func stats(city_id: int) -> Dictionary:
	var p: Dictionary = plans.get(city_id, {})
	if p.is_empty():
		return {}
	if p["stats"].is_empty():
		recompute(city_id)
	return p["stats"]


## EconomyManager için: planlı şehrin ek üretimi.
func outputs(city_id: int) -> Dictionary:
	if not has_plan(city_id):
		return {}
	return stats(city_id)


func housing(city_id: int) -> float:
	return float(stats(city_id).get("housing", 0.0))


func upkeep(f: int) -> float:
	if f != GameManager.PLAYER_ID:
		return 0.0
	var u: float = 0.0
	for cid: int in plans:
		if has_plan(cid):
			u += float(stats(cid).get("upkeep", 0.0))
	return u


func _on_month(_y: int, _m: int) -> void:
	for cid: int in plans.keys():
		if has_plan(cid):
			_grow(cid)


## Talebe göre boş bölgelere bina koy; koşullar uygunsa seviye atlat; kötüyse terk et.
func _grow(city_id: int) -> void:
	var p: Dictionary = plans[city_id]
	recompute(city_id)
	var s: Dictionary = p["stats"]
	var era: int = TechManager.get_era_index()
	var changed: bool = false
	# Yeni binalar
	var empty: Dictionary = { "r": [], "c": [], "i": [] }
	for t: Vector2i in p["zones"]:
		if not p["occ"].has(t) and _near_road(p, t):
			empty[p["zones"][t]].append(t)
	for kind: String in empty:
		var dmd: float = s["demand_" + kind]
		if dmd <= 0.05 or empty[kind].is_empty():
			continue
		var n: int = mini(1 + int(dmd * 4.0), empty[kind].size())
		for i: int in n:
			var t: Vector2i = empty[kind].pop_at(_rng.randi() % empty[kind].size())
			_place(p, kind, t, 1, true, "z", 1)
			changed = true
	# Seviye atlama
	var ups: int = 0
	var max_level: int = 1 + (1 if era >= 1 else 0) + (1 if era >= 2 else 0)
	for oid: int in p["objs"]:
		if ups >= 4:
			break
		var o: Dictionary = p["objs"][oid]
		if o["kind"] != "z" or int(o["level"]) >= max_level:
			continue
		var lvl: int = int(o["level"])
		var need: float = 0.45 if lvl == 1 else 0.7
		if float(o["lv"]) >= need and s["power_ok"] >= 0.95 and s["water_ok"] >= 0.95 \
				and s["demand_" + String(o["id"])] > -0.2 and _rng.randf() < 0.12:
			o["level"] = lvl + 1
			ups += 1
			changed = true
	# Kötü koşullarda terk / seviye düşme
	for oid: int in p["objs"]:
		var o: Dictionary = p["objs"][oid]
		if o["kind"] == "z" and int(o["level"]) > 1 and (s["power_ok"] < 0.6 or s["water_ok"] < 0.6) and _rng.randf() < 0.05:
			o["level"] = int(o["level"]) - 1
			changed = true
	if changed:
		recompute(city_id)
		EconomyManager.invalidate()
		plan_changed.emit(city_id)
