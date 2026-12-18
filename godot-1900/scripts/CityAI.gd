class_name CityAI
extends RefCounted
## Yapay zekâ belediyesi: bir şehir planını oyuncunun kullandığı araçlarla yönetir.
## Yapay zekâ şehirlerinde ve "otomatik belediye" açık oyuncu şehirlerinde iki ayda bir çalışır.
## Her çağrıda en acil birkaç işi yapar: elektrik/su, bölgeleme ve yol genişletme, hizmet kapsaması,
## trafik (bulvar, otoyol), toplu taşıma hattı, otopark, havalimanı.

const SERVICE_BUILDINGS: Dictionary = {
	"police": ["police"], "fire": ["fire_station"], "education": ["school"], "health": ["hospital"], "park": ["park"],
	"garbage": ["recycling", "incinerator", "landfill"], "death": ["crematorium", "cemetery"],
}
const MAX_ACTIONS: int = 2
const GRID_STEP: int = 6


static func manage(cid: int) -> void:
	if not CityPlanner.has_plan(cid):
		return
	var p: Dictionary = CityPlanner.plan_of(cid)
	var s: Dictionary = CityPlanner.stats(cid)
	if s.is_empty():
		return
	var c: Dictionary = EconomyManager.cities[cid]
	var f: int = int(c["owner"])
	var log: Array = p.get("ai_log", [])
	var actions: int = 0
	# 1) Elektrik ve su: eksikse önce bunlar.
	if s["power_sup"] < s["power_use"] * 1.1:
		var pb: String = _best_power(cid, f)
		if pb != "" and _build(cid, pb, CityPlanner.find_spot(cid, pb), log, "Elektrik açığı"):
			actions += 1
	if actions < MAX_ACTIONS and s["water_sup"] < s["water_use"] * 1.1:
		if _build(cid, "water_tower", CityPlanner.find_spot(cid, "water_tower"), log, "Su açığı"):
			actions += 1
	# 1b) Çöp ve cenaze kapasitesi: üretim kapasiteye yaklaştıysa ya da depolama dolduysa.
	for kind: Array in [["garbage", "garbage_prod", "garbage_cap"], ["death", "death_prod", "death_cap"]]:
		if actions >= MAX_ACTIONS:
			break
		var need_more: bool = float(s.get(kind[1], 0.0)) > float(s.get(kind[2], 0.0)) * 0.85 \
			or float(s.get("coverage", {}).get(kind[0], 1.0)) < 0.88 or int(s.get("full_sites", 0)) > 0
		if need_more and _queue_free(c):
			var gb: String = _service_bid(cid, kind[0])
			if not _rich(f, 400.0):
				gb = "landfill" if kind[0] == "garbage" else "cemetery"
			# Dolmuş depolama alanı / mezarlık kapatılır, yeri yeni tesise açılır.
			for oid: int in p["objs"].keys():
				var fo: Dictionary = p["objs"][oid]
				if fo["kind"] == "b" and fo["done"] and CityPlanner.pdef(String(fo["id"])).get("service", "") == kind[0] \
						and CityPlanner.landfill_fill(fo) >= 1.0:
					CityPlanner.bulldoze(cid, [fo["pos"]] as Array[Vector2i])
					_note(log, "Dolan %s kapatıldı" % String(GameManager.buildings[fo["id"]]["name"]).to_lower())
					break
			var spot: Vector2i = _coverage_spot(cid, p, gb, "r") if gb != "" else Vector2i(-1, -1)
			if spot.x < 0 and gb != "":
				spot = CityPlanner.find_spot(cid, gb)
			if gb != "" and _build(cid, gb, spot, log, "%s kapasitesi yetersiz" % CityPlanner.SERVICE_NAMES[kind[0]], true):
				actions += 1
	# 2) Bölgeleme: talep var ama boş arsa azsa yeni bölge aç; yer kalmadıysa yol ağını genişlet.
	for kind: String in ["r", "c", "i"]:
		if actions >= MAX_ACTIONS:
			break
		if float(s["demand_" + kind]) < 0.15 or _empty_zones(p, kind) >= 3:
			continue
		var n: int = _zone_more(cid, p, kind, 10)
		if n == 0 and _extend_roads(cid, p):
			n = _zone_more(cid, p, kind, 10)
			_note(log, "Yol ağı genişletildi")
		if n > 0:
			_note(log, "%d kare %s bölgesi" % [n, String(CityPlanner.ZONES[kind]["name"]).to_lower()])
			actions += 1
	# 3) Hizmet kapsaması (en zayıf hizmetten başla).
	if actions < MAX_ACTIONS and _queue_free(c):
		var cov: Dictionary = s.get("coverage", {})
		var worst: String = ""
		var worst_v: float = 0.75
		for sv: String in SERVICE_BUILDINGS:
			var v: float = float(cov.get(sv, 0.0))
			if v < worst_v and _service_bid(cid, sv) != "":
				worst_v = v
				worst = sv
		if worst != "":
			var bid: String = _service_bid(cid, worst)
			if _build(cid, bid, _coverage_spot(cid, p, bid, "r"), log, "%s kapsaması %%%d" % [CityPlanner.SERVICE_NAMES[worst], roundi(worst_v * 100.0)]):
				actions += 1
	# 4) Trafik: sıkışık sokakları bulvara çevir; büyük şehirde otoyol.
	var traffic: float = float(s.get("traffic", 0.0))
	if actions < MAX_ACTIONS and traffic > 0.8 and TechManager.has(f, CityPlanner.AVENUE_TECH) and _rich(f, 80.0):
		var jam: Array[Vector2i] = []
		var tr: Dictionary = p.get("traffic", {})
		for t: Vector2i in tr:
			if float(tr[t]) > 0.9 and int(p["roads"][t]) < 2:
				jam.append(t)
		jam.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return float(tr[a]) > float(tr[b]))
		if not jam.is_empty() and CityPlanner.upgrade_roads(cid, jam.slice(0, 14)) == "":
			_note(log, "Sıkışık %d sokak bulvara çevrildi" % mini(14, jam.size()))
			actions += 1
	if actions < MAX_ACTIONS and int(s.get("highway", 0)) == 0 and traffic > 0.7 and c["pop"] > 220000.0 \
			and TechManager.has(f, CityPlanner.HIGHWAY_TECH) and _rich(f, 900.0):
		if _build_highway(cid, p):
			_note(log, "Şehir dışına otoyol bağlantısı")
			actions += 1
	# 5) Toplu taşıma: trafik yüksek ve taşıma payı düşükse hat kur.
	if actions < MAX_ACTIONS and traffic > 0.65 and float(s.get("transit_share", 0.0)) < (0.4 if traffic > 1.0 else 0.25) and c["pop"] > 120000.0 and _queue_free(c):
		if _transit(cid, p, f, log):
			actions += 1
	# 6) Otopark: motorlu çağda ticaretin yarısından azı kapsanıyorsa.
	if actions < MAX_ACTIONS and s.get("parking_need", false) and float(s.get("parking", 1.0)) < 0.5 and int(s["n_c"]) > 0 and _queue_free(c):
		var pk: String = "parking_garage" if EconomyManager.can_build(cid, "parking_garage") == "" and c["pop"] > 300000.0 else "parking_lot"
		if _build(cid, pk, _coverage_spot(cid, p, pk, "c"), log, "Otopark ihtiyacı"):
			actions += 1
	# 7) Havalimanı: zengin ve kalabalık şehir.
	if actions < MAX_ACTIONS and c["pop"] > 300000.0 and not CityPlanner.has_building(cid, "airport") and _rich(f, 1500.0) and _queue_free(c):
		if _build(cid, "airport", CityPlanner.find_spot(cid, "airport"), log, "Turizm için havalimanı"):
			actions += 1
	p["ai_log"] = log.slice(maxi(0, log.size() - 8))


