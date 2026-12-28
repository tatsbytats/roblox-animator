-- Gives every rig in Workspace.AnimationLineup its clip inside the Animation Editor, and installs the
-- script that carries saved edits into the game. Run after build_lineup.luau or build_animations.luau.
-- Clips you saved yourself in the editor are never overwritten.
local saves = game.ServerStorage.RBX_ANIMSAVES
local lineup = workspace.AnimationLineup
local source
for _, v in saves:GetChildren() do if v:IsA("ObjectValue") and v.Value == workspace.Rig then source = v end end

local report = {}
for _, rig in lineup:GetChildren() do
	local name = rig:GetAttribute("Clip")
	if not name then continue end
	local link = rig:FindFirstChild("AnimSaves", true)
	if not link then link = Instance.new("ObjectValue") link.Name, link.Parent = "AnimSaves", rig end
	local slot = link.Value
	if not slot or slot.Name ~= rig.Name or not slot:IsDescendantOf(saves) then
		slot = nil
		for _, v in saves:GetChildren() do if v.Name == rig.Name and v:FindFirstChild(name) then slot = v end end -- keep edits after a rebuild
		if not slot then slot = Instance.new("ObjectValue") slot.Name, slot.Parent = rig.Name, saves end
	end
	slot.Value, link.Value = rig, slot
	local old, new = slot:FindFirstChild(name), source[name]
	local signature = tostring(#new:GetKeyframes())
	if old and old:GetAttribute("MovementStudy") ~= true then
		table.insert(report, rig.Name .. ": kept your edited " .. name)
	else
		if old then old:Destroy() end
		new:Clone().Parent = slot
		table.insert(report, rig.Name .. ": " .. name .. " (" .. signature .. " keys)")
	end
end

local sss = game.ServerScriptService
local sync = sss:FindFirstChild("LoadEditedClips")
if not sync then sync = Instance.new("Script") sync.Name = "LoadEditedClips" end
sync.Source = [==[
-- At the start of Play, copies the clips saved in the Animation Editor on the AnimationLineup rigs
-- into ReplicatedStorage.MovementClips, so the player and the test row use your latest edits.
local clips = game:GetService("ReplicatedStorage"):FindFirstChild("MovementClips")
local lineup = workspace:FindFirstChild("AnimationLineup")
if not clips or not lineup then return end
for _, rig in lineup:GetChildren() do
	local name = rig:GetAttribute("Clip")
	local link = name and rig:FindFirstChild("AnimSaves", true)
	local edited = link and link.Value and link.Value:FindFirstChild(name)
	local current = name and clips:FindFirstChild(name)
	if edited and edited:IsA("AnimationClip") and current then
		local copy = edited:Clone()
		for key, value in current:GetAttributes() do -- keeps AuthoredSpeed and AssetId
			if copy:GetAttribute(key) == nil then copy:SetAttribute(key, value) end
		end
		current:Destroy()
		copy.Parent = clips
	end
end
]==]
sync.Parent = sss
game:GetService("ChangeHistoryService"):SetWaypoint("Link clips to the Animation Editor")
return table.concat(report, "\n")
