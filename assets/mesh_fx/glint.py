"""Glint: ten clean mesh flipbooks. 12 poses each, up to 4 layers per pose. Python 3 + Pillow.
Layers: Halo (soft glow, drawn see-through), Ink (dark), Edge (colour), Core (white-hot).
Halo, Ink and Edge are turned inside out and slightly bigger than the core, so with DoubleSided off they show
as a clean outline around the white core from every camera angle.
python glint.py OUTFOLDER     writes Glint.glb, Glint.json (the layout for fight.py fixpack) and preview/*.png."""
from math import pi, tau, sin, cos, sqrt
from pathlib import Path
import json, struct, sys
from PIL import Image, ImageDraw
if len(sys.argv) < 2: sys.exit("Name an output folder")
OUT = HERE = Path(sys.argv[1]).resolve(); (OUT / "preview").mkdir(parents=True, exist_ok=True)
N, LAYERS = 12, ("Halo", "Ink", "Edge", "Core")
sat = lambda x: max(0., min(1., x))
out3 = lambda x: 1 - (1 - sat(x)) ** 3
smooth = lambda x: sat(x) ** 2 * (3 - 2 * sat(x))
add = lambda p, q, k=1.: [a + b * k for a, b in zip(p, q)]
def unit(v):
    n = sqrt(sum(a * a for a in v)) or 1.; return [a / n for a in v]
def cross(a, b): return [a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0]]
def tilt(p, a, b, c=0.):
    x, y, z = p
    y, z = y*cos(a)-z*sin(a), y*sin(a)+z*cos(a)
    x, y = x*cos(b)-y*sin(b), x*sin(b)+y*cos(b)
    return [x*cos(c)+z*sin(c), y, z*cos(c)-x*sin(c)]

class Pose:
    def __init__(s): s.m = {k: ([], []) for k in LAYERS}
    def close(s, layer, start, solid=False):
        """Face the triangles added since `start` outward for the core (or solid shapes), inward for the outline layers."""
        v, ix = s.m[layer]; vol = 0
        for k in range(start, len(ix), 3):
            a, b, c = v[ix[k]], v[ix[k+1]], v[ix[k+2]]; vol += sum(x * y for x, y in zip(a, cross(b, c)))
        if (vol < 0) == (layer == "Core" or solid):
            for k in range(start, len(ix), 3): ix[k+1], ix[k+2] = ix[k+2], ix[k+1]
    def tube(s, layer, n, prof, along, sides=12, solid=False):
        """Round body along Z. prof(u) = radius, along(u) = z. Pointed at both ends."""
        v, ix = s.m[layer]; start = len(ix); rows = []
        for i in range(n + 1):
            u = i / n; r, z = prof(u), along(u)
            if i in (0, n): rows.append([len(v)] * sides); v.append([0, 0, z])
            else: rows.append([len(v) + k for k in range(sides)]); v += [[r * cos(k * tau / sides), r * sin(k * tau / sides), z] for k in range(sides)]
        for p, q in zip(rows, rows[1:]):
            for k in range(sides):
                a, b, c, d = p[k], p[(k+1) % sides], q[(k+1) % sides], q[k]
                if a != b: ix += [a, b, c]
                if c != d: ix += [a, c, d]
        s.close(layer, start, solid)
    def blade(s, layer, n, at, solid=False):
        """Closed four-sided blade. at(u) gives (outer side, inner side, half thickness vector); it comes to a point at both ends."""
        v, ix = s.m[layer]; rings, start = [], len(ix)
        for i in range(n + 1):
            a, b, th = at(i / n); mid = [(x + y) / 2 for x, y in zip(a, b)]
            if i in (0, n): rings.append([len(v)] * 4); v.append(mid)
            else: rings.append([len(v) + k for k in range(4)]); v += [a, add(mid, th), b, add(mid, th, -1)]
        for p, q in zip(rings, rings[1:]):
            for k in range(4):
                a, b, c, d = p[k], p[(k+1) % 4], q[(k+1) % 4], q[k]
                if a != b: ix += [a, b, c]
                if c != d: ix += [a, c, d]
        s.close(layer, start, solid)
    def needle(s, p, q, w, fat=.5, halo=3.2, core=.5):
        """Straight cut: white middle, coloured skin, glow around it. fat = where it is widest."""
        d = unit(add(q, p, -1)); u = unit(cross(d, [0, 1, 0] if abs(d[1]) < .9 else [1, 0, 0])); v = cross(d, u)
        def f(k, a, b):
            def at(x):
                x = a + (b - a) * x; y = x / fat if x < fat else (1 - x) / (1 - fat); r = w * k * max(0, y) ** .8
                c = add(p, add(q, p, -1), x); return add(c, u, r), add(c, u, -r), [z * r for z in v]
            return at
        if w < .012: return
        s.blade("Halo", 14, f(halo, 0, 1)); s.blade("Edge", 14, f(1, 0, 1)); s.blade("Core", 14, f(core, .05, .95))
    def crescent(s, pt, up, tail, head, W, lean=.68, ink=.3, thick=.16, n=30, halo=1.5):
        """pt(a, r) = point on the sweep, r = 0 on the outer edge and grows inward. Smooth, widest near the head."""
        if head - tail < .05 or W < .02: return
        def prof(u): return (u / lean) ** 1.15 if u < lean else max(0, (1 - u) / (1 - lean)) ** .6
        def f(r0, r1, th, a=0., b=1.):
            def at(u):
                u = a + (b - a) * u; g = tail + (head - tail) * u; k = W * prof(u)
                return pt(g, r0 * k), pt(g, r1 * k), [z * th * k for z in up(g)]
            return at
        s.blade("Halo", n, f(-.28 * halo, 1 + .28 * halo, thick * 1.9))
        if ink: s.blade("Ink", n, f(.5, 1 + ink, thick * 1.35, .06, .97))
        s.blade("Edge", n, f(0, .84, thick)); s.blade("Core", n, f(.09, .5, thick * .55, .08, .985))
    def thread(s, pt, up, tail, head, w, layer="Edge"):
        s.crescent(pt, up, tail, head, w, .5, 0, .5, 18, 1.) if layer == "Edge" else s.blade(layer, 18, lambda u: (pt(tail+(head-tail)*u, 0), pt(tail+(head-tail)*u, w*sin(pi*u)), [z*w*.4*sin(pi*u) for z in up(0)]))

