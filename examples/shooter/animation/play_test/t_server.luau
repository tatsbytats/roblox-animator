local p = game.Players:GetPlayers()[1]
if workspace:FindFirstChild("WallTest") then workspace.WallTest:Destroy() end
if workspace:FindFirstChild("TestGive") then workspace.TestGive:Destroy() end
local f = Instance.new("Model") f.Name = "WallTest"
local C = Vector3.new(500, 300, 1180)
local function block(n, size, at, see) local b = Instance.new("Part") b.Name, b.Anchored, b.Size, b.Position, b.Transparency, b.Parent = n, true, size, at, see or 0, f return b end
block("Ground", Vector3.new(120, 2, 120), C + Vector3.new(0, -1, 0))
block("Wall", Vector3.new(60, 14, 2), C + Vector3.new(0, 7, -21), 0.5) -- its face is at z = C.z - 20, looking to +z
for i = 1, 8 do block("Step", Vector3.new(8, i, 1.5), C + Vector3.new(45, i / 2, 10 - i * 1.5)) end
block("Top", Vector3.new(8, 8, 12), C + Vector3.new(45, 4, -8.75))
block("Cover", Vector3.new(12, 2.6, 1), C + Vector3.new(-45, 1.3, -0.5)) -- its face is at z 0
block("DoorL", Vector3.new(4, 10, 1), C + Vector3.new(-49.5, 5, 30)) block("DoorR", Vector3.new(4, 10, 1), C + Vector3.new(-40.5, 5, 30)) block("Lintel", Vector3.new(5, 2, 1), C + Vector3.new(-45, 9, 30))
f.Parent = workspace
local Arsenal, Config = require(game.ReplicatedStorage.Saltline.Arsenal), require(game.ReplicatedStorage.Saltline.Config)
local g = Instance.new("RemoteFunction") g.Name, g.Parent = "TestGive", workspace
g.OnServerInvoke = function(_, kind, to)
	if kind == "to" then p.Character:PivotTo(to) return true end
	if kind == "low" then local t = p.Character:FindFirstChildOfClass("Tool") if t then t:SetAttribute("Ammo", math.max(0, t:GetAttribute("Ammo") - 1)) end return true end
	if kind == "die" then p.Character.Humanoid.Health = 0 return true end
	if kind == "why" then return p:GetAttribute("Where") .. " " .. tostring(p.Character.Humanoid.Health) end
	for _, w in { p.Backpack, p.Character } do for _, t in w:GetChildren() do if t:IsA("Tool") and Config.Weapons[t.Name] and Config.Weapons[t.Name].Slot == Config.Weapons[kind].Slot then t:Destroy() end end end
	local t = Arsenal.tool(kind, "") if Config.Weapons[kind].Guard then t:SetAttribute("Charge", 100) end t:SetAttribute("Ammo", math.max(0, Config.mag(p, t) - 1)) t.CanBeDropped = false t.Parent = p.Backpack
	return true
end
return "where " .. tostring(p:GetAttribute("Where")) .. " start " .. tostring(workspace:GetAttribute("StudioStart"))
