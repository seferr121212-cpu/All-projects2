extends Node
## Teknoloji ağacı: çağlar, araştırma (Bilim stoğu harcanır), bonuslar ve kilitler.

signal tech_researched(faction: int, tech_id: String)

var techs: Dictionary = {}      # id -> tanım (+ "era" indeksi)
var eras: Array = []
var researched: Dictionary = {} # faction -> { tech_id: true }
var queue: Array[String] = []   # oyuncunun araştırma kuyruğu
const CATEGORIES: Dictionary = {
	"economy": { "name": "Ekonomi", "color": Color("fbbf24") },
	"military": { "name": "Askeri", "color": Color("f87171") },
	"naval": { "name": "Deniz", "color": Color("38bdf8") },
	"science": { "name": "Bilim", "color": Color("a78bfa") },
}


func _ready() -> void:
	GameManager.month_passed.connect(func(_y: int, _m: int) -> void: _process_queue())
	eras = GameManager.tech_tree.get("eras", [])
	for i: int in eras.size():
		for t: Dictionary in eras[i]["techs"]:
			t["era"] = i
			techs[t["id"]] = t


func reset() -> void:
	queue.clear()
	researched.clear()
	for f: int in GameManager.CITY_COUNT:
		researched[f] = {}


func get_era_index() -> int:
	var idx: int = 0
	for i: int in eras.size():
		if GameManager.get_year() >= int(eras[i]["start_year"]):
			idx = i
	return idx


func get_era_name() -> String:
	return String(eras[get_era_index()]["name"]) if not eras.is_empty() else ""


func has(faction: int, tech_id: String) -> bool:
	return researched.get(faction, {}).has(tech_id)


func researched_count(faction: int) -> int:
	return researched.get(faction, {}).size()


## Boş string = araştırılabilir; aksi halde sebep.
func availability(faction: int, tech_id: String) -> String:
	var t: Dictionary = techs.get(tech_id, {})
	if t.is_empty():
		return "Geçersiz"
	if has(faction, tech_id):
		return "Araştırıldı"
	if int(t["era"]) > get_era_index():
		return "%d yılında açılır" % int(eras[t["era"]]["start_year"])
	for req: String in t["requires"]:
		if not has(faction, req):
			return "Gerekli: %s" % techs[req]["name"]
	return ""


func cost(faction: int, tech_id: String) -> int:
	var c: float = float(techs[tech_id]["cost"])
	if DiplomacyManager.get_ideology(faction) == "technocrat":
		c *= 0.85
	return roundi(c)


func research(faction: int, tech_id: String) -> String:
	var err: String = availability(faction, tech_id)
	if err != "":
		return err
	if not EconomyManager.spend(faction, { "science": float(cost(faction, tech_id)) }):
		return "Yetersiz Bilim"
	_grant(faction, tech_id)
	return ""


func _grant(faction: int, tech_id: String) -> void:
	researched[faction][tech_id] = true
	EconomyManager.invalidate()
	if faction == GameManager.PLAYER_ID:
		GameManager.notify("Araştırıldı: %s" % techs[tech_id]["name"], "good")
	tech_researched.emit(faction, tech_id)


## Casusluk: bedelsiz ve çağ/gereksinim kontrolsüz teknoloji verir.
func grant_free(faction: int, tech_id: String) -> void:
	if not has(faction, tech_id):
		_grant(faction, tech_id)


func available_techs(faction: int) -> Array[String]:
	var out: Array[String] = []
	for id: String in techs:
		if availability(faction, id) == "":
			out.append(id)
	return out


func bonus(faction: int, key: String) -> float:
	var total: float = 0.0
	for id: String in researched.get(faction, {}):
		total += float(techs[id]["effects"].get(key, 0.0))
	return total


func is_building_unlocked(faction: int, building_id: String) -> bool:
	var req: String = GameManager.buildings[building_id].get("requires_tech", "")
	return req == "" or has(faction, req)


func is_ship_unlocked(faction: int, ship_id: String) -> bool:
	var req: String = GameManager.ships[ship_id].get("requires_tech", "")
	return req == "" or has(faction, req)


func is_unit_unlocked(faction: int, unit_id: String) -> bool:
	var req: String = GameManager.units[unit_id].get("requires_tech", "")
	return req == "" or has(faction, req)


# --- Araştırma kuyruğu (oyuncu) ------------------------------------------------------

func enqueue(tech_id: String) -> String:
	if has(GameManager.PLAYER_ID, tech_id):
		return "Zaten araştırıldı"
	if queue.has(tech_id):
		queue.erase(tech_id)
		return ""
	if queue.size() >= 5:
		return "Kuyruk dolu (en fazla 5)"
	# Önce eksik gereksinimleri sıraya koy.
	for req: String in techs[tech_id]["requires"]:
		if not has(GameManager.PLAYER_ID, req) and not queue.has(req):
			enqueue(req)
	queue.append(tech_id)
	_process_queue()
	return ""


func _process_queue() -> void:
	var p: int = GameManager.PLAYER_ID
	while not queue.is_empty():
		var t: String = queue[0]
		if has(p, t):
			queue.pop_front()
			continue
		var av: String = availability(p, t)
		if av != "":
			return   # çağ veya gereksinim bekleniyor
		if research(p, t) == "":
			queue.pop_front()
		else:
			return


## Bilim stoğunun bu teknolojinin maliyetine oranı (0..1).
func progress(faction: int, tech_id: String) -> float:
	return clampf(EconomyManager.faction_totals(faction)["science"] / maxf(1.0, cost(faction, tech_id)), 0.0, 1.0)
