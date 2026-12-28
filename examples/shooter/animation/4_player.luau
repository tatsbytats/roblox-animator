local source = [==[-- StarterPlayer.StarterCharacterScripts.MovementAnimations
-- Plays the clips in ReplicatedStorage.MovementClips on the local character and drives slide, dive, crouch and prone.
-- Layers, low to high: weapon pose (whole body) < legs < sprint < reload (arms and chest), slide, dive.
--
-- Talks to SaltlineClient through attributes on the character:
--   FaceYaw (written here)  direction the body faces while sprinting, sliding or diving; nil = face the camera
--   Busy    (written here)  true during slide and dive: no aiming or jumping, and no shooting unless Sliding
--   Sliding (written here)  true during a slide that leaves the hands free: a gun can be fired from the hip and reloaded
--   StanceSpeed (written here)  walking speed while crouched or prone, no sprinting; nil = standing
--   Lower   (written here)  studs the eyes are below standing height, for the camera and where shots start
--   Swing   (read here)     os.clock() of the last sword swing, set by SaltlineClient; plays the next slash
--   BladePosed (written here)  true: these clips aim the sword's blade, SaltlineKit leaves it alone
--   BladeGrip (written here)  CFrame of the karambit in the hand: upside down, and turned around the finger by its clips
--   Throwing (read here)    "Aim" while a charge is held back, "Throw" while it is thrown; an action cancels "Aim"
--
-- Every clip has its uploaded "rbxassetid://..." in an "AssetId" attribute. A clip without one gets a temporary id, which only
-- works in Studio: upload new clips before publishing, and give the game permission to use them.
local AnimationClipProvider = game:GetService("AnimationClipProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AIM_HOLD = 0.6 -- seconds the gun stays up after a shot
local HEAVY = 4.5 -- a gun whose muzzle is further than this from the grip is carried across the chest while running
local AIM_RANGE = 50 -- degrees GunAimUp and GunAimDown were made for
local LEAVE = { Slide = 0.92, DiveRoll = 1.08 } -- seconds after which moving on ends the clip early
local STANCES = { Crouch = { speed = 8, lower = 0.95 }, Prone = { speed = 4, lower = 3.1 } }
local PRONE_HOLD = 0.3 -- seconds the crouch key is held to lie down
local PRONE_RANGE = 30 -- degrees ProneUp was made for
local DRIVEN = { Slide = true, DiveRoll = true } -- these move the player by the clip's own Travel curve

-- Each melee weapon has its own set of clips. Every weapon not named in ANIMS uses the sword's.
type Set = { Name: string, Idle: string, Walk: string, Run: string, Crouch: string, Rise: string, Fall: string, Land: string, Slide: string, DiveRoll: string,
	Slashes: { string }, Moving: number, Draw: string?, Flourish: string? }
local ANIMS = { Karambit = "Karambit", Katana = "Katana", FireAxe = "Axe", Sledgehammer = "Blunt", BaseballBat = "Blunt", Crowbar = "Blunt" }
local SETS: { [string]: Set } = {}
-- slashes play in this order; while moving only the first "moving" of them, which have an "Up" clip for arms and chest
local function addSet(name: string, slashes: { string }, moving: number, draw: string?, flourish: string?)
	local new: any = { Name = name, Slashes = {}, Moving = moving, Draw = draw and name .. draw, Flourish = flourish and name .. flourish, DiveRoll = name .. "Dive" }
	for _, part in { "Idle", "Walk", "Run", "Crouch", "Rise", "Fall", "Land", "Slide" } do new[part] = name .. part end
	for i, slash in slashes do new.Slashes[i] = name .. slash end
	for _, move in { "Slide", "DiveRoll" } do LEAVE[new[move]], DRIVEN[new[move]] = LEAVE[move], DRIVEN[move] end
	SETS[name] = new
end
addSet("Sword", { "Slash1", "Slash2", "Slash3" }, 3)
addSet("Karambit", { "Slash1", "Slash2", "Slash3", "Stab" }, 4, "Draw", "Spin")
addSet("Katana", { "Slash1", "Slash2", "Slash3", "Stab" }, 4, "Draw")
addSet("Axe", { "Chop1", "Chop2", "Chop3", "Spin" }, 3)
addSet("Blunt", { "Swing1", "Swing2", "Swing3", "Heavy" }, 4)
local COMBO = 0.5 -- a swing this soon after the weapon is ready again plays the next slash
local HIT = 0.16 -- seconds from the click to the cut at most: damage is dealt at once, so slower wind-ups are sped up
local FLOURISH = 8 -- seconds of standing still before the karambit is spun
local SLASH_FACE = 0.4 -- seconds a swing keeps the body facing the camera

local character = script.Parent
local humanoid = character:WaitForChild("Humanoid") :: Humanoid
local root = character:WaitForChild("HumanoidRootPart") :: BasePart
local hips = character:WaitForChild("LowerTorso") :: BasePart
local animator = humanoid:WaitForChild("Animator") :: Animator
local clips = ReplicatedStorage:WaitForChild("MovementClips")
local inputs = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayContext")
local Config = require(ReplicatedStorage:WaitForChild("Saltline"):WaitForChild("Config"))
if humanoid.RigType ~= Enum.HumanoidRigType.R15 then return end

---------------------------------------------------------------- clips
-- Joint angles fit any avatar, but hip movement is in studs: fitHips scales it to each avatar's leg height.
local scale = humanoid.HipHeight / 2
local function fitted(clip: Instance): KeyframeSequence
	local copy = clip:Clone() :: KeyframeSequence
	for _, pose in copy:GetDescendants() do
		if pose.Name == "Handle" then pose:Destroy() end -- the karambit turning in the hand: see stepGrip
	end
	return copy
end

local NAMES = { "Idle", "Walk", "Run", "Slide", "DiveRoll", "SlideLegs", "GunIdle", "GunAim", "GunAimUp", "GunAimDown", "GunForward", "GunBack", "GunLeft", "GunRight", "GunAir", "GunWalk", "GunRun", "GunRunHeavy", "Reload",
	"GunCrouch", "CrouchIdle", "CrouchForward", "CrouchBack", "CrouchLeft", "CrouchRight", "Prone", "ProneUp", "ProneCrawl", "SwordProne", "SwordCrawl", "ProneReload", "ThrowAim", "Throw",
	"SwordGuard", "SwordBlock" }
local cuts: { [string]: number } = {} -- when a slash cuts
local spins: { [string]: { { Time: number, Turn: CFrame } } } = {} -- how a clip turns the weapon in the hand
local tracks: { [string]: AnimationTrack } = {}
local function load(name: string): boolean
	if rawget(tracks, name) then return true end
	local clip = clips:WaitForChild(name)
	local id = clip:GetAttribute("AssetId")
	if not id then
		if not RunService:IsStudio() then
			warn("MovementAnimations: " .. name .. " has no AssetId")
			return false
		end
		id = AnimationClipProvider:RegisterAnimationClip(fitted(clip))
	end
	local turns = {}
	for _, key in clip:GetKeyframes() do
		for _, d in key:GetDescendants() do
			if d.Name == "Cut" and d:IsA("KeyframeMarker") then cuts[name] = key.Time end
			if d.Name == "Handle" and d:IsA("Pose") then table.insert(turns, { Time = key.Time, Turn = d.CFrame }) end
		end
	end
	if #turns > 0 then
		table.sort(turns, function(a, b) return a.Time < b.Time end)
		spins[name] = turns
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	tracks[name] = animator:LoadAnimation(animation)
	return true
end
local function clipsOf(set: Set): { string }
	local names = { set.Idle, set.Walk, set.Run, set.Crouch, set.Rise, set.Fall, set.Land, set.Slide, set.DiveRoll }
	for i, slash in set.Slashes do
		table.insert(names, slash)
		if i <= set.Moving then table.insert(names, slash .. "Up") end
	end
	if set.Draw then table.insert(names, set.Draw) end
	if set.Flourish then table.insert(names, set.Flourish) end
	return names
end
local ready: { [string]: boolean } = {} -- sets whose clips are all loaded
for _, name in table.move(clipsOf(SETS.Sword), 1, 99, #NAMES + 1, NAMES) do
	if not load(name) then return end -- the default animations stay
end
ready.Sword = true
-- The other sets one clip a frame, so nothing stutters. Until a set is in, or if it is not published, its weapon uses the sword's.
local loader = task.spawn(function()
	for name, set in SETS do
		local all = true
		for _, clip in clipsOf(set) do
			if not load(clip) then all = false break end
			RunService.Heartbeat:Wait()
		end
		ready[name] = all
	end
end)
local runSpeed = clips.Run:GetAttribute("AuthoredSpeed") * scale
local walkSpeed = clips.GunForward:GetAttribute("AuthoredSpeed") * scale
local crouchSpeed = clips.CrouchForward:GetAttribute("AuthoredSpeed") * scale
local crawlSpeed = clips.ProneCrawl:GetAttribute("AuthoredSpeed") * scale

-- Fades a looping track to a weight; only talks to the engine when something changed.
local weights: { [string]: number } = {}
local function blend(name: string, weight: number, fade: number, phase: number?)
	local old = weights[name] or 0
	if weight < 0.02 then weight = 0 end
	if weight == old or (weight > 0 and old > 0 and math.abs(weight - old) < 0.04) then return end
	weights[name] = weight
	local track = tracks[name]
	if weight == 0 then
		track:Stop(fade)
	elseif old == 0 then
		track:Play(fade, weight)
		if phase then track.TimePosition = phase * track.Length end
	else
		track:AdjustWeight(weight, fade)
	end
end

---------------------------------------------------------------- crouch, prone
local stance: string? = nil
local stanceChanged = false -- makes the next blend a slower one
local lower = 0
local function setStance(new: string?)
	if new == stance then return end
	stance, stanceChanged = new, true
	character:SetAttribute("StanceSpeed", new and STANCES[new].speed)
end

---------------------------------------------------------------- slide, dive
local action: string? = nil
local actionDir = Vector3.zero
local push: LinearVelocity? = nil
local connections = {}

local function yawOf(dir: Vector3): number return math.atan2(-dir.X, -dir.Z) end
local function along(sequence: NumberSequence, x: number): number
	local keys = sequence.Keypoints
	for i = 2, #keys do
		if x <= keys[i].Time then
			local a, b = keys[i - 1], keys[i]
			return a.Value + (b.Value - a.Value) * (x - a.Time) / (b.Time - a.Time)
		end
	end
	return keys[#keys].Value
end

-- A move runs to its end: until then no other move, stance or jump may cut in
local function locked(): boolean
	return action ~= nil and (DRIVEN[action] == true or tracks[action].TimePosition < LEAVE[action])
end
-- Once a gun is fired or reloaded in a slide, "SlideLegs" (the same slide, hips and legs only) takes over from the whole-body
-- clip, which runs on unseen to time the move. The arms and chest then aim or reload as they do standing up.
local slideSplit = false
local function splitSlide(on: boolean, fade: number)
	if on == slideSplit then return end
	slideSplit = on
	tracks.Slide:AdjustWeight(if on then 0.001 else 1, fade)
	if on then
		tracks.SlideLegs:Play(fade)
		tracks.SlideLegs.TimePosition = tracks.Slide.TimePosition
	else
		tracks.SlideLegs:Stop(fade)
	end
end
local function finish(fade: number)
	if not action then return end
	if slideSplit then
		slideSplit = false
		tracks.SlideLegs:Stop(fade)
	end
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	tracks[action]:Stop(fade)
	action = nil
	character:SetAttribute("Busy", nil)
	character:SetAttribute("Sliding", nil)
	if push then
		push:Destroy()
		push = nil
	end
end

-- Long guns are carried across the chest, short ones muzzle up
local function long(tool: Tool): boolean
	local muzzle = tool:FindFirstChild("Muzzle", true)
	return muzzle ~= nil and muzzle:IsA("Attachment") and -muzzle.Position.Z > HEAVY
end
-- The clips for a tool, nil unless it is a melee weapon
local function setOf(tool: Tool?): Set?
	local spec = tool and Config.Weapons[tool.Name]
	if not spec or not spec.Melee then return nil end
	local name = ANIMS[tool.Name]
	return if name and ready[name] then SETS[name] else SETS.Sword
end
local function held(): Set? return setOf(character:FindFirstChildOfClass("Tool")) end

-- Slashes: the whole body when standing, only arms and chest ("Up") over moving legs
local slash: string? = nil
local slashAt, slashStep = -math.huge, 0
local function stopSlash(fade: number)
	if slash then tracks[slash]:Stop(fade) end
	slash = nil
end
-- Drawing the weapon, or spinning it while waiting: anything else ends it
local extra: string? = nil
local function stopExtra(fade: number)
	if extra then tracks[extra]:Stop(fade) end
	extra = nil
end

local GROUND = {
	[Enum.HumanoidStateType.Running] = true, [Enum.HumanoidStateType.RunningNoPhysics] = true, [Enum.HumanoidStateType.Landed] = true,
}
local function start(name: string, dir: Vector3)
	if character:GetAttribute("Throwing") == "Aim" then character:SetAttribute("Throwing", nil) end -- keeps the charge
	finish(0.05)
	stopSlash(0.06)
	stopExtra(0.06)
	setStance(nil)
	action, actionDir = name, dir
	tracks[name]:Play(0.06)
	if DRIVEN[name] then
		character:SetAttribute("Busy", true)
		if name == "Slide" then character:SetAttribute("Sliding", true) end
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
		local at = root:FindFirstChild("RootAttachment")
		if not at then
			at = Instance.new("Attachment")
			at.Name, at.Parent = "RootAttachment", root
		end
		local mover = Instance.new("LinearVelocity")
		mover.Attachment0, mover.RelativeTo = at :: Attachment, Enum.ActuatorRelativeTo.World
		mover.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
		mover.PrimaryTangentAxis, mover.SecondaryTangentAxis = Vector3.xAxis, Vector3.zAxis
		mover.PlaneVelocity, mover.MaxForce, mover.Parent = Vector2.zero, 1e6, root
		push = mover
	end
end

local function heading(): Vector3
	local dir = humanoid.MoveDirection
	if dir.Magnitude < 0.1 then dir = root.CFrame.LookVector end
	return (dir * Vector3.new(1, 0, 1)).Unit
end
local function canMove(): boolean
	return humanoid.Health > 0 and GROUND[humanoid:GetState()] == true and not locked()
end
local function tryMove(name: string)
	if not canMove() then return end
	local set: any = held()
	start(if set then set[name] else name, heading())
end
table.insert(connections, inputs:WaitForChild("Dive").Pressed:Connect(function() tryMove("DiveRoll") end))

-- One key: slide while sprinting, otherwise tap to crouch or stand up, hold to lie down
local crouchHeld: number? = nil -- when the key went down, while it may still turn into prone
table.insert(connections, inputs:WaitForChild("Crouch").Pressed:Connect(function()
	crouchHeld = nil
	if not canMove() then return end
	if inputs.Sprint:GetState() and humanoid.MoveDirection.Magnitude > 0.1 then
		tryMove("Slide")
	elseif stance then
		setStance(nil)
	else
		setStance("Crouch")
		crouchHeld = os.clock()
	end
end))
local function stepCrouchKey()
	if not crouchHeld then return end
	if stance ~= "Crouch" or not inputs.Crouch:GetState() then
		crouchHeld = nil
	elseif os.clock() - crouchHeld >= PRONE_HOLD then
		crouchHeld = nil
		setStance("Prone")
	end
end
table.insert(connections, inputs.Sprint.Pressed:Connect(function() setStance(nil) end))

local function stepAction(moving: boolean)
	local name = action
	if not name then return end
	local track = tracks[name]
	if track.Length == 0 then return end
	local t = track.TimePosition
	if not track.IsPlaying then
		finish(0)
	elseif moving and t > LEAVE[name] then
		finish(0.15)
	elseif push then
		local clip = clips[name]
		local travel, x, step = clip:GetAttribute("Travel"), t / track.Length, 0.02
		local slope = (along(travel, math.min(x + step, 1)) - along(travel, x)) / step
		local v = actionDir * slope * clip:GetAttribute("TravelDistance") / track.Length
		push.PlaneVelocity = Vector2.new(v.X, v.Z)
	end
end

---------------------------------------------------------------- melee
local still = false -- standing on the ground, not crouched
local landing: string? = nil
local slashSet: Set? = nil
local function stopLanding(fade: number)
	if landing then tracks[landing]:Stop(fade) end
	landing = nil
end
local function playSlash(name: string, fade: number)
	slash = name
	tracks[name]:Play(fade, 1, math.max(1, (cuts[name] or 0) / HIT))
end
local function swing()
	local tool = character:FindFirstChildOfClass("Tool")
	local set = setOf(tool)
	if not character:GetAttribute("Swing") or not tool or not set or (action and DRIVEN[action]) then return end
	local now = os.clock()
	local count = if still then #set.Slashes else set.Moving
	slashStep = if set == slashSet and now - slashAt < Config.Weapons[tool.Name].Interval + COMBO then slashStep % count + 1 else 1
	slashAt, slashSet = now, set
	finish(0.06)
	stopSlash(0.05)
	stopExtra(0.05)
	stopLanding(0.05)
	tracks.SwordBlock:Stop(0.05)
	playSlash(set.Slashes[slashStep] .. (if still then "" else "Up"), 0.04)
end
table.insert(connections, character:GetAttributeChangedSignal("Swing"):Connect(swing))

local guardCharge = math.huge
local function stepSlash(set: Set?, guarding: boolean, tool: Tool?)
	if slash then
		local track = tracks[slash]
		if set ~= slashSet or guarding then
			stopSlash(0.1)
		elseif not track.IsPlaying then
			slash = nil
		elseif not still and not slash:find("Up") then -- walked off or jumped: free the legs, carry on with the arms
			local at, up = track.TimePosition, slash .. "Up"
			stopSlash(0.12)
			if rawget(tracks, up) then
				playSlash(up, 0.08)
				tracks[up].TimePosition = at
			end
		elseif track.Speed > 1 and track.TimePosition >= cuts[slash] then
			track:AdjustSpeed(1) -- fast wind-up, follow-through at its own pace
		end
	end
	-- every blocked hit costs charge
	local charge = tool and tool:GetAttribute("Charge") or math.huge
	if guarding and charge < guardCharge - 0.5 then tracks.SwordBlock:Play(0.03) end
	guardCharge = charge
end

local drawnTool: Tool? = nil
local calmSince = 0
local function stepExtra(set: Set?, tool: Tool?, calm: boolean)
	local now = os.clock()
	if tool ~= drawnTool then
		drawnTool, calmSince = tool, now
		stopExtra(0.05)
		if calm and set and set.Draw then
			extra = set.Draw
			tracks[set.Draw]:Play(0)
		end
	end
	if not calm then
		calmSince = now
		stopExtra(0.12)
	elseif extra and not tracks[extra].IsPlaying then
		extra, calmSince = nil, now
	elseif not extra and set and set.Flourish and now - calmSince > FLOURISH then
		extra = set.Flourish
		tracks[extra]:Play(0.15)
	end
end

-- The karambit sits upside down in the fist and turns around the finger in its ring. SaltlineKit puts it where BladeGrip says.
local RING = 0.6 -- from the middle of the grip to the middle of the ring
local CLAW = CFrame.Angles(0, 0, math.pi) * CFrame.Angles(math.pi / 2, 0, 0)
local FORWARD = CFrame.Angles(math.rad(50), 0, 0)
local grip: CFrame? = nil
local function stepGrip(set: Set?, dt: number)
	if set ~= SETS.Karambit then
		if grip then
			grip = nil
			character:SetAttribute("BladeGrip", nil)
		end
		return
	end
	local name = slash or extra
	local turns = name and spins[name]
	if turns then
		local at = tracks[name].TimePosition
		local i = 2
		while i < #turns and turns[i].Time < at do i += 1 end
		local a, b = turns[i - 1], turns[i]
		local turn = a.Turn:Lerp(b.Turn, math.clamp((at - a.Time) / (b.Time - a.Time), 0, 1))
		grip = CFrame.new(0, RING, 0) * turn * CFrame.new(0, -RING, 0) * CLAW
	else
		local goal = if stance == "Prone" then FORWARD else CLAW -- lying down it points ahead like the sword
		grip = if grip then grip:Lerp(goal, 1 - math.exp(-25 * dt)) else goal
	end
	character:SetAttribute("BladeGrip", grip)
end

---------------------------------------------------------------- reload
-- Upper body only, over whatever the legs do. The server sets "Reloading" on the gun for as long as the reload takes.
local reloadingGun: Tool? = nil
local handMag: BasePart? = nil -- the magazine while it is in the left hand (seen by this player only)
local gunMag: BasePart? = nil

local function magBack()
	if handMag then handMag:Destroy() end
	if gunMag then gunMag.LocalTransparencyModifier = 0 end
	handMag, gunMag = nil, nil
end
local function magOut()
	magBack()
	local hand = character:FindFirstChild("LeftHand")
	if not reloadingGun or not hand then return end
	for _, part in reloadingGun:GetChildren() do
		if part:IsA("BasePart") and (part.Name:match("^Mag%d*$") or part.Name:match("^Drum%d*$")) then
			local copy = part:Clone()
			copy:ClearAllChildren()
			copy.Anchored, copy.CanCollide, copy.CanTouch, copy.CanQuery, copy.Massless = false, false, false, false, true
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1, weld.C0, weld.Parent = hand, copy, hand.CFrame:ToObjectSpace(part.CFrame), copy
			copy.Parent = character
			part.LocalTransparencyModifier = 1
			handMag, gunMag = copy, part
			return
		end
	end
end
for _, name in { "Reload", "ProneReload" } do
	table.insert(connections, tracks[name]:GetMarkerReachedSignal("MagOut"):Connect(magOut))
	table.insert(connections, tracks[name]:GetMarkerReachedSignal("MagIn"):Connect(magBack))
end

---------------------------------------------------------------- throwing a charge
-- SaltlineClient sets "Throwing" to "Aim" while the key is held, "Throw" once it is let go, and nil when it is over.
local RELEASE = 0.1333 -- seconds into Throw when the charge leaves the hand
local throwing: string? = nil
local ball: BasePart? = nil -- the charge in the left hand (seen by this player only)
local function dropBall()
	if ball then ball:Destroy() end
	ball = nil
end
local function stepThrow()
	local now = character:GetAttribute("Throwing")
	if now ~= throwing then
		throwing = now
		if now == "Aim" then
			if stance == "Prone" then setStance("Crouch") end -- no room to throw lying down
			if action and not DRIVEN[action] then finish(0.1) end
			magBack()
			tracks.Throw:Stop(0.1)
			tracks.ThrowAim:Play(0.12)
			dropBall()
			local hand = character:FindFirstChild("LeftHand") :: BasePart
			if hand then
				local new = Instance.new("Part")
				new.Name, new.Shape, new.Size, new.Material, new.Color = "ChargeInHand", Enum.PartType.Ball, Vector3.one, Enum.Material.Neon, Color3.fromRGB(110, 255, 220)
				new.CanCollide, new.CanTouch, new.CanQuery, new.Massless = false, false, false, true
				local weld = Instance.new("Weld")
				weld.Part0, weld.Part1, weld.C0, weld.Parent = hand, new, CFrame.new(0, -0.55, 0), new
				new.Parent = character
				ball = new
			end
		elseif now == "Throw" then
			tracks.ThrowAim:Stop(0.05)
			tracks.Throw:Play(0.03)
		else
			tracks.ThrowAim:Stop(0.15)
			tracks.Throw:Stop(0.2)
			dropBall()
		end
	elseif ball and throwing == "Throw" and tracks.Throw.TimePosition >= RELEASE then
		dropBall()
	end
end

local reloadShown = 1
local reloadName = "Reload"
local function stepReload(gun: Tool?, gunSlide: boolean?)
	local wanted = if stance == "Prone" then "ProneReload" else "Reload"
	if gun and gun == reloadingGun and wanted ~= reloadName and tracks[reloadName].IsPlaying then -- lay down or got up halfway: carry on from the same moment
		local at, rate = tracks[reloadName].TimePosition, tracks[reloadName].Speed
		tracks[reloadName]:Stop(0.25)
		tracks[wanted]:Play(0.25, 1, rate)
		tracks[wanted].TimePosition = at
		reloadName, reloadShown = wanted, 1
	elseif gun ~= reloadingGun then
		if gun then reloadName = wanted end
	end
	local track = tracks[reloadName]
	if gun ~= reloadingGun then
		reloadingGun = gun
		magBack()
		if gun then
			reloadShown = 1
			track:Play(0.1)
			track.TimePosition = 0
			if track.Length > 0 then track:AdjustSpeed(track.Length / math.max(Config.reload(Players.LocalPlayer, gun), 0.2)) end
		else
			track:Stop(0.15)
		end
	end
	-- a slide, dive or throw takes the arms for its own pose; the reload keeps counting underneath
	local show = if (action and not gunSlide) or throwing then 0 else 1
	if gun and show ~= reloadShown then
		reloadShown = show
		track:AdjustWeight(math.max(show, 0.001), 0.1)
	end
end

---------------------------------------------------------------- facing
local turn: number? = nil -- smoothed FaceYaw
local function face(target: number?, cameraYaw: number, dt: number)
	if not turn and not target then return end
	local now, goal = turn or cameraYaw, target or cameraYaw
	local gap = (goal - now + math.pi) % (2 * math.pi) - math.pi
	now += gap * (1 - math.exp(-20 * dt))
	turn = if not target and math.abs(gap) < 0.03 then nil else now
	character:SetAttribute("FaceYaw", turn)
end

---------------------------------------------------------------- every frame
local RUNS = { "Run", "GunRun", "GunRunHeavy" } -- same stride and length, so they swap mid-step
local WALKS = { "Walk", "GunWalk" } -- the upper body over the walking legs below
for _, set in SETS do
	table.insert(RUNS, set.Run)
	table.insert(WALKS, set.Walk)
end
local CYCLES = { "GunForward", "GunBack", "GunRight", "GunLeft", "CrouchForward", "CrouchBack", "CrouchRight", "CrouchLeft", table.unpack(RUNS) }
table.move(WALKS, 1, #WALKS, #CYCLES + 1, CYCLES)
local aimUntil = 0
local airTime = 0
local phase = 0
local way = Vector2.new(0, 1) -- smoothed direction of travel: X right, Y forward
local function step(dt: number)
	local state = humanoid:GetState()
	local v = root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	local wish = humanoid.MoveDirection
	local moving = wish.Magnitude > 0.1 and speed > 0.75 -- released keys go straight to standing
	local tool = character:FindFirstChildOfClass("Tool")
	local spec = tool and Config.Weapons[tool.Name]
	local armed = spec ~= nil and not spec.Melee
	local set = setOf(tool)
	local blade = set ~= nil
	local ground, now = GROUND[state] == true, os.clock()
	local special = not ground and state ~= Enum.HumanoidStateType.Jumping and state ~= Enum.HumanoidStateType.Freefall

	local fell = if ground then airTime else 0 -- how long the fall that just ended was
	airTime = if ground then 0 else airTime + dt
	still = ground and not moving and not stance
	if stance and (special or state == Enum.HumanoidStateType.Jumping or airTime > 0.25) then setStance(nil) end

	stepAction(moving)
	stepCrouchKey()
	local look = workspace.CurrentCamera.CFrame.LookVector
	stepThrow()
	local gunSlide = armed and action == "Slide" -- the hands stay free to fire from the hip and reload
	local free = (gunSlide or not (action and DRIVEN[action])) and not throwing
	local firing = free and inputs.Fire:GetState()
	if firing and armed then aimUntil = now + AIM_HOLD end
	local held = free and not gunSlide and inputs.Aim:GetState() -- aims a gun, raises the guard with the blade
	local aiming = armed and free and (held or now < aimUntil)
	if stance == "Prone" and blade and (firing or held) then setStance("Crouch") end -- no room to swing or guard lying down
	local crouch, prone = stance == "Crouch", stance == "Prone"
	if prone then character:SetAttribute("StanceSpeed", if aiming then 0 else STANCES.Prone.speed) end -- lie still to aim
	local sprinting = moving and ground and not stance and not throwing and not (blade and now - slashAt < SLASH_FACE) and not aiming and not firing and not held and inputs.Sprint:GetState()
	local pacing = moving and ground and not sprinting and not stance -- walking upright

	stepReload(if armed and tool:GetAttribute("Reloading") then tool else nil, gunSlide)
	if action == "Slide" then splitSlide(gunSlide and (aiming or reloadingGun ~= nil), 0.1) end

	-- eyes, camera and shots come down with the body
	local goal = if stance then STANCES[stance].lower else 0
	if lower ~= goal then
		lower += (goal - lower) * (1 - math.exp(-11 * dt))
		if math.abs(goal - lower) < 0.01 then lower = goal end
		character:SetAttribute("Lower", if lower == 0 then nil else lower)
	end
	local slow = if stanceChanged then 0.28 else 0 -- fade for getting down and up
	stanceChanged = false

	-- one phase for all cycles, so arms and legs keep step
	local rate = if sprinting then speed / runSpeed / tracks.Run.Length
		elseif crouch then speed / crouchSpeed / tracks.CrouchForward.Length
		elseif prone then speed / crawlSpeed / tracks.ProneCrawl.Length * (if way.Y < -0.3 then -1 else 1) -- crawling back plays it backwards
		else speed / walkSpeed / tracks.GunForward.Length
	if rate ~= rate then rate = 0 end -- 0/0 while a clip is still loading: it would stay in the phase for good
	phase = (phase + dt * math.clamp(rate, -6, 6)) % 1

	-- gun pose; swimming, climbing and sitting are left to the default Animate script
	local lean = if gunSlide then math.deg(math.asin(math.clamp(hips.CFrame.LookVector.Y, -1, 1))) else 0 -- a slide leans back: aim that much lower
	local up = math.clamp((math.deg(math.asin(math.clamp(look.Y, -1, 1))) - lean) / AIM_RANGE, -1, 1)
	local gun, aim = armed and not special and not prone, if aiming then 1 else 0
	blend("GunIdle", if gun and stance ~= "Crouch" and not pacing then 1 - aim else 0, math.max(0.18, slow))
	blend("GunWalk", if gun and pacing then 1 - aim else 0, 0.18, phase)
	blend("Walk", if pacing and not tool then 1 else 0, 0.18, phase)
	blend("GunCrouch", if gun and stance == "Crouch" then 1 - aim else 0, math.max(0.18, slow))
	local raising = math.max(if gunSlide then 0.03 else 0.1, slow) -- a slide leans back and up again quickly
	blend("GunAim", if gun then aim * (1 - math.abs(up)) else 0, raising)
	blend("GunAimUp", if gun then aim * math.max(up, 0) else 0, raising)
	blend("GunAimDown", if gun then aim * math.max(-up, 0) else 0, raising)
	blend("Idle", if tool or special or prone or not ground or (moving and not crouch) then 0 else 1, math.max(0.2, slow))

	-- the guard, and the sword in the air: swept back on the way up, over the shoulder on the way down
	local guarding = blade and held and not special and not prone and not tool:GetAttribute("Broken")
	stepSlash(set, guarding, tool)
	local air = tool ~= nil and not special and not stance and not ground
	local leap = air and blade and not guarding
	local rise = math.clamp((v.Y + 20) / 40, 0, 1)
	blend("GunAir", if air and not leap then 1 else 0, 0.12)
	local upright = blade and not special and not guarding
	for _, s in SETS do
		local on = s == set
		blend(s.Rise, if on and leap then rise else 0, 0.12)
		blend(s.Fall, if on and leap then 1 - rise else 0, 0.12)
		blend(s.Idle, if on and upright and not stance and not pacing then 1 else 0, math.max(0.18, slow))
		blend(s.Walk, if on and upright and pacing then 1 else 0, 0.18, phase)
		blend(s.Crouch, if on and upright and crouch then 1 else 0, math.max(0.18, slow))
	end
	local calm = still and set ~= nil and not guarding and not slash and not action and not throwing
	if set and calm and fell > 0.25 then
		landing = set.Land
		tracks[set.Land]:Play(0.05)
	elseif not calm then
		stopLanding(0.12)
	end
	stepExtra(set, tool, calm and not (landing and tracks[landing].IsPlaying))
	stepGrip(set, dt)

	-- blade across the front to block
	blend("SwordGuard", if guarding then 1 else 0, math.max(0.09, slow))
	blend("CrouchIdle", if crouch and not moving then 1 else 0, math.max(0.15, slow))

	-- lying down: the gun always points ahead, and up to 30 degrees up when aiming
	local crawling = prone and moving
	local raise = if aiming then math.clamp(up * AIM_RANGE / PRONE_RANGE, 0, 1) else 0
	blend("Prone", if prone and not blade and not crawling then 1 - raise else 0, math.max(0.15, slow))
	blend("ProneUp", if prone and not blade and not crawling then raise else 0, math.max(0.15, slow))
	blend("SwordProne", if prone and blade and not crawling then 1 else 0, math.max(0.2, slow))
	blend("ProneCrawl", if crawling and not blade then 1 else 0, math.max(0.2, slow), phase)
	blend("SwordCrawl", if crawling and blade then 1 else 0, math.max(0.2, slow), phase)

	-- legs: all cycles share one phase, so changing direction or speed never crosses the feet
	local walking = moving and ground and not sprinting and not prone
	local runClip = if set then set.Run elseif not armed then "Run" elseif long(tool) then "GunRunHeavy" else "GunRun"
	if walking or crawling then
		local flat = root.CFrame:VectorToObjectSpace(wish)
		way = way:Lerp(Vector2.new(flat.X, -flat.Z), 1 - math.exp(-14 * dt))
	end
	local sum = math.max(math.abs(way.X) + math.abs(way.Y), 0.01)
	local legs = if walking then 1 / sum else 0
	blend("GunForward", if crouch then 0 else math.max(way.Y, 0) * legs, math.max(0.12, slow), phase)
	blend("CrouchForward", if crouch then math.max(way.Y, 0) * legs else 0, math.max(0.12, slow), phase)
	blend("GunBack", if crouch then 0 else math.max(-way.Y, 0) * legs, math.max(0.12, slow), phase)
	blend("CrouchBack", if crouch then math.max(-way.Y, 0) * legs else 0, math.max(0.12, slow), phase)
	blend("GunRight", if crouch then 0 else math.max(way.X, 0) * legs, math.max(0.12, slow), phase)
	blend("CrouchRight", if crouch then math.max(way.X, 0) * legs else 0, math.max(0.12, slow), phase)
	blend("GunLeft", if crouch then 0 else math.max(-way.X, 0) * legs, math.max(0.12, slow), phase)
	blend("CrouchLeft", if crouch then math.max(-way.X, 0) * legs else 0, math.max(0.12, slow), phase)
	for _, name in RUNS do blend(name, if sprinting and name == runClip then 1 else 0, 0.15, phase) end
	for _, name in { "ProneCrawl", "SwordCrawl" } do
		if weights[name] and weights[name] > 0 and math.abs(tracks[name].Speed - rate * tracks[name].Length) > 0.03 then tracks[name]:AdjustSpeed(rate * tracks[name].Length) end
	end
	for _, name in CYCLES do
		if weights[name] and weights[name] > 0 then
			local playback = rate * tracks[name].Length
			if math.abs(tracks[name].Speed - playback) > 0.03 then tracks[name]:AdjustSpeed(playback) end
		end
	end

	-- body direction: into the slide, dive or sprint, and where empty hands walk; otherwise where the camera looks
	local target = nil
	if action then
		-- shooting in a slide faces the camera, turned a little because leaning back swings the gun to the right
		target = if gunSlide and aiming then yawOf(look) + math.rad(lean / 3) else yawOf(actionDir)
	elseif sprinting or (pacing and not tool) then
		target = yawOf(wish)
	end
	face(target, yawOf(look), dt)
end
table.insert(connections, RunService.PreAnimation:Connect(step))

-- The clips are made for legs 2 studs high. Right after the engine has posed everybody, the hips of taller and shorter avatars are
-- moved as much more or less. Every player's, because each screen poses all of them itself.
local fittedHips: { [Instance]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
local function fitHips()
	for _, player in Players:GetPlayers() do
		local model = player.Character
		local body, torso = model and model:FindFirstChildOfClass("Humanoid"), model and model:FindFirstChild("LowerTorso")
		local joint: any = torso and torso:FindFirstChild("Root")
		if not body or not joint or body.HipHeight < 0.5 or not (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then continue end
		local now = joint.Transform
		if now == fittedHips[joint] then continue end -- far away the engine skips frames: this one is done already
		joint.Transform = now.Rotation + now.Position * (body.HipHeight / 2)
		fittedHips[joint] = joint.Transform
	end
end
table.insert(connections, RunService.PreSimulation:Connect(fitHips))
character:SetAttribute("BladePosed", true)

local function stop()
	for _, c in connections do c:Disconnect() end
	finish(0)
	stepReload(nil)
	character:SetAttribute("Throwing", nil)
	stepThrow()
	stopSlash(0.1)
	stopExtra(0.1)
	stopLanding(0.1)
	character:SetAttribute("BladeGrip", nil)
	if coroutine.status(loader) == "suspended" then task.cancel(loader) end
	setStance(nil)
	character:SetAttribute("BladePosed", nil)
	character:SetAttribute("Lower", nil)
	for name in weights do blend(name, 0, 0.1) end
	character:SetAttribute("FaceYaw", nil)
end
table.insert(connections, humanoid.Died:Once(stop))
script.Destroying:Once(stop)
]==]
assert(loadstring(source), "will not compile; nothing changed")
-- Installs player.client.luau (generated copy below) and the new input actions.
local scripts = game.StarterPlayer.StarterCharacterScripts
local old = scripts:FindFirstChild("MovementAnimations")
if old then assert(old:GetAttribute("MovementStudy"), "a MovementAnimations script that is not mine exists; nothing changed") old:Destroy() end
local s = Instance.new("LocalScript")
s.Name = "MovementAnimations" s:SetAttribute("MovementStudy", true)
s.Source = source
s.Parent = scripts
local context = game.ReplicatedStorage.Inputs.PlayContext
for name, keys in { Dive = { "V" }, Crouch = { "C", "ButtonR3" } } do
	if context:FindFirstChild(name) then continue end
	local action = Instance.new("InputAction") action.Name, action.Type = name, Enum.InputActionType.Bool
	for _, k in keys do local b = Instance.new("InputBinding") b.Name, b.KeyCode, b.Parent = k, Enum.KeyCode[k], action end
	action.Parent = context
end
local ok, err = loadstring(s.Source)
return "MovementAnimations installed, compiles: " .. tostring(ok ~= nil) .. " " .. tostring(err or "")
