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
## Ulaşım: yol kapasitesi (araç yolculuğu birimi), bulvar maliyeti, hat türleri.
const ROAD_CAP: Array[float] = [0.0, 24.0, 56.0, 150.0]   # sokak, bulvar, otoyol
const AVENUE_COST: float = 6.0
const AVENUE_TECH: String = "internal_combustion"
## Otoyol: binalara erişim vermez (yalnız sokaklardan bağlanır), uzun yolculukları üstlenir, çevresine gürültü yapar.
const HIGHWAY_COST: float = 16.0
const HIGHWAY_UPKEEP: float = 0.03
const HIGHWAY_TECH: String = "logistics"
## Otopark: motorlu çağda ticaret bölgeleri otopark ister; yoksa park yeri arayan araçlar trafiği artırır.
const PARKING_TECH: String = "internal_combustion"
const LINE_KINDS: Dictionary = {
	"tram": { "name": "Tramvay", "name_late": "Otobüs", "share": 0.32, "stop_upkeep": 0.08, "color": Color("f59e0b") },
	"metro": { "name": "Metro", "name_late": "Metro", "share": 0.58, "stop_upkeep": 0.2, "color": Color("ef4444") },
	"ferry": { "name": "Vapur", "name_late": "Vapur", "share": 0.38, "stop_upkeep": 0.15, "color": Color("0ea5e9") },
	"rail": { "name": "Banliyö treni", "name_late": "Banliyö treni", "share": 0.45, "stop_upkeep": 0.2, "color": Color("a855f7") },
}
const LINE_COLORS: Array[Color] = [Color("f59e0b"), Color("ef4444"), Color("22c55e"), Color("3b82f6"), Color("a855f7"),
	Color("ec4899"), Color("14b8a6"), Color("eab308")]
const SERVICES: Array[String] = ["police", "fire", "health", "education"]
const SERVICE_NAMES: Dictionary = { "police": "Güvenlik", "fire": "İtfaiye", "health": "Sağlık", "education": "Eğitim", "park": "Park", "parking": "Otopark",
	"garbage": "Çöp toplama", "death": "Cenaze hizmeti", "disaster": "Afet koordinasyonu" }
## Ayda bina başına çöp (seviyeye göre) ve konut başına cenaze.
const GARBAGE: Dictionary = { "r": [0.0, 0.5, 1.2, 2.5], "c": [0.0, 0.6, 1.5, 3.0], "i": [0.0, 1.0, 2.0, 3.5] }
const DEATHS: Array[float] = [0.0, 0.25, 0.6, 1.3]
const TRASH_BAD: float = 6.0
const TOWNHALL_RADIUS: float = 11.0
const TOWNHALL_GARBAGE: float = 35.0
const TOWNHALL_DEATH: float = 12.0
const DEAD_BAD: float = 1.5
## Semt politikaları: bölge binası başına aylık altın maliyeti ve etkileri (recompute/_grow/afetler).
const POLICIES: Dictionary = {
	"recycling": { "name": "Geri dönüşüm", "icon": "♻", "cost": 0.02, "tech": "", "desc": "Çöp üretimi −%40." },
	"heavy_traffic_ban": { "name": "Ağır vasıta yasağı", "icon": "🚫", "cost": 0.01, "tech": "internal_combustion", "desc": "Konut değeri +%4, gürültü yok; sanayi üretimi −%15." },
	"power_saving": { "name": "Enerji tasarrufu", "icon": "💡", "cost": 0.015, "tech": "", "desc": "Elektrik tüketimi −%20." },
	"water_saving": { "name": "Su tasarrufu", "icon": "💧", "cost": 0.01, "tech": "", "desc": "Su tüketimi −%20." },
	"free_transit": { "name": "Ücretsiz toplu taşıma", "icon": "🚋", "cost": 0.03, "tech": "", "desc": "Durak kapsamındaki binalarda toplu taşıma payı +%10." },
	"high_rise_ban": { "name": "Yüksek yapı yasağı", "icon": "🏘", "cost": 0.0, "tech": "", "desc": "Binalar en fazla 2. seviye; konut değeri +%5 (silüet korunur)." },
	"tourism": { "name": "Turizm teşviki", "icon": "📸", "cost": 0.02, "tech": "", "desc": "Ticaret geliri +%15." },
	"green_industry": { "name": "Yeşil sanayi", "icon": "🌿", "cost": 0.02, "tech": "electronics", "desc": "Sanayi kirliliği −%50, üretim −%10; endüstriyel kaza riski yarıya iner." },
	"smoke_detectors": { "name": "Duman dedektörü", "icon": "🔔", "cost": 0.01, "tech": "", "desc": "Yangın çıkma olasılığı −%50." },
}
const DISTRICT_COLORS: Array[Color] = [Color("f472b6"), Color("60a5fa"), Color("fbbf24"), Color("34d399"), Color("c084fc"),
	Color("fb923c"), Color("22d3ee"), Color("a3e635")]
const DISTRICT_NAMES: Array[String] = ["Merkez", "Çarşı", "Bahçelievler", "Liman", "Sanayi", "Yenimahalle", "Tepebaşı", "Kordon",
	"Cumhuriyet", "Istasyon", "Bağlar", "Kavaklı"]
const DISTRICT_MAX: int = 8
const DISASTERS: Dictionary = {
	"fire": { "name": "Yangın", "icon": "🔥" },
	"earthquake": { "name": "Deprem", "icon": "🌋" },
	"flood": { "name": "Sel", "icon": "🌊" },
	"epidemic": { "name": "Salgın", "icon": "🦠" },
	"accident": { "name": "Endüstriyel kaza", "icon": "☢" },
}

signal disaster(city_id: int, kind: String)

## plans[city_id] = { roads, zones, water, objs, occ, next, stats }
var plans: Dictionary = {}
## Trafik BFS önbelleği (kaydedilmez): city_id -> { "sig": yol imzası, "v": { başlangıç -> [[kare, ağırlık], ...] } }
var _bfs_cache: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	GameManager.month_passed.connect(_on_month)
	MilitaryManager.city_captured.connect(_on_captured)


func reset() -> void:
	plans.clear()
	_bfs_cache.clear()


## Her şehrin bir planı vardır: oyuncu şehirlerini oyuncu, diğerlerini yapay zekâ belediyesi (CityAI) yönetir.
func has_plan(city_id: int) -> bool:
	return plans.has(city_id) and EconomyManager.cities.has(city_id)


## Şehir oyuncunun mu (planı düzenleyebilir mi)?
func is_mine(city_id: int) -> bool:
	return EconomyManager.cities.has(city_id) and EconomyManager.cities[city_id]["owner"] == GameManager.PLAYER_ID


func owner_of(city_id: int) -> int:
	return int(EconomyManager.cities[city_id]["owner"])


## Oyuncu şehrinde "otomatik belediye" açık mı?
func is_auto(city_id: int) -> bool:
	return bool(plans.get(city_id, {}).get("auto", false))


func set_auto(city_id: int, on: bool) -> void:
	if plans.has(city_id):
		plans[city_id]["auto"] = on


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

## Tüm şehirler için başlangıç planı: mevcut nüfus ve binalardan bir kasaba kurar.
func setup_player_cities() -> void:
	for cid: int in EconomyManager.cities:
		if not plans.has(cid):
			generate(cid)


