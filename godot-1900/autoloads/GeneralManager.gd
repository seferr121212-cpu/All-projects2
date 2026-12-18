extends Node
## Komutanlar (HOI4 tarzı): her devletin generalleri; saldırı, savunma, lojistik ve planlama yeteneği,
## özellikler, deneyim ve rütbe. Görevler: Yedek, Taarruz ordusu (gönderilen ordulara komuta eder),
## Cephe (bir sınırdaki birlikleri yönetir).

signal changed

const RANKS: Array[String] = ["Tuğgeneral", "Tümgeneral", "Korgeneral", "Orgeneral", "Mareşal"]
const RANK_XP: Array[int] = [0, 24, 60, 120, 220]
const SKILL_MAX: int = 6
const RETIRE_AGE: int = 67
const TRAITS: Dictionary = {
	"offensive": { "name": "Taarruz Doktrini", "icon": "⚔", "desc": "Komuta ettiği orduların saldırısı +%10" },
	"defensive": { "name": "Savunma Ustası", "icon": "🛡", "desc": "Cephe savunması +%15" },
	"logistician": { "name": "Lojistik Dehası", "icon": "📦", "desc": "İkmal kapasitesi +%33" },
	"mountaineer": { "name": "Dağ Kurdu", "icon": "⛰", "desc": "Dağ, orman ve nehir cezası yarıya iner" },
	"armor": { "name": "Zırh Komutanı", "icon": "🛞", "desc": "Tank ve mekanize birliklerin saldırısı +%20" },
	"air_coord": { "name": "Hava-Kara Koordinasyonu", "icon": "✈", "desc": "Yakın hava desteğinin etkisi +%50" },
	"entrencher": { "name": "Siper Ustası", "icon": "⛏", "desc": "Cephede mevzilenme iki kat hızlı" },
	"reckless": { "name": "Gözü Kara", "icon": "🔥", "desc": "Saldırı +%15 ama kayıplar +%20" },
	"winter": { "name": "Kış Savaşçısı", "icon": "❄", "desc": "Kış ikmal cezası yok, kışın saldırı +%5" },
}
const CULTURE: Dictionary = {
	"Ankara": [["Ahmet", "Mehmet", "Kemal", "Halil", "Nuri", "Fahri", "Cevat", "Rıza", "Selim", "Kâzım", "Murat", "Osman"],
		["Yılmaz", "Demirci", "Kaya", "Aksoy", "Tunalı", "Ergin", "Karaca", "Uysal", "Erdem", "Soylu", "Arıkan", "Toprak"]],
	"Berlin": [["Karl", "Friedrich", "Heinrich", "Otto", "Wilhelm", "Hans", "Ernst", "Walter", "Klaus", "Dieter"],
		["Brandt", "Keller", "Vogel", "Hartmann", "Schreiber", "Lindner", "Kraus", "Albrecht", "Winter", "Neumann"]],
	"Paris": [["Louis", "Henri", "Jean", "Pierre", "Charles", "Marcel", "Émile", "Gaston", "Lucien", "André"],
		["Durand", "Moreau", "Lefèvre", "Girard", "Bonnet", "Rousseau", "Fontaine", "Mercier", "Chevalier", "Lambert"]],
	"Londra": [["Arthur", "George", "Edward", "William", "Henry", "Thomas", "Frederick", "Albert", "Hugh", "Charles"],
		["Hastings", "Whitmore", "Ashford", "Pembroke", "Carlisle", "Harding", "Lockwood", "Fairfax", "Grantham", "Holloway"]],
	"Moskova": [["Ivan", "Aleksandr", "Mikhail", "Nikolai", "Sergei", "Pavel", "Dmitri", "Viktor", "Grigori", "Andrei"],
		["Volkov", "Sokolov", "Orlov", "Lebedev", "Morozov", "Belov", "Kuznetsov", "Petrov", "Zaitsev", "Gromov"]],
	"Roma": [["Giuseppe", "Luigi", "Enrico", "Vittorio", "Carlo", "Umberto", "Alberto", "Giovanni", "Marco", "Paolo"],
		["Bianchi", "Ferraro", "Colombo", "Ricci", "Marino", "Greco", "Bruno", "Gallo", "Conti", "Costa"]],
	"Kahire": [["Ahmed", "Mahmud", "Hasan", "Ömer", "Yusuf", "Halid", "Tarık", "Selim", "Kerim", "Adil"],
		["el-Masri", "Fahmi", "Saleh", "Haddad", "Mansur", "Nasir", "Rahman", "Said", "Halabi", "Kamil"]],
	"Tokyo": [["Hiroshi", "Takeshi", "Kenji", "Masao", "Isamu", "Yoshio", "Kazuo", "Shiro", "Tadashi", "Akira"],
		["Tanaka", "Watanabe", "Kobayashi", "Mori", "Ishikawa", "Fujita", "Okada", "Hayashi", "Kondo", "Sakamoto"]],
	"Pekin": [["Wei", "Jian", "Ming", "Hao", "Lei", "Jun", "Qiang", "Bo", "Tao", "Peng"],
		["Zhang", "Liu", "Chen", "Yang", "Zhao", "Huang", "Zhou", "Wu", "Xu", "Sun"]],
	"Washington": [["John", "James", "Robert", "Samuel", "Walter", "Douglas", "Raymond", "Harold", "Franklin", "Eugene"],
		["Mitchell", "Porter", "Bradley", "Sullivan", "Crawford", "Hayes", "Whitfield", "Monroe", "Garrison", "Reed"]],
}

