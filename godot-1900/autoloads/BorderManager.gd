extends Node
## İller, sınırlar ve sınır güvenliği.
##
## Harita Blender'da üretilen ~100 ile bölünür (data/map.json). Her il bir şehre bağlıdır; şehrin
## sahibi ilin de sahibidir. İki devletin illeri komşuysa aralarında bir CEPHE (sınır hattı) vardır.
##  • Tahkimat (il bazında, 7 tür): karakol, siper/tel örgü, mayın tarlası, bunker, hava savunma,
##    radar, elektronik gözetim. Her biri seviyeli, teknoloji ve kaynak ister, inşası ay sürer.
##  • Sınır orduları: her komşu için ayrı birlik, duruş (Pasif / Savunma / Alarm) ve zamanla artan
##    mevzilenme. Takviye gelen yeni birlikler mevzilenmeyi seyreltir.
##  • İstihbarat: karakol/radar/gözetim kapsaması düşman sınır gücünü ve sınırı geçen orduları
##    görünür kılar; kapsama yoksa baskın yenilir (savunma −%25) ve uyarı gelmez.
##  • Gerginlik ve olaylar: kaçakçılık, sınır çatışması, mülteci akını, yakalanan casus.
##  • Sınır muharebesi: düşman ordusu sınır iline girdiği anda cephe ordusu + tahkimat + arazi ile
##    karşılaşır; mayınlar yıpratır, siperler yavaşlatır, hava savunması uçak/İHA'yı düşürür.

signal changed                          # cephe / tahkimat / sahiplik değişti (UI + çizim)
signal border_battle(pos: Vector2, won_by_defender: bool)

const STANCES: Array[Dictionary] = [
	{ "name": "Pasif", "def": 0.8, "upkeep": 0.5, "tension": -0.6, "entrench": 0.04,
		"desc": "Düşük masraf, gerginliği azaltır; savunma ×0.8" },
	{ "name": "Savunma", "def": 1.0, "upkeep": 1.0, "tension": 0.0, "entrench": 0.06,
		"desc": "Dengeli; en hızlı mevzilenme" },
	{ "name": "Alarm", "def": 1.25, "upkeep": 1.8, "tension": 1.2, "entrench": 0.03,
		"desc": "Savunma ×1.25, +1 istihbarat kapsaması; pahalı ve kışkırtıcı" },
]

## Tahkimat türleri: maks seviye, seviye başı maliyet, süre (ay), gereken teknoloji.
const FORTS: Dictionary = {
	"outpost": { "name": "Karakol", "max": 3, "industry": 10, "gold": 8, "months": 1, "tech": "",
		"desc": "+1 kapsama/seviye, +5 sabit savunma; kaçakçılığı yakalar" },
	"trench": { "name": "Siper & Tel", "max": 3, "industry": 14, "gold": 4, "months": 2, "tech": "",
		"desc": "Savunma +%10/seviye, düşmanı %12/seviye yavaşlatır, mevzilenme tavanı +%10" },
	"minefield": { "name": "Mayın Tarlası", "max": 2, "industry": 18, "gold": 6, "months": 1, "tech": "internal_combustion",
		"desc": "Geçen kara birliklerinin %4/seviyesini yok eder" },
	"bunker": { "name": "Bunker", "max": 5, "industry": 30, "gold": 12, "months": 3, "tech": "",
		"desc": "Savunma +%12/seviye ve +10 sabit; asker olmasa da direnir" },
	"aa": { "name": "Hava Savunma", "max": 3, "industry": 26, "gold": 18, "months": 2, "tech": "aviation",
		"desc": "Uçak, füze ve İHA saldırı gücü −%15/seviye" },
	"radar": { "name": "Radar", "max": 2, "industry": 30, "gold": 30, "months": 2, "tech": "electronics",
		"desc": "+2 kapsama/seviye; komşu illeri de görür, erken uyarı" },
	"surveil": { "name": "Elektronik Gözetim", "max": 2, "industry": 40, "gold": 50, "months": 2, "tech": "internet",
		"desc": "+2 kapsama/seviye, kaçakçılık/casus yakalama ×2, baskın imkânsız" },
}
const FORT_ORDER: Array[String] = ["outpost", "trench", "minefield", "bunker", "aa", "radar", "surveil"]
const TERRAIN: Dictionary = {
	"plain": { "name": "Ova", "att": 1.0 },
	"river": { "name": "Nehir vadisi", "att": 0.8 },
	"forest": { "name": "Orman", "att": 0.85 },
	"mountain": { "name": "Dağlık", "att": 0.7 },
}
const AIR_UNITS: Array[String] = ["aircraft", "drone", "missile"]
const UPKEEP_PER_UNIT: float = 0.35       # altın / birlik / ay (Savunma duruşunda)
const DIRS: Array[String] = ["Doğu", "Güneydoğu", "Güney", "Güneybatı", "Batı", "Kuzeybatı", "Kuzey", "Kuzeydoğu"]
const TERRAIN_SUFFIX: Dictionary = { "plain": "Ovası", "forest": "Ormanları", "mountain": "Dağları", "river": "Vadisi" }

