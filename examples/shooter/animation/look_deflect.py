# Draws and measures the Breakwater's deflecting clips without the Studio window, before they are baked.
# python look_deflect.py OUT.png "Cut1,Cut2" -  "0,0.25,0.5,0.75" (parts of the clip) [side|front|34|top|back]      OUT = - : numbers only
import os, sys, json, math
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
out, names, move, when = sys.argv[1:5]; view = sys.argv[5] if len(sys.argv) > 5 else "34"
SCR = os.environ["SCR"]
KIND = dict(Knife="CombatKnife", Butterfly="ButterflyKnife", Axe="FireAxe", Blunt="Sledgehammer", Bat="BaseballBat", Baton="PoliceBaton", Shovel="FoldingShovel")
ALL = "Breakwater Katana Machete Kukri Butterfly Knife Karambit Tomahawk Baton Bat Crowbar Axe Shovel Blunt".split()
names = "Guard Cut1 Cut2 Cut3 Cut4 CutHeavy CutBreak".split() if names == "all" else names.split(",")
src = open("2_clips.luau", encoding="utf-8").read().replace("\r\n", "\n")
cut = "---------------------------------------------------------------- bake"; assert src.count(cut) == 1
src = src[:src.index(cut)]
if "melee: prone and crawl" not in src:      # once it was a file of its own
    at = "local P = Enum.AnimationPriority\n"; assert src.count(at) == 1
    src = src.replace(at, open("melee_prone.part.luau", encoding="utf-8").read().replace("\r\n", "\n") + at)
