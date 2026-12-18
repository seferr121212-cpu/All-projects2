extends Node
## 9 yapay zeka devletinin aylık kararları: inşaat, araştırma, eğitim, diplomasi ve savaş.

const PEACE_YEARS: int = 12          # Oyunun ilk yıllarında saldırı yok
const DIPLOMACY_PERIOD: int = 3      # Kaç ayda bir diplomasi kararı

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	GameManager.month_passed.connect(_on_month)


func _on_month(year: int, _month: int) -> void:
	if GameManager.ended:
		return
	var month_index: int = GameManager.total_months()
	for f: int in DiplomacyManager.alive_factions():
		if f == GameManager.PLAYER_ID:
			continue
		_build(f)
		_research(f)
		_train(f)
		_military(f)
		if (month_index + f) % 3 == 1:
			BorderManager.ai_manage(f)
		if (month_index + f) % 4 == 2:
			NavalManager.ai_manage(f)
			_mobilize(f)
		if (month_index + f) % 12 == 5:
			FinanceManager.ai_manage(f)
		if (month_index + f) % DIPLOMACY_PERIOD == 0:
			_diplomacy(f, year)


func reset() -> void:
	_peace_offer.clear()
	_alliance_offer.clear()


func aggression(f: int) -> float:
	var base: float = float(GameManager.get_ideology(DiplomacyManager.get_ideology(f)).get("aggression", 0.5))
	var diff_mult: float = [0.6, 1.0, 1.3, 1.6][GameManager.difficulty]
	# Büyük devletler daha az saldırganlaşır (kartopu etkisini sınırlar).
	var size_damp: float = maxf(0.04, pow(0.5, float(EconomyManager.cities_of(f).size() - 1)))
	return base * diff_mult * size_damp * EventManager.mult("aggression_mult", f)


# --- Ekonomi ---------------------------------------------------------------------

func _build(f: int) -> void:
	var aggr: float = aggression(f)
	var ideo: String = DiplomacyManager.get_ideology(f)
	for id: int in EconomyManager.cities_of(f):
		var c: Dictionary = EconomyManager.cities[id]
		# Belediyenin (CityAI) kamu binaları kuyruğu tıkamasın: yalnız üretim binası bekliyorsa atla.
		var busy: bool = false
		for q: Dictionary in c["queue"]:
			if not GameManager.buildings[q["building"]].get("civic", false):
				busy = true
		if busy or c["queue"].size() >= 4:
			continue
		var rates: Dictionary = EconomyManager.get_city_rates(id)
		var best: String = ""
		var best_score: float = 0.0
		for bid: String in GameManager.buildings:
			if GameManager.buildings[bid].get("civic", false) or EconomyManager.can_build(id, bid) != "":
				continue
			var s: float = _building_score(bid, c, rates, aggr, ideo)
			s *= _rng.randf_range(0.8, 1.2)
			if s > best_score:
				best_score = s
				best = bid
		if best != "":
			EconomyManager.start_build(id, best)


func _building_score(bid: String, c: Dictionary, rates: Dictionary, aggr: float, ideo: String) -> float:
	var have: int = c["buildings"].get(bid, 0)
	match bid:
		"farm":
			return 3.5 if rates["food"] < 0.8 else (0.5 if have < 2 else 0.2)
		"barracks":
			# İlk kışla her devlet için öncelikli: kışlasız şehir savunmasızdır.
			return 2.4 if have == 0 else (0.3 + aggr * 1.8) * (0.35 if have < 2 else 0.1)
		"university":
			return (0.7 + (0.9 if ideo == "technocrat" else 0.0)) / (1.0 + have * 0.4)
		"harbor":
			return 1.6 / (1.0 + have * 2.0)
		"bank", "hospital":
			return 0.9 / (1.0 + have * 0.6)
		"factory", "market":
			return 1.1 / (1.0 + have * 0.3)
		_:
			# İleri çağ binaları: etkileri güçlü, hemen tercih edilir.
			return 2.0 / (1.0 + have * 0.5)