var provinces: Array = []      # [{id, center, nb, terrain, coast, area, poly, edge, city, capital, name}]
var forts: Dictionary = {}     # pid -> { type: level }
var builds: Dictionary = {}    # pid -> { type, remaining }
var fronts: Dictionary = {}    # "f>g" -> { units, stance, entrench }
var tension: Dictionary = {}   # "a_b" (a<b) -> 0..100
var active: bool = false

var _grid: Image
var _grid_origin: Vector2 = Vector2.ZERO
var _grid_cell: float = 8.0
var _owner_cache: Array[int] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	GameManager.month_passed.connect(_on_month)
	MilitaryManager.city_captured.connect(func(_c: int, _n: int, _o: int) -> void: _refresh_owners())


## map.json'daki iller; city_of_map[k] = haritadaki k. şehir konumuna yerleşen şehir kimliği.
func setup(data: Dictionary, city_of_map: Array) -> void:
	provinces.clear()
	forts.clear()
	builds.clear()
	fronts.clear()
	tension.clear()
	active = false
	if not data.has("provinces"):
		return
	for p: Dictionary in data["provinces"]:
		var poly: PackedVector2Array = PackedVector2Array()
		var flat: Array = p["poly"]
		for i: int in range(0, flat.size() - 1, 2):
			poly.append(Vector2(float(flat[i]), float(flat[i + 1])))
		var nb: Array[int] = []
		for n: Variant in p["nb"]:
			nb.append(int(n))
		var edge: Array[int] = []
		for e: Variant in p["edge"]:
			edge.append(int(e))
		provinces.append({
			"id": int(p["id"]), "center": Vector2(float(p["center"][0]), float(p["center"][1])),
			"nb": nb, "terrain": String(p["terrain"]), "coast": bool(p["coast"]), "area": float(p["area"]),
			"poly": poly, "edge": edge, "city": int(city_of_map[int(p["city"])]),
			"capital": bool(p.get("capital", false)),
		})
	for p: Dictionary in provinces:
		p["name"] = _province_name(p)
		forts[p["id"]] = {}
	var grid: Dictionary = data.get("grid", {})
	if grid.has("file") and ResourceLoader.exists("res://assets/map/" + String(grid["file"])):
		var tex: Texture2D = load("res://assets/map/" + String(grid["file"]))
		_grid = tex.get_image()
		if _grid and _grid.is_compressed():
			_grid.decompress()
		_grid_origin = Vector2(float(grid["origin"][0]), float(grid["origin"][1]))
		_grid_cell = float(grid["cell"])
	active = true
	_refresh_owners()


func _province_name(p: Dictionary) -> String:
	var city_name: String = EconomyManager.cities[p["city"]]["name"]
	if p["capital"]:
		return city_name + " Merkez"
	var d: Vector2 = p["center"] - EconomyManager.cities[p["city"]]["pos"]
	var idx: int = posmod(roundi(d.angle() / (PI / 4.0)), 8)
	return "%s %s %s" % [city_name, DIRS[idx], TERRAIN_SUFFIX.get(p["terrain"], "")]


func _refresh_owners() -> void:
	_owner_cache.clear()
	for p: Dictionary in provinces:
		_owner_cache.append(int(EconomyManager.cities[p["city"]]["owner"]))
	# Artık komşu olmayan cephelerdeki birlikler en yakın şehre döner.
	for key: String in fronts.keys():
		var fg: PackedStringArray = key.split(">")
		var f: int = int(fg[0])
		var g: int = int(fg[1])
		if not DiplomacyManager.is_alive(f) or border_provinces(f, g).is_empty():
			_disband_front(f, g)
	changed.emit()


# --- Sorgular -------------------------------------------------------------------------

func owner_of(pid: int) -> int:
	return _owner_cache[pid] if pid >= 0 and pid < _owner_cache.size() else -1


func province_at(pos: Vector2) -> int:
	if provinces.is_empty():
		return -1
	if _grid:
		var g: Vector2i = Vector2i(((pos - _grid_origin) / _grid_cell).floor())
		if g.x >= 0 and g.y >= 0 and g.x < _grid.get_width() and g.y < _grid.get_height():
			var v: int = roundi(_grid.get_pixel(g.x, g.y).r * 255.0)
			if v < provinces.size():
				return v
			return -1   # deniz
	var best: int = -1
	var best_d: float = INF
	for p: Dictionary in provinces:
		var d: float = pos.distance_squared_to(p["center"])
		if d < best_d:
			best_d = d
			best = p["id"]
	return best


