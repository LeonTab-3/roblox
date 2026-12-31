# Builds the camp's prop meshes (GLB) and the wet ground textures, plus a preview picture.
import json, math, random, struct
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

random.seed(4)

class Mesh:
    def __init__(s): s.v, s.n, s.f = [], [], []
    def add(s, verts, faces):
        # smooth normals within one piece
        verts = np.array(verts, float); normals = np.zeros_like(verts)
        for a, b, c in faces:
            n = np.cross(verts[b] - verts[a], verts[c] - verts[a])
            for i in (a, b, c): normals[i] += n
        length = np.linalg.norm(normals, axis=1, keepdims=True); normals /= np.where(length == 0, 1, length)
        base = len(s.v)
        s.v += list(verts); s.n += list(normals); s.f += [(a + base, b + base, c + base) for a, b, c in faces]

def tube(m, path, radii, sides=24, cap=True, bump=0.0, squash=1.0):
    """A round body along a path; radii per point."""
    path = [np.array(p, float) for p in path]; rings = []
    for i, p in enumerate(path):
        d = path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]; d /= np.linalg.norm(d)
        up = np.array((0, 0, 1.0)) if abs(d[2]) < .9 else np.array((1.0, 0, 0))
        x = np.cross(up, d); x /= np.linalg.norm(x); y = np.cross(d, x)
        rings.append([p + (x * math.cos(a) + y * math.sin(a) * squash) * radii[i] * (1 + random.uniform(-bump, bump)) for a in (k / sides * 2 * math.pi for k in range(sides))])
    verts = [v for r in rings for v in r]; faces = []
    for i in range(len(rings) - 1):
        for k in range(sides):
            a, b = i * sides + k, i * sides + (k + 1) % sides; c, d = a + sides, b + sides
            faces += [(a, b, c), (b, d, c)]
    m.add(verts, faces)
    if cap:
        for i, flip in ((0, True), (len(rings) - 1, False)):
            ring = rings[i] + [path[i]]
            m.add(ring, [((k + 1) % sides, k, sides) if flip else (k, (k + 1) % sides, sides) for k in range(sides)])

def lathe(m, profile, sides=32, at=(0, 0, 0)):
    """profile: (radius, height) pairs, turned around the upright axis."""
    for (r0, y0), (r1, y1) in zip(profile, profile[1:]):
        tube(m, [(at[0], at[1] + y0, at[2]), (at[0], at[1] + y1 + 1e-4, at[2])], [max(r0, .001), max(r1, .001)], sides, cap=False)

def blob(m, center, size, power=2.0, rows=18, sides=28, noise=0.0):
    """A superellipsoid: round at power 2, a soft box above."""
    s = lambda v: math.copysign(abs(v) ** (2 / power), v)
    verts = []
    for i in range(rows + 1):
        lat = -math.pi / 2 + math.pi * i / rows
        for k in range(sides):
            lon = k / sides * 2 * math.pi
            j = 1 + random.uniform(-noise, noise)
            verts.append((center[0] + size[0] / 2 * s(math.cos(lat)) * s(math.cos(lon)) * j,
                          center[1] + size[1] / 2 * s(math.sin(lat)) * j,
                          center[2] + size[2] / 2 * s(math.cos(lat)) * s(math.sin(lon)) * j))
    faces = []
    for i in range(rows):
        for k in range(sides):
            a, b = i * sides + k, i * sides + (k + 1) % sides; c, d = a + sides, b + sides
            faces += [(a, c, b), (b, c, d)]
    m.add(verts, faces)

def lantern():
    iron, glass = Mesh(), Mesh()
    lathe(iron, [(0, 0), (1.5, 0), (1.5, .35), (1.15, .5), (.95, 1.2), (.62, 1.7), (.7, 2), (.45, 2.3), (.36, 9), (.5, 9.3), (.36, 9.6), (.26, 15.6), (.5, 16), (.3, 16.5)])
    for side in (-1, 1):  # curled brackets
        tube(iron, [(side * (.3 + 1.4 * math.sin(t * 2.6) * (1 - t * .3)), 13.6 + t * 3 - .8 * math.cos(t * 5) * t, 0) for t in (i / 24 for i in range(25))], [.13 - .07 * i / 24 for i in range(25)], 12)
    lathe(iron, [(0, 16.4), (.9, 16.5), (1.05, 16.8)])
    for k in range(6):
        a = k / 6 * 2 * math.pi
        tube(iron, [(math.cos(a) * 1.0, 16.7, math.sin(a) * 1.0), (math.cos(a) * 1.35, 18.9, math.sin(a) * 1.35)], [.09, .09], 8)
    lathe(iron, [(1.45, 18.8), (1.85, 19), (1.2, 19.5), (.55, 20), (.3, 20.2), (.42, 20.5), (.2, 20.75), (0, 21.3)])
    lathe(glass, [(0, 16.8), (.85, 16.85), (1.18, 18.8), (0, 18.85)])
    return {"iron": iron, "glass": glass}

