# Makes another place's scripts from its own ones plus our animation work of the main place (2026-12-26). Nothing of other people's work goes along.
# python port_place.py MAIN_DIR PLACE_DIR OUT_DIR   (folders with the live scripts as pulled, line ends \n)
import sys, os, re, runpy, io, contextlib
ma, pl, out = sys.argv[1:4]
os.makedirs(out, exist_ok=True)
def rd(p): return open(p, encoding="utf-8", newline="").read().replace("\r\n", "\n")
def wr(n, t): open(f"{out}/{n}.luau", "w", encoding="utf-8", newline="").write(t)
def patch(name, pairs):
    s = rd(f"{pl}/{name}.luau")
    for a, b in pairs:
        if s.count(b) == 1 and s.count(a) != 1: continue   # already in
        assert s.count(a) == 1, (name, s.count(a), a[:110]); s = s.replace(a, b)
    wr(name, s)
def line(text, start):
    l = [x for x in text.split("\n") if x.startswith(start)]; assert len(l) == 1, (start, len(l)); return l[0]
def between(text, a, b): i = text.index(a); return text[i:text.index(b, i)]
# 1. whole scripts: compared by hand first, there is nothing in them that the main place lacks
for n in ("Ragdolls", "SaltlineMobs", "SaltlineMobShots", "SaltlineMobFights", "SaltlineRoam", "MovementAnimations"): wr(n, rd(f"{ma}/{n}.luau"))
# 2. settings: only the attacks that changed
C, P = rd(f"{ma}/Config.luau"), rd(f"{pl}/Config.luau")
def mob(t, n): i = t.index(f"\n\t{n} = {{ Name ="); return t[i:re.compile(r"\n(?:\t[^\t]|\})").search(t, i + 2).start()]  # to the next line that is not further in
pairs = []
for n in ("Scyther", "Ramhorn", "Puffer"):
    if mob(P, n) != mob(C, n): pairs.append((mob(P, n), ("\n\t-- Mad: the attack it has only when it goes mad. Below Under of its health, once, by Chance: it comes after you, stops, swells for Wind and blows itself up" if n == "Puffer" else "") + mob(C, n)))
patch("Config", pairs)
# 3. sounds: only the kinds that are missing
S, T = rd(f"{ma}/Sounds.luau"), rd(f"{pl}/Sounds.luau")
pack = re.search(r"Mobs = (\d+)", S).group(1)
add = [line(S, f"\t{n} = {{ loud").replace("PACK.Mobs", pack) for n in ("BodyLight", "BodyMid", "BodyHeavy", "AcidLoop", "GasLoop", "Gurgle", "RingPip", "LaserOff", "GripOff", "Crit") if f"\n\t{n} = {{ loud" not in T]
if add:
    assert not any("PACK" in a for a in add)
    at = line(T, "\tSquelch = { loud")
    patch("Sounds", [(at + "\n", at + "\n\t-- the enemies' own recordings, from the main place\n" + "\n".join(add) + "\n")])
else: wr("Sounds", T)
# 4. the Kit: other players' holds lying down and in the water, and their cuts
K = rd(f"{ma}/SaltlineKit.luau")
new = between(K, "-- Lying down and in the water, another player holds", "\n\treturn l.held\nend\n") + "\n\treturn l.held\nend\n"
new = new.replace(" + Config.whoosh(Config.Weapons[tool.Name] or {})", "")
Q = rd(f"{pl}/SaltlineKit.luau")
old = between(Q, "-- Another player's Breakwater spins while the guard is up", "or HELD\nend\n") + "or HELD\nend\n" if "Breakwater spins while" in Q else None
kit = [("local PlasmaFX = require(root:WaitForChild(\"PlasmaFX\"))\n", "local PlasmaFX = require(root:WaitForChild(\"PlasmaFX\"))\nlocal DeflectFX = require(root:WaitForChild(\"DeflectFX\"))\n"),
    ("p ~= player and shield(tool, dt) or HELD", "p ~= player and prone(p, tool) or HELD")]
if old: kit.insert(0, (old, new))
b0 = between(Q, "function on.Block(", "\nend\n"); b1 = between(K, "function on.Block(", "\nend\n")
kit.append((b0, b1))
patch("SaltlineKit", kit)
# 5. the client and the server: the rule in the water, and how heavy a stopped shot was. The pairs are those of wire_swim.py
src = rd("wire_swim.py"); got = {}
exec(src[src.index('make("SaltlineClient"'):src.index("if sys.argv[1:]")], {"make": lambda n, p: got.__setitem__(n, p)})
patch("SaltlineClient", got["SaltlineClient"])
patch("SaltlineServer", got["SaltlineServer"] + [('Effect:FireAllClients("Block", player, from, left <= 0)', 'Effect:FireAllClients("Block", player, from, left <= 0, cost)')])
print("made", sorted(os.listdir(out)))