## Fethedilen şehir planını korur (yollar, binalar, hatlar yeni sahibine geçer).
func _on_captured(city_id: int, _new_owner: int, _old_owner: int) -> void:
	if not plans.has(city_id):
		generate(city_id)
	else:
		plans[city_id]["auto"] = false
		recompute(city_id)
	EconomyManager.invalidate()


func _new_plan() -> Dictionary:
	return { "roads": {}, "zones": {}, "water": {}, "objs": {}, "occ": {}, "next": 1, "stats": {}, "abandon": {},
		"lines": [], "traffic": {}, "districts": [], "dmap": {}, "ruins": {}, "fires": {}, "flood": {}, "spill": {},
		"epidemic": 0, "shock": 0, "dlog": [] }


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
	var infra: Array = ["coal_plant", "water_tower", "water_tower", "police", "fire_station", "school", "park", "park", "landfill", "cemetery"]
	for i: int in int(c["pop"] / 120000.0):
		infra.append("landfill")
	for bid: String in infra:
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
		if p["roads"].has(t + d) and int(p["roads"][t + d]) != 3:
			return true
	return false


static func is_highway(p: Dictionary, t: Vector2i) -> bool:
	return int(p["roads"].get(t, 0)) == 3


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
		if p.get("ruins", {}).has(t):
			return "Enkaz var (buldozerle temizle)"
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
	# Ön hesap: dolu kareler, sokağa bitişiklik, su yakınlığı (düz diziler — hızlı tarama).
	var blocked: PackedByteArray = PackedByteArray()
	blocked.resize(N * N)
	var near: PackedByteArray = PackedByteArray()
	near.resize(N * N)
	var lo: Vector2i = Vector2i(N, N)
	var hi: Vector2i = Vector2i(-1, -1)
	for t: Vector2i in p["roads"]:
		blocked[t.y * N + t.x] = 1
		if int(p["roads"][t]) == 3:
			continue
		lo = Vector2i(mini(lo.x, t.x), mini(lo.y, t.y))
		hi = Vector2i(maxi(hi.x, t.x), maxi(hi.y, t.y))
		for dd: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n2: Vector2i = t + dd
			if in_grid(n2):
				near[n2.y * N + n2.x] = 1
	for t: Vector2i in p["occ"]:
		blocked[t.y * N + t.x] = 1
	var wadj: PackedByteArray = PackedByteArray()
	wadj.resize(N * N)
	for t: Vector2i in p["water"]:
		blocked[t.y * N + t.x] = 1
		if coast:
			for dd: Vector2i in [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-2, 0), Vector2i(0, -2), Vector2i(1, 0), Vector2i(0, 1)]:
				var n3: Vector2i = t + dd
				if in_grid(n3):
					wadj[n3.y * N + n3.x] = 1
	if hi.x < 0:
		return Vector2i(-1, -1)
	var best: Vector2i = Vector2i(-1, -1)
	var best_score: float = INF
	for x: int in range(maxi(0, lo.x - size), mini(N - size, hi.x + 1) + 1):
		for y: int in range(maxi(0, lo.y - size), mini(N - size, hi.y + 1) + 1):
			var ok: bool = true
			var road: bool = false
			var wa: bool = not coast
			var zs: int = 0
			for dx: int in size:
				for dy: int in size:
					var i: int = (y + dy) * N + x + dx
					if blocked[i] == 1:
						ok = false
						break
					if near[i] == 1:
						road = true
					if wadj[i] == 1:
						wa = true
				if not ok:
					break
			if not ok or not road or not wa:
				continue
			var pos: Vector2i = Vector2i(x, y)
			var dist: float = (Vector2(pos) + Vector2(size, size) * 0.5).distance_to(ctr)
			var score: float = (40.0 - dist) if dirty else dist   # kirleten ve tarlalar dışarı
			for t: Vector2i in footprint(pos, size):
				if p["zones"].has(t):
					zs += 1
			score += 3.0 * zs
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
	if o["kind"] == "b" and pdef(String(o["id"])).has("transit"):
		for ln: Dictionary in p.get("lines", []):
			(ln["stops"] as Array).erase(oid)
		p["lines"] = p.get("lines", []).filter(func(ln: Dictionary) -> bool: return (ln["stops"] as Array).size() >= 2)
		_rebuild_paths(p)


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
	if not EconomyManager.spend(owner_of(city_id), { "gold": ROAD_COST * todo.size() }):
		return "Yetersiz altın (%d gerekli)" % roundi(ROAD_COST * todo.size())
	for t: Vector2i in todo:
		_set_road(p, t)
	_rebuild_paths(p)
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
		if p.get("ruins", {}).erase(t):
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
		_rebuild_paths(p)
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
			var pols: Array = policies_at(p, o["pos"])
			o["pols"] = pols
			s["power_use"] += POWER_USE[lvl] * (0.8 if pols.has("power_saving") else 1.0)
			s["water_use"] += WATER_USE[lvl] * (0.8 if pols.has("water_saving") else 1.0)
			for pol_id: String in pols:
				s["policy_cost"] = float(s.get("policy_cost", 0.0)) + float(POLICIES[pol_id]["cost"])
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
					polluters.append([ctr, 4.0, IND_POLLUTION[lvl] * (0.5 if pols.has("green_industry") else 1.0)])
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
			var full: bool = (d.has("garbage_cap") and float(o.get("fill", 0.0)) >= float(d["garbage_cap"])) \
				or (d.has("death_cap") and float(o.get("fill", 0.0)) >= float(d["death_cap"]))
			if full:
				s["full_sites"] = int(s.get("full_sites", 0)) + 1
			else:
				providers.append([ctr, float(d.get("radius", 8.0)), String(d["service"])])
				s["garbage_cap"] = float(s.get("garbage_cap", 0.0)) + float(d.get("garbage_rate", 0.0))
				s["death_cap"] = float(s.get("death_cap", 0.0)) + float(d.get("death_rate", 0.0))
			if d.has("garbage_cap") or d.has("death_cap"):
				var key: String = "lf" if d.has("garbage_cap") else "cm"
				s[key + "_fill"] = float(s.get(key + "_fill", 0.0)) + float(o.get("fill", 0.0))
				s[key + "_cap"] = float(s.get(key + "_cap", 0.0)) + float(d.get("garbage_cap", d.get("death_cap", 0.0)))
		if float(d.get("pollution", 0.0)) > 0.0:
			polluters.append([ctr, float(d.get("radius", 5.0)), float(d["pollution"])])
	for st: Vector2i in p.get("spill", {}):
		polluters.append([Vector2(st) + Vector2(0.5, 0.5), 6.0, 0.7])
	s["upkeep"] += float(s.get("policy_cost", 0.0))
	s["industry"] += float(p.get("recycled", 0.0)) * 0.012
	if p["objs"].has(1) and p["objs"][1]["id"] == "townhall":
		# Belediyenin kendi çöp ve cenaze ekipleri: küçük, dolmayan kapasite.
		var th: Dictionary = p["objs"][1]
		var thc: Vector2 = Vector2(th["pos"]) + Vector2(th["size"], th["size"]) * 0.5
		providers.append([thc, TOWNHALL_RADIUS, "garbage"])
		providers.append([thc, TOWNHALL_RADIUS, "death"])
		s["garbage_cap"] = float(s.get("garbage_cap", 0.0)) + TOWNHALL_GARBAGE
		s["death_cap"] = float(s.get("death_cap", 0.0)) + TOWNHALL_DEATH
		s["power_sup"] += 4.0   # belediyenin küçük jeneratörü
		s["water_sup"] += 4.0
	var n_hw: int = 0
	for t: Vector2i in p["roads"]:
		if int(p["roads"][t]) == 3:
			n_hw += 1
	s["upkeep"] += (p["roads"].size() - n_hw) * ROAD_UPKEEP + n_hw * HIGHWAY_UPKEEP
	s["highway"] = n_hw
	s["hw_link"] = n_hw > 0 and _highway_linked(p)
	var cars_era: bool = TechManager.has(int(c["owner"]), PARKING_TECH)
	s["parking_need"] = cars_era
	var n_c_park: int = 0
	var power_ok: float = clampf(s["power_sup"] / maxf(0.01, s["power_use"]), 0.0, 1.0) if s["power_use"] > 0.0 else 1.0
	var water_ok: float = clampf(s["water_sup"] / maxf(0.01, s["water_use"]), 0.0, 1.0) if s["water_use"] > 0.0 else 1.0
	s["power_ok"] = power_ok
	s["water_ok"] = water_ok
	# Toplu taşıma: aktif hatların durakları kapsama sağlar.
	var stops: Array = []   # [center, radius, share, kind]
	var riders_cap: float = 0.0
	for ln: Dictionary in p.get("lines", []):
		var kind: String = ln["kind"]
		s["upkeep"] += LINE_KINDS[kind]["stop_upkeep"] * (ln["stops"] as Array).size()
		if not line_active(p, ln):
			continue
		for soid: int in ln["stops"]:
			var so: Dictionary = p["objs"][soid]
			var sc: Vector2 = Vector2(so["pos"]) + Vector2(so["size"], so["size"]) * 0.5
			stops.append([sc, float(pdef(String(so["id"])).get("radius", 5.0)), float(LINE_KINDS[kind]["share"]), kind])
	# Arazi değeri ve kapsama (bölge binaları için)
	var cov_count: Dictionary = { "police": 0, "fire": 0, "health": 0, "education": 0, "park": 0, "death": 0, "disaster": 0 }
	var g_cov: int = 0
	var g_prod: float = 0.0
	var d_prod: float = 0.0
	var trash_bad: int = 0
	var dead_bad: int = 0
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
		var tshare: float = 0.0
		var nlines: int = 0
		var on_rail: bool = false
		for st: Array in stops:
			if t.distance_to(st[0]) <= st[1]:
				tshare = maxf(tshare, st[2])
				nlines += 1
				on_rail = on_rail or st[3] == "rail"
		if nlines > 1:
			tshare = minf(0.75, tshare + 0.05 * (nlines - 1))
		var zp: Array = o.get("pols", [])
		if tshare > 0.0 and zp.has("free_transit"):
			tshare = minf(0.8, tshare + 0.1)
		o["ts"] = tshare
		o["rail"] = on_rail
		var noise: bool = false
		for dx: int in range(-2, 3):
			for dy: int in range(-2, 3):
				if int(p["roads"].get(Vector2i(o["pos"]) + Vector2i(dx, dy), 0)) == 3:
					noise = true
		if zp.has("heavy_traffic_ban"):
			noise = false
		o["noise"] = noise
		o["park"] = cov.has("parking")
		if o["id"] == "c" and cov.has("parking"):
			n_c_park += 1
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
		if tshare > 0.0:
			lv += 0.06 if o["id"] == "c" else 0.03
		if noise:
			lv -= 0.14 if o["id"] == "r" else 0.0
		if o["id"] == "c" and cars_era:
			lv += 0.05 if cov.has("parking") else -0.08
		if o["id"] != "r" and s["hw_link"]:
			lv += 0.04
		lv -= 0.25 * clampf(float(o.get("cong", 0.0)) - 0.8, 0.0, 1.0)
		# Çöp ve cenaze
		var lvl_z: int = int(o["level"])
		g_prod += float(GARBAGE[o["id"]][lvl_z]) * (0.6 if zp.has("recycling") else 1.0)
		if cov.has("garbage"):
			g_cov += 1
		if float(o.get("trash", 0.0)) >= TRASH_BAD:
			lv -= 0.12
			pol = minf(1.0, pol + 0.1)
			trash_bad += 1
		if o["id"] == "r":
			d_prod += DEATHS[lvl_z]
			if float(o.get("dead", 0.0)) >= DEAD_BAD:
				lv -= 0.18
				dead_bad += 1
			if zp.has("heavy_traffic_ban"):
				lv += 0.04
			if zp.has("high_rise_ban"):
				lv += 0.05
		lv *= 0.7 + 0.3 * minf(power_ok, water_ok)
		lv = clampf(lv, 0.0, 1.0)
		o["lv"] = lv
		o["pol"] = pol
		o["cov"] = cov.keys()
		lv_sum += lv
		if o["id"] == "r":
			for sv: String in cov:
				if cov_count.has(sv):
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
	s["parking"] = float(n_c_park) / maxf(1.0, s["n_c"])
	s["happiness"] = clampf(happy_sum / maxf(1.0, res_pop_w), 0.0, 1.0)
	s["garbage_prod"] = g_prod
	s["death_prod"] = d_prod
	s["garbage_cov"] = float(g_cov) / maxf(1.0, n_z)
	s["coverage"]["garbage"] = s["garbage_cov"]
	s["trash_bad"] = trash_bad
	s["dead_bad"] = dead_bad
	if int(p.get("epidemic", 0)) > 0:
		s["happiness"] = maxf(0.0, s["happiness"] - 0.15)
	# Havalimanı: mutluluğa ve nüfusa bağlı turizm/iş seyahati geliri
	var airports: int = 0
	for oid: int in p["objs"]:
		if p["objs"][oid]["id"] == "airport" and p["objs"][oid]["done"]:
			airports += 1
	s["airports"] = airports
	s["tourism"] = airports * (0.6 + 2.4 * s["happiness"]) * (0.6 + c["pop"] / 1000000.0)
	# Çalışanlar ve iş yerleri
	var workers: float = c["pop"] * 0.5
	var jobs: float = s["jobs_c"] + s["jobs_i"] + s["jobs_b"]
	var staff: float = clampf(workers / maxf(1.0, jobs), 0.0, 1.0)
	s["workers"] = workers
	s["jobs"] = jobs
	s["staff"] = staff
	_traffic(p, s)
	var util: float = (0.6 + 0.4 * power_ok) * (0.8 + 0.2 * water_ok) * staff
	util *= 1.0 - 0.35 * clampf(s["traffic"] - 0.7, 0.0, 1.0)   # sıkışık trafik iş gücünü yavaşlatır
	var trade: float = 1.1 if s["hw_link"] else 1.0   # şehir dışına bağlı otoyol: bölgesel ticaret
	for oid: int in p["objs"]:
		var o: Dictionary = p["objs"][oid]
		if o["kind"] != "z":
			continue
		var lvl: int = int(o["level"])
		var op: Array = o.get("pols", [])
		if o["id"] == "c":
			s["gold"] += COM_GOLD[lvl] * (0.7 + 0.6 * float(o["lv"])) * util * trade * (1.15 if op.has("tourism") else 1.0)
		elif o["id"] == "i":
			s["industry"] += IND_OUT[lvl] * util * trade * (0.85 if op.has("heavy_traffic_ban") else 1.0) * (0.9 if op.has("green_industry") else 1.0)
	# Talep (−1..1)
	var pop: float = c["pop"]
	s["demand_r"] = clampf((pop / maxf(1.0, s["housing"]) - 0.8) * 2.5 + (jobs - workers) / maxf(1.0, workers) * 0.6, -1.0, 1.0)
	s["demand_c"] = clampf((pop * 0.12 - s["jobs_c"]) / maxf(1.0, pop * 0.12) + 0.15 * s["airports"], -1.0, 1.0)
	s["gold"] += s["tourism"]
	s["demand_i"] = clampf((pop * 0.2 - s["jobs_i"]) / maxf(1.0, pop * 0.2) + 0.15 + (0.1 if s["hw_link"] else 0.0), -1.0, 1.0)
	# İstikrara etkisi
	var stab: float = clampf((s["happiness"] - 0.45) * 22.0, -8.0, 8.0)
	stab -= clampf(s["traffic"] - 0.9, 0.0, 1.0) * 4.0
	if power_ok < 0.9:
		stab -= (1.0 - power_ok) * 8.0
	if water_ok < 0.9:
		stab -= (1.0 - water_ok) * 8.0
	stab -= clampf(float(trash_bad + dead_bad) / maxf(1.0, n_z) * 10.0, 0.0, 4.0)
	if int(p.get("epidemic", 0)) > 0:
		stab -= 3.0
	if int(p.get("shock", 0)) > 0:
		stab -= 3.0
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
	var u: float = 0.0
	for cid: int in plans:
		if has_plan(cid) and owner_of(cid) == f:
			u += float(stats(cid).get("upkeep", 0.0))
	return u


