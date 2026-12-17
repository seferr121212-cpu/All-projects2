"""Dünya haritasını Blender (Cycles) ile render eder.

Kullanım:  python make_map.py <proje_kökü> [çözünürlük_çarpanı] [örnek_sayısı]
Çıktılar:  assets/map/world_core.jpg (1 px = 1 oyun birimi), assets/map/world_bg.jpg (geniş okyanus),
           data/map.json (şehir konumları ve görüntü yerleşimi)

Koordinatlar: oyunun izometrik dünya noktası (wx, wy) <-> düz harita (fx, fy):
    fx = (wx + 2 wy) / 2,  fy = (2 wy - wx) / 2   ;   Blender: X = fx * S, Y = -fy * S
"""
import json
import math
import os
import sys

import bpy
import numpy as np

ROOT = sys.argv[1]
RES = float(sys.argv[2]) if len(sys.argv) > 2 else 1.0
SAMPLES = int(sys.argv[3]) if len(sys.argv) > 3 else 24
S = 0.01                      # 1 oyun birimi = 0.01 Blender birimi
PX_PER_BU_H = math.sqrt(2) / S  # yatay: 1 BU -> 141 px
TEX = os.path.join(ROOT, "assets", "textures")
OUT = os.path.join(ROOT, "assets", "map")
os.makedirs(OUT, exist_ok=True)

WORLD = (8000.0, 4800.0)
CITIES = [(900, 800), (3100, 700), (5300, 850), (7100, 1100), (800, 2700),
          (2900, 2500), (5100, 2600), (7200, 3100), (2000, 4100), (4600, 4100)]
CORE = (-700.0, -500.0, 9400.0, 5800.0)     # x, y, w, h (dünya px)
BG = (-3000.0, -1700.0, 14000.0, 8200.0)
TILES = (2, 2)                              # çekirdek harita parçaları (sütun, satır)
WATER_Z = -0.22                             # şehir platoları z = 0

rng = np.random.default_rng(1900)


# --- Gürültü ---------------------------------------------------------------------
_perm = rng.permutation(512).astype(np.int64)
_perm = np.concatenate([_perm, _perm])
_ang = rng.random(512) * math.tau
_grad = np.stack([np.cos(_ang), np.sin(_ang)], 1)


def perlin(x, y):
    xi = np.floor(x).astype(np.int64)
    yi = np.floor(y).astype(np.int64)
    xf = x - xi
    yf = y - yi
    u = xf * xf * xf * (xf * (xf * 6 - 15) + 10)
    v = yf * yf * yf * (yf * (yf * 6 - 15) + 10)

    def g(ix, iy, dx, dy):
        h = _perm[(_perm[ix & 511] + iy) & 511]
        gr = _grad[h]
        return gr[..., 0] * dx + gr[..., 1] * dy

    n00 = g(xi, yi, xf, yf)
    n10 = g(xi + 1, yi, xf - 1, yf)
    n01 = g(xi, yi + 1, xf, yf - 1)
    n11 = g(xi + 1, yi + 1, xf - 1, yf - 1)
    a = n00 + u * (n10 - n00)
    b = n01 + u * (n11 - n01)
    return (a + v * (b - a)) * 1.41


def fbm(x, y, octaves=6, lac=2.0, gain=0.5, off=0.0):
    t = np.zeros_like(x)
    amp = 1.0
    f = 1.0
    norm = 0.0
    for i in range(octaves):
        t += amp * perlin(x * f + off + i * 17.3, y * f - off + i * 9.1)
        norm += amp
        amp *= gain
        f *= lac
    return t / norm


def ridged(x, y, octaves=5):
    t = np.zeros_like(x)
    amp = 1.0
    f = 1.0
    norm = 0.0
    for i in range(octaves):
        n = 1.0 - np.abs(perlin(x * f + 41.7 + i * 3.3, y * f + 13.9))
        t += amp * n * n
        norm += amp
        amp *= 0.5
        f *= 2.1
    return t / norm


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


# --- Yükseklik alanı (dünya koordinatlarında) ---------------------------------------
def seg_dist(px, py, ax, ay, bx, by):
    abx, aby = bx - ax, by - ay
    t = np.clip(((px - ax) * abx + (py - ay) * aby) / (abx * abx + aby * aby), 0, 1)
    return np.hypot(px - (ax + t * abx), py - (ay + t * aby))


def meander(points, seed):
    r = np.random.default_rng(seed)
    out = []
    for (ax, ay), (bx, by) in zip(points[:-1], points[1:]):
        for k in range(8):
            t = k / 8
            nx, ny = -(by - ay), bx - ax
            ln = math.hypot(nx, ny) or 1
            w = r.normal(0, 28)
            out.append((ax + (bx - ax) * t + nx / ln * w, ay + (by - ay) * t + ny / ln * w))
    out.append(points[-1])
    return out


RIVERS = [
    meander([(4100, 1800), (3960, 2500), (4060, 3400), (3760, 4400), (3600, 5400)], 1),
    meander([(6100, 2300), (6500, 2200), (6840, 2500), (7800, 2500), (8800, 2360)], 2),
    meander([(1960, 1800), (1800, 2300), (1520, 1900), (600, 1800), (-600, 1700)], 3),
    meander([(2300, 3200), (2700, 3500), (3000, 4300), (3100, 5400)], 4),
    meander([(6000, 1500), (6300, 900), (6200, 300), (6400, -600)], 5),
]