## f'nin g'ye komşu olan illeri.
func border_provinces(f: int, g: int) -> Array[int]:
	var out: Array[int] = []
	for p: Dictionary in provinces:
		if owner_of(p["id"]) != f:
			continue
		for n: int in p["nb"]:
			if owner_of(n) == g:
				out.append(p["id"])
				break
	return out


## f'nin sınır komşusu olan devletler.
func neighbors_of(f: int) -> Array[int]:
	var out: Array[int] = []
	for p: Dictionary in provinces:
		if owner_of(p["id"]) != f:
			continue
		for n: int in p["nb"]:
			var o: int = owner_of(n)
			if o != f and o >= 0 and not out.has(o):
				out.append(o)
	out.sort()
	return out


func level(pid: int, fort: String) -> int:
	return int(forts.get(pid, {}).get(fort, 0))


func front(f: int, g: int) -> Dictionary:
	var key: String = "%d>%d" % [f, g]
	if not fronts.has(key):
		fronts[key] = { "units": {}, "stance": 1, "entrench": 0.0 }
	return fronts[key]


func has_front(f: int, g: int) -> bool:
	return fronts.has("%d>%d" % [f, g])


func get_tension(a: int, b: int) -> float:
	if DiplomacyManager.is_at_war(a, b):
		return 100.0
	return tension.get(_pair(a, b), 10.0)


func _pair(a: int, b: int) -> String:
	return "%d_%d" % [mini(a, b), maxi(a, b)]


## İlin istihbarat kapsaması (0 = kör).
func coverage(pid: int) -> int:
	var f: int = owner_of(pid)
	var c: int = level(pid, "outpost") + 2 * level(pid, "radar") + 2 * level(pid, "surveil") \
			+ int(TechManager.bonus(f, "intel_add"))
	for n: int in provinces[pid]["nb"]:
		if owner_of(n) == f and level(n, "radar") > 0:
			c += 1
			break
	for g: int in neighbors_of_province(pid):
		if has_front(f, g) and int(front(f, g)["stance"]) == 2:
			c += 1
			break
	return c


func neighbors_of_province(pid: int) -> Array[int]:
	var f: int = owner_of(pid)
	var out: Array[int] = []
	for n: int in provinces[pid]["nb"]:
		var o: int = owner_of(n)
		if o != f and o >= 0 and not out.has(o):
			out.append(o)
	return out


## f'nin g sınırındaki toplam kapsaması (istihbarat seviyesi).
func intel(f: int, g: int) -> int:
	var c: int = 0
	for pid: int in border_provinces(f, g):
		c += coverage(pid)
	return c


func front_defense(f: int, g: int) -> float:
	if not has_front(f, g):
		return 0.0
	var fr: Dictionary = front(f, g)
	return MilitaryManager.power_defense(fr["units"], f) * (1.0 + 0.5 * float(fr["entrench"])) \
			* float(STANCES[int(fr["stance"])]["def"])


## Tahmini tehdit: g'nin bu sınırdaki ordusu + sınır şehirlerinin garnizonu (yarısı).
func threat(f: int, g: int) -> float:
	var t: float = 0.0
	if has_front(g, f):
		t += MilitaryManager.power_attack(front(g, f)["units"], g)
	var seen: Dictionary = {}
	for pid: int in border_provinces(g, f):
		var cid: int = provinces[pid]["city"]
		if not seen.has(cid):
			seen[cid] = true
			t += 0.5 * MilitaryManager.power_attack(EconomyManager.cities[cid]["garrison"], g)
	for a: Dictionary in MilitaryManager.armies.values():
		if a["owner"] == g and EconomyManager.cities[a["to"]]["owner"] == f:
			t += MilitaryManager.power_attack(a["units"], g)
	return t


## Oyuncuya gösterilecek tehdit metni (istihbarata göre kesin ya da kaba tahmin).
func threat_text(f: int, g: int) -> String:
	var t: float = threat(f, g)
	var i: int = intel(f, g)
	if i >= 4:
		return "%d (kesin)" % roundi(t)
	if i >= 1:
		var step: float = 20.0
		return "~%d (±%%25)" % roundi(roundf(t / step) * step)
	var lo: float = floorf(t / 100.0) * 100.0
	return "%d–%d? (istihbarat yok)" % [roundi(lo * 0.5), roundi(lo + 150.0)]