func _research(f: int) -> void:
	var best: String = ""
	var best_cost: int = 1 << 30
	for id: String in TechManager.available_techs(f):
		if id == "fusion_project":
			continue  # Bilimsel zafer yalnızca oyuncu için.
		var cost: int = TechManager.cost(f, id)
		if cost < best_cost and EconomyManager.can_afford(f, { "science": float(cost) }):
			best_cost = cost
			best = id
	if best != "":
		TechManager.research(f, best)


var _peace_offer: Dictionary = {}   # f -> oyuncuya son barış teklifi ayı


var _alliance_offer: Dictionary = {}  # f -> oyuncuya son ittifak teklifi ayı


## Yapay zekâ oyuncuyla ittifakı kendiliğinden kuramaz; oyuncu kabul etmeli.
func _offer_alliance_to_player(f: int) -> void:
	_alliance_offer[f] = GameManager.total_months()
	var p: int = GameManager.PLAYER_ID
	var fname: String = DiplomacyManager.get_faction_name(f)
	var wars: PackedStringArray = []
	for e: int in DiplomacyManager.enemies_of(f):
		wars.append(DiplomacyManager.get_faction_name(e))
	EventManager.ask_player("İttifak teklifi: %s" % fname,
		"%s seninle ittifak kurmak istiyor.%s" % [fname,
			(" Şu an savaşta olduğu devletler: %s — kabul edersen onlarla savaşa girebilirsin." % ", ".join(wars)) if not wars.is_empty() else ""],
		[
			{ "label": "İttifakı kabul et", "text": "Müttefik olursunuz; saldırıya uğrayan müttefike yardım edilir.",
				"action": func() -> void:
					if not DiplomacyManager.is_allied(f, p) and not DiplomacyManager.is_at_war(f, p):
						DiplomacyManager.alliances[DiplomacyManager._key(f, p)] = true
						DiplomacyManager.add_relation(f, p, 10.0)
						GameManager.notify("🤝 %s ile ittifak kuruldu." % fname, "good") },
			{ "label": "Reddet", "text": "İlişki biraz düşer.",
				"action": func() -> void: DiplomacyManager.add_relation(f, p, -5.0) },
		])


func _offer_peace_to_player(f: int) -> void:
	_peace_offer[f] = GameManager.total_months()
	var p: int = GameManager.PLAYER_ID
	var fname: String = DiplomacyManager.get_faction_name(f)
	var tribute: int = maxi(0, roundi(EconomyManager.faction_totals(f)["gold"] * 0.25))
	EventManager.ask_player("Barış teklifi: %s" % fname,
		"%s savaştan yoruldu (yorgunluk %d%%) ve barış istiyor.%s" % [fname, roundi(MilitaryManager.get_exhaustion(f)),
			" Tazminat olarak %d altın teklif ediyor." % tribute if tribute > 0 else ""],
		[
			{ "label": "Barışı kabul et", "text": "Savaş biter, ilişki +15%s." % (", +%d altın" % tribute if tribute > 0 else ""),
				"action": func() -> void:
					if DiplomacyManager.is_at_war(f, p):
						DiplomacyManager.wars.erase(DiplomacyManager._key(f, p))
						DiplomacyManager.add_relation(f, p, 15.0)
						if tribute > 0:
							EconomyManager.spend(f, { "gold": float(tribute) })
							var mc: int = DiplomacyManager.main_city(p)
							if mc >= 0:
								EconomyManager.cities[mc]["stock"]["gold"] += float(tribute)
						EconomyManager.invalidate()
						GameManager.notify("🕊 %s ile barış imzalandı." % fname, "good") },
			{ "label": "Reddet, savaşa devam", "text": "Savaş sürer; yorgunluk artmaya devam eder.",
				"action": func() -> void: pass },
		])