def slash(p, t):            # one sword sweep. circle centre at the pivot, runs from -X to +X, bows toward +Z
    head, tail = -1.5 + 3.05 * out3(t * 2.6 + .25), -1.5 + 2.95 * smooth((t - .12) / .88)
    W = 1.75 * (1 - .75 * smooth((t - .35) / .65))
    def pt(a, r): return [(5.4 - r) * sin(a), 0, (5.4 - r) * cos(a)]
    p.crescent(pt, lambda a: [0, 1, 0], tail, head, W)
    for R, h, lag, w in ((5.95, .22, .10, .10), (3.55, -.25, .22, .085)):
        p.thread(lambda a, r: [(R - r) * sin(a), h, (R - r) * cos(a)], lambda a: [0, 1, 0], tail + lag * 2, head - lag * (1 + 2 * t), w * (1 - t) ** .5)

def line(p, t):             # a straight cut that is simply there, then closes. 16 long on X
    L = 8 * (.72 + .28 * out3(t * 4)); w = .42 * (1 - smooth((t - .1) / .9)) ** 1.3 * (1.25 if t < .12 else 1)
    p.needle([-L, 0, 0], [L, 0, 0], w, .5, halo=2.6)
    if .1 < t < .9:
        k = (1 - t) ** .7
        p.needle([-L * .2, .55, .1], [L * (.45 + .35 * t), .55, .1], .06 * k); p.needle([-L * (.35 + .35 * t), -.5, -.1], [L * .1, -.5, -.1], .05 * k)
        p.blade("Ink", 14, lambda u: ([(-1 + 2*u) * L * .7, -.2 - w * 1.2 * sin(pi*u), 0], [(-1 + 2*u) * L * .7, -.2 + w * .1, 0], [0, 0, .1 * sin(pi*u)]))

