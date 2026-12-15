extends Node
## Dört zafer yolu (Askeri, Ekonomik, Bilimsel, Diplomatik), yenilgi ve süre sonu.

const ECONOMIC_GOLD: float = 12000.0
const ECONOMIC_ROUTES: int = 3
const DIPLOMATIC_ALLIES: int = 5


func _ready() -> void:
	GameManager.month_passed.connect(_on_month)
	TechManager.tech_researched.connect(_on_tech)
	MilitaryManager.city_captured.connect(func(_c: int, _n: int, _o: int) -> void: _check())


func _on_tech(faction: int, tech_id: String) -> void:
	if faction == GameManager.PLAYER_ID and tech_id == "fusion_project":
		GameManager.end_game(true, "Bilimsel Zafer!", "Uzay / Füzyon Projesi tamamlandı. İnsanlık yıldızlara uzanıyor.")


func _on_month(year: int, _m: int) -> void:
	_check()
	if year >= int(GameManager.END_YEAR) and not GameManager.ended:
		var p: int = GameManager.PLAYER_ID
		GameManager.end_game(false, "Süre Doldu (2026)", "Hiçbir zafer koşulu sağlanamadı.\nŞehir: %d  •  Teknoloji: %d  •  Müttefik: %d" % [
			EconomyManager.cities_of(p).size(), TechManager.researched_count(p), DiplomacyManager.allies_of(p).size()])


func progress(faction: int = 0) -> Dictionary:
	return {
		"military": "%d / %d şehir" % [EconomyManager.cities_of(faction).size(), GameManager.CITY_COUNT],
		"economic": "%d / %d Altın, %d / %d rota" % [
			int(EconomyManager.faction_totals(faction)["gold"]), int(ECONOMIC_GOLD),
			DiplomacyManager.routes_of(faction).size(), ECONOMIC_ROUTES],
		"scientific": "Füzyon Projesi: %s" % ("tamam" if TechManager.has(faction, "fusion_project") else "devam ediyor"),
		"diplomatic": "%d / %d müttefik" % [DiplomacyManager.allies_of(faction).size(), DIPLOMATIC_ALLIES],
	}


func _check() -> void:
	if GameManager.ended or EconomyManager.cities.is_empty():
		return
	var p: int = GameManager.PLAYER_ID
	var owned: int = EconomyManager.cities_of(p).size()
	if owned == 0:
		GameManager.end_game(false, "Yenilgi", "Son şehrini de kaybettin. Devletin tarihe karıştı.")
	elif owned == GameManager.CITY_COUNT:
		GameManager.end_game(true, "Askeri Zafer!", "Tüm şehirler senin hakimiyetin altında.")
	elif EconomyManager.faction_totals(p)["gold"] >= ECONOMIC_GOLD and DiplomacyManager.routes_of(p).size() >= ECONOMIC_ROUTES:
		GameManager.end_game(true, "Ekonomik Zafer!", "Küresel ticaret ağının tekeli sende.")
	elif DiplomacyManager.allies_of(p).size() >= DIPLOMATIC_ALLIES:
		GameManager.end_game(true, "Diplomatik Zafer!", "Dünya Birliği'nin lideri oldun.")
