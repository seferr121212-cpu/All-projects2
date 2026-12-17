extends Node2D
## Ana harita: zemin (TileMapLayer), 10 şehir, kamera ve HUD bağlantısı.

signal city_plan_requested(city_id: int)
signal city_selected(city: City)
signal selection_cleared
signal province_selected(pid: int)

const CITY_SCENE: PackedScene = preload("res://scenes/entities/City.tscn")
const ARMY_SCENE: PackedScene = preload("res://scenes/entities/Army.tscn")
const BORDER_OVERLAY: GDScript = preload("res://scenes/main/BorderOverlay.gd")
const FLEET_LAYER: GDScript = preload("res://scenes/main/FleetLayer.gd")
const WORLD_ROADS: GDScript = preload("res://scenes/main/WorldRoads.gd")
const CITY_COUNT: int = 10
const ERA_TINTS: Array[Color] = [Color(1.0, 0.93, 0.80), Color(0.96, 0.95, 0.92), Color(0.93, 0.96, 1.0), Color(1.0, 1.0, 1.0)]
const MAP_SIZE: Vector2 = Vector2(8000, 4800)
const MAP_MARGIN: float = 300.0
const MIN_CITY_DISTANCE: float = 650.0
const CITY_NAMES: Array[String] = [
	"Ankara", "Berlin", "Paris", "Londra", "Moskova",
	"Roma", "Kahire", "Tokyo", "Pekin", "Washington",
]
## İlk renk oyuncu (mavi); diğer 9'u yapay zeka.
const CITY_COLORS: Array[Color] = [
	Color("3b82f6"), Color("ef4444"), Color("22c55e"), Color("eab308"), Color("a855f7"),
	Color("f97316"), Color("14b8a6"), Color("ec4899"), Color("84cc16"), Color("a8a29e"),
]

@onready var _terrain: Terrain = $Ground
@onready var _cities_root: Node2D = $Cities
@onready var _camera: CameraController = $Camera
@onready var _hud: MainHUD = $MainHUD
@onready var _armies_root: Node2D = $Armies
@onready var _tint: CanvasModulate = $Tint

var cities: Array[City] = []
var _army_nodes: Dictionary = {}
var selected_city: City = null
var selected_province: int = -1
var _overlay: Node2D
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	var baked: bool = _load_baked_map()
	if not baked:
		# Blender haritası yoksa: gürültüyle üretilen shader arazi + rastgele şehirler.
		_city_positions = _generate_positions()
		_terrain.build(_city_positions, _rng)
	_spawn_cities()
	if not baked:
		_terrain.scatter(_cities_root, _rng)
	if not GameManager.pending_load.is_empty():
		_apply_load()
	_hud.bind_map(self)
	_camera.focus_on(_player_focus())
	_tint.color = ERA_TINTS[TechManager.get_era_index()]
	GameManager.month_passed.connect(_on_month_tint)
	MilitaryManager.army_spawned.connect(_on_army_spawned)
	MilitaryManager.army_removed.connect(_on_army_removed)
	for id: int in MilitaryManager.armies:   # yüklenen oyundaki ordular
		if not _army_nodes.has(id):
			_on_army_spawned(id)


func _apply_load() -> void:
	SaveGame.apply(get_tree(), GameManager.pending_load)
	GameManager.pending_load = {}
	for c: City in cities:
		var d: Dictionary = EconomyManager.cities[c.city_id]
		c.setup(c.city_id, String(d["name"]))
	if BorderManager.active:
		BorderManager._refresh_owners()
		BorderManager.changed.emit()
	NavalManager.changed.emit()
	GameManager.set_paused(true)
	GameManager.notify("Kayıtlı oyun yüklendi: %s" % GameManager.get_date_string(), "good")


func _player_focus() -> Vector2:
	var mc: int = DiplomacyManager.main_city(GameManager.PLAYER_ID)
	for c: City in cities:
		if c.city_id == mc:
			return c.global_position
	return cities[0].global_position


## Çağ atmosferi: 1900'ün sıcak sepyası → modern çağın berrak tonu.
func _on_month_tint(_y: int, _m: int) -> void:
	var target: Color = ERA_TINTS[TechManager.get_era_index()]
	if not _tint.color.is_equal_approx(target):
		create_tween().tween_property(_tint, "color", target, 2.5)


func _process(_delta: float) -> void:
	_update_clouds()
	for id: int in _army_nodes:
		if MilitaryManager.armies.has(id):
			(_army_nodes[id] as ArmyMarker).update_from(MilitaryManager.armies[id])


func _on_army_spawned(id: int) -> void:
	var marker: ArmyMarker = ARMY_SCENE.instantiate()
	marker.army_id = id
	var army: Dictionary = MilitaryManager.armies[id]
	marker.color = DiplomacyManager.factions[army["owner"]]["color"]
	_armies_root.add_child(marker)
	marker.update_from(army)
	_army_nodes[id] = marker


