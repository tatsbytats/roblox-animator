-- StarterPlayer.StarterCharacterScripts.MovementAnimations
-- Plays the clips in ReplicatedStorage.MovementClips on the local character and drives slide, dive, crouch and prone.
-- Layers, low to high: weapon pose (whole body) < legs < sprint < reload (arms and chest), slide, dive.
--
-- Talks to SaltlineClient through attributes on the character:
--   FaceYaw (written here)  direction the body faces while sprinting, sliding or diving; nil = face the camera
--   Busy    (written here)  true during slide and dive: no aiming or jumping, and no shooting unless Sliding
--   Sliding (written here)  true during a slide that leaves the hands free: a gun can be fired from the hip and reloaded
--   StanceSpeed (written here)  walking speed while crouched or prone, no sprinting; nil = standing
--   Stance  (written here)  "Crouch" or "Prone"; nil = standing
--   Lower   (written here)  studs the eyes are below standing height, for the camera and where shots start
--   Shot    (read here, on the gun) os.clock() of its last shot, set by SaltlineClient; throws whoever holds a handgun or shotgun back
--   Swing   (read here)     os.clock() of the last sword swing, set by SaltlineClient; plays the next slash
--   BladePosed (written here)  true: these clips aim the sword's blade, SaltlineKit leaves it alone
--   BladeGrip (written here)  CFrame of the karambit in the hand: upside down, and turned around the finger by its clips
--   HandsFull (read here, set by SaltlineAidShow)  the weapon is out of the hands while a bandage or the medkit is used
--   Throwing (read here)    "Aim" while a charge is held back, "Throw" while it is thrown; an action cancels "Aim"
--
-- Every clip has its uploaded "rbxassetid://..." in an "AssetId" attribute. A clip without one gets a temporary id, which only
-- works in Studio: upload new clips before publishing, and give the game permission to use them.
local AnimationClipProvider = game:GetService("AnimationClipProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local AIM_HOLD = 0.6 -- seconds the gun stays up after a shot
local HEAVY = 4.5 -- a gun whose muzzle is further than this from the grip is carried across the chest while running
local AIM_RANGE = 50 -- degrees GunAimUp and GunAimDown were made for
local LEAVE = { Slide = 0.92, DiveRoll = 1.08 } -- seconds after which moving on ends the clip early
local STANCES = { Crouch = { speed = 8, lower = 0.95 }, Prone = { speed = 4, lower = 3.1 } }
local PRONE_HOLD = 0.3 -- seconds the crouch key is held to lie down
local PRONE_RANGE = 30 -- degrees ProneUp was made for
local DRIVEN = { Slide = true, DiveRoll = true } -- Saltline.Slide and Saltline.Roll move the player in these

-- Each melee weapon has its own set of clips. Every weapon not named in ANIMS uses the sword's.
type Set = { Name: string, Idle: string, Walk: string, Run: string, Crouch: string, Rise: string, Fall: string, Land: string, Slide: string, DiveRoll: string, Prone: string, Crawl: string, Tread: string, Swim: string,
	Slashes: { string }, Moving: number, Draw: string?, Flourish: string? }
local ANIMS = { Karambit = "Karambit", CombatKnife = "Knife", ButterflyKnife = "Butterfly", Kukri = "Kukri", Katana = "Katana", FireAxe = "Axe", Sledgehammer = "Blunt",
	PoliceBaton = "Baton", Tomahawk = "Tomahawk", Crowbar = "Crowbar", FoldingShovel = "Shovel", BaseballBat = "Bat", Machete = "Machete" }
require(game:GetService("ReplicatedStorage"):WaitForChild("Saltline"):WaitForChild("NewGuns")).fill(ANIMS, true) -- the new ones move like their Like
local SETS: { [string]: Set } = {}
-- slashes play in this order; while moving only the first "moving" of them, which have an "Up" clip for arms and chest
local function addSet(name: string, slashes: { string }, moving: number, draw: string?, flourish: string?)
	local new: any = { Name = name, Slashes = {}, Moving = moving, Draw = draw and name .. draw, Flourish = flourish and name .. flourish, DiveRoll = name .. "Dive" }
	for _, part in { "Idle", "Walk", "Run", "Crouch", "Rise", "Fall", "Land", "Slide", "Prone", "Crawl", "Tread", "Swim" } do new[part] = name .. part end
	for i, slash in slashes do new.Slashes[i] = name .. slash end
	for _, move in { "Slide", "DiveRoll" } do LEAVE[new[move]], DRIVEN[new[move]] = LEAVE[move], DRIVEN[move] end
	SETS[name] = new
end
addSet("Sword", { "Slash1", "Slash2", "Slash3" }, 3)
SETS.Sword.Prone, SETS.Sword.Crawl, SETS.Sword.Tread, SETS.Sword.Swim = "BreakwaterProne", "BreakwaterCrawl", "BreakwaterTread", "BreakwaterSwim"
addSet("Karambit", { "Slash1", "Slash2", "Slash3", "Stab" }, 4, "Draw", "Spin")
addSet("Katana", { "Slash1", "Slash2", "Slash3", "Stab" }, 4, "Draw")
addSet("Knife", { "Slash1", "Slash2", "Slash3", "Stab" }, 4, "Draw")
addSet("Butterfly", { "Slash1", "Slash2", "Slash3", "Stab" }, 4, "Draw", "Spin")
addSet("Kukri", { "Slash1", "Slash2", "Slash3", "Stab" }, 4, "Draw")
addSet("Axe", { "Chop1", "Chop2", "Chop3", "Spin" }, 3, "Draw")
addSet("Blunt", { "Swing1", "Swing2", "Swing3", "Heavy" }, 4, "Draw") -- the sledgehammer
addSet("Baton", { "Strike1", "Strike2", "Strike3", "Jab" }, 4, "Draw")
addSet("Tomahawk", { "Chop1", "Chop2", "Chop3", "Hook" }, 4, "Draw")
addSet("Crowbar", { "Swing1", "Swing2", "Swing3", "Hook" }, 4, "Draw")
addSet("Shovel", { "Swing1", "Swing2", "Chop", "Thrust" }, 4, "Draw")
addSet("Bat", { "Swing1", "Swing2", "Swing3", "Heavy" }, 4, "Draw", "Spin")
addSet("Machete", { "Slash1", "Slash2", "Slash3", "Sweep" }, 4, "Draw")
local DRAWS: { [string]: string } = { Breakwater = "BreakwaterDraw" } -- a draw of its own for a weapon that otherwise uses the sword's set
local COMBO = 0.5 -- a swing this soon after the weapon is ready again plays the next slash
local HIT = 0.16 -- seconds from the click to the cut at most: damage is dealt at once, so slower wind-ups are sped up. With a Windup in Config the cut comes exactly then
local FLOURISH = 8 -- seconds of standing still before the karambit is spun or the butterfly knife flipped
local SLASH_FACE = 0.4 -- seconds a swing keeps the body facing the camera

local character = script.Parent
local humanoid = character:WaitForChild("Humanoid") :: Humanoid
local root = character:WaitForChild("HumanoidRootPart") :: BasePart
local hips = character:WaitForChild("LowerTorso") :: BasePart
local animator = humanoid:WaitForChild("Animator") :: Animator
local clips = ReplicatedStorage:WaitForChild("MovementClips")
local inputs = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayContext")
local Config = require(ReplicatedStorage:WaitForChild("Saltline"):WaitForChild("Config"))
local Slide = require(ReplicatedStorage.Saltline:WaitForChild("Slide"))
local Roll = require(ReplicatedStorage.Saltline:WaitForChild("Roll"))
local GunParts = require(ReplicatedStorage.Saltline:WaitForChild("GunParts"))
local GunAim = require(ReplicatedStorage.Saltline:WaitForChild("GunAim"))
local GunWall = require(ReplicatedStorage.Saltline:WaitForChild("GunWall"))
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
	"GunCrouch", "CrouchIdle", "CrouchForward", "CrouchBack", "CrouchLeft", "CrouchRight", "Prone", "ProneUp", "ProneCrawl", "ProneReload", "ThrowAim", "Throw",
	"BreakwaterGuard",
	"Bandage", "BandageProne", "Medkit", "MedkitProne", -- first aid, see stepAid
	"HandsTread", "HandsSwim", "PistolTread", "PistolSwim", "TreadLegs" } -- in the water; TreadLegs: only the legs, while the hands aim or guard
