"""Torn ink meshes: a surface is eroded by streaky noise; what is left becomes flat-coloured patches with a ragged black ink sheet
between their two faces, so the black edge shows from every side. Needs numpy (Blender's own python has it).
Layers: Ink = black sheet, Paint = the colour, Veil = see-through. Light and dark strokes are vertex colours that multiply with the part's Color."""
import json, struct
import numpy as np
LAYERS = ("Veil", "Ink", "Paint")
PI, TAU = np.pi, 2 * np.pi
sat = lambda x: np.clip(x, 0., 1.)
def step(a, b, x): x = sat((x - a) / (b - a)); return x * x * (3 - 2 * x)
def out(x, k=3): return 1 - (1 - sat(x)) ** k
def unit(v): return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)

# ---------------------------------------------------------------- noise, about -1..1
_g = np.random.default_rng(7); _P = np.concatenate([_g.permutation(256)] * 3); _G = unit(_g.normal(size=(256, 3)))
def noise(x, y, z=0.):
    x, y, z = np.broadcast_arrays(np.asarray(x, float), y, z); xi, yi, zi = (np.floor(a).astype(int) for a in (x, y, z)); xf, yf, zf = x - xi, y - yi, z - zi
    f = lambda t: t * t * t * (t * (t * 6 - 15) + 10); u, v, w = f(xf), f(yf), f(zf); r = 0
    for i in (0, 1):
        for j in (0, 1):
            for k in (0, 1):
                g = _G[_P[_P[_P[(xi + i) & 255] + ((yi + j) & 255)] + ((zi + k) & 255)]]
                r = r + (u if i else 1 - u) * (v if j else 1 - v) * (w if k else 1 - w) * (g[..., 0] * (xf - i) + g[..., 1] * (yf - j) + g[..., 2] * (zf - k))
    return r * 1.7
def fbm(x, y, z=0., n=4, gain=.55): return sum(noise(x * 2 ** i + 17 * i, y * 2 ** i, np.asarray(z) * 2 ** i + 5 * i) * gain ** i for i in range(n))

DARK, MID = np.array([.17, .17, .42]), np.array([.60, .60, .84])                 # what the darkest and the middle strokes multiply the colour with
def shade(tone):                                                                  # 0 dark .. 1 full colour
    t = sat(tone)[..., None]; return np.where(t < .5, DARK + (MID - DARK) * t * 2, MID + (1 - MID) * (t * 2 - 1))

