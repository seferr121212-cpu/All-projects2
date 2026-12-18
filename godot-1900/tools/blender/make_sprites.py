"""Şehir, birim ve bina ikonlarını Blender (Cycles) ile izometrik PNG olarak üretir.

Kullanım: python make_sprites.py <proje_kökü> [hangi: cities|units|icons|all] [örnek] [çözünürlük çarpanı]
Çıktı:    assets/sprites/*.png ve data/sprites.json (her sprite için zemin noktasının piksel konumu)
"""
import json
import random
import math
import os
import sys

import bpy
import mathutils
import numpy as np

ROOT = sys.argv[1]
WHAT = sys.argv[2] if len(sys.argv) > 2 else "all"
SAMPLES = int(sys.argv[3]) if len(sys.argv) > 3 else 48
RESF = float(sys.argv[4]) if len(sys.argv) > 4 else 1.0
TEX = os.path.join(ROOT, "assets", "textures")
OUT = os.path.join(ROOT, "assets", "sprites")
ICONS = os.path.join(ROOT, "assets", "icons")
META_PATH = os.path.join(ROOT, "data", "sprites.json")
os.makedirs(OUT, exist_ok=True)
os.makedirs(ICONS, exist_ok=True)
META = json.load(open(META_PATH)) if os.path.exists(META_PATH) else {}

R = mathutils.Vector((1, 1, 0)).normalized()
U = mathutils.Vector((-0.3535534, 0.3535534, 0.8660254))
Z = R.cross(U)


def lin(c):
    return tuple((v / 255.0) ** 2.2 for v in c) + (1.0,)


# --- Sahne kurulumu -------------------------------------------------------------------
def reset_scene(sun_tilt=42):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = SAMPLES
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 4
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "AgX"
    try:
        sc.view_settings.look = "AgX - Punchy"
    except Exception:
        pass
    # Harita ile aynı güneş yönü
    sun = bpy.data.lights.new("Sun", "SUN")
    sun.energy = 4.2
    sun.angle = math.radians(3.0)
    sun.color = (1.0, 0.96, 0.88)
    so = bpy.data.objects.new("Sun", sun)
    so.rotation_euler = (math.radians(sun_tilt), 0, math.radians(-150))
    sc.collection.objects.link(so)
    w = bpy.data.worlds.new("W")
    sc.world = w
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.68, 0.90, 1)
    w.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.6
    # Gölge yakalayıcı zemin
    bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, 0))
    g = bpy.context.active_object
    g.name = "Ground"
    g.is_shadow_catcher = True
    cam_d = bpy.data.cameras.new("Cam")
    cam_d.type = "ORTHO"
    cam_d.clip_start = 0.1
    cam_d.clip_end = 2000
    cam = bpy.data.objects.new("Cam", cam_d)
    sc.collection.objects.link(cam)
    sc.camera = cam
    return sc, cam


def render_sprite(sc, cam, name, width_m, res_x, res_y, look_up=0.0, folder=None):
    """width_m: görüntü genişliğinin karşılığı (BU). look_up: odak noktasının zeminden yüksekliği (ekran yukarı yönünde)."""
    target = U * look_up
    cam.matrix_world = mathutils.Matrix([[R.x, U.x, Z.x, 0], [R.y, U.y, Z.y, 0], [R.z, U.z, Z.z, 0], [0, 0, 0, 1]])
    cam.location = target + Z * 600
    cam.data.ortho_scale = width_m
    sc.render.resolution_x = int(res_x * RESF)
    sc.render.resolution_y = int(res_y * RESF)
    sc.render.resolution_percentage = 100
    sc.render.filepath = os.path.join(folder or OUT, name + ".png")
    bpy.ops.render.render(write_still=True)
    fade_edges(sc.render.filepath)
    ppb = res_x / width_m
    # Zemin noktası (0,0,0) ekranda odak noktasının look_up * ppb kadar altında.
    META[name] = {"origin": [res_x / 2.0, res_y / 2.0 + look_up * ppb], "size": [res_x, res_y], "px_per_m": ppb}
    print("sprite", name)


def fade_edges(path, border=0.07):
    """Gölgeler kadraj kenarında sert bitmesin: sol/sağ/alt kenara doğru alfa yumuşakça sıfırlanır."""
    img = bpy.data.images.load(path, check_existing=False)
    w, h = img.size
    px = np.empty(w * h * 4, np.float32)
    img.pixels.foreach_get(px)
    px = px.reshape(h, w, 4)               # Blender: satır 0 = alt
    bx = max(1, int(w * border))
    by = max(1, int(h * border))
    fx = np.clip(np.minimum(np.arange(w), w - 1 - np.arange(w)) / bx, 0, 1)
    fy = np.clip(np.arange(h) / by, 0, 1)
    k = (fx[None, :] * fy[:, None])
    k = k * k * (3 - 2 * k)
    px[..., 3] *= k
    img.pixels.foreach_set(px.ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


# --- Malzemeler -------------------------------------------------------------------
_mats = {}


def tex_node(nt, name, scale=1.0):
    co = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (scale, scale, scale)
    nt.links.new(co.outputs["Object"], mp.inputs["Vector"])
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = bpy.data.images.load(os.path.join(TEX, name + ".jpg"), check_existing=True)
    t.projection = "BOX"
    t.projection_blend = 0.2
    nt.links.new(mp.outputs["Vector"], t.inputs["Vector"])
    return t.outputs["Color"]


def mixc(nt, fac, a, b):
    m = nt.nodes.new("ShaderNodeMix")
    m.data_type = "RGBA"
    if isinstance(fac, float):
        m.inputs[0].default_value = fac
    else:
        nt.links.new(fac, m.inputs[0])
    for i, v in ((6, a), (7, b)):
        if isinstance(v, tuple):
            m.inputs[i].default_value = v
        else:
            nt.links.new(v, m.inputs[i])
    return m.outputs[2]


def tint(nt, col, rgbv):
    m = nt.nodes.new("ShaderNodeMix")
    m.data_type = "RGBA"
    m.blend_type = "MULTIPLY"
    m.inputs[0].default_value = 1.0
    nt.links.new(col, m.inputs[6])
    m.inputs[7].default_value = rgbv
    return m.outputs[2]


def detail_col(nt, base, texname, scale, amount=0.6):
    t = tex_node(nt, texname, scale)
    bw = nt.nodes.new("ShaderNodeRGBToBW")
    nt.links.new(t, bw.inputs[0])
    k = nt.nodes.new("ShaderNodeMath")
    k.operation = "MULTIPLY"
    nt.links.new(bw.outputs[0], k.inputs[0])
    k.inputs[1].default_value = 1.0 / 0.21
    pw = nt.nodes.new("ShaderNodeMath")
    pw.operation = "POWER"
    nt.links.new(k.outputs[0], pw.inputs[0])
    pw.inputs[1].default_value = amount
    comb = nt.nodes.new("ShaderNodeCombineColor")
    for i in range(3):
        nt.links.new(pw.outputs[0], comb.inputs[i])
    m = nt.nodes.new("ShaderNodeMix")
    m.data_type = "RGBA"
    m.blend_type = "MULTIPLY"
    m.inputs[0].default_value = 1.0
    m.inputs[6].default_value = lin(base)
    nt.links.new(comb.outputs[0], m.inputs[7])
    return m.outputs[2]


def material(key, base=None, tex=None, tex_scale=1.0, rough=0.8, metal=0.0, windows=None, roof=None, emit=0.0, tint_col=None, detail=None):
    """windows: (glass_rgb, sütun aralığı m, kat yüksekliği m, pencere oranı) -> cephede pencere ızgarası.
    roof: üst yüzler için ayrı renk/doku (rgb ya da doku adı)."""
    if key in _mats:
        return _mats[key]
    m = bpy.data.materials.new(key)
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    col = tex_node(nt, tex, tex_scale) if tex else None
    if detail:
        col = detail_col(nt, base, detail, tex_scale)
    if col is not None and tint_col:
        col = tint(nt, col, lin(tint_col))
    if col is None:
        col = nt.nodes.new("ShaderNodeRGB").outputs[0]
        col.default_value = lin(base)
    out_col = col
    rough_out = None
    if windows:
        glass, sx, sz, frac = windows
        co = nt.nodes.new("ShaderNodeTexCoord")
        sep = nt.nodes.new("ShaderNodeSeparateXYZ")
        nt.links.new(co.outputs["Object"], sep.inputs[0])
        # yatay koordinat: x + y (her iki cephe için), dikey: z
        add = nt.nodes.new("ShaderNodeMath")
        add.operation = "ADD"
        nt.links.new(sep.outputs[0], add.inputs[0])
        nt.links.new(sep.outputs[1], add.inputs[1])
        comb = nt.nodes.new("ShaderNodeCombineXYZ")
        nt.links.new(add.outputs[0], comb.inputs[0])
        nt.links.new(sep.outputs[2], comb.inputs[1])
        br = nt.nodes.new("ShaderNodeTexBrick")
        br.offset = 0.0
        br.inputs["Scale"].default_value = 1.0
        br.inputs["Brick Width"].default_value = sx
        br.inputs["Row Height"].default_value = sz
        br.inputs["Mortar Size"].default_value = min(sx, sz) * (1 - frac) * 0.5
        br.inputs["Mortar Smooth"].default_value = 0.0
        nt.links.new(comb.outputs[0], br.inputs["Vector"])
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        sepn = nt.nodes.new("ShaderNodeSeparateXYZ")
        nt.links.new(geo.outputs["Normal"], sepn.inputs[0])
        side = nt.nodes.new("ShaderNodeMath")
        side.operation = "LESS_THAN"
        nt.links.new(sepn.outputs[2], side.inputs[0])
        side.inputs[1].default_value = 0.5
        # pencere = tuğla (Fac=0) ve yan yüz
        inv = nt.nodes.new("ShaderNodeMath")
        inv.operation = "SUBTRACT"
        inv.inputs[0].default_value = 1.0
        nt.links.new(br.outputs["Fac"], inv.inputs[1])
        win = nt.nodes.new("ShaderNodeMath")
        win.operation = "MULTIPLY"
        nt.links.new(inv.outputs[0], win.inputs[0])
        nt.links.new(side.outputs[0], win.inputs[1])
        out_col = mixc(nt, win.outputs[0], col, lin(glass))
        rr = nt.nodes.new("ShaderNodeMapRange")
        nt.links.new(win.outputs[0], rr.inputs["Value"])
        rr.inputs["To Min"].default_value = rough
        rr.inputs["To Max"].default_value = 0.08
        rough_out = rr.outputs[0]
        if emit > 0:
            em = nt.nodes.new("ShaderNodeMath")
            em.operation = "MULTIPLY"
            nt.links.new(win.outputs[0], em.inputs[0])
            em.inputs[1].default_value = emit
            nt.links.new(em.outputs[0], p.inputs["Emission Strength"])
            p.inputs["Emission Color"].default_value = lin((255, 226, 160))
    if roof is not None:
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        sepn = nt.nodes.new("ShaderNodeSeparateXYZ")
        nt.links.new(geo.outputs["Normal"], sepn.inputs[0])
        top = nt.nodes.new("ShaderNodeMath")
        top.operation = "GREATER_THAN"
        nt.links.new(sepn.outputs[2], top.inputs[0])
        top.inputs[1].default_value = 0.9
        rc = tex_node(nt, roof, 0.5) if isinstance(roof, str) else lin(roof)
        out_col = mixc(nt, top.outputs[0], out_col, rc)
    nt.links.new(out_col, p.inputs["Base Color"])
    if rough_out is not None:
        nt.links.new(rough_out, p.inputs["Roughness"])
    _mats[key] = m
    return m


# --- Geometri yardımcıları -------------------------------------------------------------
def obj_from(verts, faces, mat, name="o"):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(mat)
    return o


def box(x, y, z, w, d, h, mat, rot=0.0):
    hw, hd = w / 2, d / 2
    c, s = math.cos(rot), math.sin(rot)
    pts = []
    for zz in (z, z + h):
        for dx, dy in ((-hw, -hd), (hw, -hd), (hw, hd), (-hw, hd)):
            pts.append((x + dx * c - dy * s, y + dx * s + dy * c, zz))
    faces = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    return obj_from(pts, faces, mat, "box")


def gable(x, y, z, w, d, h, mat, rot=0.0, over=0.25):
    """Beşik çatı: w boyunca mahya."""
    hw, hd = w / 2 + over, d / 2 + over
    c, s = math.cos(rot), math.sin(rot)

    def P(dx, dy, dz):
        return (x + dx * c - dy * s, y + dx * s + dy * c, z + dz)
    v = [P(-hw, -hd, 0), P(hw, -hd, 0), P(hw, hd, 0), P(-hw, hd, 0), P(-hw, 0, h), P(hw, 0, h)]
    f = [(0, 1, 5, 4), (2, 3, 4, 5), (0, 4, 3), (1, 2, 5), (0, 3, 2, 1)]
    return obj_from(v, f, mat, "roof")


def cyl(x, y, z, r, h, mat, seg=16, r2=None):
    bpy.ops.mesh.primitive_cone_add(vertices=seg, radius1=r, radius2=r if r2 is None else r2, depth=h, location=(x, y, z + h / 2))
    o = bpy.context.active_object
    o.data.materials.append(mat)
    bpy.ops.object.shade_smooth()
    return o


def sphere(x, y, z, r, mat, sub=2, sz=1.0):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=r, location=(x, y, z))
    o = bpy.context.active_object
    o.scale.z = sz
    o.data.materials.append(mat)
    bpy.ops.object.shade_smooth()
    return o


# --- Bina kütüphanesi ------------------------------------------------------------------
def M():
    return {
        "brick_house": material("brick_house", tex="red_brick_03", tex_scale=0.5, tint_col=(255, 200, 180), windows=((40, 50, 60), 1.6, 1.4, 0.35)),
        "plaster": material("plaster", base=(226, 208, 176), detail="concrete_wall_007", tex_scale=0.4, windows=((40, 50, 60), 1.6, 1.4, 0.35)),
        "tile_roof": material("tile_roof", tex="clay_roof_tiles_02", tex_scale=0.6, rough=0.7),
        "grey_roof": material("grey_roof", tex="grey_roof_tiles", tex_scale=0.6, rough=0.7),
        "factory": material("factory", tex="factory_brick", tex_scale=0.4, windows=((50, 60, 70), 2.4, 3.0, 0.45)),
        "concrete_flat": material("concrete_flat", base=(190, 186, 178), detail="concrete_wall_007", tex_scale=0.3, roof=(120, 118, 112)),
        "apart": material("apart", base=(176, 172, 164), detail="concrete_wall_007", tex_scale=0.3, windows=((60, 80, 100), 1.8, 1.5, 0.5), roof=(105, 103, 100)),
        "apart_warm": material("apart_warm", base=(206, 180, 150), detail="concrete_wall_007", tex_scale=0.3, windows=((60, 80, 100), 1.8, 1.5, 0.5), roof=(105, 103, 100)),
        "office": material("office", base=(170, 176, 182), windows=((55, 85, 115), 1.4, 1.6, 0.7), roof=(90, 92, 96), rough=0.5),
        "glass": material("glass", base=(120, 150, 170), windows=((60, 105, 150), 1.2, 1.4, 0.88), roof=(80, 86, 92), rough=0.25, metal=0.3),
        "glass_dark": material("glass_dark", base=(80, 90, 100), windows=((40, 70, 110), 1.0, 1.3, 0.9), roof=(70, 72, 76), rough=0.2, metal=0.4),
        "stone": material("stone", base=(214, 204, 184), detail="concrete_wall_007", tex_scale=0.4, windows=((50, 60, 70), 2.0, 2.6, 0.3)),
        "metal": material("metal", tex="metal_plate", tex_scale=0.5, rough=0.4, metal=0.6),
        "dark": material("dark", base=(40, 40, 42)),
        "white": material("white", base=(235, 235, 232), rough=0.5),
        "green_roof": material("green_roof", base=(80, 130, 100), rough=0.5, metal=0.3),
        "solar": material("solar", base=(25, 45, 90), rough=0.15, metal=0.5),
        "asphalt": material("asphalt", tex="asphalt_04", tex_scale=0.3),
        "cobble": material("cobble", tex="red_brick_03", tex_scale=1.2, tint_col=(150, 140, 130)),
        "leaf": material("leaf", base=(60, 110, 40)),
        "bark": material("bark", base=(70, 48, 30)),
        "water": material("water", base=(50, 130, 160), rough=0.3),
        "red": material("red", base=(190, 40, 40), rough=0.5),
        "grass": material("grass", base=(90, 130, 50)),
        "field": material("field", base=(190, 168, 90)),
        "sand": material("sand", base=(196, 176, 130)),
    }