var generals: Dictionary = {}    # id -> { id, owner, name, atk, def, log, plan, traits, xp, rank, born, assign, army, era, skin, wins, losses }
var _next_id: int = 1
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	GameManager.month_passed.connect(_on_month)
	MilitaryManager.army_spawned.connect(_on_army_spawned)
	MilitaryManager.army_removed.connect(_on_army_removed)


func reset() -> void:
	generals.clear()
	_next_id = 1


## Yeni oyun: her devlete iki komutan.
func setup_world() -> void:
	reset()
	for f: int in DiplomacyManager.alive_factions():
		for i: int in 2:
			var g: Dictionary = _create(f)
			if f == GameManager.PLAYER_ID and i == 0:
				g["assign"] = "army"


func _create(f: int) -> Dictionary:
	var pool: Array = CULTURE.get(DiplomacyManager.get_faction_name(f), CULTURE["Ankara"])
	var nm: String = "%s %s" % [pool[0][_rng.randi() % pool[0].size()], pool[1][_rng.randi() % pool[1].size()]]
	var pts: Array[int] = [1, 1, 1, 1]
	for i: int in 3 + _rng.randi() % 3:
		pts[_rng.randi() % 4] += 1
	var traits: Array = []
	if _rng.randf() < 0.75:
		traits.append(TRAITS.keys()[_rng.randi() % TRAITS.size()])
	var era: int = TechManager.get_era_index()
	var g: Dictionary = { "id": _next_id, "owner": f, "name": nm, "atk": mini(pts[0], 4), "def": mini(pts[1], 4),
		"log": mini(pts[2], 4), "plan": mini(pts[3], 4), "traits": traits, "xp": 0, "rank": 0,
		"born": int(GameManager.game_year) - _rng.randi_range(42, 56), "assign": "reserve", "army": -1,
		"era": era, "skin": _rng.randi() % 3, "wins": 0, "losses": 0 }
	generals[_next_id] = g
	_next_id += 1
	changed.emit()
	return g


func of(f: int) -> Array:
	var out: Array = []
	for id: int in generals:
		if int(generals[id]["owner"]) == f:
			out.append(generals[id])
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["rank"]) > int(b["rank"]) or int(a["rank"]) == int(b["rank"]) and int(a["id"]) < int(b["id"]))
	return out