# ---------------------------------------------------------------- one frame
class Pose:
    def __init__(s): s.v, s.i, s.n = {k: [] for k in LAYERS}, {k: [] for k in LAYERS}, dict.fromkeys(LAYERS, 0)
    def put(s, layer, v, ix):
        if len(ix): s.v[layer].append(np.asarray(v, float)); s.i[layer].append(np.asarray(ix, int) + s.n[layer]); s.n[layer] += len(v)
    def area(s, layer, P, fields, run=3, tone=None):
        """The part of grid P (nu, nv, 3) where every field is >= 0. Whole cells stay quads, border cells are cut exactly along the zero line."""
        P = np.concatenate([P, shade(tone) if tone is not None else np.ones(P.shape)], -1)                       # position and colour travel together
        F = np.stack(fields, -1); c = np.stack([F[:-1, :-1], F[1:, :-1], F[1:, 1:], F[:-1, 1:]], 2)           # cell, corner, field
        full = (c >= 0).all((2, 3)); part = ~full & ~(c < 0).all(2).any(2); nu, nv = P.shape[:2]
        idx = np.arange(nu * nv).reshape(nu, nv); tris = []
        for j in range(nv - 1):                                                                              # neighbours along the flow are joined into one long quad
            i = 0; col = full[:, j]
            while i < nu - 1:
                if not col[i]: i += 1; continue
                k = i + 1
                while k < nu - 1 and col[k] and k - i < run: k += 1
                a, b, d, e = idx[i, j], idx[k, j], idx[k, j + 1], idx[i, j + 1]; tris += [(a, b, d), (a, d, e)]; i = k
        if tris:
            t = np.array(tris); used, inv = np.unique(t, return_inverse=True); s.put(layer, P.reshape(-1, 6)[used], inv.reshape(-1, 3))
        V, T = [], []
        for i, j in zip(*np.nonzero(part)):
            q = [np.concatenate([P[a, b], F[a, b]]) for a, b in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))]
            for poly in ([q[0], q[1], q[2]], [q[0], q[2], q[3]]):
                for f in range(6, 6 + F.shape[-1]):
                    new = []
                    for a, b in zip(poly, poly[1:] + poly[:1]):
                        if a[f] >= 0: new.append(a)
                        if (a[f] >= 0) != (b[f] >= 0): new.append(a + (b - a) * (a[f] / (a[f] - b[f])))
                    poly = new
                    if len(poly) < 3: break
                if len(poly) >= 3: k = len(V); V += [p[:6] for p in poly]; T += [(k, k + m, k + m + 1) for m in range(1, len(poly) - 1)]
        s.put(layer, V, T)
    def torn(s, P, mask, tone, ink, gap=.05, run=2, back=True, wash=None):
        """mask >= 0 is paint, mask + ink >= 0 is the black sheet between its two faces. tone 0..1 = dark..bright strokes."""
        du, dv = np.gradient(P, axis=0), np.gradient(P, axis=1); N = unit(np.cross(du, dv)) * gap
        s.area("Ink", P, [mask + ink], run + 1); s.area("Paint", P + N, [mask], run, tone)
        if back: s.area("Paint", P - N, [mask], run + 2, tone)
        if wash is not None: s.area("Veil", P, [np.minimum(mask + wash, (.90 - np.linspace(0, 1, len(P))[:, None]) * 5 + 1.6 * tone - 1), -.02 - mask - ink], 3, tone - .15)                   # thin see-through paint where neither lies
    def shard(s, at, along, normal, size, seed, long=1.6, ink=.2, n=18, bend=.22, tone=0., rough=1., back=True):
        """One plate that broke off: ragged outline, strokes along it, slightly bent, black between two painted faces. n = columns along it."""
        a = unit(np.asarray(along, float)); w = unit(np.cross(normal, a)); m = np.cross(a, w); X = np.linspace(-1, 1, n)
        full = (1 - np.abs(X + .25 * noise(seed * 2.7, .5, 1)) ** 2.6).clip(0) ** .55
        side = lambda sd: np.maximum(.10, full * (.78 + .55 * noise(X * 1.3 + sd, seed, 2) + rough * (.32 * noise(X * 4.2, sd + seed, 4) + .26 * noise(X * 9.5, seed, sd)))) * (full > .02)
        hi, lo = side(3.3), side(8.1)
        def face(rows, fat):
            q = np.linspace(-1, 1, rows); x = X[:, None] * (1 + .55 * fat) + rough * .20 * noise(q * 2.6 + seed, X[:, None] * .6, 7) * np.abs(X[:, None]) ** 3
            up = hi + fat * (.7 + 1.4 * np.abs(noise(X * 2 + seed, 1.5, 6))) + .5 * fat; dn = lo + fat * (.7 + 1.4 * np.abs(noise(X * 2, seed + 4.5, 6))) + .5 * fat; y = np.where(q > 0, q * up[:, None], q * dn[:, None])
            return np.asarray(at, float) + size * (x[..., None] * a * long + y[..., None] * w * .8 + np.broadcast_to(X[:, None] ** 2 * bend, x.shape)[..., None] * m), x, y
        P, x, y = face(2, ink); s.area("Ink", P, [np.ones(x.shape)], 1); g = (.035 * size + .012) * m; P, x, y = face(5 if n > 12 else 3, 0.)
        t = tone + .92 + .75 * noise(x * .5 + seed * 5, y * 1.8, seed) + .5 * noise(x * .9, y * 5.5 + seed, 1); one = [np.ones(x.shape)]
        s.area("Paint", P + g, one, 1, t)
        if back: s.area("Paint", P - g, one, 1, t)
    def done(s, layer): return (np.concatenate(s.v[layer]), np.concatenate(s.i[layer])) if s.v[layer] else (np.zeros((0, 6)), np.zeros((0, 3), int))

