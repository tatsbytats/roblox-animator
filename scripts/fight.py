"""Fights with weapons, casters, long stages and mesh effects. One fight = one .luau file with SETTINGS and MOVES; the engine stays in the skill.

  fight.py new DIR Name                copy a short starter fight and its effect cues into DIR as Name.luau and Name_fx.py
  fight.py check Name.luau             measure hits, overlaps, floor, reach, blade edge. Read-only
  fight.py frames Name.luau OUT.json   where every hand, blade, chest and foot is, 30 times a second, for placing effects. Read-only
  fight.py build Name.luau             build the rigs and clips in Studio                                   (Edit only)
  fight.py fxtest Scene                run every effect at 60 frames a second, report errors and slow frames (Edit only)
  fight.py view OUT.png COLS Scene T/S/Y/DIST[/ANGLE[/RISE[/X]]] ...
                                       film with effects. Each shot looks at stage point S,Y,X from DIST studs away (Edit only)
  fight.py finish Scene                compile check, leftovers, Animation Editor links                      (Edit only)
  fight.py fixpack Pack layout.json    after insert_asset: align an uploaded effect pack and sort it into folders (Edit only)
  Add --studio ID when several places are open."""
import json, math, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import studio
ASSETS = os.path.join(HERE, "..", "assets")
PARTS = ["Grip", "Up", "Hip", "Chest", "Head", "LH", "RH", "LF", "RF"]           # keys: aGrip, aUp, aHip ... bRF
read = lambda p: open(p, encoding="utf-8").read()


def assemble(path, mode, a=0, b=0):
    settings, moves = read(path).split("---- MOVES", 1)
    moves = moves.split("\n", 1)[1]
    s = read(os.path.join(ASSETS, "weapon_fight", "engine.luau"))
    for mark, text in (("--@SETTINGS@", settings), ("--@MOVES@", moves), ('"@MODE@", 0, 0', '"%s", %d, %d' % (mode, a, b))):
        if s.count(mark) != 1: sys.exit("engine.luau lost its mark " + mark)
        s = s.replace(mark, text)
    return s


def run(st, code, timeout=110):
    r = st.lua(code, "Edit", timeout)
    if re.match(r"\s*(ERROR|error|\[error\])", r) or re.search(r"(^|\n)[^\n]*:\d+: ", r): raise SystemExit(r[:3000])
    return r


def check(st, path):
    for line in run(st, assemble(path, "check")).splitlines():
        if " | " not in line: print(line); continue
        head, *items = line.split(" | "); runs = {}                              # neighbouring frames become one span: from-to (worst value)
        for it in items:
            m = re.match(r"(\d+\.\d+)[ :]([A-Za-z./]*)\s*(.*)", it.strip())
            if not m: continue
            t, k, v = float(m[1]), m[2], [float(x) for x in re.findall(r"-?\d+\.?\d*", m[3])] or [0]
            L = runs.setdefault(k, [])
            if L and t - L[-1][1] < .07: L[-1][1:] = [t, max(L[-1][2], v[-1], key=abs)]
            else: L.append([t, t, v[-1]])
        print(head)
        if runs: print("   " + "; ".join("%s %s" % (k, ", ".join("%.2f-%.2f (%.2g)" % tuple(r) for r in L)) for k, L in sorted(runs.items(), key=lambda x: x[1][0][0])))


