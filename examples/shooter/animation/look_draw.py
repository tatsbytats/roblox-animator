# Draws and measures the melee draws without the Studio window, before they are baked. Reads only, works in any open place.
# python look_draw.py OUT.png "Katana,Bat" "0,0.08,0.15" (seconds; E = the end) [side|front|34|...]      OUT = - : numbers only
import os, sys, json, math
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
out, names, when = sys.argv[1:4]; move = "Draw"; view = sys.argv[4] if len(sys.argv) > 4 else "34"
SCR = os.environ["SCR"]
KIND = dict(Knife="CombatKnife", Butterfly="ButterflyKnife", Axe="FireAxe", Blunt="Sledgehammer", Bat="BaseballBat", Baton="PoliceBaton", Shovel="FoldingShovel")
ALL = "Breakwater Katana Machete Kukri Butterfly Knife Karambit Tomahawk Baton Bat Crowbar Axe Shovel Blunt".split()
names = ALL if names == "all" else names.split(",")
src = open("2_clips.luau", encoding="utf-8").read().replace("\r\n", "\n")
cut = "---------------------------------------------------------------- bake"; assert src.count(cut) == 1
src = src[:src.index(cut)]
import re      # no floor needed: the floor's figures are this same default body, kept in memory only
src, n1 = re.subn(r'local ROOM = assert.*\n', '', src, count=1); src, n2 = re.subn(r'local MODEL = ROOM.*\n', 'local LOOKS = Instance.new("HumanoidDescription") LOOKS.BodyTypeScale, LOOKS.ProportionScale = 0, 0 local MODEL = game:GetService("Players"):CreateHumanoidModelFromDescriptionAsync(LOOKS, Enum.HumanoidRigType.R15)\n', src, count=1); assert n1 == n2 == 1
if "melee: prone and crawl" not in src:      # once it was a file of its own
    at = "local P = Enum.AnimationPriority\n"; assert src.count(at) == 1
    src = src.replace(at, open("melee_prone.part.luau", encoding="utf-8").read().replace("\r\n", "\n") + at)