func max_generals(f: int) -> int:
	return mini(8, 2 + EconomyManager.cities_of(f).size() / 2)


func recruit_cost(f: int) -> float:
	return 80.0 * (1.0 + 0.3 * of(f).size())


func can_recruit(f: int) -> String:
	if of(f).size() >= max_generals(f):
		return "Komutan sınırı (%d) — şehir sayısıyla artar" % max_generals(f)
	if float(EconomyManager.faction_totals(f)["gold"]) < recruit_cost(f):
		return "Yetersiz altın"
	return ""


func recruit(f: int) -> String:
	var err: String = can_recruit(f)
	if err != "":
		return err
	EconomyManager.spend(f, { "gold": recruit_cost(f) })
	var g: Dictionary = _create(f)
	if f == GameManager.PLAYER_ID:
		GameManager.notify("🎖 %s %s orduya katıldı." % [RANKS[0], g["name"]], "good")
	return ""


func dismiss(id: int) -> void:
	if generals.has(id):
		_free_army(generals[id])
		generals.erase(id)
		changed.emit()


func portrait(g: Dictionary) -> String:
	return "g_%d_%d" % [clampi(int(g["era"]), 0, 3), int(g["skin"])]


func title(g: Dictionary) -> String:
	return "%s %s" % [RANKS[int(g["rank"])], g["name"]]


func age(g: Dictionary) -> int:
	return int(GameManager.game_year) - int(g["born"])


func has_trait(g: Dictionary, t: String) -> bool:
	return (g["traits"] as Array).has(t)


func assign_text(g: Dictionary) -> String:
	var a: String = g["assign"]
	if a == "army":
		return "Taarruz ordusu" + (" (sahada)" if int(g["army"]) >= 0 else "")
	if a.begins_with("front:"):
		return "Cephe: %s sınırı" % DiplomacyManager.get_faction_name(int(a.substr(6)))
	return "Yedek"


func set_assign(id: int, a: String) -> String:
	if not generals.has(id):
		return "Komutan yok"
	var g: Dictionary = generals[id]
	if a.begins_with("front:"):
		for o: Dictionary in of(int(g["owner"])):
			if o != g and o["assign"] == a:
				o["assign"] = "reserve"   # bir cephede tek komutan
	if a != "army":
		_free_army(g)
	g["assign"] = a
	changed.emit()
	return ""


func _free_army(g: Dictionary) -> void:
	var aid: int = int(g["army"])
	if aid >= 0 and MilitaryManager.armies.has(aid):
		MilitaryManager.armies[aid].erase("general")
	g["army"] = -1


func general_of_army(a: Dictionary) -> Dictionary:
	var id: int = int(a.get("general", -1))
	return generals.get(id, {})


func general_of_front(f: int, g: int) -> Dictionary:
	var key: String = "front:%d" % g
	for o: Dictionary in of(f):
		if o["assign"] == key:
			return o
	return {}


# --- Etkiler ------------------------------------------------------------------------------

## Ordunun saldırı çarpanı (komutan yetenekleri + özellikler).
func attack_mult(a: Dictionary) -> float:
	var g: Dictionary = general_of_army(a)
	if g.is_empty():
		return 1.0
	var m: float = 1.0 + 0.05 * int(g["atk"]) + 0.03 * int(g["plan"])
	if has_trait(g, "offensive"):
		m += 0.10
	if has_trait(g, "reckless"):
		m += 0.15
	if has_trait(g, "armor"):
		var n: int = MilitaryManager.units_count(a["units"])
		var arm: int = int(a["units"].get("tank", 0)) + int(a["units"].get("mech", 0))
		m += 0.20 * float(arm) / maxf(1.0, n)
	if has_trait(g, "winter") and SupplyManager.winter_mult() < 1.0:
		m += 0.05
	return m