# --- Sınır orduları ---------------------------------------------------------------------

## Şehir garnizonunun bir kısmını cepheye gönder.
func assign(f: int, g: int, city_id: int, fraction: float) -> String:
	if border_provinces(f, g).is_empty():
		return "Bu devletle sınırın yok"
	var c: Dictionary = EconomyManager.cities.get(city_id, {})
	if c.is_empty() or c["owner"] != f:
		return "Geçersiz şehir"
	var moved: Dictionary = MilitaryManager._split(c["garrison"], fraction)
	if moved.is_empty() or MilitaryManager.units_count(c["garrison"]) == 0:
		return "Garnizon boş"
	var fr: Dictionary = front(f, g)
	var before: int = MilitaryManager.units_count(fr["units"])
	for u: String in moved:
		c["garrison"][u] -= moved[u]
		if c["garrison"][u] <= 0:
			c["garrison"].erase(u)
		fr["units"][u] = fr["units"].get(u, 0) + moved[u]
	# Yeni gelenler henüz mevzilenmedi.
	var after: int = MilitaryManager.units_count(fr["units"])
	fr["entrench"] = float(fr["entrench"]) * float(before) / float(maxi(after, 1))
	EconomyManager.city_changed.emit(city_id)
	changed.emit()
	return ""


## Cephe birliklerinin bir kısmını en yakın şehre geri çek.
func withdraw(f: int, g: int, fraction: float = 1.0) -> String:
	if not has_front(f, g) or MilitaryManager.units_count(front(f, g)["units"]) == 0:
		return "Cephede birlik yok"
	var fr: Dictionary = front(f, g)
	var home: int = _home_city(f, g)
	if home < 0:
		return "Şehir yok"
	var moved: Dictionary = MilitaryManager._split(fr["units"], fraction)
	var g_units: Dictionary = EconomyManager.cities[home]["garrison"]
	for u: String in moved:
		fr["units"][u] -= moved[u]
		if fr["units"][u] <= 0:
			fr["units"].erase(u)
		g_units[u] = g_units.get(u, 0) + moved[u]
	EconomyManager.city_changed.emit(home)
	changed.emit()
	return ""


func set_stance(f: int, g: int, s: int) -> void:
	front(f, g)["stance"] = clampi(s, 0, 2)
	changed.emit()


func _disband_front(f: int, g: int) -> void:
	var key: String = "%d>%d" % [f, g]
	var fr: Dictionary = fronts.get(key, {})
	if not fr.is_empty() and not fr["units"].is_empty():
		var home: int = MilitaryManager._nearest_city(f, front_anchor(f, g))
		if home >= 0:
			for u: String in fr["units"]:
				EconomyManager.cities[home]["garrison"][u] = EconomyManager.cities[home]["garrison"].get(u, 0) + fr["units"][u]
			EconomyManager.city_changed.emit(home)
	fronts.erase(key)


## Cephe hattının haritadaki temsili noktası (iki tarafın sınır illerinin ortası).
func front_anchor(f: int, g: int) -> Vector2:
	var sum: Vector2 = Vector2.ZERO
	var n: int = 0
	for pid: int in border_provinces(f, g):
		for nb: int in provinces[pid]["nb"]:
			if owner_of(nb) == g:
				sum += (provinces[pid]["center"] * 0.65 + provinces[nb]["center"] * 0.35)
				n += 1
	return sum / float(n) if n > 0 else Vector2.ZERO


func _home_city(f: int, g: int) -> int:
	return MilitaryManager._nearest_city(f, front_anchor(f, g))


func front_units_total(f: int) -> int:
	var n: int = 0
	for key: String in fronts:
		if int(key.split(">")[0]) == f:
			n += MilitaryManager.units_count(fronts[key]["units"])
	return n


func front_power(f: int) -> float:
	var p: float = 0.0
	for key: String in fronts:
		if int(key.split(">")[0]) == f:
			p += MilitaryManager.power_attack(fronts[key]["units"], f)
	return p


func upkeep(f: int) -> float:
	var u: float = 0.0
	for key: String in fronts:
		if int(key.split(">")[0]) == f:
			var fr: Dictionary = fronts[key]
			u += MilitaryManager.units_count(fr["units"]) * UPKEEP_PER_UNIT * float(STANCES[int(fr["stance"])]["upkeep"])
	return u


# --- Tahkimat ---------------------------------------------------------------------------

func fort_cost(fort: String, lvl: int) -> Dictionary:
	var d: Dictionary = FORTS[fort]
	var m: float = 1.0 + 0.5 * float(lvl)     # her seviye %50 daha pahalı
	return { "industry": float(d["industry"]) * m, "gold": float(d["gold"]) * m }