# --- Yardımcılar -------------------------------------------------------------------------

static func _note(log: Array, text: String) -> void:
	log.append("%s — %s" % [GameManager.get_date_string(), text])


static func _rich(f: int, gold: float) -> bool:
	return float(EconomyManager.faction_totals(f).get("gold", 0.0)) >= gold


static func _queue_free(c: Dictionary) -> bool:
	return (c["queue"] as Array).size() < 3


static func _build(cid: int, bid: String, spot: Vector2i, log: Array, why: String, essential: bool = false) -> bool:
	if spot.x < 0 or EconomyManager.can_build(cid, bid) != "":
		return false
	var f: int = int(EconomyManager.cities[cid]["owner"])
	# Yedek bırak: ordu ve araştırma için kaynağın tamamı harcanmaz.
	var cost: Dictionary = GameManager.buildings[bid]["cost"]
	var tot: Dictionary = EconomyManager.faction_totals(f)
	for r: String in cost:
		if float(tot.get(r, 0.0)) < (float(cost[r]) + 5.0 if essential else float(cost[r]) * 2.0 + 40.0):
			return false
	if EconomyManager.start_build(cid, bid, spot) != "":
		return false
	_note(log, "%s: %s" % [why, GameManager.buildings[bid]["name"]])
	return true