def heights(wx, wy, rivers=True):
    nx, ny = wx / 900.0, wy / 900.0
    # Kıta maskesi: dünya dikdörtgeni içinde kara, düzensiz kıyılar
    dx = np.maximum(np.maximum(-wx, wx - WORLD[0]), 0) / 420.0
    dy = np.maximum(np.maximum(-wy, wy - WORLD[1]), 0) / 420.0
    edge = np.hypot(dx, dy)
    cont = 0.55 - edge * 1.1 + fbm(nx * 0.9, ny * 0.9, 5) * 0.75
    land = smooth(-0.05, 0.25, cont)
    hills = fbm(nx * 2.2, ny * 2.2, 6) * 0.5 + 0.5
    mount_mask = smooth(0.08, 0.45, fbm(nx * 0.7 + 5.2, ny * 0.7 - 3.1, 4))
    mountains = ridged(nx * 1.6, ny * 1.6) * mount_mask
    h = land * (0.05 + hills * 0.45 + mountains * 3.2) + (1 - land) * (WATER_Z - 0.6 - (1 - land) * 0.5)
    h = h + (land - 0.5) * 0.15
    # Göller
    lake = smooth(0.40, 0.55, fbm(nx * 1.3 - 7.0, ny * 1.3 + 2.0, 4))
    h = h - lake * land * 0.9 * (1 - mount_mask)
    # Şehir platoları (z = 0'a yakın düz alan)
    for cx, cy in CITIES:
        d = np.hypot(wx - cx, wy - cy)
        k = smooth(520.0, 230.0, d)
        h = h * (1 - k) + 0.0 * k
        ring = smooth(700.0, 400.0, d) * (1 - k)
        h = h * (1 - ring * 0.6) + 0.08 * ring * 0.6
    # Nehirler (şehir platolarından sonra: yatakları her zaman su seviyesinin altında kalsın)
    for path in (RIVERS if rivers else []):
        d = np.full_like(wx, 1e9)
        for (ax, ay), (bx, by) in zip(path[:-1], path[1:]):
            d = np.minimum(d, seg_dist(wx, wy, ax, ay, bx, by))
        carve = smooth(70.0, 14.0, d)
        h = h * (1 - carve) + np.minimum(h, WATER_Z - 0.12) * carve
        bank = smooth(260.0, 40.0, d)
        h = h - bank * np.maximum(h, 0) * 0.55
    return h


def moisture(wx, wy):
    return fbm(wx / 1100.0 + 31.0, wy / 1100.0 - 12.0, 4)


# --- İller (eyaletler) -----------------------------------------------------------------
def make_provinces():
    """Karayı ~90 ile böler; sınır çokgenleri, komşuluklar, arazi türü ve ilk sahip başkenti üretir."""
    from scipy import ndimage
    from skimage import measure
    CELL = 8.0
    X0, Y0 = -400.0, -400.0
    gw, gh = int((WORLD[0] + 800) / CELL), int((WORLD[1] + 800) / CELL)
    xs = X0 + (np.arange(gw) + 0.5) * CELL
    ys = Y0 + (np.arange(gh) + 0.5) * CELL
    GX, GY = np.meshgrid(xs, ys)
    Hn = heights(GX, GY, rivers=False)
    Hr = heights(GX, GY, rivers=True)
    land = Hn > WATER_Z + 0.01
    lab_cc, ncc = ndimage.label(land)
    sizes = ndimage.sum(land, lab_cc, range(1, ncc + 1))
    keep = np.isin(lab_cc, 1 + np.where(sizes > 400)[0])       # küçük adacıkları at
    land &= keep
    # Tohumlar: başkentler + kara üzerinde Poisson örnekleme
    r = np.random.default_rng(77)
    seeds = [tuple(c) for c in CITIES]
    cand = np.stack([GX[land], GY[land]], 1)
    r.shuffle(cand)
    min_d = 560.0
    for p in cand[:60000]:
        if all((p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2 > min_d * min_d for q in seeds):
            seeds.append((float(p[0]), float(p[1])))
    seeds = np.array(seeds)
    # Doğal görünen sınırlar için koordinatları gürültüyle bük
    WX_ = GX + fbm(GX / 700.0 + 9.1, GY / 700.0, 4) * 260.0
    WY_ = GY + fbm(GX / 700.0, GY / 700.0 - 4.4, 4) * 260.0
    lab = np.full(GX.shape, -1, np.int32)
    best = np.full(GX.shape, np.inf)
    for i, (sx, sy) in enumerate(seeds):
        d = (WX_ - sx) ** 2 + (WY_ - sy) ** 2
        m = d < best
        best[m] = d[m]
        lab[m] = i
    lab[~land] = -1
    # Bağlantısız parçaları komşu ile birleştir (her il tek parça)
    for i in range(len(seeds)):
        comp, n = ndimage.label(lab == i)
        if n > 1:
            sz = ndimage.sum(np.ones_like(comp), comp, range(1, n + 1))
            main = 1 + int(np.argmax(sz))
            for k in range(1, n + 1):
                if k == main:
                    continue
                part = comp == k
                ring = ndimage.binary_dilation(part) & ~part & (lab >= 0) & (lab != i)
                vals = lab[ring]
                lab[part] = np.bincount(vals).argmax() if len(vals) else -1
    ids = sorted(set(np.unique(lab)) - {-1})
    remap = {old: new for new, old in enumerate(ids)}
    lab2 = np.full_like(lab, -1)
    for old, new in remap.items():
        lab2[lab == old] = new
    lab = lab2
    P = len(ids)
    # Komşuluk
    nb = [set() for _ in range(P)]
    for a_, b_ in ((lab[:, :-1], lab[:, 1:]), (lab[:-1, :], lab[1:, :])):
        m = (a_ != b_) & (a_ >= 0) & (b_ >= 0)
        for u, v in set(zip(a_[m].tolist(), b_[m].tolist())):
            nb[u].add(v)
            nb[v].add(u)
    # Merkezler, arazi
    rd = np.full(GX.shape, 1e9)
    for path in RIVERS:
        for (ax, ay), (bx, by) in zip(path[:-1], path[1:]):
            rd = np.minimum(rd, seg_dist(GX, GY, ax, ay, bx, by))
    Mo = moisture(GX, GY)
    provs = []
    for i in range(P):
        m = lab == i
        cy_i, cx_i = ndimage.center_of_mass(m)
        # merkez il içinde kalsın: en yakın il hücresi
        yy, xx = np.nonzero(m)
        k = np.argmin((yy - cy_i) ** 2 + (xx - cx_i) ** 2)
        cxw, cyw = float(xs[xx[k]]), float(ys[yy[k]])
        mount = float(np.mean(Hn[m] > 1.1))
        forest_ = float(np.mean((Mo[m] > 0.06) & (Hn[m] < 1.6)))
        river = bool(np.any(rd[m] < 40))
        coast = bool(np.any(ndimage.binary_dilation(m, iterations=2) & ~land))
        terrain = "mountain" if mount > 0.3 else ("forest" if forest_ > 0.4 else ("river" if river else "plain"))
        # Sınır çokgeni
        pad = np.pad(m, 1).astype(float)
        cs = measure.find_contours(pad, 0.5)
        c = max(cs, key=len)
        c = measure.approximate_polygon(c, tolerance=0.7)
        for _ in range(2):   # Chaikin yumuşatma
            q = np.roll(c, -1, 0)
            c = np.stack([0.75 * c + 0.25 * q, 0.25 * c + 0.75 * q], 1).reshape(-1, 2)
        pts = np.stack([X0 + (c[:, 1] - 1 + 0.5) * CELL, Y0 + (c[:, 0] - 1 + 0.5) * CELL], 1)
        # her noktanın dışındaki komşu il (-1 = deniz/göl)
        q = np.roll(pts, -1, 0) - np.roll(pts, 1, 0)
        nrm = np.stack([q[:, 1], -q[:, 0]], 1)
        nrm /= np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-6)
        area_sign = np.sign(np.sum(pts[:, 0] * np.roll(pts[:, 1], -1) - np.roll(pts[:, 0], -1) * pts[:, 1]))
        nrm *= area_sign if area_sign != 0 else 1
        outs = []
        for sgn in (1.0, -1.0):
            o = pts + nrm * sgn * 1.6 * CELL
            gi = np.clip(((o[:, 0] - X0) / CELL).astype(int), 0, gw - 1)
            gj = np.clip(((o[:, 1] - Y0) / CELL).astype(int), 0, gh - 1)
            outs.append(lab[gj, gi])
        # hangi yön dışarı: kendi ilini daha az gören
        out_lab = outs[0] if np.mean(outs[0] == i) < np.mean(outs[1] == i) else outs[1]
        out_lab = np.where(out_lab == i, -2, out_lab)        # belirsiz
        provs.append({"id": i, "center": [round(cxw), round(cyw)], "nb": sorted(nb[i]), "terrain": terrain,
                      "coast": coast, "area": int(m.sum()), "poly": np.round(pts).astype(int).ravel().tolist(),
                      "edge": out_lab.astype(int).tolist()})
    # Başlangıç sahipleri: başkentlerden il grafı üzerinde çok kaynaklı Dijkstra
    import heapq
    owner = [-1] * P
    dist = [1e18] * P
    heap = []
    for ci, (cx, cy) in enumerate(CITIES):
        gi, gj = int((cx - X0) / CELL), int((cy - Y0) / CELL)
        pid = int(lab[gj, gi])
        provs[pid]["capital"] = ci
        dist[pid] = 0.0
        owner[pid] = ci
        heapq.heappush(heap, (0.0, pid, ci))
    while heap:
        d, u, ci = heapq.heappop(heap)
        if d > dist[u]:
            continue
        for v in nb[u]:
            nd = d + math.dist(provs[u]["center"], provs[v]["center"])
            if nd < dist[v]:
                dist[v] = nd
                owner[v] = ci
                heapq.heappush(heap, (nd, v, ci))
    for i in range(P):
        if owner[i] < 0:   # bağlantısız ada: en yakın başkent
            owner[i] = int(np.argmin([math.dist(provs[i]["center"], c) for c in CITIES]))
        provs[i]["city"] = owner[i]
    # Oyun içi hızlı arama için il haritası (1 piksel = CELL dünya birimi, 255 = su)
    img = np.where(lab < 0, 255, lab).astype(np.uint8)
    try:
        from PIL import Image
        Image.fromarray(img).save(os.path.join(OUT, "provinces.png"))
    except ImportError:
        import imageio
        imageio.imwrite(os.path.join(OUT, "provinces.png"), img)
    print("provinces:", P)
    return {"cities": CITIES, "world": list(WORLD), "provinces": provs, "ports": find_ports(img, X0, Y0, CELL),
            "grid": {"file": "provinces.png", "origin": [X0, Y0], "cell": CELL}}