for _, name in { "Cut1", "Cut2", "Cut3", "Cut4", "CutHeavy", "CutBreak" } do -- the Breakwater against bullets, see stepParry
	table.insert(NAMES, "Breakwater" .. name)
	table.insert(NAMES, "Breakwater" .. name .. "Up")
end
-- The handguns have a set of their own, the same one for all of them. Each stands in for the gun clip of the same meaning
local PISTOL = { GunIdle = "PistolIdle", GunWalk = "PistolWalk", GunCrouch = "PistolCrouch", GunAim = "PistolAim", GunAimUp = "PistolAimUp", GunAimDown = "PistolAimDown",
	Prone = "PistolProne", ProneUp = "PistolProneUp", ProneCrawl = "PistolCrawl", Reload = "PistolReload", ProneReload = "PistolProneReload" }
local SHOTS = { "PistolFire", "PistolFireUp", "PistolFireDown", "PistolProneFire", "PistolProneFireUp" }
for _, name in PISTOL do table.insert(NAMES, name) end
for _, name in SHOTS do table.insert(NAMES, name) end
table.insert(NAMES, "PistolDraw")
table.insert(NAMES, "PistolRun")
local REVOLVER = { Reload = "PythonReload", ProneReload = "PythonProneReload" } -- the Colt Python has no magazine
for _, name in REVOLVER do table.insert(NAMES, name) end
-- The two shotguns share a hold too, with the left hand out on the fore-end; firing, reloading and drawing each does its own way
local SHOTGUN = { GunIdle = "ShotgunIdle", GunWalk = "ShotgunWalk", GunCrouch = "ShotgunCrouch", GunAim = "ShotgunAim", GunAimUp = "ShotgunAimUp", GunAimDown = "ShotgunAimDown",
	Prone = "ShotgunProne", ProneUp = "ShotgunProneUp", ProneCrawl = "ShotgunCrawl" }
for _, name in SHOTGUN do table.insert(NAMES, name) end
table.insert(NAMES, "ShotgunRun")
-- And the three snipers: side-on with the long stock in the shoulder. They share the draw too
local SNIPER = { GunIdle = "SniperIdle", GunWalk = "SniperWalk", GunCrouch = "SniperCrouch", GunAim = "SniperAim", GunAimUp = "SniperAimUp", GunAimDown = "SniperAimDown",
	Prone = "SniperProne", ProneUp = "SniperProneUp", ProneCrawl = "SniperCrawl" }
for _, name in SNIPER do table.insert(NAMES, name) end
table.insert(NAMES, "SniperRun")
table.insert(NAMES, "SniperDraw")
-- And the four rifles: at the low ready, the stock already in the shoulder
local RIFLE = { GunIdle = "RifleIdle", GunWalk = "RifleWalk", GunCrouch = "RifleCrouch", GunAim = "RifleAim", GunAimUp = "RifleAimUp", GunAimDown = "RifleAimDown",
	Prone = "RifleProne", ProneUp = "RifleProneUp", ProneCrawl = "RifleCrawl" }
for _, name in RIFLE do table.insert(NAMES, name) end
table.insert(NAMES, "RifleRun")
table.insert(NAMES, "RifleDraw")
-- And the four submachine guns: close to the chest, the muzzle higher
local SMG = { GunIdle = "SmgIdle", GunWalk = "SmgWalk", GunCrouch = "SmgCrouch", GunAim = "SmgAim", GunAimUp = "SmgAimUp", GunAimDown = "SmgAimDown",
	Prone = "SmgProne", ProneUp = "SmgProneUp", ProneCrawl = "SmgCrawl" }
for _, name in SMG do table.insert(NAMES, name) end
table.insert(NAMES, "SmgRun")
table.insert(NAMES, "SmgDraw")
-- And the machine gun: low and heavy
local LMG = { GunIdle = "LmgIdle", GunWalk = "LmgWalk", GunCrouch = "LmgCrouch", GunAim = "LmgAim", GunAimUp = "LmgAimUp", GunAimDown = "LmgAimDown",
	Prone = "LmgProne", ProneUp = "LmgProneUp", ProneCrawl = "LmgCrawl" }
for _, name in LMG do table.insert(NAMES, name) end
table.insert(NAMES, "LmgRun")
table.insert(NAMES, "LmgDraw")
-- With a wall in the way a long gun comes down across the body (GunWall)
for family, map in { Shotgun = SHOTGUN, Sniper = SNIPER, Rifle = RIFLE, Smg = SMG, Lmg = LMG } do
	for _, name in { "Low", "LowWalk", "LowCrouch", "ProneLow", "CrawlLow", "CrawlAhead" } do
		map["Gun" .. name] = family .. name
		table.insert(NAMES, family .. name)
	end
end
for _, kind in { "Pump", "Break", "AWM", "SVD", "Barrett", "M4", "AK", "SCAR", "AUG", "MP5", "P90", "Vector", "Uzi", "M249" } do
	for _, name in { "Fire", "FireUp", "FireDown", "ProneFire", "ProneFireUp" } do
		table.insert(SHOTS, kind .. name)
		table.insert(NAMES, kind .. name)
	end
	for _, name in { "Reload", "ProneReload", "ProneLowReload" } do table.insert(NAMES, kind .. name) end
	if kind == "Pump" or kind == "Break" then table.insert(NAMES, kind .. "Draw") end