func front_defense_mult(f: int, e: int) -> float:
	var g: Dictionary = general_of_front(f, e)
	if g.is_empty():
		return 1.0
	return 1.0 + 0.05 * int(g["def"]) + 0.03 * int(g["plan"]) + (0.15 if has_trait(g, "defensive") else 0.0)


func terrain_mod(a: Dictionary, mod: float) -> float:
	var g: Dictionary = general_of_army(a)
	if not g.is_empty() and has_trait(g, "mountaineer"):
		return 1.0 - (1.0 - mod) * 0.5
	return mod


func cas_factor(a: Dictionary) -> float:
	var g: Dictionary = general_of_army(a)
	return 1.5 if not g.is_empty() and has_trait(g, "air_coord") else 1.0


func loss_mult(a: Dictionary) -> float:
	var g: Dictionary = general_of_army(a)
	return 1.2 if not g.is_empty() and has_trait(g, "reckless") else 1.0


func supply_mult_army(a: Dictionary) -> float:
	var g: Dictionary = general_of_army(a)
	if g.is_empty():
		return 1.0
	var m: float = 1.0 + 0.06 * int(g["log"]) + (0.33 if has_trait(g, "logistician") else 0.0)
	if has_trait(g, "winter") and SupplyManager.winter_mult() < 1.0:
		m /= SupplyManager.winter_mult()
	return m


func supply_mult_front(f: int, e: int) -> float:
	var g: Dictionary = general_of_front(f, e)
	if g.is_empty():
		return 1.0
	return 1.0 + 0.06 * int(g["log"]) + (0.33 if has_trait(g, "logistician") else 0.0)


func entrench_mult(f: int, e: int) -> float:
	var g: Dictionary = general_of_front(f, e)
	return 2.0 if not g.is_empty() and has_trait(g, "entrencher") else 1.0


# --- Savaş sonrası ---------------------------------------------------------------------------

## Ordu muharebesinden sonra deneyim, terfi ve şehit olma.
func after_battle(a: Dictionary, won: bool, destroyed: bool) -> void:
	var g: Dictionary = general_of_army(a)
	if g.is_empty():
		return
	_gain(g, 14 if won else 7)
	if won:
		g["wins"] = int(g["wins"]) + 1
	else:
		g["losses"] = int(g["losses"]) + 1
	var risk: float = 0.12 if destroyed else 0.02
	if _rng.randf() < risk:
		var f: int = int(g["owner"])
		if f == GameManager.PLAYER_ID or DiplomacyManager.is_at_war(f, GameManager.PLAYER_ID):
			GameManager.notify("🎖 %s muharebede şehit düştü." % title(g), "bad" if f == GameManager.PLAYER_ID else "good")
		dismiss(int(g["id"]))


func front_battle(f: int, e: int, held: bool) -> void:
	var g: Dictionary = general_of_front(f, e)
	if g.is_empty():
		return
	_gain(g, 9 if held else 5)
	if held:
		g["wins"] = int(g["wins"]) + 1
	else:
		g["losses"] = int(g["losses"]) + 1


func _gain(g: Dictionary, xp: int) -> void:
	g["xp"] = int(g["xp"]) + xp
	var r: int = int(g["rank"])
	while r < RANKS.size() - 1 and int(g["xp"]) >= RANK_XP[r + 1]:
		r += 1
		g["rank"] = r
		var sk: Array[String] = ["atk", "def", "log", "plan"]
		var k: String = sk[_rng.randi() % 4]
		g[k] = mini(SKILL_MAX, int(g[k]) + 1)
		var got: String = ""
		if _rng.randf() < 0.4:
			var free: Array = TRAITS.keys().filter(func(t: String) -> bool: return not has_trait(g, t))
			if not free.is_empty():
				got = free[_rng.randi() % free.size()]
				(g["traits"] as Array).append(got)
		if int(g["owner"]) == GameManager.PLAYER_ID:
			var txt: String = "🎖 %s terfi etti: %s" % [g["name"], RANKS[r]]
			if got != "":
				txt += " • yeni özellik: %s" % TRAITS[got]["name"]
			GameManager.notify(txt, "good")
	changed.emit()


