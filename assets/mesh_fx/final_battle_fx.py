"""Worked example: all effects of the final battle (weapon_fight/final_battle.luau). Read an act, copy what fits.
    fight.py frames final_battle.luau final_frames.json; python final_battle_fx.py final_frames.json MageScene_vfx.luau; studio.py run MageScene_vfx.luau"""
import sys
from gcue import *
f = Fight(sys.argv[1]); M = "magic"
def crystal(t): r = f(t); return add(r["bGrip"], r["bUp"], 3.33)
def blade(t, d=2.7): r = f(t); return add(r["aGrip"], r["aUp"], d)

# ================================================================ ACT 1
# the barrage: one great seal behind the mage, two moons beside it, seven bolts
c = f(.9)["bChest"]
seal(.55, add(c, way(4.2, .8)), way(-1), 1.55, 1.85, draw=.35); [seal(.72 + .08 * i, add(c, way(2.6, 2.4, sx * 8.2)), way(-1, 0, -sx * .25), .62, 1.6, draw=.25, turn=-2, crown=False) for i, sx in enumerate((-1, 1))]
gather(.62, .8, .34, tip=1)
for i in range(7):
    t0 = 1 + i / 6; p = crystal(t0)
    if i < 5:
        t1 = t0 + .28; q = ground(add(f(t1 - .1)["aHip"], [(-1) ** i * .8, 0, 0])); orb(t0, .28, p, q, .85); burst(t1, q, UP, 1.15, .22, M); ring(t1, q, .75, .3, M); rocks(t1, q, 5, 2.6, .9, .6); shake(t1, q, .12, .2)
    else: t1 = (2.0, 2.17)[i - 5]; q = blade(t1); orb(t0, t1 - t0, p, q, .85); burst(t1, q, way(.6, .5, .4), 1.1, .2, M); f.slash(t1, 1.35); light(t1, q, 16, .5, M)
ghosts("A", "gold", 1.1, 1.3, 1.5, 1.7, 1.93, 2.07); ring(1.0, f(1.0)["aHip"], .7, .3); twister(1.0, add(f(1.0)["aHip"], UP, -.8), .55, .26, up=way(-1, .1))
# the great seal as a shield
sh = at(22.7, 3.6); seal(2.40, sh, way(-1, .05), 1.35, .62, draw=.12, fade=.1, turn=4)
f.slash(2.63, 1.5, .24); burst(2.63, sh, way(-1, .5), 1.5, .24); light(2.63, sh, 22, .7); shake(2.63, sh, .3); ring(2.63, sh, .8, .3)
for i, t in enumerate((2.72, 2.80, 2.88)): burst(t, add(sh, [(-1) ** i * .5, .3 * i, 0]), way(-.6, .8, (-1) ** i * .6), .7, .14)
blast(2.97, add(sh, way(1.4)), .75, .4, M); burst(2.97, sh, way(-1, .25), 2.2, .28, M); ring(2.97, sh, 1.6, .4, M); flash(3.0, "A", .07, M); shake(2.97, sh, .45)
ring(3.5, f(3.53)["aHip"], .6, .28); rocks(3.5, f(3.53)["aHip"], 5, 2.4, .8, .6)
# three flying crescents
for t, tilt, z, s1, k in ((3.80, (1, .3, 0), .27, 25.0, 1.0), (3.98, (1, -.35, 0), .42, 37, 1.1), (4.27, (.12, 1, 0), .5, 44, 1.75)):
    p = add(f(t)["aChest"], way(2.5)); q = at(s1, 3.2 if k < 1.5 else 4.5, -2 if k > 1 else -1); f.slash(t, 1.3 * k ** .5, .22); fang(t + .01, z, p, q, tilt, k); light(t, p, 18, .5)