def find_ports(img, X0, Y0, CELL, max_dist=1300.0, out=170.0):
    """Her şehir için okyanusa (en büyük su kütlesi) en yakın kıyı noktası; yoksa None."""
    from scipy import ndimage
    lab, n = ndimage.label(img == 255)
    if n == 0:
        return [None] * len(CITIES)
    sizes = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
    ocean = lab == (int(np.argmax(sizes)) + 1)
    ys, xs = np.where(ocean)
    ports = []
    for (x, y) in CITIES:
        gx, gy = (x - X0) / CELL, (y - Y0) / CELL
        d = np.hypot(xs - gx, ys - gy)
        i = int(np.argmin(d))
        if d[i] * CELL > max_dist:
            ports.append(None)
            continue
        px, py = xs[i] * CELL + X0, ys[i] * CELL + Y0
        v = np.array([px - x, py - y]); v /= max(1e-6, np.linalg.norm(v))
        ports.append([round(float(px + v[0] * out)), round(float(py + v[1] * out))])
    return ports


MAP_META = make_provinces()
if os.environ.get("ONLY_PROVINCES"):
    with open(os.path.join(ROOT, "data", "map.json"), "w") as f:
        json.dump(MAP_META, f, separators=(",", ":"))
    sys.exit(0)


# --- Sahne ----------------------------------------------------------------------
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# Düz harita ızgarası
FX0, FX1, FY0, FY1 = -3300.0, 12100.0, -7300.0, 8100.0
N = int(1800 * min(1.0, max(0.25, RES)))
fx = np.linspace(FX0, FX1, N)
fy = np.linspace(FY0, FY1, N)
FX, FY = np.meshgrid(fx, fy, indexing="xy")
WX = FX - FY
WY = (FX + FY) * 0.5
H = heights(WX, WY)
M = moisture(WX, WY)

# Biyom ağırlıkları
gy, gx = np.gradient(H, (FY1 - FY0) / (N - 1) * S, (FX1 - FX0) / (N - 1) * S)
slope = np.hypot(gx, gy)
city_d = np.full_like(WX, 1e9)
for cx, cy in CITIES:
    city_d = np.minimum(city_d, np.hypot(WX - cx, WY - cy))