def ring(p, t):             # ground wave: three curling crescents and one thin circle. pivot on the floor
    R = .9 + 5.6 * out3(t * 1.25); W = 1.9 * (1 - smooth((t - .2) / .8)) + .02
    for j in range(3):
        a0 = j * tau / 3 + 1.1 * t
        def pt(a, r, a0=a0): q = R - r * .62; return [q * cos(a0 + a), .06 + max(0, W * .75 - r * .8) * (1 - .5 * t), q * sin(a0 + a)]
        p.crescent(pt, lambda a, a0=a0: [.5 * cos(a0 + a), .85, .5 * sin(a0 + a)], 0, 1.95 * (1 - .35 * t), W, .7, .22, .1, 24)
    q = R * 1.16
    p.thread(lambda a, r: [(q - r) * cos(a), .1, (q - r) * sin(a)], lambda a: [0, 1, 0], .4 + t, .4 + t + 4.6 * (1 - .5 * t), .13 * (1 - t) ** .6)

RAYS = [(.10, .25, 1.0), (2.2, .55, .86), (4.3, .42, .92), (1.2, 1.15, .62), (3.3, 1.25, .70), (5.4, 1.10, .58), (.5, 2.3, .42), (2.8, 2.45, .48), (4.9, 2.2, .4)]
def burst(p, t):            # contact star: nine clean rays, most of them forward along -Z, and one thin ring
    for a, s, l in RAYS:
        d = [sin(s) * cos(a), sin(s) * sin(a), -cos(s)]; L = 7.2 * l
        i, o = L * out3(t * 1.15 - .12), L * (.55 + .45 * out3(t * 3))
        if o - i > .25: p.needle([x * i * .9 for x in d], [x * o for x in d], (.30 if l > .8 else .2) * (1 - t) ** .6, .3, halo=2.4)
    if t < .4:
        r = 1.15 * (1 - t / .4) ** .6
        for axis in ([r, 0, 0], [0, r, 0]): p.needle([-1.6 * x for x in axis], [1.6 * x for x in axis], r * .5, halo=1.7)
    R = 1.2 + 2.9 * out3(t * 1.6)
    p.thread(lambda a, r: [(R - r) * cos(a), (R - r) * sin(a), -.6], lambda a: [0, 0, 1], .5 + t, .5 + t + 5.2 * (1 - .5 * t), .16 * (1 - t) ** .6)

def twister(p, t):          # wide smooth ribbons climbing a cone, with three tall flares from the base. pivot at the base, opens along +Y
    g = out3(t * 2.2 + .2); fade = 1 - smooth((t - .4) / .6)
    for j in range(3):
        a0, lift = j * tau / 3 + 5.2 * t, .5 * j + 3.2 * t * t
        def pt(a, r, a0=a0, lift=lift):
            u = a / 4.4; q = (.8 + 3.7 * max(0, u) ** 1.2) * g; return [q * cos(a0 + a), lift + 6.6 * u * g - r, q * sin(a0 + a)]
        p.crescent(pt, lambda a, a0=a0: [cos(a0 + a), 0, sin(a0 + a)], 4.1 * smooth((t - .3) / .7), 4.4, 1.35 * fade + .02, .66, .3, .1, 34)
    for a, h, w in ((.4, 8.5, .42), (2.6, 6.4, .34), (4.6, 5.0, .3)):
        k = 1 - smooth((t - .08) / .62); H = h * out3(t * 3.5 + .2)
        if k > .05: p.needle([.5 * cos(a), H * .75 * (1 - k), .5 * sin(a)], [1.5 * cos(a), H, 1.5 * sin(a)], w * k, .22, halo=2.2)

def gather(p, t):           # thin arcs close in on a point, then a four-point glint
    c = sat(t / .72); R = 4.6 * (1 - c ** 1.7) + .25
    if t < .8:
        for j in range(5):
            a0, x, z = j * 1.9 + 6 * t, .5 + j * .63, j * 1.1
            p.crescent(lambda a, r, a0=a0, x=x, z=z: tilt([(R - r) * cos(a0 + a), 0, (R - r) * sin(a0 + a)], x, z), lambda a, x=x, z=z: tilt([0, 1, 0], x, z), 0, 2.3 - .8 * c, .34 * sin(pi * sat(.15 + .8 * c)) , .75, .25 if j % 2 else 0, .3, 20)
    k = sat((t - .6) / .15) * (1 - sat((t - .8) / .3)); s0 = .2 + .25 * c
    for d, l in (([0, 1, 0], 4.4), ([1, 0, 0], 3.0), ([0, 0, 1], 3.0)):
        L = max(l * k, s0); p.needle([-x * L for x in d], [x * L for x in d], .10 + .32 * k, halo=2.4)