burst(4.07, crystal(4.07), way(-1, .5), 1.4, .22); f.slash(4.07, 1.1, .2, M, "B"); ring(4.27, f(4.27)["aHip"], 1.0, .32); crack(4.27, f(4.27)["aHip"], .4, 1.1); shake(4.27, at(3), .3)
ghosts("B", M, 4.2, 4.27, 4.33)
# behind him: a row of crystals
blink(4.50, ground(f(4.47)["bHip"])); blink(4.50, f(4.53)["bHip"])
b = f(4.80)["bGrip"]; seal(4.52, ground(b), UP, 1.7, 1.15, draw=.24, turn=2); slam(4.80, b, .9, M)
for i in range(8): u = i / 7; spire(4.82 + i * .034, 5 - 7 * u + (-1) ** i * .7, at(-11 + 14 * u)[2], .55 + .75 * u, .75)
shake(5.03, at(2), .3, .4); ghosts("A", "gold", 5.03, 5.1, 5.37, 5.43)
blink(5.43, ground(f(5.40)["bHip"])); blink(5.45, ground(f(5.47)["bHip"]))
f.slash(5.53, 1.7, .26); p = ground(blade(5.53, 3.5)); line(5.53, add(p, UP, .2), way(1, 0, .3), 1.7, .3); burst(5.53, p, UP, 1.7, .26); slam(5.53, p, 1.15, stones=11); crack(5.53, p, .75, 1.6)

# ================================================================ ACT 2
last = (f(5.6)["aHip"], f(5.6)["bHip"])
for i, t in enumerate((5.97, 6.30, 6.63, 6.93, 7.23, 7.60)):
    r = f(t); a, b = r["aHip"], r["bHip"]; p = blade(t, 2.6); air = a[1] > 2
    streak(t - .17, last[0], a, "gold", .55); streak(t - .17, last[1], b, M, .55); last = (a, b)
    ghosts("A", "gold", t - .13, t - .07); ghosts("B", M, t - .13, t - .07)
    f.slash(t, 1.35) if i % 2 == 0 else f.slash(t, 1.3, .22, M, "B")
    side = unit(sub(b, a)); n = [side[2], .15, -side[0]]
    burst(t, p, n, 1.7, .26); burst(t, p, [-x for x in n], 1.3, .22, M); line(t, p, (.3 * side[0], 1, .3 * side[2]), 1.0, .22, "gold" if i % 2 == 0 else M)
    light(t, p, 26, .8, "gold" if i % 2 else M); shake(t, p, .28)
    if air: seal(t, p, side, .6, .34, draw=.08, fade=.2, turn=5, crown=False)
    else: ring(t, a, 1.25, .36); rocks(t, mix(a, b, .5), 8, 5, 1.2, .8)
# the lock
p0 = ground(f(7.9)["aHip"]); crack(7.62, at(0), .8, 1.5, M); lift(7.62, at(0), 16, 9, 5, .8, .75)
for i in range(5): t = 7.68 + i * .11; p = blade(t, 3.2); burst(t, p, [(-1) ** i, .8, .3], .8 + .1 * i, .16, "gold" if i % 2 else M); ring(t, at(0), 1.0 + .22 * i, .34, M if i % 2 else "gold"); shake(t, p, .1 + .04 * i, .16)
aura(7.62, .6, "A", .9); aura(7.62, .6, "B", .9, M)
# the mage takes over
mesh(8.17, "Slash", .22, 1.05, add(ground(f(8.23)["bHip"]), UP, .7), way(-1), (1, 0, 0), M)
q = add(f(8.40)["bGrip"], f(8.40)["bUp"], -2.75); burst(8.40, q, way(1, .1), 1.4, .22, M); flash(8.40, "A", .07, M); shake(8.4, q, .2)
f.slash(8.67, 1.5, .24, M, "B"); q = f(8.67)["aChest"]; burst(8.67, q, way(.6, .8), 1.6, .24, M); flash(8.67, "A", .07, M); light(8.67, q, 20, .6, M); shake(8.67, q, .3)
q = f(9.03)["aHip"]; twister(8.72, ground(q), 1.35, .46, M); ring(8.68, q, 1.1, .34, M)
seal(8.75, add(f(8.9)["bChest"], way(2.2, .8)), way(-.5, 1), .95, .85, draw=.16, turn=3, crown=False)
for t in (9.10, 9.23, 9.37): q = f(t)["aChest"]; orb(t - .08, .1, crystal(t - .08), q, .95); burst(t, q, way(.4, .8), 1.35, .22, M); flash(t, "A", .05, M); shake(t, q, .14, .2)
g = f(9.73)["aChest"]; sky = [g[0], 27, g[2] + .6]
seal(9.28, sky, [0, -1, 0], 2.3, 1.0, draw=.26, turn=2); seal(9.38, add(sky, UP, -7), [0, -1, 0], 1.4, .85, draw=.2, turn=-3, crown=False)
beam(9.66, .55, sky, ground(g), 1.9, grow=.06); blast(9.73, ground(g), .8, .4, M); slam(9.73, g, 1.7, M, 13); crack(9.73, g, .9, 1.9, M); flash(9.73, "A", .1, M); shake(9.73, g, .7)
# three lances at a man on the floor
g = ground(f(10.33)["aHip"])
for i, (x, y) in enumerate(((-5.5, 5), (0, 8.5), (5.5, 5))):
    p = at(-.5, y, x); d = sub(add(g, [x * .25, 0, 0]), p); seal(10.10 + .06 * i, p, d, .72, .75, draw=.16, turn=3, crown=False)
    beam(10.46 + .05 * i, .3, p, add(g, [x * .25, 0, 0]), .62, grow=.05); burst(10.50 + .05 * i, add(g, [x * .25, .3, 0]), UP, 1.4, .22, M)
