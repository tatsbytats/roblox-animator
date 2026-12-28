# The low ready at a wall on the Melee Floor. The game's own clips (<Family>Low, LowWalk, LowCrouch) are baked by build_melee_floor.py like any other;
# this bakes the ones that only the floor needs (AUG, P90, Vector, Uzi, the demo) into Workspace.MeleeFloor.Drafts, puts every clip onto its figures
# and leaves them standing in their pose, so they can be looked at in Edit too. Nothing goes into MovementClips and nothing is uploaded.
# First: python build_melee_floor.py floor      Then: python build_wall_hold.py [check]      (env STUDIO = the main place's Studio)
# check: only measures, changes nothing.
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
rd = lambda p: open(p, encoding="utf-8").read().replace("\r\n", "\n")
s = Studio(os.environ.get("STUDIO")); s.need_edit()
assert s.lua("return game.PlaceId") == "1000001", "not the main place"
CUT, END = "---------------------------------------------------------------- bake", 'local saves = game.ServerStorage:FindFirstChild("RBX_ANIMSAVES")'
src = rd("2_clips.luau"); assert src.count(CUT) == 1 and src.count(END) == 1
head, bake = src.split(CUT); bake = bake.split(END)[0]
assert src.count("-- WALL HOLD BEGIN") == 1      # wall_hold.part.luau is in there
if sys.argv[1:2] == ["check"]:      # check rare: the newer guns
    print(s.lua(head + "\n" + ("RARE = true\n" if "rare" in sys.argv else "") + rd("wall_hold_check.luau"), "Edit", 200)); sys.exit()
a = "local frames = math.round(c.T * FPS)"; assert bake.count(a) == 1      # a slow breath needs fewer keys than a blow
bake = bake.replace(a, "local FPS = c.fps or FPS\n\t" + a)
a = "game.ReplicatedStorage[LIVE]"; assert bake.count(a) == 1
bake = bake.replace(a, "workspace.MeleeFloor.Drafts")
print(s.lua(head + "\n" + bake + '''
local area = workspace.MeleeFloor
local drafts = area:FindFirstChild("Drafts")
if drafts then drafts:Destroy() end
drafts = Instance.new("Folder") drafts.Name, drafts.Parent = "Drafts", area
drafts:SetAttribute("MovementStudy", true)
local saves = game.ServerStorage.RBX_ANIMSAVES
for _, v in saves:GetChildren() do if v:IsA("ObjectValue") and v:GetAttribute("MovementStudy") and not (v.Value and v.Value:IsDescendantOf(game)) then v:Destroy() end end
local n = 0
for _, c in LOWS do
	local seq = bake(c)
	if not table.find(clips, c) then seq.Parent = drafts end
	for _, rig in area:GetChildren() do
		if not rig:IsA("Model") or rig:GetAttribute("Clip") ~= c.name then continue end
		if #rig.Humanoid.Animator:GetPlayingAnimationTracks() > 0 then table.insert(report, rig.Name .. " is open in the Clip Editor: its saved copy was left alone") continue end
		local mine
		for _, v in saves:GetChildren() do if v:IsA("ObjectValue") and v.Value == rig then mine = v end end
		if not mine then
			mine = Instance.new("ObjectValue") mine.Name, mine.Value, mine.Parent = rig.Name, rig, saves
			mine:SetAttribute("MovementStudy", true)
			local back = Instance.new("ObjectValue") back.Name, back.Value, back.Parent = "AnimSaves", mine, rig
		end
		mine:ClearAllChildren()
		local copy = seq:Clone() gunPoses(copy, rig) copy.Parent = mine
		n += 1
	end
	task.wait()
end
game:GetService("ChangeHistoryService"):SetWaypoint("Low ready drafts on the Melee Floor")
return table.concat(report, "\\n") .. "\\ndrafts " .. #drafts:GetChildren() .. ", objects " .. #drafts:GetDescendants() .. ", figures with their own copy " .. n''', "Edit", 280))
# every figure in its pose, for a look without Play: the first moment of its clip, stepped into the joints
print(s.lua('''local area, provider, bad, n = workspace.MeleeFloor, game:GetService("AnimationClipProvider"), {}, 0
local full, live = game.ServerStorage.MovementClipsFull, game.ReplicatedStorage.MovementClips
for _, rig in area:GetChildren() do
	if not rig:IsA("Model") or not (rig.Name:find("^Rig_Low") or rig.Name:find("^Rig_Wall") or rig.Name:find("^Rig_Today") or rig.Name:find("^Rig_Idea")) then continue end
	local name = rig:GetAttribute("Clip")
	local clip = area.Drafts:FindFirstChild(name) or full:FindFirstChild(name) or live:FindFirstChild(name)
	local animator, root = rig.Humanoid.Animator, rig.HumanoidRootPart
	if #animator:GetPlayingAnimationTracks() > 0 then table.insert(bad, rig.Name .. " open in the Clip Editor") continue end
	local home = root.CFrame
	local a = Instance.new("Animation") a.AnimationId = provider:RegisterAnimationClip(clip)
	local t, c = animator:LoadAnimation(a), os.clock()
	while t.Length == 0 and os.clock() - c < 5 do task.wait() end
	t:Play(0) t:AdjustSpeed(0) t.TimePosition = if name == "RifleLowDemo" then 2 elseif name:find("Reload") then t.Length * 0.4 else 0 animator:StepAnimations(0)
	root.CFrame = home
	-- a new Animator: no clip stays behind on the figure, and it goes on standing the way it was put
	animator:Destroy() Instance.new("Animator").Parent = rig.Humanoid
	n += 1
end
return "posed " .. n .. " " .. table.concat(bad, ", ")''', "Edit", 120))
s.close()
