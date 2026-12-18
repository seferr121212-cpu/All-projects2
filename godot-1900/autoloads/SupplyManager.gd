extends Node
## İkmal (HOI4 tarzı): şehirler ikmal merkezidir; Lojistik Merkezi (depo) menzili ve gücü artırır.
##
## • İl ikmali: sahibinin en yakın ikmal merkezine uzaklığı, depo seviyesi, demiryolu/kamyon/lojistik
##   teknolojileri, arazi, kış ve düşman hava üstünlüğüne (ikmal yollarını bombalama) göre 0–2.
## • Ordu ikmali: bulunduğu yerin ikmal değeri × kapasite / ordunun ihtiyacı (tank ve mekanize çok yakıt
##   ister). Düşman topraklarında ikmal %40 düşer; denizden çıkarmada deniz hâkimiyetine bağlıdır.
## • Etki: ikmal oranı r ise saldırı ×(0.5 + 0.5r); r < 0.5 olan yürüyen ordular her ay erir.
##   Cephe birlikleri sınır illerinin ikmaliyle beslenir: savunma ×(0.7 + 0.3r), tahkim yavaşlar.

signal changed

const UNIT_NEED: Dictionary = { "infantry": 1.0, "cavalry": 1.3, "artillery": 1.6, "tank": 2.4, "mech": 2.0,
	"missile": 1.8, "aircraft": 1.5, "drone": 0.8 }
const CAP_PER_POINT: float = 40.0       # 1.0 ikmal değeri kaç birlik-ihtiyacı besler
const FRONT_CAP: float = 22.0           # cephe: il başına
const DEPOT_MAX: int = 3
const DEPOT_COST: Dictionary = { "industry": 35.0, "gold": 25.0 }
const DEPOT_MONTHS: int = 2
const TERRAIN_MULT: Dictionary = { "plain": 1.0, "river": 0.95, "forest": 0.85, "mountain": 0.7 }

var show_map: bool = false             # ikmal haritası katmanı (oyuncu)
var prov_supply: Array[float] = []     # il → sahibine göre ikmal değeri
var _starving: Dictionary = {}         # f -> bu ay eriyen birlik


func _ready() -> void:
	GameManager.month_passed.connect(_on_month)
	MilitaryManager.city_captured.connect(func(_c: int, _n: int, _o: int) -> void: refresh())


func reset() -> void:
	prov_supply.clear()
	_starving.clear()


# --- Merkezler ve menzil ------------------------------------------------------------------

func depot_level(cid: int) -> int:
	return int(EconomyManager.cities.get(cid, {}).get("depot", 0))


func range_of(f: int) -> float:
	var r: float = 1300.0
	if TechManager.has(f, "railways"):
		r += 350.0
	if TechManager.has(f, "internal_combustion"):
		r += 350.0   # kamyonlar
	if TechManager.has(f, "logistics"):
		r += 450.0
	return r


func hub_power(cid: int) -> float:
	var c: Dictionary = EconomyManager.cities.get(cid, {})
	if c.is_empty():
		return 0.0
	var f: int = int(c["owner"])
	var h: float = 1.0 + 0.4 * depot_level(cid)
	if DiplomacyManager.main_city(f) == cid:
		h += 0.3
	if NavalManager.is_coastal(cid) and int(c["buildings"].get("harbor", 0)) > 0 and not NavalManager.is_blockaded(f):
		h += 0.2
	if float(c["stability"]) < 25.0:
		h *= 0.7
	return h


func winter_mult() -> float:
	var m: int = GameManager.total_months() % 12
	return 0.85 if m == 11 or m <= 1 else 1.0


## f'nin pos noktasındaki ikmal değeri (kendi merkezlerinden).
func _from_hubs(f: int, pos: Vector2) -> float:
	var r: float = range_of(f)
	var best: float = 0.0
	for cid: int in EconomyManager.cities_of(f):
		var d: float = pos.distance_to(EconomyManager.cities[cid]["pos"])
		best = maxf(best, hub_power(cid) * (1.0 - d / r))
	return maxf(best, 0.0)


## Düşman hava üstünlüğü ikmal yollarını keser: en yakın şehrin hava sahasına bakılır.
func _interdiction(f: int, pos: Vector2) -> float:
	var near: int = -1
	var bd: float = INF
	for cid: int in EconomyManager.cities:
		var d: float = pos.distance_to(EconomyManager.cities[cid]["pos"])
		if d < bd:
			bd = d
			near = cid
	if near < 0:
		return 1.0
	var s: float = AirManager.sup(f, near)
	return 1.0 - 0.35 * clampf((0.5 - s) * 2.0, 0.0, 1.0)


