class_name BakeJobs
extends RefCounted
## Pişirilecek sprite tanımları: doğal nesneler, binalar/şehir kümeleri ve birimler.

const TEX: String = "res://assets/textures/"


# --- Yardımcılar -----------------------------------------------------------------

static func mat(tex: String, scale: float = 0.2, tint: Color = Color.WHITE, rough: float = 0.9, metal: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	if tex != "":
		m.albedo_texture = load(TEX + tex + ".jpg")
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * scale
	m.albedo_color = tint
	m.roughness = rough
	m.metallic = metal
	return m


static func flat(color: Color, rough: float = 0.8, metal: float = 0.0, emission: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m


static func mesh(m: Mesh, pos: Vector3, material: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


static func box(size: Vector3, pos: Vector3, material: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var b: BoxMesh = BoxMesh.new()
	b.size = size
	return mesh(b, pos + Vector3(0, size.y * 0.5, 0), material, rot)


static func cyl(r_top: float, r_bot: float, h: float, pos: Vector3, material: Material, seg: int = 16) -> MeshInstance3D:
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = seg
	return mesh(c, pos + Vector3(0, h * 0.5, 0), material)


static func model(path: String) -> Node3D:
	return (load(path) as PackedScene).instantiate()


static func window_texture(cols: int, rows: int, lit: float, glass: Color, frame: Color) -> ImageTexture:
	var w: int = cols * 16
	var h: int = rows * 16
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(frame)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = cols * 31 + rows
	for r: int in rows:
		for c: int in cols:
			var col: Color = glass
			if rng.randf() < lit:
				col = Color(1.0, 0.88, 0.5)
			img.fill_rect(Rect2i(c * 16 + 3, r * 16 + 3, 10, 10), col)
	return ImageTexture.create_from_image(img)


# --- Binalar ---------------------------------------------------------------------

## Dört cepheli (yalnızca +X/+Z görünür) pencereli kutu malzemesi.
static func facade_mat(cols: int, rows: int, lit: float, glass: Color, frame: Color, metal: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_texture = window_texture(cols, rows, lit, glass, frame)
	m.roughness = 0.35
	m.metallic = metal
	if lit > 0.0:
		m.emission_enabled = true
		m.emission_texture = m.albedo_texture
		m.emission_energy_multiplier = 0.15
	return m


static func house(pos: Vector3, w: float, d: float, h: float, wall: StandardMaterial3D, roof: StandardMaterial3D, rot: float = 0.0, chimney: bool = true) -> Node3D:
	var n: Node3D = Node3D.new()
	n.position = pos
	n.rotation_degrees.y = rot
	n.add_child(box(Vector3(w, h, d), Vector3.ZERO, wall))
	var prism: PrismMesh = PrismMesh.new()
	prism.size = Vector3(w + 0.5, h * 0.62, d + 0.5)
	n.add_child(mesh(prism, Vector3(0, h + h * 0.31, 0), roof))
	var dark: StandardMaterial3D = flat(Color(0.12, 0.10, 0.09))
	for i: int in 2:
		var z: float = -d * 0.25 + i * d * 0.5
		n.add_child(box(Vector3(0.1, h * 0.32, w * 0.0 + 0.5), Vector3(w * 0.5, h * 0.35, z), flat(Color(0.18, 0.22, 0.30), 0.2, 0.0, 0.0)))
	n.add_child(box(Vector3(0.12, h * 0.55, 0.7), Vector3(w * 0.5, 0.0, 0.0), dark))
	if chimney:
		n.add_child(box(Vector3(0.5, h * 0.9, 0.5), Vector3(-w * 0.25, h * 0.7, d * 0.15), wall))
	return n


static func factory(pos: Vector3, w: float, d: float, h: float, wall: StandardMaterial3D, roof: StandardMaterial3D, stacks: int = 2, rot: float = 0.0) -> Node3D:
	var n: Node3D = Node3D.new()
	n.position = pos
	n.rotation_degrees.y = rot
	n.add_child(box(Vector3(w, h, d), Vector3.ZERO, wall))
	# Testere dişi çatı
	var teeth: int = maxi(2, int(w / 2.2))
	for i: int in teeth:
		var prism: PrismMesh = PrismMesh.new()
		prism.size = Vector3(w / teeth, h * 0.45, d)
		prism.left_to_right = 0.9
		n.add_child(mesh(prism, Vector3(-w * 0.5 + (i + 0.5) * w / teeth, h + h * 0.225, 0), roof))
	var brick_dark: StandardMaterial3D = mat("factory_brick", 0.25, Color(0.75, 0.6, 0.55))
	for i: int in stacks:
		var sx: float = -w * 0.5 + 1.2 + i * 2.2
		n.add_child(cyl(0.45, 0.6, h * 2.4, Vector3(sx, h, -d * 0.3), brick_dark, 12))
		n.add_child(cyl(0.55, 0.45, 0.35, Vector3(sx, h + h * 2.4, -d * 0.3), flat(Color(0.1, 0.1, 0.1)), 12))
	return n


static func block(pos: Vector3, w: float, d: float, h: float, wall: Material, rot: float = 0.0, roof_col: Color = Color(0.4, 0.42, 0.45)) -> Node3D:
	var n: Node3D = Node3D.new()
	n.position = pos
	n.rotation_degrees.y = rot
	n.add_child(box(Vector3(w, h, d), Vector3.ZERO, wall))
	n.add_child(box(Vector3(w + 0.3, 0.35, d + 0.3), Vector3(0, h, 0), flat(roof_col)))
	return n


static func tower(pos: Vector3, w: float, h: float, wall: Material, spire: bool = true) -> Node3D:
	var n: Node3D = Node3D.new()
	n.position = pos
	n.add_child(box(Vector3(w, h, w), Vector3.ZERO, wall))
	n.add_child(box(Vector3(w * 0.7, h * 0.18, w * 0.7), Vector3(0, h, 0), wall))
	if spire:
		n.add_child(cyl(0.05, 0.12, h * 0.22, Vector3(0, h * 1.18, 0), flat(Color(0.8, 0.8, 0.85), 0.3, 0.9), 8))
	return n


static func road(a: Vector3, b: Vector3, width: float, material: Material) -> MeshInstance3D:
	var len: float = a.distance_to(b)
	var mid: Vector3 = (a + b) * 0.5
	var ang: float = rad_to_deg(atan2(b.x - a.x, b.z - a.z))
	return box(Vector3(width, 0.08, len), Vector3(mid.x, 0.28, mid.z), material, Vector3(0, ang, 0))


static func solar_panel(pos: Vector3, rot: float = 0.0) -> Node3D:
	var n: Node3D = Node3D.new()
	n.position = pos
	n.rotation_degrees.y = rot
	var m: StandardMaterial3D = flat(Color(0.08, 0.16, 0.38), 0.15, 0.6)
	n.add_child(box(Vector3(2.4, 0.12, 1.4), Vector3(0, 0.35, 0), m, Vector3(-18, 0, 0)))
	return n


static func cluster(era: int, level: int) -> Node3D:
	var root: Node3D = Node3D.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = era * 100 + level * 7 + 3
	# Zemin: toprak/kaldırım plakası
	var plate: StandardMaterial3D = mat("dry_ground_01", 0.12, Color(0.85, 0.8, 0.7)) if era == 0 else mat("dry_ground_01", 0.12, Color(0.55, 0.56, 0.58))
	root.add_child(cyl(14.5, 15.2, 0.3, Vector3.ZERO, plate, 40))
	var asphalt: StandardMaterial3D = mat("asphalt_04", 0.2, Color(0.55, 0.55, 0.57))
	root.add_child(road(Vector3(-12, 0, 0), Vector3(12, 0, 0), 1.7, asphalt))
	root.add_child(road(Vector3(0, 0, -12), Vector3(0, 0, 12), 1.7, asphalt))
	if era >= 2:
		root.add_child(road(Vector3(-9, 0, -9), Vector3(9, 0, 9), 1.4, asphalt))

	var brick: StandardMaterial3D = mat("red_brick_03", 0.22, Color(0.95, 0.8, 0.72))
	var yellow: StandardMaterial3D = mat("concrete_wall_007", 0.2, Color(0.95, 0.88, 0.7))
	var tile_roof: StandardMaterial3D = mat("clay_roof_tiles_02", 0.25, Color(0.9, 0.72, 0.65))
	var slate_roof: StandardMaterial3D = mat("grey_roof_tiles", 0.25, Color(0.7, 0.72, 0.78))
	var concrete: StandardMaterial3D = mat("concrete_wall_007", 0.18, Color(0.82, 0.84, 0.88))
	var win_brick: StandardMaterial3D = facade_mat(4, 6, 0.0, Color(0.2, 0.26, 0.34), Color(0.62, 0.6, 0.56))
	var win_conc: StandardMaterial3D = facade_mat(4, 10, 0.25, Color(0.28, 0.34, 0.42), Color(0.55, 0.56, 0.6))
	var win_glass: StandardMaterial3D = facade_mat(6, 18, 0.2, Color(0.35, 0.55, 0.75), Color(0.25, 0.32, 0.4), 0.5)

	# Konum şablonu: 4 kadran
	var slots: Array[Vector3] = [
		Vector3(-6.5, 0.3, -6.5), Vector3(6.5, 0.3, -6.5), Vector3(-6.5, 0.3, 6.5), Vector3(6.5, 0.3, 6.5),
		Vector3(-10.5, 0.3, -3.0), Vector3(10.5, 0.3, 3.0), Vector3(-3.0, 0.3, 10.5), Vector3(3.0, 0.3, -10.5),
		Vector3(-10.5, 0.3, 4.0), Vector3(10.5, 0.3, -4.0), Vector3(4.0, 0.3, 10.5), Vector3(-4.0, 0.3, -10.5),
	]
	var count: int = [4, 7, 11][level]
	for i: int in count:
		var p: Vector3 = slots[i]
		p += Vector3(rng.randf_range(-0.7, 0.7), 0, rng.randf_range(-0.7, 0.7))
		var kind: int = i % 4
		match era:
			0:
				if kind == 0 and level >= 1:
					root.add_child(factory(p, 6.5, 4.5, 2.8, brick, slate_roof, 2, 0.0))
				else:
					var wall: StandardMaterial3D = brick if rng.randf() < 0.6 else yellow
					root.add_child(house(p, rng.randf_range(3.2, 4.2), rng.randf_range(3.0, 4.0), rng.randf_range(2.0, 2.8), wall, tile_roof, 0.0 if rng.randf() < 0.5 else 90.0))
			1:
				if kind == 0:
					root.add_child(factory(p, 7.0, 5.0, 3.2, brick, slate_roof, 3, 0.0))
				elif kind == 1 or level == 0:
					root.add_child(house(p, 3.8, 3.4, 2.6, brick, slate_roof, 0.0, true))
				else:
					root.add_child(block(p, 4.2, 4.2, rng.randf_range(4.5, 7.0), win_brick, 0.0, Color(0.35, 0.33, 0.32)))
			2:
				if kind == 0:
					root.add_child(factory(p, 7.0, 5.0, 3.4, concrete, slate_roof, 2, 0.0))
				elif kind == 3 and level >= 1:
					root.add_child(tower(p, 3.4, rng.randf_range(9.0, 14.0), win_conc, false))
				else:
					root.add_child(block(p, 4.4, 4.4, rng.randf_range(5.5, 9.0), win_conc))
			3:
				if kind == 0:
					root.add_child(solar_panel(p + Vector3(-1.5, 0, 0)))
					root.add_child(solar_panel(p + Vector3(1.5, 0, 0)))
					root.add_child(solar_panel(p + Vector3(-1.5, 0, 2.0)))
					root.add_child(solar_panel(p + Vector3(1.5, 0, 2.0)))
				elif kind == 3 or level >= 2 and kind == 1:
					root.add_child(tower(p, 3.2, rng.randf_range(15.0, 25.0), win_glass))
				else:
					root.add_child(block(p, 4.2, 4.2, rng.randf_range(7.0, 11.0), win_conc, 0.0, Color(0.55, 0.6, 0.65)))
	# Çevre ağaçları (küçük çalılıklar) — oyunda ayrı sprite olarak da kullanılır
	return root


# --- Birimler --------------------------------------------------------------------

static func soldier(pos: Vector3, rot: float, tunic: Color, helmet: Color) -> Node3D:
	var n: Node3D = Node3D.new()
	n.position = pos
	n.rotation_degrees.y = rot
	var cap: CapsuleMesh = CapsuleMesh.new()
	cap.radius = 0.45
	cap.height = 1.7
	n.add_child(mesh(cap, Vector3(0, 1.1, 0), flat(tunic, 0.9)))
	var head: SphereMesh = SphereMesh.new()
	head.radius = 0.32
	head.height = 0.64
	n.add_child(mesh(head, Vector3(0, 2.15, 0), flat(Color(0.85, 0.66, 0.52), 0.7)))
	var hel: SphereMesh = SphereMesh.new()
	hel.radius = 0.37
	hel.height = 0.5
	n.add_child(mesh(hel, Vector3(0, 2.3, 0), flat(helmet, 0.6)))
	n.add_child(box(Vector3(0.12, 0.12, 2.0), Vector3(0.45, 1.1, 0.2), flat(Color(0.18, 0.13, 0.1), 0.6), Vector3(0, 0, 0)))
	return n


static func infantry_squad() -> Node3D:
	var n: Node3D = Node3D.new()
	for i: int in 3:
		n.add_child(soldier(Vector3(-1.4 + i * 1.4, 0, (i % 2) * 1.3 - 0.6), 20.0, Color(0.42, 0.40, 0.25), Color(0.36, 0.38, 0.28)))
	return n


static func horse_rider(pos: Vector3) -> Node3D:
	var n: Node3D = Node3D.new()
	n.position = pos
	var brown: StandardMaterial3D = flat(Color(0.35, 0.2, 0.1), 0.8)
	var body: CapsuleMesh = CapsuleMesh.new()
	body.radius = 0.6
	body.height = 2.8
	n.add_child(mesh(body, Vector3(0, 1.9, 0), brown, Vector3(0, 0, 90)))
	for lx: float in [-0.9, 0.9]:
		for lz: float in [-0.3, 0.3]:
			n.add_child(box(Vector3(0.22, 1.4, 0.22), Vector3(lx, 0, lz), brown))
	n.add_child(box(Vector3(0.6, 0.55, 0.45), Vector3(1.7, 2.7, 0), brown, Vector3(0, 0, 25)))
	n.add_child(box(Vector3(0.3, 0.5, 0.2), Vector3(1.2, 2.6, 0), brown, Vector3(0, 0, 25)))
	n.add_child(soldier(Vector3(-0.2, 2.15, 0), 0.0, Color(0.2, 0.28, 0.5), Color(0.55, 0.12, 0.12)))
	return n


static func cavalry_troop() -> Node3D:
	var n: Node3D = Node3D.new()
	n.add_child(horse_rider(Vector3(-1.5, 0, -1.2)))
	n.add_child(horse_rider(Vector3(1.0, 0, 1.4)))
	n.rotation_degrees.y = -30
	return n


static func tank(pos: Vector3, rot: float, hull_col: Color) -> Node3D:
	var n: Node3D = Node3D.new()
	n.position = pos
	n.rotation_degrees.y = rot
	var paint: StandardMaterial3D = flat(hull_col, 0.65, 0.25)
	var dark: StandardMaterial3D = flat(Color(0.08, 0.08, 0.08), 0.9)
	n.add_child(box(Vector3(5.2, 1.0, 3.0), Vector3(0, 0.6, 0), paint))
	for z: float in [-1.7, 1.7]:
		n.add_child(box(Vector3(5.6, 1.1, 0.8), Vector3(0, 0.1, z), dark))
	n.add_child(cyl(1.05, 1.25, 0.8, Vector3(0.2, 1.6, 0), paint, 20))
	n.add_child(mesh(_cyl_mesh(0.18, 3.6), Vector3(2.2, 2.0, 0), paint, Vector3(0, 0, 90)))
	return n


static func _cyl_mesh(r: float, h: float) -> CylinderMesh:
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 10
	return c


static func armor_column() -> Node3D:
	var n: Node3D = Node3D.new()
	n.add_child(tank(Vector3(-1.5, 0, -1.8), 0, Color(0.20, 0.24, 0.13)))
	n.add_child(tank(Vector3(1.3, 0, 1.8), 0, Color(0.18, 0.22, 0.12)))
	n.rotation_degrees.y = -20
	return n


static func artillery_piece(pos: Vector3, rot: float) -> Node3D:
	var n: Node3D = Node3D.new()
	n.position = pos
	n.rotation_degrees.y = rot
	var paint: StandardMaterial3D = flat(Color(0.30, 0.30, 0.20), 0.7, 0.2)
	var dark: StandardMaterial3D = flat(Color(0.08, 0.08, 0.08), 0.9)
	n.add_child(box(Vector3(2.4, 0.5, 1.6), Vector3(0, 0.8, 0), paint))
	n.add_child(box(Vector3(0.5, 1.4, 1.6), Vector3(0, 0.9, 0), paint))
	for z: float in [-1.0, 1.0]:
		n.add_child(mesh(_cyl_mesh(0.7, 0.3), Vector3(0, 0.7, z), dark, Vector3(90, 0, 0)))
	n.add_child(mesh(_cyl_mesh(0.16, 4.0), Vector3(1.9, 1.9, 0), paint, Vector3(0, 0, 70)))
	n.add_child(box(Vector3(2.2, 0.15, 0.3), Vector3(-1.6, 0.4, 0), dark))
	return n


static func artillery_battery() -> Node3D:
	var n: Node3D = Node3D.new()
	n.add_child(artillery_piece(Vector3(-1.5, 0, -1.8), 0))
	n.add_child(artillery_piece(Vector3(1.3, 0, 1.8), 0))
	n.rotation_degrees.y = -20
	return n


static func apc(pos: Vector3) -> Node3D:
	var n: Node3D = Node3D.new()
	n.position = pos
	var paint: StandardMaterial3D = flat(Color(0.22, 0.27, 0.17), 0.6, 0.25)
	var dark: StandardMaterial3D = flat(Color(0.07, 0.07, 0.07), 0.9)
	n.add_child(box(Vector3(4.4, 1.5, 2.2), Vector3(0, 1.0, 0), paint))
	n.add_child(box(Vector3(2.2, 0.7, 2.0), Vector3(-0.4, 2.1, 0), paint))
	for x: float in [-1.5, -0.5, 0.5, 1.5]:
		for z: float in [-1.15, 1.15]:
			n.add_child(mesh(_cyl_mesh(0.5, 0.35), Vector3(x, 0.5, z), dark, Vector3(90, 0, 0)))
	n.add_child(mesh(_cyl_mesh(0.07, 1.6), Vector3(0.9, 2.6, 0), dark, Vector3(0, 0, 90)))
	return n


static func mech_column() -> Node3D:
	var n: Node3D = Node3D.new()
	n.add_child(apc(Vector3(-1.5, 0, -1.8)))
	n.add_child(apc(Vector3(1.3, 0, 1.8)))
	n.rotation_degrees.y = -20
	return n


static func missile_truck() -> Node3D:
	var n: Node3D = Node3D.new()
	var paint: StandardMaterial3D = flat(Color(0.22, 0.27, 0.17), 0.6, 0.25)
	var white: StandardMaterial3D = flat(Color(0.88, 0.88, 0.85), 0.5, 0.1)
	var dark: StandardMaterial3D = flat(Color(0.07, 0.07, 0.07), 0.9)
	n.add_child(box(Vector3(6.0, 0.7, 2.2), Vector3(0, 0.9, 0), paint))
	n.add_child(box(Vector3(1.6, 1.3, 2.2), Vector3(-2.3, 1.8, 0), paint))
	for x: float in [-2.2, -0.4, 1.4, 2.6]:
		for z: float in [-1.15, 1.15]:
			n.add_child(mesh(_cyl_mesh(0.5, 0.35), Vector3(x, 0.5, z), dark, Vector3(90, 0, 0)))
	var rocket: Node3D = Node3D.new()
	rocket.position = Vector3(0.6, 1.4, 0)
	rocket.rotation_degrees.z = 38
	rocket.add_child(mesh(_cyl_mesh(0.38, 5.0), Vector3(0, 2.0, 0), white))
	var cone: CylinderMesh = CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.38
	cone.height = 1.0
	rocket.add_child(mesh(cone, Vector3(0, 4.9, 0), paint))
	n.add_child(rocket)
	n.rotation_degrees.y = -20
	return n


static func aircraft() -> Node3D:
	var n: Node3D = Node3D.new()
	var skin: StandardMaterial3D = flat(Color(0.32, 0.36, 0.42), 0.4, 0.5)
	var fus: CapsuleMesh = CapsuleMesh.new()
	fus.radius = 0.55
	fus.height = 5.2
	n.add_child(mesh(fus, Vector3(0, 3.0, 0), skin, Vector3(0, 0, 90)))
	n.add_child(box(Vector3(2.0, 0.12, 6.8), Vector3(-0.2, 2.95, 0), skin, Vector3(0, 0, 0)))
	n.add_child(box(Vector3(0.9, 0.1, 2.4), Vector3(-2.3, 3.05, 0), skin))
	n.add_child(box(Vector3(0.9, 1.0, 0.1), Vector3(-2.3, 3.2, 0), skin))
	n.add_child(mesh(_sphere(0.5), Vector3(1.2, 3.35, 0), flat(Color(0.2, 0.3, 0.4), 0.1, 0.8)))
	n.rotation_degrees.y = -25
	return n


static func _sphere(r: float) -> SphereMesh:
	var s: SphereMesh = SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	return s


static func drone() -> Node3D:
	var n: Node3D = Node3D.new()
	var body: StandardMaterial3D = flat(Color(0.15, 0.16, 0.18), 0.4, 0.5)
	n.add_child(box(Vector3(1.6, 0.5, 1.0), Vector3(0, 3.0, 0), body))
	n.add_child(mesh(_sphere(0.28), Vector3(0.9, 3.15, 0), flat(Color(0.6, 0.85, 1.0), 0.1, 0.0, 1.5)))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			n.add_child(box(Vector3(0.12, 0.12, 0.9), Vector3(sx * 0.8, 3.2, sz * 0.5), body, Vector3(0, 45 * sx * sz, 0)))
			n.add_child(cyl(0.65, 0.65, 0.05, Vector3(sx * 1.15, 3.35, sz * 1.0), flat(Color(0.35, 0.36, 0.4), 0.5, 0.0), 16))
	return n


# --- Ağaç (prosedürel çam) ------------------------------------------------------

static func pine(seed_v: int, tall: float) -> Node3D:
	var n: Node3D = Node3D.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v
	var bark: StandardMaterial3D = mat("forrest_ground_01", 0.5, Color(0.45, 0.32, 0.22))
	n.add_child(cyl(0.22, 0.34, tall * 0.35, Vector3.ZERO, bark, 8))
	var layers: int = 6
	for i: int in layers:
		var t: float = float(i) / layers
		var r: float = (1.0 - t) * tall * 0.34 + 0.25
		var h: float = tall * 0.30
		var g: float = 0.28 + rng.randf() * 0.08
		var m: StandardMaterial3D = mat("forrest_ground_01", 0.9, Color(0.16, g, 0.14), 0.95)
		var c: CylinderMesh = CylinderMesh.new()
		c.top_radius = 0.02
		c.bottom_radius = r
		c.height = h
		c.radial_segments = 9
		var mi: MeshInstance3D = mesh(c, Vector3(rng.randf_range(-0.08, 0.08), tall * 0.22 + t * tall * 0.62 + h * 0.5, rng.randf_range(-0.08, 0.08)), m)
		mi.rotation_degrees.y = rng.randf() * 360.0
		n.add_child(mi)
	return n


# --- İş listesi --------------------------------------------------------------------

static func all() -> Array:
	var jobs: Array = []
	var nat: Array = [
		["tree_a", "res://assets/models/island_tree_02/island_tree_02.gltf", 7.0, false, Vector2i(256, 320), 11.0, Vector3(0, 3.6, 0)],
		["boulder_a", "res://assets/models/boulder_01/boulder_01.gltf", 4.0, true, Vector2i(192, 160), 6.0, Vector3(0, 1.4, 0)],
		["rock_b", "res://assets/models/rock_09/rock_09.gltf", 3.0, true, Vector2i(192, 160), 5.0, Vector3(0, 1.0, 0)],
		["shrub_a", "res://assets/models/shrub_04/shrub_04.gltf", 2.2, true, Vector2i(160, 140), 4.0, Vector3(0, 0.8, 0)],
	]
	for a: Array in nat:
		var path: String = a[1]
		jobs.append({ "name": a[0], "fit": a[2], "fit_max": a[3], "size": a[4], "ortho": a[5], "center": a[6], "build": func() -> Node3D: return BakeJobs.model(path) })
	for i: int in 3:
		var sv: int = i * 17 + 5
		var tall: float = 6.0 + i * 1.4
		jobs.append({ "name": "pine_%d" % i, "size": Vector2i(192, 256), "ortho": 10.0, "center": Vector3(0, 3.4, 0), "build": func() -> Node3D: return BakeJobs.pine(sv, tall) })
	for era: int in 4:
		for level: int in 3:
			var e: int = era
			var l: int = level
			jobs.append({ "name": "city_%d_%d" % [era, level], "size": Vector2i(640, 560), "ortho": 46.0, "center": Vector3(0, 9.0, 0), "build": func() -> Node3D: return BakeJobs.cluster(e, l) })
	var units: Array = [
		["unit_infantry", BakeJobs.infantry_squad, Vector3(0, 1.1, 0), 5.2],
		["unit_cavalry", BakeJobs.cavalry_troop, Vector3(0, 1.6, 0), 7.5],
		["unit_tank", BakeJobs.armor_column, Vector3(0, 1.0, 0), 9.0],
		["unit_aircraft", BakeJobs.aircraft, Vector3(0, 2.6, 0), 8.0],
		["unit_artillery", BakeJobs.artillery_battery, Vector3(0, 1.0, 0), 9.0],
		["unit_mech", BakeJobs.mech_column, Vector3(0, 1.0, 0), 9.0],
		["unit_missile", BakeJobs.missile_truck, Vector3(0, 2.0, 0), 9.0],
		["unit_drone", BakeJobs.drone, Vector3(0, 3.0, 0), 4.2],
	]
	for u: Array in units:
		jobs.append({ "name": u[0], "size": Vector2i(256, 224), "ortho": u[3], "center": u[2], "build": u[1] })
	return jobs
