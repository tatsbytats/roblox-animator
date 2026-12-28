# Measures the bandage and medkit clips and draws them with their props, without changing the place.
# STUDIO=... SCR=... COLS=7 ZOOM=6.5 python look_aid.py OUT.png "Bandage,BandageProne" "0,0.1,0.5" front
import os, sys, re, json
src = open("look_draw.py", encoding="utf-8").read()
out, names, when, view = sys.argv[1], sys.argv[2].split(","), sys.argv[3], sys.argv[4]
clips = open("2_clips.luau", encoding="utf-8").read().replace("\r\n", "\n")
cut = "---------------------------------------------------------------- bake"; clips = clips[:clips.index(cut)]
i = src.index("src, n1 = re.subn"); j = src.index("\nif \"melee: prone"); g = {"re": re, "src": clips}; exec(src[i:j], g); clips = g["src"]
props = open("../effects/aid_props.luau", encoding="utf-8").read()
code = clips + "\nlocal Props = (function()\n" + props + "\nend)()\nlocal WANT, TIMES = { " + ",".join(f'"{n}"' for n in names) + " }, { " + when + " }\n" + r'''
local by, res = {}, { frames = {}, num = {}, size = {} } for _, c in clips do by[c.name] = c end
for n, h in SIZE do res.size[n] = { h.X, h.Y, h.Z } end
local function pack(c) local o = { c:GetComponents() } for i, x in o do o[i] = math.round(x * 1000) / 1000 end return o end
local function inside(a, W, b) local o, h = W[b]:PointToObjectSpace(a), SIZE[b] local d = V(math.abs(o.X) - h.X, math.abs(o.Y) - h.Y, math.abs(o.Z) - h.Z) return d:Max(Vector3.zero).Magnitude + math.min(math.max(d.X, d.Y, d.Z), 0) end
for _, n in WANT do
	local c = assert(by[n], n)
	gap, reach = 0, -math.huge
	local turn, turnAt, prev, low, lowAt, rows = 0, "", nil, 9, "", {}
	local deep = {}
	local N = math.round(c.T * FPS)
	for i = 0, N do
		local t = c.T * i / N
		gap = 0
		local p = c.fn(t) local W = world(p)
		if gap > 0.06 then table.insert(rows, ("%.2f:%.2f"):format(t, gap)) end
		if prev then for k, cf in p do local _, a = (prev[k].Rotation:Inverse() * cf.Rotation):ToAxisAngle() a = math.deg(math.abs(a)) if a > turn then turn, turnAt = a, ("%s %.2f"):format(k, t) end end end
		prev = p
		for _, l in { "RightHand", "RightLowerArm", "LeftHand", "LeftLowerArm" } do
			local h = SIZE[l]
			local y = W[l].Y - (math.abs(W[l].RightVector.Y)*h.X + math.abs(W[l].UpVector.Y)*h.Y + math.abs(W[l].LookVector.Y)*h.Z)
			if y < low then low, lowAt = y, ("%s %.2f"):format(l, t) end
			for _, b in { "UpperTorso", "Head" } do for _, y in { -1, 0, 1 } do
				local d = inside(W[l] * V(0, y*h.Y, 0), W, b)
				local key = l .. " in " .. b if d < (deep[key] and deep[key][1] or 0.0) then deep[key] = { d, t } end
			end end
		end
		if n:find("Bandage") and t > 0.5 and t < 1.92 then
			local o = W.LeftLowerArm:PointToObjectSpace(W.RightHand.Position) local d = math.max(math.abs(o.X), math.abs(o.Z)) local key = "fist from the forearm's middle" if d < (deep[key] and deep[key][1] or 9) then deep[key] = { d, t } end
		end
	end
	local worst = {} for k, v in deep do table.insert(worst, ("%s %.2f at %.2f"):format(k, v[1], v[2])) end table.sort(worst)
	table.insert(res.num, ("%-13s %.2f s | fastest joint %.0f (%s) | arms lowest %.2f (%s) | fist misses its place: %s | %s"):format(n, c.T, turn, turnAt, low, lowAt, #rows == 0 and "never" or #rows .. " frames " .. table.concat(rows, " "):sub(1, 160), table.concat(worst, ", ")))
	for _, t in TIMES do
		t = math.min(t, c.T)
		local p = c.fn(t) local W, o = world(p), {} for _, k in ORDER do o[k] = pack(W[k]) end
		local function limb(name) if name == "HumanoidRootPart" then return CFrame.new(0, 3, 0), V(2,2,1) end return W[name], SIZE[name]*2 end
		local at, scale, line, mist = Props.layout(n:gsub("Prone", ""), t, limb, n:find("Prone") ~= nil)
		local list = {}
		for name, cf in at do
			local spec = Props.PARTS[name]
			if typeof(cf) == "Vector3" then local s = SIZE.LeftLowerArm*2 cf = W.LeftLowerArm * CFrame.new(cf * V(s.X/2 + 0.06, 0, s.Z/2 + 0.06)) * CFrame.lookAlong(Vector3.zero, cf, Vector3.yAxis) * CFrame.Angles(0, 0, rad(90)) end
			local size = if spec then spec[1] else V(SIZE.LeftLowerArm.X*2 + 0.09, SIZE.LeftLowerArm.Y*2*0.27, SIZE.LeftLowerArm.Z*2 + 0.09)
			size *= scale[name] or Vector3.one
			local col = spec and spec[2] or Color3.fromRGB(236, 233, 224)
			table.insert(list, { at = pack(cf), size = { math.round(size.X*500)/1000, math.round(size.Y*500)/1000, math.round(size.Z*500)/1000 }, col = { col.R*255//1, col.G*255//1, col.B*255//1 }, round = spec and spec[3] ~= nil })
		end
		table.insert(res.frames, { name = n, t = t, parts = o, props = list, line = line and { { line[1].X, line[1].Y, line[1].Z }, { line[2].X, line[2].Y, line[2].Z } }, mist = mist })
	end
end
local text = game:GetService("HttpService"):JSONEncode(res) return (text:gsub("(%-?%d+%.%d%d%d)%d+", "%1"))'''
from importlib import util
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
import math
from PIL import Image, ImageDraw
s = Studio(os.environ.get("STUDIO")); raw = s.lua(code, "Edit", 100); s.close()
try: res = json.loads(raw)
except ValueError: sys.exit(raw[:1500])
print("\n".join(res["num"]))
if out == "-": sys.exit()
S = 300; ZOOM = float(os.environ.get("ZOOM", 6.5)); LY = float(os.environ.get("LOOKY", 3.4))
yaw, pitch = {"side": (-90, 10), "front": (0, 14), "34": (-40, 24), "l34": (40, 24), "back": (180, 26), "b34": (-150, 24), "top": (0, 80)}[view]
ca, sa, cb, sb = math.cos(math.radians(yaw)), math.sin(math.radians(yaw)), math.cos(math.radians(pitch)), math.sin(math.radians(pitch))
def turn(x, y, z): x, z = -x, -z; x, z = ca*x + sa*z, -sa*x + ca*z; return x, cb*y - sb*z, sb*y + cb*z
FACES = [(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]
def draw(fr):
    im = Image.new("RGB", (S*2, S*2), (196, 204, 212)); d = ImageDraw.Draw(im); scale = 2*S/ZOOM; polys = []; low = "Prone" in fr["name"]
    ly, lz = (1.2, -1.2) if low else (LY, -0.4)
    def P(w): x, y, z = turn(w[0], w[1] - ly, w[2] - lz); return S + x*scale, S - y*scale, z
    def add(c, vs, fs, col):
        r = c[3:]; v = [(c[0]+r[0]*a+r[1]*b+r[2]*e, c[1]+r[3]*a+r[4]*b+r[5]*e, c[2]+r[6]*a+r[7]*b+r[8]*e) for a, b, e in vs]; p = [P(w) for w in v]; mid = [sum(w[i] for w in v)/len(v) for i in range(3)]
        for f in fs:
            q = [v[i] for i in f]; a, b, e = q[0], q[1], q[2]; u, w = [b[i]-a[i] for i in range(3)], [e[i]-a[i] for i in range(3)]
            nn = (u[1]*w[2]-u[2]*w[1], u[2]*w[0]-u[0]*w[2], u[0]*w[1]-u[1]*w[0]); l = math.sqrt(sum(i*i for i in nn))
            if l < 1e-9: continue
            nn = [i/l for i in nn]; o = [sum(k[i] for k in q)/len(q) - mid[i] for i in range(3)]
            if sum(i*j for i, j in zip(nn, o)) < 0: nn = [-i for i in nn]
            if turn(*nn)[2] <= 0: continue
            k = 0.55 + 0.45*max(0, sum(i*j for i, j in zip(nn, (0.35, 0.85, -0.4))))
            polys.append((sum(p[i][2] for i in f)/len(f), [p[i][:2] for i in f], tuple(int(x*k) for x in col)))
    def cut(h, n=1): return [(x*h[0], y*h[1], z*h[2]) for x in (-1,1) for y in (-1,1) for z in (-1,1)]
    def fine(c, h, col, m=4):      # small faces sort better
        r = c[3:]
        for ax in range(3):
            i, j = [k for k in range(3) if k != ax]
            for sgn in (-1, 1):
                for a in range(m):
                    for b in range(m):
                        vs = []
                        for da, db in ((0,0),(1,0),(1,1),(0,1)):
                            q = [0,0,0]; q[ax] = sgn*h[ax]; q[i] = h[i]*(2*(a+da)/m - 1); q[j] = h[j]*(2*(b+db)/m - 1); vs.append(tuple(q))
                        nn = [r[3*k+ax]*sgn for k in range(3)]
                        if turn(*nn)[2] <= 0: continue
                        k = 0.55 + 0.45*max(0, sum(x*y for x, y in zip(nn, (0.35, 0.85, -0.4))))
                        w = [(c[0]+r[0]*x+r[1]*y+r[2]*z, c[1]+r[3]*x+r[4]*y+r[5]*z, c[2]+r[6]*x+r[7]*y+r[8]*z) for x, y, z in vs]; p = [P(q) for q in w]
                        polys.append((sum(q[2] for q in p)/4, [q[:2] for q in p], tuple(int(x*k) for x in col)))
    for n, c in fr["parts"].items():
        col = (225,214,190) if n.startswith("Left") else (150,120,90) if n.startswith("Right") else (225,180,140) if n == "Head" else (200,80,60)
        fine(c, res["size"][n], col)
    for q in fr["props"]:
        h = q["size"]
        if q.get("round"):
            n = 14; ring = [(math.cos(2*math.pi*i/n)*h[1], math.sin(2*math.pi*i/n)*h[2]) for i in range(n)]
            vs = [(-h[0], a, b) for a, b in ring] + [(h[0], a, b) for a, b in ring]
            add(q["at"], vs, [tuple(range(n)), tuple(range(n, 2*n))] + [(i, (i+1)%n, n+(i+1)%n, n+i) for i in range(n)], q["col"])
        else: fine(q["at"], h, q["col"], 3)
    if fr.get("line"):
        a, b = P(fr["line"][0]), P(fr["line"][1]); polys.append(((a[2]+b[2])/2 + 0.2, None, (a, b)))
    for _, pts, col in sorted(polys, key=lambda i: i[0]):
        if pts is None: d.line([col[0][:2], col[1][:2]], fill=(250,250,245), width=int(0.3*scale))
        else: d.polygon(pts, fill=col)
    im = im.resize((S, S), Image.LANCZOS); d = ImageDraw.Draw(im); d.text((6, 4), f'{fr["name"]} {fr["t"]:.2f}' + ("  spray" if fr["mist"] else ""), fill=(20,20,24)); return im
fr = res["frames"]; cols = int(os.environ.get("COLS", 7))
sheet = Image.new("RGB", (S*cols, S*math.ceil(len(fr)/cols)))
for i, f in enumerate(fr): sheet.paste(draw(f), ((i%cols)*S, (i//cols)*S))
sheet.save(out)
