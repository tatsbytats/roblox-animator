# Draws an enemy's figures without the Studio window, so a running playtest is left alone: its real shapes, posed by its real Moves on a hidden copy.
# python draw_mob.py OUT.png|OUT.gif KIND "Threat:2.45;Sting:1.75,2.0" [side|front|34] [mood]     for a gif: "Sting:1.2-3.4" one stretch, 20 pictures a second
import os, sys, json, math
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
q = lambda p: "[====[" + open(p, encoding="utf-8").read().replace("\r\n", "\n") + "]====]"
out, KIND, plan = sys.argv[1:4]
view = sys.argv[4] if len(sys.argv) > 4 else "side"
mood = sys.argv[5] if len(sys.argv) > 5 else ""
SCR = os.environ["SCR"]
s = Studio(os.environ.get("STUDIO"))
cache = f"{SCR}/{KIND}_shape.json"
if not os.path.exists(cache):
    names = json.loads(s.lua(f'local o = {{}} for _, d in game.ServerStorage.Mobs.{KIND}:GetDescendants() do if d:IsA("MeshPart") then table.insert(o, d.Name) end end return game:GetService("HttpService"):JSONEncode(o)', "Edit", 30))
    shape = {}
    for n in names:
        shape[n] = json.loads(s.lua(f'''local p = game.ServerStorage.Mobs.{KIND}:FindFirstChild("{n}", true)
local e = game:GetService("AssetService"):CreateEditableMeshAsync(p.MeshContent)
local k, v, id, f, c = p.Size / p.MeshSize, {{}}, {{}}, {{}}, {{}}
for i, x in e:GetVertices() do local a = e:GetPosition(x) * k id[x] = i - 1 table.insert(v, {{ math.round(a.X * 1000) / 1000, math.round(a.Y * 1000) / 1000, math.round(a.Z * 1000) / 1000 }}) end
for _, x in e:GetFaces() do local a = e:GetFaceVertices(x) table.insert(f, {{ id[a[1]], id[a[2]], id[a[3]] }})
	local col = Color3.new(1, 1, 1) local ids = e:GetFaceColors(x) if ids and ids[1] and ids[1] ~= 0 then col = e:GetColor(ids[1]) or col end
	table.insert(c, {{ math.round(col.R * 255), math.round(col.G * 255), math.round(col.B * 255) }}) end
e:Destroy()
return game:GetService("HttpService"):JSONEncode({{ v = v, f = f, c = c, neon = p.Material == Enum.Material.Neon, col = {{ p.Color.R * 255, p.Color.G * 255, p.Color.B * 255 }} }})''', "Edit", 40))
    json.dump(shape, open(cache, "w"))
shape = json.load(open(cache))
gif = out.endswith(".gif")
want = []
for x in plan.split(";"):
    who, when = x.split(":")
    if "-" in when:
        a, b = map(float, when.split("-")); times = [round(a + i / 20, 3) for i in range(int((b - a) * 20) + 1)]
    else: times = [float(y) for y in when.split(",")]
    want.append((who, times))
W = ",".join('{ "%s", { %s } }' % (a, ",".join(map(str, b))) for a, b in want)
BUG = f'mod("BugTools", {q("BugTools.luau")})' if os.path.exists("BugTools.luau") else ""
code = f'''local WANT, MOOD = {{ {W} }}, "{mood}"
local box, lib = Instance.new("Folder"), Instance.new("Folder")
local function mod(n, s) local m = Instance.new("ModuleScript") m.Name, m.Source, m.Parent = n, s, box return m end
mod("MobTools", {q("MobTools.luau")}) {BUG}
local Moves, Figures = require(mod("Moves", {q(KIND + "Moves.luau")})), require(mod("Figures", {q(KIND + "Figures.luau")}))
for _, x in game.ReplicatedStorage.Saltline:GetChildren() do if x:IsA("ModuleScript") then x:Clone().Parent = lib end end
local rules = require(lib.Config)
local area = workspace.AnimationFloor
local top = area.Floor.Position + Vector3.new(0, area.Floor.Size.Y / 2, 0)
local footing = RaycastParams.new() footing.FilterType, footing.FilterDescendantsInstances = Enum.RaycastFilterType.Include, {{ area.Floor }}
Moves.setup({{ footing = footing }})
local MOB = game.ServerStorage.Mobs.{KIND}''' + '''
local out = {}
for _, w in WANT do
	local def for _, d in Figures.LIST do if d.Name == w[1] then def = d end end
	assert(def, w[1])
	local m = MOB:Clone()
	local f = Figures.new(m, def, top, rules)
	if MOOD ~= "" then
		for _ = 1, 90 do Figures.tick(f, 1 / 60) f.r.moodNext, f.r.peek, f.r.peekAt = 1e9, Vector3.zero, 1e9 Moves.step(f.r, 1 / 60) end
		f.r.mood, f.r.moodAt, f.r.moodSide, f.r.moodDone = MOOD, f.r.t, 1, 0
	end
	local k, when = 1, 0
	while k <= #w[2] do
		Figures.tick(f, 1 / 60) Moves.step(f.r, 1 / 60)
		when += 1 / 60
		if when >= w[2][k] - 0.001 then
			k += 1
			local done, all = {}, {}
			local function where(p)
				if p == m.PrimaryPart then return p.CFrame end
				local j = f.r.joints[p.Name]
				if not done[p] then done[p] = where(j.Part0) * j.C0 * j.Transform * j.C1:Inverse() end
				return done[p]
			end
			for name in f.r.joints do
				local c = { where(m:FindFirstChild(name, true)):GetComponents() }
				c[1] -= top.X + def.at.X c[2] -= top.Y c[3] -= top.Z + def.at.Z
				for i, x in c do c[i] = math.round(x * 1000) / 1000 end
				all[name] = c
			end
			table.insert(out, { name = w[1], t = when, parts = all })
		end
	end
	m:Destroy()
end
box:Destroy() lib:Destroy()
return game:GetService("HttpService"):JSONEncode(out)'''
frames = json.loads(s.lua(code, "Edit", 100)); s.close()
S = 340 if not gif else 420
yaw = {"side": -90, "front": 0, "34": -38, "back": 180}.get(view, float(view) if view.lstrip("-").isdigit() else -90)
pitch = 8
ca, sa, cb, sb = math.cos(math.radians(yaw)), math.sin(math.radians(yaw)), math.cos(math.radians(pitch)), math.sin(math.radians(pitch))
def turn(x, y, z):
    x, z = ca * x + sa * z, -sa * x + ca * z
    return x, cb * y - sb * z, sb * y + cb * z