# --- Ordular ---------------------------------------------------------------------------------

func _on_army_spawned(id: int) -> void:
	var a: Dictionary = MilitaryManager.armies.get(id, {})
	if a.is_empty():
		return
	var f: int = int(a["owner"])
	var best: Dictionary = {}
	for g: Dictionary in of(f):
		if g["assign"] == "army" and (int(g["army"]) < 0 or not MilitaryManager.armies.has(int(g["army"]))):
			if best.is_empty() or int(g["atk"]) + int(g["plan"]) > int(best["atk"]) + int(best["plan"]):
				best = g
	if best.is_empty():
		return
	best["army"] = id
	a["general"] = int(best["id"])
	changed.emit()


func _on_army_removed(id: int) -> void:
	for gid: int in generals:
		if int(generals[gid]["army"]) == id:
			generals[gid]["army"] = -1


func _on_month(y: int, m: int) -> void:
	if generals.is_empty():
		return
	for id: int in generals.keys():
		var g: Dictionary = generals[id]
		var f: int = int(g["owner"])
		if not DiplomacyManager.is_alive(f):
			generals.erase(id)
			continue
		var fa: String = g["assign"]
		if fa.begins_with("front:") and not DiplomacyManager.is_alive(int(fa.substr(6))):
			g["assign"] = "reserve"
		# Savaşta görev başındaki komutan her ay tecrübe kazanır.
		if fa.begins_with("front:") and DiplomacyManager.is_at_war(f, int(fa.substr(6))):
			_gain(g, 1)
		elif fa == "army" and MilitaryManager.armies.has(int(g["army"])):
			_gain(g, 2)
		if m == 0 and age(g) >= RETIRE_AGE:
			if f == GameManager.PLAYER_ID:
				GameManager.notify("🎖 %s %d yaşında emekliye ayrıldı." % [title(g), age(g)], "info")
			dismiss(id)
	# Komutansız kalan devlet: kurmaylardan biri ücretsiz tuğgeneralliğe terfi eder.
	for f: int in DiplomacyManager.alive_factions():
		if of(f).is_empty():
			var ng: Dictionary = _create(f)
			if f == GameManager.PLAYER_ID:
				ng["assign"] = "army"
				GameManager.notify("🎖 Kurmay subay %s tuğgeneralliğe terfi etti." % ng["name"], "info")
	_ai()


func _ai() -> void:
	for f: int in DiplomacyManager.alive_factions():
		if f == GameManager.PLAYER_ID:
			continue
		var gs: Array = of(f)
		if gs.size() < 2 and of(f).size() < max_generals(f) and float(EconomyManager.faction_totals(f)["gold"]) >= recruit_cost(f) * 0.5:
			EconomyManager.spend(f, { "gold": recruit_cost(f) * 0.5 })
			_create(f)
			gs = of(f)
		if gs.is_empty():
			continue
		var enemies: Array = DiplomacyManager.enemies_of(f)
		# En iyi saldırgan taarruza; diğerleri en tehlikeli sınırlara.
		gs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a["atk"]) + int(a["plan"]) > int(b["atk"]) + int(b["plan"]))
		var borders: Array = []
		var targets: Array = enemies.duplicate()
		if targets.is_empty():
			targets.assign(BorderManager.neighbors_of(f))
		for e: int in targets:
			borders.append([BorderManager.threat(f, e), e])
		borders.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
		var k: int = 0
		for i: int in gs.size():
			var g: Dictionary = gs[i]
			var want: String = "reserve"
			if i == 0 and not enemies.is_empty():
				want = "army"
			elif k < borders.size():
				want = "front:%d" % int(borders[k][1])
				k += 1
			if g["assign"] != want:
				set_assign(int(g["id"]), want)