code = src + "local WANT, TIMES = { " + ",".join(f'"Breakwater{n}"' for n in names) + " }, { " + when + " }\n" + '''
local by, res = {}, { frames = {}, num = {}, size = {} } for _, c in clips do by[c.name] = c end
for n, h in SIZE do res.size[n] = { h.X, h.Y, h.Z } end
local function pack(c) local o = { c:GetComponents() } for i, x in o do o[i] = math.round(x * 1000) / 1000 end return o end
for _, n in WANT do
	local c = assert(by[n], n)
	c.pts = by.BreakwaterProne.pts c.lying = c.lying or {} c.lying.missL = 0 c.lying.bend, c.lying.miss, c.lying.a0, c.lying.a1, c.lying.most = 0, 0, nil, nil, nil reach = -math.huge
	local low, who, tip, turn, turnAt, prev, elbow, slip, hands = 99, "", 99, 0, "", nil, 99, 0, {}
	local N = math.round(c.T * FPS)
	local near, nearWho = 9, ''
	for i = 0, N do
		local p = c.fn((c.loop and i == N) and 0 or c.T * i / N)
		local y, w = lowest(p) if y < low then low, who = y, ("%s %.2f"):format(w, i / N) end
		local W = world(p)
		local g = W.RightHand * GRIP * (p.Handle or CFrame.identity)
		for _, q in c.pts or { V(0, -(c.claw or 0), 0) } do local a = (if c.pts then g * CFrame.fromMatrix(Vector3.zero, Vector3.xAxis, BLADE.Unit) * q else g * q).Y tip = math.min(tip, a) end
		for _, s in { "Left", "Right" } do elbow = math.min(elbow, (W[s .. "LowerArm"] * CFrame.new(0, SIZE[s .. "LowerArm"].Y, 0)).Y) end
		-- how near the weapon comes to the head and to the free arm (below 0 = inside)
		if c.pts then for q = 0, 24 do
			local at = c.pts[1]:Lerp(c.pts[6], q / 24)
			local w0 = g * CFrame.fromMatrix(Vector3.zero, Vector3.xAxis, BLADE.Unit) * at
			for _, n in { "LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg", "Head", "LeftLowerArm", "LeftUpperArm", "LeftHand", "UpperTorso", "RightUpperArm" } do
				if n:find("Left") and not c.name:find("Break") and not c.name:find("Kat") and not c.name:find("Mach") and not c.name:find("Kuk") and not c.name:find("Butt") and not c.name:find("Tom") then continue end
				local o, h = W[n]:PointToObjectSpace(w0), SIZE[n]
				local d = Vector3.new(math.abs(o.X) - h.X, math.abs(o.Y) - h.Y, math.abs(o.Z) - h.Z)
				local far = d:Max(Vector3.zero).Magnitude + math.min(math.max(d.X, d.Y, d.Z), 0)
				if far < (near or 9) then near, nearWho = far, ("%s %.2f"):format(n, i / N) end
			end
		end end
		if prev then for k, cf in p do local _, a = (prev[k].Rotation:Inverse() * cf.Rotation):ToAxisAngle() a = math.deg(math.abs(a)) if a > turn then turn, turnAt = a, ("%s %.2f"):format(k, i / N) end end end
		prev = p
		table.insert(hands, W.RightHand.Position)
	end
	-- how much the planted right fist slips on the floor
	if c.speed then for i = 1, math.floor(0.33 * N) do slip = math.max(slip, math.abs((hands[i + 1] - hands[i]).Z - c.speed / FPS)) end end
	table.insert(res.num, ("%-16s lowest %.2f (%s)  weapon %.2f  elbow %.2f  wrist %.0f  hands miss %.2f, left %.2f  arm %.2f  fastest %.0f (%s)%s"):format(n, low, who, tip, elbow, c.lying.bend, c.lying.miss, c.lying.missL, reach, turn, turnAt, (c.speed and ("  fist slips %.2f a frame"):format(slip) or "") .. ("  nearest to the body %.2f (%s)"):format(near, nearWho)))
	if n:find('Cut') then local p = c.fn(CROSS) local W = world(p) local g = W.RightHand * GRIP * (p.Handle or CFrame.identity) local best, where = 9, nil
		for q = 0, 60 do local w = g * CFrame.fromMatrix(Vector3.zero, Vector3.xAxis, BLADE.Unit) * c.pts[1]:Lerp(c.pts[6], q / 60) local d = math.abs(w.X) if d < best then best, where = d, w end end
		local bend = 0 for i = 0, N do local q = c.fn(c.T * i / N) bend = math.max(bend, math.deg(math.acos(math.clamp(q.RightHand.UpVector.Y, -1, 1)))) end
		table.insert(res.num, ('   on the bullet line at %.2f %.2f %.2f (off %.2f), wrist %.0f, grip misses %.2f, start %s end %s'):format(where.X, where.Y, where.Z, best, bend, sword.miss, 'ok', 'ok')) end
	for _, u in TIMES do local p = c.fn(c.T * u) local W, o = world(p), {} for _, k in ORDER do o[k] = pack(W[k]) end table.insert(res.frames, { name = n, t = u, parts = o, grip = pack(W.RightHand * GRIP * (p.Handle or CFrame.identity)), chest = pack(chestOf(p)) }) end
end
return game:GetService("HttpService"):JSONEncode(res)'''
s = Studio(os.environ.get("STUDIO")); raw = s.lua(code, "Edit", 100); s.close()
try: res = json.loads(raw)
except ValueError: sys.exit(raw[:1500])
print("\n".join(res["num"]))
c = res["frames"][0]["chest"]; print("right shoulder at", [round(c[i] + c[3 + 3*i] * 1 + c[4 + 3*i] * 1.363, 2) for i in range(3)])
weapons = json.load(open(f"{SCR}/weapons.json"))
def rot(ax, deg):
    a = math.radians(deg); c, s = math.cos(a), math.sin(a)
    return [1,0,0, 0,c,-s, 0,s,c] if ax == "x" else [c,-s,0, s,c,0, 0,0,1]
def hold_of(k): return [1,0,0,0,1,0,0,0,1] if k == "Breakwater" else rot("z", 180) if k in ("CombatKnife", "Karambit") else rot("x", -40)
low = {}
for fr in res["frames"]:      # the weapon's real shape against the floor, at the times asked for
    k = "Breakwater"; h, g = hold_of(k), fr["grip"]; r = g[3:]
    row = [sum(r[3 + q] * h[3*q + j] for q in range(3)) for j in range(3)]
    y = min(g[1] + sum(row[j] * v[j] for j in range(3)) for part in weapons[k] for v in part["v"])
    if y < low.get(fr["name"], (9,))[0]: low[fr["name"]] = (y, fr["t"])