slam(10.52, g, 1.3, M, 10)
# not there any more: four cuts from behind
ghosts("A", "gold", 10.43, 10.47, 10.5, 10.53, 10.57, 10.6); twister(10.44, add(g, UP, 1), .6, .25, up=way(-.7, .1, -.7)); streak(10.46, f(10.43)["aHip"], f(10.53)["aHip"]); streak(10.53, f(10.53)["aHip"], f(10.70)["aHip"])
for t, k, o in ((10.70, 1.35, (.8, .4, .2)), (10.93, 1.4, (-.8, .4, .2)), (11.17, 1.55, (0, 1, .3))):
    q = f(t)["bChest"]; f.slash(t, k); burst(t, q, [o[0], o[1], o[2]], 1.35, .22); line(t, q, f(t)["aSweep"], 1.0, .24); flash(t, "B", .07); light(t, q, 18, .5); shake(t, q, .16, .2)
q = f(11.43)["bChest"]; f.slash(11.43, 1.85, .26); line(11.43, q, way(1, .12, .5), 2.4, .34, thick=1.1); burst(11.43, q, way(-1, .3), 2.2, .28); flash(11.43, "B", .1); light(11.43, q, 28, .9); shake(11.43, q, .5); ring(11.43, f(11.43)["aHip"], 1.4, .4)
tone(11.43, .12, "#fff3d0", -.7, .5, 0, 0, .06)
twister(11.50, f(11.53)["bHip"], .9, .3, up=way(-1, .05)); streak(11.5, f(11.47)["bHip"], f(11.77)["bHip"], "gold", .8, .32)
for t, s in ((11.80, -21), (11.87, -23.5), (11.93, -25.5), (12.0, -27)): rocks(t, at(s, 0, -2.6), 4, 1.9, .95, .7)
ring(11.87, f(11.87)["bHip"], 1.1, .36); shake(11.87, at(-24), .3)

# ================================================================ ACT 3: MOONFALL
CU, MOON = at(1.7, 31.5), 11.0                                             # where the moon is cut; its radius
tone(13.0, 4.27, "#b4a8ff", -.12, .16, -.07, .9, .05)
ring(12.97, f(12.97)["bHip"], 1.4, .4, M); twister(12.97, ground(f(12.97)["bHip"]), 1.3, .5, M); twister(13.2, f(13.23)["bHip"], 1.0, .45, M); twister(13.55, f(13.57)["bHip"], .9, .45, M)
seal(13.05, at(-4, .12, 0), UP, 4.6, 4.95, draw=1.0, fade=.4); shake(13.1, at(-4), .16, .9)
seal(13.45, [0, .9, 2.6], way(-1), 1.25, 4.55, draw=.5, ride="B")            # the halo behind the mage's back
seal(13.80, at(1.7, 66), [0, -1, 0], 5.2, 4.2, draw=.8, fade=.4, turn=.9); seal(14.10, at(1.7, 58.5), [0, -1, 0], 3.7, 3.9, draw=.6, fade=.4, turn=-1.4); seal(14.45, at(1.7, 38), [0, -1, 0], 2.7, 2.15, draw=.5, fade=.25, turn=2, crown=False)
for t in (14.6, 14.95, 15.3, 15.6): gather(t, 1.2, .36, tip=1)
for t, k in ((14.35, 2.4), (14.7, 3.0), (15.05, 3.4)): gather(t, k, .45, M, at(1.7, 49))
lift(14.0, at(0), 40, 24, 12, 1.5, 3.25)
NRM, SIDE = way(.99, .15), (1, 0, 0)
def moon(t, life, p, q=None, **k):
    for half in ("MoonL", "MoonR"): mesh(t, half, life, MOON, p, SIDE, NRM, "moon", pin=1, fade=.01, **(dict(k, to=q) if q else k))