w_sand = smooth(WATER_Z + 0.10, WATER_Z + 0.02, H) * smooth(WATER_Z - 0.3, WATER_Z - 0.05, H)
w_dry = smooth(-0.05, -0.35, M) * smooth(1.6, 0.8, H)
forest = smooth(-0.04, 0.12, M) * smooth(WATER_Z + 0.12, WATER_Z + 0.25, H) * smooth(1.9, 1.2, H) * smooth(380, 600, city_d)
w_farm = smooth(480, 300, city_d) * smooth(130, 190, city_d) * smooth(-0.15, 0.1, perlin(WX / 260.0 + 3.3, WY / 260.0 - 1.7)) * smooth(WATER_Z + 0.05, WATER_Z + 0.15, H)
w_rock = np.clip(smooth(1.2, 2.0, H) + smooth(3.0, 6.0, slope), 0, 1)
w_snow = smooth(2.3, 2.8, H + perlin(WX / 160.0, WY / 160.0) * 0.25)
w_town = np.zeros_like(city_d)   # şehir dokusu ve yollar oyunda dinamik çizilir (City.gd, WorldRoads.gd)
# Toprak yollar: her şehri en yakın iki şehre bağla
road_d = np.full_like(WX, 1e9)
_links = set()
for i_, (ax, ay) in enumerate(CITIES):
    near = sorted(range(len(CITIES)), key=lambda j: (CITIES[j][0] - ax) ** 2 + (CITIES[j][1] - ay) ** 2)[1:3]
    for j_ in near:
        _links.add(tuple(sorted((i_, j_))))
for i_, j_ in _links:
    pts_ = meander([CITIES[i_], CITIES[j_]], 100 + i_ * 10 + j_)
    for (ax, ay), (bx, by) in zip(pts_[:-1], pts_[1:]):
        road_d = np.minimum(road_d, seg_dist(WX, WY, ax, ay, bx, by))
w_road = np.zeros_like(road_d)

verts = np.zeros((N * N, 3), np.float32)
verts[:, 0] = (FX * S).ravel()
verts[:, 1] = (-FY * S).ravel()
verts[:, 2] = H.ravel()
ii, jj = np.meshgrid(np.arange(N - 1), np.arange(N - 1), indexing="xy")
a = (jj * N + ii).ravel()
quads = np.stack([a, a + N, a + N + 1, a + 1], 1)  # yukarı bakan normaller

me = bpy.data.meshes.new("terrain")
me.vertices.add(N * N)
me.vertices.foreach_set("co", verts.ravel())
me.loops.add(quads.size)
me.loops.foreach_set("vertex_index", quads.ravel().astype(np.int32))
me.polygons.add(len(quads))
me.polygons.foreach_set("loop_start", np.arange(0, quads.size, 4, dtype=np.int32))
me.polygons.foreach_set("loop_total", np.full(len(quads), 4, np.int32))
me.update(calc_edges=True)
me.validate()
me.polygons.foreach_set("use_smooth", np.ones(len(quads), bool))


def color_attr(mesh, name, r, g, b, al):
    at = mesh.color_attributes.new(name, "FLOAT_COLOR", "POINT")
    arr = np.stack([r.ravel(), g.ravel(), b.ravel(), al.ravel()], 1).astype(np.float32)
    at.data.foreach_set("color", arr.ravel())


color_attr(me, "w1", w_sand, w_dry, forest, w_farm)
color_attr(me, "w2", w_rock, w_snow, w_town, w_road)
terrain = bpy.data.objects.new("Terrain", me)
scene.collection.objects.link(terrain)


# --- Malzemeler -------------------------------------------------------------------
def node(nt, kind, loc=(0, 0), **props):
    n = nt.nodes.new(kind)
    n.location = loc
    for k, v in props.items():
        setattr(n, k, v)
    return n


def img(nt, name, vec, scale):
    m = node(nt, "ShaderNodeMapping")
    m.inputs["Scale"].default_value = (scale, scale, scale)
    nt.links.new(vec, m.inputs["Vector"])
    t = node(nt, "ShaderNodeTexImage")
    t.image = bpy.data.images.load(os.path.join(TEX, name + ".jpg"))
    nt.links.new(m.outputs["Vector"], t.inputs["Vector"])
    return t.outputs["Color"]


def mix(nt, fac, a, b):
    m = node(nt, "ShaderNodeMix", data_type="RGBA")
    # Mix düğümünde aynı adlı float/vektör/renk soketleri var: renk soketleri 6, 7 ve çıkış 2.
    nt.links.new(fac, m.inputs[0])
    nt.links.new(a, m.inputs[6])
    nt.links.new(b, m.inputs[7])
    return m.outputs[2]


def math_node(nt, op, a, b=None, clamp=False):
    m = node(nt, "ShaderNodeMath", operation=op, use_clamp=clamp)
    if isinstance(a, (int, float)):
        m.inputs[0].default_value = a
    else:
        nt.links.new(a, m.inputs[0])
    if b is not None:
        if isinstance(b, (int, float)):
            m.inputs[1].default_value = b
        else:
            nt.links.new(b, m.inputs[1])
    return m.outputs[0]


def edge_fac(nt, w, noise):
    # Ağırlığı gürültüyle bozarak doğal geçiş: clamp((w - 0.5 + (n-0.5)*0.7) * 4 + 0.5)
    t = math_node(nt, "ADD", w, math_node(nt, "MULTIPLY", math_node(nt, "SUBTRACT", noise, 0.5), 0.7))
    return math_node(nt, "ADD", math_node(nt, "MULTIPLY", math_node(nt, "SUBTRACT", t, 0.5), 4.0), 0.5, clamp=True)


def hsv_tint(nt, col, h=0.5, s=1.0, v=1.0):
    n = node(nt, "ShaderNodeHueSaturation")
    n.inputs["Hue"].default_value = h
    n.inputs["Saturation"].default_value = s
    n.inputs["Value"].default_value = v
    nt.links.new(col, n.inputs["Color"])
    return n.outputs["Color"]


mat = bpy.data.materials.new("TerrainMat")
nt = mat.node_tree
nt.nodes.clear()
out = node(nt, "ShaderNodeOutputMaterial")
bsdf = node(nt, "ShaderNodeBsdfPrincipled")
nt.links.new(bsdf.outputs[0], out.inputs["Surface"])
geo = node(nt, "ShaderNodeNewGeometry")
pos = geo.outputs["Position"]
a1 = node(nt, "ShaderNodeVertexColor", layer_name="w1")
a2 = node(nt, "ShaderNodeVertexColor", layer_name="w2")
sep1 = node(nt, "ShaderNodeSeparateColor")
nt.links.new(a1.outputs["Color"], sep1.inputs[0])
sep2 = node(nt, "ShaderNodeSeparateColor")
nt.links.new(a2.outputs["Color"], sep2.inputs[0])
farm_w = a1.outputs["Alpha"]
noise = node(nt, "ShaderNodeTexNoise")
noise.inputs["Scale"].default_value = 9.0
noise.inputs["Detail"].default_value = 6.0
nt.links.new(pos, noise.inputs["Vector"])
nf = noise.outputs["Fac"]
macro = node(nt, "ShaderNodeTexNoise")
macro.inputs["Scale"].default_value = 0.6
macro.inputs["Detail"].default_value = 3.0
nt.links.new(pos, macro.inputs["Vector"])