def car():
    body, dark, rubber = Mesh(), Mesh(), Mesh()
    blob(body, (0, 2.5, 0), (7.4, 2.4, 15), 5, 24, 48)
    blob(body, (0, 4.1, .9), (6.4, 2.9, 7.4), 3.4, 24, 48)
    blob(dark, (0, 4.45, .9), (6.55, 1.5, 6.2), 4, 14, 48)
    blob(dark, (0, 4.45, .9), (5.0, 1.55, 7.55), 4, 14, 48)
    for x in (-3.5, 3.5):
        for z in (-4.7, 4.7):
            tube(rubber, [(x - .65, 1.55, z), (x - .45, 1.55, z), (x + .45, 1.55, z), (x + .65, 1.55, z)], [1.25, 1.55, 1.55, 1.25], 32)
            tube(dark, [(x - .72, 1.55, z), (x + .72, 1.55, z)], [.7, .7], 20)
    for z in (-7.3, 7.3): blob(dark, (0, 1.8, z), (7.2, .9, .9), 4, 10, 24)
    return {"body": body, "dark": dark, "rubber": rubber}

def barrel():
    m, rings = Mesh(), Mesh()
    lathe(m, [(0, 0), (1.45, .05), (1.55, .25), (1.62, 1.3), (1.62, 2.7), (1.55, 3.75), (1.45, 4), (1.3, 3.9), (1.25, 3.2)], 40)
    for y in (.25, 1.35, 2.65, 3.82):
        tube(rings, [(math.cos(a) * 1.63, y, math.sin(a) * 1.63) for a in (i / 40 * 2 * math.pi for i in range(41))], [.11] * 41, 8, cap=False)
    return {"body": m, "rings": rings}

def deadtree():
    wood = Mesh()
    def branch(start, direction, length, radius, depth):
        p, d, path = np.array(start, float), np.array(direction, float), [np.array(start, float)]
        for _ in range(6):
            d = d + np.array([random.uniform(-.28, .28), random.uniform(-.08, .2), random.uniform(-.28, .28)]); d /= np.linalg.norm(d)
            p = p + d * length / 6; path.append(p)
        tube(wood, path, [radius * (1 - .55 * i / 6) for i in range(7)], 12 if depth > 1 else 8, bump=.12)
        if depth > 0:
            for i in range(3):
                j = random.randint(2, 6); side = np.array([random.uniform(-1, 1), random.uniform(.1, .9), random.uniform(-1, 1)])
                branch(path[j], side / np.linalg.norm(side), length * .6, radius * (1 - .55 * j / 6) * .7, depth - 1)
    branch((0, 0, 0), (0, 1, 0), 11, 1.15, 3)
    return {"wood": wood}

def sandbags():
    m = Mesh()
    for row in range(3):
        for i in range(4 - row % 2):
            blob(m, (i * 3 - 4.5 + (row % 2) * 1.5 + random.uniform(-.1, .1), .6 + row * .95, random.uniform(-.15, .15)), (3.15, 1.15, 1.9), 3.2, 10, 20, .03)
    return {"cloth": m}

def rock():
    m = Mesh(); blob(m, (0, 1.2, 0), (5, 3, 4.2), 2.3, 18, 30, .09); return {"stone": m}

def grave():
    m = Mesh()
    blob(m, (0, 1.6, 0), (2.6, 3.2, .7), 6, 16, 32, .012)
    tube(m, [(0, 3.0, -.35), (0, 3.0, .35)], [1.3, 1.3], 32)
    blob(m, (0, .2, .9), (2.8, .6, 2.4), 3, 10, 24, .08)
    return {"stone": m}

PROPS = {"lantern": lantern(), "car": car(), "barrel": barrel(), "deadtree": deadtree(), "sandbags": sandbags(), "rock": rock(), "grave": grave()}

