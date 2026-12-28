"""Arcana: the final battle's own meshes. Layered magic seals, a falling moon in two halves, wings, aura, blast, sword wave, floor cracks.
Same layers as Glint (Halo, Ink, Edge, Core). A seal is several groups that share one centre, so each can turn at its own speed.
Seal groups have 6 poses that draw the lines on. python arcana.py [folder for Arcana.glb]"""
from glint import *
import random
flat = [0, 1, 0]
polar = lambda r, a: [r * sin(a), 0, r * cos(a)]
TH = dict(Core=.055, Edge=.045, Ink=.022, Halo=.012)        # the white sits proud of the ink on both faces

def stroke(p, layer, f, w, n=10, taper=9., cap=0.):
    """Flat line along f(u) in the XZ plane."""
    def at(u):
        a, b = f(max(0, u - .01)), f(min(1, u + .01)); side = cross(unit(add(b, a, -1)), flat); k = max(cap, min(1, taper * u, taper * (1 - u)) if taper else 1); c = f(u)
        return add(c, side, w * k), add(c, side, -w * k), [0, TH[layer] * min(1, 9 * u + .05, 9 * (1 - u) + .05), 0]
    p.blade(layer, n, at, True)
def inked(p, layer, f, w, n=10, ink=.075, **k): stroke(p, layer, f, w, n, **k); stroke(p, "Ink", f, w + ink, n, **k)
def arc(R, a0, a1, c=(0, 0)): return lambda u: [c[0] + R * sin(a0 + (a1 - a0) * u), 0, c[1] + R * cos(a0 + (a1 - a0) * u)]
def circle(p, layer, R, w, g=1., a=0., c=(0, 0), n=44, ink=0.):
    for h in (0, 1):
        f = arc(R, a + h * pi, a + h * pi + pi * g * (1 + 2.6 / n if g > .98 else 1), c); stroke(p, layer, f, w, n, taper=0 if g > .98 else 6)
        if ink: stroke(p, "Ink", f, w + ink, n, taper=0 if g > .98 else 6)
def seg(a, b): return lambda u: add(a, add(b, a, -1), u)
def fill(p, layer, f, g, n=14, th=None):
    """Solid flat shape between two curves."""
    t = th or TH[layer]; p.blade(layer, n, lambda u: (f(u), g(u), [0, t, 0]), True)
def gem(p, layer, c, along, l, w):
    s = cross(unit(along), flat); d = unit(along); a, b = add(c, d, -l), add(c, d, l); prof = lambda u: 1 - abs(2 * u - 1)
    fill(p, layer, lambda u: add(add(a, add(b, a, -1), u), s, w * prof(u)), lambda u: add(add(a, add(b, a, -1), u), s, -w * prof(u)), 8)

# ---- original moon script: eight signs made of one stem, bowls and cuts. each stroke is a line (x0,y0,x1,y1) or an arc (cx,cy,r,from,to)
SIGNS = [[(-.3, -1, -.3, 1), (-.3, .1, .62, .0, pi)], [(0, -1, 0, 1), (-.5, .45, .5, .45), (-.3, -.35, .3, -.35)], [(0, 0, .72, .6, 5.6), (0, -.1, 0, .1)],
    [(-.5, -1, 0, 1), (0, 1, .5, -1), (-.25, -.1, .25, -.1)], [(0, -1, 0, .2), (0, .55, .42, 0, tau)], [(-.45, 1, .45, .2), (.45, .2, -.45, -.4), (-.45, -.4, .45, -1)],
    [(.3, -1, .3, 1), (.3, -.3, .6, pi, tau)], [(0, -1, 0, 1), (0, .3, .55, 1.2, 5.1)]]