T = 3.2   # doku tekrar ölçeği (BU başına)


def rgb(nt, c):
    n = node(nt, "ShaderNodeRGB")
    # sRGB (0-255) -> doğrusal
    n.outputs[0].default_value = (*[((v / 255.0) ** 2.2) for v in c], 1)
    return n.outputs[0]


def detail(nt, base, texname, scale, amount=0.55):
    """Biyom rengine fotoğraf dokusunun ayrıntısını (açık/koyu) bindirir."""
    t = img(nt, texname, pos, scale)
    bw = node(nt, "ShaderNodeRGBToBW")
    nt.links.new(t, bw.inputs[0])
    # doku parlaklığını ~1 etrafında normalize et: v / 0.25
    k = math_node(nt, "MULTIPLY", bw.outputs[0], 1.0 / 0.22)
    k = math_node(nt, "POWER", k, amount)
    m = node(nt, "ShaderNodeMix", data_type="RGBA", blend_type="MULTIPLY")
    m.inputs[0].default_value = 1.0
    nt.links.new(base, m.inputs[6])
    comb = node(nt, "ShaderNodeCombineColor")
    for i in range(3):
        nt.links.new(k, comb.inputs[i])
    nt.links.new(comb.outputs[0], m.inputs[7])
    return m.outputs[2]


def vary(nt, a, b, fac):
    return mix(nt, fac, a, b)


mfac = macro.outputs["Fac"]
fine = node(nt, "ShaderNodeTexNoise")
fine.inputs["Scale"].default_value = 3.0
fine.inputs["Detail"].default_value = 4.0
nt.links.new(pos, fine.inputs["Vector"])
grass = vary(nt, rgb(nt, (78, 122, 40)), rgb(nt, (122, 146, 58)), math_node(nt, "MULTIPLY", math_node(nt, "SUBTRACT", mfac, 0.35), 2.0, clamp=True))
grass = vary(nt, grass, rgb(nt, (58, 98, 34)), math_node(nt, "MULTIPLY", math_node(nt, "SUBTRACT", fine.outputs["Fac"], 0.5), 2.5, clamp=True))
grass = detail(nt, grass, "forrest_ground_01", T, 0.8)
col = grass
dry = detail(nt, vary(nt, rgb(nt, (156, 140, 88)), rgb(nt, (128, 120, 70)), mfac), "dry_ground_01", T, 0.4)
col = mix(nt, edge_fac(nt, sep1.outputs[1], nf), col, dry)
forest_floor = detail(nt, rgb(nt, (62, 84, 36)), "forrest_ground_01", T * 1.4)
col = mix(nt, edge_fac(nt, sep1.outputs[2], nf), col, forest_floor)
# Tarlalar: dikdörtgen parseller (tuğla dokusu), her parsel farklı ürün rengi + sürüm izleri
brick = node(nt, "ShaderNodeTexBrick", offset=0.37, squash=1.0)
brick.inputs["Color1"].default_value = (0, 0, 0, 1)
brick.inputs["Color2"].default_value = (1, 1, 1, 1)
brick.inputs["Mortar"].default_value = (0, 0, 0, 1)
brick.inputs["Scale"].default_value = 0.9
brick.inputs["Mortar Size"].default_value = 0.012
brick.inputs["Bias"].default_value = 0.0
brick.inputs["Brick Width"].default_value = 0.55
brick.inputs["Row Height"].default_value = 0.32
nt.links.new(pos, brick.inputs["Vector"])
ramp = node(nt, "ShaderNodeValToRGB")
els = ramp.color_ramp.elements
pal = [(176, 156, 74), (104, 138, 48), (146, 114, 72), (200, 176, 96), (84, 118, 44), (158, 142, 62), (120, 96, 60)]
els[0].position = 0.0
els[0].color = (*[((v / 255) ** 2.2) for v in pal[0]], 1)
els[1].position = 0.99
els[1].color = (*[((v / 255) ** 2.2) for v in pal[-1]], 1)
for i, c_ in enumerate(pal[1:-1]):
    e = els.new((i + 1) / (len(pal) - 1))
    e.color = (*[((v / 255) ** 2.2) for v in c_], 1)