moon(14.55, 1.42, at(1.7, 49), swell=.03); shake(14.6, at(0), .12, 1.4)
moon(15.97, 1.30, at(1.7, 49), CU, ease="i"); f.slash(15.97, 1.6, .26, M, "B"); burst(15.97, crystal(15.97), way(1, .2), 1.6, .26, M)
burst(16.55, at(1.7, 38), UP, 3.2, .3, M); shake(15.97, at(0), .35, .4); shake(16.5, at(0), .3, .8)
for i in range(9): a = i * 2.4; t = 16.1 + i * .125; y = 49 - 17.5 * ((t - 15.97) / 1.3) ** 2; line(t, [9.5 * __import__("math").cos(a), y + 9 - 3, CU[2] + 9.5 * __import__("math").sin(a)], (0, 1, 0), 1.2, .28, M, thick=1.2)
for t, k in ((16.0, 1.6), (16.35, 2.1), (16.65, 2.6), (16.9, 3.0)): ring(t, at(3), k, .42, M)
# LAST STING
S0 = f(15.4)["aHip"]
ring(15.13, S0, .8, .3); burst(15.07, add(S0, [-.8, .3, -.6]), UP, .7, .2)
crest(15.20, ground(S0), UP, 1.75, 2.0, draw=.4); aura(15.35, 1.75, "A", 1.05); wings(16.05, 8.45, "A", .92); burst(16.05, f(16.07)["aChest"], way(1, .4), 1.8, .28); ring(16.05, S0, 1.5, .4); shake(16.05, S0, .25)
for t, k in ((15.35, .8), (15.75, 1.0), (16.2, 1.2), (16.65, 1.5)): gather(t, k, .4, "gold", add(f(t + .2)["aHip"], [-.7, .5, -.8]))
crack(16.35, S0, .85, 2.6); rocks(16.35, S0, 9, 5.5, 1.4, 1.6); lift(15.4, S0, 14, 5, 5, .7, 1.65)
# 17.10 up. 17.27 through
crest(16.98, add(ground(S0), UP, .6), UP, 2.7, .55, draw=.08, fade=.35, turn=4); blast(17.07, ground(S0), .8, .45); slam(17.07, S0, 1.8, stones=14); twister(17.07, ground(S0), 1.7, .45); ghosts("A", "gold", 17.13, 17.17, 17.2, 17.23, 17.3, 17.33)
top = f(17.37)["aHip"]; u = unit(sub(top, S0))
mesh(17.10, "Line", .87, [4.3, 1.1, 1.1], mix(S0, top, .5), (1, 0, 0), u, "gold", pin=2, fade=.12)
f.slash(17.30, 2.6, .30); burst(17.27, add(CU, [11, -4, 0]), (1, .2, 0), 2.4, .3); shake(17.27, CU, .6, .3)
# everything stops
tone(17.27, .70, "#ffffff", -1, .45, -.03, 0, 0)
moon(17.27, .70, CU, add(CU, UP, -.4))
for d in ((1, 0, 0), (-1, 0, 0)): mesh(17.33, "Line", .64, [1.9, .5, .5], add(CU, [d[0] * 11.3, 0, 0]), (0, 0, 1), u, "gold", pin=3, fade=.05)
gather(17.6, 1.1, .36, "gold", blade(17.7, 4.5))
# and the moon comes apart
C2 = add(CU, UP, -.4)
tone(17.97, .22, "#fff6da", 0, .3, .45, 0, .2); blast(17.97, C2, 2.1, .6); shake(17.97, C2, 1.1, .6); light(17.97, C2, 60, 1.4, "gold", .4); burst(17.97, C2, (1, .1, 0), 4.2, .4)
line(17.97, C2, u, 3.6, .45, thick=1.6)
hl, hr = at(-36, 5, -26), at(36, 5, -12)
mesh(17.97, "MoonL", .97, MOON, C2, SIDE, NRM, "moon", pin=1, fade=.01, to=hl, ease="i", tumble=55); mesh(17.97, "MoonR", .97, MOON, C2, SIDE, NRM, "moon", pin=1, fade=.01, to=hr, ease="i", tumble=-55)
for p, k in ((hl, 1), (hr, 1)):
    blast(18.92, ground(p), 2.3, .7, M); slam(18.92, p, 2.6, M, 14); crack(18.92, p, 1.7, 3.5, M); burst(18.92, ground(p), UP, 3.4, .4, M); spire(18.95, p[0], p[2], 1.9, .9); shake(18.92, p, .6, .5)