func _terrain(pid: int) -> float:
	if pid < 0 or pid >= BorderManager.provinces.size():
		return 1.0
	return float(TERRAIN_MULT.get(BorderManager.provinces[pid]["terrain"], 1.0))


func refresh() -> void:
	prov_supply.clear()
	if not BorderManager.active:
		return
	var wm: float = winter_mult()
	for p: Dictionary in BorderManager.provinces:
		var pid: int = int(p["id"])
		var f: int = BorderManager.owner_of(pid)
		var v: float = 0.0
		if f >= 0:
			v = maxf(0.15, _from_hubs(f, p["center"])) * _terrain(pid) * wm * _interdiction(f, p["center"])
		prov_supply.append(v)
	changed.emit()


## f devletinin pos noktasındaki ikmal değeri (0–2).
func supply_at(f: int, pos: Vector2, amphibious: bool = false) -> float:
	var pid: int = BorderManager.province_at(pos) if BorderManager.active else -1
	if amphibious:
		return 0.2 + (0.35 if NavalManager.fleet(f)["mission"] == "invasion" else 0.0)
	if pid >= 0 and BorderManager.owner_of(pid) == f and pid < prov_supply.size():
		return prov_supply[pid]
	var v: float = _from_hubs(f, pos) * 0.6 * _terrain(pid) * winter_mult() * _interdiction(f, pos)
	if pid >= 0 and DiplomacyManager.is_allied(f, BorderManager.owner_of(pid)) and pid < prov_supply.size():
		v = maxf(v, prov_supply[pid] * 0.7)   # müttefik toprağı
	return maxf(v, 0.08)


func need(units: Dictionary) -> float:
	var n: float = 0.0
	for u: String in units:
		n += int(units[u]) * float(UNIT_NEED.get(u, 1.0))
	return n


## Ordunun ikmal oranı (0–1).
func army_ratio(a: Dictionary) -> float:
	var f: int = int(a["owner"])
	var cap: float = supply_at(f, a["pos"], a.get("at_sea", false) or a.get("landing", false) and a.get("amphibious", false)) * CAP_PER_POINT
	cap *= GeneralManager.supply_mult_army(a)
	return clampf(cap / maxf(1.0, need(a["units"])), 0.0, 1.0)


## Cephe birliklerinin ikmal oranı (sınır illerinden beslenir).
func front_ratio(f: int, g: int) -> float:
	if not BorderManager.has_front(f, g):
		return 1.0
	var units: Dictionary = BorderManager.front(f, g)["units"]
	if units.is_empty():
		return 1.0
	var cap: float = 0.0
	for pid: int in BorderManager.border_provinces(f, g):
		if pid < prov_supply.size():
			cap += prov_supply[pid] * FRONT_CAP
	cap *= GeneralManager.supply_mult_front(f, g)
	return clampf(cap / maxf(1.0, need(units)), 0.0, 1.0)


func battle_mult(r: float) -> float:
	return 0.5 + 0.5 * r


# --- Lojistik merkezi ---------------------------------------------------------------------

func depot_cost(cid: int) -> Dictionary:
	var k: float = float(depot_level(cid) + 1)
	return { "industry": DEPOT_COST["industry"] * k, "gold": DEPOT_COST["gold"] * k }


func can_build_depot(cid: int) -> String:
	var c: Dictionary = EconomyManager.cities.get(cid, {})
	if c.is_empty():
		return "Geçersiz"
	if int(c.get("depot_build", 0)) > 0:
		return "İnşa sürüyor"
	if depot_level(cid) >= DEPOT_MAX:
		return "En yüksek seviye"
	if depot_level(cid) >= 1 and not TechManager.has(int(c["owner"]), "railways"):
		return "Gerekli: Demiryolları"
	if not EconomyManager.can_afford(int(c["owner"]), depot_cost(cid)):
		return "Yetersiz kaynak"
	return ""


func build_depot(cid: int) -> String:
	var err: String = can_build_depot(cid)
	if err != "":
		return err
	var c: Dictionary = EconomyManager.cities[cid]
	EconomyManager.spend(int(c["owner"]), depot_cost(cid))
	c["depot_build"] = DEPOT_MONTHS
	EconomyManager.city_changed.emit(cid)
	changed.emit()
	return ""