end
-- The clips of a gun that has its own. Shots: what the names of its shots start with
type Kit = { Hold: { [string]: string }, Reload: { [string]: string }, Run: string, Draw: string, Shots: string }
local KITS: { [string]: Kit } = {
	Pistol = { Hold = PISTOL, Reload = PISTOL, Run = "PistolRun", Draw = "PistolDraw", Shots = "Pistol" },
	ColtPython = { Hold = PISTOL, Reload = REVOLVER, Run = "PistolRun", Draw = "PistolDraw", Shots = "Pistol" },
	Remington870 = { Hold = SHOTGUN, Reload = { Reload = "PumpReload", ProneReload = "PumpProneReload" }, Run = "ShotgunRun", Draw = "PumpDraw", Shots = "Pump" },
	DoubleBarrel = { Hold = SHOTGUN, Reload = { Reload = "BreakReload", ProneReload = "BreakProneReload" }, Run = "ShotgunRun", Draw = "BreakDraw", Shots = "Break" },
	AWM = { Hold = SNIPER, Reload = { Reload = "AWMReload", ProneReload = "AWMProneReload" }, Run = "SniperRun", Draw = "SniperDraw", Shots = "AWM" },
	SVD = { Hold = SNIPER, Reload = { Reload = "SVDReload", ProneReload = "SVDProneReload" }, Run = "SniperRun", Draw = "SniperDraw", Shots = "SVD" },
	BarrettM82 = { Hold = SNIPER, Reload = { Reload = "BarrettReload", ProneReload = "BarrettProneReload" }, Run = "SniperRun", Draw = "SniperDraw", Shots = "Barrett" },
	M4A1 = { Hold = RIFLE, Reload = { Reload = "M4Reload", ProneReload = "M4ProneReload" }, Run = "RifleRun", Draw = "RifleDraw", Shots = "M4" },
	AK47 = { Hold = RIFLE, Reload = { Reload = "AKReload", ProneReload = "AKProneReload" }, Run = "RifleRun", Draw = "RifleDraw", Shots = "AK" },
	SCARL = { Hold = RIFLE, Reload = { Reload = "SCARReload", ProneReload = "SCARProneReload" }, Run = "RifleRun", Draw = "RifleDraw", Shots = "SCAR" },
	AUG = { Hold = RIFLE, Reload = { Reload = "AUGReload", ProneReload = "AUGProneReload" }, Run = "RifleRun", Draw = "RifleDraw", Shots = "AUG" },
	MP5 = { Hold = SMG, Reload = { Reload = "MP5Reload", ProneReload = "MP5ProneReload" }, Run = "SmgRun", Draw = "SmgDraw", Shots = "MP5" },
	P90 = { Hold = SMG, Reload = { Reload = "P90Reload", ProneReload = "P90ProneReload" }, Run = "SmgRun", Draw = "SmgDraw", Shots = "P90" },
	Vector = { Hold = SMG, Reload = { Reload = "VectorReload", ProneReload = "VectorProneReload" }, Run = "SmgRun", Draw = "SmgDraw", Shots = "Vector" },
	Uzi = { Hold = SMG, Reload = { Reload = "UziReload", ProneReload = "UziProneReload" }, Run = "SmgRun", Draw = "SmgDraw", Shots = "Uzi" },
	M249 = { Hold = LMG, Reload = { Reload = "M249Reload", ProneReload = "M249ProneReload" }, Run = "LmgRun", Draw = "LmgDraw", Shots = "M249" },
}
require(game:GetService("ReplicatedStorage"):WaitForChild("Saltline"):WaitForChild("NewGuns")).kits(KITS)
for _, kit in KITS do -- lying at a wall with the gun across
	if kit.Hold ~= PISTOL then kit.Reload.ProneLowReload = kit.Reload.ProneReload:gsub("ProneReload$", "ProneLowReload") end
end
-- A long gun stays in both hands through the dive; the handguns dive as empty hands do
local GUN_DIVES = { [SHOTGUN] = "ShotgunDive", [SNIPER] = "SniperDive", [RIFLE] = "RifleDive", [SMG] = "SmgDive", [LMG] = "LmgDive" }
for _, name in GUN_DIVES do
	table.insert(NAMES, name)
	LEAVE[name], DRIVEN[name] = LEAVE.DiveRoll, true
end
-- And every gun, the handguns too, has a slide of its own
local GUN_SLIDES = { [PISTOL] = "PistolSlide", [SHOTGUN] = "ShotgunSlide", [SNIPER] = "SniperSlide", [RIFLE] = "RifleSlide", [SMG] = "SmgSlide", [LMG] = "LmgSlide" }
local HANDS_FREE = { Slide = true } -- the slides: in them a gun can be fired and reloaded, a blade swung and a charge thrown
for _, name in GUN_SLIDES do
	table.insert(NAMES, name)
	LEAVE[name], DRIVEN[name], HANDS_FREE[name] = LEAVE.Slide, true, true
end
for _, set in SETS do HANDS_FREE[(set :: any).Slide] = true end
local cuts: { [string]: number } = {} -- when a slash cuts
local spins: { [string]: { { Time: number, Turn: CFrame, A: CFrame, B: CFrame } } } = {} -- how a clip turns the weapon in the hand
local tracks: { [string]: AnimationTrack } = {}
local seconds: { [string]: AnimationTrack } = {} -- the shots once more: the next shot fades in while the last one still settles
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
			if d.Name == "Handle" and d:IsA("Pose") then
				local a, b = d:FindFirstChild("HandleA") :: Pose?, d:FindFirstChild("HandleB") :: Pose? -- the butterfly knife's own handles
				table.insert(turns, { Time = key.Time, Turn = d.CFrame, A = a and a.CFrame or CFrame.identity, B = b and b.CFrame or CFrame.identity })
			end
		end
	end
	if #turns > 0 then
		table.sort(turns, function(a, b) return a.Time < b.Time end)
		spins[name] = turns
	end
	local animation = Instance.new("Animation")
	animation.Name, animation.AnimationId = name, id
	tracks[name] = animator:LoadAnimation(animation)
	if table.find(SHOTS, name) then seconds[name] = animator:LoadAnimation(animation) end
	return true
end
local function clipsOf(set: Set): { string }
	local names = { set.Idle, set.Walk, set.Run, set.Crouch, set.Rise, set.Fall, set.Land, set.Slide, set.DiveRoll, set.Prone, set.Crawl, set.Tread, set.Swim }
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
	for _, clip in DRAWS do load(clip) end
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
local afloat = false -- swimming, or keeping still in the water
-- Moving any part of a weapon (the shaft in the fist, a slide, a magazine) makes the engine think he left the water: he "gets up", falls and
-- swims again, a tenth of a second each time. In deep water getting up is switched off, elsewhere he counts as swimming for a moment longer
local water = { look = 0, deep = false, swam = -1 }
local function stayAfloat(state: Enum.HumanoidStateType, now: number): Enum.HumanoidStateType
	local swims, deep = state == Enum.HumanoidStateType.Swimming, water.deep
	if not swims then
		deep = false
	elseif now >= water.look then
		water.look = now + 0.1
		local cell = root.Position // 4 * 4
		local kind, full = workspace.Terrain:ReadVoxels(Region3.new(cell, cell + Vector3.one * 4), 4)
		deep = kind[1][1][1] == Enum.Material.Water and full[1][1][1] > 0.4
	end
	if deep ~= water.deep then
		water.deep = deep
		humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, not deep)
	end
	if swims then
		water.swam = now
	elseif state == Enum.HumanoidStateType.Jumping then
		water.swam = -1
	elseif now - water.swam < 0.2 and humanoid.FloorMaterial == Enum.Material.Air and humanoid.Health > 0 then
		return Enum.HumanoidStateType.Swimming
	end
	return state
end
local function setStance(new: string?)
	if new == stance then return end
	stance, stanceChanged = new, true
	character:SetAttribute("StanceSpeed", new and STANCES[new].speed)
	character:SetAttribute("Stance", new)
end

---------------------------------------------------------------- slide, dive
local action: string? = nil
local actionDir = Vector3.zero
local push: LinearVelocity? = nil
local slide: any = nil -- the slide going on (Saltline.Slide): decides its speed and way
local roll: any = nil -- the same for a dive (Saltline.Roll)
local connections = {}

local function yawOf(dir: Vector3): number return math.atan2(-dir.X, -dir.Z) end
-- A move runs to its end: until then no other move, stance or jump may cut in
local function locked(): boolean
	return action ~= nil and (DRIVEN[action] == true or tracks[action].TimePosition < LEAVE[action])
end
-- Once a gun is fired or reloaded in a slide, a blade swung or a charge thrown, "SlideLegs" (the same slide, hips and legs only) takes over from the whole-body
-- clip, which runs on unseen to time the move. The arms and chest then do what they do standing up.
local slideSplit = false
local function splitSlide(on: boolean, fade: number)
	if on == slideSplit then return end
	slideSplit = on
	local whole = tracks[action :: string]
	whole:AdjustWeight(if on then 0.001 else 1, fade)
	if on then
		tracks.SlideLegs:Play(fade)
		tracks.SlideLegs.TimePosition = whole.TimePosition
		tracks.SlideLegs:AdjustSpeed(whole.Speed)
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
	slide = nil
	Slide.stop()
	if roll then Roll.stop() end
	roll = nil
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
-- The raised Breakwater's cuts at bullets: the whole body when standing, only arms and chest ("Up") over moving legs
local parry: string? = nil
local function stopParry(fade: number)
	if parry then tracks[parry]:Stop(fade) end
	parry = nil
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
	local hands = HANDS_FREE[name] == true -- a slide: a swing or a throw goes on in it
	if not hands and character:GetAttribute("Throwing") == "Aim" then character:SetAttribute("Throwing", nil) end -- keeps the charge
	finish(0.05)
	if not hands then stopSlash(0.06) end
	stopParry(0.06)
	stopExtra(0.06)
	setStance(nil)
	action, actionDir = name, dir
	tracks[name]:Play(0.06)
	if DRIVEN[name] then
		character:SetAttribute("Busy", true)
		if HANDS_FREE[name] then character:SetAttribute("Sliding", true) end
		if name:find("Slide") then slide = Slide.new(root, dir) else roll = Roll.new(root, dir) end
		local speed = (slide or roll).speed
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
		mover.PlaneVelocity, mover.MaxForce, mover.Parent = Vector2.new(dir.X, dir.Z) * speed, root.AssemblyMass * (if slide then 600 else 3000), root
		push = mover
	end
