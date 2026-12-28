# Pictures of the Spitter in Edit: copies frozen at moments of its figures, on a plate in the sky that is removed again.
# python pose_ramhorn.py OUT.png "Toss:1.0,1.6,1.75;Stomp:1.6,1.9" [side|front]
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
q = lambda p: "[====[" + open(p, encoding="utf-8").read().replace("\r\n", "\n") + "]====]"
out, plan, view = sys.argv[1], sys.argv[2], (sys.argv[3] if len(sys.argv) > 3 else "side")
want = ",".join('{ %r, { %s } }' % (x.split(":")[0], x.split(":")[1]) for x in plan.split(";"))
code = f"local WANT, SIDE, ANGLE = {{ {want} }}, {'true' if view=='side' else 'false'}, {view if view.isdigit() else 150}\nlocal MOBTOOLS, BUGTOOLS, MOVES, FIGURES = {q('MobTools.luau')}, {q('BugTools.luau')}, {q('SpitterMoves.luau')}, {q('SpitterFigures.luau')}\n" + '''
local old = workspace:FindFirstChild("SpitterPoses") if old then old:Destroy() end
local box, lib, show = Instance.new("Folder"), Instance.new("Folder"), Instance.new("Folder")
local function mod(n, s) local m = Instance.new("ModuleScript") m.Name, m.Source, m.Parent = n, s, box return m end
mod("MobTools", MOBTOOLS) mod("BugTools", BUGTOOLS)
local Moves, Figures = require(mod("Moves", MOVES)), require(mod("Figures", FIGURES))
for _, x in game.ReplicatedStorage.Saltline:GetChildren() do if x:IsA("ModuleScript") then x:Clone().Parent = lib end end
local rules = require(lib.Config)
local area = workspace.AnimationFloor
local top = area.Floor.Position + Vector3.new(0, area.Floor.Size.Y / 2, 0)
local footing = RaycastParams.new()
footing.FilterType, footing.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { area.Floor }
Moves.setup({ footing = footing })
show.Name = "SpitterPoses"
local n = 0
for _, w in WANT do n += #w[2] end
local cols = math.min(n, 4)
local rows = math.ceil(n / cols)
local wide, high = SIDE and 22 or 20, 16
local origin = Vector3.new(500, 700, 1500)
local i = 0
for _, w in WANT do
	local who, want = w[1]:match("^(%a+)!?(%a*)$")
	local def for _, d in Figures.LIST do if d.Name == who then def = d end end
	local m = game.ServerStorage.Mobs.Spitter:Clone()
	local f = Figures.new(m, def, top, rules)
	local k, when = 1, 0
	if want ~= "" then
		for _ = 1, 90 do Figures.tick(f, 1 / 60) f.r.moodNext, f.r.peek, f.r.peekAt = 99, Vector3.zero, 99 Moves.step(f.r, 1 / 60) end
		if want == "blink" then f.r.blinkAt = f.r.t - 0.01 else f.r.mood, f.r.moodAt, f.r.moodSide, f.r.moodDone = want, f.r.t, SIDE and 1 or -1, 0 end
	end
	while k <= #w[2] do
		Figures.tick(f, 1 / 60) Moves.step(f.r, 1 / 60)
		when += 1 / 60
		if when >= w[2][k] then
			k += 1
			local c = m:Clone()
			local row, col = math.floor(i / cols), i % cols
			local at = CFrame.new(origin + Vector3.new((col - (cols - 1) / 2) * wide, -row * high + 3.6, 0)) * CFrame.Angles(0, SIDE and -math.pi / 2 or math.rad(ANGLE), 0)
			local r, done = f.r, {}
			local function where(name)
				if name == "HumanoidRootPart" then return CFrame.identity end
				if name == "AbdomenGlow" then return where("Abdomen") * m.Abdomen.CFrame:ToObjectSpace(m.AbdomenGlow.CFrame) end
				if not done[name] then local j = r.joints[name] done[name] = where(j.Part0.Name) * j.C0 * j.Transform * j.C1:Inverse() end
				return done[name]
			end
			for _, d in c:GetDescendants() do if d:IsA("Motor6D") or d:IsA("Humanoid") or d:IsA("LuaSourceContainer") then d:Destroy() end end
			for _, d in c:GetDescendants() do if d:IsA("BasePart") then d.Anchored, d.CanCollide = true, false d.CFrame = at * where(d.Name) end end
			c.Parent = show
			local g = Instance.new("Part") g.Anchored, g.Size, g.Color, g.Position, g.Parent = true, Vector3.new(wide - 2, 0.4, SIDE and 16 or 30), Color3.fromRGB(150, 150, 150), origin + Vector3.new((col - (cols - 1) / 2) * wide, -row * high - 0.2, 0), show
			i += 1
		end
	end
	m:Destroy()
end
show.Parent = workspace
box:Destroy() lib:Destroy()
return ("%d %d %d %d"):format(cols, rows, wide, high)'''
s = Studio(os.environ.get("STUDIO")); s.need_edit()
r = s.lua(code, "Edit", 100); print(r)
try:
    c, rw, w, h = map(int, r.split())
    mid = [500, 700 - (rw - 1) * h / 2 + 4, 1500]
    far = max(c * w * 0.33, rw * h * 0.66) + 8; __import__("time").sleep(3)
    s.picture([mid[0], mid[1] + far * 0.12, mid[2] + far], mid).save(out)
finally:
    print(s.lua('local p = workspace:FindFirstChild("SpitterPoses") if p then p:Destroy() end return "cleared"')); s.close()
