-- Builds Workspace.MeleeFloor: a flat floor beside the VFX floor with one gray R15 rig for every clip of a melee weapon, holding that
-- weapon the way the game does. One row per weapon, the first row nearest to where you arrive. Add a weapon to ROWS and run this again:
-- rigs that are already there are kept. The clips themselves come from 2_clips.luau, which saves each one on its rig (Clip Editor).
-- Approved and taken off the floor (their rows are in backup/7_melee_floor.approved_rows.luau): Combat Knife, Butterfly Knife, Katana,
-- Karambit, Breakwater, Kukri.
-- Also approved (rows in backup/7_melee_floor.approved_rows_2.luau): Police Baton, Tomahawk, Crowbar, Folding Shovel, Baseball Bat, Fire Axe,
-- Sledgehammer, Machete. All 14 are done; put a row back here to work on one again.
-- And in backup/7_melee_floor.approved_rows_3.luau: the four handguns and the two shotguns.
-- And in backup/7_melee_floor.approved_rows_4.luau: the three snipers.
-- And in backup/7_melee_floor.approved_rows_5.luau: the four rifles.
-- And in backup/7_melee_floor.approved_rows_6.luau: the four submachine guns.
-- And in backup/7_melee_floor.approved_rows_7.luau: the M249.
-- And in backup/7_melee_floor.approved_rows_8.luau: the M249 fired from the hip and the two-handed gun dives.
-- And in backup/7_melee_floor.approved_rows_9.luau: the slide with every gun.
-- And in backup/7_melee_floor.approved_rows_10.luau: prone and crawl with every melee weapon.
-- And in backup/7_melee_floor.approved_rows_11.luau: the Breakwater cutting bullets, with the figures that are shot at.
-- And in backup/7_melee_floor.approved_rows_12.luau: swimming, with the pool.
-- And in backup/7_melee_floor.approved_rows_13.luau: the bandage and the medkit, with their props.
-- The short draws, approved 2026-12-26: the figures show the game's own clips (<Set>Draw). The figure stands with
-- empty hands, draws, holds the weapon for a moment and puts it away again.
local DRAWN = { Breakwater = { "Breakwater", under = "SwordIdle" }, Katana = { "Katana" }, Bat = { "BaseballBat" }, Axe = { "FireAxe" }, Blunt = { "Sledgehammer" }, Crowbar = { "Crowbar" }, Shovel = { "FoldingShovel" }, Machete = { "Machete" },
	Baton = { "PoliceBaton" }, Tomahawk = { "Tomahawk" }, Kukri = { "Kukri" }, Knife = { "CombatKnife", true }, Butterfly = { "ButterflyKnife" }, Karambit = { "Karambit" } }
for set, each in DRAWN do each.under = each.under or set .. "Idle" end
-- Approved 2026-12-26 and off the floor: the bandage and the medkit. Upper body only, so the same clip is shown standing and walking.
local HEALING = { Bandage = { under = "Idle", name = "Bandage" }, BandageWalk = { under = "Walk", name = "BandageWalk", clip = "Bandage" }, Medkit = { under = "Idle", name = "Medkit" }, MedkitWalk = { under = "Walk", name = "MedkitWalk", clip = "Medkit" },
	BandageProne = { under = "Prone", name = "BandageProne" }, MedkitProne = { under = "Prone", name = "MedkitProne" } }
local LABELS = { Bandage = "Bandage", BandageWalk = "Bandage, walking", BandageProne = "Bandage, lying", Medkit = "Medkit", MedkitWalk = "Medkit, walking", MedkitProne = "Medkit, lying" }
-- The low ready at a wall, for the long guns: approved 2026-12-28 and in the main place's game (GunWall). AUG, P90, Vector, Uzi and the demo have clips
-- of their own only here: build_wall_hold.py puts them in MeleeFloor.Drafts. wall: how far in front of the middle of the body the wall stands (the
-- figure faces it, its back to you). "BEFORE" is how it was, at the same distance.
-- turned: reloading and lying down can't use the lowered hold, so there the whole body turns this many degrees to the left, along the wall. Also in the
-- main place's game since 2026-12-28 (GunWall.along), where it turns as far as it takes: about this much for somebody who looks straight at the wall.
local NICE = { BarrettM82 = "Barrett M82", Remington870 = "Remington 870", DoubleBarrel = "Double Barrel", AK47 = "AK-47", SCARL = "SCAR-L" }
local WALL = {}
local function shown(id, gun, clip, more) local e = { gun, gun = gun, clip = clip, under = clip, name = id } for k, v in more or {} do e[k] = v end WALL[id] = e end
for _, g in { { "M4A1", "Rifle" }, { "MP5", "Smg" }, { "Remington870", "Shotgun" }, { "BarrettM82", "Sniper" }, { "M249", "Lmg" } } do
	shown("Today" .. g[1], g[1], g[2] .. "Idle", { wall = 1.7, says = "BEFORE" }) shown("Wall" .. g[1], g[1], g[2] .. "Low", { wall = 1.7, says = "IN GAME" })