LIGHT = (0.3, 0.84, 0.45)
def draw(fr, mid, scale, floor=True):
    im = Image.new("RGB", (S, S), (196, 204, 212)); d = ImageDraw.Draw(im)
    def P(w):
        x, y, z = turn(w[0] - mid[0], w[1] - mid[1], w[2] - mid[2]); return S / 2 + x * scale, S / 2 - y * scale, z
    if floor: d.polygon([P(w)[:2] for w in ((-60, 0, -60), (60, 0, -60), (60, 0, 60), (-60, 0, 60))], fill=(150, 154, 160))
    tris = []
    for n, c in fr["parts"].items():
        if n not in shape: continue
        sh = shape[n]; x0, y0, z0, r = c[0], c[1], c[2], c[3:]; wing = "Wing" in n
        v = [(x0 + r[0] * a + r[1] * b + r[2] * e, y0 + r[3] * a + r[4] * b + r[5] * e, z0 + r[6] * a + r[7] * b + r[8] * e) for a, b, e in sh["v"]]
        p = [P(w) for w in v]
        for f, col in zip(sh["f"], sh["c"]):
            a, b, e = v[f[0]], v[f[1]], v[f[2]]
            u, w = [b[i] - a[i] for i in range(3)], [e[i] - a[i] for i in range(3)]
            nn = (u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]); l = math.sqrt(sum(i * i for i in nn))
            if l < 1e-9: continue
            nn = [i / l for i in nn]
            if turn(*nn)[2] < 0 and not wing: continue
            dot = sum(i * k for i, k in zip(nn, LIGHT)); k = 1.0 if sh["neon"] else 0.5 + 0.5 * max(0, abs(dot) if wing else dot)
            tris.append((sum(p[i][2] for i in f) / 3, [p[i][:2] for i in f], tuple(int(min(255, i * k)) for i in col)))
    for _, pts, col in sorted(tris, key=lambda i: i[0]): d.polygon(pts, fill=col)
    d.text((8, 6), f'{fr["name"]} {fr["t"]:.2f}' + (f' {mood}' if mood else ""), fill=(20, 20, 24))
    return im
def middle(fr): return [sum(c[i] for c in fr["parts"].values()) / len(fr["parts"]) for i in range(3)]
if gif:
    ms = [middle(f) for f in frames]; lo, hi = [min(m[i] for m in ms) - 7 for i in range(3)], [max(m[i] for m in ms) + 7 for i in range(3)]
    scale = S / max(max(hi[i] - lo[i] for i in range(3)), 16); mid = [(lo[i] + hi[i]) / 2 for i in range(3)]
    ims = [draw(f, mid, scale) for f in frames]
    ims[0].save(out, save_all=True, append_images=ims[1:], duration=50, loop=0)
    n = min(12, len(ims)); pick = [ims[round(i * (len(ims) - 1) / (n - 1))] for i in range(n)]
    sheet = Image.new("RGB", (S * 4, S * math.ceil(n / 4)))
    for i, im in enumerate(pick): sheet.paste(im, ((i % 4) * S, (i // 4) * S))
    sheet.save(out[:-4] + "_sheet.png")
else:
    cols = min(4, len(frames)); sheet = Image.new("RGB", (S * cols, S * math.ceil(len(frames) / cols)))
    for i, f in enumerate(frames): sheet.paste(draw(f, middle(f), S / float(os.environ.get("WIDE", 15))), ((i % cols) * S, (i // cols) * S))
    sheet.save(out)
print("drew", len(frames), "pictures")