def tree(x, y, s=1.0):
    mt = M()
    cyl(x, y, 0, 0.18 * s, 1.6 * s, mt["bark"], 6)
    sphere(x, y, 2.4 * s, 1.3 * s, mt["leaf"], 2, 0.9)


def house(x, y, rot, mt, rng, era):
    w = rng.uniform(3.5, 5.0)
    d = rng.uniform(3.0, 4.0)
    h = rng.uniform(2.6, 3.4) * (1 if rng.random() < 0.6 else 1.7)
    wall = mt["brick_house"] if rng.random() < 0.6 else mt["plaster"]
    box(x, y, 0, w, d, h, wall, rot)
    gable(x, y, h, w, d, rng.uniform(1.3, 1.9), mt["tile_roof"] if rng.random() < 0.75 else mt["grey_roof"], rot)
    if rng.random() < 0.3:
        box(x + 0.8, y, h, 0.5, 0.5, 1.6, mt["brick_house"], rot)


def factory(x, y, rot, mt, rng, size=1.0, chimneys=2):
    w, d, h = 12 * size, 7 * size, 5 * size
    box(x, y, 0, w, d, h, mt["factory"], rot)
    c, s = math.cos(rot), math.sin(rot)
    n = 4
    for i in range(n):   # testere dişi çatı
        ox = -w / 2 + w / n * (i + 0.5)
        gable(x + ox * c, y + ox * s, h, w / n - 0.3, d, 1.6 * size, mt["metal"], rot + math.pi / 2, 0.1)
    for k in range(chimneys):
        ox = -w / 2 + 1.5 + k * 2.6
        cyl(x + ox * c - (d / 2 + 1.2) * -s, y + ox * s + (d / 2 + 1.2) * c, 0, 0.75 * size, 14 * size, mt["factory"], 12, 0.55 * size)


def church(x, y, rot, mt):
    box(x, y, 0, 9, 5, 6, mt["stone"], rot)
    gable(x, y, 6, 9, 5, 2.8, mt["grey_roof"], rot)
    c, s = math.cos(rot), math.sin(rot)
    tx, ty = x - 5.5 * c, y - 5.5 * s
    box(tx, ty, 0, 3, 3, 11, mt["stone"], rot)
    cyl(tx, ty, 11, 2.0, 6, mt["grey_roof"], 4, 0.05).rotation_euler.z = rot + math.pi / 4


def town_hall(x, y, rot, mt):
    box(x, y, 0, 10, 7, 7, mt["stone"], rot)
    box(x, y, 7, 4, 4, 2, mt["stone"], rot)
    sphere(x, y, 9.5, 2.2, mt["green_roof"], 3, 0.9)
    gable(x, y, 7, 10, 7, 1.0, mt["grey_roof"], rot)


def apartment(x, y, rot, mt, rng, floors):
    w = rng.uniform(6, 9)
    d = rng.uniform(5, 7)
    h = floors * 3.0
    box(x, y, 0, w, d, h, mt["apart"] if rng.random() < 0.6 else mt["apart_warm"], rot)
    box(x, y, h, w + 0.3, d + 0.3, 0.5, mt["concrete_flat"], rot)
    for _ in range(2):
        box(x + rng.uniform(-w / 3, w / 3), y + rng.uniform(-d / 3, d / 3), h + 0.5, 1.0, 1.0, 0.8, mt["metal"], rot)


def office_tower(x, y, rot, mt, rng, floors, glass=False):
    w = rng.uniform(7, 10)
    d = rng.uniform(7, 10)
    floors = max(3, min(floors, 10 if glass else 9))
    h = floors * 3.2
    m = mt["glass"] if glass else mt["office"]
    box(x, y, 0, w, d, h, m, rot)
    if glass and rng.random() < 0.7:   # kademeli üst kısım
        box(x, y, h, w * 0.7, d * 0.7, h * 0.35, mt["glass_dark"], rot)
        h *= 1.3
        if rng.random() < 0.5:
            cyl(x, y, h, 0.15, 6, mt["metal"], 6)
    box(x, y, h, w * 0.4, d * 0.4, 1.2, mt["metal"], rot)


def cooling_tower(x, y, mt):
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=5, depth=16, location=(x, y, 8))
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.subdivide(number_cuts=10)
    bpy.ops.object.mode_set(mode='OBJECT')
    o = bpy.context.active_object
    for v in o.data.vertices:
        t = (v.co.z / 8.0 - 0.25) / 1.25      # boğaz noktası üst-orta
        k = 0.62 + 0.38 * (t * t)
        v.co.x *= k
        v.co.y *= k
    o.data.materials.append(mt["concrete_flat"])
    bpy.ops.object.shade_smooth()


def solar_field(x, y, rot, mt, n=4):
    c, s = math.cos(rot), math.sin(rot)
    for i in range(n):
        ox = (i - n / 2) * 2.4
        o = box(x + ox * c, y + ox * s, 0.6, 1.6, 7, 0.12, mt["solar"], rot)
        o.rotation_euler.y = 0.0


def wind_turbine(x, y, mt):
    cyl(x, y, 0, 0.35, 22, mt["white"], 10, 0.2)
    box(x, y, 21.6, 2.4, 1.2, 1.0, mt["white"])
    hub = mathutils.Vector((x - 1.3, y, 22.1))
    for k in range(3):
        a = k * math.tau / 3 + 0.4
        d = mathutils.Vector((0, math.cos(a), math.sin(a)))      # kanat yönü (YZ düzleminde)
        w = mathutils.Vector((0, -math.sin(a), math.cos(a))) * 0.35
        tip = hub + d * 9.0
        obj_from([hub + w, hub - w, tip - w * 0.3, tip + w * 0.3], [(0, 1, 2, 3)], mt["white"], "blade")


def streets(mt, radius, era):
    m = mt["cobble"] if era == 0 else mt["asphalt"]
    w = 2.6 if era < 2 else 3.6
    for ang in (0.0, math.pi / 2):
        o = box(0, 0, 0, radius * 2.1, w, 0.05, m, ang)
    o = box(0, 0, 0, 9, 9, 0.06, m)


# --- Şehir yerleşimi -------------------------------------------------------------------
def build_city(era, level):
    mt = M()
    rng = np.random.default_rng(1000 + era)
    radius = [16, 22, 28][level]
    streets(mt, radius, era)
    # Merkez yapılar
    if era <= 1:
        church(-6, 6, 0.0, mt)
        town_hall(7, -7, math.pi / 2, mt)
    elif era == 2:
        town_hall(7, -7, math.pi / 2, mt)
        office_tower(-7, 7, 0, mt, rng, 8)
    else:
        office_tower(-7, 7, 0, mt, rng, 13, glass=True)
        office_tower(7, -7, 0, mt, rng, 10, glass=True)
    # Bloklar: kutupsal ızgara üzerinde parseller (seviye arttıkça dış halkalar dolar)
    slots = []
    for ring in range(1, 9):
        r = 6 + ring * 4.2
        n = int(2 * math.pi * r / 7.5)
        for k in range(n):
            a = k / n * math.tau + ring * 0.37
            px, py = r * math.cos(a), r * math.sin(a)
            if abs(px) < 2.8 or abs(py) < 2.8:   # caddelere bina koyma
                continue
            if max(abs(px), abs(py)) < 11:
                continue
            slots.append((px, py, r))
    rng.shuffle(slots)
    slots.sort(key=lambda t: t[2] + rng.uniform(0, 6))
    used = 0
    max_r = radius
    for px, py, r in slots:
        if r > max_r:
            continue
        rot = math.atan2(py, px) + (math.pi / 2 if rng.random() < 0.5 else 0)
        rot = round(rot / (math.pi / 2)) * (math.pi / 2) + rng.uniform(-0.08, 0.08)
        centre_k = 1.0 - r / (max_r + 6)
        roll = rng.random()
        if era == 0:
            if r > max_r - 6 and roll < 0.12 and level >= 1:
                factory(px, py, rot, mt, rng, 0.8, 2)
            elif roll < 0.12:
                tree(px, py, rng.uniform(0.8, 1.1))
            else:
                house(px, py, rot, mt, rng, era)
        elif era == 1:
            if r > max_r - 6 and roll < 0.14:
                factory(px, py, rot, mt, rng, 1.0, 3)
            elif roll < 0.45 + centre_k * 0.3:
                apartment(px, py, rot, mt, rng, int(rng.integers(3, 6 + level)))
            elif roll < 0.55:
                tree(px, py)
            else:
                house(px, py, rot, mt, rng, era)
        elif era == 2:
            if r > max_r - 5 and roll < 0.08 and level >= 1:
                cooling_tower(px, py, mt)
            elif roll < 0.10 + centre_k * 0.45:
                office_tower(px, py, rot, mt, rng, int(rng.integers(5, 8 + level * 2) * (0.6 + centre_k)))
            elif roll < 0.72:
                apartment(px, py, rot, mt, rng, int(rng.integers(3, 7)))
            else:
                tree(px, py, 1.1)
        else:
            if r > max_r - 6 and roll < 0.10:
                solar_field(px, py, rot, mt, 3)
            elif r > max_r - 3 and roll < 0.16 and level >= 1:
                wind_turbine(px, py, mt)
            elif roll < 0.12 + centre_k * 0.5:
                office_tower(px, py, rot, mt, rng, int(rng.integers(6, 9 + level * 2) * (0.6 + centre_k)), glass=True)
            elif roll < 0.70:
                apartment(px, py, rot, mt, rng, int(rng.integers(3, 8)))
            else:
                tree(px, py, 1.2)
        used += 1
    return used


# --- Birimler ---------------------------------------------------------------------
def soldier(x, y, mt, uni, helmet, gun=True, rot=0.0):
    cyl(x, y, 0, 0.16, 0.85, uni, 8)                 # bacaklar
    cyl(x, y, 0.85, 0.24, 0.75, uni, 8, 0.2)          # gövde
    sphere(x, y, 1.78, 0.15, mt["skin"], 2)
    sphere(x, y, 1.86, 0.17, helmet, 2, 0.55)
    if gun:
        o = box(x + 0.22, y + 0.1, 1.0, 0.06, 0.06, 1.1, mt["dark"])
        o.rotation_euler = (0.0, -0.5, rot)
    box(x - 0.2, y, 1.0, 0.25, 0.35, 0.5, mt["pack"])   # sırt çantası


def horse(x, y, mt, rider_uni, rot=0.0):
    c, s = math.cos(rot), math.sin(rot)
    body = mt["horse"]
    box(x, y, 1.1, 2.0, 0.7, 0.8, body, rot)
    for dx in (-0.75, 0.75):
        for dy in (-0.22, 0.22):
            cyl(x + dx * c - dy * s, y + dx * s + dy * c, 0, 0.09, 1.15, body, 6)
    nx, ny = x + 1.05 * c, y + 1.05 * s
    box(nx, ny, 1.55, 0.45, 0.36, 0.85, body, rot)                       # boyun
    box(nx + 0.3 * c, ny + 0.3 * s, 2.15, 0.85, 0.32, 0.36, body, rot)    # baş
    box(x - 1.05 * c, y - 1.05 * s, 1.0, 0.15, 0.12, 0.9, mt["dark"], rot)   # kuyruk
    cyl(x, y, 1.9, 0.22, 0.7, rider_uni, 8, 0.18)
    sphere(x, y, 2.75, 0.15, mt["skin"], 2)
    sphere(x, y, 2.83, 0.17, mt["dark"], 2, 0.6)


def tank_m(x, y, mt, paint, rot=0.0, modern=False):
    c, s = math.cos(rot), math.sin(rot)
    box(x, y, 0.45, 5.4, 3.0, 0.9, paint, rot)
    for side in (-1.55, 1.55):
        box(x - side * s, y + side * c, 0, 5.8, 0.75, 0.95, mt["dark"], rot)
    t = cyl(x - 0.3 * c, y - 0.3 * s, 1.35, 1.1, 0.75, paint, 10, 0.95)
    o = box(x + 1.9 * c, y + 1.9 * s, 1.62, 3.6, 0.22, 0.22, paint, rot)


def apc_m(x, y, mt, paint, rot=0.0):
    c, s = math.cos(rot), math.sin(rot)
    box(x, y, 0.6, 4.6, 2.3, 1.5, paint, rot)
    box(x - 0.3 * c, y - 0.3 * s, 2.1, 2.0, 1.8, 0.5, paint, rot)
    for dx in (-1.6, -0.55, 0.55, 1.6):
        for dy in (-1.2, 1.2):
            o = cyl(x + dx * c - dy * s, y + dx * s + dy * c, 0.15, 0.5, 0.35, mt["dark"], 10)
            o.rotation_euler = (math.pi / 2, 0, rot)
            o.location.z = 0.5


def artillery_m(x, y, mt, paint, rot=0.0):
    c, s = math.cos(rot), math.sin(rot)
    box(x, y, 0.6, 1.8, 1.4, 0.5, paint, rot)
    for dy in (-0.9, 0.9):
        o = cyl(x - dy * s, y + dy * c, 0.0, 0.65, 0.2, mt["dark"], 12)
        o.rotation_euler = (math.pi / 2, 0, rot)
        o.location.z = 0.65
    o = cyl(x, y, 0.9, 0.13, 3.8, paint, 8)
    o.rotation_euler = (0, math.radians(62), rot)
    o.location = (x + 1.6 * c, y + 1.6 * s, 1.7)
    box(x - 1.6 * c, y - 1.6 * s, 0.15, 2.4, 0.25, 0.2, paint, rot)


def missile_m(x, y, mt, paint, rot=0.0):
    c, s = math.cos(rot), math.sin(rot)
    box(x, y, 0.6, 7.0, 2.4, 0.8, paint, rot)
    box(x - 2.7 * c, y - 2.7 * s, 1.4, 1.6, 2.4, 1.5, paint, rot)
    for dx in (-2.6, -0.8, 1.0, 2.6):
        for dy in (-1.2, 1.2):
            o = cyl(x + dx * c - dy * s, y + dx * s + dy * c, 0.0, 0.5, 0.35, mt["dark"], 10)
            o.rotation_euler = (math.pi / 2, 0, rot)
            o.location.z = 0.5
    tilt = math.radians(55)
    ax = mathutils.Vector((math.sin(tilt) * c, math.sin(tilt) * s, math.cos(tilt)))
    base = mathutils.Vector((x - 1.2 * c, y - 1.2 * s, 1.6))
    o = cyl(0, 0, 0, 0.42, 5.6, mt["white"], 14)
    o.rotation_euler = (0, tilt, rot)
    o.location = base + ax * 2.8
    n = cyl(0, 0, 0, 0.42, 1.0, mt["red"], 14, 0.0)
    n.rotation_euler = (0, tilt, rot)
    n.location = base + ax * 6.1


def jet(x, y, z, mt, paint, rot=0.0):
    c, s = math.cos(rot), math.sin(rot)
    o = cyl(0, 0, 0, 0.45, 7.0, paint, 14, 0.25)
    o.rotation_euler = (0, math.pi / 2, rot)
    o.location = (x, y, z)
    n = cyl(0, 0, 0, 0.25, 1.4, paint, 14, 0.0)
    n.rotation_euler = (0, math.pi / 2, rot)
    n.location = (x + 4.1 * c, y + 4.1 * s, z)
    w = obj_from([(x + 1.0 * c, y + 1.0 * s, z), (x - 1.8 * c - 3.8 * s, y - 1.8 * s + 3.8 * c, z), (x - 2.4 * c - 3.8 * s, y - 2.4 * s + 3.8 * c, z),
                  (x - 2.0 * c, y - 2.0 * s, z), (x - 2.4 * c + 3.8 * s, y - 2.4 * s - 3.8 * c, z), (x - 1.8 * c + 3.8 * s, y - 1.8 * s - 3.8 * c, z)],
                 [(0, 1, 2, 3), (0, 3, 4, 5)], paint, "wing")
    w.modifiers.new("t", "SOLIDIFY").thickness = 0.12
    f = obj_from([(x - 2.2 * c, y - 2.2 * s, z), (x - 3.4 * c, y - 3.4 * s, z + 1.6), (x - 3.9 * c, y - 3.9 * s, z + 1.6), (x - 3.5 * c, y - 3.5 * s, z)], [(0, 1, 2, 3)], paint, "fin")
    f.modifiers.new("t", "SOLIDIFY").thickness = 0.1
    sphere(x + 2.2 * c, y + 2.2 * s, z + 0.35, 0.45, mt["canopy"], 2, 0.6)