func can_fortify(f: int, pid: int, fort: String) -> String:
	if pid < 0 or pid >= provinces.size() or owner_of(pid) != f:
		return "Senin ilin değil"
	var d: Dictionary = FORTS[fort]
	if String(d["tech"]) != "" and not TechManager.has(f, d["tech"]):
		return "Gerekli: %s" % TechManager.techs[d["tech"]]["name"]
	var lvl: int = level(pid, fort)
	if lvl >= int(d["max"]):
		return "Azami seviye"
	if builds.has(pid):
		return "İlde inşaat sürüyor"
	if not EconomyManager.can_afford(f, fort_cost(fort, lvl)):
		return "Yetersiz kaynak"
	return ""


func fortify(f: int, pid: int, fort: String) -> String:
	var err: String = can_fortify(f, pid, fort)
	if err != "":
		return err
	EconomyManager.spend(f, fort_cost(fort, level(pid, fort)))
	builds[pid] = { "type": fort, "remaining": int(FORTS[fort]["months"]) }
	changed.emit()
	return ""


## Bir sınırdaki tüm illerde aynı tahkimatı bir seviye artır (kaynak yettiğince).
func fortify_border(f: int, g: int, fort: String) -> String:
	var started: int = 0
	var last_err: String = "Uygun il yok"
	for pid: int in border_provinces(f, g):
		var err: String = fortify(f, pid, fort)
		if err == "":
			started += 1
		else:
			last_err = err
	if started == 0:
		return last_err
	if f == GameManager.PLAYER_ID:
		GameManager.notify("%s: %d ilde inşaat başladı." % [FORTS[fort]["name"], started], "good")
	return ""


func fort_summary(pid: int) -> String:
	var parts: PackedStringArray = []
	for t: String in FORT_ORDER:
		var l: int = level(pid, t)
		if l > 0:
			parts.append("%s %d" % [FORTS[t]["name"], l])
	return ", ".join(parts) if not parts.is_empty() else "yok"


func fort_score(pid: int) -> int:
	var s: int = 0
	for t: String in forts.get(pid, {}):
		s += int(forts[pid][t])
	return s


# --- Aylık güncelleme -------------------------------------------------------------------

func _on_month(_y: int, _m: int) -> void:
	if not active:
		return
	# İnşaatlar
	for pid: int in builds.keys():
		var b: Dictionary = builds[pid]
		b["remaining"] -= 1
		if b["remaining"] <= 0:
			builds.erase(pid)
			if owner_of(pid) < 0:
				continue
			forts[pid][b["type"]] = level(pid, b["type"]) + 1
			if owner_of(pid) == GameManager.PLAYER_ID:
				GameManager.notify("%s: %s seviye %d tamamlandı." % [provinces[pid]["name"], FORTS[b["type"]]["name"], level(pid, b["type"])], "good")
	# Cepheler: mevzilenme ve bakım
	for key: String in fronts.keys():
		var fg: PackedStringArray = key.split(">")
		var f: int = int(fg[0])
		var g: int = int(fg[1])
		var fr: Dictionary = fronts[key]
		if not DiplomacyManager.is_alive(f) or border_provinces(f, g).is_empty():
			_disband_front(f, g)
			continue
		var cap: float = 0.6 + 0.1 * _avg_level(f, g, "trench") + 0.1 * _avg_level(f, g, "bunker")
		fr["entrench"] = minf(cap, float(fr["entrench"]) + float(STANCES[int(fr["stance"])]["entrench"]) * GeneralManager.entrench_mult(f, g))
	# Bakım altın oranlarına (bütçe) dahildir; hazine eksideyse cephelerde moral çöker.
	for f: int in DiplomacyManager.alive_factions():
		if upkeep(f) > 0.0 and EconomyManager.faction_totals(f)["gold"] < 0.0:
			for key: String in fronts:
				if int(key.split(">")[0]) == f:
					fronts[key]["entrench"] = maxf(0.0, float(fronts[key]["entrench"]) - 0.1)
	_update_tension()
	changed.emit()


func _avg_level(f: int, g: int, fort: String) -> float:
	var ps: Array[int] = border_provinces(f, g)
	if ps.is_empty():
		return 0.0
	var s: float = 0.0
	for pid: int in ps:
		s += level(pid, fort)
	return s / ps.size()


