extends Node2D
## Ana harita: zemin (TileMapLayer), 10 şehir, kamera ve HUD bağlantısı.

signal city_selected(city: City)
signal selection_cleared

const CITY_SCENE: PackedScene = preload("res://scenes/entities/City.tscn")
const ARMY_SCENE: PackedScene = preload("res://scenes/entities/Army.tscn")
const CITY_COUNT: int = 10
const ERA_TINTS: Array[Color] = [Color(1.0, 0.93, 0.80), Color(0.96, 0.95, 0.92), Color(0.93, 0.96, 1.0), Color(1.0, 1.0, 1.0)]
const MAP_SIZE: Vector2 = Vector2(4000, 2400)
const MAP_MARGIN: float = 300.0
const MIN_CITY_DISTANCE: float = 650.0
const TILE_SIZE: Vector2i = Vector2i(128, 64)
const CITY_NAMES: Array[String] = [
	"Ankara", "Berlin", "Paris", "Londra", "Moskova",
	"Roma", "Kahire", "Tokyo", "Pekin", "Washington",
]
## İlk renk oyuncu (mavi); diğer 9'u yapay zeka.
const CITY_COLORS: Array[Color] = [
	Color("3b82f6"), Color("ef4444"), Color("22c55e"), Color("eab308"), Color("a855f7"),
	Color("f97316"), Color("14b8a6"), Color("ec4899"), Color("84cc16"), Color("a8a29e"),
]

@onready var _ground: TileMapLayer = $Ground
@onready var _cities_root: Node2D = $Cities
@onready var _camera: CameraController = $Camera
@onready var _hud: MainHUD = $MainHUD
@onready var _armies_root: Node2D = $Armies
@onready var _tint: CanvasModulate = $Tint

var cities: Array[City] = []
var _army_nodes: Dictionary = {}
var selected_city: City = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_city_positions = _generate_positions()
	_build_ground()
	_spawn_cities()
	_hud.bind_map(self)
	_camera.focus_on(cities[0].global_position)
	_tint.color = ERA_TINTS[TechManager.get_era_index()]
	GameManager.month_passed.connect(_on_month_tint)
	MilitaryManager.army_spawned.connect(_on_army_spawned)
	MilitaryManager.army_removed.connect(_on_army_removed)


## Çağ atmosferi: 1900'ün sıcak sepyası → modern çağın berrak tonu.
func _on_month_tint(_y: int, _m: int) -> void:
	var target: Color = ERA_TINTS[TechManager.get_era_index()]
	if not _tint.color.is_equal_approx(target):
		create_tween().tween_property(_tint, "color", target, 2.5)


func _process(_delta: float) -> void:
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
				return
		_clear_selection()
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
	if selected_city and selected_city != city:
		selected_city.set_selected(false)
	selected_city = city
	city.set_selected(true)
	city_selected.emit(city)


func _clear_selection() -> void:
	if selected_city:
		selected_city.set_selected(false)
		selected_city = null
		selection_cleared.emit()


# --- Zemin ---------------------------------------------------------------------

enum Terrain { DEEP, SHALLOW, SAND, GRASS, MEADOW, FOREST, HILLS, MOUNTAIN }

const TERRAIN_BASE: Array[Color] = [
	Color("1d3c5c"), Color("2b6a8c"), Color("cdb98a"), Color("5d8f46"),
	Color("7aa352"), Color("3d6b3a"), Color("8c7e58"), Color("8b8f99"),
]
const WATER_MARGIN: float = 1400.0

var _city_positions: Array[Vector2] = []


func _terrain_at(world: Vector2, elev: FastNoiseLite, moist: FastNoiseLite) -> int:
	var e: float = elev.get_noise_2dv(world)
	# Kıta etkisi: harita kenarlarına doğru deniz.
	var cx: float = (world.x / MAP_SIZE.x - 0.5) * 2.0
	var cy: float = (world.y / MAP_SIZE.y - 0.5) * 2.0
	e -= maxf(0.0, maxf(absf(cx), absf(cy)) - 0.62) * 2.2
	# Şehirlerin çevresi her zaman kara olsun.
	for p: Vector2 in _city_positions:
		var d: float = world.distance_to(p)
		if d < 380.0:
			e = maxf(e, lerpf(0.30, 0.0, d / 380.0))
	if e < -0.30:
		return Terrain.DEEP
	if e < -0.12:
		return Terrain.SHALLOW
	if e < -0.05:
		return Terrain.SAND
	if e > 0.62:
		return Terrain.MOUNTAIN
	if e > 0.46:
		return Terrain.HILLS
	var m: float = moist.get_noise_2dv(world)
	if m > 0.18:
		return Terrain.FOREST
	return Terrain.MEADOW if m < -0.1 else Terrain.GRASS


