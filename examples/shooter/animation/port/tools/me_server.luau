if workspace:FindFirstChild("AllTest") then workspace.AllTest:Destroy() end
for _, d in workspace.Drones:GetChildren() do d:Destroy() end
local p = game.Players:GetPlayers()[1] local char = p.Character or p.CharacterAdded:Wait()
local C = Vector3.new(-6000, 70, 6400)
workspace.Terrain:FillBlock(CFrame.new(C), Vector3.new(100, 20, 80), Enum.Material.Water)
local function block(n, size, at) local b = Instance.new("Part") b.Name, b.Anchored, b.Size, b.Position, b.Parent = n, true, size, at, workspace end
block("TestShore", Vector3.new(100, 2, 60), C + Vector3.new(0, 8.5, 69))
block("TestBed", Vector3.new(100, 2, 80), C + Vector3.new(0, -11, 0))
local Arsenal, Config = require(game.ReplicatedStorage.Saltline.Arsenal), require(game.ReplicatedStorage.Saltline.Config)
local function give(kind)
	for _, w in { p.Backpack, p.Character } do for _, t in w:GetChildren() do if t:IsA("Tool") and Config.Weapons[t.Name] and Config.Weapons[t.Name].Slot == Config.Weapons[kind].Slot then t:Destroy() end end end
	local t = Arsenal.tool(kind, "") if Config.Weapons[kind].Guard then t:SetAttribute("Charge", 100) end t:SetAttribute("Ammo", Config.mag(p, t)) t.CanBeDropped = false t.Parent = p.Backpack
end
local f = Instance.new("RemoteFunction") f.Name, f.Parent = "TestGive", workspace
f.OnServerInvoke = function(_, kind, from, cost)
	if kind == "block" then local t = p.Character:FindFirstChildOfClass("Tool") if t then t:SetAttribute("Guarding", from ~= nil) end if from then game.ReplicatedStorage.Saltline.Remotes.Effect:FireAllClients("Block", p, from, false, cost) end return true end
	if kind == "to" then p.Character:PivotTo(CFrame.new(C + from)) return true end
	give(kind) return true
end
char.Humanoid.MaxHealth, char.Humanoid.Health = 1e6, 1e6
give("AK47") give("Glock17") give("Katana")
p.Character:PivotTo(CFrame.new(C + Vector3.new(0, 14, 60)))
return "place " .. game.PlaceId
