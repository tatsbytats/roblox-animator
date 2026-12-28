-- ServerScriptService.SaltlineFloors
-- The test floors are for Studio only, but they are Persistent: the live game would send every player all of their parts and figures.
-- In the live game this puts them away in ServerStorage before anybody joins. In Studio it does nothing.
-- To see the live game's lobby in Studio: set the attribute TestLive of this script, press Play, and clear it afterwards.
if game:GetService("RunService"):IsStudio() and not script:GetAttribute("TestLive") then return end
local store = game:GetService("ServerStorage")
for _, name in { "TrailerFloor", "AnimationFloor", "VfxFloor", "MeleeFloor" } do
	local floor = workspace:FindFirstChild(name)
	if floor then floor.Parent = store end
end