ramp.color_ramp.interpolation = "CONSTANT"
bw_ = node(nt, "ShaderNodeRGBToBW")
nt.links.new(brick.outputs["Color"], bw_.inputs[0])
nt.links.new(bw_.outputs[0], ramp.inputs["Fac"])
furrow = node(nt, "ShaderNodeTexWave", wave_type="BANDS", bands_direction="Y")
furrow.inputs["Scale"].default_value = 22.0
furrow.inputs["Distortion"].default_value = 0.0
nt.links.new(pos, furrow.inputs["Vector"])
farm_col = mix(nt, math_node(nt, "MULTIPLY", furrow.outputs["Fac"], 0.18), ramp.outputs["Color"], rgb(nt, (70, 58, 34)))
farm_col = detail(nt, farm_col, "dry_ground_01", T * 2, 0.3)
farm_col = mix(nt, math_node(nt, "MULTIPLY", fine.outputs["Fac"], 0.35), farm_col, rgb(nt, (60, 70, 30)))
farm_col = mix(nt, brick.outputs["Fac"], farm_col, rgb(nt, (46, 72, 28)))   # çit/sınır çizgileri
col = mix(nt, edge_fac(nt, farm_w, nf), col, farm_col)
town = detail(nt, mix(nt, fine.outputs["Fac"], rgb(nt, (110, 98, 70)), rgb(nt, (88, 100, 52))), "dry_ground_01", T * 1.5, 0.45)
col = mix(nt, edge_fac(nt, sep2.outputs[2], nf), col, town)
sand = detail(nt, rgb(nt, (214, 196, 150)), "coast_sand_01", T, 0.35)
col = mix(nt, edge_fac(nt, sep1.outputs[0], nf), col, sand)
rock = detail(nt, vary(nt, rgb(nt, (128, 120, 108)), rgb(nt, (98, 88, 78)), mfac), "rock_face_03", T * 0.8, 0.7)
col = mix(nt, edge_fac(nt, sep2.outputs[0], nf), col, rock)
road = detail(nt, rgb(nt, (150, 128, 92)), "coast_sand_01", T * 2, 0.4)
col = mix(nt, math_node(nt, "MULTIPLY", a2.outputs["Alpha"], 0.9), col, road)
snow = detail(nt, rgb(nt, (240, 243, 248)), "snow_02", T, 0.15)
col = mix(nt, edge_fac(nt, sep2.outputs[1], nf), col, snow)
nt.links.new(col, bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value = 0.92
bump = node(nt, "ShaderNodeBump")
bump.inputs["Strength"].default_value = 0.35
bump.inputs["Distance"].default_value = 0.02
nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
me.materials.append(mat)

# --- Su ---------------------------------------------------------------------------
NW = int(1700 * min(1.0, max(0.3, RES)))
wfx = np.linspace(FX0, FX1, NW)
wfy = np.linspace(FY0, FY1, NW)
WFX, WFY = np.meshgrid(wfx, wfy, indexing="xy")
gi_ = np.clip(((WFX - FX0) / (FX1 - FX0) * (N - 1)).astype(int), 0, N - 1)
gj_ = np.clip(((WFY - FY0) / (FY1 - FY0) * (N - 1)).astype(int), 0, N - 1)
depth = np.clip(WATER_Z - H[gj_, gi_], 0.0, 4.0)
wv = np.stack([(WFX * S).ravel(), (-WFY * S).ravel(), np.full(NW * NW, WATER_Z)], 1).astype(np.float32)
ii, jj = np.meshgrid(np.arange(NW - 1), np.arange(NW - 1), indexing="xy")
a_ = (jj * NW + ii).ravel()
wq = np.stack([a_, a_ + NW, a_ + NW + 1, a_ + 1], 1)
wm = bpy.data.meshes.new("water")
wm.vertices.add(NW * NW)
wm.vertices.foreach_set("co", wv.ravel())
wm.loops.add(wq.size)
wm.loops.foreach_set("vertex_index", wq.ravel().astype(np.int32))
wm.polygons.add(len(wq))
wm.polygons.foreach_set("loop_start", np.arange(0, wq.size, 4, dtype=np.int32))
wm.polygons.foreach_set("loop_total", np.full(len(wq), 4, np.int32))
wm.update(calc_edges=True)
da = wm.attributes.new("depth", "FLOAT", "POINT")
da.data.foreach_set("value", depth.ravel().astype(np.float32))
water = bpy.data.objects.new("Water", wm)
scene.collection.objects.link(water)
wmat = bpy.data.materials.new("WaterMat")
nt = wmat.node_tree
nt.nodes.clear()
out = node(nt, "ShaderNodeOutputMaterial")
pb = node(nt, "ShaderNodeBsdfPrincipled")
pb.inputs["Roughness"].default_value = 0.12
pb.inputs["IOR"].default_value = 1.33
dattr = node(nt, "ShaderNodeAttribute", attribute_name="depth")
wpos = node(nt, "ShaderNodeNewGeometry").outputs["Position"]
wave = node(nt, "ShaderNodeTexNoise")
wave.inputs["Scale"].default_value = 30.0
wave.inputs["Detail"].default_value = 6.0
nt.links.new(wpos, wave.inputs["Vector"])
dn = math_node(nt, "ADD", dattr.outputs["Fac"], math_node(nt, "MULTIPLY", math_node(nt, "SUBTRACT", wave.outputs["Fac"], 0.5), 0.06))
wr = node(nt, "ShaderNodeValToRGB")
we = wr.color_ramp.elements
we[0].position = 0.0
we[0].color = (*[((v / 255) ** 2.2) for v in (120, 200, 190)], 1)
we[1].position = 1.0
we[1].color = (*[((v / 255) ** 2.2) for v in (12, 40, 78)], 1)
for p_, c_ in [(0.08, (40, 140, 150)), (0.3, (22, 90, 120)), (0.6, (16, 58, 98))]:
    e = we.new(p_ / 1.0)
    e.color = (*[((v / 255) ** 2.2) for v in c_], 1)
dmap = math_node(nt, "DIVIDE", dn, 1.6, clamp=True)
nt.links.new(dmap, wr.inputs["Fac"])
# Kıyı köpüğü
foam_noise = node(nt, "ShaderNodeTexNoise")
foam_noise.inputs["Scale"].default_value = 70.0
nt.links.new(wpos, foam_noise.inputs["Vector"])
foam = math_node(nt, "MULTIPLY", math_node(nt, "LESS_THAN", dn, 0.035), math_node(nt, "GREATER_THAN", foam_noise.outputs["Fac"], 0.45))
wcol = mix(nt, math_node(nt, "MULTIPLY", foam, 0.8), wr.outputs["Color"], rgb(nt, (235, 240, 235)))
nt.links.new(wcol, pb.inputs["Base Color"])
wb = node(nt, "ShaderNodeBump")
wb.inputs["Strength"].default_value = 0.18
wb.inputs["Distance"].default_value = 0.01
nt.links.new(wave.outputs["Fac"], wb.inputs["Height"])
nt.links.new(wb.outputs["Normal"], pb.inputs["Normal"])
# Çok sığ su yarı saydam: altındaki kum görünür
tr = node(nt, "ShaderNodeBsdfTransparent")
ms = node(nt, "ShaderNodeMixShader")
alpha = math_node(nt, "MULTIPLY", math_node(nt, "ADD", dn, 0.02), 9.0, clamp=True)
nt.links.new(alpha, ms.inputs[0])
nt.links.new(tr.outputs[0], ms.inputs[1])
nt.links.new(pb.outputs[0], ms.inputs[2])
nt.links.new(ms.outputs[0], out.inputs["Surface"])
wm.materials.append(wmat)

# Okyanus tabanı rengini koyulaştırmak için deniz yatağı zaten terrain'de (kum/kaya).

# --- Ağaçlar (geometri düğümleri ile örnekleme) ----------------------------------------
trees = bpy.data.collections.new("TreeKinds")
scene.collection.children.link(trees)
trees.hide_render = False
lc = bpy.context.view_layer.layer_collection.children["TreeKinds"]
lc.exclude = False


def leaf_mat(name, rgb):
    m = bpy.data.materials.new(name)
    t = m.node_tree
    p = t.nodes["Principled BSDF"]
    info = t.nodes.new("ShaderNodeObjectInfo")
    hue = t.nodes.new("ShaderNodeHueSaturation")
    rgbn = t.nodes.new("ShaderNodeRGB")
    rgbn.outputs[0].default_value = (*rgb, 1)
    t.links.new(rgbn.outputs[0], hue.inputs["Color"])
    mr = t.nodes.new("ShaderNodeMapRange")
    mr.inputs["To Min"].default_value = 0.46
    mr.inputs["To Max"].default_value = 0.54
    t.links.new(info.outputs["Random"], mr.inputs["Value"])
    t.links.new(mr.outputs[0], hue.inputs["Hue"])
    mv = t.nodes.new("ShaderNodeMapRange")
    mv.inputs["To Min"].default_value = 0.75
    mv.inputs["To Max"].default_value = 1.2
    t.links.new(info.outputs["Random"], mv.inputs["Value"])
    t.links.new(mv.outputs[0], hue.inputs["Value"])
    t.links.new(hue.outputs[0], p.inputs["Base Color"])
    p.inputs["Roughness"].default_value = 0.85
    return m


def flat_mat(name, rgb, rough=0.9):
    m = bpy.data.materials.new(name)
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*rgb, 1)
    p.inputs["Roughness"].default_value = rough
    return m


