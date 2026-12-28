"""Rupture: torn ink effects after the user's two reference pictures. +Z = the way the blast travels, about 10 long and 5 in radius at size 1.
  python rupture.py OUTFOLDER [pose]   writes Rupture.glb (blast) and InkOrb.glb (flame and ball)      (python = <blender>/5.3/python/bin/python.exe, it has numpy)
Blast_: TearShell outer brush strokes, TearHeart inner plates, TearShard pieces flying ahead, TearChip pieces thrown back. 12 poses.
Flame_: InkFlame ragged ring and InkBall, both always turned to the camera, 12 poses, loop."""
import sys
from tear import *
N = 12

def shell(f, seed, R, L, reach, grid, streak, ink, lag=0., swirl=.5, hole=0., tone0=0., rip=1., wash=None):
    """A bowl of dry brush strokes that opens along +Z. f = 0..1 life."""
    f = sat((f - lag) / (1 - lag)); nu, nv = grid; p = Pose()
    if f <= 0: return p
    u, v = np.meshgrid(np.linspace(0, 1, nu), np.linspace(0, TAU, nv), indexing="ij"); a = v + swirl * u; c, s = np.cos(v), np.sin(v)
    big = noise(c * 1.3 + seed, s * 1.3, seed * 2.)                                                            # which sides reach far
    up = np.exp(-(np.angle(np.exp(1j * (v - PI / 2 + .1))) / .5) ** 2) * reach                                  # the long stroke that sweeps up and away
    grow = .30 + .70 * out(f * 1.5, 3); len_ = 1 + .3 * big + .35 * up
    r = R * u ** .40 * (1 + .12 * big) + 4.6 * up * u ** 1.7 + .5 * f * u + .22 * noise(u * 4, c * 2.5, s * 2.5 + seed)
    P = np.stack([r * np.cos(a), r * np.sin(a), -.2 + L * u ** 1.3 * len_], -1) * grow
    brush = noise(u * 2.2 - f, c * 9 + seed, s * 9) * .55 + noise(u * 3 + seed, c * 21, s * 21) * .5 + noise(u * 5, c * 44 + seed, s * 44) * .42   # hairs of the brush
    grit = noise(u * 26, c * 16, s * 16 + seed) * .30 + noise(u * 44, c * 40 + seed, s * 40) * .22                                             # torn ends
    patch = fbm(u * 2.1 - f * .7, c * 2.6 + seed, s * 2.6, 3)
    front = .06 + 1.2 * out(f * 2.1, 2) + .30 * big; tail = -.15 + 1.0 * step(.42, 1.1, f) + .12 * big
    thr = -.50 + 1.05 * u ** 1.4 + 1.2 * step(.3, 1.05, f) - 1.1 * up * (1 - f) + hole
    mask = np.minimum(np.minimum((front - u) * 3, (u - tail) * 4), 1.15 * patch - thr) + rip * (1.0 * brush * (.42 + .8 * u) + grit)
    tone = .80 + tone0 + .95 * fbm(u * 1.2, c * streak + seed, s * streak, 3) + .62 * brush + .15 * grit
    p.torn(P, mask, tone, ink * (1 + 2.2 * noise(u * 2.2, c * 3, s * 3 + seed * 3)) + .35 * grit, .055 * grow, wash=wash)
    return p

def heart(f):
    """Inside: big red plates with black cracks between them."""
    p = shell(f, 21, 3.5, 7.0, .15, (26, 104), 3.0, .28, .06, .3, .08, .05); g = np.random.default_rng(5); k = sat((f - .06) / .94)
    if k <= 0: return p
    grow, die = .3 + .7 * out(k * 1.6), step(.5, 1, k)
    for i in range(58):                                                                                        # plates on an inner bowl, pointing the way they fly
        a, h, sz = g.uniform(0, TAU), g.uniform(.15, 1.05), .32 + 1.05 * g.uniform() ** 1.7; r = 3.9 * h ** .45 + g.uniform(-1.0, .2); z = .6 + 7.6 * h * (.8 + .5 * k)
        d = np.array([np.cos(a), np.sin(a), 0]); sz *= grow * (1 - .85 * die) * (.5 + 1.1 * h * (1.15 - h))
        if sz > .12: p.shard(np.append(d[:2] * r, z) * grow, d * (.7 - .4 * h) + [0, 0, 1.], d + g.normal(size=3) * .3, sz, i + 1, g.uniform(1.1, 2.3), .17, 17 if sz > .5 else 11, .22, g.uniform(-.45, .2))
    return p

