-- ServerScriptService.SaltlineRig
-- Every player gets an R15 character, whatever avatar they use: all of the game's animations are made for R15.
-- The main switch is Avatar Settings > ... > R15 Only. This is the safety net: whoever still spawns as R6 is
-- spawned again at once in an R15 body, with their own clothes and colours.
local Players = game:GetService("Players")
local R15 = { AvatarRules = { AvatarBodyRules = { AvatarType = Enum.GameAvatarType.R15 } } }

local function check(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid or humanoid.RigType == Enum.HumanoidRigType.R15 then return end
	-- let this spawn finish first
	local began = os.clock()
	while player.Parent and not character:IsDescendantOf(workspace) and os.clock() - began < 10 do task.wait() end
	if player.Character ~= character or not player.Parent or humanoid.Health <= 0 then return end
	if player:GetAttribute("RigTries") and os.clock() - player:GetAttribute("RigTries") < 3 then
		warn("[Saltline] " .. player.Name .. " still spawns as R6: set Avatar Settings to R15 Only")
		return
	end
	player:SetAttribute("RigTries", os.clock())
	local ok, err = pcall(function() player:LoadCharacterWithAvatarRulesAsync(R15) end)
	if not ok then warn("[Saltline] R15 rig: " .. tostring(err)) end
end
local function added(player: Player)
	player.CharacterAdded:Connect(function(character) check(player, character) end)
	if player.Character then check(player, player.Character) end
end
Players.PlayerAdded:Connect(added)
for _, player in Players:GetPlayers() do task.spawn(added, player) end