def orb(p, t):              # flying magic bolt. moves toward +Z, loops
    b = 1 + .08 * sin(tau * t)
    for layer, r in (("Halo", 1.75), ("Edge", 1.12), ("Core", .8)): p.tube(layer, 10, lambda u, r=r: r * b * sin(pi * u), lambda u, r=r: -r * b * cos(pi * u) * (1.25 if u < .5 else 1))
    for j in range(2):
        a0 = tau * t + j * pi
        p.crescent(lambda a, r, a0=a0: [(1.75 - r) * cos(a0 + a), (1.75 - r) * sin(a0 + a), .5 - a * .75], lambda a: [0, 0, 1], 0, 2.6, .42, .3, 0, .3, 18)
    for j in range(3):
        a = j * tau / 3 - tau * t; L = 5.2 + 1.4 * sin(tau * t + j * 2.1)
        p.needle([.75 * cos(a), .75 * sin(a), -.2], [.3 * cos(a + 1), .3 * sin(a + 1), -L], .24, .15, 2.2)

def sigil(p, t):            # spell circle, flat in XZ, radius 5. draws itself, holds, then thins out while it opens
    g, end = out3(t / .3), smooth((t - .74) / .26); k = (1 - end) ** .7 + .03; S = 1 + .22 * end
    def stroke(f, w, n, layer, up=.05):
        def at(u):
            a, b = f(u), f(min(1, u + .01)) if u < .99 else None
            d = unit(add(b, a, -1)) if b else unit(add(a, f(.98), -1)); side = cross(d, [0, 1, 0]); q = w * k * min(1, 9 * u, 9 * (1 - u))
            return add(a, side, q), add(a, side, -q), [0, up * min(1, 9 * u, 9 * (1 - u)), 0]
        p.blade(layer, n, at, True)
    def circle(R, w, layer, start=0., part=1., c=(0, 0), n=40):
        for h in (0, 1): stroke(lambda u: [S * (c[0] + R * cos(start + (h + u * 1.03 * part) * pi)), 0, S * (c[1] + R * sin(start + (h + u * 1.03 * part) * pi))], w, n, layer)
    circle(5, .13, "Core", 0, g); circle(4.45, .06, "Edge", 1.2, g); circle(2.25, .08, "Edge", 2.2, g)
    for tri in range(2):
        c = [[4.45 * cos(tri * pi / 3 + j * tau / 3), 4.45 * sin(tri * pi / 3 + j * tau / 3)] for j in range(3)]
        for j in range(3):
            a, b = c[j], c[(j + 1) % 3]; stroke(lambda u: [S * (a[0] + (b[0] - a[0]) * u * g), 0, S * (a[1] + (b[1] - a[1]) * u * g)], .075, 14, "Core" if tri else "Edge")
    if t > .16:
        q = out3((t - .16) / .2)
        for j in range(6): circle(.5 * q, .06, "Core", 0, 1, (4.45 * cos(j * pi / 3), 4.45 * sin(j * pi / 3)), 10)
        for j in range(12):
            a = (j + .5) * tau / 12; stroke(lambda u: [S * cos(a) * (5.25 + .55 * q * u), 0, S * sin(a) * (5.25 + .55 * q * u)], .09, 6, "Edge")

def beam(p, t):             # 30 long from the pivot along +Z. a thread of light, full blast, then it closes
    k = (.12 if t < .06 else out3((t - .06) / .16)) * (1 - smooth((t - .74) / .26)); L = 30
    if k < .03: k = .03
    wave = lambda u: 1 + .10 * sin(u * 26 - t * 40) + .06 * sin(u * 47 - t * 63)
    shape = lambda u: (min(1, u / .05) ** .6) * (min(1, (1 - u) / .045) ** .5) * wave(u)
    for layer, r in (("Halo", 2.3), ("Edge", 1.45), ("Core", 1.02)): p.tube(layer, 46, lambda u, r=r: r * k * shape(u), lambda u: L * u, 12)
    for j in range(2):
        def pt(a, r, j=j):
            u = a / 16; R = (2.1 + .5 * sin(u * 9 + j)) * k; q = a + j * pi - t * 22; return [(R - r * .2) * cos(q), (R - r * .2) * sin(q), 1.2 + u * (L - 3) - r]
        p.crescent(pt, lambda a: [cos(a), sin(a), 0], 0, 16, .42 * k, .5, 0, .2, 64, 1)