print("real weapon lowest: " + ", ".join(f"{n} {y:.2f} at {t}" for n, (y, t) in low.items()))
if out == "-": sys.exit()
S = 380; ZOOM = float(os.environ.get('ZOOM', 7.5))
yaw, pitch = {"side": (-90, 10), "front": (0, 12), "34": (-40, 26), "top": (0, 88), "back": (180, 26), "l34": (40, 26), "b34": (-145, 28)}[view]
ca, sa, cb, sb = math.cos(math.radians(yaw)), math.sin(math.radians(yaw)), math.cos(math.radians(pitch)), math.sin(math.radians(pitch))
def turn(x, y, z):      # he looks along -z; yaw 0 is seen from the front
    x, z = -x, -z
    x, z = ca * x + sa * z, -sa * x + ca * z
    return x, cb * y - sb * z, sb * y + cb * z
FACES = [(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]
def draw(fr):
    im = Image.new("RGB", (S, S), (196, 204, 212)); d = ImageDraw.Draw(im); scale = S / ZOOM
    def P(w): x, y, z = turn(w[0], w[1] - 0.6, w[2] + 0.7); return S/2 + x*scale, S/2 - y*scale, z
    d.polygon([P(w)[:2] for w in ((-30,0,-30),(30,0,-30),(30,0,30),(-30,0,30))], fill=(150,154,160))
    for i in range(-8, 9):
        d.line([P((i,0,-8))[:2], P((i,0,8))[:2]], fill=(140,144,150)); d.line([P((-8,0,i))[:2], P((8,0,i))[:2]], fill=(140,144,150))
    polys = []
    def add(c, vs, fs, col):
        r = c[3:]; v = [(c[0]+r[0]*a+r[1]*b+r[2]*e, c[1]+r[3]*a+r[4]*b+r[5]*e, c[2]+r[6]*a+r[7]*b+r[8]*e) for a, b, e in vs]; p = [P(w) for w in v]
        for f in fs:
            a, b, e = v[f[0]], v[f[1]], v[f[2]]; u, w = [b[i]-a[i] for i in range(3)], [e[i]-a[i] for i in range(3)]
            nn = (u[1]*w[2]-u[2]*w[1], u[2]*w[0]-u[0]*w[2], u[0]*w[1]-u[1]*w[0]); l = math.sqrt(sum(i*i for i in nn))
            if l < 1e-9: continue
            nn = [i/l for i in nn]; k = 0.55 + 0.45*max(0, sum(i*j for i, j in zip(nn, (0.35, 0.85, -0.4))))
            under = min(v[i][1] for i in f) < -0.06
            polys.append((sum(p[i][2] for i in f)/len(f), [p[i][:2] for i in f], tuple(int(x*k) for x in ((230,60,60) if under else col))))
    for n, c in fr["parts"].items():
        h = res["size"][n]; vs = [(x*h[0], y*h[1], z*h[2]) for x in (-1,1) for y in (-1,1) for z in (-1,1)]
        col = (150,156,166) if n.startswith("Left") else (112,118,130) if n.startswith("Right") else (205,180,150) if n == "Head" else (90,120,160)
        add(c, vs, FACES, col)
    k = "Breakwater"
    hold = [1,0,0,0,1,0,0,0,1] if k == "Breakwater" else rot("z", 180) if k in ("CombatKnife", "Karambit") else rot("x", -40)
    g = fr["grip"]; r = g[3:]; m = [sum(r[3*i+k2]*hold[3*k2+j] for k2 in range(3)) for i in range(3) for j in range(3)]
    for part in weapons[k]: add(g[:3] + m, part["v"], part["f"], (226, 150, 40))
    for _, pts, col in sorted(polys, key=lambda i: i[0]): d.polygon(pts, fill=col)
    d.text((6, 4), f'{fr["name"]} {fr["t"]:.2f}', fill=(20,20,24)); return im
fr = res["frames"]; cols = int(os.environ.get('COLS', 0)) or (len(when.split(",")) if len(names) > 1 and len(when.split(",")) > 1 else 5)
sheet = Image.new("RGB", (S*cols, S*math.ceil(len(fr)/cols)))
for i, f in enumerate(fr): sheet.paste(draw(f), ((i%cols)*S, (i//cols)*S))
sheet.save(out)