def drone_m(x, y, z, mt):
    o = cyl(0, 0, 0, 0.35, 4.2, mt["white"], 12, 0.2)
    o.rotation_euler = (0, math.pi / 2, 0)
    o.location = (x, y, z)
    w = box(x + 0.2, y, z + 0.15, 0.7, 7.5, 0.08, mt["white"])
    box(x - 1.9, y, z + 0.1, 0.5, 2.2, 0.06, mt["white"])
    sphere(x + 1.6, y, z + 0.1, 0.42, mt["dark"], 2, 0.9)


UNITS = {
    # ad: (oluşturucu, kadraj genişliği m, odak yüksekliği m)
    "infantry": (lambda mt: [soldier(px, py, mt, mt["uniform"], mt["helmet"]) for px, py in ((-1.2, -0.6), (0.2, -1.3), (1.2, 0.2), (-0.4, 0.9), (0.8, 1.6))], 7.5, 1.0),
    "cavalry": (lambda mt: [horse(px, py, mt, mt["uniform"]) for px, py in ((-1.2, -1.2), (1.4, 1.0))], 9.5, 1.3),
    "tank": (lambda mt: [tank_m(-1.6, -2.2, mt, mt["olive"]), tank_m(1.6, 2.2, mt, mt["olive"])], 14.0, 1.0),
    "artillery": (lambda mt: [artillery_m(-1.4, -1.8, mt, mt["olive"]), artillery_m(1.4, 1.8, mt, mt["olive"])], 10.0, 1.0),
    "mech": (lambda mt: [apc_m(-1.4, -2.0, mt, mt["olive2"]), apc_m(1.4, 2.0, mt, mt["olive2"])], 13.0, 1.0),
    "missile": (lambda mt: [missile_m(0, 0, mt, mt["olive2"])], 13.0, 1.6),
    "aircraft": (lambda mt: [jet(0, 0, 6.0, mt, mt["grey_paint"])], 12.0, 5.5),
    "drone": (lambda mt: [drone_m(0, 0, 5.0, mt)], 9.0, 4.5),
}


def unit_mats(mt):
    mt["uniform"] = material("uniform", base=(92, 100, 62))
    mt["helmet"] = material("helmet", base=(70, 78, 50), rough=0.5)
    mt["skin"] = material("skin", base=(222, 180, 140))
    mt["pack"] = material("pack", base=(110, 96, 70))
    mt["horse"] = material("horse", base=(110, 70, 40))
    mt["olive"] = material("olive", base=(86, 96, 58), rough=0.6, metal=0.2)
    mt["olive2"] = material("olive2", base=(96, 104, 72), rough=0.6, metal=0.2)
    mt["grey_paint"] = material("grey_paint", base=(150, 158, 166), rough=0.35, metal=0.4)
    mt["canopy"] = material("canopy", base=(40, 60, 90), rough=0.05, metal=0.5)
    return mt


def do_units():
    for name, (fn, width, look) in UNITS.items():
        sc, cam = reset_scene()
        _mats.clear()
        mt = unit_mats(M())
        fn(mt)
        render_sprite(sc, cam, "unit_" + name, width, 256, 224, look_up=look)
        # İkon: aynı model, daha sıkı kadraj
        render_sprite(sc, cam, "unit_" + name, width * 0.95, 128, 128, look_up=look, folder=ICONS)


# --- Bina ve kaynak ikonları ------------------------------------------------------------
def columns(x, y, mt, n=4, w=8.0, h=5.0, rot=0.0):
    c, s = math.cos(rot), math.sin(rot)
    for i in range(n):
        ox = -w / 2 + w / (n - 1) * i
        cyl(x + ox * c + 2.4 * -s * 0 - 3.0 * s, y + ox * s + 3.0 * c, 0.6, 0.32, h, mt["white"], 12)


def classical(mt, dome=False):
    box(0, 0, 0, 10, 6, 0.6, mt["stone"])
    box(0, -0.6, 0.6, 9, 4.6, 5.0, mt["stone"])
    for i in range(5):
        cyl(-4 + i * 2.0, 2.4, 0.6, 0.32, 5.0, mt["white"], 12)
    gable(0, 0.4, 5.6, 6.2, 10.4, 1.8, mt["stone"], math.pi / 2, 0.2)
    if dome:
        cyl(0, -0.6, 5.6, 2.2, 1.6, mt["stone"], 20)
        sphere(0, -0.6, 7.2, 2.2, mt["green_roof"], 3, 0.9)


def harbor_scene(mt):
    box(0, 0, -0.38, 16, 16, 0.42, mt["water"])
    box(0, -2, 0, 12, 3, 0.7, mt["concrete_flat"])
    box(-3, -5, 0, 4, 3, 3, mt["brick_house"])
    gable(-3, -5, 3, 4, 3, 1.2, mt["tile_roof"])
    cyl(3, -2, 0.7, 0.3, 8, mt["red"], 8)
    o = box(3, -0.5, 8.4, 0.4, 5.0, 0.4, mt["red"])
    box(-1, 2.5, 0, 9, 2.6, 1.2, mt["dark"])
    box(-2, 2.5, 1.2, 3, 2.0, 1.6, mt["white"])


def cross(mt):
    box(0, 0, 0, 9, 6, 6, material("hosp", base=(232, 232, 228), windows=((70, 100, 130), 1.8, 1.6, 0.5), roof=(150, 150, 150)))
    box(2.5, 3.05, 3.2, 2.2, 0.1, 0.7, mt["red"])
    box(2.5, 3.05, 2.45, 0.7, 0.1, 2.2, mt["red"])
    box(-3, 0, 6, 2.5, 2.5, 0.3, material("heli", base=(60, 60, 64)))


BUILDINGS = {
    "farm": lambda mt: (box(0, 0, 0, 10, 8, 0.05, mt["field"]), box(-2.5, -1.5, 0, 4, 3, 3, material("barn", base=(150, 46, 38), detail="concrete_wall_007", tex_scale=0.4)), gable(-2.5, -1.5, 3, 4, 3, 1.6, mt["grey_roof"]), cyl(2.5, 2, 0, 0.9, 1.2, mt["field"], 12, 0.3)),
    "factory": lambda mt: factory(0, 0, 0.0, mt, np.random.default_rng(1), 0.8, 2),
    "university": lambda mt: classical(mt, dome=True),
    "barracks": lambda mt: (box(0, 0, 0, 11, 4.5, 3.4, mt["brick_house"]), gable(0, 0, 3.4, 11, 4.5, 1.4, mt["grey_roof"]), cyl(6.5, 3, 0, 0.08, 7, mt["metal"], 6), box(7.2, 3, 6.0, 1.4, 0.05, 0.9, mt["red"])),
    "market": lambda mt: [(box(x, y, 0, 2.2, 2.2, 1.6, mt["plaster"]), gable(x, y, 1.6, 2.2, 2.2, 0.8, material("awn%d" % k, base=c_)))
                          for k, (x, y, c_) in enumerate([(-3, -3, (190, 60, 50)), (0, -3, (60, 120, 180)), (3, -3, (220, 180, 60)), (-3, 1, (70, 150, 80)), (3, 1, (190, 60, 50)), (0, 1, (220, 180, 60))])],
    "mega_factory": lambda mt: factory(0, 0, 0.0, mt, np.random.default_rng(2), 1.1, 4),
    "power_plant": lambda mt: (cooling_tower(-3.5, 2, mt), cooling_tower(4, -3, mt), box(3, 5, 0, 6, 4, 5, mt["concrete_flat"])),
    "research_lab": lambda mt: (box(0, 0, 0, 10, 7, 5, mt["office"]), sphere(2, 0, 5, 2.4, mt["white"], 3, 1.0), box(-3, 0, 5, 1, 1, 3, mt["metal"])),
    "data_center": lambda mt: (box(0, 0, 0, 12, 8, 4, material("dc", base=(70, 76, 84), windows=((60, 140, 200), 0.6, 0.8, 0.3), roof=(110, 112, 116), emit=2.0)), [box(-4 + i * 2.6, -1.5 + (i % 2) * 3, 4, 1.8, 1.8, 1.0, mt["metal"]) for i in range(4)]),
    "solar_farm": lambda mt: solar_field(0, 0, 0.0, mt, 5),
    "finance_center": lambda mt: office_tower(0, 0, 0.0, mt, np.random.default_rng(5), 4, glass=True),
    "harbor": harbor_scene,
    "bank": lambda mt: classical(mt, dome=False),
    "hospital": cross,
    "arms_factory": lambda mt: (factory(0, 1.5, 0.0, mt, np.random.default_rng(3), 0.7, 1), tank_m(-0.5, -5.5, mt, material("olive", base=(86, 96, 58), rough=0.6, metal=0.2))),
}

RESOURCES = {
    "food": lambda mt: [sphere(-0.5, 0, 1.15, 1.15, mt["apple"], 3, 0.92), cyl(-0.45, 0, 2.0, 0.07, 0.6, mt["bark"], 6), sphere(-0.15, 0, 2.45, 0.35, mt["leaf"], 2, 0.3),
                        sphere(1.2, 0.8, 0.6, 0.75, mt["wheat"], 3, 0.55)],
    "industry": lambda mt: [cyl(0, 0, 0, 2.0, 0.8, mt["steel"], 24)] + [box(2.2 * math.cos(k * math.tau / 8), 2.2 * math.sin(k * math.tau / 8), 0, 0.9, 0.9, 0.8, mt["steel"], k * math.tau / 8) for k in range(8)] + [cyl(0, 0, 0.0, 0.8, 0.9, mt["dark"], 16)],
    "gold": lambda mt: [cyl(dx, dy, k * 0.34, 1.0, 0.3, mt["gold"], 24) for dx, dy, n in ((-0.8, 0.4, 5), (1.0, -0.4, 3), (0.2, 1.6, 2)) for k in range(n)],
    "science": lambda mt: [sphere(0, 0, 1.3, 1.3, mt["flask"], 3), cyl(0, 0, 2.3, 0.45, 1.6, mt["flask"], 16), sphere(0, 0, 1.1, 1.05, mt["liquid"], 3, 0.8)],
    "manpower": lambda mt: soldier(0, 0, mt, mt["uniform"], mt["helmet"]),
}


def do_icons():
    for name, fn in BUILDINGS.items():
        sc, cam = reset_scene()
        _mats.clear()
        mt = unit_mats(M())
        fn(mt)
        width, look = {"finance_center": (30.0, 7.5), "power_plant": (24.0, 5.0)}.get(name, (19.0, 3.2))
        render_sprite(sc, cam, "b_" + name, width, 128, 128, look_up=look, folder=ICONS)
    for name, fn in RESOURCES.items():
        sc, cam = reset_scene()
        sc.objects["Ground"].hide_render = True
        _mats.clear()
        mt = unit_mats(M())
        mt["wheat"] = material("wheat", base=(206, 150, 70))
        mt["apple"] = material("apple", base=(200, 36, 30), rough=0.35)
        mt["steel"] = material("steel", base=(170, 176, 184), rough=0.3, metal=0.9)
        mt["gold"] = material("goldm", base=(255, 196, 70), rough=0.2, metal=1.0)
        mt["flask"] = material("flask", base=(200, 230, 240), rough=0.05)
        mt["liquid"] = material("liquid", base=(80, 220, 160), rough=0.2, emit=0.0)
        fn(mt)
        look = 1.2 if name != "manpower" else 0.95
        render_sprite(sc, cam, "r_" + name, 6.0 if name != "manpower" else 2.6, 64, 64, look_up=look, folder=ICONS)


def do_cities():
    eras = [int(e) for e in os.environ.get("ERAS", "0,1,2,3").split(",")]
    for era in eras:
        for level in range(3):
            sc, cam = reset_scene(sun_tilt=30)   # daha dik güneş: kule gölgeleri kadraja sığar
            _mats.clear()
            n = build_city(era, level)
            render_sprite(sc, cam, "city_%d_%d" % (era, level), 100, 896, 768, look_up=14)
            print("city", era, level, "parts", n)


# --- Gemiler ve tahkimatlar -------------------------------------------------------------
def _rotp(x, y, rot):
    c, s = math.cos(rot), math.sin(rot)
    return x * c - y * s, x * s + y * c


def hull(L, B, H, mat, deck_mat, rot=0.0, bow=0.3, z0=0.0):
    """Sivri pruvalı, dar tabanlı gövde (x ekseni boyunca, pruva +x)."""
    n = 14
    rings = []
    for i in range(n + 1):
        t = i / n
        x = -L / 2 + L * t
        if t > 1 - bow:
            k = (1 - t) / bow
            w = B / 2 * (0.08 + 0.92 * math.sqrt(max(k, 0.0)))
        elif t < 0.08:
            w = B / 2 * (0.75 + 0.25 * t / 0.08)
        else:
            w = B / 2
        rings.append((x, w))
    verts, faces = [], []
    for x, w in rings:
        for (yy, zz) in ((-w, H), (w, H), (w * 0.55, 0.0), (-w * 0.55, 0.0)):
            px, py = _rotp(x, yy, rot)
            verts.append((px, py, z0 + zz))
    for i in range(n):
        a, b = i * 4, (i + 1) * 4
        for k in range(4):
            k2 = (k + 1) % 4
            faces.append((a + k, a + k2, b + k2, b + k))
    faces.append((0, 3, 2, 1))
    last = n * 4
    faces.append((last, last + 1, last + 2, last + 3))
    o = obj_from(verts, faces, mat, "hull")
    # güverte
    dv = []
    for x, w in rings:
        dv.append((x, -w * 0.97))
    for x, w in reversed(rings):
        dv.append((x, w * 0.97))
    dverts = [(*_rotp(x, y, rot), z0 + H + 0.03) for x, y in dv]
    obj_from(dverts, [tuple(range(len(dverts)))], deck_mat, "deck")
    return o


def at(x, y, rot):
    return _rotp(x, y, rot)


def turret(x, y, z, r, mt, rot, barrels=2, blen=None):
    px, py = at(x, y, rot)
    cyl(px, py, z, r, r * 0.55, mt["ship_grey"], 14)
    blen = blen or r * 2.2
    for k in range(barrels):
        off = (k - (barrels - 1) / 2) * r * 0.35
        bx, by = at(x + r * 0.6 + blen / 2, y + off, rot)
        box(bx, by, z + r * 0.22, blen, r * 0.14, r * 0.14, mt["dark"], rot)


def funnel(x, y, z, r, h, mt, rot):
    px, py = at(x, y, rot)
    cyl(px, py, z, r, h, mt["ship_dark"], 12)
    cyl(px, py, z + h, r * 1.02, h * 0.12, mt["dark"], 12)


def sbox(x, y, z, w, d, h, mat, rot):
    px, py = at(x, y, rot)
    return box(px, py, z, w, d, h, mat, rot)


def mast(x, y, z, h, mt, rot):
    px, py = at(x, y, rot)
    cyl(px, py, z, 0.18, h, mt["dark"], 6)
    sbox(x, y, z + h * 0.75, 0.15, 3.0, 0.15, mt["dark"], rot)


SHIP_ROT = math.radians(22)


def frigate(mt, r=SHIP_ROT):
    hull(40, 6.5, 3.0, mt["ship_hull_old"], mt["wood_deck"], r)
    sbox(-1, 0, 3.0, 9, 4, 2.4, mt["ship_grey_old"], r)
    sbox(-2, 0, 5.4, 4, 3, 1.6, mt["ship_grey_old"], r)
    funnel(2.5, 0, 3.0, 0.9, 6.0, mt, r)
    funnel(-4.5, 0, 3.0, 0.9, 6.0, mt, r)
    mast(9, 0, 3.0, 11, mt, r)
    mast(-11, 0, 3.0, 9, mt, r)
    turret(14, 0, 3.0, 1.3, mt, r, 1)
    turret(-15, 0, 3.0, 1.3, mt, r + math.pi, 1)


def dreadnought(mt, r=SHIP_ROT):
    hull(64, 10, 3.6, mt["ship_hull"], mt["wood_deck"], r)
    sbox(-2, 0, 3.6, 14, 6, 3.0, mt["ship_grey"], r)
    sbox(0, 0, 6.6, 6, 4.5, 3.4, mt["ship_grey"], r)
    sbox(1, 0, 10.0, 3, 3, 2.0, mt["ship_grey"], r)
    funnel(-4, 0, 6.6, 1.3, 5.0, mt, r)
    funnel(-8, 0, 6.6, 1.3, 5.0, mt, r)
    mast(3, 0, 12.0, 8, mt, r)
    turret(16, 0, 3.6, 2.3, mt, r, 2)
    turret(23, 0, 3.6, 2.0, mt, r, 2)
    turret(-18, 0, 3.6, 2.3, mt, r + math.pi, 2)
    turret(-25, 0, 3.6, 2.0, mt, r + math.pi, 2)


