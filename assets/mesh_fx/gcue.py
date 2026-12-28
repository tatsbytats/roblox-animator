"""Effect cues for one fight, written in Python and turned into one Luau file by write().

    from gcue import *
    f = Fight("Duel_frames.json")          # made by: fight.py frames Duel.luau Duel_frames.json
    f.slash(1.2, 1.4); burst(1.2, f(1.2)["bChest"], way(1, .3)); write("Duel", "Duel_vfx.luau")

f(t) = where everything is at clip time t: aGrip aUp aSweep aHip aChest aHead aLH aRH aLF aRF, and the same with b.
Positions are relative to fighter A's root: [side, height - 3, -(s + home)]. Use at(s, y, x) for a stage point and way(s, y, x) for a direction."""
import json, os, re
FL = -3
rows = []
def lua(v):
    if isinstance(v, (list, tuple)): return "V(%s)" % ", ".join("%g" % round(x, 3) for x in v)
    if isinstance(v, str): return '"%s"' % v
    return "%g" % round(v, 3)
def add(p, q, k=1): return [p[i] + q[i] * k for i in range(3)]
def sub(p, q): return add(p, q, -1)
def length(v): return sum(x * x for x in v) ** .5
def mix(p, q, x): return [p[i] + (q[i] - p[i]) * x for i in range(3)]
def cue(t, fx, life, **k): rows.append((t, "\t{ t = %g, fx = \"%s\", life = %g, %s }," % (round(t, 3), fx, round(life, 3), ", ".join("%s = %s" % (a, lua(x)) for a, x in k.items()))))
def mesh(t, name, life, size, at, out=(0, 0, 1), across=(1, 0, 0), color="gold", **k): cue(t, "mesh", life, name=name, color=color, size=size, at=at, out=out, across=across, **k)
HOME = [26]                                                                   # how far fighter A stands from the middle; Fight() sets it
class Fight:
    def __init__(s, path): d = json.load(open(path)); s.B = d["frames"]; HOME[0] = -d["home"]
    def __call__(s, t): return s.B[max(0, min(len(s.B) - 1, round(t * 30)))]
    def slash(s, t, size=1.05, life=.2, color=None, who="A", lead=.045):     # rides the weapon's own swing
        r, w = s(t), who.lower()
        mesh(t - lead, "Slash", life, size, add(r[w + "Grip"], r[w + "Up"], -.8), r[w + "Up"], r[w + "Sweep"], color or ("gold" if who == "A" else "magic"))
    def tip(s, t, d=4, who="A"): r, w = s(t), who.lower(); return add(r[w + "Grip"], r[w + "Up"], d)   # a point d studs up the weapon
UP = [0, 1, 0]
def at(s, y=0, x=0): return [x, y - 3, -(s + HOME[0])]                        # stage position (y above the floor) -> effect position
def way(s, y=0, x=0): return [x, y, -s]
def ground(p): return [p[0], FL + .1, p[2]]
def unit(v): n = length(v) or 1; return [x / n for x in v]
def slash(t, center, out, across, size=1.2, life=.22, color="gold", lead=.045): mesh(t - lead, "Slash", life, size, add(center, out, -4.2 * size / length(out)), out, across, color)
def line(t, at, along, size=1., life=.22, color="gold", thick=1., **k):
    up = (0, 1, 0) if abs(along[1]) < .8 * length(along) else (1, 0, 0)
    n = [x / length(along) for x in along]; d = sum(up[i] * n[i] for i in range(3)); up = [up[i] - d * n[i] for i in range(3)]   # square to the cut, or it snaps flat
    mesh(t, "Line", life, [size, size * thick, size * thick], at, up, along, color, **k)
def burst(t, at, out, size=1., life=.2, color="gold"): mesh(t, "Burst", life, size, at, [-x for x in out], (0, 1, 0) if abs(out[1]) < .9 * length(out) else (1, 0, 0), color)
def ring(t, at, size=1., life=.3, color="gold"): mesh(t, "Ring", life, size, [at[0], FL + .05, at[2]], color=color)
def sigil(t, at, normal, size=1., life=.8, color="magic", **k):              # flat face along `normal`
    n = [x / length(normal) for x in normal]
    out = (0, 0, 1) if abs(n[2]) < .8 else (0, 1, 0); d = sum(out[i] * n[i] for i in range(3)); out = [out[i] - d * n[i] for i in range(3)]
    across = [n[1]*out[2]-n[2]*out[1], n[2]*out[0]-n[0]*out[2], n[0]*out[1]-n[1]*out[0]]
    mesh(t, "Sigil", life, size, at, out, across, color, **k)