func _mobilize(f: int) -> void:
	var war: bool = DiplomacyManager.is_at_war_any(f)
	var lvl: int = 0
	if war:
		lvl = 2 if aggression(f) > 0.5 and MilitaryManager.can_mobilize(f, 2) == "" else 1
	elif aggression(f) > 0.7:
		lvl = 1
	if lvl != MilitaryManager.mob_level(f):
		MilitaryManager.set_mobilization(f, lvl)
	# Bakım bütçeyi eziyorsa barışta piyadenin bir kısmını terhis et.
	if not war and (EconomyManager.faction_rates(f)["gold"] < -0.5 \
			or FinanceManager.total_expense(f) > FinanceManager.gross_income(f) * 0.55) \
			and _threat(f) < MilitaryManager.faction_power(f):
		var best_c: int = -1
		var best_u: String = ""
		var best_n: int = 4
		for cid: int in EconomyManager.cities_of(f):
			var g: Dictionary = EconomyManager.cities[cid]["garrison"]
			for uid: String in g:
				if int(g[uid]) > best_n:
					best_n = int(g[uid])
					best_c = cid
					best_u = uid
		if best_c >= 0:
			MilitaryManager.demobilize(best_c, best_u, best_n / 4)


func _train(f: int) -> void:
	var war: bool = DiplomacyManager.is_at_war_any(f)
	var threat: float = _threat(f)
	var mine: float = MilitaryManager.faction_power(f)
	var threatened: bool = threat > mine * 1.3
	if EconomyManager.faction_totals(f)["gold"] < 0.0:
		return
	# Bütçe tavanı: bakım brüt gelirin barışta %40'ını, savaşta/tehditte %70'ini aşmasın.
	var cap: float = 0.7 if (war or threatened) else 0.4
	if FinanceManager.total_expense(f) > FinanceManager.gross_income(f) * cap:
		return
	var chance: float = 0.9 if threatened else 0.2 + aggression(f) * 0.5
	for id: int in EconomyManager.cities_of(f):
		var c: Dictionary = EconomyManager.cities[id]
		if not c["train_queue"].is_empty() or _rng.randf() > chance:
			continue
		# Savaşta, zengin şehir: bütün bir tümen (birleşik silah bonusu).
		if war and _rng.randf() < 0.5:
			var ts: Array = MilitaryManager.templates_of(f)
			var done: bool = false
			for ti: int in range(ts.size() - 1, -1, -1):
				if MilitaryManager.train_template(id, ti) == "":
					done = true
					break
			if done:
				continue
		# Tehdit altında savunma, değilse saldırı gücü en yüksek birlik.
		var key: String = "defense" if threatened and not war else "attack"
		var best: String = ""
		var best_val: float = 0.0
		for uid: String in GameManager.units:
			var u: Dictionary = GameManager.units[uid]
			var raw: float = float(u["defense"]) if key == "defense" else float(u["attack"]) + 0.5 * float(u["defense"])
			var v: float = raw / (float(MilitaryManager.unit_cost(f, uid)["gold"]) * 0.05 + 1.0)
			if MilitaryManager.can_train(id, uid) == "" and v > best_val:
				best_val = v
				best = uid
		if best != "":
			MilitaryManager.queue_train(id, best)


## Komşu ve düşmanların bize yöneltebileceği en büyük saldırı gücü.
func _threat(f: int) -> float:
	var t: float = 0.0
	var seen: Dictionary = {}
	for e: int in DiplomacyManager.enemies_of(f):
		seen[e] = true
		t += MilitaryManager.faction_power(e)
	if BorderManager.active:
		for g: int in BorderManager.neighbors_of(f):
			if not seen.has(g) and not DiplomacyManager.is_allied(f, g):
				t = maxf(t, MilitaryManager.faction_power(g) * (0.5 + aggression(g)))
	return t


# --- Savaş -------------------------------------------------------------------------