def destroyer(mt, r=SHIP_ROT):
    hull(38, 4.6, 2.6, mt["ship_hull"], mt["ship_deck"], r, bow=0.35)
    sbox(3, 0, 2.6, 6, 3.2, 2.6, mt["ship_grey"], r)
    sbox(4, 0, 5.2, 3, 2.6, 1.4, mt["ship_grey"], r)
    funnel(-2, 0, 2.6, 0.8, 4.0, mt, r)
    mast(2, 0, 6.6, 6, mt, r)
    turret(12, 0, 2.6, 1.0, mt, r, 1)
    turret(-12, 0, 2.6, 1.0, mt, r + math.pi, 1)
    for k in (-6, -8):
        px, py = at(k, 0, r)
        o = cyl(px, py, 2.9, 0.35, 4.0, mt["dark"], 8)
        o.rotation_euler = (0, math.pi / 2, r + 0.4)


def submarine(mt, r=SHIP_ROT):
    o = cyl(0, 0, 0, 2.2, 42, mt["sub_black"], 20, 1.3)
    o.rotation_euler = (0, math.pi / 2, r)
    o.location = (0, 0, 0.9)
    o.scale = (1, 1, 1)
    n = sphere(*at(-21, 0, r), 0.9, 2.15, mt["sub_black"], 3)
    n.scale = (1, 1, 1)
    sbox(3, 0, 1.8, 6, 2.2, 3.6, mt["sub_black"], r)
    sbox(5.5, 0, 4.4, 0.4, 5.0, 0.12, mt["sub_black"], r)
    px, py = at(3, 0, r)
    cyl(px, py, 5.4, 0.12, 2.2, mt["dark"], 6)
    sbox(-19, 0, 0.6, 1.2, 6, 0.15, mt["sub_black"], r)


def carrier(mt, r=SHIP_ROT):
    hull(70, 11, 4.0, mt["ship_hull"], mt["ship_deck"], r, bow=0.25)
    deck = [(-36, -9), (34, -7), (36, 7), (-36, 9)]
    sbox(0, 0, 4.0, 72, 18, 1.0, mt["flight_deck"], r)
    sbox(-4, 8, 5.0, 12, 2.8, 5.0, mt["ship_grey"], r)
    sbox(-4, 8, 10.0, 4, 2.0, 3.0, mt["ship_grey"], r)
    px, py = at(-4, 8, r)
    cyl(px, py, 13.0, 0.15, 3.5, mt["dark"], 6)
    for k in range(5):
        px, py = at(-25 + k * 9, 0, r)
        box(px, py, 5.02, 30, 0.25, 0.02, mt["white"], r)
    for (x, y) in ((-20, -4), (-12, -4), (-4, -4), (12, 3), (20, -2)):
        px, py = at(x, y, r)
        jet_small(px, py, 5.3, mt, r)


def jet_small(x, y, z, mt, rot):
    c, s = math.cos(rot), math.sin(rot)
    o = cyl(0, 0, 0, 0.35, 5.2, mt["grey_paint"], 10, 0.2)
    o.rotation_euler = (0, math.pi / 2, rot)
    o.location = (x, y, z)
    w = box(x - 0.6 * c, y - 0.6 * s, z - 0.05, 1.8, 6.0, 0.1, mt["grey_paint"], rot)


def missile_cruiser(mt, r=SHIP_ROT):
    hull(52, 7.5, 3.4, mt["ship_hull"], mt["ship_deck"], r, bow=0.3)
    sbox(0, 0, 3.4, 16, 6, 3.6, mt["ship_grey"], r)
    sbox(-1, 0, 7.0, 9, 4.4, 3.0, mt["ship_grey"], r)
    sbox(-1, 0, 10.0, 4, 3, 3.2, mt["ship_grey"], r)
    for side in (-1, 1):
        sbox(1.6, side * 2.25, 7.4, 2.4, 0.1, 2.4, mt["radar_panel"], r)
    turret(19, 0, 3.4, 1.1, mt, r, 1, 3.0)
    for i in range(3):
        for j in range(4):
            sbox(11 + i * 1.3, -2 + j * 1.3, 3.42, 1.0, 1.0, 0.12, mt["dark"], r)
            sbox(-14 - i * 1.3, -2 + j * 1.3, 3.42, 1.0, 1.0, 0.12, mt["dark"], r)
    px, py = at(-1, 0, r)
    cyl(px, py, 13.2, 0.2, 4.0, mt["dark"], 6)
    sbox(-9, 0, 3.4, 6, 5, 0.1, mt["white"], r)


SHIPS = {
    "frigate": (frigate, 46.0, 4.0),
    "dreadnought": (dreadnought, 70.0, 5.5),
    "destroyer": (destroyer, 42.0, 3.5),
    "submarine": (submarine, 46.0, 2.0),
    "carrier": (carrier, 78.0, 6.0),
    "missile_cruiser": (missile_cruiser, 58.0, 5.0),
}


def ship_mats(mt):
    mt["ship_hull"] = material("ship_hull", base=(110, 116, 124), detail="metal_plate", tex_scale=0.5, rough=0.5, metal=0.3)
    mt["ship_hull_old"] = material("ship_hull_old", base=(60, 62, 66), detail="metal_plate", tex_scale=0.5, rough=0.6, metal=0.3)
    mt["ship_grey"] = material("ship_grey", base=(150, 156, 162), rough=0.45, metal=0.3)
    mt["ship_grey_old"] = material("ship_grey_old", base=(196, 190, 176), rough=0.6)
    mt["ship_dark"] = material("ship_dark", base=(70, 72, 76), rough=0.5)
    mt["ship_deck"] = material("ship_deck", base=(96, 98, 100), rough=0.8)
    mt["wood_deck"] = material("wood_deck", base=(170, 130, 86), rough=0.8)
    mt["flight_deck"] = material("flight_deck", base=(64, 66, 70), detail="asphalt_04", tex_scale=0.3, rough=0.9)
    mt["sub_black"] = material("sub_black", base=(34, 36, 40), rough=0.4, metal=0.3)
    mt["radar_panel"] = material("radar_panel", base=(90, 100, 110), rough=0.3, metal=0.5)
    return mt


def do_ships():
    for name, (fn, width, look) in SHIPS.items():
        sc, cam = reset_scene()
        _mats.clear()
        mt = ship_mats(unit_mats(M()))
        fn(mt)
        render_sprite(sc, cam, "ship_" + name, width, 320, 224, look_up=look)
        render_sprite(sc, cam, "ship_" + name, width * 0.92, 128, 128, look_up=look, folder=ICONS)


def watchtower(mt):
    box(0, 0, 0, 12, 12, 0.05, mt["grass"])
    for dx, dy in ((-1.3, -1.3), (1.3, -1.3), (1.3, 1.3), (-1.3, 1.3)):
        o = cyl(dx, dy, 0, 0.16, 6.0, mt["bark"], 6)
    box(0, 0, 6.0, 3.6, 3.6, 0.25, mt["bark"])
    box(0, 0, 6.25, 3.2, 3.2, 1.9, material("wood_wall", base=(140, 100, 64)))
    gable(0, 0, 8.15, 3.2, 3.2, 1.3, mt["tile_roof"])
    cyl(1.4, 1.4, 9.0, 0.06, 2.6, mt["dark"], 6)
    box(2.0, 1.4, 11.0, 1.2, 0.05, 0.8, mt["red"])
    for k in range(6):
        box(-5 + k * 2.0, -4.2, 0, 0.12, 0.12, 1.3, mt["bark"])
    box(0, -4.2, 0.9, 10.5, 0.06, 0.06, mt["dark"])


def trench_scene(mt):
    box(0, 0, -0.05, 14, 12, 0.1, mt["grass"])
    rng = np.random.default_rng(4)
    pts = [(-6, -2), (-3, 1), (0, -1.5), (3, 1.5), (6, -1)]
    for (x1, y1), (x2, y2) in zip(pts[:-1], pts[1:]):
        ang = math.atan2(y2 - y1, x2 - x1)
        L = math.hypot(x2 - x1, y2 - y1)
        box((x1 + x2) / 2, (y1 + y2) / 2, 0.0, L + 0.6, 1.4, 0.06, material("mud", base=(84, 62, 42)), ang)
        for k in range(int(L / 0.7) + 1):
            t = k / max(1, int(L / 0.7))
            sx, sy = x1 + (x2 - x1) * t, y1 + (y2 - y1) * t
            for side in (-1, 1):
                sphere(sx - side * 0.9 * math.sin(ang), sy + side * 0.9 * math.cos(ang), 0.25, 0.42, material("sandbag", base=(186, 166, 120)), 2, 0.55)
    for k in range(7):
        x = -6 + k * 2.0
        box(x, 3.6, 0, 0.12, 0.12, 1.4, mt["bark"])
        box(x + 1.0, 3.6, 0.7, 2.0, 0.05, 0.05, mt["dark"], 0.4)
        box(x + 1.0, 3.6, 1.1, 2.0, 0.05, 0.05, mt["dark"], -0.4)


def minefield_scene(mt):
    box(0, 0, -0.05, 14, 12, 0.1, material("dirt", base=(140, 116, 80)))
    rng = np.random.default_rng(9)
    for k in range(14):
        x, y = rng.uniform(-5.5, 5.5), rng.uniform(-4.5, 4.5)
        cyl(x, y, 0.0, 0.55, 0.22, material("mine", base=(70, 78, 56), rough=0.4, metal=0.4), 14)
        cyl(x, y, 0.22, 0.14, 0.1, mt["red"], 8)
    cyl(-4, -4, 0, 0.1, 2.4, mt["bark"], 6)
    o = obj_from([(-4.0 - 0.9, -3.95, 2.0), (-4.0 + 0.9, -3.95, 2.0), (-4.0, -3.95, 3.5)], [(0, 1, 2)], material("warn", base=(230, 190, 40)), "sign")
    o.modifiers.new("t", "SOLIDIFY").thickness = 0.06


def bunker_scene(mt):
    box(0, 0, -0.05, 14, 12, 0.1, mt["grass"])
    conc = material("bunker_c", base=(160, 158, 150), detail="concrete_wall_007", tex_scale=0.4)
    o = sphere(0, 0, 0, 5.0, conc, 3, 0.55)
    box(0, -4.7, 1.0, 4.5, 0.6, 0.45, mt["dark"])
    for k in range(9):
        a = k / 9 * math.tau
        sphere(6.0 * math.cos(a), 5.2 * math.sin(a), 0.2, 0.6, material("sandbag", base=(186, 166, 120)), 2, 0.5)
    box(0, -5.6, 0.0, 2.0, 2.0, 0.05, material("mud", base=(84, 62, 42)))
    box(2.5, -2.2, 2.3, 0.2, 0.2, 1.2, mt["dark"])


def aa_scene(mt):
    box(0, 0, -0.05, 14, 12, 0.1, mt["grass"])
    paint = material("olive", base=(86, 96, 58), rough=0.6, metal=0.2)
    cyl(0, 0, 0, 3.2, 0.5, material("bunker_c", base=(160, 158, 150), detail="concrete_wall_007", tex_scale=0.4), 20)
    cyl(0, 0, 0.5, 1.6, 1.2, paint, 14)
    box(0, 0, 1.7, 2.2, 2.0, 1.4, paint)
    tilt = math.radians(50)
    for dy in (-0.5, 0.5):
        o = cyl(0, 0, 0, 0.14, 5.5, mt["dark"], 8)
        o.rotation_euler = (0, tilt, math.radians(-30))
        ax = mathutils.Vector((math.sin(tilt) * math.cos(math.radians(-30)), math.sin(tilt) * math.sin(math.radians(-30)), math.cos(tilt)))
        o.location = mathutils.Vector((-dy * math.sin(math.radians(-30)), dy * math.cos(math.radians(-30)), 2.6)) + ax * 2.75
    for k in range(6):
        a = k / 6 * math.tau
        sphere(4.0 * math.cos(a), 4.0 * math.sin(a), 0.2, 0.6, material("sandbag", base=(186, 166, 120)), 2, 0.5)


def radar_scene(mt):
    box(0, 0, -0.05, 14, 12, 0.1, mt["grass"])
    box(-2.5, 2.0, 0, 4.0, 3.0, 2.6, mt["concrete_flat"])
    for dx, dy in ((-0.8, -0.8), (0.8, -0.8), (0.8, 0.8), (-0.8, 0.8)):
        cyl(2 + dx, -1 + dy, 0, 0.12, 6.0, mt["metal"], 6)
    box(2, -1, 6.0, 2.2, 2.2, 0.4, mt["metal"])
    d = cyl(0, 0, 0, 3.6, 1.6, mt["white"], 28, 0.35)
    d.rotation_euler = (math.radians(-60), 0, math.radians(30))
    d.location = (2, -1, 8.2)
    cyl(2, -1, 6.4, 0.25, 1.4, mt["metal"], 8)


def surveil_scene(mt):
    box(0, 0, -0.05, 14, 12, 0.1, mt["grass"])
    cyl(0, 0, 0, 0.45, 11.0, mt["metal"], 10, 0.25)
    for k in range(3):
        a = k / 3 * math.tau
        box(0.5 * math.cos(a), 0.5 * math.sin(a), 8.0 + k, 1.0, 0.35, 0.5, mt["dark"], a)
    box(0, 0, 11.0, 0.15, 0.15, 2.0, mt["dark"])
    sphere(0, 0, 9.4, 0.8, mt["white"], 2)
    box(3.5, 2.5, 0, 3.6, 2.4, 2.4, material("dc", base=(70, 76, 84), windows=((60, 140, 200), 0.6, 0.8, 0.3), roof=(110, 112, 116), emit=2.0))
    for k in range(8):
        box(-6 + k * 1.7, -4.5, 0, 0.1, 0.1, 2.0, mt["metal"])
    box(0, -4.5, 1.0, 12, 0.03, 1.8, material("fence", base=(150, 150, 150), rough=0.5, metal=0.6))


FORT_ICONS = {
    "outpost": (watchtower, 15.0, 4.0),
    "trench": (trench_scene, 15.0, 0.5),
    "minefield": (minefield_scene, 14.0, 0.4),
    "bunker": (bunker_scene, 15.0, 1.2),
    "aa": (aa_scene, 14.0, 2.0),
    "radar": (radar_scene, 15.0, 4.0),
    "surveil": (surveil_scene, 15.0, 4.5),
}


def do_forts():
    for name, (fn, width, look) in FORT_ICONS.items():
        sc, cam = reset_scene()
        _mats.clear()
        mt = unit_mats(M())
        fn(mt)
        render_sprite(sc, cam, "f_" + name, width, 128, 128, look_up=look, folder=ICONS)


def globe_scene(mt):
    sea = material("globe_sea", base=(40, 110, 190), rough=0.35)
    land = material("globe_land", base=(80, 160, 70), rough=0.7)
    brass = material("brass", base=(200, 160, 70), rough=0.25, metal=1.0)
    wood = material("globe_wood", base=(110, 70, 40), rough=0.6)
    cyl(0, 0, 0, 1.3, 0.3, wood, seg=32)
    cyl(0, 0, 0.3, 0.18, 0.9, brass)
    sphere(0, 0, 2.5, 1.45, sea, sub=4)
    rng = random.Random(7)
    for i in range(14):
        th = rng.uniform(0, math.tau)
        ph = rng.uniform(-0.9, 0.9)
        x, y, z = math.cos(th) * math.cos(ph), math.sin(th) * math.cos(ph), math.sin(ph)
        o = sphere(x * 1.33, y * 1.33, 2.5 + z * 1.33, rng.uniform(0.32, 0.55), land, sub=2, sz=0.45)
        o.rotation_mode = "QUATERNION"
        o.rotation_quaternion = mathutils.Vector((0, 0, 1)).rotation_difference(mathutils.Vector((x, y, z)))
    bpy.ops.mesh.primitive_torus_add(major_radius=1.62, minor_radius=0.06, location=(0, 0, 2.5), rotation=(math.radians(90), 0, math.radians(30)))
    bpy.context.active_object.data.materials.append(brass)


def do_misc():
    sc, cam = reset_scene()
    sc.objects["Ground"].hide_render = True
    _mats.clear()
    mt = unit_mats(M())
    globe_scene(mt)
    render_sprite(sc, cam, "n_globe", 5.0, 128, 128, look_up=2.4, folder=ICONS)