def frames(st, path, out):
    T, home = (float(re.search(p, read(path))[1]) for p in (r"local T = ([\d.]+)", r"local HOME = \{ A = (-?[\d.]+)"))
    n, v, w = round(T * 30) + 1, [], 2 * 3 * len(PARTS)
    for k in range(0, n, 40): v += [float(x) for x in run(st, assemble(path, "frames", k, k + 39)).split(",") if x.strip()]
    if len(v) != n * w: sys.exit("%d numbers instead of %d: Studio cut the output off" % (len(v), n * w))
    rows = [{a + p: v[f * w + i * 3:f * w + i * 3 + 3] for i, (a, p) in enumerate((a, p) for a in "ab" for p in PARTS)} for f in range(n)]
    for i, r in enumerate(rows):
        q = rows[max(0, i - 1)]
        for a in "ab":                                                           # Sweep: which way the weapon's end is swinging
            d = [r[a + "Grip"][j] + 4 * r[a + "Up"][j] - q[a + "Grip"][j] - 4 * q[a + "Up"][j] for j in range(3)]
            along = sum(d[j] * r[a + "Up"][j] for j in range(3)); d = [d[j] - along * r[a + "Up"][j] for j in range(3)]; m = math.hypot(*d)
            r[a + "Sweep"] = [x / m if m > 1e-3 else 0 for x in d]
    json.dump(dict(home=home, frames=rows), open(out, "w")); print(n, "frames ->", out)


FXTEST = '''local src = game.ReplicatedStorage:FindFirstChild("@@VFX") if not src then return "ERROR no ReplicatedStorage.@@VFX" end
local c = src:Clone() c.Name = "__FXPreview" c.PlayEffects:Destroy() c.Parent = game.ReplicatedStorage
local before, fx = #workspace:GetDescendants(), nil
local ok, e = pcall(function()
	local Fx = require(c.TimedEffects) fx = Fx.new(workspace["@@"])
	local peak, at, worst, wt, last = 0, 0, 0, 0, 0
	for _, q in Fx.CUES do last = math.max(last, q.t + q.life) end
	for i = 0, math.ceil(last * 60) do
		local t, w = i / 60, os.clock() fx.render(t) w = os.clock() - w
		local n = #fx.host:GetDescendants() if n > peak then peak, at = n, t end if w > worst then worst, wt = w, t end
		if i % 90 == 0 then task.wait() end
	end
	return string.format("%d cues ran, peak %d instances at %.2f, slowest frame %.1f ms at %.2f", #Fx.CUES, peak, at, worst * 1000, wt)
end)
if fx then fx.destroy() end c:Destroy()
return (if ok then "" else "FAILED ") .. tostring(e) .. string.format(" | workspace %d -> %d", before, #workspace:GetDescendants())'''
# The module is cloned, so its camera checks can be switched off: the picture's camera is not where the effects think it is.
VIEW = '''local src = game.ReplicatedStorage:FindFirstChild("@@VFX") if not src then return "no effects" end
local c = src:Clone() c.Name = "__FXPreview" c.PlayEffects:Destroy()
c.TimedEffects.Source = c.TimedEffects.Source:gsub("return math.clamp%(1.5 %-[^\\n]+", "return 1"):gsub("then return 0 end", "then end")
c.Parent = game.ReplicatedStorage _G.__fx = require(c.TimedEffects).new(workspace["@@"]) return "ok"'''
ORIGIN = '''local s = workspace["@@"] local a, b = s[s:GetAttribute("RigA")].HumanoidRootPart.CFrame, s[s:GetAttribute("RigB")].HumanoidRootPart.CFrame
local d, home = a.LookVector, s:GetAttribute("HomeA") local m = if home then a.Position - d * home else (a.Position + b.Position) / 2 return string.format("%f,%f,%f,%f,%f", m.X, a.Position.Y - 3, m.Z, d.X, d.Z)'''
STEP = '''if _G.__fx then _G.__fx.host:SetAttribute("Eye", Vector3.new(%f, %f, %f)) _G.__fx.render(%f) for _ = 1, 3 do task.wait() end end return ""'''
END = '''if _G.__fx then _G.__fx.destroy() _G.__fx = nil end local c = game.ReplicatedStorage:FindFirstChild("__FXPreview") if c then c:Destroy() end return "effects removed"'''