func avg_army_ratio(f: int) -> float:
	var s: float = 0.0
	var n: int = 0
	for id: int in MilitaryManager.armies:
		var a: Dictionary = MilitaryManager.armies[id]
		if int(a["owner"]) == f:
			s += army_ratio(a)
			n += 1
	return s / n if n > 0 else 1.0


# --- Aylık --------------------------------------------------------------------------------

func _on_month(_y: int, _m: int) -> void:
	# Depolar
	for cid: int in EconomyManager.cities:
		var c: Dictionary = EconomyManager.cities[cid]
		if int(c.get("depot_build", 0)) > 0:
			c["depot_build"] = int(c["depot_build"]) - 1
			if int(c["depot_build"]) <= 0:
				c.erase("depot_build")
				c["depot"] = depot_level(cid) + 1
				if int(c["owner"]) == GameManager.PLAYER_ID:
					GameManager.notify("📦 %s Lojistik Merkezi seviye %d hazır: ikmal menzili ve gücü arttı." % [c["name"], depot_level(cid)], "good")
	refresh()
	_ai()
	# Erime: ikmalsiz ordular ve cepheler
	_starving.clear()
	for id: int in MilitaryManager.armies.keys():
		if not MilitaryManager.armies.has(id):
			continue
		var a: Dictionary = MilitaryManager.armies[id]
		var r: float = army_ratio(a)
		a["supply"] = r
		if r < 0.5 and not a.get("at_sea", false):
			var before: int = MilitaryManager.units_count(a["units"])
			a["units"] = MilitaryManager._scale(a["units"], 1.0 - (0.5 - r) * 0.12)
			var lost: int = before - MilitaryManager.units_count(a["units"])
			if lost > 0:
				_starving[int(a["owner"])] = int(_starving.get(int(a["owner"]), 0)) + lost
				MilitaryManager.record_loss(int(a["owner"]), lost)
			if a["units"].is_empty():
				MilitaryManager._remove_army(id)
	for key: String in BorderManager.fronts:
		var fg: PackedStringArray = key.split(">")
		var f: int = int(fg[0])
		var g: int = int(fg[1])
		var r2: float = front_ratio(f, g)
		var fr: Dictionary = BorderManager.fronts[key]
		fr["supply"] = r2
		if r2 < 0.6:
			fr["entrench"] = float(fr["entrench"]) * (0.85 + 0.25 * r2)
			if DiplomacyManager.is_at_war(f, g):
				var b: int = MilitaryManager.units_count(fr["units"])
				fr["units"] = MilitaryManager._scale(fr["units"], 1.0 - (0.6 - r2) * 0.05)
				var l2: int = b - MilitaryManager.units_count(fr["units"])
				if l2 > 0:
					_starving[f] = int(_starving.get(f, 0)) + l2
	var p: int = GameManager.PLAYER_ID
	if int(_starving.get(p, 0)) > 0:
		GameManager.notify("📦 İkmal yetersiz: %d birlik açlık ve yakıtsızlıktan eridi. Lojistik Merkezi kur ya da orduyu geri çek." % int(_starving[p]), "bad")


## Yapay zekâ: savaşta sınıra en yakın şehirde, barışta başkentte lojistik merkezi.
func _ai() -> void:
	for f: int in DiplomacyManager.alive_factions():
		if f == GameManager.PLAYER_ID:
			continue
		var gold: float = float(EconomyManager.faction_totals(f)["gold"])
		if gold < 220.0:
			continue
		var enemies: Array = DiplomacyManager.enemies_of(f)
		var best: int = -1
		var bd: float = INF
		for cid: int in EconomyManager.cities_of(f):
			if can_build_depot(cid) != "":
				continue
			var d: float = 0.0
			if not enemies.is_empty():
				d = INF
				for e: int in enemies:
					for ec: int in EconomyManager.cities_of(e):
						d = minf(d, (EconomyManager.cities[cid]["pos"] as Vector2).distance_to(EconomyManager.cities[ec]["pos"]))
			else:
				d = depot_level(cid) * 1000.0 + (0.0 if DiplomacyManager.main_city(f) == cid else 500.0)
			if d < bd:
				bd = d
				best = cid
		if best >= 0 and (not enemies.is_empty() or bd < 1.0):
			build_depot(best)