end

local function heading(): Vector3
	local dir = humanoid.MoveDirection
	if dir.Magnitude < 0.1 then dir = root.CFrame.LookVector end
	return (dir * Vector3.new(1, 0, 1)).Unit
end
local function airborne(): boolean
	local state = humanoid:GetState()
	return state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Freefall
end
local function canMove(): boolean
	return humanoid.Health > 0 and GROUND[humanoid:GetState()] == true and not locked() and not root.Anchored -- anchored: held at the start of a Rivals round
end
local function tryMove(name: string)
	if not canMove() then return end
	local set: any = held()
	local tool = character:FindFirstChildOfClass("Tool")
	local spec = tool and Config.Weapons[tool.Name]
	local kit = tool and (KITS[tool.Name] or (if spec and spec.Slot == "Secondary" then KITS.Pistol else nil))
	local own = kit and (if name == "Slide" then GUN_SLIDES else GUN_DIVES)[kit.Hold]
	start(if set then set[name] else own or name, heading())
end
local rollKey: number? = nil -- when it was pressed in the air: the roll starts on landing
table.insert(connections, inputs:WaitForChild("Dive").Pressed:Connect(function()
	if not action and airborne() then rollKey = os.clock() else tryMove("DiveRoll") end
end))

-- One key: slide while sprinting, otherwise tap to crouch or stand up, hold to lie down. On a touch screen a second tap lies down
local crouchHeld: number? = nil -- when the key went down, while it may still turn into prone
local slideKey: number? = nil -- when it was pressed in the air: the slide starts on landing
local slidDown = false -- still held at the end of a slide: crouched for as long as that
table.insert(connections, inputs:WaitForChild("Crouch").Pressed:Connect(function()
	crouchHeld = nil
	if not canMove() then
		if not action and airborne() then slideKey = os.clock() end
		return
	end
	if inputs.Sprint:GetState() and humanoid.MoveDirection.Magnitude > 0.1 then
		tryMove("Slide")
	elseif stance == "Crouch" and UserInputService.PreferredInput == Enum.PreferredInput.Touch then
		setStance("Prone")
	elseif stance then
		setStance(nil)
	else
		setStance("Crouch")
		crouchHeld = os.clock()
	end
end))
local function stepCrouchKey()
	if rollKey and not airborne() then
		if os.clock() - rollKey < Config.Slide.Press then tryMove("DiveRoll") end
		rollKey = nil
	end
	if slideKey and not airborne() then
		if os.clock() - slideKey < Config.Slide.Press and inputs.Sprint:GetState() and humanoid.MoveDirection.Magnitude > 0.1 then tryMove("Slide") end
		slideKey = nil
	end
	if slidDown and not inputs.Crouch:GetState() then
		slidDown = false
		if stance == "Crouch" and inputs.Sprint:GetState() then setStance(nil) end
	end
	if not crouchHeld then return end
	if stance ~= "Crouch" or not inputs.Crouch:GetState() then
		crouchHeld = nil
	elseif os.clock() - crouchHeld >= PRONE_HOLD then
		crouchHeld = nil
		setStance("Prone")
	end
end
table.insert(connections, inputs.Sprint.Pressed:Connect(function() setStance(nil) end))

local function stepSlide(name: string, t: number, moving: boolean, dt: number)
	local ground = GROUND[humanoid:GetState()] == true
	local speed, rate = Slide.step(slide, t, humanoid.MoveDirection, inputs.Sprint:GetState(), ground, dt)
	if not speed then
		finish(0.25)
	elseif slide.up and inputs.Crouch:GetState() then
		finish(0.2)
		setStance("Crouch")
		slidDown = true
	elseif slide.up and moving and t > LEAVE[name] then
		finish(0.15)
	elseif push then
		actionDir = slide.dir
		push.PlaneVelocity = Vector2.new(actionDir.X, actionDir.Z) * speed
		for _, track in { tracks[name], if slideSplit then tracks.SlideLegs else nil } do
			if math.abs(track.Speed - rate) > 0.08 or (track.Speed == 0) ~= (rate == 0) then track:AdjustSpeed(rate) end
		end
	end
end
local function stepAction(moving: boolean, dt: number)
	local name = action
	if not name then return end
	local track = tracks[name]
	if track.Length == 0 then return end
	local t = track.TimePosition
	if not track.IsPlaying then
		finish(0)
	elseif slide then
		stepSlide(name, t, moving, dt)
	elseif moving and t > LEAVE[name] then
		finish(0.15)
	elseif push then
		local speed, rate = Roll.step(roll, t, humanoid.MoveDirection, inputs.Sprint:GetState(), dt)
		actionDir = roll.dir
		push.PlaneVelocity = Vector2.new(actionDir.X, actionDir.Z) * speed
		if math.abs(track.Speed - rate) > 0.08 then track:AdjustSpeed(rate) end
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
local slashWind: number? = nil -- the Windup of the weapon that swings
local function playSlash(name: string, fade: number)
	slash = name
	local cut = cuts[name] or 0
	tracks[name]:Play(fade, 1, if slashWind and cut > 0 then cut / slashWind else math.max(1, cut / HIT))
end
local function swing()
	local tool = character:FindFirstChildOfClass("Tool")
	local set = setOf(tool)
	local sliding = action ~= nil and HANDS_FREE[action] == true
	if not character:GetAttribute("Swing") or not tool or not set or (action and DRIVEN[action] and not sliding) then return end
	local now = os.clock()
	local count = if still then #set.Slashes else set.Moving
	slashStep = if set == slashSet and now - slashAt < Config.Weapons[tool.Name].Interval + COMBO then slashStep % count + 1 else 1
	slashAt, slashSet, slashWind = now, set, Config.Weapons[tool.Name].Windup
	if not sliding then finish(0.06) end
	stopSlash(0.05)
	stopParry(0.05)
	stopExtra(0.05)
	stopLanding(0.05)
	playSlash(set.Slashes[slashStep] .. (if still then "" else "Up"), 0.04)
end
table.insert(connections, character:GetAttributeChangedSignal("Swing"):Connect(swing))

local function stepSlash(set: Set?, guarding: boolean)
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
		elseif track.Speed ~= 1 and track.TimePosition >= cuts[slash] then
			track:AdjustSpeed(1) -- fast or slow wind-up, follow-through at its own pace
		end
	end
end