func _military(f: int) -> void:
	for enemy: int in DiplomacyManager.enemies_of(f):
		var border_def: float = BorderManager.front_defense(enemy, f) * 1.3
		for src_id: int in EconomyManager.cities_of(f):
			var src: Dictionary = EconomyManager.cities[src_id]
			var my_power: float = MilitaryManager.power_attack(src["garrison"], f)
			if my_power <= 0.0:
				continue
			var best_target: int = -1
			var best_dist: float = INF
			for tid: int in EconomyManager.cities_of(enemy):
				var d: float = src["pos"].distance_to(EconomyManager.cities[tid]["pos"])
				if d < best_dist and my_power >= MilitaryManager.city_defense(tid) * 1.8 + border_def:
					best_dist = d
					best_target = tid
			if best_target >= 0:
				MilitaryManager.order_move(src_id, best_target, 1.0)


func _diplomacy(f: int, year: int) -> void:
	var others: Array[int] = []
	for o: int in DiplomacyManager.alive_factions():
		if o != f:
			others.append(o)
	if others.is_empty():
		return
	others.shuffle()

	# Barış: savaşta zayıf düşen taraf barış ister (oyuncuya teklif etmez).
	for e: int in DiplomacyManager.enemies_of(f):
		var tired: bool = MilitaryManager.get_exhaustion(f) > 75.0 or EconomyManager.faction_totals(f)["gold"] < 0.0
		if e != GameManager.PLAYER_ID and DiplomacyManager.war_months(f, e) >= 12 \
				and (MilitaryManager.faction_power(f) < MilitaryManager.faction_power(e) * 0.7 or tired):
			DiplomacyManager.make_peace(f, e)
		elif e == GameManager.PLAYER_ID and tired and DiplomacyManager.war_months(f, e) >= 18 \
				and GameManager.total_months() - int(_peace_offer.get(f, -999)) >= 24:
			_offer_peace_to_player(f)

	# Ticaret
	if DiplomacyManager.routes_of(f).size() < DiplomacyManager.MAX_ROUTES and TechManager.has(f, "railways"):
		for o: int in others:
			if not DiplomacyManager.has_route(f, o) and not DiplomacyManager.is_at_war(f, o) \
					and DiplomacyManager.get_relation(f, o) > 0.0:
				DiplomacyManager.propose_trade(f, o)
				break

	# İttifak
	if DiplomacyManager.allies_of(f).size() < 3:
		for o: int in others:
			if not DiplomacyManager.is_allied(f, o) and not DiplomacyManager.is_at_war(f, o) \
					and DiplomacyManager.alliance_score(f, o) >= DiplomacyManager.ALLIANCE_THRESHOLD + 10.0:
				if o == GameManager.PLAYER_ID:
					if GameManager.total_months() - int(_alliance_offer.get(f, -999)) >= 36:
						_offer_alliance_to_player(f)
						break
					continue
				DiplomacyManager.propose_alliance(f, o)
				break

	# Saldırı kararı
	if year < int(GameManager.START_YEAR) + PEACE_YEARS or DiplomacyManager.is_at_war_any(f):
		return
	if _rng.randf() > aggression(f) * 0.04:
		return
	var my_power: float = MilitaryManager.faction_power(f)
	var my_city: int = DiplomacyManager.main_city(f)
	var target: int = -1
	var best_score: float = -INF
	for o: int in others:
		if DiplomacyManager.is_allied(f, o):
			continue
		var their: float = MilitaryManager.faction_power(o)
		var dist: float = EconomyManager.cities[my_city]["pos"].distance_to(EconomyManager.cities[DiplomacyManager.main_city(o)]["pos"])
		# Koalisyon: 4+ şehirli devlete karşı herkes daha cesur olur.
		var ratio_needed: float = 1.1 if EconomyManager.cities_of(o).size() >= 4 else 1.5
		if my_power < their * ratio_needed:
			continue
		var score: float = my_power / maxf(1.0, their) - dist / 3000.0 - DiplomacyManager.get_relation(f, o) / 100.0
		if score > best_score:
			best_score = score
			target = o
	if target >= 0:
		DiplomacyManager.declare_war(f, target)