code = src + "local WANT, TIMES = { " + ",".join(f'"{n}{move}"' for n in names) + " }, { " + when.replace("E", "99") + " }\n" + '''
local by, res = {}, { frames = {}, num = {}, size = {} } for _, c in clips do by[c.name] = c end
for n, h in SIZE do res.size[n] = { h.X, h.Y, h.Z } end
local function pack(c) local o = { c:GetComponents() } for i, x in o do o[i] = math.round(x * 1000) / 1000 end return o end
-- the butterfly knife lies in the fist like this, and its poses turn it from there
function parts3(W, p) local K = W.RightHand * GRIP * CFrame.Angles(rad(50) - pi/2, 0, 0) * (p.Handle or CFrame.identity) local a, b = CFrame.new(0, 0.484, -0.062), CFrame.new(0, 0.484, 0.062)
	return K, K * a * (p.HandleA or CFrame.identity) * a:Inverse(), K * b * (p.HandleB or CFrame.identity) * b:Inverse() end
local function held(c, p) local h = p.Handle or CFrame.identity if c.name:find("Karambit") or c.name:find("^Knife") then return CFrame.new(0, 0.6, 0) * h * CFrame.new(0, -0.6, 0) end return h end
for _, n in WANT do
	local c = assert(by[n], n)
	local rest = assert(by[(n:gsub("Draw", "Idle"):gsub("BreakwaterIdle", "SwordIdle"))], n .. " idle").fn(0)
	heft.miss, reach = 0, -math.huge
	local low, who, tip, tipAt, turn, turnAt, near, nearWho, prev, rows = 99, "", 99, 0, 0, "", 9, "", nil, {}
	local N, fastTip, fastAt, was = math.round(c.T * FPS), 0, 0, nil
	for i = 0, N do
		local p = c.fn(c.T * i / N)
		local y, w = lowest(p) if y < low then low, who = y, ("%s %.2f"):format(w, c.T * i / N) end
		local W = world(p)
		local g = W.RightHand * GRIP * held(c, p)
		local far
		for _, q in c.pts or { V(0, -(c.claw or 0), 0) } do
			local a = if c.pts then g * CFrame.fromMatrix(Vector3.zero, Vector3.xAxis, BLADE.Unit) * q else g * q
			far = far or a if a.Y < tip then tip, tipAt = a.Y, c.T * i / N end
			for _, b in { "Head", "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } do
				local o, h = W[b]:PointToObjectSpace(a), SIZE[b]
				local d = Vector3.new(math.abs(o.X) - h.X, math.abs(o.Y) - h.Y, math.abs(o.Z) - h.Z)
				local off = d:Max(Vector3.zero).Magnitude + math.min(math.max(d.X, d.Y, d.Z), 0)
				if off < near then near, nearWho = off, ("%s %.2f"):format(b, c.T * i / N) end
			end
		end
		if was and (far - was).Magnitude > fastTip then fastTip, fastAt = (far - was).Magnitude, c.T * i / N end was = far
		if prev then for k, cf in p do if prev[k] and k ~= "Handle" then local _, a = (prev[k].Rotation:Inverse() * cf.Rotation):ToAxisAngle() a = math.deg(math.abs(a)) if a > turn then turn, turnAt = a, ("%s %.2f"):format(k, c.T * i / N) end end end end
		prev = p
		if c.name:find("^Butterfly") and i > 0 then
			local K, A, B = parts3(W, p)
			local close, whom = 9, ""
			for _, a in { K * V(0,1.3,0), K * V(0,0.9,0), K * V(0,0.48,0), A * V(0,0,-0.06), A * V(0,-0.55,-0.06), B * V(0,0,0.06), B * V(0,-0.5,0.06) } do for b, h in SIZE do if b ~= "RightHand" then local o = W[b]:PointToObjectSpace(a) local d = Vector3.new(math.abs(o.X) - h.X, math.abs(o.Y) - h.Y, math.abs(o.Z) - h.Z) local off = d:Max(Vector3.zero).Magnitude + math.min(math.max(d.X, d.Y, d.Z), 0) if off < close then close, whom = off, b end end end end
			local x, m = K.XVector, K * V(0, 0.4, 0)
			table.insert(rows, ("  %.3f  at %.2f %.2f %.2f  points %.2f %.2f %.2f  flat side %.2f %.2f %.2f  from the hand %.2f  nearest %s %.2f"):format(c.T*i/N, m.X, m.Y, m.Z, K.YVector.X, K.YVector.Y, K.YVector.Z, x.X, x.Y, x.Z, (W.RightHand * GRIP).Position:Lerp(A.Position, 0):Dot(Vector3.zero) + ((W.RightHand * GRIP).Position - A.Position).Magnitude, whom, close))
		end
		if c.name:find("^Knife") and p.Handle and p.Handle.Position.Magnitude + select(2, p.Handle:ToAxisAngle()) > 0.05 then      -- in the air
			local close, whom = 9, ""
			for q = -0.45, 1.75, 0.2 do local a = g * V(0, -q, 0) for b, h in SIZE do local o = W[b]:PointToObjectSpace(a) local d = Vector3.new(math.abs(o.X) - h.X, math.abs(o.Y) - h.Y, math.abs(o.Z) - h.Z) local off = d:Max(Vector3.zero).Magnitude + math.min(math.max(d.X, d.Y, d.Z), 0) if off < close then close, whom = off, b end end end
			local m = g * V(0, -0.45, 0) local bl = g:VectorToWorldSpace(V(0, -1, 0))
			table.insert(rows, ("  air %.3f  middle %.2f %.2f %.2f  blade %.2f %.2f %.2f  hand away %.2f  nearest %s %.2f"):format(c.T*i/N, m.X, m.Y, m.Z, bl.X, bl.Y, bl.Z, (m - W.RightHand * GRIP * V(0, -0.45, 0)).Magnitude, whom, close))
		end
	end
	local still = 9      -- how near the weapon is to the body in the approved stance
	do local W = world(rest) local g = W.RightHand * GRIP * held(c, rest) for _, q in c.pts or { V(0, -(c.claw or 0), 0) } do local a = if c.pts then g * CFrame.fromMatrix(Vector3.zero, Vector3.xAxis, BLADE.Unit) * q else g * q
		for _, b in { "Head", "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } do local o, h = W[b]:PointToObjectSpace(a), SIZE[b] local d = Vector3.new(math.abs(o.X) - h.X, math.abs(o.Y) - h.Y, math.abs(o.Z) - h.Z) still = math.min(still, d:Max(Vector3.zero).Magnitude + math.min(math.max(d.X, d.Y, d.Z), 0)) end end end
	nearWho ..= (", standing %.2f"):format(still)
	low = low - lowest(rest)      -- against the approved stance
	local gap, gapWho = 0, "" for k, cf in rest do if prev[k] then local _, a = (prev[k].Rotation:Inverse() * cf.Rotation):ToAxisAngle() a = math.deg(math.abs(a)) if a > gap then gap, gapWho = a, k end end end
	table.insert(res.num, ("%-15s %.2f s  body below the stance %.2f (%s)  weapon lowest %.2f at %.2f  nearest body %.2f (%s)  miss %.2f  fastest joint %.0f (%s)  tip %.1f studs a frame at %.2f  ends %.1f deg off the stance %s"):format(n, c.T, low, who, tip, tipAt, near, nearWho, heft.miss, turn, turnAt, fastTip, fastAt, gap, gapWho))
	if #rows > 0 then res.num[#res.num] ..= "\\n" .. table.concat(rows, "\\n") end
	for _, u in TIMES do u = math.min(u, c.T) local p = c.fn(u) local W, o = world(p), {} for _, k in ORDER do o[k] = pack(W[k]) end table.insert(res.frames, { name = n, t = u, parts = o, grip = pack(W.RightHand * GRIP * held(c, p)), three = if c.name:find("^Butterfly") then (function() local x, y, z = parts3(W, p) return { pack(x), pack(y), pack(z) } end)() else nil, chest = pack(W.UpperTorso) }) end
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
    n = fr["name"].replace("Draw", ""); k = KIND.get(n, n)
    if k not in weapons: continue
    h, g = hold_of(k), fr["grip"]; r = g[3:]
    row = [sum(r[3 + q] * h[3*q + j] for q in range(3)) for j in range(3)]
    y = min(g[1] + sum(row[j] * v[j] for j in range(3)) for part in weapons[k] for v in part["v"])
    if y < low.get(fr["name"], (9,))[0]: low[fr["name"]] = (y, fr["t"])
print("real weapon lowest: " + ", ".join(f"{n} {y:.2f} at {t}" for n, (y, t) in low.items()))
if out == "-": sys.exit()
WATER = 3.3; TIP = 0.0
S = 300; ZOOM = float(os.environ.get('ZOOM', 7.5))
yaw, pitch = {"side": (-90, 10), "front": (0, 12), "34": (-40, 26), "top": (0, 88), "back": (180, 26), "l34": (40, 26), "b34": (-145, 28)}[view]
ca, sa, cb, sb = math.cos(math.radians(yaw)), math.sin(math.radians(yaw)), math.cos(math.radians(pitch)), math.sin(math.radians(pitch))
def turn(x, y, z):      # he looks along -z; yaw 0 is seen from the front
    x, z = -x, -z
    x, z = ca * x + sa * z, -sa * x + ca * z
    return x, cb * y - sb * z, sb * y + cb * z
FACES = [(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]
def draw(fr):
    im = Image.new("RGB", (S, S), (196, 204, 212)); d = ImageDraw.Draw(im); scale = S / ZOOM
    def P(w): x, y, z = turn(w[0], w[1] - 2.6, w[2] + 0.5); return S/2 + x*scale, S/2 - y*scale, z
    polys = []
    def add(c, vs, fs, col):
        r = c[3:]; v = [(c[0]+r[0]*a+r[1]*b+r[2]*e, c[1]+r[3]*a+r[4]*b+r[5]*e, c[2]+r[6]*a+r[7]*b+r[8]*e) for a, b, e in vs]; p = [P(w) for w in v]
        for f in fs:
            a, b, e = v[f[0]], v[f[1]], v[f[2]]; u, w = [b[i]-a[i] for i in range(3)], [e[i]-a[i] for i in range(3)]
            nn = (u[1]*w[2]-u[2]*w[1], u[2]*w[0]-u[0]*w[2], u[0]*w[1]-u[1]*w[0]); l = math.sqrt(sum(i*i for i in nn))
            if l < 1e-9: continue
            nn = [i/l for i in nn]; k = 0.55 + 0.45*max(0, sum(i*j for i, j in zip(nn, (0.35, 0.85, -0.4))))
            under = False
            polys.append((sum(p[i][2] for i in f)/len(f), [p[i][:2] for i in f], tuple(int(x*k) for x in ((230,60,60) if under else col))))
    for n, c in fr["parts"].items():
        h = res["size"][n]; vs = [(x*h[0], y*h[1], z*h[2]) for x in (-1,1) for y in (-1,1) for z in (-1,1)]
        col = (235,225,205) if n.startswith("Left") else (150,120,90) if n.startswith("Right") else (225,180,140) if n == "Head" else (200,80,60)
        add(c, vs, FACES, col)
    set_ = fr["name"].replace("Draw", ""); k = KIND.get(set_, set_)
    hold = [1,0,0,0,1,0,0,0,1] if k == "Breakwater" else rot("z", 180) if k in ("CombatKnife", "Karambit") else rot("x", -40)
    g = fr["grip"]; r = g[3:]; m = [sum(r[3*i+k2]*hold[3*k2+j] for k2 in range(3)) for i in range(3) for j in range(3)]
    if k == 'Pistol': add(g[:3] + r, [(x*0.09, y*0.3 - 0.05, z*0.14) for x in (-1,1) for y in (-1,1) for z in (-1,1)], FACES, (226,150,40)); add(g[:3] + r, [(x*0.09, 0.28 + y*0.12, -0.35 + z*0.62) for x in (-1,1) for y in (-1,1) for z in (-1,1)], FACES, (226,150,40))
    if fr.get("three"):
        for part, at, col in zip(weapons[k], fr["three"], ((250, 225, 120), (226, 120, 30), (90, 90, 160))): add(at, part["v"], part["f"], col)
    else:
        for part in weapons.get(k, []): add(g[:3] + m, part["v"], part["f"], (226, 150, 40))
    for _, pts, col in sorted(polys, key=lambda i: i[0]): d.polygon(pts, fill=col)
    d.text((6, 4), f'{fr["name"]} {fr["t"]:.2f}', fill=(20,20,24)); return im
def tip(c):      # about the root, 2.8 up
    a, b = math.cos(-TIP), math.sin(-TIP); m = [1,0,0, 0,a,-b, 0,b,a]; p = (c[0], c[1] - 2.8, c[2]); r = c[3:]
    return [sum(m[3*i+k]*p[k] for k in range(3)) + (2.8 if i == 1 else 0) for i in range(3)] + [sum(m[3*i+k]*r[3*k+j] for k in range(3)) for i in range(3) for j in range(3)]
for f in res["frames"]: f["parts"] = {n: tip(c) for n, c in f["parts"].items()}; f["grip"] = tip(f["grip"]); f["three"] = [tip(c) for c in f["three"]] if f.get("three") else None
fr = res["frames"]; cols = int(os.environ.get('COLS', 0)) or (len(when.split(",")) if len(names) > 1 and len(when.split(",")) > 1 else 5)
sheet = Image.new("RGB", (S*cols, S*math.ceil(len(fr)/cols)))
for i, f in enumerate(fr): sheet.paste(draw(f), ((i%cols)*S, (i//cols)*S))
sheet.save(out)