local drawnTool: Tool? = nil
local redraw = false -- the hands were busy with a bandage: the weapon in them is drawn once more
local calmSince = 0
local function stepExtra(set: Set?, tool: Tool?, calm: boolean)
	local now = os.clock()
	if tool ~= drawnTool or redraw then
		local again = redraw
		drawnTool, calmSince, redraw = tool, now, false
		stopExtra(0.05)
		local draw = tool and DRAWS[tool.Name] or set and set.Draw
		if calm and draw and tracks[draw] then
			extra = draw
			tracks[draw]:Play(if again then 0.1 else 0)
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
-- The butterfly knife points forward. In its draw and its trick the blade turns around the hinge of handle A, which stays in the
-- fingers, and handle B around its own. The parts hang on welds in the hinges, so turning a weld swings the handle.
local FLAT = CFrame.Angles(-math.pi / 2, 0, 0) -- the knife is modelled standing up
local flip: { Tool: Tool, A: Weld, B: Weld, A0: CFrame, B0: CFrame, Turn: CFrame, TurnA: CFrame, TurnB: CFrame }? = nil
local function openFlip()
	if flip then flip.A.C0, flip.B.C0 = flip.A0, flip.B0 end
	flip = nil
end
local function stepFlip(dt: number)
	local tool = character:FindFirstChildOfClass("Tool")
	if flip and flip.Tool ~= tool then openFlip() end
	if tool and not flip then
		local a, b
		for _, d in tool:GetDescendants() do
			if d:IsA("Weld") and d.Name == "HandleA" then a = d elseif d:IsA("Weld") and d.Name == "HandleB" then b = d end
		end
		if a and b then flip = { Tool = tool, A = a, B = b, A0 = a.C0, B0 = b.C0, Turn = CFrame.identity, TurnA = CFrame.identity, TurnB = CFrame.identity } end
	end
	if not flip then return end
	local turns = extra and spins[extra]
	if turns then
		local at, i = tracks[extra :: string].TimePosition, 2
		while i < #turns and turns[i].Time < at do i += 1 end
		local p, q = turns[i - 1], turns[i]
		local k = math.clamp((at - p.Time) / (q.Time - p.Time), 0, 1)
		flip.Turn, flip.TurnA, flip.TurnB = p.Turn:Lerp(q.Turn, k), p.A:Lerp(q.A, k), p.B:Lerp(q.B, k)
	else -- cut short: it snaps open
		local k = 1 - math.exp(-30 * dt)
		flip.Turn, flip.TurnA, flip.TurnB = flip.Turn:Lerp(CFrame.identity, k), flip.TurnA:Lerp(CFrame.identity, k), flip.TurnB:Lerp(CFrame.identity, k)
	end
	flip.A.C0, flip.B.C0 = flip.A0 * flip.TurnA, flip.B0 * flip.TurnB
	grip = FORWARD * FLAT * flip.Turn * FLAT:Inverse()
	character:SetAttribute("BladeGrip", grip)
end
-- Every shot the raised Breakwater stops gets a cut of its own. The server says what was stopped, DeflectFX picks the cut and draws the
-- fan and the sparks. The news comes as the bullet lands, so the cut starts a little way in and is there at once.
local DeflectFX = require(ReplicatedStorage:WaitForChild("Saltline"):WaitForChild("DeflectFX")) :: any
local BULLET_LEAD = 0.03
local take = DeflectFX.guard(character, function(name: string, fade: number, from: number)
	if not still then name ..= "Up" end
	if parry ~= name then stopParry(0.05) end
	parry = name
	tracks[name]:Play(fade)
	tracks[name].TimePosition = from
end)
table.insert(connections, ReplicatedStorage.Saltline:WaitForChild("Remotes"):WaitForChild("Effect").OnClientEvent:Connect(function(kind, who, from, broke, cost)
	if kind == "Block" and who == Players.LocalPlayer and humanoid.Health > 0 then take(DeflectFX.aim(root, from), nil, DeflectFX.kind(broke, cost), BULLET_LEAD) end
end))
local function stepParry(set: Set?, guarding: boolean)
	if not parry then return end
	local track = tracks[parry]
	if set ~= SETS.Sword or stance == "Prone" or not guarding and not parry:find("Break") then -- a broken guard plays to its end
		stopParry(0.12)
	elseif not track.IsPlaying then
		parry = nil
	elseif not still and not parry:find("Up") then -- walked off: free the legs, carry on with the arms
		local at, up = track.TimePosition, parry .. "Up"
		stopParry(0.12)
		parry = up
		tracks[up]:Play(0.08)
		tracks[up].TimePosition = at
	end
end
local function stepGrip(set: Set?, dt: number)
	if set == SETS.Butterfly then
		stepFlip(dt)
		return
	end
	openFlip()
	-- in a slide or a dive the fire axe and the sledgehammer run through the fist: the hand holds the middle of the shaft
	local name = slash or extra or (if set == SETS.Axe or set == SETS.Blunt then action else nil)
	local lain = not name and (stance == "Prone" or afloat and not parry) and set and spins[set.Prone]
	if lain then -- lying down and in the water a long shaft is held further along: it runs through the fist on the way down
		local there = lain[1].Turn * FORWARD
		grip = (grip or FORWARD):Lerp(there, 1 - math.exp(-12 * dt))
		if (grip :: CFrame):FuzzyEq(there, 0.004) then grip = there end -- there: it stops being moved
		character:SetAttribute("BladeGrip", grip)
		return
	end
	local turns = name and spins[name]
	local claw = set == SETS.Karambit or set == SETS.Knife -- the combat knife is held the same way, but never turns
	if not claw and not turns then
		if grip and grip.Position.Magnitude > 0.03 then -- left the slide early: the shaft runs back through the hand instead of jumping
			grip = grip:Lerp(FORWARD, 1 - math.exp(-20 * dt))
			character:SetAttribute("BladeGrip", grip)
			return
		end
		if grip then
			grip = nil
			character:SetAttribute("BladeGrip", nil)
		end
		return
	end
	if turns then
		local at = tracks[name].TimePosition
		local i = 2
		while i < #turns and turns[i].Time < at do i += 1 end
		local a, b = turns[i - 1], turns[i]
		local turn = a.Turn:Lerp(b.Turn, math.clamp((at - a.Time) / (b.Time - a.Time), 0, 1))
		grip = if claw then CFrame.new(0, RING, 0) * turn * CFrame.new(0, -RING, 0) * CLAW else turn * FORWARD -- or around the palm
	else
		grip = if grip and not grip:FuzzyEq(CLAW, 0.004) then grip:Lerp(CLAW, 1 - math.exp(-25 * dt)) else CLAW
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
for _, name in { "Reload", "ProneReload", "PistolReload", "PistolProneReload", "AWMReload", "AWMProneReload", "SVDReload", "SVDProneReload", "BarrettReload", "BarrettProneReload", "M4Reload", "M4ProneReload", "AKReload", "AKProneReload", "SCARReload", "SCARProneReload", "AUGReload", "AUGProneReload", "MP5Reload", "MP5ProneReload", "P90Reload", "P90ProneReload", "VectorReload", "VectorProneReload", "UziReload", "UziProneReload", "M249Reload", "M249ProneReload",
	"AWMProneLowReload", "SVDProneLowReload", "BarrettProneLowReload", "M4ProneLowReload", "AKProneLowReload", "SCARProneLowReload", "AUGProneLowReload", "MP5ProneLowReload", "P90ProneLowReload", "VectorProneLowReload", "UziProneLowReload", "M249ProneLowReload" } do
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
local function kitOf(tool: Tool?): Kit?
	local spec = tool and Config.Weapons[tool.Name]
	if not tool or not spec then return nil end
	return KITS[tool.Name] or (if spec.Slot == "Secondary" then KITS.Pistol else nil)
end
local function stepReload(gun: Tool?, gunSlide: boolean?)
	local kit = kitOf(gun)
	local wanted = if stance ~= "Prone" then "Reload" elseif GunWall.down and kit and kit.Reload.ProneLowReload then "ProneLowReload" else "ProneReload"
	if kit then wanted = kit.Reload[wanted] end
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

