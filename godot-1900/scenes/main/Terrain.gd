class_name Terrain
extends Node2D
## Fotoğraf dokulu arazi (shader) + orman/kaya/çalı dağılımı. Yükseklik ve nem
## gürültü görüntülerinden gelir; hem shader hem CPU aynı veriyi örnekler.

const WORLD: Vector2 = Vector2(4000, 2400)
const RECT: Rect2 = Rect2(-2600, -2600, 9200, 7600)
const FLAT_ORIGIN: Vector2 = Vector2(-3900, -5900)
const FLAT_SIZE: Vector2 = Vector2(12200, 12200)
const NOISE_RES: int = 2048
const TEXTURES: Dictionary = {
	"t_grass": "grass_path_2", "t_meadow": "aerial_grass_rock", "t_forest": "forrest_ground_01",
	"t_dry": "dry_ground_01", "t_sand": "coast_sand_01", "t_rock": "rocky_terrain",
	"t_cliff": "rock_face_03", "t_snow": "snow_02",
}
## sprite: [yol, taban kaydırması (px), ölçek aralığı]
const PROPS: Dictionary = {
	"pine_0": ["res://assets/sprites/pine_0.png", 75.0],
	"pine_1": ["res://assets/sprites/pine_1.png", 75.0],
	"pine_2": ["res://assets/sprites/pine_2.png", 75.0],
	"tree_a": ["res://assets/sprites/tree_a.png", 90.0],
	"boulder_a": ["res://assets/sprites/boulder_a.png", 32.0],
	"rock_b": ["res://assets/sprites/rock_b.png", 28.0],
	"shrub_a": ["res://assets/sprites/shrub_a.png", 24.0],
}

var _elev: Image
var _moist: Image
var _city_pos: Array[Vector2] = []
var _textures: Dictionary = {}


func build(city_positions: Array[Vector2], rng: RandomNumberGenerator) -> void:
	_city_pos = city_positions
	_elev = _noise_image(rng.randi(), 0.0085, 5)
	_moist = _noise_image(rng.randi(), 0.0055, 3)

	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://scenes/main/Terrain.gdshader")
	mat.set_shader_parameter("elev_tex", ImageTexture.create_from_image(_elev))
	mat.set_shader_parameter("moist_tex", ImageTexture.create_from_image(_moist))
	for uniform_name: String in TEXTURES:
		mat.set_shader_parameter(uniform_name, load("res://assets/textures/%s.jpg" % TEXTURES[uniform_name]))
	mat.set_shader_parameter("map_origin", FLAT_ORIGIN)
	mat.set_shader_parameter("map_size", FLAT_SIZE)
	mat.set_shader_parameter("world_size", WORLD)
	var arr: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in city_positions:
		arr.append(p)
	mat.set_shader_parameter("cities", arr)

	var rect: ColorRect = ColorRect.new()
	rect.position = RECT.position
	rect.size = RECT.size
	rect.material = mat
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)


func _noise_image(seed_v: int, freq: float, octaves: int) -> Image:
	var n: FastNoiseLite = FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.seed = seed_v
	n.frequency = freq
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves
	n.fractal_gain = 0.5
	return n.get_image(NOISE_RES, NOISE_RES, false, false, true)


func _to_flat(w: Vector2) -> Vector2:
	return Vector2((w.x + 2.0 * w.y) * 0.5, (2.0 * w.y - w.x) * 0.5)


func _sample(img: Image, w: Vector2) -> float:
	var uv: Vector2 = (_to_flat(w) - FLAT_ORIGIN) / FLAT_SIZE
	var x: int = clampi(int(uv.x * NOISE_RES), 0, NOISE_RES - 1)
	var y: int = clampi(int(uv.y * NOISE_RES), 0, NOISE_RES - 1)
	return img.get_pixel(x, y).r * 2.0 - 1.0


## Shader'daki elevation() ile aynı formül.
func elevation_at(w: Vector2) -> float:
	var n: float = _sample(_elev, w)
	var cx: float = (w.x / WORLD.x - 0.5) * 2.0
	var cy: float = (w.y / WORLD.y - 0.5) * 2.0
	n -= maxf(0.0, maxf(absf(cx), absf(cy)) - 0.62) * 2.2
	for p: Vector2 in _city_pos:
		var d: float = w.distance_to(p)
		if d < 760.0:
			var k: float = 1.0 - d / 760.0
			n += 0.55 * k * k
	return n


func moisture_at(w: Vector2) -> float:
	return _sample(_moist, w)


## Ağaç, kaya ve çalıları y-sıralı bir kapsayıcıya dağıtır.
func scatter(parent: Node2D, rng: RandomNumberGenerator) -> int:
	var textures: Dictionary = {}
	for k: String in PROPS:
		textures[k] = load(PROPS[k][0])
	var occupied: Dictionary = {}
	var count: int = 0
	var pines: Array[String] = ["pine_0", "pine_1", "pine_2"]
	for i: int in 26000:
		var w: Vector2 = Vector2(rng.randf_range(-100.0, WORLD.x + 100.0), rng.randf_range(-100.0, WORLD.y + 100.0))
		var cell: Vector2i = Vector2i(int(w.x / 46.0), int(w.y / 32.0))
		if occupied.has(cell):
			continue
		var near_city: bool = false
		for p: Vector2 in _city_pos:
			if w.distance_to(p) < 270.0:
				near_city = true
				break
		if near_city:
			continue
		var e: float = elevation_at(w)
		if e < 0.07:
			continue
		var m: float = moisture_at(w)
		var kind: String = ""
		if e > 0.42:
			if rng.randf() < 0.10:
				kind = "boulder_a" if rng.randf() < 0.5 else "rock_b"
		elif m > 0.10:
			if rng.randf() < clampf((m - 0.10) * 3.2, 0.0, 0.92):
				kind = pines[rng.randi() % 3] if rng.randf() < 0.78 else "tree_a"
		elif m > -0.15:
			if rng.randf() < 0.07:
				kind = "shrub_a" if rng.randf() < 0.7 else "tree_a"
		if kind == "":
			continue
		occupied[cell] = true
		var s: Sprite2D = Sprite2D.new()
		s.texture = textures[kind]
		s.position = w
		s.offset = Vector2(0.0, -float(PROPS[kind][1]))
		var sc: float = rng.randf_range(0.45, 0.62) * (1.0 if e > 0.42 else 1.0)
		s.scale = Vector2(sc, sc) * (Vector2(-1, 1) if rng.randf() < 0.5 else Vector2(1, 1))
		parent.add_child(s)
		count += 1
	return count