func _on_army_removed(id: int) -> void:
	if _army_nodes.has(id):
		(_army_nodes[id] as Node).queue_free()
		_army_nodes.erase(id)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var world_pos: Vector2 = get_global_mouse_position()
		for city: City in cities:
			if city.contains_point(world_pos):
				_select_city(city)
				if event.double_click and CityPlanner.has_plan(city.city_id):
					city_plan_requested.emit(city.city_id)
				return
		_clear_selection()
		var pid: int = BorderManager.province_at(world_pos) if BorderManager.active else -1
		if pid >= 0:
			selected_province = pid
			if _overlay:
				_overlay.set("selected", pid)
			province_selected.emit(pid)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_order_army(event.shift_pressed)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_clear_selection()


## Sağ tık: seçili kendi şehrinin garnizonunu tıklanan şehre gönder (Shift = yarısı).
func _order_army(half: bool) -> void:
	if selected_city == null or selected_city.owner_id() != GameManager.PLAYER_ID:
		return
	var world_pos: Vector2 = get_global_mouse_position()
	for city: City in cities:
		if city.contains_point(world_pos) and city != selected_city:
			var err: String = MilitaryManager.order_move(selected_city.city_id, city.city_id, 0.5 if half else 1.0)
			if err != "":
				GameManager.notify(err, "bad")
			return


func _select_city(city: City) -> void:
	if selected_province >= 0:
		selected_province = -1
		if _overlay:
			_overlay.set("selected", -1)
	if selected_city and selected_city != city:
		selected_city.set_selected(false)
	selected_city = city
	city.set_selected(true)
	city_selected.emit(city)


func _clear_selection() -> void:
	if selected_province >= 0:
		selected_province = -1
		if _overlay:
			_overlay.set("selected", -1)
		selection_cleared.emit()
	if selected_city:
		selected_city.set_selected(false)
		selected_city = null
		selection_cleared.emit()


var _city_positions: Array[Vector2] = []


var _map_data: Dictionary = {}
var _city_of_map: Array = []     # haritadaki k. şehir konumu → şehir kimliği


## Blender ile render edilen sabit dünya haritası (tools/blender/make_map.py): döşemeler + iller.
func _load_baked_map() -> bool:
	if not FileAccess.file_exists("res://data/map.json"):
		return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/map.json"))
	if not (data is Dictionary) or not data.has("tiles"):
		return false
	if not ResourceLoader.exists("res://assets/map/" + String(data["tiles"][0]["file"])):
		return false
	_map_data = data
	var order: Array = range(data["cities"].size())
	order.shuffle()   # her oyunda devletler farklı yerlerde başlar
	var saved: Array = GameManager.pending_load.get("city_of_map", [])
	if saved.size() == order.size():   # kayıttan yükleme: aynı yerleşim
		for k: int in saved.size():
			order[int(saved[k])] = k
	# Oyuncu her zaman kıyı şehrinden başlar (donanma ve deniz ticareti için).
	var ports: Array = data.get("ports", [])
	if saved.is_empty() and not ports.is_empty() and ports[order[0]] == null:
		for j: int in range(1, order.size()):
			if ports[order[j]] != null:
				var tmp: int = order[0]
				order[0] = order[j]
				order[j] = tmp
				break
	_city_of_map.resize(order.size())
	for i: int in order.size():
		var p: Array = data["cities"][order[i]]
		_city_positions.append(Vector2(float(p[0]), float(p[1])))
		_city_of_map[order[i]] = i
	var layers: Array = [["world_bg.jpg", data["bg"], -3]]
	for t: Dictionary in data["tiles"]:
		layers.append([t["file"], t["rect"], -2])
	for layer: Array in layers:
		if not ResourceLoader.exists("res://assets/map/" + String(layer[0])):
			continue
		var rect: Array = layer[1]
		var tex: Texture2D = load("res://assets/map/" + String(layer[0]))
		if tex == null:
			continue
		var spr: Sprite2D = Sprite2D.new()
		spr.texture = tex
		spr.centered = false
		spr.position = Vector2(float(rect[0]), float(rect[1]))
		# Döşeme dikişlerinde ince boşluk kalmasın diye yarım piksel taşır.
		spr.scale = (Vector2(float(rect[2]), float(rect[3])) + Vector2(1.5, 1.5)) / spr.texture.get_size()
		spr.z_index = layer[2]
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		spr.material = _water_material()
		_terrain.add_child(spr)
	return true


# --- Şehirler ----------------------------------------------------------------

