-- the draw test, server side: melee weapons on demand, a wound on demand
local p = game.Players:GetPlayers()[1] local char = p.Character or p.CharacterAdded:Wait()
local Arsenal, Config = require(game.ReplicatedStorage.Saltline.Arsenal), require(game.ReplicatedStorage.Saltline.Config)
p:SetAttribute("Where", "Field") -- only here: in the lobby weapons and first aid are off
local was = workspace:FindFirstChild("TestGive") if was then was:Destroy() end
local f = Instance.new("RemoteFunction") f.Name, f.Parent = "TestGive", workspace
f.OnServerInvoke = function(_, kind)
	local hum = p.Character:FindFirstChildOfClass("Humanoid")
	if kind == "hurt" then hum.MaxHealth = 100 hum.Health = 40 p:SetAttribute("Bandages", 3) p:SetAttribute("Medkits", 1) return true end
	if kind == "Bandage" or kind == "Medkit" then -- what SaltlineAid does when a match is on
		local long = Config.Aid[kind].Time p:SetAttribute("HealingWith", kind) p:SetAttribute("Healing", workspace:GetServerTimeNow() + long)
		task.delay(long, function() hum.Health += Config.Aid[kind].Heal p:SetAttribute("Healing", nil) p:SetAttribute("HealingWith", nil) end) return true
	end
	for _, w in { p.Backpack, p.Character } do for _, t in w:GetChildren() do if t:IsA("Tool") and Config.Weapons[t.Name] and Config.Weapons[t.Name].Slot == Config.Weapons[kind].Slot then t:Destroy() end end end
	local t = Arsenal.tool(kind, "") if Config.Weapons[kind].Guard then t:SetAttribute("Charge", 100) end t.CanBeDropped = false t.Parent = p.Backpack
	return true
end
if game.PlaceId ~= 1000001 then -- a map place: a flat floor of its own, away from the map
	local b = Instance.new("Part") b.Name, b.Anchored, b.Size, b.Position, b.Parent = "TestFloor", true, Vector3.new(120, 4, 120), Vector3.new(-6000, 88, 6000), workspace
	char:PivotTo(CFrame.new(-6000, 94, 6000)) char.HumanoidRootPart.Anchored = false
end
return "place " .. game.PlaceId .. " where " .. tostring(p:GetAttribute("Where")) .. " carry " .. tostring(p:GetAttribute("Carry"))