# --- Şehir planlama sprite'ları (assets/plan) -------------------------------------------
PLAN = os.path.join(ROOT, "assets", "plan")
TILE_M = 8.0          # bir ızgara karesinin kenarı (m)
PLAN_PPM = 12.0       # piksel / metre


def _plan_rng(seed):
    return np.random.default_rng(seed)


def _shop(mt, rng, w=5.0, h=3.2):
    wall = mt["plaster"] if rng.random() < 0.5 else mt["brick_house"]
    box(0, 0, 0, w, w * 0.9, h, wall)
    col = [(190, 60, 50), (60, 120, 180), (220, 180, 60), (70, 150, 80)][int(rng.integers(0, 4))]
    box(0, w * 0.45 + 0.3, h * 0.55, w * 0.9, 0.8, 0.12, material("awn_%d_%d_%d" % col, base=col))
    box(0, 0, h, w + 0.2, w * 0.9 + 0.2, 0.3, mt["concrete_flat"])


def _res(level, seed):
    def fn(mt):
        rng = _plan_rng(seed)
        r = random.Random(seed)
        if level == 1:
            house(-0.6, 0.3, rng.uniform(-0.2, 0.2), mt, r, 0)
            tree(2.6, -2.4, 0.8)
        elif level == 2:
            h = 3.0 * int(rng.integers(3, 5))
            box(0, 0, 0, 6.2, 5.6, h, mt["apart"] if rng.random() < 0.5 else mt["apart_warm"])
            box(0, 0, h, 6.5, 5.9, 0.5, mt["concrete_flat"])
            tree(-3.0, 3.0, 0.6)
        else:
            h = 3.0 * int(rng.integers(9, 13))
            box(0, 0, 0, 6.4, 6.4, h, mt["apart"] if rng.random() < 0.5 else mt["glass"])
            box(0, 0, h, 4.0, 4.0, 1.5, mt["metal"])
    return fn


def _com(level, seed):
    def fn(mt):
        rng = _plan_rng(seed)
        if level == 1:
            _shop(mt, rng)
        elif level == 2:
            h = 3.2 * int(rng.integers(4, 6))
            box(0, 0, 0, 6.3, 6.3, h, mt["office"])
            box(0, 3.2, 0, 6.3, 0.6, 3.0, mt["glass_dark"])
        else:
            office_tower(0, 0, 0.0, mt, rng, int(rng.integers(9, 12)), glass=True)
    return fn


def _ind(level, seed):
    def fn(mt):
        rng = _plan_rng(seed)
        if level == 1:
            box(0, 0, 0, 6.0, 5.0, 3.5, mt["factory"])
            gable(0, 0, 3.5, 6.0, 5.0, 1.4, mt["metal"])
            box(-2.0, 3.2, 0, 1.5, 1.0, 1.0, material("crate", base=(140, 100, 60)))
        elif level == 2:
            factory(0, 0, 0.0, mt, rng, 0.52, 1)
        else:
            box(-0.8, 0.8, 0, 5.0, 4.6, 6.0, material("ind3", base=(200, 204, 210), windows=((70, 90, 110), 2.0, 1.4, 0.6), roof=(120, 124, 128)))
            cyl(2.2, -2.2, 0, 1.1, 4.5, mt["metal"], 16)
            cyl(-0.4, -2.6, 0, 0.9, 3.5, mt["metal"], 16)
            cyl(2.6, 2.4, 0, 0.45, 14, mt["white"], 12, 0.35)
    return fn


def _police(mt):
    box(0, 0, 0, 6.0, 5.0, 4.0, material("police", base=(210, 214, 222), windows=((50, 70, 110), 1.4, 1.4, 0.5), roof=(40, 70, 140)))
    box(0, 2.6, 4.0, 2.4, 0.2, 0.7, material("pblue", base=(30, 70, 170)))
    box(2.4, 3.4, 0, 1.6, 2.6, 1.2, material("pcar", base=(240, 240, 240)))


def _fire(mt):
    box(0, 0, 0, 6.4, 5.6, 4.6, mt["brick_house"])
    for k in range(2):
        box(-1.5 + k * 3.0, 2.85, 0, 2.2, 0.1, 3.0, mt["red"])
    box(-2.8, -2.0, 4.6, 1.2, 1.2, 3.0, mt["brick_house"])


def _school(mt):
    box(-2, 0, 0, 10, 5, 6, mt["brick_house"])
    gable(-2, 0, 6, 10, 5, 1.6, mt["tile_roof"])
    box(4.5, -3, 0, 4, 7, 6, mt["brick_house"])
    gable(4.5, -3, 6, 4, 7, 1.6, mt["tile_roof"], math.pi / 2)
    box(-1, 5.5, 0, 9, 4, 0.06, mt["grass"])
    cyl(-5.5, 5.5, 0, 0.06, 6, mt["metal"], 6)


def _park(mt):
    box(0, 0, 0, 7.6, 7.6, 0.08, mt["grass"])
    box(0, 0, 0.05, 7.6, 1.0, 0.06, mt["field"])
    cyl(0, 0, 0, 1.2, 0.5, mt["concrete_flat"], 20)
    cyl(0, 0, 0.5, 0.9, 0.1, mt["water"], 20)
    for x, y in ((-2.6, -2.4), (2.4, -2.6), (-2.5, 2.6), (2.7, 2.4)):
        tree(x, y, 0.75)


def _water_tower(mt):
    for x, y in ((-1.2, -1.2), (1.2, -1.2), (-1.2, 1.2), (1.2, 1.2)):
        cyl(x, y, 0, 0.18, 9, mt["metal"], 8)
    cyl(0, 0, 9, 2.4, 3.2, material("wtank", base=(200, 210, 220), rough=0.35, metal=0.4), 24)
    sphere(0, 0, 12.2, 2.4, material("wtank2", base=(200, 210, 220), rough=0.35, metal=0.4), 3, 0.35)


def _coal(mt):
    factory(-1.5, 1.5, 0.0, mt, _plan_rng(9), 0.75, 0)
    cyl(5, -4, 0, 1.4, 22, mt["brick_house"], 16, 0.9)
    box(-4, -5, 0, 5, 3, 1.2, mt["dark"])


def _solar_plan(mt):
    panel = material("solar_panel", base=(28, 52, 110))
    frame = material("solar_frame", base=(170, 174, 180))
    for i in range(5):
        for j in range(3):
            x, y = -7.6 + i * 3.8, -6.0 + j * 6.0
            box(x, y, 0.0, 0.25, 0.25, 0.9, frame)
            box(x, y, 0.9, 3.2, 4.4, 0.12, panel, 0.0)
    box(8.2, 8.0, 0, 2.4, 2.0, 2.2, mt["white"])


def _tram_stop(mt):
    pole = material("stop_pole", base=(70, 74, 80))
    glass = material("stop_glass", base=(170, 200, 215))
    box(0.0, 0.6, 0, 3.2, 0.12, 2.2, glass)
    for x in (-1.5, 1.5):
        box(x, 0.0, 0, 0.12, 1.3, 2.3, pole)
    box(0.0, 0.0, 2.3, 3.6, 1.6, 0.12, material("stop_roof", base=(200, 150, 40)))
    box(0.0, -0.1, 0.35, 2.4, 0.4, 0.45, mt["wood"] if "wood" in mt else pole)
    box(2.4, -0.8, 0, 0.1, 0.1, 2.8, pole)
    box(2.4, -0.8, 2.6, 0.7, 0.08, 0.7, material("stop_sign", base=(240, 190, 30)))
    box(-2.0, -2.2, 0, 5.5, 1.6, 0.05, material("stop_curb", base=(150, 150, 145)))


def _depot(mt):
    brick = mt["brick_house"]
    for k in range(3):
        y = -4.5 + k * 4.5
        box(0, y, 0, 13.0, 4.2, 4.2, brick)
        gable(0, y, 4.2, 13.0, 4.2, 1.6, mt["metal"])
        box(6.55, y, 0, 0.1, 2.8, 3.4, material("depot_door", base=(40, 60, 45)))
    rail = material("depot_rail", base=(120, 120, 125))
    for k in range(3):
        for dy in (-0.7, 0.7):
            box(9.0, -4.5 + k * 4.5 + dy, 0, 5.0, 0.15, 0.08, rail)


def _metro(mt):
    stone = material("metro_stone", base=(190, 186, 178))
    box(0, 0, 0, 5.6, 5.6, 0.3, stone)
    box(0, 1.2, 0, 3.4, 2.4, 3.2, material("metro_hall", base=(215, 218, 222), windows=((60, 90, 120), 1.6, 1.6, 0.6), roof=(90, 95, 100)))
    box(0, -1.4, 0.3, 2.2, 1.6, 0.05, material("metro_stairs", base=(40, 40, 44)))
    for x in (-1.15, 1.15):
        box(x, -1.4, 0.3, 0.12, 1.6, 0.9, stone)
    box(2.2, -2.2, 0, 0.14, 0.14, 3.4, material("stop_pole", base=(70, 74, 80)))
    cyl(2.2, -2.2, 3.4, 0.45, 0.6, material("metro_sign", base=(200, 40, 40)), 16)


def _train_station(mt):
    hall = material("station_hall", base=(205, 180, 140), windows=((60, 70, 90), 1.8, 2.2, 0.6), roof=(110, 60, 45))
    box(-3.0, 0, 0, 7.0, 12.0, 5.0, hall)
    gable(-3.0, 0, 5.0, 7.0, 12.0, 2.0, material("station_roof", base=(110, 60, 45)))
    box(-3.0, 0, 7.0, 1.2, 1.2, 2.5, hall)
    cyl(-3.6, 0, 8.2, 0.6, 0.15, material("station_clock", base=(245, 245, 235)), 16)
    plat = material("platform", base=(160, 158, 150))
    box(3.0, 0, 0, 3.0, 14.0, 0.6, plat)
    for y in (-5.5, -2.0, 1.5, 5.0):
        box(3.0, y, 0.6, 0.15, 0.15, 2.6, material("stop_pole", base=(70, 74, 80)))
    box(3.0, 0, 3.2, 3.6, 14.4, 0.15, mt["metal"])
    rail = material("depot_rail", base=(120, 120, 125))
    for x in (5.6, 6.8):
        box(x, 0, 0, 0.15, 15.5, 0.1, rail)


def _pier(mt):
    wood = material("pier_wood", base=(120, 88, 58))
    post = material("pier_post", base=(70, 52, 36))
    box(5.0, 0, 0.6, 10.0, 2.6, 0.25, wood)
    for x in (1.5, 4.5, 7.5, 9.8):
        for y in (-1.15, 1.15):
            box(x, y, -1.0, 0.3, 0.3, 1.8, post)
    box(9.6, 0, 0.85, 1.0, 3.6, 0.2, wood)
    hall = material("pier_hall", base=(235, 232, 222), windows=((60, 90, 120), 1.2, 1.2, 0.5), roof=(30, 110, 150))
    box(-1.0, 0, 0, 4.2, 4.6, 3.0, hall)
    gable(-1.0, 0, 3.0, 4.2, 4.6, 1.2, material("pier_roof", base=(30, 110, 150)))
    box(1.6, 1.9, 0, 0.12, 0.12, 3.2, post)
    box(1.6, 1.9, 3.0, 0.9, 0.08, 0.6, material("ferry_sign", base=(14, 165, 233)))


def _airport(mt):
    asph = material("rw_asphalt", base=(70, 72, 76))
    grass = material("rw_grass", base=(110, 140, 80))
    white = material("rw_white", base=(240, 240, 235))
    box(0, 0, 0, 40.0, 40.0, 0.04, grass)
    # Pist (tile v=1.1 -> y=+11.2), boydan boya
    box(0, 11.2, 0.05, 40.0, 7.0, 0.06, asph)
    for k in range(12):
        box(-17.5 + k * 3.2, 11.2, 0.12, 1.6, 0.35, 0.02, white)
    for x in (-18.6, 18.6):
        for j in range(4):
            box(x, 11.2 - 2.4 + j * 1.6, 0.12, 1.8, 0.4, 0.02, white)
    # Taksi yolu ve apron
    box(0, 4.0, 0.05, 36.0, 2.4, 0.06, asph)
    box(-2.0, -6.0, 0.05, 26.0, 9.0, 0.06, material("apron", base=(120, 122, 126)))
    for x in (-12.0, 8.0):
        box(x, -0.5, 0.05, 2.4, 7.0, 0.06, asph)
    # Terminal
    term = material("terminal", base=(220, 224, 230), windows=((40, 80, 120), 1.4, 2.4, 0.7), roof=(150, 155, 160))
    box(-2.0, -14.5, 0, 24.0, 7.0, 5.0, term)
    box(-2.0, -14.5, 5.0, 24.6, 7.6, 0.4, mt["metal"])
    for x in (-8.0, -2.0, 4.0):
        box(x, -9.6, 2.2, 1.4, 3.0, 1.2, mt["glass"] if "glass" in mt else term)
    # Kule
    cyl(14.5, -6.0, 0, 1.1, 13.0, material("tower", base=(225, 225, 220)), 16)
    cyl(14.5, -6.0, 13.0, 2.0, 2.2, material("tower_glass", base=(60, 110, 140)), 16)
    cyl(14.5, -6.0, 15.2, 2.2, 0.4, mt["metal"], 16)
    # Hangar
    box(13.5, -15.0, 0, 9.0, 8.0, 6.0, mt["metal"])
    # Park etmiş uçaklar (apronda)
    for x in (-10.0, -2.0, 6.0):
        body = material("plane_white", base=(245, 246, 248))
        box(x, -6.5, 1.0, 1.2, 7.0, 1.2, body)
        box(x, -6.0, 1.2, 9.0, 1.4, 0.2, body)
        box(x, -9.6, 1.4, 3.2, 0.8, 0.15, body)
        box(x, -9.8, 1.6, 0.2, 0.8, 2.0, material("plane_tail", base=(30, 90, 170)))


CAR_RGB = [(190, 40, 40), (40, 80, 170), (230, 230, 225), (40, 40, 45), (200, 170, 40), (60, 130, 80)]


def _car(x, y, rot, rgb, k):
    body = material("pcar_%d" % k, base=rgb)
    glass = material("pcar_glass", base=(50, 70, 90))
    if rot:
        box(x, y, 0.15, 1.7, 3.6, 0.7, body)
        box(x, y - 0.2, 0.85, 1.5, 1.8, 0.5, glass)
    else:
        box(x, y, 0.15, 3.6, 1.7, 0.7, body)
        box(x - 0.2, y, 0.85, 1.8, 1.5, 0.5, glass)


def _parking_lot(mt):
    box(0, 0, 0, 7.8, 7.8, 0.08, material("park_asph", base=(78, 80, 84)))
    white = material("rw_white", base=(240, 240, 235))
    for i in range(4):
        x = -3.6 + i * 2.4
        for y in (-2.1, 2.1):
            box(x, y, 0.09, 0.08, 3.2, 0.02, white)
    curb = material("stop_curb", base=(150, 150, 145))
    for y in (-3.85, 3.85):
        box(0, y, 0, 7.8, 0.15, 0.25, curb)
    k = 0
    for i, y in [(0, -2.1), (2, -2.1), (1, 2.1), (2, 2.1)]:
        _car(-2.4 + i * 2.4, y, True, CAR_RGB[k % len(CAR_RGB)], k)
        k += 1
    box(3.6, 0, 0, 0.12, 0.12, 2.6, material("stop_pole", base=(70, 74, 80)))
    box(3.6, 0, 2.4, 0.15, 1.1, 1.1, material("park_sign", base=(30, 90, 200)))