end
for gun, clip in { AK47 = "RifleLow", SCARL = "RifleLow", AUG = "AUGLow", P90 = "P90Low", Vector = "VectorLow", Uzi = "UziLow", AWM = "SniperLow", SVD = "SniperLow", DoubleBarrel = "ShotgunLow" } do shown("Low" .. gun, gun, clip) end
shown("LowWalkM4A1", "M4A1", "RifleLowWalk", { says = "WALKING" }) shown("LowWalkRemington870", "Remington870", "ShotgunLowWalk", { says = "WALKING" })
shown("LowCrouchM4A1", "M4A1", "RifleLowCrouch", { says = "CROUCHED" }) shown("LowCrouchRemington870", "Remington870", "ShotgunLowCrouch", { says = "CROUCHED" })
shown("LowDemoM4A1", "M4A1", "RifleLowDemo", { wall = 1.7, says = "DOWN AND UP" })
shown("TodayReloadM4A1", "M4A1", "M4Reload", { under = "RifleIdle", wall = 1.7, says = "RELOAD BEFORE" }) shown("IdeaReloadM4A1", "M4A1", "M4Reload", { under = "RifleIdle", wall = 2.5, turned = 70, says = "RELOAD IN GAME" })
shown("IdeaReloadM249", "M249", "M249Reload", { under = "LmgIdle", wall = 2.5, turned = 70, says = "RELOAD IN GAME" })
-- Lying at a wall: how it is in the game now (the body turned along it) and the new way (the body ahead, the gun across), not approved yet
for _, g in { { "M4A1", "Rifle", 76 }, { "BarrettM82", "Sniper", 84 } } do shown("TodayLie" .. g[1], g[1], g[2] .. "Prone", { wall = 2.3, turned = g[3], says = "IN GAME NOW" }) end
for _, g in { { "M4A1", "Rifle" }, { "BarrettM82", "Sniper" }, { "MP5", "Smg" }, { "Remington870", "Shotgun" }, { "M249", "Lmg" } } do shown("IdeaLie" .. g[1], g[1], g[2] .. "ProneLow", { wall = 2.05, says = "NEW" }) end
shown("IdeaLieReloadM4A1", "M4A1", "M4ProneLowReload", { under = "RifleProneLow", wall = 2.05, says = "NEW RELOAD" })
local ROWS = {
	{ Title = "LYING AT A WALL", Set = "", Move = "", Each = WALL, Spacing = 16, Clips = { "TodayLieM4A1", "IdeaLieM4A1", "TodayLieBarrettM82", "IdeaLieBarrettM82", "IdeaLieMP5", "IdeaLieRemington870", "IdeaLieM249", "IdeaLieReloadM4A1" } },
	{ Title = "AT A WALL", Set = "", Move = "", Each = WALL, Spacing = 14, Clips = { "TodayM4A1", "WallM4A1", "TodayMP5", "WallMP5", "TodayRemington870", "WallRemington870", "TodayBarrettM82", "WallBarrettM82", "TodayM249", "WallM249" } },
	{ Title = "LOW READY", Set = "", Move = "", Each = WALL, Spacing = 15, Clips = { "LowAK47", "LowSCARL", "LowAUG", "LowP90", "LowVector", "LowUzi", "LowAWM", "LowSVD", "LowDoubleBarrel" } },
	{ Title = "WALK, CROUCH", Set = "", Move = "", Each = WALL, Spacing = 15, Clips = { "LowWalkM4A1", "LowWalkRemington870", "LowCrouchM4A1", "LowCrouchRemington870", "LowDemoM4A1" } },
	{ Title = "RELOAD", Set = "", Move = "", Each = WALL, Spacing = 16, Clips = { "TodayReloadM4A1", "IdeaReloadM4A1", "IdeaReloadM249" } },
	{ Title = "DRAWS, LONG", Set = "", Move = "Draw", Each = DRAWN, Spacing = 18, Clips = { "Breakwater", "Katana", "Bat", "Axe", "Blunt" } },
	{ Title = "DRAWS, MIDDLE", Set = "", Move = "Draw", Each = DRAWN, Spacing = 18, Clips = { "Crowbar", "Shovel", "Machete", "Baton", "Tomahawk" } },
	{ Title = "DRAWS, SHORT", Set = "", Move = "Draw", Each = DRAWN, Spacing = 18, Clips = { "Kukri", "Knife", "Butterfly", "Karambit" } },
}
local WET = ROWS[1].Move == "Swim" or ROWS[1].Move == "Tread"      -- the pool is there only for swimming
local LIFT, SURFACE, TIP = if WET then 1.2 else 0, 3.3, math.rad(13)      -- the figures' ground over the floor, the water over their ground, how far a swimmer is tipped
local POOL = Vector3.new(152, 0, 92)
local CENTER, SIZE = Vector3.new(1140, 40, 1500), Vector3.new(300, 4, 300)
local SPACING, ROW, FIRST = 15, 24, 96          -- studs between rigs, between rows, and from the middle to the first row
local GRAY, FLOOR, PLATE = Color3.fromRGB(78, 80, 84), Color3.fromRGB(70, 73, 78), Color3.fromRGB(46, 48, 53)
local TOP = CENTER.Y + SIZE.Y/2