---------------------------------------------------------------- first aid
-- Arms and chest only, like a reload. The server sets "Healing" on the player for as long as it takes, and SaltlineAidShow draws what the hands
-- hold and puts the weapon away. may: nothing else needs the hands; if something does, this goes on afterwards where it would be by now.
local aid = { done = nil :: number?, from = 0, name = nil :: string?, drawn = false } -- drawn: it is over, and the gun has to come up again
local function stepAid(may: boolean): boolean
	local me = Players.LocalPlayer
	local done, with = me:GetAttribute("Healing"), me:GetAttribute("HealingWith") or ""
	local now = os.clock()
	if done ~= aid.done then
		aid.drawn = done == nil and aid.name ~= nil
		redraw = aid.drawn
		aid.done, aid.from = done, now
	end
	local spec = done and Config.Aid[with]
	local wanted = if spec and may then with .. (if stance == "Prone" then "Prone" else "") else nil
	if wanted ~= aid.name then
		if aid.name then tracks[aid.name]:Stop(if wanted then 0.25 else 0.15) end
		if wanted then tracks[wanted]:Play(if aid.name then 0.25 else 0.12) end
		aid.name = wanted
		if wanted and spec and tracks[wanted].Length > 0 then
			local track = tracks[wanted]
			track:AdjustSpeed(track.Length / spec.Time)
			track.TimePosition = math.min((now - aid.from) * track.Length / spec.Time, track.Length - 0.05)
		end
	elseif wanted and tracks[wanted].Length > 0 and tracks[wanted].TimePosition > tracks[wanted].Length - 0.05 and tracks[wanted].Speed ~= 0 then
		tracks[wanted]:AdjustSpeed(0) -- the last pose stays until the server says that it is over
	end
	return wanted ~= nil
end

---------------------------------------------------------------- handguns and shotguns: drawing and firing
local pistolTool: Tool? = nil -- the one in hand, or put away since the last frame
local drawing: AnimationTrack? = nil
local pistolShot: number? = nil
local throwBack: { AnimationTrack } = {} -- the shot being played: straight ahead, and up or down
local odd = false
local function stopShot(fade: number)
	for _, track in throwBack do track:Stop(fade) end
	table.clear(throwBack)
end
-- up: where the aim is, -1 to 1 (lying down 0 to 1). free: the hands are on the gun
local function stepPistol(tool: Tool?, up: number, free: boolean, busy: boolean)
	local kit = kitOf(tool)
	local gun = if kit then tool else nil
	local again = aid.drawn and gun ~= nil -- from the holster or the sling once more after a bandage
	aid.drawn = false
	if gun ~= pistolTool or again then
		pistolTool, pistolShot = gun, gun and gun:GetAttribute("Shot")
		stopShot(0.1)
		if drawing then drawing:Stop(0.1) end
		drawing = nil
		if kit and free and not busy and stance ~= "Prone" then -- the fist is on the holster or the sling in the first frame
			drawing = tracks[kit.Draw]
			tracks[kit.Draw]:Play(if again then 0.1 else 0)
		end
	end
	if drawing and drawing.IsPlaying and (busy or not free or stance == "Prone") then drawing:Stop(0.1) end
	if drawing and drawing.IsPlaying and GunWall.down and drawing.TimePosition > drawing.Length * 0.45 then drawing:Stop(0.2) end -- a draw ends with the gun held out
	if not gun or not kit then return end
	local shot = gun:GetAttribute("Shot")
	if not free then
		stopShot(0.08)
		pistolShot = shot
	elseif shot ~= pistolShot then
		pistolShot = shot
		stopShot(0.05)
		odd = not odd
		local from, power = if odd then tracks else seconds, GunParts.KICK[gun.Name] or 0.8
		local level, tilted = kit.Shots .. "Fire", kit.Shots .. (if up > 0 then "FireUp" else "FireDown")
		if stance == "Prone" then level, tilted, up = kit.Shots .. "ProneFire", kit.Shots .. "ProneFireUp", math.max(up, 0) end
		for name, share in { [level] = 1 - math.abs(up), [tilted] = math.abs(up) } do
			if share > 0.04 then
				from[name]:Play(0.03, power * share)
				table.insert(throwBack, from[name])
			end
		end
	end
end

---------------------------------------------------------------- facing
local turn: number? = nil -- smoothed FaceYaw
local turnedAlong = false -- it faces along a wall now (GunWall)
local function face(target: number?, cameraYaw: number, dt: number, quick: number?)
	if not turn and not target then return end
	local now, goal = turn or cameraYaw, target or cameraYaw
	local gap = (goal - now + math.pi) % (2 * math.pi) - math.pi
	now += gap * (1 - math.exp(-(quick or 20) * dt))
	turn = if not target and math.abs(gap) < 0.03 then nil else now
	character:SetAttribute("FaceYaw", turn)
end

---------------------------------------------------------------- every frame
local RUNS = { "Run", "GunRun", "GunRunHeavy", "PistolRun", "ShotgunRun", "SniperRun", "RifleRun", "SmgRun", "LmgRun" } -- same stride and length, so they swap mid-step
local WALKS = { "Walk", "GunWalk", "PistolWalk", "ShotgunWalk", "SniperWalk", "RifleWalk", "SmgWalk", "LmgWalk",
	"ShotgunLowWalk", "SniperLowWalk", "RifleLowWalk", "SmgLowWalk", "LmgLowWalk" } -- the upper body over the walking legs below
for _, set in SETS do
	table.insert(RUNS, set.Run)
	table.insert(WALKS, set.Walk)