def rays(p, f, seed, n, r0, r1, L, w):
    g = np.random.default_rng(seed); k = out(f * 2, 2); e = step(.35, .95, f)
    for i in range(n):
        a, q, l = g.uniform(0, TAU), g.uniform(.1, 1), L * g.uniform(.5, 1.1); d = np.array([np.cos(a), np.sin(a), 0]); s0, s1 = l * e * .9, l * k
        if s1 - s0 < .4: continue
        u, v = np.meshgrid(np.linspace(0, 1, 18), np.linspace(-1, 1, 6), indexing="ij"); z = s0 + (s1 - s0) * u; r = r0 + (r1 * q - r0) * (z / L) ** .8; side = np.array([-d[1], d[0], 0])
        wid = w * g.uniform(.5, 1.5) * (np.sin(PI * np.clip(u, .02, .98) ** .8) ** .6)
        P = (r + .1 * v * v)[..., None] * d + (v * wid)[..., None] * side + z[..., None] * np.array([0, 0, 1.])
        m = 1 - np.abs(v) - .25 + .55 * noise(u * 5 + i, v * 2.2, i * 1.3); p.torn(P, np.minimum(m, np.minimum(u, 1 - u) * 9), .8 + .8 * noise(u * 1.5, v * 3 + i, 4), .35, .03)

u_fade = lambda f: step(.4, .9, f)
def outer(f):
    p = shell(f, 3, 4.5, 8.4, 1., (36, 164), 4.2, .10, 0., .45, .24, .10, 1., .42 * (1 - u_fade(f))); rays(p, f, 11, 16, .4, 3.2, 9.5, .30)
    g = np.random.default_rng(17); k = out(f * 1.6); die = step(.55, 1, f)
    for i in range(12):                                                                                        # a few big blue plates in front of the red
        a, h, sz = g.uniform(0, TAU), g.uniform(.2, .85), g.uniform(.45, .9) * (.3 + .7 * k) * (1 - .9 * die); d = np.array([np.cos(a), np.sin(a), 0])
        if sz > .12 and f > .08: p.shard(np.append(d[:2] * (4.3 * h ** .42 + .6), .6 + 7.5 * h) * (.3 + .7 * k), d * .5 + [0, 0, 1.] + g.normal(size=3) * .3, d + g.normal(size=3) * .3, sz, 60 + i, g.uniform(1, 1.5), .15, 20, .3, .1)
    return p

def flying(f, seed, n, cone, near, far, size, back=False, long=(1.1, 2.4), tone=.1, spread=2.4):
    """Loose pieces that shoot out, slow down, turn over and shrink away."""
    p = Pose(); g = np.random.default_rng(seed)
    for i in range(n):
        a, q, sp, born, sz, ax, w, l = g.uniform(0, TAU), g.uniform(0, 1) ** .6, g.uniform(.3, 1), g.uniform(0, .18), size * g.uniform(.15, 1) ** 2.6 + .06, unit(g.normal(size=3)), g.uniform(1.5, 4.5), g.uniform(*long)
        k = (f - born) / (1 - born)
        if k <= 0: continue
        d = unit(np.array([np.cos(a) * q * cone, np.sin(a) * q * cone, -1. if back else 1.])); at = d * (near + (far - near) * sp * out(k * 1.15, 2.4)) + [np.cos(a) * spread * q, np.sin(a) * spread * q, 0]
        s = sz * step(0, .12, k) * (1 - step(.55 + .3 * sp, 1.02, k))
        if s < .04: continue
        ang = w * k; nrm = unit(np.cross(d, ax)); nrm = nrm * np.cos(ang) + np.cross(d, nrm) * np.sin(ang)
        p.shard(at, d + .5 * ax * np.sin(ang), nrm, s, seed + i, l, .2, 15 if s > .3 else 9, .2, tone + g.uniform(-.3, .1))
    return p

def ring(nu=34, nv=460):                                                                                                    # outline of the flame round a ball of radius 1, k = 1 on the outline
    u, v = np.meshgrid(np.linspace(0, 1, nu), np.linspace(0, TAU, nv), indexing="ij"); c, s = np.cos(v), np.sin(v); tall = np.maximum(s, 0)
    return u, v, c, s, tall