func _update_tension() -> void:
	var done: Dictionary = {}
	for f: int in DiplomacyManager.alive_factions():
		for g: int in neighbors_of(f):
			var key: String = _pair(f, g)
			if done.has(key):
				continue
			done[key] = true
			if DiplomacyManager.is_at_war(f, g):
				tension[key] = 100.0
				continue
			var t: float = tension.get(key, 10.0)
			var rel: float = DiplomacyManager.get_relation(f, g)
			# Taban gerginlik ilişkilerden gelir; duruş ve yığınak üstüne eklenir.
			var base: float = clampf(25.0 - rel * 0.6, 0.0, 85.0)
			if DiplomacyManager.is_allied(f, g):
				base *= 0.3
			t += (base - t) * 0.06
			for pair: Array in [[f, g], [g, f]]:
				if has_front(pair[0], pair[1]):
					var fr: Dictionary = front(pair[0], pair[1])
					t += float(STANCES[int(fr["stance"])]["tension"])
					# Büyük yığınak karşı tarafı tedirgin eder.
					t += minf(1.5, MilitaryManager.units_count(fr["units"]) * 0.08)
			t = clampf(t, 0.0, 99.0)
			tension[key] = t
			if _rng.randf() < t / 100.0 * 0.05:
				_incident(f, g)


func _incident(a: int, b: int) -> void:
	var p: int = GameManager.PLAYER_ID
	var involves: bool = a == p or b == p
	var na: String = DiplomacyManager.get_faction_name(a)
	var nb: String = DiplomacyManager.get_faction_name(b)
	var key: String = _pair(a, b)
	match _rng.randi() % 4:
		0:   # Kaçakçılık
			var victim: int = a if intel(a, b) < intel(b, a) else b
			var other: int = b if victim == a else a
			var catch_chance: float = clampf(intel(victim, other) * 0.12, 0.0, 0.85)
			if _has_any(victim, other, "surveil"):
				catch_chance = minf(0.95, catch_chance * 2.0)
			if _rng.randf() < catch_chance:
				_give(victim, "gold", 25.0)
				if victim == p or other == p:
					GameManager.notify("🚨 %s sınır karakolları %s yönünden gelen kaçakçıları yakaladı (+25 altın el konuldu)." % [DiplomacyManager.get_faction_name(victim), DiplomacyManager.get_faction_name(other)], "good" if victim == p else "info")
			else:
				var lost: float = minf(40.0, EconomyManager.faction_totals(victim)["gold"] * 0.05)
				EconomyManager.spend(victim, { "gold": lost })
				if victim == p or other == p:
					GameManager.notify("📦 %s sınırından kaçakçılık: %s %d altın kaybetti. Karakol/gözetim kur!" % [DiplomacyManager.get_faction_name(other), DiplomacyManager.get_faction_name(victim), roundi(lost)], "bad" if victim == p else "info")
		1:   # Sınır çatışması
			DiplomacyManager.add_relation(a, b, -8.0)
			tension[key] = minf(99.0, tension.get(key, 10.0) + 10.0)
			for pair: Array in [[a, b], [b, a]]:
				if has_front(pair[0], pair[1]):
					var fr: Dictionary = front(pair[0], pair[1])
					fr["units"] = MilitaryManager._scale(fr["units"], 0.94)
			if involves:
				GameManager.notify("💥 %s–%s sınırında çatışma çıktı! İlişkiler −8, gerginlik arttı." % [na, nb], "war")
		2:   # Mülteci akını
			var dest: int = a if _rng.randf() < 0.5 else b
			var cities: Array[int] = EconomyManager.cities_of(dest)
			if not cities.is_empty():
				var c: Dictionary = EconomyManager.cities[cities[_rng.randi() % cities.size()]]
				c["pop"] *= 1.02
				c["stability"] = maxf(0.0, c["stability"] - 4.0)
				if dest == p:
					GameManager.notify("🧳 %s sınırından mülteci akını: %s nüfus +%%2, istikrar −4." % [DiplomacyManager.get_faction_name(b if dest == a else a), c["name"]], "event")
		3:   # Casus yakalandı
			var catcher: int = a if intel(a, b) >= intel(b, a) else b
			var spy: int = b if catcher == a else a
			if intel(catcher, spy) >= 2:
				DiplomacyManager.add_relation(a, b, -5.0)
				_give(catcher, "science", 20.0)
				if involves:
					GameManager.notify("🕵 %s, sınırda %s casusunu yakaladı (+20 bilim, ilişkiler −5)." % [DiplomacyManager.get_faction_name(catcher), DiplomacyManager.get_faction_name(spy)], "good" if catcher == p else "bad")


func _has_any(f: int, g: int, fort: String) -> bool:
	for pid: int in border_provinces(f, g):
		if level(pid, fort) > 0:
			return true
	return false


func _give(f: int, res: String, amount: float) -> void:
	var main: int = DiplomacyManager.main_city(f)
	if main >= 0:
		EconomyManager.cities[main]["stock"][res] += amount
		EconomyManager.resources_changed.emit()