end
local CYCLES = { "GunForward", "GunBack", "GunRight", "GunLeft", "CrouchForward", "CrouchBack", "CrouchRight", "CrouchLeft", table.unpack(RUNS) }
table.move(WALKS, 1, #WALKS, #CYCLES + 1, CYCLES)
local CRAWLS = { "ProneCrawl", "PistolCrawl", "ShotgunCrawl", "SniperCrawl", "RifleCrawl", "SmgCrawl", "LmgCrawl", "ShotgunCrawlLow", "SniperCrawlLow", "RifleCrawlLow", "SmgCrawlLow", "LmgCrawlLow",
	"ShotgunCrawlAhead", "SniperCrawlAhead", "RifleCrawlAhead", "SmgCrawlAhead", "LmgCrawlAhead" }
for _, set in SETS do table.insert(CRAWLS, set.Crawl) end
local SWIMS = { "HandsSwim", "PistolSwim" }
for _, set in SETS do table.insert(SWIMS, set.Swim) end
local swimSpeed = clips.HandsSwim:GetAttribute("AuthoredSpeed") * scale
local strokes = 0 -- one phase for every way to swim, so another weapon goes on in the middle of the stroke
-- A pose with a gun in hand: a gun with a kit plays its own clip, any other gun the one named
local own: Kit? = nil
local function hold(name: string, weight: number, fade: number, phase: number?)
	blend(name, if own then 0 else weight, fade, phase)
	for _, map in { PISTOL, SHOTGUN, SNIPER, RIFLE, SMG, LMG } do blend(map[name], if own and own.Hold == map then weight else 0, fade, phase) end
end
local aimUntil = 0
local airTime = 0
local phase = 0
local way = Vector2.new(0, 1) -- smoothed direction of travel: X right, Y forward
local function step(dt: number)
	local state = stayAfloat(humanoid:GetState(), os.clock())
	local v = root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	local wish = humanoid.MoveDirection
	local moving = wish.Magnitude > 0.1 and speed > 0.75 -- released keys go straight to standing
	local tool = character:FindFirstChildOfClass("Tool")
	local spec = tool and Config.Weapons[tool.Name]
	local armed = spec ~= nil and not spec.Melee
	own = kitOf(tool)
	local set = setOf(tool)
	local blade = set ~= nil
	local ground, now = GROUND[state] == true, os.clock()
	local special = not ground and state ~= Enum.HumanoidStateType.Jumping and state ~= Enum.HumanoidStateType.Freefall
	afloat = state == Enum.HumanoidStateType.Swimming
	local able = not special or afloat -- the hands can aim, fire, guard and strike
	local going = afloat and wish.Magnitude > 0.1 and v.Magnitude > 0.75 -- also straight up and down
	if afloat and action then finish(0.2) end -- a dive or a slide ends at the surface, and he swims on

	local fell = if ground then airTime else 0 -- how long the fall that just ended was
	airTime = if ground or state == Enum.HumanoidStateType.Swimming then 0 else airTime + dt -- out of the water is no landing
	still = ground and not moving and not stance and not slide
	if stance and (special or state == Enum.HumanoidStateType.Jumping or airTime > 0.25) then setStance(nil) end

	stepAction(moving, dt)
	stepCrouchKey()
	local look = workspace.CurrentCamera.CFrame.LookVector
	stepThrow()
	local gunSlide = armed and action ~= nil and HANDS_FREE[action] == true -- the hands stay free to fire from the hip and reload
	local free = (gunSlide or not (action and DRIVEN[action])) and not throwing
	local firing = free and inputs.Fire:GetState()
	if (firing or free and GunAim.want) and armed then aimUntil = now + AIM_HOLD end -- want: a tap is over before the gun is up
	local held = free and not gunSlide and (not blade or spec.Guard == true) and inputs.Aim:GetState() -- aims a gun, raises the guard with a weapon that can block (Config: Guard)
	-- a bandage or the medkit: not while the hands shoot, strike, guard, throw, reload or roll
	local heals = stepAid(free and able and not action and not (armed and (now < aimUntil or tool:GetAttribute("Reloading"))) and not (blade and (firing or held)) and not slash and not parry)
	local aiming = armed and free and (held and not heals or now < aimUntil)
	-- no room for the barrel: the gun stays down, whatever it is wanted for
	local how = if stance == "Prone" then "Prone" elseif aiming then "Aim" elseif stance == "Crouch" then "Crouch" elseif moving and ground then "Walk" else "Idle"
	local reloads = armed and tool:GetAttribute("Reloading") == true
	GunWall.side = if not (armed and free and able and not heals and not action) then nil elseif stance == "Prone" then (if reloads then "ProneReload" elseif moving then "Crawl" else "Prone") elseif reloads then "Reload" else nil
	local place = if turnedAlong then CFrame.new(root.Position) * CFrame.Angles(0, yawOf(look), 0) else root.CFrame
	if GunWall.check(root, place, if armed and free and able and not heals then tool else nil, how, if gunSlide then Config.SlideFire.Low else lower, look, aiming) then aiming = false end
	if stance == "Prone" and blade and (firing or held) then setStance("Crouch") end -- no room to swing or guard lying down
	local crouch, prone = stance == "Crouch", stance == "Prone"
	if prone then character:SetAttribute("StanceSpeed", if aiming then 0 else STANCES.Prone.speed) end -- lie still to aim
	local sprinting = moving and ground and not stance and not throwing and not heals and not (blade and now - slashAt < math.max(SLASH_FACE, (slashWind or 0) + 0.15)) and not aiming and not firing and not held and inputs.Sprint:GetState()
	local pacing = moving and ground and not sprinting and not stance -- walking upright

	stepReload(if armed and tool:GetAttribute("Reloading") then tool else nil, gunSlide)
	if action and HANDS_FREE[action] then splitSlide(gunSlide and (aiming or reloadingGun ~= nil or GunWall.down) or slash ~= nil or throwing ~= nil, 0.1) end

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

	-- gun pose; climbing and sitting are left to the default Animate script
	local lean = if gunSlide then math.deg(math.asin(math.clamp(hips.CFrame.LookVector.Y, -1, 1))) else 0 -- a slide leans back: aim that much lower
	local up = math.clamp((math.deg(math.asin(math.clamp(look.Y, -1, 1))) - lean) / AIM_RANGE, -1, 1)
	local gun, aim = armed and (not special or afloat and aiming) and not prone, if aiming then 1 else 0
	GunAim.raised = aiming and able and not reloadingGun
	GunWall.low = if not (GunWall.down and gun and (gunSlide or not action) and own and own.Hold ~= PISTOL) then nil elseif gunSlide or stance == "Crouch" then "LowCrouch" elseif pacing or sprinting then "LowWalk" else "Low"
	local ready = if GunWall.low then 0 else 1 - aim
	GunWall.rest = gun and not GunWall.low and not action and not aiming and stance ~= "Crouch" and not sprinting and not reloads
	hold("GunIdle", if gun and stance ~= "Crouch" and not pacing then ready else 0, math.max(0.18, slow))
	hold("GunWalk", if gun and pacing then ready else 0, 0.18, phase)
	hold("GunLow", if GunWall.low == "Low" then 1 else 0, math.max(0.18, slow))
	hold("GunLowWalk", if GunWall.low == "LowWalk" then 1 else 0, 0.18, phase)
	hold("GunLowCrouch", if GunWall.low == "LowCrouch" then 1 else 0, math.max(0.18, slow))
	blend("Walk", if pacing and not tool then 1 else 0, 0.18, phase)
	hold("GunCrouch", if gun and stance == "Crouch" then ready else 0, math.max(0.18, slow))
	-- a slide leans back and up again quickly. Coming down it takes as long as GunIdle to come in, or the default arms show for a moment
	local raising = math.max(if gunSlide then 0.03 elseif aiming then 0.1 else 0.18, slow)
	hold("GunAim", if gun then aim * (1 - math.abs(up)) else 0, raising)
	hold("GunAimUp", if gun then aim * math.max(up, 0) else 0, raising)
	hold("GunAimDown", if gun then aim * math.max(-up, 0) else 0, raising)
	blend("Idle", if tool or special or prone or not ground or (moving and not crouch) then 0 else 1, math.max(0.2, slow))

	-- the guard, and the weapon in the air: the arm stays in its hold on the way up and down
	local guarding = blade and held and able and not prone and not tool:GetAttribute("Broken")
	stepSlash(set, guarding)
	stepParry(set, guarding)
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
	local calm = still and set ~= nil and not heals and not guarding and not slash and not parry and not action and not throwing
	if set and calm and fell > 0.25 then
		landing = set.Land
		tracks[set.Land]:Play(0.05)
	elseif not calm then
		stopLanding(0.12)
	end
	stepExtra(set, tool, calm and not (landing and tracks[landing].IsPlaying))
	stepGrip(set, dt)

	-- the Breakwater held ready across the body, waiting for a bullet
	blend("BreakwaterGuard", if guarding then 1 else 0, math.max(0.09, slow))
	blend("CrouchIdle", if crouch and not moving then 1 else 0, math.max(0.15, slow))

	-- lying down: the gun always points ahead, and up to 30 degrees up when aiming
	local crawling = prone and moving
	local raise = if aiming then math.clamp(up * AIM_RANGE / PRONE_RANGE, 0, 1) else 0
	local across = prone and GunWall.down and own ~= nil and own.Hold ~= PISTOL -- no room for the barrel: the gun lies across in front of the body, which goes on facing ahead
	hold("Prone", if prone and not blade and not crawling and not across then 1 - raise else 0, math.max(0.15, slow))
	hold("ProneUp", if prone and not blade and not crawling and not across then raise else 0, math.max(0.15, slow))
	local straight = crawling and GunWall.side == "CrawlAhead" and own ~= nil and own.Hold ~= PISTOL -- a wall close on the left: the barrel doesn't sway to that side
	hold("ProneCrawl", if crawling and not blade and not across and not straight then 1 else 0, math.max(0.2, slow), phase)
	hold("GunCrawlAhead", if straight and not across then 1 else 0, math.max(0.2, slow), phase)
	hold("GunProneLow", if across and not crawling then 1 else 0, math.max(0.18, slow))
	hold("GunCrawlLow", if across and crawling then 1 else 0, math.max(0.2, slow), phase)
	for _, s in SETS do -- every melee weapon in its own hold
		local on = s == set and blade and prone
		blend(s.Prone, if on and not crawling then 1 else 0, math.max(0.2, slow))
		blend(s.Crawl, if on and crawling then 1 else 0, math.max(0.2, slow), phase)
	end

	-- legs: all cycles share one phase, so changing direction or speed never crosses the feet
	local runs = sprinting and not GunWall.low -- right in front of a wall a run is only in the legs
	local walking = moving and ground and not runs and not prone
	local runClip = if set then set.Run elseif not armed then "Run" elseif own then own.Run elseif long(tool) then "GunRunHeavy" else "GunRun"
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
	for _, name in RUNS do blend(name, if runs and name == runClip then 1 else 0, 0.15, phase) end
	stepPistol(tool, if prone then raise else up, free and able, firing or held or GunAim.want or reloadingGun ~= nil or throwing ~= nil or heals or going)
	-- in the water: flat on it while he swims, upright with the legs treading while the hands do something else. Every weapon in its lying hold
	local working = aiming or heals or guarding or slash ~= nil or parry ~= nil or throwing ~= nil or reloadingGun ~= nil or drawing ~= nil and drawing.IsPlaying
	local swims, posed = going and not working, aiming or guarding -- posed: a whole pose of its own above the legs
	local pull = math.clamp(v.Magnitude / swimSpeed, 0.5, 1.8)
	strokes = (strokes + dt * pull / math.max(tracks.HandsSwim.Length, 0.1)) % 1
	local sidearm = armed and own ~= nil and own.Hold == PISTOL
	blend("HandsTread", if afloat and not swims and not blade and not sidearm and not posed then 1 else 0, 0.25)
	blend("HandsSwim", if swims and not blade and not sidearm then 1 else 0, 0.25, strokes)
	blend("PistolTread", if afloat and not swims and sidearm and not posed then 1 else 0, 0.25)
	blend("PistolSwim", if swims and sidearm then 1 else 0, 0.25, strokes)
	blend("TreadLegs", if afloat and posed then 1 else 0, 0.2)
	for _, s in SETS do
		local on = s == set and afloat
		blend(s.Tread, if on and not swims and not posed then 1 else 0, 0.25)
		blend(s.Swim, if on and swims then 1 else 0, 0.25, strokes)
	end
	for _, name in SWIMS do
		if weights[name] and weights[name] > 0 and math.abs(tracks[name].Speed - pull) > 0.05 then tracks[name]:AdjustSpeed(pull) end
	end
	for _, name in CRAWLS do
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
		target = if gunSlide and aiming then yawOf(look) + math.rad(lean / 3) elseif slide and (slash or throwing) then yawOf(look) else yawOf(actionDir)
	elseif sprinting or (pacing and not tool) then
		target = yawOf(wish)
	elseif swims and Vector2.new(wish.X, wish.Z).Magnitude > 0.2 then -- he swims the way he goes
		target = yawOf(wish)
	end
	local along, quick = GunWall.along(root, tool, target or yawOf(look), turn or yawOf(look)) -- reloading at a wall: along it
	turnedAlong = along ~= nil
	face(along or target, yawOf(look), dt, quick)
end
table.insert(connections, RunService.PreAnimation:Connect(step))

-- The clips are made for legs 2 studs high. Right after the engine has posed everybody, the hips of taller and shorter avatars are
-- moved as much more or less. Every player's and bot's, because each screen poses all of them itself.
local fittedHips: { [Instance]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
local function fitHips()
	local bots = workspace:FindFirstChild("Bots") -- the ones in Battle Royale use the same clips
	local models: { Instance } = if bots then bots:GetChildren() else {}
	for _, player in Players:GetPlayers() do
		if player.Character then table.insert(models, player.Character) end
	end
	for _, model in models do
		local kit = kitOf(model:FindFirstChildOfClass("Tool"))
		if kit and not model:GetAttribute("HandsFull") then GunParts.fitHand(model, kit.Hold ~= PISTOL) end -- both hands on it, whatever the arms are like
		local body, torso = model:FindFirstChildOfClass("Humanoid"), model:FindFirstChild("LowerTorso")
		local joint: any = torso and torso:FindFirstChild("Root")
		if not body or not joint or body.HipHeight < 0.5 or not (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then continue end
		local now = joint.Transform
		if now == fittedHips[joint] then continue end -- far away the engine skips frames: this one is done already
		joint.Transform = now.Rotation + now.Position * (body.HipHeight / 2)
		fittedHips[joint] = joint.Transform
	end
end
-- Lying down, the chest and the hips touch the ground. They collide, so the physics pushed the whole body along it: 0.2 studs a second lying still, 1.2
-- while aiming, more on a slope. So then they don't collide, and a box above the ground keeps chest and head out of walls instead. Only here: this
-- screen moves the body
local hull: Part? = nil
local hullWeld: Weld? = nil
local hullOut = 0 -- 0 to 1: how far it has come out in front
local function stepHull(dt)
	local lies = stance == "Prone" or hull ~= nil and lower > 1.2 -- until the chest is up again
	if not lies and not hull then return end
	for _, name in { "UpperTorso", "LowerTorso" } do
		local part = character:FindFirstChild(name)
		if part and part:IsA("BasePart") and part.CanCollide == lies then part.CanCollide = not lies end
	end
	if not lies then
		if hull then hull:Destroy() end
		hull, hullWeld, hullOut = nil, nil, 0
		return
	end
	if not hull then
		local box, weld = Instance.new("Part"), Instance.new("Weld")
		box.Name, box.Size, box.Transparency, box.Massless = "LyingHull", Vector3.new(1.5, 0.6, 2.2), 1, true
		box.CanQuery, box.CanTouch, box.CastShadow = false, false, false
		box.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0, 100, 1)
		weld.Part0, weld.Part1, weld.C0 = root, box, CFrame.new(0, -1.25, 0.6)
		box.CFrame = root.CFrame * weld.C0
		weld.Parent, box.Parent = box, character
		hull, hullWeld = box, weld
	end
	if hullOut < 1 and hullWeld then
		hullOut = math.min(hullOut + dt / 0.3, 1)
		hullWeld.C0 = CFrame.new(0, -1.25, 0.6 - 1.55 * hullOut)
	end
end
table.insert(connections, RunService.PreSimulation:Connect(function(dt)
	stepHull(dt)
	GunWall.off()
	fitHips()
	GunWall.on(dt) -- a step back from a wall for everybody with a long gun
	GunAim.step(character, root, dt) -- it goes by where all of that has put the gun
	GunAim.others(dt)
	GunWall.chest()
end))
character:SetAttribute("BladePosed", true)

local function stop()
	for _, c in connections do c:Disconnect() end
	GunAim.raised = false
	GunWall.down, GunWall.shut, GunWall.low, GunWall.side, GunWall.rest = false, false, nil, nil, false
	finish(0)
	stepReload(nil)
	character:SetAttribute("Throwing", nil)
	stepThrow()
	stepAid(false)
	stopSlash(0.1)
	stopParry(0.1)
	stopExtra(0.1)
	stopLanding(0.1)
	stopShot(0.1)
	tracks.PistolDraw:Stop(0.1)
	character:SetAttribute("BladeGrip", nil)
	if coroutine.status(loader) == "suspended" then task.cancel(loader) end
	setStance(nil)
	character:SetAttribute("BladePosed", nil)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, true)
	character:SetAttribute("Lower", nil)
	lower = 0
	stepHull(0) -- whoever dies lying down collides again
	for name in weights do blend(name, 0, 0.1) end
	character:SetAttribute("FaceYaw", nil)
end
table.insert(connections, humanoid.Died:Once(stop))
script.Destroying:Once(stop)
