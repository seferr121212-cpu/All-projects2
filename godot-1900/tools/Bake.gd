extends Node
## Çevrimdışı sprite pişirici: 3B modelleri/prosedürel yapıları izometrik (2:1) PNG'ye çevirir.
## Çalıştırma: godot --path godot-1900 --rendering-driver opengl3 res://tools/Bake.tscn
## Çıktı: res://assets/sprites/*.png (oyun yalnızca bu PNG'leri kullanır).

const OUT: String = "res://assets/sprites/"
const PITCH: float = -30.0
const YAW: float = 45.0

var _vp: SubViewport
var _root: Node3D


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_setup_viewport()
	var jobs: Array = BakeJobs.all()
	for job: Dictionary in jobs:
		await _bake(job)
	print("BAKE DONE ", jobs.size())
	get_tree().quit()


func _setup_viewport() -> void:
	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.68, 0.80)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -40, 0)
	sun.light_energy = 1.45
	sun.light_color = Color(1.0, 0.95, 0.85)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 200.0
	_vp.add_child(sun)
	_root = Node3D.new()
	_vp.add_child(_root)


func _bake(job: Dictionary) -> void:
	for c: Node in _root.get_children():
		c.queue_free()
	await get_tree().process_frame
	var node: Node3D = job["build"].call()
	_root.add_child(node)
	if job.has("fit"):
		_fit(node, float(job["fit"]), bool(job.get("fit_max", false)))
	var size: Vector2i = job["size"]
	_vp.size = size
	# Kamera: izometrik ortografik
	var cam: Camera3D = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = job["ortho"]
	var basis: Basis = Basis.from_euler(Vector3(deg_to_rad(PITCH), deg_to_rad(YAW), 0.0))
	var center: Vector3 = job.get("center", Vector3.ZERO)
	cam.transform = Transform3D(basis, center + basis.z * 80.0)
	cam.near = 0.1
	cam.far = 300.0
	_vp.add_child(cam)
	cam.current = true
	for i: int in 6:
		await RenderingServer.frame_post_draw
	var img: Image = _vp.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(OUT + job["name"] + ".png"))
	print("baked ", job["name"], " ", img.get_size())
	cam.queue_free()


func _aabb_of(n: Node3D) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	for mi: Node in n.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		var a: AABB = m.global_transform * m.get_aabb()
		box = a if first else box.merge(a)
		first = false
	return box


## Modeli hedef yüksekliğe (veya en büyük boyuta) ölçekler, tabanı orijine oturtur.
func _fit(n: Node3D, target: float, use_max: bool) -> void:
	var a: AABB = _aabb_of(n)
	var dim: float = maxf(a.size.x, maxf(a.size.y, a.size.z)) if use_max else a.size.y
	n.scale *= target / maxf(dim, 0.0001)
	a = _aabb_of(n)
	var c: Vector3 = a.get_center()
	n.position -= Vector3(c.x, a.position.y, c.z)
