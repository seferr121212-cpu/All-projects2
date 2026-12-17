class_name PlanAtlas
extends RefCounted
## Şehir planı sprite'larının (assets/plan/p_*.png) yarım çözünürlüklü tek doku atlası.
## Dünya haritasında binlerce bina sprite'ı y-sıralı çizilir; hepsi aynı dokuyu kullanınca
## Godot onları toplu çizer (her farklı doku ayrı çizim çağrısı demekti).

const SCALE: float = 0.5
const WIDTH: int = 4096
const PAD: int = 8

static var _tex: Dictionary = {}     # ad -> AtlasTexture
static var _built: bool = false


## Atlastaki doku (yoksa null). Sprite ölçeği 1/SCALE ile, ofseti SCALE ile çarpılmalı.
static func get_tex(sprite_name: String) -> Texture2D:
	if not _built:
		_build()
	return _tex.get(sprite_name)


static func _build() -> void:
	_built = true
	var names: Array[String] = []
	for f: String in DirAccess.get_files_at("res://assets/plan"):
		var n: String = f.trim_suffix(".import").trim_suffix(".remap")
		if n.begins_with("p_") and n.ends_with(".png") and not names.has(n.get_basename()):
			names.append(n.get_basename())
	var imgs: Array = []
	for n: String in names:
		var t: Texture2D = load("res://assets/plan/%s.png" % n)
		if t == null:
			continue
		var img: Image = t.get_image()
		if img == null:
			continue
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(maxi(1, int(img.get_width() * SCALE)), maxi(1, int(img.get_height() * SCALE)), Image.INTERPOLATE_BILINEAR)
		imgs.append([n, img])
	imgs.sort_custom(func(a: Array, b: Array) -> bool: return (a[1] as Image).get_height() > (b[1] as Image).get_height())
	# Raf yerleşimi
	var x: int = PAD
	var y: int = PAD
	var shelf: int = 0
	var rects: Dictionary = {}
	for e: Array in imgs:
		var img: Image = e[1]
		if x + img.get_width() + PAD > WIDTH:
			x = PAD
			y += shelf + PAD
			shelf = 0
		rects[e[0]] = Rect2i(x, y, img.get_width(), img.get_height())
		x += img.get_width() + PAD
		shelf = maxi(shelf, img.get_height())
	var height: int = nearest_po2(y + shelf + PAD)
	var atlas: Image = Image.create_empty(WIDTH, height, false, Image.FORMAT_RGBA8)
	for e: Array in imgs:
		var img: Image = e[1]
		var r: Rect2i = rects[e[0]]
		atlas.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), r.position)
	atlas.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(atlas)
	for n: String in rects:
		var at: AtlasTexture = AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(rects[n])
		_tex[n] = at