func _build_ground() -> void:
	var tile_set: TileSet = TileSet.new()
	tile_set.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	tile_set.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	tile_set.tile_size = TILE_SIZE

	var source: TileSetAtlasSource = TileSetAtlasSource.new()
	source.texture = ImageTexture.create_from_image(_make_tile_atlas())
	source.texture_region_size = TILE_SIZE
	for i: int in TERRAIN_BASE.size():
		source.create_tile(Vector2i(i, 0))
	tile_set.add_source(source, 0)
	_ground.tile_set = tile_set

	var elev: FastNoiseLite = FastNoiseLite.new()
	elev.seed = _rng.randi()
	elev.frequency = 0.0007
	elev.fractal_octaves = 3
	var moist: FastNoiseLite = FastNoiseLite.new()
	moist.seed = _rng.randi()
	moist.frequency = 0.0012

	# İzometrik elmas düzeni: dünya.x = (x - y) * w/2, dünya.y = (x + y) * h/2.
	# u = x + y, v = x - y üzerinden gezip (deniz payıyla) haritanın tamamını kapla.
	var pad_u: int = ceili(WATER_MARGIN / (TILE_SIZE.y * 0.5))
	var pad_v: int = ceili(WATER_MARGIN / (TILE_SIZE.x * 0.5))
	var max_u: int = ceili(MAP_SIZE.y / (TILE_SIZE.y * 0.5)) + pad_u
	var max_v: int = ceili(MAP_SIZE.x / (TILE_SIZE.x * 0.5)) + pad_v
	for u: int in range(-pad_u, max_u + 1):
		for v: int in range(-pad_v, max_v + 1):
			if (u + v) % 2 != 0:
				continue
			var world: Vector2 = Vector2(v * TILE_SIZE.x * 0.5, u * TILE_SIZE.y * 0.5)
			var cell: Vector2i = Vector2i((u + v) >> 1, (u - v) >> 1)
			_ground.set_cell(cell, 0, Vector2i(_terrain_at(world, elev, moist), 0))


## Gölgelendirilmiş, hafif gürültülü elmas karolar (yumuşak kenarlı).
func _make_tile_atlas() -> Image:
	var count: int = TERRAIN_BASE.size()
	var img: Image = Image.create(TILE_SIZE.x * count, TILE_SIZE.y, false, Image.FORMAT_RGBA8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var half: Vector2 = Vector2(TILE_SIZE) * 0.5
	for t: int in count:
		var base: Color = TERRAIN_BASE[t]
		for py: int in TILE_SIZE.y:
			for px: int in TILE_SIZE.x:
				var nx: float = (px + 0.5 - half.x) / half.x
				var ny: float = (py + 0.5 - half.y) / half.y
				var d: float = absf(nx) + absf(ny)
				if d >= 1.06:
					continue
				var shade: float = 1.0 + (-nx - ny) * 0.035 + rng.randf_range(-0.03, 0.03)
				var col: Color = Color(base.r * shade, base.g * shade, base.b * shade, 1.0)
				img.set_pixel(t * TILE_SIZE.x + px, py, col)
		# Karoya özgü detaylar
		var ox: int = t * TILE_SIZE.x
		match t:
			Terrain.FOREST:
				for i: int in 7:
					_dot(img, ox, half, rng, base.darkened(0.35), 6, 3)
					_dot(img, ox, half, rng, base.lightened(0.12), 3, 2)
			Terrain.HILLS:
				for i: int in 4:
					_dot(img, ox, half, rng, base.lightened(0.2), 9, 4)
					_dot(img, ox, half, rng, base.darkened(0.2), 7, 3)
			Terrain.MOUNTAIN:
				for i: int in 3:
					_dot(img, ox, half, rng, base.darkened(0.25), 12, 5)
				_dot(img, ox, half, Vector2(0, -2), Color("e8ecf2"), 8, 3)
			Terrain.SHALLOW, Terrain.DEEP:
				for i: int in 3:
					_dot(img, ox, half, rng, base.lightened(0.10), 10, 1)
			Terrain.MEADOW:
				for i: int in 5:
					_dot(img, ox, half, rng, Color("e9d56a"), 2, 1)
	return img


## Karo içinde (elmas sınırı içinde kalacak şekilde) küçük bir elips çizer.
func _dot(img: Image, ox: int, half: Vector2, source: Variant, color: Color, rx: int, ry: int) -> void:
	var cxy: Vector2
	if source is RandomNumberGenerator:
		cxy = Vector2(source.randf_range(-0.55, 0.55) * half.x, source.randf_range(-0.55, 0.55) * half.y)
		if absf(cxy.x) / half.x + absf(cxy.y) / half.y > 0.6:
			cxy *= 0.5
	else:
		cxy = source
	for y: int in range(-ry, ry + 1):
		for x: int in range(-rx, rx + 1):
			if (x * x) / float(rx * rx) + (y * y) / float(ry * ry) > 1.0:
				continue
			var px: int = int(half.x + cxy.x) + x
			var py: int = int(half.y + cxy.y) + y
			if px < 0 or py < 0 or px >= TILE_SIZE.x or py >= TILE_SIZE.y:
				continue
			if absf(px + 0.5 - half.x) / half.x + absf(py + 0.5 - half.y) / half.y >= 0.94:
				continue
			var cur: Color = img.get_pixel(ox + px, py)
			img.set_pixel(ox + px, py, cur.lerp(color, 0.85))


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

	for d: Dictionary in datas:
		var city: City = CITY_SCENE.instantiate()
		city.position = d["pos"]
		_cities_root.add_child(city)
		city.setup(d["id"], d["name"])
		cities.append(city)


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