static func _best_power(cid: int, f: int) -> String:
	var best: String = ""
	var best_p: float = 0.0
	for bid: String in ["coal_plant", "solar_farm", "power_plant"]:
		if EconomyManager.can_build(cid, bid) != "":
			continue
		var pw: float = float(CityPlanner.pdef(bid).get("power", 0.0))
		if bid == "solar_farm":
			pw *= 1.5   # temiz enerji tercih edilir
		if pw > best_p:
			best_p = pw
			best = bid
	return best


static func _service_bid(cid: int, sv: String) -> String:
	for bid: String in SERVICE_BUILDINGS[sv]:
		if TechManager.is_building_unlocked(int(EconomyManager.cities[cid]["owner"]), bid):
			return bid
	return ""


static func _empty_zones(p: Dictionary, kind: String) -> int:
	var n: int = 0
	for t: Vector2i in p["zones"]:
		if p["zones"][t] == kind and not p["occ"].has(t):
			n += 1
	return n


## Yola bitişik boş kareleri türüne uygun yerlerden bölgeler.
static func _zone_more(cid: int, p: Dictionary, kind: String, want: int) -> int:
	var ctr: Vector2 = Vector2(CityPlanner.N / 2, CityPlanner.N / 2)
	var ind: Vector2 = _centroid(p, "i", ctr - Vector2(10, 10))
	var cands: Array = []
	for t: Vector2i in p["roads"]:
		if int(p["roads"][t]) == 3:
			continue
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var z: Vector2i = t + d
			if not CityPlanner._free(p, z) or p["zones"].has(z):
				continue
			var dc: float = Vector2(z).distance_to(ctr)
			var di: float = Vector2(z).distance_to(ind)
			var sc: float
			match kind:
				"c":
					sc = dc
				"i":
					sc = di + (6.0 if _near_res(p, z) else 0.0)
				_:
					sc = dc * 0.6 - di * 0.4 + (4.0 if di < 5.0 else 0.0)
			cands.append([sc, z])
	if cands.is_empty():
		return 0
	cands.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var tiles: Array[Vector2i] = []
	for cd: Array in cands:
		if tiles.size() >= want:
			break
		if not tiles.has(cd[1]):
			tiles.append(cd[1])
	return CityPlanner.zone(cid, tiles, kind)


static func _near_res(p: Dictionary, t: Vector2i) -> bool:
	for dx: int in range(-2, 3):
		for dy: int in range(-2, 3):
			if p["zones"].get(t + Vector2i(dx, dy), "") == "r":
				return true
	return false


static func _centroid(p: Dictionary, kind: String, fallback: Vector2) -> Vector2:
	var sum: Vector2 = Vector2.ZERO
	var n: int = 0
	for t: Vector2i in p["zones"]:
		if p["zones"][t] == kind:
			sum += Vector2(t)
			n += 1
	return sum / n if n > 0 else fallback


static func _bbox(p: Dictionary) -> Rect2i:
	var lo: Vector2i = Vector2i(9999, 9999)
	var hi: Vector2i = Vector2i(-1, -1)
	for t: Vector2i in p["roads"]:
		if int(p["roads"][t]) == 3:
			continue
		lo = Vector2i(mini(lo.x, t.x), mini(lo.y, t.y))
		hi = Vector2i(maxi(hi.x, t.x), maxi(hi.y, t.y))
	return Rect2i(lo, hi - lo)