# the mage answers with everything at once: five seals, lances through the falling rock
import math
PORT = [at(-17.5, 23 + 8.5 * math.sin(a), 4 + 9.5 * math.cos(a)) for a in (math.pi / 2 + i * 2 * math.pi / 5 for i in range(5))]
for i, p in enumerate(PORT): seal(18.12 + .04 * i, p, sub(at(12, 28, 2), p), .85, 2.25 - .04 * i, draw=.2, turn=3 * (-1) ** i, crown=False)
ghosts("A", "gold", *[w + d for w in (18.43, 18.73, 19.03) for d in (-.13, -.07, -.03)])
for i, w in enumerate((18.43, 18.73, 19.03)):
    miss = f(w - .13)["aChest"]; streak(w - .12, f(w - .17)["aHip"], f(w)["aHip"], "gold", .6)
    for j in (i, (i + 2) % 5, (i + 4) % 5): p = PORT[j]; q = add(p, sub(add(miss, [(j - 2) * 1.2, 0, 0]), p), 1.7); beam(w - .06 + .03 * (j % 3), .32, p, q, .6, grow=.06); burst(w - .04, p, sub(q, p), .9, .2, M)
    shake(w, miss, .2, .25)
# beam against blade
p, q = crystal(19.37), blade(19.4)
seal(19.12, [0, 1.2, -3.6], way(1), 1.5, 1.42, draw=.18, fade=.2, turn=5, ride="B"); gather(19.05, 1.3, .3, tip=1)
mesh(19.36, "Beam", 1.08, [1.55, 1.55, 1], p, sub(q, p), (0, 1, 0), M, between=1); f.slash(19.40, 1.6); burst(19.40, q, way(-1, .3), 2.2, .28, M); shake(19.4, q, .5)
for k, sp in enumerate(((.55, .25, 0), (-.55, .25, 0), (0, .75, 0), (0, -.6, 0))): mesh(19.42, "Beam", 1.0, [.55, .55, .62], q, sub(q, p), (0, 1, 0), M, split=sp)
for i in range(9): t = 19.47 + i * .105; burst(t, blade(t), [.6 * (-1) ** i, .7, .5], 1.3 + .1 * (i % 3), .18, "gold" if i % 2 else M); shake(t, q, .18, .15)
aura(19.40, 1.02, "A", 1.1); ghosts("A", "gold", 20.0, 20.1, 20.2, 20.3)
# nine cuts
q = f(20.43)["bChest"]; f.slash(20.43, 1.9, .26); burst(20.43, q, way(-1, .4), 2.2, .28); flash(20.43, "B", .08); shake(20.43, q, .45); blast(20.43, crystal(20.4), .5, .35, M)
tone(20.45, .98, "#fff0cf", -.55, .3, -.05, .05, .1); C = f(20.9)["bChest"]
STING = [(1, 0, .2), (-.8, .5, .5), (.3, -.8, .6), (.8, .3, -.7), (-1, -.2, -.2), (.5, .8, .4), (-.4, -.6, .8), (1, .4, -.3), (-.9, .5, -.1)]
for i, (ds, dy, dx) in enumerate(STING):
    t = 20.50 + i * .1; q = f(t)["bChest"]; d = way(ds, dy, dx); line(t - .02, q, d, 1.7, .36, "gold" if i % 3 else M, thick=.8); ghosts("A", "gold", t); burst(t, q, [d[2], .4, -d[0]], 1.1 + .06 * i, .18); shake(t, q, .16 + .02 * i, .14)
    if i % 2 == 0: flash(t, "B", .06)