def orb(t, life, p, q, size=.8, color="magic", **k): mesh(t, "Orb", life, size, p, sub(q, p), (0, 1, 0), color, to=q, **k)
def spire(t, x, z, size=1., life=.6, color="magic"): mesh(t, "Spire", life, size, [x, FL, z], color=color)
def twister(t, at, size=1., life=.4, color="gold", up=(0, 1, 0)):
    out = (0, 0, 1) if abs(up[2]) < .8 * length(up) else (0, 1, 0); across = [up[1]*out[2]-up[2]*out[1], up[2]*out[0]-up[0]*out[2], up[0]*out[1]-up[1]*out[0]]
    mesh(t, "Twister", life, size, at, [across[1]*up[2]-across[2]*up[1], across[2]*up[0]-across[0]*up[2], across[0]*up[1]-across[1]*up[0]], across, color)
def gather(t, size=1., life=.36, color="magic", at=(0, 0, 0), **k): mesh(t, "Gather", life, size, at, color=color, **k)
def beam(t, life, p, q, thick=1., color="magic", **k): mesh(t, "Beam", life, [thick, thick, length(sub(q, p)) / 30], p, sub(q, p), (0, 1, 0), color, **k)
def ghosts(who, color, *ts):
    for t in ts: cue(t, "ghost", .16, who=who, color=color)
def flash(t, who="B", life=.07, color="gold"): cue(t, "flash", life, who=who, color=color)
def light(t, at, size=16, power=.45, color="gold", life=.18): cue(t, "light", life, at=at, size=size, power=power, color=color)
def rocks(t, at, n=9, radius=5.5, size=1.5, life=.9): cue(t, "rocks", life, at=[at[0], FL, at[2]], n=n, radius=radius, size=size)
# ---- Arcana: layered seals and the big shapes
def _upright(n):                                                              # local z of a flat seal: its emblem points up, or along the stage when it lies flat
    out = (0, 1, 0) if abs(n[1]) < .8 else (0, 0, 1); d = sum(out[i] * n[i] for i in range(3)); out = [out[i] - d * n[i] for i in range(3)]
    return out, [n[1]*out[2]-n[2]*out[1], n[2]*out[0]-n[0]*out[2], n[0]*out[1]-n[1]*out[0]]
def _stack(rows_, t, at, normal, size, life, color, draw, fade, turn, **k):
    n = [x / length(normal) for x in normal]; out, across = _upright(n)
    for name, late, early, lift, spin in rows_:                              # each group: starts late, leaves early, floats above the last, turns its own way
        mesh(t + late * draw, name, life - (late + early) * draw, size, add(at, n, lift * size), out, across, color, draw=draw, fade=fade, spin=spin * turn, opens=.18, **k)
def seal(t, at, normal, size=1., life=1., color="magic", draw=.3, fade=.25, turn=1., crown=True, **k):
    _stack([("SealGlow", 0, 0, -.02, 0), ("SealRim", 0, 0, 0, 10), ("SealRunes", .25, .5, .02, 10), ("SealWeb", .4, .15, .10, -24), ("SealEye", .7, 0, .20, 0)] + ([("SealCrown", .6, .3, .05, -14)] if crown else []), t, at, normal, size, life, color, draw, fade, turn, **k)
def crest(t, at, normal, size=1., life=1., color="gold", draw=.25, fade=.25, turn=1., **k):
    _stack([("CrestComb", 0, .2, 0, 14), ("CrestBlades", .4, 0, .04, -70), ("CrestSting", .7, 0, .08, 30)], t, at, normal, size, life, color, draw, fade, turn, **k)