## Izgarayı en çok boş arazi olan yöne bir blok (6 kare) büyütür.
static func _extend_roads(cid: int, p: Dictionary) -> bool:
	var bb: Rect2i = _bbox(p)
	if bb.size.x < 0:
		return false
	var lo: Vector2i = bb.position
	var hi: Vector2i = bb.end
	var best: Array[Vector2i] = []
	var best_free: int = 0
	for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var tiles: Array[Vector2i] = []
		var edge: int
		var nl: int
		if dir.x != 0:
			edge = hi.x if dir.x > 0 else lo.x
			nl = edge + dir.x * GRID_STEP
			if nl < 1 or nl > CityPlanner.N - 2:
				continue
			for y: int in range(lo.y, hi.y + 1):
				tiles.append(Vector2i(nl, y))
				if p["roads"].has(Vector2i(edge, y)) and int(p["roads"][Vector2i(edge, y)]) != 3 \
						and (p["roads"].has(Vector2i(edge - dir.x, y)) or y == lo.y or y == hi.y):
					for k: int in range(1, GRID_STEP):
						tiles.append(Vector2i(edge + dir.x * k, y))
		else:
			edge = hi.y if dir.y > 0 else lo.y
			nl = edge + dir.y * GRID_STEP
			if nl < 1 or nl > CityPlanner.N - 2:
				continue
			for x: int in range(lo.x, hi.x + 1):
				tiles.append(Vector2i(x, nl))
				if p["roads"].has(Vector2i(x, edge)) and int(p["roads"][Vector2i(x, edge)]) != 3 \
						and (p["roads"].has(Vector2i(x, edge - dir.y)) or x == lo.x or x == hi.x):
					for k: int in range(1, GRID_STEP):
						tiles.append(Vector2i(x, edge + dir.y * k))
		# Yeni bloğun boş alanı (su ve dolu kareler hariç)
		var free: int = 0
		for x: int in (range(mini(edge, nl), maxi(edge, nl) + 1) if dir.x != 0 else range(lo.x, hi.x + 1)):
			for y: int in (range(lo.y, hi.y + 1) if dir.x != 0 else range(mini(edge, nl), maxi(edge, nl) + 1)):
				if CityPlanner._free(CityPlanner.plans[cid], Vector2i(x, y)):
					free += 1
		if free > best_free:
			best_free = free
			best = tiles
	if best_free < 20:
		return false
	var todo: Array[Vector2i] = []
	for t: Vector2i in best:
		if CityPlanner.in_grid(t) and not p["roads"].has(t) and not p["occ"].has(t) and not p["water"].has(t):
			todo.append(t)
	return not todo.is_empty() and CityPlanner.build_roads(cid, todo) == ""


## Yerleşimin dışından, harita kenarından kenarına otoyol; yanındaki sokaklar rampa olur.
static func _build_highway(cid: int, p: Dictionary) -> bool:
	var bb: Rect2i = _bbox(p)
	var best: Array[Vector2i] = []
	var best_bad: int = 999
	for opt: int in 4:
		var tiles: Array[Vector2i] = []
		var bad: int = 0
		for k: int in CityPlanner.N:
			var t: Vector2i
			match opt:
				0: t = Vector2i(bb.end.x + 1, k)
				1: t = Vector2i(bb.position.x - 1, k)
				2: t = Vector2i(k, bb.end.y + 1)
				_: t = Vector2i(k, bb.position.y - 1)
			if not CityPlanner.in_grid(t) or p["water"].has(t):
				bad += 100
				continue
			if p["occ"].has(t):
				bad += 3
			tiles.append(t)
		if bad < best_bad:
			best_bad = bad
			best = tiles
	if best_bad >= 20:
		return false
	return CityPlanner.build_highway(cid, best) == ""


## Kapsama binası için yer: kapsamadığı hedef bölge binası sayısını en çoklayan, yola bitişik arsa.
static func _coverage_spot(cid: int, p: Dictionary, bid: String, target: String) -> Vector2i:
	var d: Dictionary = CityPlanner.pdef(bid)
	var size: int = int(d.get("size", 1))
	var r: float = float(d.get("radius", 6.0))
	var sv: String = String(d.get("service", ""))
	var pts: Array[Vector2] = []
	for oid: int in p["objs"]:
		var o: Dictionary = p["objs"][oid]
		if o["kind"] == "z" and o["id"] == target and not (sv != "" and (o.get("cov", []) as Array).has(sv)):
			pts.append(Vector2(o["pos"]) + Vector2(0.5, 0.5))
	if pts.is_empty():
		return CityPlanner.find_spot(cid, bid)
	var best: Vector2i = Vector2i(-1, -1)
	var best_n: int = 0
	for pos: Vector2i in _candidates(p, pts, r, 50):
		if CityPlanner._footprint_ok(p, pos, size, false) != "":
			continue
		var ctr: Vector2 = Vector2(pos) + Vector2(size, size) * 0.5
		var n: int = 0
		for q: Vector2 in pts:
			if q.distance_to(ctr) <= r:
				n += 1
		# Boş bölge arsasını işgal etmeyi az tercih et
		if p["zones"].has(pos):
			n -= 1
		if n > best_n:
			best_n = n
			best = pos
	return best if best_n >= 2 else Vector2i(-1, -1)