# --- Ordular sınırı geçerken ------------------------------------------------------------

## MilitaryManager her karede çağırır: ordunun hız çarpanı (siperler yavaşlatır).
func army_speed_mult(a: Dictionary) -> float:
	var pid: int = int(a.get("prov", -1))
	var o: int = owner_of(pid)
	if o < 0 or o == a["owner"]:
		return 1.0
	return 1.0 - 0.12 * level(pid, "trench")


## Ordu yeni bir ile girdiğinde: erken uyarı, mayınlar ve sınır muharebesi.
func on_army_enter(a: Dictionary, pid: int) -> void:
	var f: int = a["owner"]
	var g: int = owner_of(pid)
	if g < 0 or g == f or not DiplomacyManager.is_at_war(f, g):
		return
	var crossed: Dictionary = a.get("crossed", {})
	a["crossed"] = crossed
	if crossed.has(g) or a.get("retreat", false):
		return
	crossed[g] = true
	var p: int = GameManager.PLAYER_ID
	var detected: bool = coverage(pid) > 0
	if g == p and detected:
		GameManager.notify("📡 Erken uyarı: %s ordusu (%s) %s sınırını geçti!" % [
			DiplomacyManager.get_faction_name(f), MilitaryManager.garrison_text(a["units"]), provinces[pid]["name"]], "war")
	# Mayınlar
	var mines: int = level(pid, "minefield")
	if mines > 0:
		var keep: float = 1.0 - 0.04 * mines
		for u: String in a["units"].keys():
			if not AIR_UNITS.has(u):
				var n: int = a["units"][u]
				var lost: int = maxi(1 if n >= 3 else 0, n - roundi(n * keep))
				a["units"][u] = n - lost
				if a["units"][u] <= 0:
					a["units"].erase(u)
	if a["units"].is_empty():
		MilitaryManager._remove_army(a["id"])
		return
	_border_battle(a, pid, f, g, detected)


func _border_battle(a: Dictionary, pid: int, f: int, g: int, detected: bool) -> void:
	var fr: Dictionary = front(g, f)
	var bunker: int = level(pid, "bunker")
	var trench: int = level(pid, "trench")
	var outpost: int = level(pid, "outpost")
	var defense: float = front_defense(g, f) * (1.0 + 0.10 * trench) * (1.0 + 0.12 * bunker) \
			+ 5.0 * outpost + 10.0 * bunker
	if defense <= 0.0:
		if fr["units"].is_empty() and fronts.has("%d>%d" % [g, f]) and fort_score(pid) == 0:
			fronts.erase("%d>%d" % [g, f])
		return
	if not detected and level(pid, "surveil") == 0:
		defense *= 0.75
	# Saldırı: arazi kara birliklerini, hava savunması hava birliklerini zayıflatır.
	var terrain_mod: float = GeneralManager.terrain_mod(a, float(TERRAIN.get(provinces[pid]["terrain"], TERRAIN["plain"])["att"]))
	var aa: int = level(pid, "aa")
	var land: Dictionary = {}
	var air: Dictionary = {}
	for u: String in a["units"]:
		if AIR_UNITS.has(u):
			air[u] = a["units"][u]
		else:
			land[u] = a["units"][u]
	var att: float = MilitaryManager.power_attack(land, f) * terrain_mod \
			+ MilitaryManager.power_attack(air, f) * maxf(0.2, 1.0 - 0.15 * aa)
	if a.get("landing", false):
		att *= NavalManager.landing_mult(f)
	var rc: int = int(provinces[pid]["city"])
	att *= _rng.randf_range(0.9, 1.1) * (1.0 + (AirManager.ground_mult(f, rc) - 1.0) * GeneralManager.cas_factor(a))
	att *= SupplyManager.battle_mult(SupplyManager.army_ratio(a)) * GeneralManager.attack_mult(a)
	defense *= _rng.randf_range(0.9, 1.1) * AirManager.ground_mult(g, rc)
	defense *= (0.7 + 0.3 * SupplyManager.front_ratio(g, f)) * GeneralManager.front_defense_mult(g, f)
	var p: int = GameManager.PLAYER_ID
	var involves: bool = f == p or g == p
	var pname: String = provinces[pid]["name"]
	var a_before: int = MilitaryManager.units_count(a["units"])
	var d_before: int = MilitaryManager.units_count(fr["units"])
	if att > defense:
		# Sınır yarıldı: cephe dağılır, tahkimat hasar görür, ordu yoluna devam eder.
		a["units"] = MilitaryManager._scale(a["units"], clampf(1.0 - 0.6 * defense / att, 0.3, 1.0))
		fr["units"] = MilitaryManager._scale(fr["units"], clampf(0.5 - 0.4 * att / maxf(defense, 1.0), 0.1, 0.5))
		fr["entrench"] = float(fr["entrench"]) * 0.3
		GeneralManager.after_battle(a, true, false)
		GeneralManager.front_battle(g, f, false)
		for t: String in ["bunker", "trench", "outpost"]:
			if level(pid, t) > 0:
				forts[pid][t] = level(pid, t) - 1
		border_battle.emit(provinces[pid]["center"], false)
		MilitaryManager.record_loss(f, a_before - MilitaryManager.units_count(a["units"]))
		MilitaryManager.record_loss(g, d_before - MilitaryManager.units_count(fr["units"]))
		if involves:
			GameManager.notify("⚔ %s ordusu %s'da sınırı yardı!" % [DiplomacyManager.get_faction_name(f), pname],
				"good" if f == p else "bad")
		if a["units"].is_empty():
			MilitaryManager._remove_army(a["id"])
	else:
		var ratio: float = att / maxf(defense, 1.0)
		a["units"] = MilitaryManager._scale(a["units"], clampf(1.0 - 0.6 * (1.0 - ratio * 0.5), 0.0, 0.8))
		fr["units"] = MilitaryManager._scale(fr["units"], clampf(1.0 - 0.3 * ratio, 0.5, 1.0))
		border_battle.emit(provinces[pid]["center"], true)
		GeneralManager.after_battle(a, false, a["units"].is_empty())
		GeneralManager.front_battle(g, f, true)
		MilitaryManager.record_loss(f, a_before - MilitaryManager.units_count(a["units"]))
		MilitaryManager.record_loss(g, d_before - MilitaryManager.units_count(fr["units"]))
		if involves:
			GameManager.notify("⚔ %s saldırısı %s sınırında durduruldu, ordu geri çekiliyor." % [DiplomacyManager.get_faction_name(f), pname],
				"good" if g == p else "bad")
		var home: int = MilitaryManager._nearest_city(f, a["pos"])
		var old_to: int = a["to"]
		if a.get("landing", false):
			home = NavalManager.base_city(f)
		if a["units"].is_empty() or home < 0:
			MilitaryManager._remove_army(a["id"])
		else:
			a["retreat"] = true
			a["to"] = home
			if a.get("landing", false) and NavalManager.ports.has(old_to) and NavalManager.ports.has(home):
				a["path"] = [NavalManager.ports[old_to], NavalManager.ports[home]]
	changed.emit()