def glb(name, parts):
    blob_, views, accessors, meshes, nodes = bytearray(), [], [], [], []
    def view(data, target):
        while len(blob_) % 4: blob_.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob_), "byteLength": len(data), "target": target}); blob_.extend(data); return len(views) - 1
    for key, m in parts.items():
        v, n, f = np.array(m.v, np.float32), np.array(m.n, np.float32), np.array(m.f, np.uint32)
        a = len(accessors)
        accessors += [{"bufferView": view(v.tobytes(), 34962), "componentType": 5126, "count": len(v), "type": "VEC3", "min": v.min(0).tolist(), "max": v.max(0).tolist()},
                      {"bufferView": view(n.tobytes(), 34962), "componentType": 5126, "count": len(n), "type": "VEC3"},
                      {"bufferView": view(f.tobytes(), 34963), "componentType": 5125, "count": f.size, "type": "SCALAR"}]
        meshes.append({"name": key, "primitives": [{"attributes": {"POSITION": a, "NORMAL": a + 1}, "indices": a + 2}]})
        nodes.append({"name": key, "mesh": len(meshes) - 1})
        assert len(f) < 20000, (name, key, len(f))
    j = json.dumps({"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": meshes, "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(blob_)}]}).encode()
    j += b" " * (-len(j) % 4); blob_.extend(b"\0" * (-len(blob_) % 4))
    with open(name + ".glb", "wb") as out:
        out.write(struct.pack("<4sII", b"glTF", 2, 28 + len(j) + len(blob_)) + struct.pack("<I4s", len(j), b"JSON") + j + struct.pack("<I4s", len(blob_), b"BIN\0") + bytes(blob_))
    # what the game needs to know: each piece's middle and size
    info = {k: {"tris": len(m.f), "center": [round(float(c), 2) for c in (np.min(m.v, 0) + np.max(m.v, 0)) / 2], "size": [round(float(c), 2) for c in np.max(m.v, 0) - np.min(m.v, 0)]} for k, m in parts.items()}
    return info

COLORS = {"iron": (70, 76, 92), "glass": (255, 200, 120), "body": (150, 62, 48), "dark": (44, 56, 74), "rubber": (30, 30, 34), "rings": (90, 90, 96), "wood": (96, 76, 62), "cloth": (146, 126, 90), "stone": (118, 122, 132)}

def preview():
    sheet = Image.new("RGB", (1600, 800), (24, 28, 40)); light = np.array((.4, .7, -.6)); light /= np.linalg.norm(light)
    yaw, pitch = .65, .32
    turn = np.array([[math.cos(yaw), 0, math.sin(yaw)], [0, 1, 0], [-math.sin(yaw), 0, math.cos(yaw)]])
    tilt = np.array([[1, 0, 0], [0, math.cos(pitch), math.sin(pitch)], [0, -math.sin(pitch), math.cos(pitch)]])
    for i, (name, parts) in enumerate(PROPS.items()):
        tris = []
        for key, m in parts.items():
            v = np.array(m.v) @ turn.T @ tilt.T; n = np.array(m.n) @ turn.T
            for f in m.f:
                shade = .28 + .72 * max(0, float(n[list(f)].mean(0) @ light))
                tris.append((v[list(f), 2].mean(), v[list(f)], tuple(int(c * shade) for c in COLORS[key])))
        pts = np.concatenate([t[1] for t in tris]); lo, hi = pts.min(0), pts.max(0); k = 360 / max(hi[0] - lo[0], hi[1] - lo[1])
        cell = Image.new("RGB", (400, 400), (24, 28, 40)); d = ImageDraw.Draw(cell)
        for _, v, c in sorted(tris, key=lambda t: -t[0]):
            d.polygon([(200 + (p[0] - (lo[0] + hi[0]) / 2) * k, 200 - (p[1] - (lo[1] + hi[1]) / 2) * k) for p in v], fill=c)
        sheet.paste(cell, ((i % 4) * 400, (i // 4) * 400))
    sheet.save("preview.png")

def ground(size=1024):
    rng = np.random.default_rng(3)
    def noise(cells):  # tiling value noise
        g = rng.random((cells, cells)); g = np.tile(g, (3, 3))
        big = Image.fromarray((g * 255).astype(np.uint8)).resize((size * 3, size * 3), Image.BICUBIC)
        return np.array(big, float)[size:2 * size, size:2 * size] / 255
    base = noise(6) * .5 + noise(14) * .3 + noise(40) * .2
    wet = np.clip((base - .53) * 9, 0, 1)  # puddles
    grain = noise(256) * .6 + noise(512) * .4
    color = (54 + grain * 62 + noise(24) * 14) * (1 - wet * .45)
    Image.fromarray(np.clip(np.dstack([color * .96, color, color * 1.1]), 0, 255).astype(np.uint8)).save("ground_color.png")
    height = grain * (1 - wet) * 2.4
    dx, dy = np.roll(height, -1, 1) - np.roll(height, 1, 1), np.roll(height, -1, 0) - np.roll(height, 1, 0)
    n = np.dstack([-dx, dy, np.ones_like(dx)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(((n * .5 + .5) * 255).astype(np.uint8)).save("ground_normal.png")
    Image.fromarray((np.clip(.62 - wet * .58 + (grain - .5) * .2, .03, 1) * 255).astype(np.uint8)).save("ground_rough.png")

info = {name: glb(name, parts) for name, parts in PROPS.items()}
json.dump(info, open("info.json", "w"))
ground(); preview()
print({k: sum(p["tris"] for p in v.values()) for k, v in info.items()})