func _on_month(_y: int, m: int) -> void:
	for cid: int in plans.keys():
		if has_plan(cid):
			var mine: bool = is_mine(cid)
			# Oyuncu şehirleri her ay; yapay zekâ şehirleri 2 ayda bir (sırayla) büyür.
			if mine or (cid + m) % 2 == 0:
				_grow(cid)
			# Belediye kararları: yapay zekâ ve otomatik belediyeli oyuncu şehirleri, 3 ayda bir (sırayla).
			if (not mine or is_auto(cid)) and (cid + m) % 3 == 0:
				CityAI.manage(cid)


## Talebe göre boş bölgelere bina koy; koşullar uygunsa seviye atlat; kötüyse terk et.
func _grow(city_id: int) -> void:
	var p: Dictionary = plans[city_id]
	if p["stats"].is_empty():
		recompute(city_id)
	var s: Dictionary = p["stats"]
	var era: int = TechManager.get_era_index()
	var changed: bool = _services_month(city_id, p, s)
	changed = _disasters(city_id, p, s) or changed
	# Yeni binalar
	var empty: Dictionary = { "r": [], "c": [], "i": [] }
	var ruins: Dictionary = p.get("ruins", {})
	for t: Vector2i in p["zones"]:
		if not p["occ"].has(t) and not ruins.has(t) and _near_road(p, t):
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
		if int(o["level"]) >= 2 and (o.get("pols", []) as Array).has("high_rise_ban"):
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


