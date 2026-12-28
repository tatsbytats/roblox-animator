-- the healing test, server side: a flat place far away with a pool, weapons on demand, health on demand
local p = game.Players:GetPlayers()[1] local char = p.Character or p.CharacterAdded:Wait()
local C = Vector3.new(-6000, 70, 6400)
workspace.Terrain:FillBlock(CFrame.new(C), Vector3.new(100, 20, 80), Enum.Material.Water)
local function block(n, size, at) local b = Instance.new("Part") b.Name, b.Anchored, b.Size, b.Position, b.Parent = n, true, size, at, workspace end
block("TestShore", Vector3.new(160, 2, 160), C + Vector3.new(0, 8.5, 119))
block("TestBed", Vector3.new(100, 2, 80), C + Vector3.new(0, -11, 0))
local Arsenal, Config = require(game.ReplicatedStorage.Saltline.Arsenal), require(game.ReplicatedStorage.Saltline.Config)
local function give(kind)
	for _, w in { p.Backpack, p.Character } do for _, t in w:GetChildren() do if t:IsA("Tool") and Config.Weapons[t.Name] and Config.Weapons[t.Name].Slot == Config.Weapons[kind].Slot then t:Destroy() end end end
	local t = Arsenal.tool(kind, "") if Config.Weapons[kind].Guard then t:SetAttribute("Charge", 100) end t:SetAttribute("Ammo", Config.mag(p, t)) t.CanBeDropped = false t.Parent = p.Backpack
end
local f = Instance.new("RemoteFunction") f.Name, f.Parent = "TestGive", workspace
f.OnServerInvoke = function(_, kind, a)
	local hum = p.Character:FindFirstChildOfClass("Humanoid")
	if kind == "to" then p.Character:PivotTo(CFrame.new(C + a)) return true end
	if kind == "home" then p.Character:PivotTo(a) task.delay(0.5, function() for _, n in { "TestShore", "TestBed" } do local d = workspace:FindFirstChild(n) if d then d:Destroy() end end workspace.Terrain:FillBlock(CFrame.new(C), Vector3.new(104, 24, 84), Enum.Material.Air) f:Destroy() end) return true end
	if kind == "hurt" then hum.MaxHealth = 100 hum.Health = 40 p:SetAttribute("Bandages", 3) p:SetAttribute("Medkits", 1) return hum.Health end
	if kind == "life" then return hum.Health, p:GetAttribute("Bandages"), p:GetAttribute("Medkits"), p:GetAttribute("Healing") end
	if kind == "reload" then local t = p.Character:FindFirstChildOfClass("Tool") if t then t:SetAttribute("Ammo", 1) end return true end
	give(kind) return true
end
return "place " .. game.PlaceId .. " where " .. tostring(p:GetAttribute("Where")) .. " carry " .. tostring(p:GetAttribute("Carry"))
