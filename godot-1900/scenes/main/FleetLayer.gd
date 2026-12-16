extends Node2D
## Haritadaki donanmalar: her devletin filosu üs limanında ya da görev hedefinin açığında,
## en güçlü gemi türünün sprite'ı, bayrak ve gemi sayısıyla. Deniz savaşlarında patlama halkası.

const SHIP_PRIORITY: Array[String] = ["carrier", "missile_cruiser", "dreadnought", "destroyer", "submarine", "frigate"]
const SCALE: float = 0.42

var _sprites: Dictionary = {}   # f -> Sprite2D
var _info: Dictionary = {}      # f -> { pos, count, color, mission }
var _flashes: Array = []        # [{ pos, t }]
var _t: float = 0.0


func _ready() -> void:
	z_index = 5
	NavalManager.changed.connect(_rebuild)
	GameManager.month_passed.connect(func(_y: int, _m: int) -> void: _rebuild())
	NavalManager.naval_battle.connect(func(pos: Vector2, _a: int, _b: int) -> void:
		_flashes.append({ "pos": pos, "t": 0.0 }))
	_rebuild()


func _rebuild() -> void:
	_info.clear()
	var slot: Dictionary = {}   # aynı limandaki filoları yan yana diz
	for f: int in NavalManager.fleets:
		var n: int = NavalManager.ship_count(f)
		var base: int = NavalManager.base_city(f) if n > 0 else -1
		if n <= 0 or base < 0 or not NavalManager.ports.has(base):
			continue
		var fl: Dictionary = NavalManager.fleet(f)
		var at: int = base
		var tgt: int = int(fl["target"])
		if String(fl["mission"]) in ["blockade", "raid", "invasion"] and tgt >= 0:
			var best: float = INF
			for cid: int in EconomyManager.cities_of(tgt):
				if NavalManager.ports.has(cid):
					var d: float = (NavalManager.ports[cid] as Vector2).distance_to(NavalManager.ports[base])
					if d < best:
						best = d
						at = cid
		var pos: Vector2 = NavalManager.ports[at]
		var k: int = int(slot.get(at, 0))
		slot[at] = k + 1
		pos += Vector2(70.0 * k, 40.0 * k)
		if at != base:
			pos = pos.lerp(NavalManager.ports[base], 0.12)   # hedef limanın açığında
		var kind: String = "frigate"
		for s: String in SHIP_PRIORITY:
			if int(fl["ships"].get(s, 0)) > 0:
				kind = s
				break
		_info[f] = { "pos": pos, "count": n, "color": DiplomacyManager.factions[f]["color"], "mission": fl["mission"], "kind": kind }
	for f: int in _sprites.keys():
		if not _info.has(f):
			(_sprites[f] as Node).queue_free()
			_sprites.erase(f)
	for f: int in _info:
		if not _sprites.has(f):
			var sp: Sprite2D = Sprite2D.new()
			sp.scale = Vector2(SCALE, SCALE)
			add_child(sp)
			_sprites[f] = sp
		var spr: Sprite2D = _sprites[f]
		var tex: Texture2D = load("res://assets/sprites/ship_%s.png" % _info[f]["kind"])
		spr.texture = tex
		spr.position = _info[f]["pos"]
		spr.offset = Art.ground_offset("ship_" + String(_info[f]["kind"]))
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	for f: int in _sprites:
		(_sprites[f] as Sprite2D).position = _info[f]["pos"] + Vector2(0, sin(_t * 1.6 + f) * 2.0)
	for fl: Dictionary in _flashes:
		fl["t"] += delta
	_flashes = _flashes.filter(func(x: Dictionary) -> bool: return x["t"] < 1.6)
	queue_redraw()


func _draw() -> void:
	for f: int in _info:
		var d: Dictionary = _info[f]
		var p: Vector2 = d["pos"]
		var col: Color = d["color"]
		# Dalga izi
		draw_arc(p + Vector2(0, 6), 46.0, 0.0, TAU, 32, Color(1, 1, 1, 0.18 + 0.08 * sin(_t * 2.0 + f)), 2.0, true)
		# Bayrak + sayı
		var fp: Vector2 = p + Vector2(-48, -44)
		draw_line(fp, fp + Vector2(0, -34), Color("d8dde6"), 2.0)
		draw_colored_polygon(PackedVector2Array([fp + Vector2(0, -34), fp + Vector2(22, -28), fp + Vector2(0, -22)]), col)
		var bp: Vector2 = p + Vector2(44, -30)
		draw_circle(bp, 13.0, Color(0.05, 0.07, 0.1, 0.88))
		draw_arc(bp, 13.0, 0.0, TAU, 20, col, 2.0, true)
		draw_string(ThemeDB.fallback_font, bp + Vector2(-13, 5), str(d["count"]), HORIZONTAL_ALIGNMENT_CENTER, 26, 14, Color.WHITE)
		if d["mission"] != "port":
			draw_string(ThemeDB.fallback_font, p + Vector2(-60, 48), String(NavalManager.MISSIONS[d["mission"]]["name"]),
				HORIZONTAL_ALIGNMENT_CENTER, 120, 13, col.lightened(0.4))
	for fl: Dictionary in _flashes:
		var k: float = fl["t"] / 1.6
		draw_arc(fl["pos"], 20.0 + 90.0 * k, 0.0, TAU, 40, Color(1.0, 0.7, 0.3, 1.0 - k), 4.0, true)
		draw_circle(fl["pos"], 18.0 * (1.0 - k), Color(1.0, 0.9, 0.6, 0.8 * (1.0 - k)))
