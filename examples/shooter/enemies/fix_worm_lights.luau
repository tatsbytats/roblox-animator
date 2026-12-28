-- The Lugworm's nine lights float 1.5 studs above its body: in ServerStorage.Mobs.Lugworm the joint Root > Body was moved 1.5 down, the stored parts
-- were not, and the lights are welded where the parts are stored. This moves the stored parts to where the joints hold them; no joint changes, so the
-- worm moves and stands as before. Run it in Edit (command bar, or run it through the Studio tool). Safe to run twice.
-- Main place: done 2026-12-28 (the model before it: backup/Lugworm.before_lights.rbxm). Still to do: Forest, Island, Arena.
-- With a repaired model the trailer scripts trailer/cuts/views/n08.luau and trailer/cuts/scenes/a_worm.luau must no longer lower the lights themselves.
local DOWN = CFrame.new(0, -1.5, 0)
local mobs = game:GetService("ServerStorage"):FindFirstChild("Mobs")
local worm = mobs and mobs:FindFirstChild("Lugworm")
if not worm then return "no ServerStorage.Mobs.Lugworm in this place" end
local root, body = worm:FindFirstChild("Root", true), worm:FindFirstChild("Body", true)
local joint
for _, j in worm:GetDescendants() do
	if j:IsA("Motor6D") and j.Part1 == body or j:IsA("AnimationConstraint") and j.Attachment1 and j.Attachment1.Parent == body then joint = j end
end
assert(root and body and joint, "the Lugworm is built differently here: look before changing it")
-- where the joint holds the body, and where it is stored
local held = if joint:IsA("Motor6D") then joint.C0 * joint.C1:Inverse() else joint.Attachment0.CFrame * joint.Attachment1.CFrame:Inverse()
local gap = held.Y - root.CFrame:ToObjectSpace(body.CFrame).Y
if math.abs(gap) < 0.01 then return "already right, nothing changed" end
assert(math.abs(gap + 1.5) < 0.01, string.format("the gap is %.3f, not -1.5: look before changing it", gap))
local n = 0
for _, p in worm:GetDescendants() do
	if p:IsA("BasePart") and p ~= root then p.CFrame = root.CFrame * DOWN * root.CFrame:ToObjectSpace(p.CFrame) n += 1 end
end
game:GetService("ChangeHistoryService"):SetWaypoint("Lugworm lights back on its body")
return "moved " .. n .. " parts 1.5 down"