local area = workspace:FindFirstChild("MeleeFloor")
if area then assert(area:GetAttribute("MovementStudy"), "Workspace.MeleeFloor exists and is not mine; nothing changed") end
if not area then
	area = Instance.new("Model")
	area.Name = "MeleeFloor"
	area:SetAttribute("MovementStudy", true)
	area:SetAttribute("PlaybackSpeed", 1)
	area.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local floor = Instance.new("Part")
	floor.Name, floor.Anchored, floor.Material, floor.Color = "Floor", true, Enum.Material.SmoothPlastic, FLOOR
	floor.Size, floor.Position, floor.Parent = SIZE, CENTER, area
	area.Parent = workspace
end
-- As long as the rows need: the edge you arrive at stays where it is, the far edge moves out
local LONG = math.max(SIZE.Z, SIZE.Z/2 - FIRST + ROW*(#ROWS - 1 + 1) + 24)
area.Floor.Size = Vector3.new(SIZE.X, SIZE.Y, LONG)
area.Floor.Position = Vector3.new(CENTER.X, CENTER.Y, CENTER.Z + SIZE.Z/2 - LONG/2)

local function sign(name, text, size, at, height)     -- flat on the floor, read by somebody walking up to the rigs
	local old = area:FindFirstChild(name) if old then old:Destroy() end
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = name, true, false, false, false, false
	p.Material, p.Color, p.Size = Enum.Material.SmoothPlastic, PLATE, Vector3.new(size.Y, 0.1, size.X)
	p.CFrame = CFrame.new(at) * CFrame.Angles(0, -math.pi/2, 0)      -- words on a top face run along the part's Z
	local gui, label = Instance.new("SurfaceGui"), Instance.new("TextLabel")
	gui.Face, gui.SizingMode, gui.PixelsPerStud, gui.LightInfluence, gui.Parent = Enum.NormalId.Top, Enum.SurfaceGuiSizingMode.PixelsPerStud, 40, 0, p
	label.Size, label.BackgroundTransparency, label.Text, label.TextColor3 = UDim2.fromScale(1, 1), 1, text, Color3.fromRGB(236, 234, 228)
	label.FontFace, label.TextSize, label.Parent = Font.fromEnum(Enum.Font.GothamBold), height, gui
	p.Parent = area
end

local MELEE = game.ReplicatedStorage.Weapons.Melee
-- The butterfly knife's handles hang on real hinges, so its clips can flip it: Handle (the blade) in the hand, HandleA and HandleB on it.
local HINGES = { HandleA = CFrame.new(0, 0.484, -0.062), HandleB = CFrame.new(0, 0.484, 0.062) }
local RING = 0.60   -- from the middle of the karambit's grip to the middle of its ring
local function arm(r, kind, reverse)      -- the game's own model on the hand's grip, turned as Arsenal turns it
	local model, gun, handle = MELEE[kind], Instance.new("Model"), Instance.new("Part")
	gun.Name = "Gun" gun:SetAttribute("Kind", kind .. (if reverse then " reversed" elseif kind == "Breakwater" then " turning" else ""))
	handle.Name, handle.Size, handle.Transparency = "Handle", Vector3.one * 0.1, 1
	handle.CanCollide, handle.CanTouch, handle.CanQuery, handle.Massless, handle.Parent = false, false, false, true, gun
	local ring = kind == "Karambit" or kind == "CombatKnife"      -- hangs in the middle of its ring, so its clips can spin it around the finger
	local hold = if ring then CFrame.new(0, -RING, 0) * CFrame.Angles(0, 0, math.pi) elseif reverse then CFrame.Angles(0, 0, math.pi) elseif kind == "Breakwater" then CFrame.identity else CFrame.Angles(math.rad(50), 0, 0) * CFrame.Angles(-math.pi/2, 0, 0)
	for _, source in model:GetDescendants() do
		if not source:IsA("BasePart") then continue end
		local p = source:Clone()
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, false, true
		for _, w in p:GetChildren() do if w:IsA("WeldConstraint") or w:IsA("JointInstance") or w:IsA("LuaSourceContainer") then w:Destroy() end end
		local at, hinge = model:GetPivot():ToObjectSpace(source.CFrame), kind == "ButterflyKnife" and HINGES[source.Name]
		local w = Instance.new(if hinge then "Motor6D" else "Weld")
		w.Part0, w.Part1, w.Parent = handle, p, p
		if hinge then w.C0, w.C1 = hinge, at:Inverse() * hinge
		elseif kind == "ButterflyKnife" then w.C0 = at      -- the hold is in the hand's own joint
		else w.C0 = hold * at end
		p.Parent = gun
	end
	local flips = kind == "ButterflyKnife"
	local grip = Instance.new("Motor6D")      -- a joint that clips can turn
	grip.Name, grip.Part0, grip.Part1, grip.C0, grip.Parent = "RightGrip", r.RightHand, handle, r.RightHand.RightGripAttachment.CFrame * (if flips then hold elseif ring then CFrame.new(0, RING, 0) else CFrame.identity), r.RightHand
	gun.Parent = r
end

local fresh = game.ReplicatedStorage.Saltline.Arsenal:Clone()      -- Studio keeps the first version of a module it was asked for; a copy is always the newest
fresh.Name, fresh.Parent = "ArsenalFresh", game.ReplicatedStorage.Saltline
local Arsenal = require(fresh)
fresh:Destroy()
local function armGun(r, kind, at)      -- the real gun with all its loose parts, in the hand the way the Tool sits there
	local tool = Arsenal.tool(kind, "", 1)
	local gun, handle = Instance.new("Model"), tool.Handle
	gun.Name = "Gun" gun:SetAttribute("Kind", kind)
	for _, d in tool:GetDescendants() do if d:IsA("BasePart") then d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.Massless = false, false, false, false, true end end
	local grip = Instance.new("Motor6D")
	grip.Name, grip.Part0, grip.Part1, grip.C0, grip.C1, grip.Parent = "RightGrip", r.RightHand, handle, r.RightHand.RightGripAttachment.CFrame, at or tool.Grip, r.RightHand
	for _, c in tool:GetChildren() do c.Parent = gun end
	tool:Destroy()
	gun.Parent = r
end

local desc = Instance.new("HumanoidDescription")
desc.BodyTypeScale, desc.ProportionScale = 0, 0
for _, n in { "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" } do desc[n] = GRAY end
local added = {}
do
	local keep = {} for _, info in ROWS do for _, clip in info.Clips do local n = if info.Each then info.Each[clip].name or clip .. info.Move else info.Set .. clip keep["Rig_" .. n], keep["Label_" .. n] = true, true end end
	for _, v in area:GetChildren() do
		if keep[v.Name] then continue end
		if (v.Name:find("^Rig_") and v:GetAttribute("MovementStudy")) or v.Name:find("^Label_") or v.Name:find("^Title") or v.Name:find("^Demo_") or v.Name:find("^Shooter_") then v:Destroy() end
	end
end
for row, info in ROWS do
	local z, SPACING = CENTER.Z + FIRST - ROW*(row - 1 + (info.Back or 0)), info.Spacing or SPACING
	sign("Title" .. row, info.Title, Vector2.new(30, 4), Vector3.new(CENTER.X - (#info.Clips + 1)/2*SPACING - 14, TOP + 0.02, z), 110)      -- at the left end of the row
	for i, clip in info.Clips do
		local kind, weapon = info.Kinds and info.Kinds[clip], if info.Kinds then clip else info.Weapon
		local each = info.Each and info.Each[clip]
		local name = if each then each.name or clip .. info.Move elseif kind then info.Move .. "_" .. clip elseif clip == "Draw" and info.Draw then info.Draw elseif info.Named and info.Named[clip] then info.Named[clip] else info.Set .. clip
		local x = CENTER.X + (i - (#info.Clips + 1)/2)*SPACING
		sign("Label_" .. name, string.upper((if each and each.gun then (NICE[each.gun] or each.gun) .. (if each.says then ", " .. each.says else "") elseif each then (LABELS[clip] or each[1]):gsub("(%l)(%u)", "%1 %2") else clip:gsub("(%a)(%d)", "%1 %2"):gsub("BarrettM 82", "Barrett M82"))), Vector2.new(if each then 10 else 8, 2), Vector3.new(x, TOP + 0.02, z + (if each then 8.6 else 3.2)), if each then 40 else 66)      -- at its feet
		local place = CFrame.new(x, TOP + LIFT + 3, z) * CFrame.Angles(0, if each and each.wall then math.rad(each.turned or 0) else math.pi, 0) * CFrame.Angles(if info.Move == "Swim" then -TIP else 0, 0, 0)      -- facing whoever arrives, or a wall
		if each and each.wall then
			local w = Instance.new("Part")
			w.Name, w.Anchored, w.Material, w.Color, w.Size = "Demo_Wall_" .. name, true, Enum.Material.SmoothPlastic, Color3.fromRGB(150, 146, 136), Vector3.new(11, 8, 0.6)
			w.CFrame = CFrame.new(x, TOP + 4, z - each.wall - 0.3)
			w.Parent = area
		end
		local have = area:FindFirstChild("Rig_" .. name)
		if have and (have.HumanoidRootPart.Position - place.Position).Magnitude > 0.01 then have:PivotTo(place) end      -- its row has moved
		if have then      -- keep it, but give it the weapon again if the grip has changed
			if info.Gun then
				have.Gun:Destroy() have.RightHand.RightGrip:Destroy() armGun(have, weapon, info.Grip)      -- every time: how it sits in the hand may have changed
			elseif not each and have.Gun:GetAttribute("Kind") ~= info.Weapon .. (if info.Reverse then " reversed" elseif info.Weapon == "Breakwater" then " turning" else "") then
				have.Gun:Destroy() have.RightHand.RightGrip:Destroy()
				arm(have, info.Weapon, info.Reverse)
			end
			continue
		end
		local r = game.Players:CreateHumanoidModelFromDescriptionAsync(desc, Enum.HumanoidRigType.R15)
		r.Name = "Rig_" .. name
		for _, d in r:GetDescendants() do
			if d:IsA("LuaSourceContainer") then d:Destroy() elseif d:IsA("BasePart") then d.Color, d.CanTouch = GRAY, false end
		end
		local h = r:FindFirstChildOfClass("Humanoid")
		h.DisplayDistanceType, h.HealthDisplayType = Enum.HumanoidDisplayDistanceType.None, Enum.HumanoidHealthDisplayType.AlwaysOff
		h.BreakJointsOnDeath, h.EvaluateStateMachine = false, false
		r:SetAttribute("Clip", if each then each.clip or name elseif kind then kind .. info.Move else name)
		r:SetAttribute("Under", if each then each.under or name elseif kind then kind .. "Idle" else (info.UnderSet or info.Set) .. (info.Under and info.Under[clip] or "Idle"))
		r:SetAttribute("MovementStudy", true)
		r.HumanoidRootPart.Anchored = true
		r:PivotTo(place)
		r.Parent = area
		if info.Gun then armGun(r, weapon, info.Grip) elseif each and each.gun then armGun(r, each.gun) elseif each then if each[1] then arm(r, each[1], each[2]) end else arm(r, info.Weapon, info.Reverse) end
		table.insert(added, name)
		task.wait()
	end
end

for _, r in area:GetChildren() do      -- a figure can not play anything without one
	local h = r:IsA("Model") and r:FindFirstChildOfClass("Humanoid")
	if h and not h:FindFirstChildOfClass("Animator") then Instance.new("Animator").Parent = h end
end

-- The pool
for _, n in { "Water", "Surface", "DeflectFX", "Bullets", "AidProps" } do local was = area:FindFirstChild(n) if was then was:Destroy() end end
if WET then for name, v in { Water = { SURFACE + LIFT, 0.90, Color3.fromRGB(58, 140, 190) }, Surface = { 0.06, 0.82, Color3.fromRGB(130, 205, 235) } } do
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = name, true, false, false, false, false
	p.Material, p.Transparency, p.Color = Enum.Material.SmoothPlastic, v[2], v[3]
	p.Size = Vector3.new(POOL.X, v[1], POOL.Z)
	p.Position = Vector3.new(CENTER.X, TOP + (if name == "Water" then v[1]/2 else SURFACE + LIFT), CENTER.Z + FIRST - ROW*(#ROWS - 1)/2)
	p.Parent = area
end end

local aid = Instance.new("ModuleScript")
aid.Name, aid.Source, aid.Parent = "AidProps", [===[AID_PROPS_SOURCE]===], area
local old = area:FindFirstChild("Show") if old then old:Destroy() end
local s = Instance.new("Script")
s.Name, s.RunContext = "Show", Enum.RunContext.Client
s.Source = [==[-- Workspace.MeleeFloor.Show (Script, RunContext = Client). Studio only: does nothing in the live game.
-- Every rig plays the clip named in its "Clip" attribute over and over. Slides and dives really travel, then go back.
-- Speed: the "PlaybackSpeed" attribute of the floor (all rigs) or of one rig, or the keys [ and ] while you stand on the floor.
if not game:GetService("RunService"):IsStudio() then return end
local RunService = game:GetService("RunService")
local AnimationClipProvider = game:GetService("AnimationClipProvider")
local Players = game:GetService("Players")
local area = script.Parent
local floor = area:WaitForChild("Floor") :: BasePart
local clips = game:GetService("ReplicatedStorage"):WaitForChild("MovementClips")
local drafts = area:FindFirstChild("Drafts") -- clips that wait for approval: only here, the game does not know them
local function named(name: string): Instance? return drafts and drafts:FindFirstChild(name) or clips:FindFirstChild(name) end
local AidProps = require(area:WaitForChild("AidProps")) :: any
local PAUSE = 0.6 -- seconds between repeats of a move
local SPEEDS = { 0.1, 0.25, 0.5, 1, 1.5 }

local function near(): boolean
	local me = Players.LocalPlayer.Character
	return me ~= nil and (me:GetPivot().Position - floor.Position).Magnitude < 260
end
-- The clips in MovementClips are light copies without the movement (light_clips.luau). The script Full lends the full ones of the figures here
local whole = game:GetService("ReplicatedStorage"):WaitForChild("MeleeFloorClips", 20)
if whole then
	local begun = os.clock()
	while #whole:GetDescendants() < whole:GetAttribute("Count") and os.clock() - begun < 20 do task.wait() end
end
local function load(animator: Animator, clip: Instance): AnimationTrack
	local animation = Instance.new("Animation")
	-- the clip as it is saved right now, not the upload: so a figure can not show an old version or fail to load. Only a light clip that no
	-- figure had when Play began (you typed its name just now) comes from the upload, and does not turn the weapon in the hand
	local from = if clip:GetAttribute("Light") then whole and whole:FindFirstChild(clip.Name) else clip
	animation.AnimationId = if from then AnimationClipProvider:RegisterAnimationClip(from :: KeyframeSequence) else clip:GetAttribute("AssetId")
	return animator:LoadAnimation(animation)
end
-- Travel: 0..1 of the clip -> 0..1 of the distance
local function along(sequence: NumberSequence, x: number): number
	local keys = sequence.Keypoints
	for i = 2, #keys do
		local a, b = keys[i - 1], keys[i]
		if x <= b.Time then return a.Value + (b.Value - a.Value) * (x - a.Time) / (b.Time - a.Time) end
	end
	return keys[#keys].Value
end

-- The loose parts of a gun, as in the game: slide, hammer, trigger, and the magazine in the left hand during a reload
local GunParts = require(area:FindFirstChild("GunParts") or game:GetService("ReplicatedStorage"):WaitForChild("Saltline"):WaitForChild("GunParts")) :: any
local function gunShow(rig: Model): ((string?, AnimationTrack?, boolean) -> ())?
	local held = rig:FindFirstChild("Gun")
	local model = held and held:FindFirstChildOfClass("Model")
	if not model then return nil end
	local mag, hand = held:FindFirstChild("Mag"), rig:FindFirstChild("LeftHand")
	local copy: BasePart?
	local count = 0
	return function(name, track, fresh)
		if fresh then count += 1 end
		local at = if track and track.IsPlaying then track.TimePosition else nil
		local fires, loads, draws = name and name:find("Fire"), name and name:find("Reload"), name and name:find("Draw")
		GunParts.pose(model, { since = if fires then at else nil, count = if fires then math.max(count, 1) else nil, load = if loads and at then at / (track :: AnimationTrack).Length else nil, hand = hand, drawn = if draws then at else nil })
		local share = if loads and at and track then at / track.Length else 0
		local out = share > 0.2 and share < 0.711
		if out and not copy and mag and hand then
			local new = mag:Clone()
			new:ClearAllChildren()
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1, weld.C0, weld.Parent = hand, new, hand.CFrame:ToObjectSpace(mag.CFrame), new
			new.Parent, mag.Transparency, copy = rig, 1, new
		elseif not out and copy then
			copy:Destroy()
			mag.Transparency, copy = 0, nil
		end
	end
end

local function show(rig: Model): (number) -> ()
	local parts = gunShow(rig)
	local animator = rig:WaitForChild("Humanoid"):WaitForChild("Animator", 5) :: Animator
	assert(animator, rig.Name .. " has no Animator")
	local root = rig:WaitForChild("HumanoidRootPart") :: BasePart
	local home = root.CFrame
	local name, clip, track, rest = nil, nil, nil, 0
	-- A melee weapon is drawn from empty hands: it is away for the last part of the pause
	local bare, away = nil, false
	local worn, kind = nil, nil      -- its sheath on the body, exactly where the game hangs it
	local function dress(held)      -- the katana's empty sheath stays on the hip while the sword is out: his left hand holds it
		worn.refresh(held)
		if kind == "Katana" then for _, d in worn.model:GetDescendants() do if d:IsA("BasePart") and d.Name == "Katana" and not d:FindFirstAncestor("WornKatana") then d.Transparency = 0 end end end
	end
	local function hide(gone: boolean)
		if gone == away then return end
		away = gone
		for _, d in rig.Gun:GetDescendants() do if d:IsA("BasePart") then d.LocalTransparencyModifier = if gone then 1 else 0 elseif d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") then if d:GetAttribute("Lit") == nil then d:SetAttribute("Lit", d.Enabled) end d.Enabled = not gone and d:GetAttribute("Lit") end end
		if worn then dress(if gone then nil else kind) end
		if gone then bare:Play(0.12) else bare:Stop(0) end
	end
	-- A figure that heals: the roll, the case, the pad and the can, put in the hands after the animation has moved them
	local heals, prop = (rig:GetAttribute("Clip") or ""):match("^Bandage") or (rig:GetAttribute("Clip") or ""):match("^Medkit"), nil
	if heals then
		RunService.PostSimulation:Connect(function()
			if prop and track then if track.IsPlaying then prop.step(track.TimePosition) else prop.stop() end end
		end)
	end
	local under = named(rig:GetAttribute("Under") or "Idle")
	local idle = under and load(animator, under)
	if idle then
		idle.Looped = true
		idle.Priority = Enum.AnimationPriority.Movement -- below the figure's own clip: at the same priority the two are mixed half and half
		idle:Play(0)
	end
	return function(dt)
		local speed = (area:GetAttribute("PlaybackSpeed") or 1) * (rig:GetAttribute("PlaybackSpeed") or 1)
		if idle then idle:AdjustSpeed(speed) end
		if rig:GetAttribute("Clip") ~= name then -- also when you type another clip's name in Properties
			if track then track:Stop(0.1) end
			name, rest, track = rig:GetAttribute("Clip"), PAUSE, nil
			clip = named(name)
			root.CFrame = home
			if clip and clip ~= under then track = load(animator, clip) end
			if name and name:find("Draw$") and not bare then
				bare = load(animator, clips.Idle)
				bare.Looped, bare.Priority = true, Enum.AnimationPriority.Action3
				kind = (rig.Gun:GetAttribute("Kind") or ""):match("^%w+")
				local ok, gear = pcall(function() return (require(game:GetService("ReplicatedStorage").Saltline.Gear) :: any).wear(rig, kind .. ";1;;") end)
				worn = if ok then gear else nil
				if worn then dress(kind) end
			end
		end
		if not track or track.Length == 0 then
			if parts then parts(nil, nil, false) end
			return
		end
		if parts then parts(name, track, false) end
		if track.IsPlaying then
			track:AdjustSpeed(speed)
			local travel = clip:GetAttribute("Travel")
			if travel then
				root.CFrame = home * CFrame.new(0, 0, -along(travel, math.clamp(track.TimePosition / track.Length, 0, 1)) * clip:GetAttribute("TravelDistance"))
			end
		else
			rest -= dt * speed
			if bare and rest < 0.7 then hide(true) end
			if rest > 0 then return end
			rest = if bare then 1.9 elseif heals then 1.6 else PAUSE
			if heals then
				if prop then prop.clear() end
				prop = AidProps.new(rig, heals, name:find("Prone") ~= nil)
			end
			if bare then hide(false) end
			root.CFrame = home
			local kind = parts and name:find("Fire") and rig.Gun:GetAttribute("Kind")
			track:Play(if kind then 0.03 elseif bare then 0 else 0.05, kind and GunParts.KICK[kind] or 1, speed)
			if parts then parts(name, track, true) end
		end
	end
end

local steps, begun = {}, {}
RunService.PreAnimation:Connect(function(dt)
	if not near() then return end
	for _, rig in area:GetChildren() do -- each one once, when you are first near it, and on its own: a broken one can not hold up the rest
		if begun[rig] or not rig:IsA("Model") or not rig:GetAttribute("Clip") then continue end
		begun[rig] = true
		task.spawn(function() table.insert(steps, show(rig)) end)
	end
	for _, step in steps do step(dt) end
end)

local context = Instance.new("InputContext")
context.Name = "MeleeFloorKeys"
local function key(name: string, code: Enum.KeyCode, by: number)
	local action, binding = Instance.new("InputAction"), Instance.new("InputBinding")
	action.Name, action.Type, action.Parent = name, Enum.InputActionType.Bool, context
	binding.KeyCode, binding.Parent = code, action
	action.Pressed:Connect(function()
		if not near() then return end
		local at = table.find(SPEEDS, area:GetAttribute("PlaybackSpeed")) or 4
		area:SetAttribute("PlaybackSpeed", SPEEDS[math.clamp(at + by, 1, #SPEEDS)])
	end)
end
key("Slower", Enum.KeyCode.LeftBracket, -1)
key("Faster", Enum.KeyCode.RightBracket, 1)
context.Parent = script
]==]
s.Parent = area
local lender = area:FindFirstChild("Full") if lender then lender:Destroy() end
lender = Instance.new("Script")
lender.Name, lender.Source, lender.Parent = "Full", [==[-- Workspace.MeleeFloor.Full (Script). Studio only: does nothing in the live game.
-- Players get light copies of the animations; the full ones are in ServerStorage.MovementClipsFull. This lends the figures of this floor theirs,
-- because they play the saved clip, weapon turns and all (see load in Show).
if not game:GetService("RunService"):IsStudio() then return end
local full = game:GetService("ServerStorage"):FindFirstChild("MovementClipsFull")
local box = Instance.new("Folder")
box.Name = "MeleeFloorClips"
local names = { Idle = true }
for _, rig in script.Parent:GetChildren() do
	for _, what in { "Clip", "Under" } do
		local name = rig:GetAttribute(what)
		if name then names[name] = true end
	end
end
for name in names do
	local clip = full and full:FindFirstChild(name)
	if clip then clip:Clone().Parent = box end
end
box:SetAttribute("Count", #box:GetDescendants())
box.Parent = game:GetService("ReplicatedStorage")
]==], area
game:GetService("ChangeHistoryService"):SetWaypoint("Build melee floor")
return "melee floor, added: " .. table.concat(added, " ")