bark = flat_mat("Bark", (0.16, 0.10, 0.06))
pine_m = leaf_mat("PineLeaf", (0.045, 0.20, 0.07))
leaf_m = leaf_mat("Leaf", (0.16, 0.34, 0.05))
rock_m = flat_mat("Rock", (0.33, 0.31, 0.29))


def add_obj(mesh_fn, mat_, name, coll):
    mesh_fn()
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(mat_)
    bpy.ops.object.shade_smooth() if mat_ is not rock_m else None
    for c_ in o.users_collection:
        c_.objects.unlink(o)
    coll.objects.link(o)
    return o


def join(objs, name):
    for o in bpy.context.selected_objects:
        o.select_set(False)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.active_object
    o.name = name
    o.location = (10000, 10000, 0)
    return o


def make_pine(name):
    parts = [add_obj(lambda: bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.012, depth=0.08, location=(0, 0, 0.04)), bark, name + "t", trees)]
    for k, (r, z, d) in enumerate([(0.10, 0.10, 0.16), (0.08, 0.18, 0.14), (0.055, 0.26, 0.12)]):
        parts.append(add_obj(lambda r=r, z=z, d=d: bpy.ops.mesh.primitive_cone_add(vertices=9, radius1=r, depth=d, location=(0, 0, z)), pine_m, name + str(k), trees))
    return join(parts, name)


def make_broad(name):
    parts = [add_obj(lambda: bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.014, depth=0.12, location=(0, 0, 0.06)), bark, name + "t", trees)]
    for k, (x, y, z, r) in enumerate([(0, 0, 0.17, 0.085), (0.05, 0.02, 0.14, 0.06), (-0.04, -0.03, 0.15, 0.065), (0.0, 0.03, 0.22, 0.055)]):
        parts.append(add_obj(lambda x=x, y=y, z=z, r=r: bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=r, location=(x, y, z)), leaf_m, name + str(k), trees))
    return join(parts, name)


def make_rock(name):
    o = add_obj(lambda: bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.06, location=(0, 0, 0.01)), rock_m, name, trees)
    for v in o.data.vertices:
        v.co.x *= 1.0 + rng.uniform(-0.3, 0.3)
        v.co.y *= 1.0 + rng.uniform(-0.3, 0.3)
        v.co.z *= 0.6 + rng.uniform(-0.2, 0.2)
    o.location = (10000, 10000, 0)
    return o


kinds = [make_pine("pineA"), make_pine("pineB"), make_broad("broadA"), make_broad("broadB"), make_rock("rockA")]
trees.objects["pineB"].scale = (0.85, 0.85, 1.2)
trees.objects["broadB"].scale = (1.2, 1.2, 0.9)
for o in kinds:
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.select_set(False)
    o.location = (0, 0, 0)
lc.exclude = True   # kaynak nesneler render'a girmez; yalnızca örnekleri görünür

# Ağaç noktaları (dünya koordinatında jitter'lı ızgara)
step = 15.0 / max(0.5, min(1.0, RES))
gxs = np.arange(-1500, 9500, step)
gys = np.arange(-900, 5700, step * 0.75)
TX, TY = np.meshgrid(gxs, gys)
TX = TX + rng.uniform(-step * 0.5, step * 0.5, TX.shape)
TY = TY + rng.uniform(-step * 0.4, step * 0.4, TY.shape)
TX, TY = TX.ravel(), TY.ravel()
th = heights(TX, TY)
tm = moisture(TX, TY)
cd = np.full_like(TX, 1e9)
for cx, cy in CITIES:
    cd = np.minimum(cd, np.hypot(TX - cx, TY - cy))
dens = smooth(-0.04, 0.12, tm) * smooth(WATER_Z + 0.12, WATER_Z + 0.25, th) * smooth(1.9, 1.2, th) * smooth(380, 600, cd)
dens = np.maximum(dens * 0.95, smooth(-0.1, 0.05, tm) * 0.06 * smooth(WATER_Z + 0.1, WATER_Z + 0.25, th) * smooth(300, 450, cd))
rocks = smooth(1.0, 1.6, th) * 0.12 * smooth(2.6, 2.2, th)
roll = rng.random(TX.shape)
is_tree = roll < dens
is_rock = (~is_tree) & (roll < dens + rocks)
sel = is_tree | is_rock
TX, TY, th = TX[sel], TY[sel], th[sel]
kind = np.where(is_rock[sel], 4, np.where(rng.random(TX.shape) < np.clip(0.35 + th[...] * 0.4, 0, 0.95), rng.integers(0, 2, TX.shape), rng.integers(2, 4, TX.shape)))
FXp = (TX + 2 * TY) / 2
FYp = (2 * TY - TX) / 2
pm = bpy.data.meshes.new("treepts")
P = np.stack([FXp * S, -FYp * S, th], 1).astype(np.float32)
pm.vertices.add(len(P))
pm.vertices.foreach_set("co", P.ravel())
ka = pm.attributes.new("kind", "INT", "POINT")
ka.data.foreach_set("value", kind.astype(np.int32))
sa = pm.attributes.new("scl", "FLOAT", "POINT")
sa.data.foreach_set("value", (rng.uniform(0.75, 1.35, len(P)) * float(os.environ.get("TREESCALE", "1"))).astype(np.float32))
ra = pm.attributes.new("rot", "FLOAT", "POINT")
ra.data.foreach_set("value", rng.uniform(0, math.tau, len(P)).astype(np.float32))
pts = bpy.data.objects.new("TreePoints", pm)
scene.collection.objects.link(pts)
print("trees:", len(P))