def view(st, out, cols, scene, shots):
    from PIL import Image, ImageDraw
    shots, ims = [[float(x) for x in a.split("/")] for a in shots], []
    ox, oy, oz, dx, dz = map(float, run(st, ORIGIN.replace("@@", scene)).split(","))
    try:
        run(st, studio.SETUP % dict(scene=scene)); print("effects:", run(st, VIEW.replace("@@", scene)).strip())
        for n, sh in enumerate(shots[:1] * 2 + shots):                           # the first pictures of new meshes come back incomplete, so two are thrown away
            t, s, y, d, ang, rise, x = sh + [12, .12, 0][len(sh) - 4:]
            run(st, studio.POSE % dict(scene=scene, t=t)); a = math.radians(ang)
            # stage axes: +s along A's look, +x to A's right. The camera stands on the +x side
            look = [ox + dx * s - dz * x, oy + y, oz + dz * s + dx * x]
            p, q = d * math.sin(a), d * math.cos(a)
            eye = [look[0] + dx * p - dz * q, max(oy + 2, look[1] + d * rise), look[2] + dz * p + dx * q]; run(st, STEP % (*eye, t))
            im = st.picture(eye, look)
            if n < 2: continue
            w, h = im.size; k = min(w, int(h * 1.5)); im = im.crop(((w - k) // 2, 0, (w - k) // 2 + k, h)).resize((600, 400))
            ImageDraw.Draw(im).text((6, 4), "%.2f" % t, fill=(255, 255, 255)); ims.append(im)
    finally:
        print(st.lua(END).strip()); print(st.lua(studio.RESTORE % dict(scene=scene)).strip())
    c = min(cols, len(ims)); sheet = Image.new("RGB", (600 * c, 400 * -(-len(ims) // c)))
    for i, im in enumerate(ims): sheet.paste(im, (i % c * 600, i // c * 400))
    sheet.save(out); print(len(ims), "shots ->", out)


FINISH = '''local out, S = {}, game.ServerStorage:FindFirstChild("RBX_ANIMSAVES")
local scene, fx = workspace:FindFirstChild("@@"), game.ReplicatedStorage:FindFirstChild("@@VFX") if not scene then return "ERROR no Workspace.@@" end
for _, root in { scene, fx or scene } do for _, d in root:GetDescendants() do if d:IsA("LuaSourceContainer") then
	local f, e = loadstring(d.Source) table.insert(out, d.Name .. (if f then " compiles" else " BROKEN " .. tostring(e))) end end end
for _, n in { "A", "B" } do local rig = scene[scene:GetAttribute("Rig" .. n)] local link = rig:FindFirstChild("AnimSaves") local slot = link and link.Value
	if slot and slot.Value ~= rig then slot.Value = rig table.insert(out, rig.Name .. ": editor slot pointed at another rig, linked again")
	else table.insert(out, rig.Name .. (if slot then ": editor link fine" else ": NO editor slot, build again")) end
	if rig.HumanoidRootPart:GetAttribute("__FilmRest") then table.insert(out, rig.Name .. ": STILL POSED by an interrupted film, build again") end end
local left = {} for _, v in { game.ReplicatedStorage:FindFirstChild("__FXPreview") or false, workspace:FindFirstChild("FightFXHost") or false, game.Lighting:FindFirstChild("FightTone") or false } do if v then table.insert(left, v:GetFullName()) end end
table.insert(out, if #left == 0 then "no leftovers" else "LEFT BEHIND: " .. table.concat(left, ", "))
return table.concat(out, "\\n")'''
FIXPACK = '''local E, rs = game.HttpService:JSONDecode([==[@E@]==]), game.ReplicatedStorage
local src = rs:FindFirstChild("@@") if not src then return "ERROR no ReplicatedStorage.@@: insert the asset there and name it @@" end
if src:IsA("Folder") then return "already sorted" end
local best -- the importer shifts everything and may turn it half round: try both and see which one lines up
for _, turn in { 0, math.pi } do
	local first, off, size, n = nil, 0, 0, 0
	for _, p in src:GetDescendants() do if p:IsA("MeshPart") then
		local e = E[p.Name] if not e then return "ERROR mesh not in the layout: " .. p.Name end n += 1
		local o = p.Position - p.CFrame.Rotation * CFrame.Angles(0, turn, 0) * Vector3.new(e[1], e[2], e[3]) first = first or o
		off = math.max(off, (o - first).Magnitude) size = math.max(size, (p.Size - Vector3.new(e[4], e[5], e[6])).Magnitude)
	end end
	if not best or off < best.off then best = { off = off, turn = turn, size = size, n = n } end
end
local want = 0 for _ in E do want += 1 end
local msg = string.format("%d of %d meshes, off by %.3f, turned %.0f, size differs %.3f", best.n, want, best.off, math.deg(best.turn), best.size)
if best.off > .05 or best.size > .05 or best.n ~= want then return "ERROR not aligned, nothing changed: " .. msg end
local folder, models = Instance.new("Folder"), {} folder.Name = "@@" folder:SetAttribute("MovementStudy", true)
for _, p in src:GetDescendants() do if p:IsA("MeshPart") then
	local name, e = p.Name:match("^(%a+)_"), E[p.Name]
	local m = models[name] if not m then m = Instance.new("Model") m.Name = name m.Parent = folder models[name] = m end
	local c = p:Clone() c:ClearAllChildren()
	c.CFrame = CFrame.new(e[1], e[2], e[3]) * CFrame.Angles(0, -best.turn, 0)
	c.Anchored, c.CanCollide, c.CanTouch, c.CanQuery, c.CastShadow = true, false, false, false, false
	c.Material, c.DoubleSided, c.RenderFidelity, c.Color = Enum.Material.Neon, (name:find("^Tear") or name:find("^Ink")) ~= nil, Enum.RenderFidelity.Precise, Color3.new(1, 1, 1)
	if name:find("Moon") and p.Name:find("Ink") then c.Material = Enum.Material.SmoothPlastic end -- rock takes light, the rest glows
	c.Parent = m
end end
for _, m in models do m.WorldPivot = CFrame.new() end
src:Destroy() folder.Parent = rs game:GetService("ChangeHistoryService"):SetWaypoint("@@ effect meshes") return msg'''


def new(folder, name):
    if not re.fullmatch(r"[A-Za-z]\w*", name): sys.exit("The name becomes a scene name: letters and digits only")
    os.makedirs(folder, exist_ok=True); src = os.path.join(ASSETS, "weapon_fight")
    jobs = [("starter.luau", name + ".luau"), ("starter_fx.py", name + "_fx.py")]
    for _, to in jobs:
        if os.path.exists(os.path.join(folder, to)): sys.exit(to + " already exists there; pick another name")
    for a, to in jobs:
        open(os.path.join(folder, to), "w", encoding="utf-8", newline="\n").write(read(os.path.join(src, a)).replace("@NAME@", name).replace("@SKILL@", os.path.abspath(os.path.join(HERE, "..")).replace("\\", "/")))
        print(os.path.join(folder, to))


def main():
    a, sid = sys.argv[1:], None
    if "--studio" in a: i = a.index("--studio"); sid = a[i + 1]; del a[i:i + 2]
    need = dict(new=3, check=2, frames=3, build=2, fxtest=2, view=5, finish=2, fixpack=3)
    if not a or a[0] not in need or len(a) < need[a[0]]: sys.exit(__doc__)
    if a[0] == "new": return new(a[1], a[2])
    st = studio.Studio(sid)
    try:
        if a[0] == "check": return check(st, a[1])
        if a[0] == "frames": return frames(st, a[1], a[2])
        st.need_edit()                                                           # everything below changes the place, if only for a moment
        if a[0] == "build": print(run(st, assemble(a[1], "build")))
        elif a[0] == "fxtest": print(run(st, FXTEST.replace("@@", a[1])))
        elif a[0] == "view": view(st, a[1], int(a[2]), a[3], a[4:])
        elif a[0] == "finish": print(run(st, FINISH.replace("@@", a[1])))
        else: print(run(st, FIXPACK.replace("@E@", read(a[2])).replace("@@", a[1])))
    finally: st.close()


if __name__ == "__main__": main()