# --- Ulaşım: trafik ve toplu taşıma -------------------------------------------------------

## Bölge binalarının araç yolculuklarını yakın yollara dağıtır; yol başına sıkışıklık (yük / kapasite).
func _traffic(p: Dictionary, s: Dictionary) -> void:
	var rload: Dictionary = {}
	var sig: int = p["roads"].hash()
	var key: int = _plan_key(p)
	var cache: Dictionary = _bfs_cache.get(key, {})
	if int(cache.get("sig", -1)) != sig:
		cache = { "sig": sig, "v": {} }
		_bfs_cache[key] = cache
	var vcache: Dictionary = cache["v"]
	var trips_total: float = 0.0
	var transit_total: float = 0.0
	for oid: int in p["objs"]:
		var o: Dictionary = p["objs"][oid]
		if o["kind"] != "z":
			continue
		var lvl: int = int(o["level"])
		var trips: float
		var freight: float = 0.0
		match String(o["id"]):
			"r":
				trips = HOUSING[lvl] / 1000.0
			"c":
				trips = JOBS["c"][lvl] / 1000.0 * 0.8
			_:
				trips = JOBS["i"][lvl] / 1000.0 * 0.5
				freight = trips * (0.4 if o.get("rail", false) else 0.8)   # yük treni kamyonları azaltır
		var ts: float = float(o.get("ts", 0.0))
		trips_total += trips
		transit_total += trips * ts
		var cars: float = trips * (1.0 - ts) + freight
		if o["id"] == "c" and s.get("parking_need", false) and not o.get("park", false):
			cars *= 1.3   # park yeri arayan araçlar
		if cars <= 0.0:
			continue
		# Yakın yollar üzerinden BFS ile yayılım (yolculuk uzunluğu ~5 kare).
		var start: Array[Vector2i] = []
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if p["roads"].has(o["pos"] + d) and int(p["roads"][o["pos"] + d]) != 3:
				start.append(o["pos"] + d)
		if start.is_empty():
			continue
		var visits: Array = vcache.get(o["pos"], [])
		if visits.is_empty():
			visits = _spread(p, start)
			vcache[o["pos"]] = visits
		for v: Array in visits:
			rload[v[0]] = float(rload.get(v[0], 0.0)) + cars * v[1]
	var cong: Dictionary = {}
	var csum: float = 0.0
	var lsum: float = 0.0
	for t: Vector2i in rload:
		var c: float = rload[t] / ROAD_CAP[clampi(int(p["roads"].get(t, 1)), 1, 3)]
		cong[t] = c
		csum += minf(c, 2.0) * rload[t]
		lsum += rload[t]
	# Otoyoldan geçen bölgesel (şehir dışı) trafik: ortalamaya katılmaz, yalnız akış olarak görünür.
	for t: Vector2i in p["roads"]:
		if int(p["roads"][t]) == 3:
			cong[t] = float(cong.get(t, 0.0)) + 0.18
	p["traffic"] = cong
	s["traffic"] = csum / maxf(1.0, lsum)
	s["transit_share"] = transit_total / maxf(1.0, trips_total)
	s["riders"] = transit_total * 1000.0
	var jammed: int = 0
	for t: Vector2i in cong:
		if cong[t] > 1.0:
			jammed += 1
	s["jammed"] = jammed
	# Bina başına yerel sıkışıklık (bir sonraki hesapta arazi değerine yansır).
	for oid: int in p["objs"]:
		var o: Dictionary = p["objs"][oid]
		if o["kind"] != "z":
			continue
		var m: float = 0.0
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			m = maxf(m, float(cong.get(o["pos"] + d, 0.0)))
		o["cong"] = m


## Bir binanın yolculuklarının yollara dağılımı: BFS (derinlik 6, her adımda ×0.7), toplamı 5'e normalize.
func _spread(p: Dictionary, start: Array[Vector2i]) -> Array:
	var seen: Dictionary = {}
	var frontier: Array[Vector2i] = start
	var w: float = 1.0
	var visits: Array = []
	for depth: int in 6:
		var nxt: Array[Vector2i] = []
		for t: Vector2i in frontier:
			if seen.has(t):
				continue
			seen[t] = true
			visits.append([t, w * (3.0 if int(p["roads"][t]) == 3 else 1.0)])   # otoyol uzun yolculukları çeker
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if p["roads"].has(t + d) and not seen.has(t + d):
					nxt.append(t + d)
		frontier = nxt
		w *= 0.7
	var wsum: float = 0.0
	for v: Array in visits:
		wsum += v[1]
	for v: Array in visits:
		v[1] = 5.0 * v[1] / wsum
	return visits


