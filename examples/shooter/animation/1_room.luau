-- Builds Workspace.AnimationRoom: one plain flat floor, far outside the arena, with gray R15 rigs in a line.
-- Re-running adds the rigs that are missing and leaves the others alone. REBUILD = true makes the whole room again.
local REBUILD = false
local ORIGIN = CFrame.new(0, 40, 1500) * CFrame.Angles(0, -math.pi/2, 0)   -- turned so the sun lights the rigs' fronts
local GRAY, FLOOR = Color3.fromRGB(78, 80, 84), Color3.fromRGB(70, 73, 78)
local CLIPS, SPACING = { "Idle", "Walk", "Run", "Slide", "Dash", "DiveRoll", "GunIdle", "GunAim", "GunWalk", "GunRun", "GunRunHeavy", "SwordIdle", "SwordWalk", "SwordRun", "Reload", "CrouchIdle", "CrouchForward", "Prone", "ProneCrawl", "GunDash", "ThrowAim", "Throw" }, 8
local SECOND = { "SwordJump", "SwordSlide", "SwordDash", "SwordDive", "SwordSlash1", "SwordSlash2", "SwordSlash3", "SwordGuard", "SwordBlock", "SwordCrouch" }   -- a second row behind the first
local THIRD = { "KarambitIdle", "KarambitWalk", "KarambitRun", "KarambitCrouch", "KarambitDraw", "KarambitSpin", "KarambitSlash1", "KarambitSlash2", "KarambitSlash3", "KarambitStab", "KarambitGuard", "KarambitJump", "KarambitSlide", "KarambitDash", "KarambitDive" }   -- a third, behind the second
local KATANA = { "KatanaIdle", "KatanaWalk", "KatanaRun", "KatanaCrouch", "KatanaDraw", "KatanaSlash1", "KatanaSlash2", "KatanaSlash3", "KatanaStab", "KatanaGuard", "KatanaBlock", "KatanaJump", "KatanaSlide", "KatanaDash", "KatanaDive" }
local AXE = { "AxeIdle", "AxeWalk", "AxeRun", "AxeCrouch", "AxeChop1", "AxeChop2", "AxeChop3", "AxeSpin", "AxeGuard", "AxeBlock", "AxeJump", "AxeSlide", "AxeDash", "AxeDive" }
local BLUNT = { "BluntIdle", "BluntWalk", "BluntRun", "BluntCrouch", "BluntSwing1", "BluntSwing2", "BluntSwing3", "BluntHeavy", "BluntGuard", "BluntBlock", "BluntJump", "BluntSlide", "BluntDash", "BluntDive" }
local ROWS, ROW_WEAPON = { CLIPS, SECOND, THIRD, KATANA, AXE, BLUNT }, { false, "Breakwater", "Karambit", "Katana", "FireAxe", { "Sledgehammer", "BaseballBat", "Crowbar" } }   -- front to back; blunt weapons take turns, they share the clips
local ROW = 28   -- studs between the rows: a dive from the back row stops short of the front one
local WEAPON = { GunWalk = "Tidebreaker", SwordWalk = "Breakwater", ThrowAim = "Tidebreaker", Throw = "Tidebreaker", GunDash = "Tidebreaker", GunIdle = "Tidebreaker", GunAim = "Tidebreaker", GunRun = "Tidebreaker", GunRunHeavy = "Longshore", SwordIdle = "Breakwater", SwordRun = "Breakwater", Reload = "Tidebreaker", CrouchIdle = "Tidebreaker", CrouchForward = "Tidebreaker", Prone = "Tidebreaker", ProneCrawl = "Tidebreaker" }
local UNDER = { CrouchIdle = "GunCrouch", CrouchForward = "GunCrouch", SwordBlock = "SwordGuard", KatanaBlock = "KatanaGuard", AxeBlock = "AxeGuard", BluntBlock = "BluntGuard", ThrowAim = "GunIdle", Throw = "GunIdle", Reload = "GunIdle" }   -- legs-only clips: what the upper body plays in the showcase