def egg(k, c, s, tall, z): return np.stack([k * c * 1.42 * (1 - .22 * tall ** 2.2), k * s * np.where(s > 0, 2.35 + .25 * tall ** 6, 1.32) - .02, np.full(k.shape, z)], -1)
def flame(f):
    """Ragged ring round a ball, flat in XY, looks at +Z. The pattern climbs and loops."""
    p = Pose(); u, v, c, s, tall = ring(); t = TAU * f; lc, ls = .5 * np.cos(t), .5 * np.sin(t)
    n1 = lambda w, sd: noise(c * w + sd + lc, s * w - ls * 1.6, sd + ls)
    rag = .5 * n1(3.2, 1) + .42 * n1(9, 2) + .36 * n1(22, 3) + .34 * n1(48, 4); lick = tall ** .8 * (.035 * np.sin(4 * v + t) + .05 * n1(2.2, 8))
    left = .5 - .5 * np.cos(v - PI * .28 - PI)                                                                 # heavier ink on the upper left, as in the picture
    grit = lambda k, sd: .5 * noise(c * 26 + lc, s * 26 - ls, k * 14 + sd) + .5 * noise(c * 55, s * 55 - ls, k * 26 + sd)
    wisp = lambda: fbm(c * k * 5 + .6 * lc, s * k * 1.1 - ls * 1.4, 6, 3) + .45 * noise(c * k * 17, s * k * 2.2 - ls * 2, 3)
    big = (u, v, c, s, tall, lc, ls, rag, lick, left)
    k = u * 1.02 + lick * u; climb = noise(c * u * 4 + lc, s * u * 1.1 - ls, 5) + .6 * noise(c * u * 11, s * u * 1.6 - ls * 1.5, 8 + lc); p.area("Veil", egg(k, c, s, tall, -.12), [.97 + .03 * rag - u], 4, .68 + .40 * climb + .35 * step(.55, 1, u))
    k = .50 + .60 * u; w_ = wisp(); mask = np.minimum((1 + .045 * rag - k) * 12, (k - (.93 - .32 * np.maximum(w_ + .12, -.05) * (.5 + .7 * left) - .05 * left)) * 7) + .16 * grit(k, 1)
    p.area("Paint", egg(k + lick, c, s, tall, 0.), [mask], 2, .62 + (k - .82) * 2.2 + .55 * w_ + .2 * grit(k, 5))
    k = .93 + .50 * u; at_ = lambda a, w: np.exp(-(np.angle(np.exp(1j * (v - a))) / w) ** 2)
    fat = .022 + .05 * np.maximum(0, n1(1.8, 12)) + (.26 * at_(PI * .74, .42) + .10 * at_(PI * .22, .5) + .10 * at_(PI * 1.03, .25) + .07 * at_(PI * 1.80, .16)) * (.75 + .9 * n1(2.6, 20)) + .05 * rag * (.5 + tall)
    dry = noise(c * 7 + s * 5 + lc, (k - 1) * 15 + s * 3 - ls, 3) + .8 * grit(k, 9)                             # gaps of a dry brush, only far from the edge
    p.area("Ink", egg(k + lick, c, s, tall, -.05), [np.minimum((1 + fat - k) * 10, (k - .95) * 20) + .30 * grit(k, 9) * (k > 1.02) - 1.5 * np.maximum(0, dry + .10) * step(1.04, 1.10, k)], 2)
    g = np.random.default_rng(4)
    for i in range(10):                                                                                        # crumbs that leave the tip
        x0, ph, sz = g.uniform(-1.1, 1.1), g.uniform(), g.uniform(.05, .11); w = (f + ph) % 1; y = 1.5 + 1.9 * w - .7 * abs(x0); q = sz * np.sin(PI * w) ** .6
        if q > .02: p.shard([x0 * (1 - .3 * w), y, .05], [.5 * np.sin(i), 1, 0], [0, 0, 1], q, 90 + i, .9, .5, 9, 0, 0., 1.2, False)
    return p

def ball(f):
    """The ball inside the flame: dark below with streaks of light climbing in it, thin bright rim. Same plane as the flame."""
    p = Pose(); u, v, c, s, tall = ring(15, 88); t = TAU * f; P = np.stack([u * c, u * s, np.sqrt(np.maximum(0, 1 - u * u)) * .12 + .1], -1); x, y = u * c, u * s
    climb = .5 * noise(x * 5 + .4 * np.cos(t), y * 1.2 - .5 * np.sin(t), 2) + .4 * noise(x * 13, y * 1.6 - .6 * np.sin(t), 4 + .4 * np.cos(t)); low = -y - .12 + climb * .9
    rim = step(.80, 1.0, u + .03 * noise(c * 2, s * 2, 7)); p.area("Paint", P, [1. - u], 1, .44 - .46 * step(-.25, .9, low) + .75 * rim ** 2 * (.75 + .3 * noise(c * 1.5, s * 1.5, 3)) + .30 * np.maximum(0, climb) * step(-.2, .5, -y + .2))
    return p

MODELS = dict(TearShell=outer, TearHeart=heart, TearShard=lambda f: flying(f, 31, 130, .55, 2.0, 16, .55), TearChip=lambda f: flying(f, 77, 26, .34, .8, 12, .5, True, (.9, 1.5), .25), InkFlame=flame, InkBall=ball)
def one(job): name, i = job; return MODELS[name]((i - (1 if name[:3] == "Ink" else .5)) / N)
if __name__ == "__main__":
    from multiprocessing import Pool
    only = [int(sys.argv[2])] if len(sys.argv) > 2 else range(1, N + 1); jobs = [(n, i) for n in MODELS for i in only]
    with Pool(3) as pool: made = dict(zip(jobs, pool.map(one, jobs, 1)))
    for file, kind in (("Rupture", "Tear"), ("InkOrb", "Ink")): export({n: [made.get((n, i)) or Pose() for i in range(1, N + 1)] for n in MODELS if n.startswith(kind)}, sys.argv[1] + "/" + file)
