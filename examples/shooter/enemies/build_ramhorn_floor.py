# Puts the Ramhorn's figures on Workspace.AnimationFloor in the main place (test floor only, the game is not touched). Running it again builds them anew.
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
q = lambda p: "[====[" + open(p, encoding="utf-8").read().replace("\r\n", "\n") + "]====]"
s = Studio(os.environ.get("STUDIO")); s.need_edit()
files = {"MobTools": "MobTools.luau", "BugTools": "BugTools.luau", "BloodFX": "BloodFX.luau", "Moves": "RamhornMoves.luau", "Figures": "RamhornFigures.luau", "Ragdolls": "Ragdolls.luau", "Show": "EnemyShow.client.luau"}
code = "local SRC = {" + ",".join(f"{k} = {q(v)}" for k, v in files.items()) + "}\n" + '''
assert(game.PlaceId == 1000001, "not the main place")
local area, KIND, AHEAD = workspace.AnimationFloor, "Ramhorn", 19
for _, src in SRC do assert(loadstring(src)) end
for _, n in { "Spitter", KIND } do local old = area:FindFirstChild(n) if old then assert(old:GetAttribute("MovementStudy")) old:Destroy() end end
local home = Instance.new("Model")
home.Name, home.ModelStreamingMode = KIND, Enum.ModelStreamingMode.Persistent
home:SetAttribute("MovementStudy", true)
for n, src in SRC do
	local m = Instance.new(n == "Show" and "Script" or "ModuleScript")
	m.Name = n
	if n == "Show" then m.RunContext = Enum.RunContext.Client end
	m.Source, m.Parent = src, home
end
local c = home.Figures:Clone() local F = require(c) c:Destroy()
local top = area.Floor.Position + Vector3.new(0, area.Floor.Size.Y / 2, 0)
local function sign(name, at)
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = "Label_" .. name, true, false, false, false, false
	p.Material, p.Color, p.Size, p.CFrame = Enum.Material.SmoothPlastic, Color3.fromRGB(38, 40, 44), Vector3.new(3, 0.1, 11), CFrame.new(at) * CFrame.Angles(0, -math.pi / 2, 0)
	local g, l = Instance.new("SurfaceGui"), Instance.new("TextLabel")
	g.Face, g.SizingMode, g.PixelsPerStud, g.LightInfluence, g.Parent = Enum.NormalId.Top, Enum.SurfaceGuiSizingMode.PixelsPerStud, 40, 0, p
	l.Size, l.BackgroundTransparency, l.Text, l.TextColor3 = UDim2.fromScale(1, 1), 1, string.upper(name), Color3.fromRGB(236, 234, 228)
	l.FontFace, l.TextSize, l.Parent = Font.fromEnum(Enum.Font.GothamBold), 88, g
	p.Parent = home
end
for _, def in F.LIST do
	local m = game.ServerStorage.Mobs[KIND]:Clone()
	m.Name = KIND .. "_" .. def.Name
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then d.CanCollide, d.CanTouch, d.CanQuery = false, false, d.Transparency < 1 elseif d:IsA("Humanoid") or d:IsA("LuaSourceContainer") then d:Destroy() end
	end
	m.PrimaryPart.Anchored = true
	m:PivotTo(CFrame.new(top + def.at + F.UP) * CFrame.Angles(0, math.rad(def.way or 180), 0))
	m.Parent = home
	sign(def.Name, top + def.at + Vector3.new(0, 0.02, def.way and 10 or def.Name == "Run" and 24 or AHEAD))
	for _, b in def.bumps or {} do
		local w = Instance.new("Part")
		w.Name, w.Anchored, w.CanTouch, w.Size, w.Material, w.Color = "Bump", true, false, Vector3.new(b[3], b[4], b[5]), Enum.Material.SmoothPlastic, Color3.fromRGB(98, 102, 110)
		w.CFrame, w.Parent = CFrame.new(top + def.at + Vector3.new(b[1], b[4] / 2, b[2])) * CFrame.Angles(0, math.rad(b[6]), 0), home
	end
	if def.wall then
		local w = Instance.new("Part")
		w.Name, w.Anchored, w.CanTouch, w.Size, w.Material, w.Color = "Wall", true, false, Vector3.new(3, 12, 18), Enum.Material.SmoothPlastic, Color3.fromRGB(98, 102, 110)
		w.Position, w.Parent = top + def.at + Vector3.new(def.wall - 1, 6, 0), home
	end
end
home.Parent = area
area:SetAttribute("Show", KIND)
local n = 0 for _, x in home:GetChildren() do if x:IsA("Model") then n += 1 end end
return ("on the floor: %d figures, Show=%s, Boss follows Show: %s"):format(n, area:GetAttribute("Show"), tostring(area.Boss.Source:find('area:FindFirstChild(tostring(area:GetAttribute("Show")))', 1, true) ~= nil))'''
print(s.lua(code, "Edit", 100)); s.close()