def _parking_garage(mt):
    conc = material("garage_conc", base=(196, 194, 188))
    dark = material("garage_dark", base=(60, 62, 66))
    for lv in range(4):
        z = lv * 2.9
        box(0, 0, z, 14.5, 14.5, 0.35, conc)
        if lv < 3:
            box(0, 0, z + 0.35, 13.8, 13.8, 2.55, dark)
        box(0, 7.1, z + 0.35, 14.5, 0.3, 1.0, conc)
        box(0, -7.1, z + 0.35, 14.5, 0.3, 1.0, conc)
        box(7.1, 0, z + 0.35, 0.3, 14.5, 1.0, conc)
        box(-7.1, 0, z + 0.35, 0.3, 14.5, 1.0, conc)
    box(0, 0, 11.6, 14.5, 14.5, 0.35, conc)
    white = material("rw_white", base=(240, 240, 235))
    for i in range(6):
        for y in (-3.8, 3.8):
            box(-6.0 + i * 2.4, y, 11.96, 0.08, 3.6, 0.02, white)
    k = 0
    for i in range(5):
        for y in (-3.8, 3.8):
            if (i * 2 + (y > 0)) % 3 != 1:
                c0 = len(CAR_RGB)
                body = CAR_RGB[k % c0]
                box(-4.8 + i * 2.4, y, 11.95, 1.7, 3.6, 0.7, material("pcar_%d" % (k % c0), base=body))
                box(-4.8 + i * 2.4, y - 0.2, 12.65, 1.5, 1.8, 0.5, material("pcar_glass", base=(50, 70, 90)))
                k += 1
    box(-6.0, 4.5, 11.95, 0.4, 0.4, 3.2, conc)
    box(-6.0, 4.5, 14.6, 0.3, 3.2, 3.2, material("park_sign", base=(30, 90, 200)))
    box(7.6, -3.5, 0, 1.6, 4.0, 3.0, material("garage_ramp", base=(170, 168, 160)))


PLAN_SPRITES = {
    "townhall": (lambda mt: town_hall(0, 0, 0.0, mt), 2, 1.3),
    "police": (_police, 1, 1.4), "fire_station": (_fire, 1, 1.4), "school": (_school, 2, 1.2),
    "park": (_park, 1, 1.2), "water_tower": (_water_tower, 1, 2.0), "coal_plant": (_coal, 2, 1.6),
    "tram_stop": (_tram_stop, 1, 1.2), "transit_depot": (_depot, 2, 1.2),
    "metro_station": (_metro, 1, 1.3), "train_station": (_train_station, 2, 1.3),
    "ferry_pier": (_pier, 2, 1.0), "airport": (_airport, 5, 1.0),
    "parking_lot": (_parking_lot, 1, 1.0), "parking_garage": (_parking_garage, 2, 1.0),
}


def _plan_render(name, fn, size, hr):
    sc, cam = reset_scene()
    cam.data.sensor_fit = "HORIZONTAL"   # ortho_scale = genişlik (uzun karelerde de)
    _mats.clear()
    mt = unit_mats(M())
    fn(mt)
    wm = size * TILE_M * math.sqrt(2) * 1.3
    rx = int(wm * PLAN_PPM)
    ry = int(rx * hr)
    look = 0.31 * ry / PLAN_PPM if hr < 3.0 else (ry * 0.5 - rx * 0.42) / PLAN_PPM
    render_sprite(sc, cam, "p_" + name, wm, rx, ry, look_up=look, folder=PLAN)


def do_plan():
    os.makedirs(PLAN, exist_ok=True)
    only = os.environ.get("PLAN_ONLY", "")
    HR = {("res", 1): 1.2, ("res", 2): 1.7, ("res", 3): 3.2, ("com", 1): 1.2, ("com", 2): 2.1, ("com", 3): 3.8,
          ("ind", 1): 1.2, ("ind", 2): 1.8, ("ind", 3): 1.8}
    for lvl in (1, 2, 3):
        for v in range(3):
            for kind, f in (("res", _res), ("com", _com), ("ind", _ind)):
                if v == 2 and kind != "res":
                    continue
                name = "%s%d_%d" % (kind, lvl, v)
                if only and not any(name.startswith(o) for o in only.split(",")):
                    continue
                _plan_render(name, f(lvl, 100 * lvl + 10 * v + len(kind)), 1, HR[(kind, lvl)])
    for name, (fn, size, hr) in PLAN_SPRITES.items():
        if not only or name.startswith(only):
            _plan_render(name, fn, size, hr)
    big = {"mega_factory": 3, "power_plant": 3, "solar_farm": 3}
    for name, fn in BUILDINGS.items():
        if not only or name.startswith(only):
            size = big.get(name, 2)
            if name == "solar_farm":
                fn = _solar_plan
            _plan_render(name, fn, size, 1.8 if name in ("finance_center", "power_plant") else 1.3)


# --- Arayüz ikonları: ideoloji amblemleri ve menü simgeleri (assets/icons/u_*.png) -------------
def _gear(x, y, z, r, h, teeth, mat):
    cyl(x, y, z, r, h, mat, 32)
    for k in range(teeth):
        a = k * math.tau / teeth
        box(x + (r + 0.18) * math.cos(a), y + (r + 0.18) * math.sin(a), z, 0.5, 0.42, h, mat, a)


def _ui_democracy(mt):
    classical(mt, dome=True)
    cyl(0, -0.6, 9.4, 0.06, 2.4, mt["metal"], 6)
    box(0.55, -0.6, 11.1, 1.1, 0.05, 0.7, material("flag_blue", base=(50, 110, 220)))


def _ui_authoritarian(mt):
    stone = material("keep", base=(120, 116, 110), tex="concrete_wall_007", tex_scale=0.5)
    box(0, 0, 0, 7, 7, 6, stone)
    for i in range(4):
        for j in range(4):
            if i in (0, 3) or j in (0, 3):
                box(-3 + i * 2.0, -3 + j * 2.0, 6, 0.9, 0.9, 0.9, stone)
    cyl(0, 0, 6, 1.6, 4.5, stone, 16)
    cyl(0, 0, 10.5, 1.9, 0.6, stone, 16)
    cyl(0, 0, 11.1, 0.07, 3.0, mt["metal"], 6)
    box(0.7, 0, 13.3, 1.4, 0.05, 0.9, material("flag_red", base=(190, 30, 30)))


def _ui_socialist(mt):
    red = material("soc_red", base=(185, 35, 30), rough=0.45)
    gold = material("soc_gold", base=(240, 190, 70), rough=0.25, metal=1.0)
    factory(0, 1.5, 0.0, mt, np.random.default_rng(9), 0.75, 2)
    _gear(-1.0, -4.2, 0, 2.3, 0.9, 10, gold)
    cyl(-1.0, -4.2, 0.9, 0.8, 0.2, red, 24)


def _ui_technocrat(mt):
    core = material("atom_core", base=(90, 200, 255), rough=0.1, emit=1.5)
    ring = material("atom_ring", base=(200, 220, 240), rough=0.2, metal=0.9)
    sphere(0, 0, 3.4, 1.1, core, 3)
    for k in range(3):
        bpy.ops.mesh.primitive_torus_add(major_radius=3.0, minor_radius=0.12, location=(0, 0, 3.4),
            rotation=(math.radians(70), 0, math.radians(k * 60)))
        bpy.context.active_object.data.materials.append(ring)
        a = k * math.tau / 3
        sphere(3.0 * math.cos(a) * 0.5, 3.0 * math.sin(a) * 0.5, 3.4 + 2.6 * (0.5 - k * 0.5), 0.35, core, 2)


def _ui_stats(mt):
    cols = [(56, 130, 246), (34, 197, 94), (251, 191, 36), (239, 68, 68)]
    for i, h in enumerate([1.6, 2.8, 2.2, 4.0]):
        box(-2.4 + i * 1.6, 0, 0, 1.1, 1.1, h, material("bar%d" % i, base=cols[i], rough=0.4))
    box(0, 0, 0, 7.2, 2.0, 0.15, mt["metal"])


def _ui_log(mt):
    gold = material("bell", base=(245, 190, 60), rough=0.2, metal=1.0)
    cyl(0, 0, 0.5, 2.2, 3.2, gold, 32, 0.9)
    sphere(0, 0, 3.6, 1.0, gold, 3, 0.8)
    cyl(0, 0, 0.0, 2.35, 0.5, gold, 32)
    sphere(0, 0, 0.0, 0.55, gold, 2)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.45, minor_radius=0.12, location=(0, 0, 4.5), rotation=(math.radians(90), 0, math.radians(45)))
    bpy.context.active_object.data.materials.append(gold)


def _ui_settings(mt):
    steel = material("gear_steel", base=(170, 178, 190), rough=0.3, metal=0.9)
    _gear(0, 0, 0, 2.4, 0.8, 10, steel)
    cyl(0, 0, 0.8, 0.9, 0.1, material("gear_hole", base=(30, 34, 40)), 24)
    _gear(3.2, 2.4, 0, 1.3, 0.7, 8, material("gear_brass", base=(210, 160, 70), rough=0.3, metal=1.0))


def _ui_trophy(mt):
    gold = material("trophy", base=(250, 196, 60), rough=0.15, metal=1.0)
    dark = material("trophy_base", base=(50, 40, 34), rough=0.6)
    box(0, 0, 0, 3.2, 3.2, 1.0, dark)
    cyl(0, 0, 1.0, 0.35, 1.6, gold, 12)
    cyl(0, 0, 2.6, 0.8, 2.6, gold, 28, 2.1)
    for sx in (-1, 1):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.8, minor_radius=0.16, location=(sx * 2.1, 0, 4.0), rotation=(math.radians(90), 0, math.radians(45)))
        bpy.context.active_object.data.materials.append(gold)


def _ui_scroll(mt):
    paper = material("parch", base=(232, 212, 168), rough=0.8)
    wood = material("roll", base=(120, 74, 40), rough=0.5)
    box(0, 0, 0.3, 5.0, 6.5, 0.08, paper)
    for sy in (-3.3, 3.3):
        cyl(0, sy, 0.0, 0.45, 0.0001, paper)
        bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.55, depth=5.6, location=(0, sy, 0.55), rotation=(0, math.radians(90), 0))
        bpy.context.active_object.data.materials.append(paper)
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.22, depth=6.6, location=(0, sy, 0.55), rotation=(0, math.radians(90), 0))
        bpy.context.active_object.data.materials.append(wood)
    sphere(1.2, -1.4, 0.45, 0.55, material("seal", base=(170, 30, 30), rough=0.4), 2, 0.4)
    for k in range(5):
        box(-0.5, 2.2 - k * 0.8, 0.39, 3.0 - (k % 2) * 0.8, 0.12, 0.01, material("ink", base=(60, 45, 35)))


UI_ICONS = {
    "u_democracy": (_ui_democracy, 14.0, 4.6), "u_authoritarian": (_ui_authoritarian, 14.5, 5.2),
    "u_socialist": (_ui_socialist, 17.0, 4.6), "u_technocrat": (_ui_technocrat, 9.5, 2.6),
    "u_stats": (_ui_stats, 8.5, 1.2), "u_log": (_ui_log, 7.0, 1.6), "u_settings": (_ui_settings, 8.5, 0.6),
    "u_trophy": (_ui_trophy, 7.5, 2.0), "u_scroll": (_ui_scroll, 9.5, 0.2),
}


def do_ui():
    only = os.environ.get("UI_ONLY", "")
    for name, (fn, width, look) in UI_ICONS.items():
        if only and not name.startswith(only):
            continue
        sc, cam = reset_scene()
        sc.objects["Ground"].hide_render = True
        _mats.clear()
        mt = unit_mats(M())
        fn(mt)
        render_sprite(sc, cam, name, width, 128, 128, look_up=look, folder=ICONS)


# --- Hava kuvvetleri: uçaklar (üstten sprite + izometrik ikon) ve hava üssü ------------------
def _fus(x0, x1, r, mat, nose_r=None, tail_r=None, z=0.0, seg=18):
    """X ekseni boyunca gövde: x0 kuyruk, x1 burun."""
    L = x1 - x0
    o = cyl(0, 0, 0, r if tail_r is None else tail_r, L, mat, seg, r if nose_r is None else nose_r)
    o.rotation_euler = (0, math.pi / 2, 0)
    o.location = ((x0 + x1) / 2, 0, z)
    return o


def _xcyl(x0, x1, y, z, r, mat, r2=None, seg=14):
    o = cyl(0, 0, 0, r, x1 - x0, mat, seg, r2)
    o.rotation_euler = (0, math.pi / 2, 0)
    o.location = ((x0 + x1) / 2, y, z)
    return o


def _wing(xr, span, c_root, c_tip, sweep, z, mat, thick=0.18, dihedral=0.0, y0=0.0):
    """Simetrik kanat: xr kök hücum kenarı, sweep uçtaki geri kayma."""
    h = span / 2
    dz = h * math.tan(dihedral)
    v = [(xr, y0, z), (xr - sweep, h, z + dz), (xr - sweep - c_tip, h, z + dz), (xr - c_root, y0, z),
         (xr - sweep - c_tip, -h, z + dz), (xr - sweep, -h, z + dz), (xr, -y0, z), (xr - c_root, -y0, z)]
    o = obj_from(v, [(0, 1, 2, 3), (6, 7, 4, 5), (0, 3, 7, 6)], mat, "wing")
    o.modifiers.new("t", "SOLIDIFY").thickness = thick
    return o


def _fin(x, h, c_root, c_tip, sweep, z, mat, y=0.0, cant=0.0, thick=0.14):
    s = math.sin(cant)
    c = math.cos(cant)
    v = [(x, y, z), (x - sweep, y + h * s, z + h * c), (x - sweep - c_tip, y + h * s, z + h * c), (x - c_root, y, z)]
    o = obj_from(v, [(0, 1, 2, 3)], mat, "fin")
    o.modifiers.new("t", "SOLIDIFY").thickness = thick
    return o


def _prop(x, y, z, r, mt):
    disc = cyl(0, 0, 0, r, 0.02, mt["prop_blur"], 24)
    disc.rotation_euler = (0, math.pi / 2, 0)
    disc.location = (x, y, z)
    sp = cyl(0, 0, 0, 0.22, 0.5, mt["dark"], 12, 0.02)
    sp.rotation_euler = (0, math.pi / 2, 0)
    sp.location = (x + 0.2, y, z)
    for a in (0.3, 0.3 + math.pi / 2):
        b = box(0, 0, -r, 0.08, 0.18, r * 2, mt["dark"])
        b.rotation_euler = (a, 0, 0)
        b.location = (x, y, z)


def air_mats(mt):
    mt["prop_blur"] = material("prop_blur", base=(40, 40, 40), rough=0.6)
    try:
        mt["prop_blur"].blend_method = "BLEND"
    except Exception:
        pass
    bsdf = mt["prop_blur"].node_tree.nodes.get("Principled BSDF")
    if bsdf and "Alpha" in bsdf.inputs:
        bsdf.inputs["Alpha"].default_value = 0.22
    mt["dark"] = material("darkmetal", base=(38, 40, 44), rough=0.4, metal=0.6)
    mt["glass"] = material("airglass", base=(60, 90, 130), rough=0.05, metal=0.6)
    mt["fabric"] = material("fabric", base=(132, 122, 82), rough=0.8)
    mt["fabric2"] = material("fabric2", base=(186, 172, 128), rough=0.8)
    mt["green"] = material("airgreen", base=(70, 86, 58), rough=0.55, metal=0.2)
    mt["yellow"] = material("airyellow", base=(214, 170, 40), rough=0.5)
    mt["navy"] = material("airnavy", base=(88, 104, 124), rough=0.5, metal=0.25)
    mt["alu"] = material("alu", base=(196, 200, 206), rough=0.25, metal=0.85)
    mt["jetgrey"] = material("jetgrey", base=(150, 160, 170), rough=0.4, metal=0.35)
    mt["white"] = material("airwhite", base=(226, 230, 234), rough=0.35, metal=0.2)
    mt["stealth"] = material("stealthgrey", base=(70, 74, 82), rough=0.55, metal=0.1)
    mt["olive_h"] = material("heliolive", base=(84, 92, 62), rough=0.6, metal=0.15)
    mt["red"] = material("airred", base=(180, 40, 36), rough=0.5)
    return mt


def ac_fighter(mt):   # çift kanatlı
    _fus(-3.2, 3.2, 0.55, mt["fabric"], 0.5, 0.12)
    _wing(2.4, 8.6, 1.3, 1.1, 0.1, 0.15, mt["fabric2"], 0.12)
    _wing(2.6, 8.8, 1.3, 1.1, 0.1, 1.55, mt["fabric2"], 0.12)
    for y in (-2.6, 2.6):
        for x in (1.4, 2.3):
            box(x, y, 0.2, 0.08, 0.08, 1.4, mt["dark"])
    _wing(-2.4, 3.2, 0.9, 0.7, 0.2, 0.25, mt["fabric2"], 0.1)
    _fin(-2.3, 1.2, 1.0, 0.6, 0.4, 0.3, mt["fabric"])
    _prop(3.35, 0, 0.0, 1.25, mt)
    sphere(1.0, 0, 0.5, 0.35, mt["dark"], 2, 0.6)
    for y in (-0.9, 0.9):
        cyl(1.6, y, -1.1, 0.28, 0.12, mt["dark"])