SPIRES = [(0, 0, 7.4, .95), (.4, 1.9, 5.2, .72), (1.7, 2.1, 4.3, .64), (2.7, 1.8, 5.6, .74), (3.9, 2.2, 3.9, .6), (5.1, 1.9, 4.9, .68), (.95, 3.7, 2.6, .46), (2.2, 3.8, 2.3, .42), (3.3, 3.6, 2.9, .46), (4.5, 3.8, 2.2, .42), (5.7, 3.7, 2.7, .46)]
def spire(p, t):            # crystals burst out of the floor and shatter upward. pivot on the floor
    for j, (a, r, h, w) in enumerate(SPIRES):
        g = out3((t - .02 * (r > 1) - .04 * (r > 3)) * 7) * (1.08 if t < .3 else 1); e = smooth((t - .62) / .38)
        if g <= 0: continue
        d = unit([.42 * r / 2 * cos(a), 1, .42 * r / 2 * sin(a)]); o = [r * cos(a), -.5, r * sin(a)]; q = w * (1 - e)
        if q < .04: continue
        p.needle(add(o, d, h * g * .75 * e), add(o, d, h * g), q, .3 if e < .05 else .5, 1.7, .74)

# name, shape, seconds, preview yaw, pitch, zoom, floor shift
SPEC = [("Slash", slash, .24, .5, .55, 17, 0), ("Line", line, .22, .35, .25, 14, 0), ("Ring", ring, .32, .4, .42, 17, 0), ("Burst", burst, .22, .9, .25, 16, 0), ("Twister", twister, .40, .4, .2, 16, 4), ("Gather", gather, .36, .4, .3, 22, 0),
    ("Orb", orb, .3, 1.1, .3, 26, 0), ("Sigil", sigil, 1, .4, .75, 20, 0), ("Beam", beam, .7, 1.2, .25, 11, 0), ("Spire", spire, .6, .4, .25, 18, 3)]

def normals(v, ix):         # only the moon is shaded by the light, everything else glows
    n = [[0., 0., 0.] for _ in v]
    for k in range(0, len(ix), 3):
        a, b, c = ix[k:k+3]; f = cross(add(v[b], v[a], -1), add(v[c], v[a], -1))
        for i in (a, b, c): n[i] = add(n[i], f)
    return [unit(x) if any(x) else [0., 1., 0.] for x in n]