def runes(p, t):            # seven phrases of four signs, a lozenge between phrases
    slots = 35; show = int(round(slots * (t + 1 / 12)))
    for i in range(show):
        a = i * tau / slots; r, side = polar(1, a), polar(1, a + pi / 2)
        at = lambda x, y: [r[k] * (4.45 + .20 * y) + side[k] * .24 * x for k in range(3)]
        if i % 5 == 0: gem(p, "Core", at(0, 0), r, .21, .10); continue
        for s in SIGNS[(i * 3 + i // 5) % 8]:
            if len(s) == 4: stroke(p, "Core", seg(at(s[0], s[1]), at(s[2], s[3])), .034, 3, 0)
            else: stroke(p, "Core", lambda u, s=s: at(s[0] + s[2] * sin(s[3] + (s[4] - s[3]) * u), s[1] + s[2] * cos(s[3] + (s[4] - s[3]) * u)), .034, 9, 0)
def rim(p, t):              # two rails that hold the script, fine teeth inside
    g = min(1, t + 1 / 12); circle(p, "Core", 5, .10, g, ink=.09); circle(p, "Core", 4.8, .028, g, .8); circle(p, "Core", 4.1, .05, g, 2.2, ink=.06)
    for i in range(int(70 * g)):
        if i % 10: a = i * tau / 70; stroke(p, "Edge", seg(polar(4.02, a), polar(3.88 if i % 5 else 3.78, a)), .022, 2, 0)
STAR, SR = 3.18, .50
def web(p, t):              # seven-point star that stops at seven stations; each station is one phase of the moon
    g = min(1, t + 1 / 12); pts = [polar(STAR, i * tau / 7) for i in range(7)]
    for k, w, layer in ((2, .055, "Core"), (1, .036, "Edge")):
        for i in range(7):
            a, b = pts[i], pts[(i + k) % 7]; d = unit(add(b, a, -1)); a, b = add(a, d, SR + .07), add(b, d, -SR - .07); inked(p, layer, seg(a, add(a, add(b, a, -1), g)), w, 6, .05, taper=0)
    for i in range(7):
        s = sat(g * 1.6 - i * .08)
        if s < .1: continue
        c = pts[i]; cc = (c[0], c[2]); circle(p, "Core", SR * s, .045, 1, 0, cc, 14, .05); r = .33 * s; q = i / 3 if i <= 3 else (7 - i) / 3 - .17     # 0 new, 1 full
        A, side = unit(c), cross(unit(c), flat); sg = 1 if i <= 3 else -1
        pt = lambda x, y: add(add(c, side, x * r * sg), A, y * r)
        if q > .05: fill(p, "Core", lambda u: pt(sin(pi * u), cos(pi * u)), lambda u: pt((1 - 2 * q) * sin(pi * u), cos(pi * u)), 10)
        else: circle(p, "Edge", .2 * s, .03, 1, 0, cc, 10)
def eye(p, t):              # the staff's own sign: a lying crescent with the crystal above it
    g = min(1, t + 1 / 12); circle(p, "Core", 1.85, .06, g, ink=.06); circle(p, "Edge", 1.66, .03, g, 1.)
    b = 2.35 * g
    fill(p, "Core", lambda u: [1.22 * sin(b * (2*u-1)), 0, -.12 - 1.22 * cos(b * (2*u-1))], lambda u: [1.03 * sin(b * (2*u-1)) * .97, 0, .20 - 1.05 * cos(b * (2*u-1))] if 0 < u < 1 else [1.22 * sin(b * (2*u-1)), 0, -.12 - 1.22 * cos(b * (2*u-1))], 26)
    fill(p, "Ink", lambda u: [1.32 * sin(b * (2*u-1)), 0, -.12 - 1.32 * cos(b * (2*u-1))], lambda u: [.94 * sin(b * (2*u-1)), 0, .22 - .96 * cos(b * (2*u-1))], 26)
    if g > .5: k = sat(g * 2 - 1); gem(p, "Core", [0, 0, .28], [0, 0, 1], .72 * k, .24 * k); gem(p, "Ink", [0, 0, .28], [0, 0, 1], .86 * k, .33 * k)
    for i in range(int(28 * g)): a = i * tau / 28; stroke(p, "Edge", seg(polar(1.93, a), polar(2.03 + .12 * (i % 2 == 0), a)), .028, 2, 0)
def crown(p, t):            # broken outer rail with moon-tooth spikes. turns against the script
    g = min(1, t + 1 / 12)
    for i in range(7):
        a = i * tau / 7; h = .30 * g; inked(p, "Edge", arc(5.45, a - h, a + h), .055, 12, .06); k = sat(g * 1.5 - .4)
        if k > .1:
            l, r, top = polar(5.56, a - .055 * k), polar(5.56, a + .055 * k), polar(5.56 + 1.25 * k, a)
            for layer, grow in (("Core", 0), ("Ink", .07)): fill(p, layer, lambda u: add(add(l, unit(l), -grow * .3), add(add(top, unit(top), grow * 2), l, -1), u), lambda u: add(add(r, unit(r), -grow * .3), add(add(top, unit(top), grow * 2), r, -1), u) if u < 1 else add(top, unit(top), grow * 2), 5)
            gem(p, "Core", polar(5.62, a + pi / 7), polar(1, a), .20 * k, .085 * k)
def glow(p, t):             # soft light behind the main rails
    g = min(1, t + 1 / 12)
    for R, w in ((5, .55), (4.45, .42), (1.85, .32)): circle(p, "Halo", R, w, g)

# ---- the swordsman's crest: honeycomb, six drawn blades, a stinger
def hexagon(p, layer, R, w, g, a=0., ink=.06):
    q = [polar(R, a + i * tau / 6) for i in range(6)]
    for i in range(6): inked(p, layer, seg(q[i], add(q[i], add(q[(i + 1) % 6], q[i], -1), g * 1.01)), w, 5, ink, taper=0)
def comb(p, t):
    g = min(1, t + 1 / 12); hexagon(p, "Core", 5, .10, g); hexagon(p, "Edge", 4.6, .035, g); hexagon(p, "Edge", 2.0, .05, g, pi / 6)
    for i in range(6):
        k = sat(g * 1.5 - .3)
        if k > .1:
            c = polar(5, i * tau / 6); q = [add(c, polar(.62 * k, j * tau / 6)) for j in range(7)]
            for j in range(6): inked(p, "Core", seg(q[j], q[j + 1]), .05, 3, .05, taper=0)
            gem(p, "Core", c, c, .30 * k, .15 * k)
def blades(p, t):           # six curved swords, tips outward, all leaning the same way
    g = min(1, t + 1 / 12)
    for i in range(6):
        a = i * tau / 6 + pi / 6
        def edge(o, a=a): return lambda u: polar(1.2 + 3.0 * g * u, a + .50 * (g * u) ** 1.6 + o * (1 - u ** 3) / (1.2 + 3 * g * u))
        fill(p, "Core", edge(.17), edge(-.04), 14); fill(p, "Ink", edge(.27), edge(-.16), 14); c = polar(1.22, a); s = unit(cross(c, flat)); inked(p, "Edge", seg(add(c, s, -.36), add(c, s, .36)), .06, 3, .05, taper=0)
def sting(p, t):
    g = min(1, t + 1 / 12)
    hexagon(p, "Core", .95 * g, .06, 1); gem(p, "Core", [0, 0, 0], [0, 0, 1], .72 * g, .2 * g); gem(p, "Core", [0, 0, .05], [1, 0, 0], .42 * g, .12 * g)

# ---- power and impact
def fang(p, t):             # sword wave that flies toward +Z, loops
    b = .06 * sin(tau * t)
    for R, W, h in ((5.2, 1.75 + b, 0), (4.0, .5, .35), (3.9, .42, -.35)):
        p.crescent(lambda a, r, R=R, h=h: [(R - r * .35) * sin(a), h, (R - r) * cos(a) - 2.2], lambda a: [0, 1, 0], -1.35, 1.35, W, .5, .35 if h == 0 else 0, .2, 34)
    for j in range(4):
        a = -1.0 + .66 * j; L = 3 + 1.6 * sin(tau * t + j * 1.7); q = [4.4 * sin(a), .2 * (-1) ** j, 3.2 * cos(a) - 2.4]; p.needle(q, add(q, [0, 0, -L]), .17, .2, 2)
def aura(p, t):             # flames climbing around a body. pivot at the feet, loops
    for j in range(8):
        u0 = (t + j * .618) % 1; k = sin(pi * u0) ** .8; f = j * tau / 8 + .4 * sin(j * 7); H = 3.0 + 1.6 * ((j * .37) % 1); y0 = 3.4 * u0 ** 1.5
        def pt(a, r, f=f, y0=y0, H=H): q = 1.75 - .75 * a ** 1.4 + .25 * sin(a * 4 + tau * t + f); g = f + .55 * a; return [q * cos(g) + r * sin(g), y0 + H * a, q * sin(g) - r * cos(g)]
        p.crescent(pt, lambda a, f=f: [cos(f + .55 * a), 0, sin(f + .55 * a)], 0, 1, .95 * k, .30, .28, .14, 12)
def blast(p, t):            # a ball of light that tears open into curling shells and long rays. pivot in the middle
    R = 1.2 + 5.4 * out3(t * 2.4); k = 1 - smooth((t - .18) / .32)
    if k > .04:
        for layer, m in (("Halo", 1.4), ("Edge", 1.10), ("Core", 1.0)): p.tube(layer, 12, lambda u, m=m: R * k * m * sin(pi * u), lambda u, m=m: -R * k * m * cos(pi * u), 16)
    if t > .16:
        W = 2.2 * (1 - smooth((t - .3) / .7)); Q = R * (1 + .22 * t)
        for j in range(6):
            x, z, a0 = .5 + j * 1.05, j * .9, j * 1.7 + 1.4 * t
            p.crescent(lambda a, r, a0=a0, x=x, z=z: tilt([(Q - r * .55) * cos(a0 + a), r * .55, (Q - r * .55) * sin(a0 + a)], x, z), lambda a, a0=a0, x=x, z=z: tilt([.5 * cos(a0 + a), .85, .5 * sin(a0 + a)], x, z), 0, 2.1 * (1 - .4 * t), W, .7, .25, .12, 20)
    for j in range(10):
        a, s = j * 2.4, 1 - 2 * (j + .5) / 10; c = sqrt(1 - s * s); d = [c * cos(a), s, c * sin(a)]; L = 13 * (.6 + .4 * ((j * .618) % 1)); i, o = L * out3(t * 1.1 - .1), L * (.45 + .55 * out3(t * 3))
        if o - i > .4: p.needle([x * i * .92 for x in d], [x * o for x in d], .50 * (1 - t) ** .6, .3, 2.2)
def wing(p, t):             # four hornet wings. pivot between the shoulders, back is +Z. loops
    fl = sin(tau * t * 2)
    for side in (-1, 1):
        for L, up, W, lag in ((8.4, .62, 1.75, 0), (6.0, -.12, 1.25, .8)):
            sweep_ = .62 + .26 * sin(tau * t * 2 + lag)
            def pt(a, r, side=side, L=L, up=up, s=sweep_): e = up + .22 * a - .10; x = L * a; return [side * (.35 + x * cos(e) * cos(s)) , x * sin(e) - r * .95, .55 + x * cos(e) * sin(s) + .1 * r]
            n = lambda a, side=side, s=sweep_: [-side * sin(s), 0, cos(s)]
            p.crescent(pt, n, .03, 1, W, .62, .22, .05, 22, 1.2)
            for q in (.35, .6, .82): b = pt(q, W * .1); c = pt(q - .12, W * (.95 if q < .8 else .7)); p.blade("Ink", 4, lambda u, b=b, c=c: (add(add(b, add(c, b, -1), u), [0, .05 * sin(pi * u) + .01, 0]), add(add(b, add(c, b, -1), u), [0, -.05 * sin(pi * u) - .01, 0]), [z * .14 for z in n(0)]), True)
def crack(p, t):            # split floor: black fissures with light down inside. radius about 9
    rng = random.Random(5)
    def branch(o, a, L, w, depth):
        q = [o]
        for i in range(5): a += rng.uniform(-.45, .45); q.append(add(q[-1], polar(L / 5 * rng.uniform(.7, 1.3), a)))
        def path(u): u = min(.9999, u) * 5; i = int(u); return add(q[i], add(q[i + 1], q[i], -1), u - i)
        def lay(layer, k, y):
            def at(u): c = add(path(u), [0, y, 0]); s = polar(1, a + pi / 2); z = w * k * (1 - u) ** .7 + .01; return add(c, s, z), add(c, s, -z), [0, .02 if layer == "Ink" else .035, 0]
            p.blade(layer, 10, at, True)
        lay("Ink", 1, .02); lay("Edge", .42, .03)
        if depth: branch(q[2], a + .8 * rng.choice((-1, 1)), L * .5, w * .55, depth - 1); branch(q[3], a - .6, L * .35, w * .4, 0)
    for i in range(9): branch(polar(.6, i * tau / 9), i * tau / 9 + rng.uniform(-.15, .15), rng.uniform(5.5, 9), .34, 1)

# ---- the moon: radius 1, cut along the plane x = 0. halves L (-X) and R (+X). Ink = rock, Edge = burning cracks, Core = the cut face
rng = random.Random(11); PITS = [(unit([rng.uniform(-1, 1) for _ in range(3)]), rng.uniform(.18, .42)) for _ in range(22)]
def rock(d):
    r = 1 + .02 * sin(d[0] * 9 + d[1] * 7) + .02 * sin(d[2] * 11 - d[1] * 5)
    for c, w in PITS:
        k = sqrt(sum((a - b) ** 2 for a, b in zip(c, d))) / w
        if k < 1.25: r += (-.085 * (1 - k * k) if k < 1 else .03 * (1.25 - k) / .25) * w / .3
    return [x * r for x in d]
def half(side):
    def shape(p, t):
        V, F = p.m["Ink"]; A, B = 10, 34
        g = lambda i, j: (lambda th, f: rock([side * cos(th), sin(th) * cos(f), sin(th) * sin(f)]))(pi / 2 * i / A, tau * j / B)
        for i in range(A):
            for j in range(B):
                a, b, c, d = g(i, j), g(i + 1, j), g(i + 1, j + 1), g(i, j + 1)
                for tri in ((a, b, c), (a, c, d)) if i else ((a, b, c),):
                    n = cross(add(tri[1], tri[0], -1), add(tri[2], tri[0], -1))
                    if sum(x * y for x, y in zip(n, tri[0])) < 0: tri = (tri[0], tri[2], tri[1])
                    k = len(V); V += [list(x) for x in tri]; F += [k, k + 1, k + 2]          # own corners: flat facets
        for layer, R, x in (("Core", .93, .012), ("Edge", .99, .004)):
            v, ix = p.m[layer]; k = len(v); v.append([side * -x, 0, 0]); v += [[side * -x, R * cos(tau * j / 40), R * sin(tau * j / 40)] for j in range(40)]
            for j in range(40): q = [k, k + 1 + j, k + 1 + (j + 1) % 40]; ix += q if side < 0 else [q[0], q[2], q[1]]
        v, ix = p.m["Halo"]                                                                   # glow: a slightly bigger shell, turned inside out
        for i in range(8):
            for j in range(24):
                q = [[1.13 * x for x in (side * cos(a), sin(a) * cos(f), sin(a) * sin(f))] for a, f in ((pi/2*i/8, tau*j/24), (pi/2*(i+1)/8, tau*j/24), (pi/2*(i+1)/8, tau*(j+1)/24), (pi/2*i/8, tau*(j+1)/24))]
                for tri in ((q[0], q[1], q[2]), (q[0], q[2], q[3])) if i else ((q[0], q[1], q[2]),):
                    n = cross(add(tri[1], tri[0], -1), add(tri[2], tri[0], -1)); k = len(v); v += [list(x) for x in tri]; ix += [k, k + 1, k + 2] if sum(x * y for x, y in zip(n, tri[0])) < 0 else [k, k + 2, k + 1]
        r2 = random.Random(3 if side > 0 else 4)
        for _ in range(9):                                                                    # glowing cracks that hug the rock
            th, f = r2.uniform(.2, 1.4), r2.uniform(0, tau); q = []
            for _ in range(7): q.append(rock([side * cos(th), sin(th) * cos(f), sin(th) * sin(f)])); th = min(1.52, max(.05, th + r2.uniform(-.16, .16))); f += r2.uniform(.02, .24) / max(.3, sin(th))
            def at(u, q=q):
                i = min(5, int(u * 6)); c = add(q[i], add(q[i + 1], q[i], -1), u * 6 - i); d = unit(add(q[i + 1], q[i], -1)); s = cross(unit(c), d); w = .016 * sin(pi * u) + .003
                return add([x * 1.012 for x in c], s, w), add([x * 1.012 for x in c], s, -w), [x * .02 for x in unit(c)]
            p.blade("Edge", 12, at, True)
    return shape

ARC = [("SealRim", rim, 1, 0, 1.45, 21, 0, 6), ("SealRunes", runes, 1, 0, 1.45, 21, 0, 6), ("SealWeb", web, 1, 0, 1.45, 21, 0, 6), ("SealEye", eye, 1, 0, 1.45, 50, 0, 6), ("SealCrown", crown, 1, 0, 1.45, 19, 0, 6), ("SealGlow", glow, 1, 0, 1.45, 21, 0, 6),
    ("CrestComb", comb, 1, 0, 1.45, 21, 0, 6), ("CrestBlades", blades, 1, 0, 1.45, 21, 0, 6), ("CrestSting", sting, 1, 0, 1.45, 60, 0, 6),
    ("Fang", fang, .2, .5, .5, 19, 0), ("Aura", aura, .5, .4, .15, 20, 3), ("Blast", blast, .5, .5, .2, 10, 0), ("Wing", wing, .3, .35, .12, 13, 0), ("Crack", crack, 1, .3, .9, 13, 0, 1), ("MoonL", half(-1), 1, -1.2, .3, 90, 0, 1), ("MoonR", half(1), 1, 1.2, .3, 90, 0, 1)]
main(ARC, "Arcana", "Arcana.json"); contact(ARC, "Arcana.png")
# all seal groups laid over each other, as the game shows them
from PIL import ImageDraw
def whole(names, out):
    S = 900; im = Image.new("RGB", (S, S), "#6f94bd"); d = ImageDraw.Draw(im); C = dict(Halo="#7f8fe0", Ink="#140a3c", Edge="#7a5cff", Core="#f4f7ff")
    P = [Pose() for _ in names]; [next(q for q in ARC if q[0] == n)[1](p, 1) for n, p in zip(names, P)]
    for layer in LAYERS:
        for p in P:
            v, ix = p.m[layer]
            for k in range(0, len(ix), 3): d.polygon([(S/2 + 66 * v[i][0], S/2 - 66 * v[i][2]) for i in ix[k:k+3]], fill=C[layer])
    im.save(HERE / "preview" / out)
whole(["SealGlow", "SealRim", "SealRunes", "SealWeb", "SealEye", "SealCrown"], "Seal.png"); whole(["CrestComb", "CrestBlades", "CrestSting"], "Crest.png")