## Toplu taşıma: önce depo, sonra yoğun bölgelere 4-6 durak, duraklar kurulunca hat.
static func _transit(cid: int, p: Dictionary, f: int, log: Array) -> bool:
	var c: Dictionary = EconomyManager.cities[cid]
	var metro: bool = TechManager.has(f, "mass_production") and c["pop"] > 350000.0
	var kind: String = "metro" if metro else "tram"
	var have: int = 0
	for ln: Dictionary in p.get("lines", []):
		if ln["kind"] == kind:
			have += 1
	if have >= 1 + int(c["pop"] / 300000.0):
		return false   # nüfusa göre hat sayısı sınırı
	var stop_bid: String = "metro_station" if metro else "tram_stop"
	if not metro and not CityPlanner.has_building(cid, "transit_depot"):
		return _build(cid, "transit_depot", CityPlanner.find_spot(cid, "transit_depot"), log, "Toplu taşıma deposu")
	# Mevcut (hatsız) duraklar
	var free_stops: Array = []
	for oid: int in p["objs"]:
		if CityPlanner.stop_kind(p, oid) == kind:
			var used: bool = false
			for ln: Dictionary in p.get("lines", []):
				if (ln["stops"] as Array).has(oid):
					used = true
			if not used:
				free_stops.append(oid)
	if free_stops.size() >= 4:
		var ordered: Array = _order_stops(p, free_stops)
		if CityPlanner.add_line(cid, kind, ordered) == "":
			_note(log, "%s hattı açıldı (%d durak)" % [CityPlanner.line_name(kind), ordered.size()])
			return true
		return false
	# Yeni durak: en çok kapsanmamış konut+ticaret
	var spot: Vector2i = _stop_spot(p, stop_bid, free_stops)
	return _build(cid, stop_bid, spot, log, "%s durağı" % CityPlanner.line_name(kind))


static func _stop_spot(p: Dictionary, bid: String, existing: Array) -> Vector2i:
	var r: float = float(CityPlanner.pdef(bid).get("radius", 5.0))
	var taken: Array[Vector2] = []
	for oid: int in existing:
		taken.append(Vector2(p["objs"][oid]["pos"]))
	var pts: Array[Vector2] = []
	for oid: int in p["objs"]:
		var o: Dictionary = p["objs"][oid]
		if o["kind"] == "z" and o["id"] != "i" and float(o.get("ts", 0.0)) <= 0.0:
			pts.append(Vector2(o["pos"]))
	var best: Vector2i = Vector2i(-1, -1)
	var best_n: int = 3
	for pos: Vector2i in _candidates(p, pts, r, 60):
		if CityPlanner._footprint_ok(p, pos, 1, false) != "":
			continue
		var too_close: bool = false
		for q: Vector2 in taken:
			if q.distance_to(Vector2(pos)) < r * 1.2:
				too_close = true
		if too_close:
			continue
		var n: int = 0
		for q: Vector2 in pts:
			if q.distance_to(Vector2(pos)) <= r:
				n += 1
		if n > best_n:
			best_n = n
			best = pos
	return best


## Durakları en yakın komşu sırasıyla dizer (bir uçtan başlayarak).
static func _order_stops(p: Dictionary, stops: Array) -> Array:
	var rest: Array = stops.duplicate()
	var cur: int = rest[0]
	var far: float = -1.0
	for a: int in rest:
		var sum: float = 0.0
		for b: int in rest:
			sum += Vector2(p["objs"][a]["pos"]).distance_to(Vector2(p["objs"][b]["pos"]))
		if sum > far:
			far = sum
			cur = a
	var out: Array = [cur]
	rest.erase(cur)
	while not rest.is_empty():
		var best: int = rest[0]
		var bd: float = INF
		for b: int in rest:
			var dd: float = Vector2(p["objs"][cur]["pos"]).distance_to(Vector2(p["objs"][b]["pos"]))
			if dd < bd:
				bd = dd
				best = b
		out.append(best)
		rest.erase(best)
		cur = best
	return out


## Aday arsalar: hedef binaların yakınında rastgele seçilmiş, sokağa bitişik boş kareler (tarama maliyetini sınırlar).
static func _candidates(p: Dictionary, pts: Array[Vector2], r: float, n: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var seen: Dictionary = {}
	if pts.is_empty():
		return out
	var ri: int = maxi(1, int(r * 0.6))
	for k: int in n * 4:
		if out.size() >= n:
			break
		var q: Vector2 = pts[randi() % pts.size()]
		var pos: Vector2i = Vector2i(q) + Vector2i(randi_range(-ri, ri), randi_range(-ri, ri))
		if seen.has(pos) or not CityPlanner.in_grid(pos):
			continue
		seen[pos] = true
		if CityPlanner._free(p, pos) and CityPlanner._near_road(p, pos):
			out.append(pos)
	return out