ng = bpy.data.node_groups.new("Scatter", "GeometryNodeTree")
ng.interface.new_socket("Geometry", in_out="INPUT", socket_type="NodeSocketGeometry")
ng.interface.new_socket("Geometry", in_out="OUTPUT", socket_type="NodeSocketGeometry")
gi = ng.nodes.new("NodeGroupInput")
go = ng.nodes.new("NodeGroupOutput")
m2p = ng.nodes.new("GeometryNodeMeshToPoints")
ng.links.new(gi.outputs[0], m2p.inputs["Mesh"])
ci = ng.nodes.new("GeometryNodeCollectionInfo")
ci.inputs["Collection"].default_value = trees
ci.inputs["Separate Children"].default_value = True
ci.inputs["Reset Children"].default_value = True
iop = ng.nodes.new("GeometryNodeInstanceOnPoints")
ng.links.new(m2p.outputs[0], iop.inputs["Points"])
ng.links.new(ci.outputs[0], iop.inputs["Instance"])
iop.inputs["Pick Instance"].default_value = True


def named(name, dtype):
    n = ng.nodes.new("GeometryNodeInputNamedAttribute")
    n.data_type = dtype
    n.inputs["Name"].default_value = name
    return n.outputs["Attribute"]


ng.links.new(named("kind", "INT"), iop.inputs["Instance Index"])
ng.links.new(named("scl", "FLOAT"), iop.inputs["Scale"])
comb = ng.nodes.new("ShaderNodeCombineXYZ")
ng.links.new(named("rot", "FLOAT"), comb.inputs["Z"])
ng.links.new(comb.outputs[0], iop.inputs["Rotation"])
real = ng.nodes.new("GeometryNodeRealizeInstances")
ng.links.new(iop.outputs[0], real.inputs[0])
ng.links.new(real.outputs[0], go.inputs[0])
mod = pts.modifiers.new("scatter", "NODES")
mod.node_group = ng

# --- Işık ve kamera ---------------------------------------------------------------
sun = bpy.data.lights.new("Sun", "SUN")
sun.energy = 4.2
sun.angle = math.radians(3.0)
sun.color = (1.0, 0.96, 0.88)
so = bpy.data.objects.new("Sun", sun)
so.rotation_euler = (math.radians(42), 0, math.radians(-150))
scene.collection.objects.link(so)
world = bpy.data.worlds.new("W")
scene.world = world
bg = world.node_tree.nodes["Background"]
bg.inputs["Color"].default_value = (0.55, 0.68, 0.90, 1)
bg.inputs["Strength"].default_value = 0.6

R = np.array([1, 1, 0]) / math.sqrt(2)
U = np.array([-0.3535534, 0.3535534, 0.8660254])
Z = np.cross(R, U)
cam_d = bpy.data.cameras.new("Cam")
cam_d.type = "ORTHO"
cam_d.clip_start = 0.1
cam_d.clip_end = 400
cam = bpy.data.objects.new("Cam", cam_d)
scene.collection.objects.link(cam)
scene.camera = cam
import mathutils
cam.matrix_world = mathutils.Matrix([[R[0], U[0], Z[0], 0], [R[1], U[1], Z[1], 0], [R[2], U[2], Z[2], 0], [0, 0, 0, 1]])

scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = SAMPLES
scene.cycles.use_denoising = True
scene.cycles.max_bounces = 4
scene.cycles.transmission_bounces = 4
scene.cycles.volume_bounces = 1
scene.render.film_transparent = False
try:
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Punchy"
except Exception as e:
    print("look:", e)
scene.render.image_settings.file_format = "JPEG"
scene.render.image_settings.quality = 90


def render(rect, px_per_unit, path):
    x, y, w, h = rect
    cx, cy = x + w / 2, y + h / 2
    fxc, fyc = (cx + 2 * cy) / 2, (2 * cy - cx) / 2
    centre = np.array([fxc * S, -fyc * S, 0.0])
    loc = centre + Z * 150.0
    cam.location = loc.tolist()
    cam_d.ortho_scale = w * S / math.sqrt(2)
    scene.render.resolution_x = int(w * px_per_unit)
    scene.render.resolution_y = int(h * px_per_unit)
    scene.render.resolution_percentage = 100
    scene.render.filepath = path
    crop = os.environ.get("CROP")   # hızlı önizleme: "x0,y0,x1,y1" (0-1)
    if crop:
        x0, y0, x1, y1 = [float(v) for v in crop.split(",")]
        scene.render.use_border = True
        scene.render.use_crop_to_border = True
        scene.render.border_min_x, scene.render.border_max_x = x0, x1
        scene.render.border_min_y, scene.render.border_max_y = 1 - y1, 1 - y0
    bpy.ops.render.render(write_still=True)
    print("wrote", path, scene.render.resolution_x, scene.render.resolution_y)


core_px = 1.0 * RES
cx_, cy_, cw_, ch_ = CORE
tiles_meta = []
for ty in range(TILES[1]):
    for tx in range(TILES[0]):
        rect = (cx_ + cw_ / TILES[0] * tx, cy_ + ch_ / TILES[1] * ty, cw_ / TILES[0], ch_ / TILES[1])
        name = "world_%d_%d.jpg" % (tx, ty)
        if not os.environ.get("ONLY_BG"):
            render(rect, core_px, os.path.join(OUT, name))
        tiles_meta.append({"file": name, "rect": list(rect)})
pts.hide_render = True  # Geniş arka plan için ağaçlara gerek yok (çok küçük kalıyor)
scene.cycles.samples = max(8, SAMPLES // 2)
if os.environ.get("CROP"):
    sys.exit(0)
render(BG, 0.3 * min(1.0, RES * 2), os.path.join(OUT, "world_bg.jpg"))

MAP_META["tiles"] = tiles_meta
MAP_META["bg"] = BG
with open(os.path.join(ROOT, "data", "map.json"), "w") as f:
    json.dump(MAP_META, f, separators=(",", ":"))
print("MAP DONE")