# --- Yapay zekâ -------------------------------------------------------------------------

## AIController her birkaç ayda bir çağırır.
func ai_manage(f: int) -> void:
	if not active:
		return
	var aggr: float = AIController.aggression(f)
	for g: int in neighbors_of(f):
		var war: bool = DiplomacyManager.is_at_war(f, g)
		var rel: float = DiplomacyManager.get_relation(f, g)
		var hostile: bool = war or rel < -25.0 or get_tension(f, g) > 60.0
		var fr: Dictionary = front(f, g)
		var have: float = front_defense(f, g)
		var want: float = 0.0
		if war:
			want = threat(f, g) * 0.6
		elif hostile:
			want = threat(f, g) * 0.35
		elif not DiplomacyManager.is_allied(f, g):
			want = threat(f, g) * 0.12
		# Duruş
		var st: int = 2 if war else (1 if hostile else 0)
		if int(fr["stance"]) != st:
			fr["stance"] = st
		if have < want:
			var best: int = -1
			var best_n: int = 4
			for cid: int in EconomyManager.cities_of(f):
				var n: int = MilitaryManager.units_count(EconomyManager.cities[cid]["garrison"])
				if n > best_n:
					best_n = n
					best = cid
			if best >= 0:
				assign(f, g, best, 0.25 if war else 0.15)
		elif not hostile and rel > 25.0 and not fr["units"].is_empty():
			withdraw(f, g, 0.5)
		# Tahkimat: önce karakollar (istihbarat), tehdit varsa siper/bunker/hava savunma.
		var ps: Array[int] = border_provinces(f, g)
		if ps.is_empty():
			continue
		var gold: float = EconomyManager.faction_totals(f)["gold"]
		var order: Array[String] = ["outpost"]
		if hostile:
			order = ["outpost", "trench", "bunker", "aa", "minefield", "radar", "surveil"]
			order.shuffle()
			order.push_front("outpost")
		if gold > (60.0 if hostile else 140.0) + 60.0 * aggr:
			var pid: int = ps[_rng.randi() % ps.size()]
			for t: String in order:
				if (t != "outpost" or level(pid, "outpost") < (2 if hostile else 1)) and fortify(f, pid, t) == "":
					break