def main(SPEC=None, pack="Glint", layout="Glint.json"):
    SPEC = SPEC or globals()["SPEC"]
    data, doc = bytearray(), dict(asset=dict(version="2.0"), scene=0, scenes=[dict(nodes=[])], nodes=[], meshes=[], accessors=[], bufferViews=[], buffers=[], materials=[dict(doubleSided=True, pbrMetallicRoughness=dict(metallicFactor=0))])
    def acc(seq, fmt, comp, kind, **k):
        while len(data) % 4: data.append(0)
        o = len(data); flat = [x for p in seq for x in p] if kind == "VEC3" else seq
        data.extend(struct.pack("<%d%s" % (len(flat), fmt), *flat)); doc["bufferViews"].append(dict(buffer=0, byteOffset=o, byteLength=len(data) - o))
        doc["accessors"].append(dict(bufferView=len(doc["bufferViews"]) - 1, componentType=comp, count=len(seq), type=kind, **k)); return len(doc["accessors"]) - 1
    table = {}
    for name, shape, *rest in SPEC:
        strip, tris, N = [], [], (rest[5] if len(rest) > 5 else 12)      # poses
        for f in range(N):
            p = Pose(); shape(p, (f + .5) / N); strip.append(p); tris.append(sum(len(i) for _, i in p.m.values()) // 3)
            for layer in LAYERS:
                v, ix = p.m[layer]
                if not ix: continue
                key = "%s_%02d_%s" % (name, f + 1, layer); lo, hi = [min(c) for c in zip(*v)], [max(c) for c in zip(*v)]
                table[key] = [(a + b) / 2 for a, b in zip(lo, hi)] + [b - a for a, b in zip(lo, hi)]
                doc["meshes"].append(dict(name=key, primitives=[dict(attributes=dict(POSITION=acc(v, "f", 5126, "VEC3", min=lo, max=hi), **(dict(NORMAL=acc(normals(v, ix), "f", 5126, "VEC3")) if name.startswith("Moon") else {})), indices=acc(ix, "H", 5123, "SCALAR"), material=0)]))
                doc["nodes"].append(dict(name=key, mesh=len(doc["meshes"]) - 1)); doc["scenes"][0]["nodes"].append(len(doc["nodes"]) - 1)
        preview(name, strip, SPEC); print(name, "triangles per pose", min(tris), "to", max(tris))
    while len(data) % 4: data.append(0)
    doc["buffers"].append(dict(byteLength=len(data))); j = json.dumps(doc, separators=(",", ":")).encode(); j += b" " * (-len(j) % 4)
    (OUT / (pack + ".glb")).write_bytes(struct.pack("<4s4I", b"glTF", 2, 28 + len(j) + len(data), len(j), 0x4E4F534A) + j + struct.pack("<2I", len(data), 0x004E4942) + data)
    (HERE / layout).write_text(json.dumps(table)); print(len(doc["meshes"]), "meshes,", (OUT / (pack + ".glb")).stat().st_size // 1024, "KB")

COL = dict(Halo=(255, 170, 0, 70), Ink=(12, 10, 8, 255), Edge=(255, 176, 0, 255), Core=(255, 250, 225, 255))
def preview(name, poses, SPEC):
    yaw, pitch, zoom, shift = next(s for s in SPEC if s[0] == name)[3:7]; S = 300; n = len(poses); pick = [0, 1, 3, 5, 7, 9] if n == 12 else [min(k, n - 1) for k in range(6)]
    sheet = Image.new("RGB", (S * len(pick), S), "#7f95ab")
    for n, f in enumerate(pick):
        img = Image.new("RGBA", (S * 2, S * 2), (112, 134, 158, 255)); polys = []
        for layer in LAYERS:
            v, ix = poses[f].m[layer]; q = []
            for x, y, z in v:
                y -= shift; x, z = cos(yaw)*x + sin(yaw)*z, cos(yaw)*z - sin(yaw)*x; y, z = cos(pitch)*y - sin(pitch)*z, sin(pitch)*y + cos(pitch)*z
                k = zoom * 2 * 30 / (30 - z); q.append((S + k * x, S - k * y, z))
            polys += [(layer == "Halo", sum(q[i][2] for i in ix[k:k+3]) / 3, layer, [q[i][:2] for i in ix[k:k+3]]) for k in range(0, len(ix), 3) if (q[ix[k+1]][0]-q[ix[k]][0])*(q[ix[k+2]][1]-q[ix[k]][1])-(q[ix[k+1]][1]-q[ix[k]][1])*(q[ix[k+2]][0]-q[ix[k]][0]) < 0]
        d = ImageDraw.Draw(img); halo = Image.new("L", img.size, 0); hd = ImageDraw.Draw(halo)
        for h, z, layer, tri in polys:
            if h: hd.polygon(tri, fill=70)
        img.paste(Image.new("RGBA", img.size, COL["Edge"]), (0, 0), halo)
        for h, z, layer, tri in sorted((p for p in polys if not p[0]), key=lambda p: p[1]): d.polygon(tri, fill=COL[layer])
        sheet.paste(img.convert("RGB").resize((S, S), Image.LANCZOS), (n * S, 0))
    sheet.save(HERE / "preview" / (name + ".png"))
def contact(SPEC, out):
    ims = [Image.open(HERE / "preview" / (q[0] + ".png")) for q in SPEC]; w, h = ims[0].size; rows = (len(ims) + 1) // 2
    sheet = Image.new("RGB", (w * 2, h * rows)); [sheet.paste(im, (w * (k // rows), h * (k % rows))) for k, im in enumerate(ims)]; sheet.resize((w, h * rows // 2), Image.LANCZOS).save(HERE / "preview" / out)
if __name__ == "__main__": main(); contact(SPEC, "All.png")