def ac_cas(mt):       # pike bombardıman
    _fus(-4.4, 4.0, 0.62, mt["green"], 0.55, 0.15)
    _xcyl(4.0, 4.6, 0, 0, 0.55, mt["yellow"], 0.3)
    _wing(2.0, 12.6, 2.2, 1.1, 0.6, -0.25, mt["green"], 0.2, math.radians(6))
    _wing(-3.4, 4.2, 1.1, 0.7, 0.4, 0.15, mt["green"], 0.12)
    _fin(-3.3, 1.5, 1.3, 0.7, 0.6, 0.3, mt["green"])
    _fus(-0.6, 1.6, 0.42, mt["glass"], 0.35, 0.3, z=0.55)
    for y in (-1.6, 1.6):
        box(1.6, y, -1.4, 0.6, 0.25, 1.3, mt["green"])
    cyl(0.8, 0, -0.95, 0.2, 0.05, mt["dark"])
    _xcyl(-0.5, 1.8, 0, -0.85, 0.22, mt["dark"], 0.1)
    _prop(4.7, 0, 0.0, 1.5, mt)


def ac_torpedo(mt):
    _fus(-5.0, 4.4, 0.66, mt["navy"], 0.6, 0.18)
    _wing(2.2, 14.0, 2.3, 1.2, 0.5, -0.2, mt["navy"], 0.2, math.radians(4))
    _wing(-3.8, 4.6, 1.2, 0.7, 0.4, 0.15, mt["navy"], 0.12)
    _fin(-3.7, 1.6, 1.4, 0.7, 0.6, 0.3, mt["navy"])
    _fus(-1.6, 1.8, 0.45, mt["glass"], 0.38, 0.38, z=0.6)
    _xcyl(-1.6, 2.8, 0, -0.95, 0.28, mt["dark"], 0.12)
    _prop(4.55, 0, 0.0, 1.55, mt)


def ac_bomber(mt):    # dört motorlu
    _fus(-9.0, 9.0, 1.15, mt["alu"], 0.9, 0.3)
    sphere(9.0, 0, 0.1, 0.92, mt["glass"], 2, 0.9)
    _wing(3.5, 31.0, 4.2, 1.8, 1.2, -0.2, mt["alu"], 0.3, math.radians(3))
    _wing(-6.8, 11.0, 2.4, 1.3, 0.8, 0.3, mt["alu"], 0.18)
    _fin(-6.4, 4.2, 3.2, 1.6, 1.8, 0.5, mt["alu"])
    for y in (-8.5, -4.4, 4.4, 8.5):
        _xcyl(0.0, 4.6, y, -0.1, 0.55, mt["alu"], 0.45)
        _prop(4.75, y, -0.1, 1.6, mt)
    for x in (2.0, -2.0):
        sphere(x, 0, 1.15, 0.45, mt["glass"], 2, 0.6)


def ac_jet_fighter(mt):
    _fus(-6.5, 5.0, 0.75, mt["jetgrey"], 0.5, 0.65)
    _xcyl(5.0, 7.6, 0, 0, 0.5, mt["jetgrey"], 0.04)
    _wing(2.2, 10.0, 5.0, 1.2, 3.6, -0.1, mt["jetgrey"], 0.18, math.radians(-2))
    _wing(-4.2, 5.2, 2.2, 0.8, 1.6, 0.0, mt["jetgrey"], 0.12)
    _fin(-3.4, 2.8, 3.0, 1.0, 2.2, 0.5, mt["jetgrey"])
    _fus(1.6, 4.0, 0.42, mt["glass"], 0.15, 0.4, z=0.6)
    for y in (-0.95, 0.95):
        box(2.4, y, -0.45, 2.0, 0.45, 0.7, mt["dark"])
    _xcyl(-7.0, -6.4, 0, 0, 0.6, mt["dark"], 0.65)


def ac_jet_bomber(mt):
    _fus(-17.0, 15.0, 1.6, mt["white"], 1.2, 0.6)
    _xcyl(15.0, 18.0, 0, 0, 1.2, mt["white"], 0.15)
    _wing(6.0, 46.0, 9.0, 2.6, 12.0, 0.4, mt["white"], 0.4, math.radians(-3))
    _wing(-11.5, 15.0, 4.0, 1.6, 4.0, 0.6, mt["white"], 0.24)
    _fin(-10.5, 7.0, 6.0, 2.2, 5.0, 1.2, mt["white"])
    for y in (-14.0, -7.5, 7.5, 14.0):
        x = 0.5 - abs(y) * 0.27
        _xcyl(x - 3.0, x + 1.4, y, -1.4, 0.75, mt["jetgrey"], 0.7)
        box(x, y, -0.9, 1.2, 0.2, 1.1, mt["white"])
    _fus(10.5, 13.5, 0.7, mt["glass"], 0.4, 0.6, z=1.0)


def ac_helicopter(mt):
    _fus(-1.6, 3.4, 1.0, mt["olive_h"], 0.55, 0.8)
    _xcyl(-8.4, -1.6, 0, 0.35, 0.28, mt["olive_h"], 0.4)
    _fus(1.0, 3.9, 0.62, mt["glass"], 0.3, 0.6, z=0.55)
    _wing(0.8, 4.4, 1.2, 0.9, 0.2, -0.1, mt["olive_h"], 0.12)
    for y in (-2.0, 2.0):
        _xcyl(-0.8, 1.2, y, -0.45, 0.25, mt["dark"], 0.2)
    _fin(-7.6, 1.6, 1.0, 0.6, 0.5, 0.4, mt["olive_h"])
    cyl(0.4, 0, 0.9, 0.3, 0.7, mt["dark"])
    for a in range(4):
        b = box(0, 0, 0, 12.4, 0.36, 0.06, mt["dark"])
        b.rotation_euler = (0, 0, math.radians(20 + 45 * a))
        b.location = (0.4, 0, 1.6)
    r = cyl(0, 0, 0, 1.2, 0.02, mt["prop_blur"], 20)
    r.rotation_euler = (math.pi / 2, 0, 0)
    r.location = (-8.0, 0.45, 0.7)


def ac_stealth(mt):
    # Köşeli gövde: elmas kesitli düz gövde
    v = [(7.5, 0, 0.1), (3.0, 1.1, 0.55), (-6.0, 1.6, 0.45), (-7.0, 0, 0.3), (-6.0, -1.6, 0.45), (3.0, -1.1, 0.55),
         (3.0, 1.4, -0.1), (-6.0, 2.0, -0.1), (-6.0, -2.0, -0.1), (3.0, -1.4, -0.1)]
    f = [(0, 1, 5), (1, 2, 3, 4, 5), (0, 6, 1), (0, 5, 9), (1, 6, 7, 2), (5, 4, 8, 9), (2, 7, 3), (4, 3, 8), (6, 9, 8, 7), (0, 9, 6)]
    obj_from(v, f, mt["stealth"], "body")
    _wing(1.0, 13.0, 6.5, 1.4, 4.2, 0.1, mt["stealth"], 0.14)
    _wing(-4.8, 8.0, 2.6, 1.0, 1.4, 0.15, mt["stealth"], 0.1)
    for y in (-1.5, 1.5):
        _fin(-3.6, 2.6, 2.6, 1.2, 1.6, 0.4, mt["stealth"], y, math.radians(25) * (1 if y > 0 else -1))
    _fus(1.8, 4.4, 0.45, mt["yellow"], 0.12, 0.45, z=0.55)


def ac_uav(mt):
    _fus(-3.8, 3.4, 0.45, mt["white"], 0.4, 0.18)
    sphere(3.4, 0, 0.05, 0.42, mt["white"], 2, 1.0)
    sphere(2.2, 0, -0.45, 0.3, mt["dark"], 2, 1.0)
    _wing(0.9, 17.0, 1.1, 0.6, 0.15, 0.25, mt["white"], 0.1)
    for y in (-1.0, 1.0):
        _fin(-2.6, 1.6, 0.9, 0.5, 0.5, 0.2, mt["white"], y, math.radians(45) * (1 if y > 0 else -1), 0.08)
    for y in (-3.2, 3.2):
        _xcyl(-0.4, 1.2, y, -0.1, 0.16, mt["dark"], 0.08)
    d = cyl(0, 0, 0, 0.9, 0.02, mt["prop_blur"], 20)
    d.rotation_euler = (0, math.pi / 2, 0)
    d.location = (-3.95, 0, 0)


AIRCRAFT = {
    # ad: (model, üstten kadraj m, ikon kadrajı m)
    "fighter": (ac_fighter, 12.0, 11.0), "cas": (ac_cas, 15.0, 14.0), "torpedo": (ac_torpedo, 16.5, 15.0),
    "bomber": (ac_bomber, 33.0, 31.0), "jet_fighter": (ac_jet_fighter, 16.0, 15.0), "jet_bomber": (ac_jet_bomber, 50.0, 47.0),
    "helicopter": (ac_helicopter, 18.0, 15.5), "stealth": (ac_stealth, 16.0, 15.0), "uav": (ac_uav, 18.5, 17.0),
}


def render_top(sc, cam, name, width_m, res):
    cam.rotation_euler = (0, 0, 0)
    cam.location = (0, 0, 300)
    cam.data.ortho_scale = width_m
    sc.render.resolution_x = int(res * RESF)
    sc.render.resolution_y = int(res * RESF)
    sc.render.resolution_percentage = 100
    sc.render.filepath = os.path.join(OUT, name + ".png")
    bpy.ops.render.render(write_still=True)
    META[name] = {"origin": [res / 2.0, res / 2.0], "size": [res, res], "px_per_m": res / width_m}
    print("sprite", name)


def airbase_scene(mt):
    conc = material("runway", base=(92, 94, 98), detail="concrete_wall_007", tex_scale=0.3, rough=0.85)
    apron = material("apron", base=(120, 120, 118), rough=0.85)
    mark = material("rmark", base=(236, 236, 228), rough=0.6)
    grass = material("abgrass", base=(88, 112, 60), rough=0.95)
    hang = material("hangar", base=(120, 130, 120), rough=0.6, metal=0.4)
    box(0, 0, 0, 74, 48, 0.05, grass)
    box(0, -6, 0.05, 70, 8.5, 0.06, conc)
    for i in range(12):
        box(-30 + i * 5.4, -6, 0.11, 2.6, 0.4, 0.01, mark)
    for x in (-33, 33):
        for k in range(4):
            box(x, -8.8 + k * 1.9, 0.11, 2.2, 0.8, 0.01, mark)
    box(4, 4.5, 0.05, 40, 3.0, 0.05, apron)
    box(6, 12, 0.05, 44, 12, 0.05, apron)
    for i, x in enumerate((-8, 4, 16)):
        h = cyl(0, 0, 0, 4.6, 10.0, hang, 24)
        h.rotation_euler = (math.pi / 2, 0, 0)
        h.location = (x, 15.5, 0.0)
        box(x, 10.4, 0.05, 8.8, 0.4, 4.2, mt["dark"])
    box(-22, 12, 0.05, 6, 6, 3.5, material("abbldg", base=(196, 186, 160), windows=((40, 50, 60), 1.4, 1.2, 0.35)))
    cyl(-22, 5.5, 0.0, 1.2, 9.0, material("tower", base=(214, 210, 196)), 12)
    cyl(-22, 5.5, 9.0, 1.9, 2.2, mt["glass"], 12)
    cyl(-22, 5.5, 11.2, 2.1, 0.3, mt["dark"], 12)
    cyl(25, 15, 0.0, 2.0, 4.0, material("tank", base=(210, 206, 196), metal=0.3), 16)
    # Park etmiş jetler
    for x in (-2, 8, 18):
        for o in list(bpy.context.scene.objects):
            o.select_set(False)
        before = set(bpy.context.scene.objects)
        ac_jet_fighter(mt)
        new = [o for o in bpy.context.scene.objects if o not in before]
        for o in new:
            o.scale = (0.85, 0.85, 0.85)
            o.location = (o.location.x * 0.85 + x, o.location.y * 0.85 + 6.5, o.location.z * 0.85 + 1.0)
            o.rotation_euler.z += math.pi / 2 if False else 0.0
    for x, y in ((-30, 14), (-34, 10), (30, 18), (32, -16), (-28, -16), (0, -17)):
        tree(x, y, 1.2)


def do_air():
    only = os.environ.get("AIR_ONLY", "")
    for name, (fn, top_w, icon_w) in AIRCRAFT.items():
        if only and name != only:
            continue
        sc, cam = reset_scene(sun_tilt=35)
        sc.objects["Ground"].hide_render = True
        _mats.clear()
        mt = air_mats(unit_mats(M()))
        fn(mt)
        render_top(sc, cam, "air_" + name, top_w, 128)
        for o in list(sc.objects):
            if o.type == "MESH" and o.name != "Ground":
                o.rotation_euler.z += math.radians(70)
                o.location.rotate(mathutils.Euler((0, 0, math.radians(70))))
        render_sprite(sc, cam, "a_" + name, icon_w, 128, 128, look_up=0.0, folder=ICONS)
        if name == "jet_fighter":
            render_sprite(sc, cam, "u_air", icon_w * 1.05, 128, 128, look_up=0.0, folder=ICONS)
    if not only or only == "airbase":
        sc, cam = reset_scene()
        _mats.clear()
        mt = air_mats(unit_mats(M()))
        airbase_scene(mt)
        render_sprite(sc, cam, "airbase", 92.0, 384, 256, look_up=2.0)
        render_sprite(sc, cam, "a_base", 80.0, 128, 128, look_up=2.0, folder=ICONS)


# --- İkmal, komutanlar, çöp/mezarlık/afet binaları ---------------------------------------------
def _truck(x, y, rot, mt, body, canvas=True):
    c, s_ = math.cos(rot), math.sin(rot)
    def p(dx, dy):
        return x + dx * c - dy * s_, y + dx * s_ + dy * c
    cx, cy = p(1.6, 0)
    box(cx, cy, 0.45, 1.3, 2.0, 1.5, body, rot)
    box(*p(1.95, 0), 1.3, 0.3, 1.7, 0.5, mt["glass"], rot)
    bx, by = p(-0.8, 0)
    box(bx, by, 0.55, 3.2, 2.1, 0.5, body, rot)
    if canvas:
        gable(bx, by, 1.05, 3.2, 2.1, 1.1, material("canvas", base=(110, 116, 80), rough=0.9), rot, 0.02)
    for dx in (-1.6, 0.0, 1.6):
        for dy in (-0.95, 0.95):
            wx, wy = p(dx, dy)
            o = cyl(wx, wy, 0.45, 0.45, 0.35, mt["dark"], 12)
            o.rotation_euler = (math.pi / 2, 0, rot)
            o.location = (wx, wy, 0.45)