func _spawn_cities() -> void:
	var positions: Array[Vector2] = _city_positions
	var ideology_ids: Array = GameManager.ideologies.keys()
	var specialties: Array = EconomyManager.SPECIALTIES.keys()
	var names: Array[String] = CITY_NAMES.duplicate()
	names.shuffle()

	var datas: Array = []
	for i: int in CITY_COUNT:
		var ideology: String = GameManager.player_ideology_id if i == 0 \
				else String(ideology_ids[_rng.randi() % ideology_ids.size()])
		var population: int = _rng.randi_range(80, 350) * 1000
		var specialty: String = String(specialties[(i + _rng.randi() % 4) % specialties.size()])
		datas.append({
			"id": i, "name": names[i], "population": population, "ideology": ideology,
			"color": CITY_COLORS[i], "pos": positions[i], "specialty": specialty,
			"production": _make_production(population, specialty),
		})

	EconomyManager.setup_world(datas)
	DiplomacyManager.setup_factions(datas)
	TechManager.reset()
	EventManager.reset()
	MilitaryManager.reset()
	FinanceManager.reset()
	AIController.reset()
	CityPlanner.reset()
	if not _map_data.is_empty():
		BorderManager.setup(_map_data, _city_of_map)
		NavalManager.setup(_map_data, _city_of_map)
		_overlay = BORDER_OVERLAY.new()
		_overlay.name = "Borders"
		add_child(_overlay)
		move_child(_overlay, _cities_root.get_index())
		var fleets: Node2D = FLEET_LAYER.new()
		fleets.name = "Fleets"
		add_child(fleets)

	for d: Dictionary in datas:
		var city: City = CITY_SCENE.instantiate()
		city.position = d["pos"]
		_cities_root.add_child(city)
		city.setup(d["id"], d["name"])
		cities.append(city)
	CityPlanner.setup_player_cities()
	for c: City in cities:
		c.refresh()   # plan dokusu
	if not _map_data.is_empty():
		var roads: Node2D = WORLD_ROADS.new()
		roads.name = "Roads"
		add_child(roads)
		move_child(roads, _terrain.get_index() + 1)
	_add_clouds()


## Rastgele ama birbirine MIN_CITY_DISTANCE'tan yakın olmayan konumlar.
func _generate_positions() -> Array[Vector2]:
	var result: Array[Vector2] = []
	var min_dist: float = MIN_CITY_DISTANCE
	var attempts: int = 0
	while result.size() < CITY_COUNT:
		var p: Vector2 = Vector2(
			_rng.randf_range(MAP_MARGIN, MAP_SIZE.x - MAP_MARGIN),
			_rng.randf_range(MAP_MARGIN, MAP_SIZE.y - MAP_MARGIN))
		var ok: bool = true
		for other: Vector2 in result:
			if p.distance_to(other) < min_dist:
				ok = false
				break
		if ok:
			result.append(p)
		else:
			attempts += 1
			if attempts > 500:  # Çok sıkışırsa mesafeyi biraz gevşet.
				attempts = 0
				min_dist *= 0.9
	return result


## Coğrafi çeşitlilik: her şehrin bir uzmanlığı (tahıl/demir/petrol/bilgi) vardır.
## Gıda tabanı nüfusu besleyecek düzeyde başlar.
func _make_production(population: int, specialty: String) -> Dictionary:
	var p: Dictionary = {
		"food": population / 1000.0 * EconomyManager.FOOD_PER_K * _rng.randf_range(1.0, 1.5),
		"industry": _rng.randf_range(1.0, 2.5),
		"gold": _rng.randf_range(1.0, 2.5),
		"science": _rng.randf_range(0.3, 1.0),
	}
	match specialty:
		"grain": p["food"] += 4.0
		"iron": p["industry"] += 3.0
		"oil": p["gold"] += 3.5
		"scholars": p["science"] += 2.0
	return p


# --- Atmosfer: hareketli su ve bulutlar ---------------------------------------------------

var _water_mat: ShaderMaterial
var _clouds_mat: ShaderMaterial


func _noise_tex(freq: float, seed_v: int) -> NoiseTexture2D:
	var n: FastNoiseLite = FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.seed = seed_v
	n.fractal_octaves = 4
	var t: NoiseTexture2D = NoiseTexture2D.new()
	t.width = 512
	t.height = 512
	t.seamless = true
	t.generate_mipmaps = true
	t.noise = n
	return t


func _water_material() -> ShaderMaterial:
	if _water_mat == null:
		_water_mat = ShaderMaterial.new()
		_water_mat.shader = load("res://scenes/main/MapWater.gdshader")
		_water_mat.set_shader_parameter("noise_tex", _noise_tex(0.012, 77))
	return _water_mat


func _add_clouds() -> void:
	_clouds_mat = ShaderMaterial.new()
	_clouds_mat.shader = load("res://scenes/main/Clouds.gdshader")
	_clouds_mat.set_shader_parameter("noise_tex", _noise_tex(0.006, 1913))
	var rect: ColorRect = ColorRect.new()
	rect.name = "Clouds"
	rect.position = Vector2(-1500, -1200)
	rect.size = MAP_SIZE + Vector2(3000, 2400)
	rect.material = _clouds_mat
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.z_index = 40
	add_child(rect)


func _update_clouds() -> void:
	if _clouds_mat == null:
		return
	var z: float = _camera.zoom.x
	_clouds_mat.set_shader_parameter("cloud_vis", clampf((0.55 - z) / 0.33, 0.0, 1.0) * 0.45)
	_clouds_mat.set_shader_parameter("shadow_vis", 0.2 if z > 0.3 else 0.14)