# all the way down
k = f(21.5)["aHip"]; crest(21.18, add(k, UP, 6), [0, -1, 0], 2.3, .62, draw=.14, fade=.15, turn=5); gather(21.27, 1.5, .3, "gold", blade(21.5, 4.5))
q = f(21.63)["bChest"]; G = ground(f(21.80)["bChest"]); f.slash(21.63, 2.6, .3); line(21.63, q, UP, 3.2, .4, thick=1.3); burst(21.63, q, [0, -1, .3], 2.4, .28); flash(21.63, "B", .14); shake(21.63, q, .6, .3); ghosts("A", "gold", 21.6, 21.67)
streak(21.66, q, G, "gold", 1.5, .36); mesh(21.66, "Beam", .4, [.9, .9, length(sub(G, q)) / 30], q, sub(G, q), (1, 0, 0), "gold", grow=.12)
tone(21.77, .10, "#ffffff", -1, .6, 0, 0, 0); tone(21.87, .3, "#fff0c0", 0, .2, .35, 0, .28)
blast(21.80, G, 2.7, .75); slam(21.80, G, 3.0, stones=7); ring(21.90, G, 4.0, .55); crack(21.80, G, 1.9, 3.9, fade=.8); burst(21.80, G, UP, 4.4, .45); twister(21.83, G, 2.4, .6); rocks(21.82, G, 15, 10.5, 1.5, 3.4); light(21.8, add(G, UP, 5), 60, 1.6, "gold", .6); shake(21.8, G, 1.6, .9); lift(21.85, G, 22, 12, 9, 1.0, .9)
ring(22.27, f(22.30)["aHip"], 1.3, .38); rocks(22.27, f(22.30)["aHip"], 7, 3.6, 1.1, .8); shake(22.27, f(22.3)["aHip"], .3)
w = f(22.97)["bGrip"]; ring(22.93, w, .9, .34, M); seal(22.93, ground(w), UP, .8, .9, draw=.15, fade=.5, crown=False); rocks(22.93, w, 5, 1.6, .7, .8); shake(22.93, w, .12)
# 24.13 click
h = add(f(24.13)["aHip"], [-.8, .5, .8]); gather(23.80, .6, .33, "gold", h); burst(24.13, h, (1, .5, 0), .9, .22); ring(24.13, f(24.13)["aHip"], 1.6, .5); tone(24.13, .3, "#fff3d0", -.5, .25, .08, 0, .25)
z = add(f(24.13)["bChest"], UP, .8)
for i, (ds, dy, dx) in enumerate(((1, .35, .3), (-.8, .5, .5), (.3, 1, -.4), (.9, .15, -.8), (-.5, .9, .1), (1, .6, 0))): line(24.15 + .02 * i, z, way(ds, dy, dx), 1.3 + .1 * (i % 3), .42, thick=.9)
burst(24.17, z, UP, 2.6, .34); flash(24.17, "B", .12); light(24.17, z, 34, 1, "gold", .4); shake(24.17, z, .4)
ring(24.17, z, 2.2, .45); blast(24.19, z, .8, .5); [burst(24.25 + .07 * i, add(z, [0, 0, 1.6 * (i - 1.5)]), (.3 * (-1) ** i, 1, 0), 1.3, .26) for i in range(4)]
burst(24.45, add(f(24.17)["aChest"], [0, .3, 1.5]), UP, 1.5, .3); 
write("MageScene", sys.argv[2])