def fang(t, life, p, q, across=(1, 0, 0), size=1., color="gold"): mesh(t, "Fang", life, size, p, sub(q, p), across, color, to=q, loops=max(1, round(life / .2)))
def blast(t, at, size=1., life=.55, color="gold"): mesh(t, "Blast", life, size, at, color=color)
def crack(t, at, size=1., life=1.5, color="gold", fade=.5): mesh(t, "Crack", life, size, [at[0], FL + .04, at[2]], color=color, fade=fade)
def aura(t, life, who="A", size=1., color="gold"): mesh(t, "Aura", life, size, [0, -2, 0], color=color, ride=who, loops=max(1, round(life / .45)), fade=.2)
def wings(t, life, who="A", size=1., color="gold"): mesh(t, "Wing", life, size, [0, .3, .5], color=color, wear=who, loops=max(1, round(life / .3)), fade=.4)
def lift(t, at, n=14, radius=14, high=7, size=1., life=2.): cue(t, "lift", life, at=at, n=n, radius=radius, high=high, size=size)
def shake(t, at, power=.6, life=.35): cue(t, "shake", life, at=at, power=power)
def tone(t, life, tint="#ffffff", sat=0, con=0, bri=0, rise=.1, fall=.1): cue(t, "tone", life, tint=tint, sat=sat, con=con, bri=bri, rise=rise, fall=fall)
# ---- Rupture and InkOrb: torn ink. Two colours: the shell and what bursts out of it
def tear(t, at, out, size=1., color="magic", heart="gold", life=.45, parts="Shell Heart Shard Chip"):   # cone blast from `at` along `out`, about 10 x size long, 10 x size wide
    n = unit(out); a = [n[2], 0, -n[0]] if abs(n[1]) < .9 else [1, 0, 0]
    for p in parts.split(): mesh(t, "Tear" + p, life, size, at, n, a, color if p in ("Shell", "Chip") else heart, fade=.02)
def inkorb(t, life, p, q=None, size=1.6, color="magic", ball=True, **k):     # burning ball, `size` = radius. Without q it stays
    if q: k["to"] = q
    for m in ("InkFlame", "InkBall")[:1 + ball]: mesh(t, m, life, size, p, (0, 0, 1), (1, 0, 0), color, face=1, loops=max(1, round(life / .6)), **k)
def inkaura(t, life, who, size=2.3, color="gold", back=2.5): inkorb(t, life, [0, .3, 0], None, size, color, False, ride=who, back=back, fade=.2)   # flame standing behind the body
# ---- whole moments
def streak(t, p, q, color="gold", thick=.5, life=.24): line(t, mix(p, q, .5), sub(q, p), length(sub(q, p)) / 15, life, color, thick=thick)     # speed line of a dash
def slam(t, p, k=1., color="gold", stones=9): ring(t, p, 1.2 * k, .38, color); rocks(t, p, stones, 4.6 * k, 1.35 * k ** .5, .9 + .3 * k); light(t, add(p, UP, 2), 22 * k, .7, color); shake(t, p, .35 * k)
def blink(t, p, color="magic"): seal(t - .16, add(p, UP, 0), UP, .55, .5, color, .12, .2, 3, crown=False); burst(t, add(p, UP, 1.5), UP, .8, .2, color)
PACKS = "Glint Arcana"
def write(scene, *outs, tip=3.33, blade=2.7, palette=None):
    """tip = studs from B's hand to the staff's crystal (cues with tip=1), blade = where on A's sword a blocked beam lands."""
    s = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "effects_engine.luau"), encoding="utf8").read()
    rows.sort(key=lambda r: r[0])
    for name, hexes in (palette or {}).items():                              # palette = {"gold": (ink, edge, core)} recolours one scene
        s, n = re.subn(r'\t%s = hex\([^)]*\)' % name, '\t%s = hex("%s", "%s", "%s")' % (name, *hexes), s); assert n < 2, name
        if not n: s = s.replace("\tblue = hex(", '\t%s = hex("%s", "%s", "%s"),\n\tblue = hex(' % (name, *hexes), 1)   # a new colour
    for a, b in (("@SCENE@", scene), ("@PACKS@", PACKS), ("@TIP@", "%g" % tip), ("@BLADE@", "%g" % blade), ("@MID@", "%g" % -HOME[0]), ("--%CUES%", "\n".join(r[1] for r in rows))): s = s.replace(a, b)
    for o in outs: open(o, "w", newline="\n", encoding="utf8").write(s)
    print(len(rows), "cues ->", scene)