func _plan_key(p: Dictionary) -> int:
	for cid: int in plans:
		if is_same(plans[cid], p):
			return cid
	return -1


## Bulvara çevir: sokakları geniş yola yükseltir (kare başı 6 altın).
func upgrade_roads(city_id: int, tiles: Array[Vector2i]) -> String:
	if not TechManager.has(owner_of(city_id), AVENUE_TECH):
		return "Teknoloji: İçten Yanmalı Motor gerekli"
	var p: Dictionary = plans[city_id]
	var todo: Array[Vector2i] = []
	for t: Vector2i in tiles:
		if p["roads"].has(t) and int(p["roads"][t]) < 2:
			todo.append(t)
	if todo.is_empty():
		return "Yükseltilecek sokak yok (önce yol çiz)"
	if not EconomyManager.spend(owner_of(city_id), { "gold": AVENUE_COST * todo.size() }):
		return "Yetersiz altın (%d gerekli)" % roundi(AVENUE_COST * todo.size())
	for t: Vector2i in todo:
		p["roads"][t] = 2
	_changed(city_id)
	return ""


## Otoyol: boş karelere ya da mevcut yollara yapılır (kare başı 16 altın, Lojistik).
func build_highway(city_id: int, tiles: Array[Vector2i]) -> String:
	if not TechManager.has(owner_of(city_id), HIGHWAY_TECH):
		return "Teknoloji: Lojistik gerekli"
	var p: Dictionary = plans[city_id]
	var todo: Array[Vector2i] = []
	for t: Vector2i in tiles:
		if in_grid(t) and not p["occ"].has(t) and not p["water"].has(t) and int(p["roads"].get(t, 0)) != 3:
			todo.append(t)
	if todo.is_empty():
		return "Otoyol yapılacak uygun kare yok"
	if not EconomyManager.spend(owner_of(city_id), { "gold": HIGHWAY_COST * todo.size() }):
		return "Yetersiz altın (%d gerekli)" % roundi(HIGHWAY_COST * todo.size())
	for t: Vector2i in todo:
		p["roads"][t] = 3
		p["zones"].erase(t)
	_rebuild_paths(p)
	_changed(city_id)
	return ""


func highway_cost(city_id: int, tiles: Array[Vector2i]) -> int:
	var p: Dictionary = plans[city_id]
	var n: int = 0
	for t: Vector2i in tiles:
		if in_grid(t) and not p["occ"].has(t) and not p["water"].has(t) and int(p["roads"].get(t, 0)) != 3:
			n += 1
	return n


## Harita kenarına ulaşan ve en az bir sokağa bağlanan otoyol ağı var mı (bölgesel bağlantı)?
func _highway_linked(p: Dictionary) -> bool:
	var seen: Dictionary = {}
	for t0: Vector2i in p["roads"]:
		if int(p["roads"][t0]) != 3 or seen.has(t0):
			continue
		var edge: bool = false
		var ramp: bool = false
		var q: Array[Vector2i] = [t0]
		seen[t0] = true
		while not q.is_empty():
			var t: Vector2i = q.pop_back()
			if t.x == 0 or t.y == 0 or t.x == N - 1 or t.y == N - 1:
				edge = true
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = t + d
				if not p["roads"].has(n):
					continue
				if int(p["roads"][n]) == 3:
					if not seen.has(n):
						seen[n] = true
						q.append(n)
				else:
					ramp = true
		if edge and ramp:
			return true
	return false


static func line_name(kind: String) -> String:
	var d: Dictionary = LINE_KINDS[kind]
	return String(d["name_late"]) if TechManager.get_era_index() >= 1 else String(d["name"])


func stop_kind(p: Dictionary, oid: int) -> String:
	var o: Dictionary = p["objs"].get(oid, {})
	if o.is_empty() or o["kind"] != "b":
		return ""
	return String(pdef(String(o["id"])).get("transit", ""))


## Hat çalışıyor mu: duraklar bitmiş olmalı; yüzey hatları için şehirde depo olmalı; yolu kesintisiz olmalı.
func line_active(p: Dictionary, ln: Dictionary) -> bool:
	if (ln["stops"] as Array).size() < 2:
		return false
	for oid: int in ln["stops"]:
		if not p["objs"].has(oid) or not p["objs"][oid]["done"]:
			return false
	if ln["kind"] == "ferry" and not ln.get("connected", true):
		return false
	if ln["kind"] == "tram":
		if not ln.get("connected", true):
			return false
		var depot: bool = false
		for oid: int in p["objs"]:
			if p["objs"][oid]["id"] == "transit_depot" and p["objs"][oid]["done"]:
				depot = true
				break
		if not depot:
			return false
	return true


## Hat sorununu açıklar ("" = çalışıyor).
func line_problem(city_id: int, ln: Dictionary) -> String:
	var p: Dictionary = plans[city_id]
	for oid: int in ln["stops"]:
		if p["objs"].has(oid) and not p["objs"][oid]["done"]:
			return "Duraklar inşa ediliyor"
	if ln["kind"] == "ferry" and not ln.get("connected", true):
		return "İskeleler arasında deniz yolu yok"
	if ln["kind"] == "tram":
		if not ln.get("connected", true):
			return "Duraklar arasında yol bağlantısı yok"
		if not line_active(p, ln):
			return "Toplu taşıma deposu gerekli"
	return ""


func add_line(city_id: int, kind: String, stops: Array) -> String:
	var p: Dictionary = plans[city_id]
	if not p.has("lines"):
		p["lines"] = []
	if stops.size() < 2:
		return "Hat için en az 2 durak seç"
	for oid: int in stops:
		if stop_kind(p, oid) != kind:
			return "Tüm duraklar aynı türde olmalı"
	var used: Array = []
	for ln: Dictionary in p["lines"]:
		used.append(int(ln["color"]))
	var col: int = 0
	while used.has(col) and col < LINE_COLORS.size() - 1:
		col += 1
	var n: int = 1
	for ln: Dictionary in p["lines"]:
		if ln["kind"] == kind:
			n += 1
	p["lines"].append({ "kind": kind, "stops": stops.duplicate(), "color": col, "name": "%s %d" % [line_name(kind), n], "path": [] })
	_rebuild_paths(p)
	_changed(city_id)
	return ""


func remove_line(city_id: int, idx: int) -> void:
	var p: Dictionary = plans[city_id]
	if idx >= 0 and idx < p.get("lines", []).size():
		p["lines"].remove_at(idx)
		_changed(city_id)


## Hat güzergâhları: tramvay yollar üzerinden (BFS), metro ve tren düz hatlar halinde.
func _rebuild_paths(p: Dictionary) -> void:
	for ln: Dictionary in p.get("lines", []):
		var pts: Array = []
		var ok: bool = true
		var st: Array = ln["stops"]
		for i: int in st.size():
			if not p["objs"].has(st[i]):
				ok = false
				continue
			var o: Dictionary = p["objs"][st[i]]
			var ctr: Vector2 = Vector2(o["pos"]) + Vector2(o["size"], o["size"]) * 0.5
			if ln["kind"] != "tram" and ln["kind"] != "ferry":
				pts.append(ctr)
				continue
			if i == 0:
				pts.append(ctr)
				continue
			var prev: Dictionary = p["objs"].get(st[i - 1], {})
			if prev.is_empty():
				continue
			var path: Array[Vector2i] = _road_route(p, prev, o) if ln["kind"] == "tram" else _water_route(p, prev, o)
			if path.is_empty():
				ok = false
				pts.append(ctr)
				continue
			for t: Vector2i in path:
				pts.append(Vector2(t) + Vector2(0.5, 0.5))
			pts.append(ctr)
		ln["path"] = pts
		ln["connected"] = ok