def _depot_icon(mt):
    wall = material("dep_wall", base=(150, 140, 118), detail="concrete_wall_007", tex_scale=0.4)
    box(-1.5, 2.0, 0, 11.0, 6.0, 4.2, wall)
    gable(-1.5, 2.0, 4.2, 11.0, 6.0, 1.6, mt["metal"])
    for k in range(3):
        box(-5.0 + k * 3.5, -1.02, 0, 2.4, 0.1, 3.2, mt["dark"])
    crate = material("crate", base=(150, 110, 60), rough=0.8)
    for i in range(3):
        for j in range(2):
            for h in range(2 - (i + j) % 2):
                box(4.6 + i * 1.2, -2.2 + j * 1.2, h * 1.1, 1.05, 1.05, 1.05, crate)
    drum = material("drum", base=(60, 90, 50), rough=0.5, metal=0.4)
    for i in range(4):
        cyl(-6.8 + (i % 2) * 0.9, -2.6 - (i // 2) * 0.9, 0, 0.4, 1.2, drum, 12)
    _truck(-2.0, -4.2, 0.0, mt, mt["olive"])
    _truck(2.6, -5.8, 0.0, mt, mt["olive"])
    box(0, 0, 0, 18, 13, 0.04, material("yard", base=(118, 112, 96), rough=0.95))


def _division_icon(mt):
    p = mt["olive"]
    tank_m(1.8, 1.0, mt, p, 0.0)
    artillery_m(-2.6, 1.6, mt, p, 0.0)
    for i, (x, y) in enumerate(((-1.6, -2.0), (-0.6, -2.6), (0.4, -2.0), (1.4, -2.6), (2.4, -2.0))):
        soldier(x, y, mt, mt["uniform"], mt["helmet"])
    cyl(-3.8, -1.4, 0, 0.05, 4.2, mt["metal"], 6)
    box(-3.2, -1.4, 3.5, 1.2, 0.04, 0.75, material("div_flag", base=(190, 40, 40)))


ERA_UNI = [((52, 62, 88), (200, 40, 40)), ((92, 96, 72), (170, 40, 40)), ((80, 92, 60), (190, 150, 50)), ((62, 74, 66), (40, 90, 160))]
SKINS = [(236, 196, 164), (198, 150, 108), (128, 88, 60)]
HAIR = [(90, 70, 50), (40, 32, 26), (24, 20, 18)]


def _general_bust(mt, era, skin):
    uni = material("gen_uni%d" % era, base=ERA_UNI[era][0], rough=0.7)
    tab = material("gen_tab%d" % era, base=ERA_UNI[era][1], rough=0.5)
    gold = material("gen_gold", base=(240, 190, 70), rough=0.25, metal=1.0)
    sk = material("gen_skin%d" % skin, base=SKINS[skin], rough=0.55)
    hair = material("gen_hair%d" % skin, base=HAIR[skin], rough=0.8)
    dark = material("gen_dark", base=(20, 20, 22), rough=0.3)
    cyl(0, 0, 0, 1.25, 1.5, uni, 32, 1.05)                       # gövde
    sphere(-1.05, 0, 1.38, 0.5, uni, 3, 0.55)                      # omuzlar
    sphere(1.05, 0, 1.38, 0.5, uni, 3, 0.55)
    for sx in (-1, 1):
        box(sx * 1.05, 0, 1.55, 0.75, 0.55, 0.1, gold)            # apolet
        for k in range(era % 2 + 1):
            sphere(sx * (0.85 + k * 0.22), -0.2, 1.67, 0.07, material("star", base=(250, 250, 240), metal=0.8), 1)
    box(-0.35, -0.86, 1.25, 0.32, 0.1, 0.22, tab)                 # yaka
    box(0.35, -0.86, 1.25, 0.32, 0.1, 0.22, tab)
    cols = [(200, 40, 40), (40, 90, 200), (230, 190, 60), (40, 150, 80), (240, 240, 240)]
    for i in range(3 + era):
        box(-0.75 + (i % 3) * 0.24, -1.12, 0.95 - (i // 3) * 0.16, 0.2, 0.06, 0.12, material("rib%d" % i, base=cols[i % 5], rough=0.5))
    for k in range(3):
        sphere(0, -1.14, 0.25 + k * 0.35, 0.06, gold, 1)
    cyl(0, 0, 1.45, 0.3, 0.5, sk, 16)                               # boyun
    sphere(0, 0, 2.3, 0.56, sk, 3, 1.18)                            # baş
    sphere(-0.55, 0, 2.3, 0.13, sk, 2)
    sphere(0.55, 0, 2.3, 0.13, sk, 2)
    for sx in (-1, 1):
        sphere(sx * 0.2, -0.5, 2.38, 0.06, dark, 1)
        box(sx * 0.2, -0.52, 2.5, 0.2, 0.04, 0.04, hair)
    sphere(0, -0.58, 2.22, 0.09, sk, 1, 1.3)
    if era == 0 or skin == 1:
        box(0, -0.54, 2.08, 0.36, 0.08, 0.07, hair)                 # bıyık
    box(0, -0.5, 1.98, 0.18, 0.04, 0.03, material("lip", base=(150, 80, 70)))
    for sx in (-1, 1):
        box(sx * 0.5, 0.05, 2.5, 0.12, 0.5, 0.3, hair)
    if era == 3:                                                    # bere
        sphere(0.12, 0.05, 2.86, 0.6, uni, 3, 0.35)
        box(-0.25, -0.5, 2.86, 0.18, 0.06, 0.22, gold)
    else:
        top_r = [0.58, 0.72, 0.7][era]
        cyl(0, 0, 2.72, 0.6, 0.28, uni, 28, top_r)                  # şapka gövdesi
        cyl(0, 0, 3.0, top_r, 0.12 if era else 0.08, uni, 28)
        cyl(0, 0, 2.72, 0.61, 0.1, tab if era else dark, 28)        # şerit
        v = cyl(0, -0.45, 2.66, 0.34, 0.05, dark, 20)               # siperlik
        v.scale = (1.0, 0.6, 1.0)
        box(0, -0.62, 2.88, 0.22, 0.04, 0.2, gold)                  # arma


def render_front(sc, cam, name, width, res, center_z):
    cam.rotation_euler = (math.radians(84), 0, 0)
    cam.location = (0, -60, center_z + 60 * math.tan(math.radians(6)))
    cam.data.ortho_scale = width
    sc.render.resolution_x = int(res * RESF)
    sc.render.resolution_y = int(res * RESF)
    sc.render.resolution_percentage = 100
    sc.render.filepath = os.path.join(ICONS, name + ".png")
    bpy.ops.render.render(write_still=True)
    print("sprite", name)


def _landfill(mt):
    dirt = material("lf_dirt", base=(110, 92, 70), detail="dry_ground_01", tex_scale=0.4, rough=0.95)
    box(0, 0, 0, 15.4, 15.4, 0.08, dirt)
    rng = _plan_rng(77)
    trash_cols = [(70, 70, 75), (150, 140, 120), (60, 90, 140), (170, 60, 50), (200, 200, 190), (90, 110, 60)]
    for k, (x, y, r) in enumerate(((-3.2, 2.5, 3.8), (2.6, -1.6, 3.2), (3.8, 4.2, 2.2))):
        sphere(x, y, 0, r, material("lf_heap%d" % k, base=(96, 88, 78), rough=0.95), 3, 0.42)
        for i in range(26):
            a = rng.uniform(0, math.tau)
            rr = rng.uniform(0, r * 0.85)
            h = math.sqrt(max(0.0, 1 - (rr / r) ** 2)) * r * 0.42
            box(x + math.cos(a) * rr, y + math.sin(a) * rr, h - 0.1, rng.uniform(0.25, 0.6), rng.uniform(0.25, 0.6), 0.25,
                material("trash%d" % (i % 6), base=trash_cols[i % 6], rough=0.7), rng.uniform(0, 3))
    yel = material("dozer", base=(230, 170, 30), rough=0.5)
    box(-1.0, -4.8, 0.3, 2.4, 1.6, 1.0, yel)
    box(-0.6, -4.8, 1.3, 1.0, 1.2, 0.9, mt["glass"])
    box(0.5, -4.8, 0.0, 0.2, 2.2, 0.8, mt["metal"])
    box(-5.6, -5.4, 0, 3.0, 2.2, 2.2, material("lf_cabin", base=(220, 214, 196), windows=((40, 50, 60), 1.0, 1.0, 0.4)))
    for i in range(16):
        t = i / 16.0
        for x, y in ((-7.6 + 15.2 * t, -7.6), (-7.6 + 15.2 * t, 7.6), (-7.6, -7.6 + 15.2 * t), (7.6, -7.6 + 15.2 * t)):
            cyl(x, y, 0, 0.06, 1.4, mt["metal"], 6)
    _truck(-4.5, 0.0, math.pi / 2, mt, material("gtruck", base=(60, 140, 70)), canvas=False)


def _incinerator(mt):
    box(-1.5, 1.0, 0, 9.5, 8.0, 5.5, mt["factory"])
    box(-1.5, 1.0, 5.5, 9.7, 8.2, 0.3, mt["dark"])
    box(5.0, -3.0, 0, 4.0, 4.0, 3.0, mt["concrete_flat"])
    band = material("stack_red", base=(200, 50, 40), rough=0.5)
    cyl(4.8, 4.4, 0, 1.2, 18.0, mt["concrete_flat"], 20, 0.85)
    for k in range(3):
        cyl(4.8, 4.4, 12.0 + k * 2.2, 0.98 - k * 0.04, 0.9, band, 20)
    cyl(-6.0, -4.5, 0, 1.6, 5.0, material("silo", base=(170, 174, 178), rough=0.4, metal=0.5), 20)
    o = box(-3.2, -4.0, 2.0, 6.0, 0.7, 0.4, mt["metal"])
    o.rotation_euler = (0, -0.35, 0.3)
    for k in range(4):
        box(-6.0 + k * 1.3, -6.6, 0, 1.1, 1.6, 1.1, material("bin%d" % k, base=(60, 80 + k * 20, 70), rough=0.6, metal=0.3))


def _recycling(mt):
    hall = material("rc_hall", base=(214, 218, 210), windows=((70, 110, 140), 2.0, 1.4, 0.4), roof=(70, 140, 90))
    box(-1.0, 1.5, 0, 11.0, 7.5, 4.8, hall)
    box(-1.0, 1.5, 4.8, 11.2, 7.7, 0.25, material("rc_roof", base=(70, 150, 95), rough=0.5))
    solar = mt["solar"]
    for i in range(4):
        box(-5.0 + i * 2.7, 1.5, 5.1, 2.3, 6.0, 0.1, solar)
    cols = [(40, 100, 200), (40, 160, 70), (240, 200, 40), (200, 70, 50)]
    for i, col in enumerate(cols):
        box(-5.8 + i * 2.6, -4.6, 0, 2.2, 2.4, 1.5, material("rc_c%d" % i, base=col, rough=0.5, metal=0.2))
    box(5.6, -3.8, 0, 3.6, 3.6, 0.6, material("bales", base=(170, 150, 110)))
    for k in range(3):
        box(5.6, -3.8, 0.6 + k * 0.7, 3.0, 3.0, 0.6, material("bale%d" % k, base=(120 + k * 30, 140, 160 - k * 30)))
    sphere(6.2, 4.8, 0, 1.4, material("rc_logo", base=(40, 170, 80), rough=0.4), 2, 0.25)


def _cemetery(mt):
    box(0, 0, 0, 15.4, 15.4, 0.08, mt["grass"])
    path = material("cm_path", base=(196, 186, 160), rough=0.9)
    box(0, 0, 0.06, 1.6, 15.4, 0.04, path)
    box(0, 0, 0.06, 15.4, 1.4, 0.04, path)
    stone = material("headstone", base=(170, 170, 168), rough=0.6)
    stone2 = material("headstone2", base=(120, 118, 116), rough=0.6)
    rng = _plan_rng(5)
    for qx in (-1, 1):
        for qy in (-1, 1):
            for i in range(4):
                for j in range(3):
                    x = qx * (1.8 + i * 1.4)
                    y = qy * (1.6 + j * 1.9)
                    box(x, y, 0.06, 0.7, 0.18, rng.uniform(0.55, 0.9), stone if (i + j) % 3 else stone2)
                    box(x, y + qy * 0.0 - 0.6, 0.06, 0.6, 1.0, 0.08, material("grave", base=(80, 100, 60)))
    cyp = mt["leaf"]
    for x, y in ((-7.0, -7.0), (-7.0, 7.0), (7.0, -7.0), (7.0, 7.0), (-7.0, 0.0), (7.0, 0.0), (0.0, 7.0)):
        cyl(x, y, 0, 0.12, 1.0, mt["bark"], 6)
        cyl(x, y, 0.8, 0.6, 4.6, cyp, 10, 0.05)
    box(0, -6.4, 0, 3.0, 2.4, 2.6, mt["stone"])
    gable(0, -6.4, 2.6, 3.0, 2.4, 1.3, mt["grey_roof"])
    box(0, -6.4, 3.6, 0.15, 0.15, 1.6, mt["metal"])
    for i in range(20):
        t = i / 20.0
        for x, y in ((-7.6 + 15.2 * t, -7.6), (-7.6 + 15.2 * t, 7.6), (-7.6, -7.6 + 15.2 * t), (7.6, -7.6 + 15.2 * t)):
            box(x, y, 0, 0.35, 0.35, 0.9, mt["stone"])


def _crematorium(mt):
    box(0, 0.5, 0, 5.6, 4.6, 3.4, mt["stone"])
    gable(0, 0.5, 3.4, 5.6, 4.6, 1.6, mt["grey_roof"])
    cyl(2.0, 1.6, 0, 0.6, 7.5, mt["brick_house"], 12, 0.45)
    box(-1.0, -2.3, 0, 2.4, 1.4, 2.6, mt["stone"])
    for x in (-1.9, -0.1):
        cyl(x, -3.0, 0, 0.16, 2.6, mt["white"], 8)
    for x, y in ((-3.2, -3.0), (3.2, -3.0)):
        cyl(x, y, 0, 0.1, 0.8, mt["bark"], 6)
        cyl(x, y, 0.6, 0.45, 3.2, mt["leaf"], 10, 0.05)


def _disaster_center(mt):
    wall = material("dc_wall", base=(232, 226, 214), windows=((60, 80, 100), 1.6, 1.4, 0.45))
    orange = material("dc_orange", base=(235, 110, 30), rough=0.5)
    box(-2.2, 1.8, 0, 9.0, 7.0, 6.0, wall)
    box(-2.2, 1.8, 6.0, 9.2, 7.2, 0.3, mt["dark"])
    box(-2.2, -1.75, 4.2, 9.0, 0.08, 0.9, orange)
    pad = material("helipad", base=(70, 74, 78), rough=0.8)
    cyl(-2.2, 1.8, 6.3, 3.0, 0.08, pad, 32)
    white = mt["white"]
    box(-3.0, 1.8, 6.4, 0.35, 2.4, 0.02, white)
    box(-1.4, 1.8, 6.4, 0.35, 2.4, 0.02, white)
    box(-2.2, 1.8, 6.4, 1.6, 0.35, 0.02, white)
    for k in range(3):
        box(4.8, 4.0 - k * 3.0, 0, 2.6, 2.6, 3.2, material("dc_bay%d" % k, base=(200, 60, 40), rough=0.6))
    _truck(4.0, -5.2, 0.0, mt, orange, canvas=False)
    for x in (5.5,):
        for k in range(6):
            box(x - 5.0, -5.6, k * 1.6, 0.25, 0.25, 1.6, mt["metal"])
        cyl(x - 5.0, -5.6, 9.6, 0.5, 0.8, material("siren", base=(210, 30, 30), emit=0.6), 12)


NEW_PLAN = {"landfill": (_landfill, 2, 1.0), "incinerator": (_incinerator, 2, 1.6), "recycling": (_recycling, 2, 1.1),
            "cemetery": (_cemetery, 2, 1.0), "crematorium": (_crematorium, 1, 1.5), "disaster_center": (_disaster_center, 2, 1.3)}


def do_new():
    only = os.environ.get("NEW_ONLY", "")
    os.makedirs(PLAN, exist_ok=True)
    for name, (fn, size, hr) in NEW_PLAN.items():
        if not only or name in only.split(","):
            _plan_render(name, fn, size, hr)
    if not only or "depot" in only:
        sc, cam = reset_scene()
        _mats.clear()
        mt = unit_mats(M())
        _depot_icon(mt)
        render_sprite(sc, cam, "b_depot", 19.0, 128, 128, look_up=2.4, folder=ICONS)
    if not only or "division" in only:
        sc, cam = reset_scene()
        sc.objects["Ground"].hide_render = True
        _mats.clear()
        mt = unit_mats(M())
        _division_icon(mt)
        render_sprite(sc, cam, "u_division", 10.5, 128, 128, look_up=1.0, folder=ICONS)
    if not only or "general" in only:
        for era in range(4):
            for skin in range(3):
                sc, cam = reset_scene()
                sc.objects["Ground"].hide_render = True
                sun = sc.objects["Sun"]
                sun.rotation_euler = (math.radians(55), 0, math.radians(-25))
                fill = bpy.data.lights.new("Fill", "SUN")
                fill.energy = 1.4
                fo = bpy.data.objects.new("Fill", fill)
                fo.rotation_euler = (math.radians(70), 0, math.radians(40))
                sc.collection.objects.link(fo)
                _mats.clear()
                mt = unit_mats(M())
                _general_bust(mt, era, skin)
                render_front(sc, cam, "g_%d_%d" % (era, skin), 3.3, 128, 2.1)


if __name__ == "__main__":
    if WHAT in ("plan",):
        do_plan()
    if WHAT in ("misc", "all", "extra"):
        do_misc()
    if WHAT in ("cities", "all"):
        do_cities()
    if WHAT in ("units", "all"):
        do_units()
    if WHAT in ("icons", "all"):
        do_icons()
    if WHAT in ("ships", "all", "extra"):
        do_ships()
    if WHAT in ("forts", "all", "extra"):
        do_forts()
    if WHAT in ("ui", "all", "extra"):
        do_ui()
    if WHAT in ("air", "all", "extra"):
        do_air()
    if WHAT in ("new", "all", "extra"):
        do_new()
    with open(META_PATH, "w") as f:
        json.dump(META, f, indent=1)
    print("SPRITES DONE")
