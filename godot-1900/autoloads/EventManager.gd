extends Node
## Tarihsel olaylar ve krizler: küresel çarpanlar uygular, seçim gerektirenleri oyuncuya sorar.

signal event_fired(event: Dictionary)
signal choice_requested(event: Dictionary)

## { "id", "until", "mods", "scope": Array (boşsa herkes), "exempt": Array }
var active: Array[Dictionary] = []
var _fired: Dictionary = {}


func _ready() -> void:
	GameManager.month_passed.connect(_on_month)


func reset() -> void:
	active.clear()
	_fired.clear()


func mult(key: String, faction: int) -> float:
	var m: float = 1.0
	for e: Dictionary in active:
		if e["mods"].has(key) and _applies(e, faction):
			m *= float(e["mods"][key])
	return m


func add(key: String, faction: int) -> float:
	var s: float = 0.0
	for e: Dictionary in active:
		if e["mods"].has(key) and _applies(e, faction):
			s += float(e["mods"][key])
	return s


func is_active(event_id: String) -> bool:
	for e: Dictionary in active:
		if e["id"] == event_id:
			return true
	return false


func _applies(e: Dictionary, faction: int) -> bool:
	if not e["scope"].is_empty() and not e["scope"].has(faction):
		return false
	for tech_id: String in e["exempt"]:
		if TechManager.has(faction, tech_id):
			return false
	return true


func _on_month(year: int, month: int) -> void:
	var now: int = GameManager.total_months()
	active = active.filter(func(e: Dictionary) -> bool: return e["until"] > now)
	for ev: Dictionary in GameManager.events:
		if _fired.has(ev["id"]) or int(ev["year"]) != year or int(ev["month"]) != month:
			continue
		_fired[ev["id"]] = true
		_start(ev, now)


func _start(ev: Dictionary, now: int) -> void:
	active.append({
		"id": ev["id"], "until": now + int(ev["duration"]), "mods": ev["mods"],
		"scope": [], "exempt": ev.get("exempt_techs", []),
	})
	EconomyManager.invalidate()
	GameManager.notify("📜 %s" % ev["title"], "event")
	event_fired.emit(ev)
	choice_requested.emit(ev)   # tarihi olaylar da kartla gösterilir (seçenek yoksa "Anladım")


## Oyuncuya özel karar penceresi (ör. barış teklifi). choices: [{label, text, action: Callable}]
func ask_player(title: String, text: String, choices: Array) -> void:
	choice_requested.emit({ "id": "ask", "title": title, "text": text, "choices": choices, "duration": 0 })


## Oyuncunun seçimi: bedeli öder ve yalnızca oyuncuya özel çarpanı ekler.
func resolve_choice(ev: Dictionary, index: int) -> String:
	var opt: Dictionary = ev["choices"][index]
	if opt.has("action"):   # diplomatik teklifler gibi kalıcı etki bırakmayan seçimler
		(opt["action"] as Callable).call()
		return ""
	var cost: Dictionary = opt.get("cost", {})
	if not cost.is_empty() and not EconomyManager.spend(GameManager.PLAYER_ID, cost):
		return "Yetersiz kaynak"
	active.append({
		"id": ev["id"] + "_player", "until": GameManager.total_months() + int(ev["duration"]),
		"mods": opt["player_mods"], "scope": [GameManager.PLAYER_ID], "exempt": [],
	})
	EconomyManager.invalidate()
	return ""