func _adj_roads(p: Dictionary, o: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for t: Vector2i in footprint(o["pos"], int(o["size"])):
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if p["roads"].has(t + d) and int(p["roads"][t + d]) != 3 and not out.has(t + d):
				out.append(t + d)
	return out


func _road_route(p: Dictionary, a: Dictionary, b: Dictionary) -> Array[Vector2i]:
	var goals: Array[Vector2i] = _adj_roads(p, b)
	var start: Array[Vector2i] = _adj_roads(p, a)
	if goals.is_empty() or start.is_empty():
		return []
	var prev: Dictionary = {}
	var q: Array[Vector2i] = []
	for t: Vector2i in start:
		prev[t] = t
		q.append(t)
	var head: int = 0
	var found: Vector2i = Vector2i(-1, -1)
	while head < q.size():
		var t: Vector2i = q[head]
		head += 1
		if goals.has(t):
			found = t
			break
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = t + d
			if p["roads"].has(n) and not prev.has(n):
				prev[n] = t
				q.append(n)
	if found.x < 0:
		return []
	var path: Array[Vector2i] = [found]
	while prev[path[0]] != path[0]:
		path.push_front(prev[path[0]])
	return path


func has_building(city_id: int, bid: String) -> bool:
	var p: Dictionary = plans.get(city_id, {})
	for oid: int in p.get("objs", {}):
		if p["objs"][oid]["id"] == bid:
			return true
	return false


## Vapur rotası: iskelelerin yakınındaki su karelerinden deniz üzerinden BFS (8 yön).
func _water_route(p: Dictionary, a: Dictionary, b: Dictionary) -> Array[Vector2i]:
	var near: Callable = func(o: Dictionary) -> Array[Vector2i]:
		var out: Array[Vector2i] = []
		for t: Vector2i in footprint(o["pos"], int(o["size"])):
			for dx: int in range(-2, 3):
				for dy: int in range(-2, 3):
					var q: Vector2i = t + Vector2i(dx, dy)
					if p["water"].has(q) and not out.has(q):
						out.append(q)
		return out
	var start: Array[Vector2i] = near.call(a)
	var goals: Array[Vector2i] = near.call(b)
	if start.is_empty() or goals.is_empty():
		return []
	# Dijkstra: kıyıya bitişik su kareleri pahalı (vapur açıktan gitsin).
	var dist: Dictionary = {}
	var prev: Dictionary = {}
	var open: Dictionary = {}
	for t: Vector2i in start:
		dist[t] = 0.0
		prev[t] = t
		open[t] = true
	var found: Vector2i = Vector2i(-1, -1)
	while not open.is_empty():
		var t: Vector2i = Vector2i(-1, -1)
		var best: float = INF
		for k: Vector2i in open:
			if dist[k] < best:
				best = dist[k]
				t = k
		open.erase(t)
		if goals.has(t):
			found = t
			break
		for dx: int in range(-1, 2):
			for dy: int in range(-1, 2):
				var n: Vector2i = t + Vector2i(dx, dy)
				if (dx == 0 and dy == 0) or not p["water"].has(n):
					continue
				var shore: float = 0.0
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(2, 0), Vector2i(0, 2), Vector2i(-2, 0), Vector2i(0, -2)]:
					if in_grid(n + d) and not p["water"].has(n + d):
						shore += 1.0
				var nd: float = best + (1.41 if dx != 0 and dy != 0 else 1.0) + shore * 0.8
				if nd < float(dist.get(n, INF)):
					dist[n] = nd
					prev[n] = t
					open[n] = true
	if found.x < 0:
		return []
	var path: Array[Vector2i] = [found]
	while prev[path[0]] != path[0]:
		path.push_front(prev[path[0]])
	# Kıyıdan biraz açığa al (her ikinci kare yeterli, çizgi yumuşasın)
	var out2: Array[Vector2i] = []
	for i: int in path.size():
		if i % 2 == 0 or i == path.size() - 1:
			out2.append(path[i])
	return out2


# --- Semtler ve politikalar ----------------------------------------------------------------

func districts(city_id: int) -> Array:
	var p: Dictionary = plans.get(city_id, {})
	if not p.has("districts"):
		p["districts"] = []
		p["dmap"] = {}
	return p.get("districts", [])


func policies_at(p: Dictionary, t: Vector2i) -> Array:
	var idx: int = int(p.get("dmap", {}).get(t, -1))
	if idx < 0 or idx >= p.get("districts", []).size():
		return []
	return p["districts"][idx]["policies"]


func district_at(city_id: int, t: Vector2i) -> int:
	return int(plans.get(city_id, {}).get("dmap", {}).get(t, -1))


func add_district(city_id: int) -> int:
	var ds: Array = districts(city_id)
	if ds.size() >= DISTRICT_MAX:
		return -1
	var used: Array = ds.map(func(d: Dictionary) -> String: return String(d["name"]))
	var nm: String = ""
	for n: String in DISTRICT_NAMES:
		if not used.has(n):
			nm = n
			break
	if nm == "":
		nm = "Semt %d" % (ds.size() + 1)
	var used_c: Array = ds.map(func(d: Dictionary) -> int: return int(d["color"]))
	var ci: int = 0
	while used_c.has(ci) and ci < DISTRICT_COLORS.size() - 1:
		ci += 1
	ds.append({ "name": nm, "color": ci, "policies": [] })
	return ds.size() - 1


func remove_district(city_id: int, idx: int) -> void:
	var p: Dictionary = plans.get(city_id, {})
	var ds: Array = districts(city_id)
	if idx < 0 or idx >= ds.size():
		return
	ds.remove_at(idx)
	var dm: Dictionary = p["dmap"]
	for t: Vector2i in dm.keys():
		var v: int = int(dm[t])
		if v == idx:
			dm.erase(t)
		elif v > idx:
			dm[t] = v - 1
	_changed(city_id)


func rename_district(city_id: int, idx: int, nm: String) -> void:
	var ds: Array = districts(city_id)
	if idx >= 0 and idx < ds.size() and nm.strip_edges() != "":
		ds[idx]["name"] = nm.strip_edges().left(24)


func paint_district(city_id: int, tiles: Array[Vector2i], idx: int) -> int:
	var p: Dictionary = plans.get(city_id, {})
	if p.is_empty():
		return 0
	districts(city_id)
	var dm: Dictionary = p["dmap"]
	var n: int = 0
	for t: Vector2i in tiles:
		if not in_grid(t) or p["water"].has(t):
			continue
		if idx < 0:
			if dm.erase(t):
				n += 1
		elif int(dm.get(t, -1)) != idx:
			dm[t] = idx
			n += 1
	if n > 0:
		_changed(city_id)
	return n


func policy_unlocked(city_id: int, pol: String) -> bool:
	var tech: String = String(POLICIES[pol]["tech"])
	return tech == "" or TechManager.has(owner_of(city_id), tech)


func set_policy(city_id: int, idx: int, pol: String, on: bool) -> String:
	var ds: Array = districts(city_id)
	if idx < 0 or idx >= ds.size() or not POLICIES.has(pol):
		return "Geçersiz semt"
	if on and not policy_unlocked(city_id, pol):
		return "Teknoloji gerekli"
	var pl: Array = ds[idx]["policies"]
	if on and not pl.has(pol):
		pl.append(pol)
	elif not on:
		pl.erase(pol)
	_changed(city_id)
	return ""