-- The game's own models, held the way Arsenal holds them. The karambit is turned over (blade out of the bottom of the fist)
-- and hangs on a Motor6D in the middle of its ring, so its clips can spin it around the finger.
local MELEE = game.ReplicatedStorage:FindFirstChild("Weapons") and game.ReplicatedStorage.Weapons:FindFirstChild("Melee")
local RING = 0.60   -- from the middle of the grip to the middle of the ring
local SHAPED = game.ServerStorage:FindFirstChild("AnimationWeapons")      -- 0_weapons.luau, until the real meshes are in
local function look(kind)      -- the model to show, and a name for it: a rig is given the other one when this changes
	local real = MELEE and MELEE:FindFirstChild(kind)
	if real and not real:GetAttribute("StandIn") then return real, kind end
	return assert(SHAPED and SHAPED:FindFirstChild(kind) or real, "run 0_weapons.luau first"), kind .. " stand-in"
end
local function arm(r, kind)
	if r:FindFirstChild("Gun") then r.Gun:Destroy() end
	if r.RightHand:FindFirstChild("RightGrip") then r.RightHand.RightGrip:Destroy() end
	local model, tag = look(kind)
	local gun, spin, handle = Instance.new("Model"), kind == "Karambit", Instance.new("Part")
	gun.Name = "Gun" gun:SetAttribute("Kind", tag)
	handle.Name, handle.Size, handle.Transparency = "Handle", Vector3.one * 0.1, 1
	handle.CanCollide, handle.CanTouch, handle.CanQuery, handle.Massless, handle.Parent = false, false, false, true, gun
	local hold = if spin then CFrame.new(0, -RING, 0) * CFrame.Angles(0, 0, math.pi) else CFrame.Angles(math.rad(50), 0, 0) * CFrame.Angles(-math.pi/2, 0, 0)
	for _, source in model:GetDescendants() do
		if not source:IsA("BasePart") then continue end
		local p = source:Clone()
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, false, true
		for _, w in p:GetChildren() do if w:IsA("WeldConstraint") or w:IsA("JointInstance") or w:IsA("LuaSourceContainer") then w:Destroy() end end
		local w = Instance.new("Weld") w.Part0, w.Part1, w.C0, w.Parent = handle, p, hold * model:GetPivot():ToObjectSpace(source.CFrame), p
		p.Parent = gun
	end
	local grip = Instance.new(if spin then "Motor6D" else "Weld")
	grip.Name, grip.Part0, grip.Part1, grip.C0, grip.Parent = "RightGrip", r.RightHand, handle, r.RightHand.RightGripAttachment.CFrame * CFrame.new(0, if spin then RING else 0, 0), r.RightHand
	gun.Parent = r
end

local room = workspace:FindFirstChild("AnimationRoom")
if room then assert(room:GetAttribute("MovementStudy"), "Workspace.AnimationRoom exists and is not mine; nothing changed") end
if room and REBUILD then room:Destroy() room = nil end
if not room then
	room = Instance.new("Model")
	room.Name = "AnimationRoom"
	room:SetAttribute("MovementStudy", true)
	room:SetAttribute("PlaybackSpeed", 1)
	room.ModelStreamingMode = Enum.ModelStreamingMode.Persistent   -- so testers can be moved here without falling through
	local floor = Instance.new("Part")
	floor.Name, floor.Anchored, floor.Material, floor.Color, floor.Parent = "Floor", true, Enum.Material.SmoothPlastic, FLOOR, room
