extends Node2D
## Ana harita: zemin (TileMapLayer), 10 şehir, kamera ve HUD bağlantısı.

signal city_selected(city: City)
signal selection_cleared

const CITY_SCENE: PackedScene = preload("res://scenes/entities/City.tscn")
const CITY_COUNT: int = 10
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

var cities: Array[City] = []
var selected_city: City = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	EconomyManager.reset()
	_build_ground()
	_spawn_cities()
	_hud.bind_map(self)
	_camera.focus_on(cities[0].global_position)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var world_pos: Vector2 = get_global_mouse_position()
		for city: City in cities:
			if city.contains_point(world_pos):
				_select_city(city)
				return
		_clear_selection()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_clear_selection()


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


# --- Zemin ---------------------------------------------------------------

func _build_ground() -> void:
	var tile_set: TileSet = TileSet.new()
	tile_set.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	tile_set.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	tile_set.tile_size = TILE_SIZE

	var source: TileSetAtlasSource = TileSetAtlasSource.new()
	source.texture = ImageTexture.create_from_image(_make_tile_atlas())
	source.texture_region_size = TILE_SIZE
	for i: int in 2:
		source.create_tile(Vector2i(i, 0))
	tile_set.add_source(source, 0)
	_ground.tile_set = tile_set

	# İzometrik elmas düzeninde: dünya.x = (x - y) * w/2, dünya.y = (x + y) * h/2.
	# u = x + y ve v = x - y üzerinden gezip haritanın tamamını kapla.
	var max_u: int = ceili(MAP_SIZE.y / (TILE_SIZE.y * 0.5)) + 2
	var max_v: int = ceili(MAP_SIZE.x / (TILE_SIZE.x * 0.5)) + 2
	for u: int in range(0, max_u + 1):
		for v: int in range(0, max_v + 1):
			if (u + v) % 2 != 0:
				continue
			var cell: Vector2i = Vector2i((u + v) >> 1, (u - v) >> 1)
			_ground.set_cell(cell, 0, Vector2i(u & 1, 0))


## İki tonlu elmas (izometrik) karolardan oluşan prosedürel atlas.
func _make_tile_atlas() -> Image:
	var img: Image = Image.create(TILE_SIZE.x * 2, TILE_SIZE.y, false, Image.FORMAT_RGBA8)
	var tones: Array[Color] = [Color("2f4a38"), Color("35523f")]
	var edge: Color = Color("27402f")
	var half: Vector2 = Vector2(TILE_SIZE) * 0.5
	for t: int in 2:
		for py: int in TILE_SIZE.y:
			for px: int in TILE_SIZE.x:
				var d: float = absf(px + 0.5 - half.x) / half.x + absf(py + 0.5 - half.y) / half.y
				if d <= 1.0:
					img.set_pixel(t * TILE_SIZE.x + px, py, edge if d > 0.94 else tones[t])
	return img


# --- Şehirler ----------------------------------------------------------------

func _spawn_cities() -> void:
	var positions: Array[Vector2] = _generate_positions()
	var ideology_ids: Array = GameManager.ideologies.keys()
	var names: Array[String] = CITY_NAMES.duplicate()
	names.shuffle()

	for i: int in CITY_COUNT:
		var is_player: bool = i == 0
		var ideology: String = GameManager.player_ideology_id if is_player \
				else String(ideology_ids[_rng.randi() % ideology_ids.size()])
		var data: Dictionary = {
			"id": i,
			"name": names[i],
			"population": _rng.randi_range(80, 500) * 1000,
			"ideology": ideology,
			"is_player": is_player,
			"color": CITY_COLORS[i],
			"production": _random_production(),
		}
		var city: City = CITY_SCENE.instantiate()
		city.position = positions[i]
		_cities_root.add_child(city)
		city.setup(data)
		cities.append(city)
		EconomyManager.register_city(i, data["production"], ideology, is_player)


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


## Coğrafi çeşitlilik: her şehir bazı kaynaklarda güçlü, bazılarında zayıf.
func _random_production() -> Dictionary:
	return {
		"food": snappedf(_rng.randf_range(1.0, 5.0), 0.1),
		"industry": snappedf(_rng.randf_range(1.0, 5.0), 0.1),
		"gold": snappedf(_rng.randf_range(1.0, 5.0), 0.1),
		"science": snappedf(_rng.randf_range(0.5, 3.0), 0.1),
	}