# ---------------------------------------------------------------- GLB, one mesh per pose and layer, named Model_01_Layer
def export(models, path):
    """models = {name: [Pose, ...]}. Writes path.glb and path.json (the layout for fight.py fixpack)."""
    data, table = bytearray(), {}; doc = dict(asset=dict(version="2.0"), scene=0, scenes=[dict(nodes=[])], nodes=[], meshes=[], accessors=[], bufferViews=[], buffers=[], materials=[dict(doubleSided=True, pbrMetallicRoughness=dict(metallicFactor=0))])
    def acc(a, comp, kind, **k):
        while len(data) % 4: data.append(0)
        o = len(data); data.extend(np.ascontiguousarray(a).tobytes()); doc["bufferViews"].append(dict(buffer=0, byteOffset=o, byteLength=len(data) - o)); doc["accessors"].append(dict(bufferView=len(doc["bufferViews"]) - 1, componentType=comp, count=a.shape[0], type=kind, **k)); return len(doc["accessors"]) - 1
    for name, poses in models.items():
        most = {}
        for f, p in enumerate(poses):
            for layer in LAYERS:
                v, ix = p.done(layer)
                if not len(ix): continue
                q, inv = np.unique(np.round(v, 4), axis=0, return_inverse=True); ix = inv.reshape(-1)[ix]; ix = ix[(ix[:, 0] != ix[:, 1]) & (ix[:, 1] != ix[:, 2]) & (ix[:, 0] != ix[:, 2])]
                if not len(ix): continue
                used, inv = np.unique(ix, return_inverse=True); q, ix = np.ascontiguousarray(q[used], "<f4"), inv.reshape(-1, 3); most[layer] = max(most.get(layer, 0), len(ix))
                if len(q) > 65535 or len(ix) > 20000: print("TOO HEAVY", "%s pose %d %s: %d triangles, Roblox takes 20000" % (name, f + 1, layer, len(ix)))
                key = "%s_%02d_%s" % (name, f + 1, layer); lo, hi = q[:, :3].min(0), q[:, :3].max(0); table[key] = [float(x) for x in (lo + hi) / 2] + [float(x) for x in hi - lo]
                doc["meshes"].append(dict(name=key, primitives=[dict(attributes=dict(POSITION=acc(q[:, :3], 5126, "VEC3", min=lo.tolist(), max=hi.tolist()), **(dict(COLOR_0=acc(np.concatenate([np.round(q[:, 3:] * 255), np.full((len(q), 1), 255)], 1).astype(np.uint8), 5121, "VEC4", normalized=True)) if layer != "Ink" else {})), indices=acc(ix.reshape(-1).astype("<u2"), 5123, "SCALAR"), material=0)]))
                doc["nodes"].append(dict(name=key, mesh=len(doc["meshes"]) - 1)); doc["scenes"][0]["nodes"].append(len(doc["nodes"]) - 1)
        print(name, len(poses), "poses, most triangles", most)
    while len(data) % 4: data.append(0)
    doc["buffers"].append(dict(byteLength=len(data))); j = json.dumps(doc, separators=(",", ":")).encode(); j += b" " * (-len(j) % 4)
    open(path + ".glb", "wb").write(struct.pack("<4s4I", b"glTF", 2, 28 + len(j) + len(data), len(j), 0x4E4F534A) + j + struct.pack("<2I", len(data), 0x004E4942) + data)
    json.dump(table, open(path + ".json", "w")); print(len(table), "meshes,", (28 + len(j) + len(data)) // 1024, "KB ->", path + ".glb")