end
local FIRST = -28   -- x of the first rig; the line grows to the right
room.Floor.Size = Vector3.new(#CLIPS*SPACING + 8, 2, 58 + ROW*(#ROWS - 1))
room.Floor.CFrame = ORIGIN * CFrame.new(FIRST + (#CLIPS - 1)*SPACING/2, -1, 19 - ROW*(#ROWS - 1)/2)

local desc = Instance.new("HumanoidDescription")
desc.BodyTypeScale, desc.ProportionScale = 0, 0
for _, n in { "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" } do desc[n] = GRAY end
local added, all, rearmed = {}, {}, 0
local function place(r, i, row) r:PivotTo(ORIGIN * CFrame.new(FIRST + (i - 1)*SPACING, 3, -ROW*(row - 1)) * CFrame.Angles(0, math.pi, 0)) end   -- facing the visitor
for row, names in ROWS do for i, clip in names do table.insert(all, { clip, i, row }) end end
for _, spot in all do
	local clip, i, row = table.unpack(spot)
	local kind = ROW_WEAPON[row]
	if type(kind) == "table" then kind = kind[(i - 1) % #kind + 1] end
	local real = row > 2 and kind
	local have = room:FindFirstChild("Rig_" .. clip)
	if have then
		if #have.Humanoid.Animator:GetPlayingAnimationTracks() == 0 then place(have, i, row) end   -- not while it is open in the Clip Editor
		if real and not (have:FindFirstChild("Gun") and have.Gun:GetAttribute("Kind") == select(2, look(real))) then arm(have, real) rearmed += 1 end
		continue
	end
	table.insert(added, clip)
	local r = game.Players:CreateHumanoidModelFromDescriptionAsync(desc, Enum.HumanoidRigType.R15)
	r.Name = "Rig_" .. clip
	for _, d in r:GetDescendants() do
		if d:IsA("LuaSourceContainer") then d:Destroy()
		elseif d:IsA("BasePart") then d.Color, d.CanTouch = GRAY, false end
	end
	local h = r:FindFirstChildOfClass("Humanoid")
	h.DisplayName, h.NameDisplayDistance, h.HealthDisplayType = clip, 60, Enum.HumanoidHealthDisplayType.AlwaysOff
	h.BreakJointsOnDeath, h.EvaluateStateMachine = false, false
	r:SetAttribute("Clip", clip)
	r:SetAttribute("Under", UNDER[clip])
	r.HumanoidRootPart.Anchored = true
	place(r, i, row)
	r.Parent = room
	if clip == "ThrowAim" then   -- the charge, ready in the left hand
		local ball = Instance.new("Part")
		ball.Name, ball.Shape, ball.Size, ball.Material, ball.Color = "Charge", Enum.PartType.Ball, Vector3.one, Enum.Material.Neon, Color3.fromRGB(110, 255, 220)
		ball.CanCollide, ball.CanTouch, ball.CanQuery, ball.Massless = false, false, false, true
		local w = Instance.new("Weld") w.Part0, w.Part1, w.C0, w.Parent = r.LeftHand, ball, CFrame.new(0, -0.55, 0), ball
		ball.Parent = r
	end
	if real then arm(r, real) end
	local weapon = not real and (WEAPON[clip] or kind)
	if weapon == "Tidebreaker" and not game.StarterPack:FindFirstChild(weapon) then   -- the old rifle is gone from the game: take a copy from a rig that holds it
		local from = room.Rig_GunIdle
		local gun, grip = from.Gun:Clone(), Instance.new("Weld")
		grip.Name, grip.Part0, grip.Part1, grip.C0, grip.C1, grip.Parent = "RightGrip", r.RightHand, gun.Handle, from.RightHand.RightGrip.C0, from.RightHand.RightGrip.C1, r.RightHand
		gun.Parent = r
	elseif weapon then   -- weapon poses hold a copy of the weapon, gripped the way a Tool is
		local tool = game.StarterPack:FindFirstChild(weapon) or MELEE and MELEE:FindFirstChild(weapon) or game.ServerStorage:FindFirstChild(weapon)
		local gun = Instance.new("Model")
		gun.Name = "Gun"
		for _, p in tool:GetChildren() do if p:IsA("BasePart") then p:Clone().Parent = gun end end
		for _, p in gun:GetChildren() do
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, false, true
			for _, w in p:GetChildren() do if w:IsA("WeldConstraint") or w:IsA("JointInstance") or w:IsA("LuaSourceContainer") then w:Destroy() end end
			if p.Name ~= "Handle" then
				local w = Instance.new("Weld")
				w.Part0, w.Part1, w.C0, w.Parent = gun.Handle, p, gun.Handle.CFrame:ToObjectSpace(p.CFrame), p
			end
		end
		local grip = Instance.new("Weld")
		grip.Name, grip.Part0, grip.Part1, grip.C0, grip.Parent = "RightGrip", r.RightHand, gun.Handle, r.RightHand.RightGripAttachment.CFrame * tool.Grip:Inverse(), r.RightHand
		gun.Parent = r
	end
end
room.WorldPivot = ORIGIN
room.Parent = workspace
game:GetService("ChangeHistoryService"):SetWaypoint("Build animation room")
return "floor + " .. #all .. " rigs, added: " .. table.concat(added, " ") .. " | weapons changed on " .. rearmed