## Semt özeti: kare, bölge binası, nüfus payı, ortalama arazi değeri, politika maliyeti.
func district_info(city_id: int, idx: int) -> Dictionary:
	var p: Dictionary = plans.get(city_id, {})
	var out: Dictionary = { "tiles": 0, "buildings": 0, "housing": 0.0, "lv": 0.0, "cost": 0.0, "trash": 0 }
	if p.is_empty():
		return out
	for t: Vector2i in p.get("dmap", {}):
		if int(p["dmap"][t]) == idx:
			out["tiles"] += 1
	var lv: float = 0.0
	for oid: int in p["objs"]:
		var o: Dictionary = p["objs"][oid]
		if o["kind"] != "z" or int(p.get("dmap", {}).get(o["pos"], -1)) != idx:
			continue
		out["buildings"] += 1
		lv += float(o.get("lv", 0.0))
		if o["id"] == "r":
			out["housing"] += HOUSING[int(o["level"])]
		if float(o.get("trash", 0.0)) >= TRASH_BAD:
			out["trash"] += 1
		for pol: String in o.get("pols", []):
			out["cost"] += float(POLICIES[pol]["cost"])
	out["lv"] = lv / maxf(1.0, out["buildings"])
	return out


## Semtin ekrandaki etiket konumu (karelerin ağırlık merkezi).
func district_centers(city_id: int) -> Dictionary:
	var p: Dictionary = plans.get(city_id, {})
	var sums: Dictionary = {}
	for t: Vector2i in p.get("dmap", {}):
		var i: int = int(p["dmap"][t])
		if not sums.has(i):
			sums[i] = [Vector2.ZERO, 0]
		sums[i][0] += Vector2(t) + Vector2(0.5, 0.5)
		sums[i][1] += 1
	var out: Dictionary = {}
	for i: int in sums:
		out[i] = sums[i][0] / float(sums[i][1])
	return out


# --- Çöp ve cenaze hizmetleri ----------------------------------------------------------------

## Aylık toplama: kapsanan binaların çöpü/cenazesi kapasite oranında toplanır, kalan birikir.
## Depolama alanları ve mezarlıklar dolar; geri dönüşüm sanayi üretir.
func _services_month(city_id: int, p: Dictionary, s: Dictionary) -> bool:
	var mine: bool = is_mine(city_id)
	var sites_g: Array = []   # [o, rate, cap(0 = dolmaz), recycle]
	var sites_d: Array = []
	var cap_g: float = 0.0
	var cap_d: float = 0.0
	for oid: int in p["objs"]:
		var o: Dictionary = p["objs"][oid]
		if o["kind"] != "b" or not o["done"]:
			continue
		var d: Dictionary = pdef(String(o["id"]))
		if d.has("garbage_rate"):
			var gc: float = float(d.get("garbage_cap", 0.0))
			if gc <= 0.0 or float(o.get("fill", 0.0)) < gc:
				sites_g.append([o, float(d["garbage_rate"]), gc, d.get("recycle", false)])
				cap_g += float(d["garbage_rate"])
		if d.has("death_rate"):
			var dc: float = float(d.get("death_cap", 0.0))
			if dc <= 0.0 or float(o.get("fill", 0.0)) < dc:
				sites_d.append([o, float(d["death_rate"]), dc, false])
				cap_d += float(d["death_rate"])
	if p["objs"].has(1) and p["objs"][1]["id"] == "townhall":
		cap_g += TOWNHALL_GARBAGE
		cap_d += TOWNHALL_DEATH
	var req_g: float = 0.0
	var req_d: float = 0.0
	var covered: Array = []
	for oid: int in p["objs"]:
		var o: Dictionary = p["objs"][oid]
		if o["kind"] != "z":
			continue
		var lvl: int = int(o["level"])
		var cov: Array = o.get("cov", [])
		var gp: float = float(GARBAGE[o["id"]][lvl]) * (0.6 if (o.get("pols", []) as Array).has("recycling") else 1.0)
		var dp: float = DEATHS[lvl] if o["id"] == "r" else 0.0
		o["_gp"] = gp + float(o.get("trash", 0.0))
		o["_dp"] = dp + float(o.get("dead", 0.0))
		if cov.has("garbage") and cap_g > 0.0:
			req_g += o["_gp"]
		else:
			o["trash"] = minf(20.0, float(o.get("trash", 0.0)) + gp * 0.6)   # sokakta birikir, bir kısmı kendiliğinden dağılır
		if dp > 0.0:
			if cov.has("death") and cap_d > 0.0:
				req_d += o["_dp"]
			else:
				o["dead"] = minf(10.0, float(o.get("dead", 0.0)) + dp)
		covered.append(o)
	var rg: float = clampf(cap_g / maxf(0.01, req_g), 0.0, 1.0)
	var rd: float = clampf(cap_d / maxf(0.01, req_d), 0.0, 1.0)
	for o: Dictionary in covered:
		var cov: Array = o.get("cov", [])
		if cov.has("garbage") and cap_g > 0.0:
			o["trash"] = minf(20.0, float(o["_gp"]) * (1.0 - rg))
		if cov.has("death") and cap_d > 0.0 and o["id"] == "r":
			o["dead"] = minf(10.0, float(o["_dp"]) * (1.0 - rd))
		o.erase("_gp")
		o.erase("_dp")
	var used_g: float = minf(cap_g, req_g)
	var used_d: float = minf(cap_d, req_d)
	var recycled: float = 0.0
	var filled: Array = []
	for st: Array in sites_g:
		var share: float = used_g * st[1] / maxf(0.01, cap_g)
		if st[3]:
			recycled += share
		if float(st[2]) > 0.0:
			var before: float = float(st[0].get("fill", 0.0))
			st[0]["fill"] = minf(float(st[2]), before + share)
			if before < float(st[2]) and float(st[0]["fill"]) >= float(st[2]):
				filled.append(st[0])
	for st: Array in sites_d:
		if float(st[2]) > 0.0:
			var before2: float = float(st[0].get("fill", 0.0))
			st[0]["fill"] = minf(float(st[2]), before2 + used_d * st[1] / maxf(0.01, cap_d))
			if before2 < float(st[2]) and float(st[0]["fill"]) >= float(st[2]):
				filled.append(st[0])
	p["recycled"] = recycled
	if mine:
		var cname: String = EconomyManager.cities[city_id]["name"]
		for o: Dictionary in filled:
			GameManager.notify("%s: %s doldu! Yenisini kur ya da yakma tesisine / krematoryuma geç." % [cname,
				GameManager.buildings[o["id"]]["name"]], "warn")
	return true


func landfill_fill(o: Dictionary) -> float:
	var d: Dictionary = pdef(String(o["id"]))
	var cap: float = float(d.get("garbage_cap", d.get("death_cap", 0.0)))
	return float(o.get("fill", 0.0)) / cap if cap > 0.0 else 0.0


# --- Afetler ----------------------------------------------------------------------------------

func _zone_objs(p: Dictionary, kind: String = "") -> Array:
	var out: Array = []
	for oid: int in p["objs"]:
		var o: Dictionary = p["objs"][oid]
		if o["kind"] == "z" and (kind == "" or o["id"] == kind):
			out.append(oid)
	return out


