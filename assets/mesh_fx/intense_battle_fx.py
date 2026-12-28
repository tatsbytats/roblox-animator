"""The final battle again, with the effects much larger and in torn ink: crimson swordsman, cyan mage, black edges.
Runs the original cue list, enlarges every mesh by its kind, and adds the Rupture and InkOrb meshes on the heavy moments."""
import os, sys, math, gcue
FX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "final_battle_fx.py")   # run from the folder that holds frames.json
BIG = dict(Slash=1.5, Burst=1.45, Ring=1.6, Blast=1.35, Crack=1.5, Fang=1.6, Spire=1.6, Twister=1.4, Gather=1.4, Wing=1.35, Crest=1.3, Seal=1.2)
OTHER = dict(gold="magic", magic="gold", moon="gold")
real, real_cue, real_write, adding = gcue.mesh, gcue.cue, gcue.write, [0]
def mesh(t, name, life, size, at, out=(0, 0, 1), across=(1, 0, 0), color="gold", **k):
    go = lambda s, at=at, **q: real(t, name, life, s, at, out, across, color, **{**k, **q}); n = size if not isinstance(size, (list, tuple)) else size[0]
    if name[:4] == "Tear" or name[:3] == "Ink": return go(size)
    if name == "Orb": return gcue.inkorb(t, life, at, k.get("to"), 1.75 * n, color)
    if name == "Aura": return gcue.inkaura(t, life, k["ride"], 2.5 * n, color)
    if name == "Line": return go([size[0] * 1.3, size[1] * 1.7, size[2] * 1.7])
    if name == "Beam": color = color + "fire"; return go([size[0] * 1.8, size[1] * 1.8, size[2]])
    if name[:4] == "Moon": return go(size)
    if name == "Blast": color, n = color + "fire", n * .62; size = n                                          # its white ball hid everything: smaller, in colour, inside the torn cone
    s = next(v for a, v in BIG.items() if name.startswith(a))
    if name == "Slash": at = gcue.add(at, gcue.unit(out), -1.2 * n * (s - 1))                                  # a larger arc starts further back, so it still rides on the blade
    go([x * s for x in size] if isinstance(size, (list, tuple)) else size * s, at)
    if name == "Burst" and n >= 1.6 and not adding[0]:                                                       # heavy contact: a cone tears open behind it
        d = gcue.unit([-x for x in out]); full = n >= 2.1
        gcue.tear(t, gcue.add(at, d, 1.2), d, .85 * n if full else .68 * n, color, OTHER[color], .5 if full else .4, "Shell Heart Shard Chip" if full else "Shell Heart Shard")
def louder(t, fx, life, **k):
    if fx == "shake": k["power"] *= 1.35; life *= 1.15
    if fx == "rocks": k["size"] *= 1.3; k["radius"] *= 1.25
    if fx == "lift": k["size"] *= 1.35; k["radius"] *= 1.15; k["n"] = round(k["n"] * 1.3)
    if fx == "light": k["size"] = min(60, k["size"] * 1.4)
    if fx == "tone": k["tint"] = {"#fff3d0": "#ffd0d8", "#b4a8ff": "#8fc4ff", "#fff6da": "#ffe4ea", "#fff0cf": "#ffc4cf", "#fff0c0": "#ffd4dc"}.get(k["tint"], k["tint"])
    real_cue(t, fx, life, **k)
gcue.mesh, gcue.cue, gcue.PACKS = mesh, louder, "Glint Arcana Rupture InkOrb"
gcue.write = lambda *a, **k: None
sys.argv = [FX, "frames.json", ""]; G = {"__name__": "cues"}; exec(compile(open(FX, encoding="utf8").read(), FX, "exec"), G)
from gcue import *
f, CU, C2, S0, PORT = (G[x] for x in ("f", "CU", "C2", "S0", "PORT")); M = "magic"; adding[0] = 1
crystal = G["crystal"]
# ---- the extra moments
inkorb(.62, .4, crystal(.9), None, 1.5, M)                                                                   # the first charge burns on the staff
for t in (1.28, 1.45, 1.62, 1.78, 1.95): p = ground(f(t - .1)["aHip"]); tear(t, p, UP, .7, M, "gold", .38, "Shell Shard")
tear(4.27, f(4.27)["aChest"], way(1, .15), 1.4, "gold", M, .45)                                               # the heavy crescent leaves
tear(5.53, ground(G["blade"](5.53, 3.5)), way(1, .55), 2.0, "gold", M, .5)
tear(9.73, ground(f(9.73)["aChest"]), UP, 2.4, M, "gold", .55)                                                # pillar from the sky
tear(10.52, ground(f(10.33)["aHip"]), UP, 1.6, M, "gold", .45)
inkaura(14.0, 1.9, "B", 2.9, M, 3); inkaura(15.3, 1.8, "A", 2.7, "gold")                                       # both burn while they gather power
inkorb(14.75, 1.22, at(1.7, 49), None, 11.5, M, False, back=13); inkorb(15.97, 1.30, at(1.7, 49), CU, 11.5, M, False, back=13, ease="i")   # the moon burns
tear(16.05, S0, UP, 1.5, "gold", M, .5); tear(17.07, ground(S0), unit(sub(f(17.37)["aHip"], S0)), 1.9, "gold", M, .55)
for p, a, b in ((G["hr"], "gold", M), (G["hl"], M, "gold")): tear(17.97, C2, unit([p[0] - C2[0], 6, p[2] - C2[2]]), 4.6, a, b, .8)         # the moon comes apart both ways
for p in (G["hl"], G["hr"]): tear(18.92, ground(p), UP, 3.4, M, "gold", .65)
tear(19.40, G["blade"](19.4), way(-1, .1), 1.7, M, "gold", .5)
tear(21.80, G["G"], UP, 4.2, "gold", M, .8); tear(21.88, G["G"], UP, 6.0, M, "gold", .8, "Shard Shell")          # all the way down
z = G["z"]; tear(24.17, z, way(1, .25), 2.3, "gold", M, .6)
n = sum('"Tear' in r[1] for r in gcue.rows); print(n, "torn meshes,", sum('"Ink' in r[1] for r in gcue.rows), "ink flames")
real_write("MageSceneIntense", "MageSceneIntense_vfx.luau", palette=dict(gold=("0a0507", "ff2447", "ffe6ea"), magic=("03060e", "14c4ff", "e8fbff"), moon=("e6f4ff", "0a9cf0", "e8fbff"), goldfire=("0a0507", "c40f38", "ff4a6a"), magicfire=("03060e", "0a7fe0", "5fe4ff")))