## Bina yıkılır, yerinde birkaç ay enkaz kalır (bölgeleme korunur; enkaz kalkınca yeniden yapılaşır).
func _ruin(p: Dictionary, oid: int, months: int) -> void:
	var o: Dictionary = p["objs"].get(oid, {})
	if o.is_empty():
		return
	for t: Vector2i in footprint(o["pos"], int(o["size"])):
		p["ruins"][t] = months
	_remove_obj(p, oid)


func _shielded(o: Dictionary) -> bool:
	return (o.get("cov", []) as Array).has("disaster")


## Aylık afet zarı. Hizmet kapsaması, semt politikaları ve afet merkezi riski ve hasarı belirler.
func _disasters(city_id: int, p: Dictionary, s: Dictionary) -> bool:
	for k: String in ["ruins", "fires", "flood", "spill"]:
		if not p.has(k):
			p[k] = {}
		var dct: Dictionary = p[k]
		for t: Vector2i in dct.keys():
			dct[t] = int(dct[t]) - 1
			if int(dct[t]) <= 0:
				dct.erase(t)
	var changed: bool = false
	var c: Dictionary = EconomyManager.cities[city_id]
	if int(p.get("epidemic", 0)) > 0:
		p["epidemic"] = int(p["epidemic"]) - 1
		c["pop"] = c["pop"] * 0.99
		changed = true
	if int(p.get("shock", 0)) > 0:
		p["shock"] = int(p["shock"]) - 1
	var zs: Array = _zone_objs(p)
	if zs.size() < 6:
		return changed
	var cov: Dictionary = s.get("coverage", {})
	var m: int = GameManager.get_month() + 1
	# Yangın
	var fire_risk: float = 0.015 + 0.06 * (1.0 - float(cov.get("fire", 0.0)))
	if _rng.randf() < fire_risk:
		var oid: int = zs[_rng.randi() % zs.size()]
		var o: Dictionary = p["objs"][oid]
		var pols: Array = o.get("pols", [])
		if not (pols.has("smoke_detectors") and _rng.randf() < 0.5):
			var burned: Array = [oid]
			var covered: bool = (o.get("cov", []) as Array).has("fire")
			var spread: int = 0 if covered else (2 if _shielded(o) else 5)
			if not covered or _rng.randf() < 0.5:
				for oid2: int in zs:
					if spread <= 0:
						break
					if oid2 == oid or not p["objs"].has(oid2):
						continue
					if Vector2(p["objs"][oid2]["pos"]).distance_to(Vector2(o["pos"])) <= 1.6:
						burned.append(oid2)
						spread -= 1
				for b: int in burned:
					var bt: Vector2i = p["objs"][b]["pos"]
					p["fires"][bt] = 1
					_ruin(p, b, 3)
				_report(city_id, p, "fire", o["pos"], "%d bina yandı%s" % [burned.size(), "" if covered else " — itfaiye kapsaması yok!"])
			else:
				p["fires"][o["pos"]] = 1
				_report(city_id, p, "fire", o["pos"], "itfaiye yangını büyümeden söndürdü")
			changed = true
	# Deprem (nadir)
	if _rng.randf() < 0.0025:
		var n: int = 0
		for oid: int in zs:
			var o: Dictionary = p["objs"].get(oid, {})
			if o.is_empty():
				continue
			var ch: float = 0.18 * (0.5 if _shielded(o) else 1.0)
			if _rng.randf() < ch:
				n += 1
				if int(o["level"]) > 1:
					o["level"] = int(o["level"]) - 1
				else:
					_ruin(p, oid, 4)
		c["pop"] = c["pop"] * 0.996
		p["shock"] = 3
		_report(city_id, p, "earthquake", Vector2i(N / 2, N / 2), "%d bina hasar gördü" % n)
		changed = true
	# Sel (kıyı şehirleri, ilkbaharda iki kat)
	if not p["water"].is_empty() and _rng.randf() < 0.004 * (2.0 if m >= 3 and m <= 5 else 1.0):
		var n2: int = 0
		var center: Vector2i = Vector2i(-1, -1)
		for oid: int in zs:
			var o: Dictionary = p["objs"].get(oid, {})
			if o.is_empty():
				continue
			var near: bool = false
			for dx: int in range(-2, 3):
				for dy: int in range(-2, 3):
					if p["water"].has(Vector2i(o["pos"]) + Vector2i(dx, dy)):
						near = true
			if not near:
				continue
			for dx2: int in range(-1, 2):
				for dy2: int in range(-1, 2):
					var ft: Vector2i = Vector2i(o["pos"]) + Vector2i(dx2, dy2)
					if in_grid(ft) and not p["water"].has(ft):
						p["flood"][ft] = 2
			if _rng.randf() < (0.25 if _shielded(o) else 0.5):
				n2 += 1
				center = o["pos"]
				if int(o["level"]) > 1:
					o["level"] = int(o["level"]) - 1
				else:
					_ruin(p, oid, 2)
		if not p["flood"].is_empty():
			if center == Vector2i(-1, -1):
				center = p["flood"].keys()[0]
			_report(city_id, p, "flood", center, "%d kıyı binası su altında kaldı" % n2)
			changed = true
	# Salgın: sağlık kapsaması düşük, kaldırılmayan cenaze ve çöp riski artırır.
	if int(p.get("epidemic", 0)) == 0:
		var ep: float = 0.002 + 0.008 * (1.0 - float(cov.get("health", 0.0))) \
			+ clampf(0.04 * float(int(s.get("dead_bad", 0)) + int(s.get("trash_bad", 0)) * 0.5) / maxf(1.0, zs.size()), 0.0, 0.015)
		if _rng.randf() < ep:
			p["epidemic"] = 2 if float(cov.get("disaster", 0.0)) >= 0.5 or float(cov.get("health", 0.0)) >= 0.7 else 4
			_report(city_id, p, "epidemic", Vector2i(N / 2, N / 2), "%d ay sürecek; nüfus ve mutluluk düşüyor" % int(p["epidemic"]))
			changed = true
	# Endüstriyel kaza
	var inds: Array = _zone_objs(p, "i")
	if not inds.is_empty():
		var oid3: int = inds[_rng.randi() % inds.size()]
		var o3: Dictionary = p["objs"][oid3]
		var risk: float = 0.004 * float(o3["level"]) * (0.5 if (o3.get("pols", []) as Array).has("green_industry") else 1.0)
		if _rng.randf() < risk:
			var at: Vector2i = o3["pos"]
			p["spill"][at] = 2 if _shielded(o3) else 4
			p["fires"][at] = 1
			_ruin(p, oid3, 3)
			_report(city_id, p, "accident", at, "kimyasal sızıntı çevreyi kirletiyor")
			changed = true
	return changed


func _report(city_id: int, p: Dictionary, kind: String, at: Vector2i, detail: String) -> void:
	var dl: Array = p.get("dlog", [])
	dl.append({ "kind": kind, "date": GameManager.get_date_string(), "text": detail, "at": at })
	p["dlog"] = dl.slice(maxi(0, dl.size() - 6))
	p["last_disaster"] = { "kind": kind, "at": at, "t": GameManager.total_months() }
	disaster.emit(city_id, kind)
	if is_mine(city_id):
		var dd: Dictionary = DISASTERS[kind]
		GameManager.notify("%s %s — %s: %s" % [dd["icon"], dd["name"], EconomyManager.cities[city_id]["name"], detail], "bad")
