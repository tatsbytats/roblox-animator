-- SALTLINE bots (server): the ones who fill the empty places in Battle Royale. They keep inside the circle, patch
-- themselves up and fight whoever they see, each other too. Their shots go through the same checks as everyone's.
local RS = game:GetService("ReplicatedStorage")
local PathfindingService = game:GetService("PathfindingService")
local root = RS:WaitForChild("Saltline")
local Config = require(root:WaitForChild("Config"))
local Ballistics = require(root:WaitForChild("Ballistics"))
local remotes = root:WaitForChild("Remotes")
local bodies = game:GetService("ServerStorage"):WaitForChild("RoyaleBots")
local rng = Random.new()

local Bots = { list = {}, folder = Instance.new("Folder") } -- list: [model] = state
Bots.folder.Name, Bots.folder.Parent = "Bots", workspace

-- How well they do. Cone is in degrees around a perfect shot: smaller is harder to fight
local SIGHT, HEARING = 150, 280 -- studs: how far they notice someone, and how far they look for whoever just hit them
local REACT = NumberRange.new(0.7, 1.3) -- seconds from seeing you to the first shot. Your threat line shows meanwhile
local CONE = NumberRange.new(2.3, 3.6)
local REST = NumberRange.new(0.5, 1.3) -- seconds between bursts
local WALK, RUN, FIGHT = 15, 22, 11
local CALLS = { "KESTREL", "MARROW", "HALYARD", "DUNLIN", "SABLE", "PIKE", "JUNIPER", "TARN", "ROOK", "CINDER", "WREN", "GANNET", "MICA", "THISTLE", "OSPREY", "FLINT", "VESPER", "LARCH", "CORVID", "SHALE" }
-- The players' own gun clips (ReplicatedStorage.MovementClips), mixed the way MovementAnimations mixes them
local CLIPS = { "GunIdle", "GunWalk", "GunAim", "GunAimUp", "GunAimDown", "GunForward", "GunBack", "GunLeft", "GunRight", "GunAir", "GunRun", "GunRunHeavy", "Reload",
	"PistolIdle", "PistolWalk", "PistolRun", "PistolAim", "PistolAimUp", "PistolAimDown", "PistolReload", "PythonReload", "PistolFire", "PistolFireUp", "PistolFireDown",
	"ShotgunIdle", "ShotgunWalk", "ShotgunRun", "ShotgunAim", "ShotgunAimUp", "ShotgunAimDown", "PumpFire", "PumpFireUp", "PumpFireDown", "PumpReload", "BreakFire", "BreakFireUp", "BreakFireDown", "BreakReload",
	"SniperIdle", "SniperWalk", "SniperRun", "SniperAim", "SniperAimUp", "SniperAimDown", "AWMFire", "AWMFireUp", "AWMFireDown", "AWMReload", "SVDFire", "SVDFireUp", "SVDFireDown", "SVDReload", "BarrettFire", "BarrettFireUp", "BarrettFireDown", "BarrettReload",
	"RifleIdle", "RifleWalk", "RifleRun", "RifleAim", "RifleAimUp", "RifleAimDown", "M4Fire", "M4FireUp", "M4FireDown", "M4Reload", "AKFire", "AKFireUp", "AKFireDown", "AKReload", "SCARFire", "SCARFireUp", "SCARFireDown", "SCARReload", "AUGFire", "AUGFireUp", "AUGFireDown", "AUGReload",
	"SmgIdle", "SmgWalk", "SmgRun", "SmgAim", "SmgAimUp", "SmgAimDown", "MP5Fire", "MP5FireUp", "MP5FireDown", "MP5Reload", "P90Fire", "P90FireUp", "P90FireDown", "P90Reload", "VectorFire", "VectorFireUp", "VectorFireDown", "VectorReload", "UziFire", "UziFireUp", "UziFireDown", "UziReload",
	"LmgIdle", "LmgWalk", "LmgRun", "LmgAim", "LmgAimUp", "LmgAimDown", "M249Fire", "M249FireUp", "M249FireDown", "M249Reload" }
-- A handgun has clips of its own for these
local PISTOL = { GunIdle = "PistolIdle", GunWalk = "PistolWalk", GunAim = "PistolAim", GunAimUp = "PistolAimUp", GunAimDown = "PistolAimDown" }
-- And so have the two shotguns. Shots: what the names of a gun's shots start with
local SHOTGUN = { GunIdle = "ShotgunIdle", GunWalk = "ShotgunWalk", GunAim = "ShotgunAim", GunAimUp = "ShotgunAimUp", GunAimDown = "ShotgunAimDown" }
local SNIPER = { GunIdle = "SniperIdle", GunWalk = "SniperWalk", GunAim = "SniperAim", GunAimUp = "SniperAimUp", GunAimDown = "SniperAimDown" }
local RIFLE = { GunIdle = "RifleIdle", GunWalk = "RifleWalk", GunAim = "RifleAim", GunAimUp = "RifleAimUp", GunAimDown = "RifleAimDown" }
local SMG = { GunIdle = "SmgIdle", GunWalk = "SmgWalk", GunAim = "SmgAim", GunAimUp = "SmgAimUp", GunAimDown = "SmgAimDown" }
local LMG = { GunIdle = "LmgIdle", GunWalk = "LmgWalk", GunAim = "LmgAim", GunAimUp = "LmgAimUp", GunAimDown = "LmgAimDown" }
local KITS = {
	Pistol = { Hold = PISTOL, Run = "PistolRun", Reload = "PistolReload", Shots = "Pistol" },
	ColtPython = { Hold = PISTOL, Run = "PistolRun", Reload = "PythonReload", Shots = "Pistol" },
	Remington870 = { Hold = SHOTGUN, Run = "ShotgunRun", Reload = "PumpReload", Shots = "Pump" },
	DoubleBarrel = { Hold = SHOTGUN, Run = "ShotgunRun", Reload = "BreakReload", Shots = "Break" },
	AWM = { Hold = SNIPER, Run = "SniperRun", Reload = "AWMReload", Shots = "AWM" },
	SVD = { Hold = SNIPER, Run = "SniperRun", Reload = "SVDReload", Shots = "SVD" },
	BarrettM82 = { Hold = SNIPER, Run = "SniperRun", Reload = "BarrettReload", Shots = "Barrett" },
	M4A1 = { Hold = RIFLE, Run = "RifleRun", Reload = "M4Reload", Shots = "M4" },
	AK47 = { Hold = RIFLE, Run = "RifleRun", Reload = "AKReload", Shots = "AK" },
	SCARL = { Hold = RIFLE, Run = "RifleRun", Reload = "SCARReload", Shots = "SCAR" },
	AUG = { Hold = RIFLE, Run = "RifleRun", Reload = "AUGReload", Shots = "AUG" },
	MP5 = { Hold = SMG, Run = "SmgRun", Reload = "MP5Reload", Shots = "MP5" },
	P90 = { Hold = SMG, Run = "SmgRun", Reload = "P90Reload", Shots = "P90" },
	Vector = { Hold = SMG, Run = "SmgRun", Reload = "VectorReload", Shots = "Vector" },
	Uzi = { Hold = SMG, Run = "SmgRun", Reload = "UziReload", Shots = "Uzi" },
	M249 = { Hold = LMG, Run = "LmgRun", Reload = "M249Reload", Shots = "M249" },
}
local function kitOf(tool, spec) return tool and spec and (KITS[tool.Name] or spec.Slot == "Secondary" and KITS.Pistol) or nil end
local GunParts = require(game:GetService("ReplicatedStorage"):WaitForChild("Saltline"):WaitForChild("GunParts"))
local CYCLES = { "LmgWalk", "LmgRun", "SmgWalk", "SmgRun", "RifleWalk", "RifleRun", "SniperWalk", "SniperRun", "GunWalk", "PistolWalk", "PistolRun", "ShotgunWalk", "ShotgunRun", "GunForward", "GunBack", "GunLeft", "GunRight", "GunRun", "GunRunHeavy" }
local AIM_RANGE = 50 -- degrees GunAimUp and GunAimDown were made for
local HEAVY = 4.5 -- a muzzle further ahead of the grip than this makes a long gun, with a run of its own

local Royale, api -- the match, and what SaltlineServer lends
local function between(range) return rng:NextNumber(range.Min, range.Max) end
local function flat(v) return Vector3.new(v.X, 0, v.Z) end

---------------------------------------------------------------- bodies
local calls = {}
function Bots.make(i, at)
	if #calls == 0 then
		calls = table.clone(CALLS)
		rng:Shuffle(calls)
	end
	local all = bodies:GetChildren()
	local model = all[(i - 1) % #all + 1]:Clone()
	local name = table.remove(calls)
	model.Name = `{name}{i}`
	model:SetAttribute("CallSign", name)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local hum, hrp = model.Humanoid, model.HumanoidRootPart
	hum.DisplayName, hum.MaxHealth, hum.Health = name, 100, 100
	hum.NameOcclusion, hum.NameDisplayDistance = Enum.NameOcclusion.OccludeAll, 35
	hum.HealthDisplayType, hum.WalkSpeed, hum.UseJumpPower, hum.JumpPower = Enum.HumanoidHealthDisplayType.AlwaysOff, WALK, true, 50
	for _, s in { "Climbing", "Swimming", "FallingDown", "Ragdoll", "Seated" } do hum:SetStateEnabled(Enum.HumanoidStateType[s], false) end
	hrp.Anchored = false
	model:PivotTo(CFrame.lookAt(at, Vector3.new(0, at.Y, 0)))
	-- Turns them to face whoever they fight while they step sideways
	local pin = Instance.new("Attachment")
	pin.Name, pin.Parent = "Face", hrp
	local face = Instance.new("AlignOrientation")
	face.Mode, face.Attachment0, face.Enabled = Enum.OrientationAlignmentMode.OneAttachment, pin, false
	face.MaxTorque, face.Responsiveness, face.Parent = 40000, 30, hrp
	model.Parent = Bots.folder
	hrp:SetNetworkOwner(nil)
	local tracks = {}
	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
	local clips, speeds = RS:WaitForChild("MovementClips"), {}
	for _, clip in CLIPS do
		local from = clips:WaitForChild(clip)
		local a = Instance.new("Animation")
		a.Name, a.AnimationId = clip, from:GetAttribute("AssetId")
		tracks[clip] = animator:LoadAnimation(a) -- loop and priority are in the clip
		speeds[clip] = (from:GetAttribute("AuthoredSpeed") or 0) * hum.HipHeight / 2 -- longer legs, longer strides
	end
	tracks.GunIdle:Play()
	Bots.list[model] = { model = model, hum = hum, root = hrp, face = face, tracks = tracks, speeds = speeds, weights = { GunIdle = 1 }, phase = 0, stepped = os.clock(), cone = between(CONE), look = 0, nextShot = 0, burst = 0, last = at, lastAt = 0, stuck = 0 }
	return model
end
function Bots.clear()
	for model, b in Bots.list do b.gone = true end
	table.clear(Bots.list)
	Bots.folder:ClearAllChildren()
end
function Bots.hurt(victim, attacker)
	local b = Bots.list[victim]
	if b then b.angry, b.angryAt = attacker, os.clock() end
end

-- A flashbang: they stand there and see nothing for a while
function Bots.blind(victim, seconds)
	local b = Bots.list[victim]
	if b then b.dark, b.sees = os.clock() + seconds, nil end
end

---------------------------------------------------------------- walking
-- Free roam's mobs walk with these too: b needs root, hum, last, lastAt and stuck
local function stop(b)
	b.path, b.goal = nil, nil
	b.hum:Move(Vector3.zero)
end
local function go(b, goal, why)
	b.goal, b.why, b.path, b.step, b.goalAt = goal, why, nil, 2, os.clock()
	b.trip = (b.trip or 0) + 1
	local trip = b.trip
	task.spawn(function()
		local path = PathfindingService:CreatePath({ AgentRadius = b.wide or 2.2, AgentHeight = b.tall or 5.5, AgentCanJump = true, WaypointSpacing = 7 })
		local ok = pcall(path.ComputeAsync, path, b.root.Position, goal)
		if b.trip ~= trip or b.gone then return end
		if ok and path.Status == Enum.PathStatus.Success then
			b.path = path:GetWaypoints()
		else
			-- No way there: give it up, or walk straight if that keeps happening
			b.lost = (b.lost or 0) + 1
			b.path = b.lost >= 3 and { { Position = b.root.Position }, { Position = goal, Action = Enum.PathWaypointAction.Walk } } or nil
			if not b.path then b.goal = nil else b.lost = 0 end
		end
	end)
end
-- One step along the way. True once there
local function follow(b, speed)
	local here, now = b.root.Position, os.clock()
	b.hum.WalkSpeed = speed
	if not b.goal then return true end
	if not b.path then
		if now - b.goalAt > 4 then b.goal = nil end
		return false
	end
	local point = b.path[b.step]
	while point and flat(point.Position - here).Magnitude < 3 and math.abs(point.Position.Y - here.Y) < 9 do
		b.step += 1
		point = b.path[b.step]
		if point and point.Action == Enum.PathWaypointAction.Jump then b.hum.Jump = true end
	end
	if not point then
		stop(b)
		return true
	end
	b.hum:Move(flat(point.Position - here).Unit)
	-- Getting nowhere: hop, then look for another way
	if now - b.lastAt > 0.8 then
		if (here - b.last).Magnitude < 2 then
			b.stuck += 1
			b.hum.Jump = true
			if b.stuck >= 3 then
				b.stuck, b.goal = 0, nil
				b.hum:Move(Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)))
			end
		else
			b.stuck = 0
		end
		b.last, b.lastAt = here, now
	end
	return false
end

Bots.go, Bots.follow, Bots.stop = go, follow, stop

---------------------------------------------------------------- seeing
local function look(b)
	local eye, ahead, now = b.root.Position + Vector3.new(0, 1.5, 0), b.root.CFrame.LookVector, os.clock()
	local seen = {}
	if now < (b.dark or 0) then return nil end
	for _, who in api.fighters() do
		if who ~= b.model and not Royale.allied(b.model, who) then
			local _, _, hrp = api.living(who)
			local gap = hrp and hrp.Position - eye
			local far = gap and gap.Magnitude or math.huge
			local grudge = b.angry == who and now - b.angryAt < 5
			if far < (grudge and HEARING or SIGHT) and (grudge or far < 34 or who == b.target or gap.Unit:Dot(ahead) > 0.25) then
				table.insert(seen, { who, grudge and far * 0.5 or who == b.target and far * 0.7 or far, gap })
			end
		end
	end
	table.sort(seen, function(x, y) return x[2] < y[2] end)
	for i = 1, math.min(3, #seen) do
		if not api.cast(eye, seen[i][3], false, false) and not api.hidden(eye, eye + seen[i][3]) then return seen[i][1] end
	end
	return nil
end

---------------------------------------------------------------- fighting
local function gun(b)
	local tool = b.model:FindFirstChildOfClass("Tool")
	return tool, Config.held(tool)
end
local function reload(b, tool)
	if b.reloading then return end
	b.reloading = true
	tool:SetAttribute("Reloading", true)
	task.delay(Config.reload(b.model, tool) + 0.3, function()
		b.reloading = false
		if tool.Parent then
			tool:SetAttribute("Ammo", Config.mag(b.model, tool))
			tool:SetAttribute("Reloading", false)
		end
	end)
end
local function fire(b, tool, spec, eye, aim, wide)
	local dir = (CFrame.lookAt(eye, aim) * CFrame.Angles(0, 0, rng:NextNumber(0, math.pi * 2)) * CFrame.Angles(math.rad(wide) * math.sqrt(rng:NextNumber()), 0, 0)).LookVector
	tool:SetAttribute("Ammo", (tool:GetAttribute("Ammo") or 1) - 1)
	api.shoot(b.model, tool, spec, eye, dir)
	local kit = kitOf(tool, spec)
	if kit then -- the kick, as for players (MovementAnimations)
		local power, up = GunParts.KICK[tool.Name] or 0.8, b.up or 0
		if math.abs(up) < 0.96 then b.tracks[kit.Shots .. "Fire"]:Play(0.03, power * (1 - math.abs(up))) end
		if math.abs(up) > 0.04 then b.tracks[kit.Shots .. (if up > 0 then "FireUp" else "FireDown")]:Play(0.03, power * math.abs(up)) end
	end
end
local function fight(b, target)
	local tool, spec = gun(b)
	local _, _, hrp = api.living(target)
	if not hrp then return end
	local now, here = os.clock(), b.root.Position
	local eye, gap = here + Vector3.new(0, 1.5, 0), hrp.Position - here
	local far = gap.Magnitude
	if b.target ~= target then
		b.target, b.ready, b.burst, b.strafe = target, now + between(REACT), 0, 0
	end
	b.path, b.goal, b.trip, b.hunt = nil, nil, (b.trip or 0) + 1, hrp.Position
	b.hum.AutoRotate = false
	b.face.CFrame, b.face.Enabled = CFrame.lookAt(Vector3.zero, flat(gap).Magnitude > 0.1 and flat(gap) or Vector3.zAxis), true
	-- Step about, and keep to a distance that suits the gun
	if now > (b.strafe or 0) then
		b.strafe = now + rng:NextNumber(0.7, 1.8)
		local best = spec and (spec.Pellets and 22 or spec.Scope and 95 or spec.Class == "Pistol" and 32 or 50) or 10
		local ahead = flat(gap).Unit
		local side = Vector3.new(-ahead.Z, 0, ahead.X) * rng:NextInteger(-1, 1)
		local way = side + ahead * (far > best * 1.3 and 0.8 or far < best * 0.5 and -0.8 or 0)
		-- Not off a ledge, and not into a wall
		if way.Magnitude > 0.1 and (api.cast(here, way.Unit * 5, false, false) or not api.cast(here + way.Unit * 5, Vector3.new(0, -9, 0), false, false)) then way = Vector3.zero end
		b.way = way.Magnitude > 0.1 and way.Unit or Vector3.zero
		if rng:NextNumber() < 0.12 then b.hum.Jump = true end
	end
	b.hum.WalkSpeed = FIGHT
	b.hum:Move(b.way)
	if not tool or not spec then return end
	-- Your threat line, the same as from a player who aims at you
	local aim = hrp.Position + Vector3.new(0, 0.2, 0)
	if target:IsA("Player") and not b.reloading then remotes.Aim:FireClient(target, b.model, (aim - eye).Unit) end
	if (tool:GetAttribute("Ammo") or 0) <= 0 then
		reload(b, tool)
		return
	end
	if b.reloading or now < b.ready or now < b.nextShot or far > spec.Range or b.model:GetAttribute("Healing") then return end
	if b.burst <= 0 then b.burst = spec.Auto and rng:NextInteger(4, 8) or spec.Class == "Heavy" and 1 or rng:NextInteger(2, 4) end
	b.burst -= 1
	-- Someone running is harder to hit. They aim ahead of you, not always by the right amount, and above for the drop
	local moving = flat(hrp.AssemblyLinearVelocity)
	local ahead = moving * (0.03 + far / spec.Velocity * rng:NextNumber(0.7, 1.15)) + Vector3.new(0, Ballistics.drop(spec, far), 0)
	fire(b, tool, spec, eye, aim + ahead, b.cone + math.min(2.5, moving.Magnitude * 0.07))
	b.nextShot = now + math.max(spec.Interval, spec.Auto and 0.1 or 0.32)
	if b.burst <= 0 then b.nextShot = now + between(REST) end
end

---------------------------------------------------------------- everything else
local function inside(circle, share)
	local a, r = rng:NextNumber(0, math.pi * 2), circle.Z * math.sqrt(rng:NextNumber()) * share
	return Vector3.new(circle.X + math.cos(a) * r, 0, circle.Y + math.sin(a) * r)
end
local function plan(b)
	local here, now = b.root.Position, os.clock()
	local circle, wait = Royale.circleNext()
	local off = Vector2.new(here.X - circle.X, here.Z - circle.Y).Magnitude - circle.Z * 0.92
	-- Time to go: out of the next circle, and just about enough seconds to run in
	if off > 0 and wait < off / RUN * 1.6 + 8 then
		local goal = inside(circle, 0.7)
		local hop = flat(goal - here)
		if hop.Magnitude > 170 then goal = here + hop.Unit * 170 end
		go(b, Vector3.new(goal.X, api.groundY(goal.X, goal.Z) + 2, goal.Z), "Circle")
		return
	end
	if b.hunt then
		go(b, b.hunt, "Hunt")
		b.hunt = nil
		return
	end
	local goal
	for _ = 1, 6 do
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(35, 110)
		goal = here + Vector3.new(math.cos(a), 0, math.sin(a)) * r
		if Vector2.new(goal.X - circle.X, goal.Z - circle.Y).Magnitude < circle.Z * 0.9 then break end
		goal = inside(circle, 0.8)
		if flat(goal - here).Magnitude > 170 then goal = here + flat(goal - here).Unit * 150 end
	end
	go(b, Vector3.new(goal.X, api.groundY(goal.X, goal.Z) + 2, goal.Z), "Roam")
	b.idle = now + rng:NextNumber(0, 2.5)
end

-- Fades a looping clip to a weight, and joins it at the step the legs are at
local function blend(b, name, weight, fade)
	local old, t = b.weights[name] or 0, b.tracks[name]
	if weight < 0.03 then weight = 0 end
	if weight == old or weight > 0 and old > 0 and math.abs(weight - old) < 0.06 then return end
	b.weights[name] = weight
	if weight == 0 then
		t:Stop(fade)
	elseif old == 0 then
		t:Play(fade, weight)
		if b.speeds[name] > 0 then t.TimePosition = b.phase * t.Length end
	else
		t:AdjustWeight(weight, fade)
	end
end
local function animate(b)
	local now, velocity = os.clock(), flat(b.root.AssemblyLinearVelocity)
	local dt, speed = now - b.stepped, velocity.Magnitude
	b.stepped = now
	local tool, spec = gun(b)
	local _, _, foe = nil, nil, nil
	if b.target then _, _, foe = api.living(b.target) end
	local air = b.hum.FloorMaterial == Enum.Material.Air
	local moving = speed > 1.5 and not air
	local running = moving and speed > 18 and not foe
	local walking = moving and not running

	-- All cycles share one phase, so changing direction or speed never crosses the feet
	if b.long == nil and tool then
		local muzzle = tool:FindFirstChild("Muzzle", true)
		b.long = muzzle ~= nil and muzzle:IsA("Attachment") and -muzzle.Position.Z > HEAVY
	end
	local kit = kitOf(tool, spec)
	local run = kit and kit.Run or b.long and "GunRunHeavy" or "GunRun"
	local lead = b.tracks[running and run or "GunForward"]
	local rate = lead.Length > 0 and speed / b.speeds[running and run or "GunForward"] / lead.Length or 0 -- cycles a second
	b.phase = (b.phase + dt * rate) % 1

	-- The gun comes up at whoever they fight, and follows them uphill and down
	local aim, up = foe and 1 or 0, 0
	if foe then
		local gap = foe.Position - b.root.Position - Vector3.new(0, 1.5, 0)
		up = math.clamp(math.deg(math.atan2(gap.Y, flat(gap).Magnitude)) / AIM_RANGE, -1, 1)
	end
	b.up = up
	local function hold(name, weight, fade)
		blend(b, name, kit and 0 or weight, fade)
		for _, map in { PISTOL, SHOTGUN, SNIPER, RIFLE, SMG, LMG } do blend(b, map[name], kit and kit.Hold == map and weight or 0, fade) end
	end
	hold("GunIdle", walking and 0 or 1 - aim, 0.18)
	hold("GunWalk", walking and 1 - aim or 0, 0.18)
	local raising = foe and 0.12 or 0.18 -- down as slowly as GunIdle comes in
	hold("GunAim", aim * (1 - math.abs(up)), raising)
	hold("GunAimUp", aim * math.max(up, 0), raising)
	hold("GunAimDown", aim * math.max(-up, 0), raising)
	blend(b, "GunAir", air and 1 or 0, 0.12)
	blend(b, "PistolRun", running and run == "PistolRun" and 1 or 0, 0.15)
	blend(b, "ShotgunRun", running and run == "ShotgunRun" and 1 or 0, 0.15)
	blend(b, "LmgRun", running and run == "LmgRun" and 1 or 0, 0.15)
	blend(b, "SmgRun", running and run == "SmgRun" and 1 or 0, 0.15)
	blend(b, "RifleRun", running and run == "RifleRun" and 1 or 0, 0.15)
	blend(b, "SniperRun", running and run == "SniperRun" and 1 or 0, 0.15)
	blend(b, "GunRun", running and run == "GunRun" and 1 or 0, 0.15)
	blend(b, "GunRunHeavy", running and run == "GunRunHeavy" and 1 or 0, 0.15)

	-- The legs step the way they really go, forwards, backwards or sideways
	local way = walking and b.root.CFrame:VectorToObjectSpace(velocity) or Vector3.zero
	local sum = math.max(math.abs(way.X) + math.abs(way.Z), 0.01)
	blend(b, "GunForward", math.max(-way.Z, 0) / sum, 0.15)
	blend(b, "GunBack", math.max(way.Z, 0) / sum, 0.15)
	blend(b, "GunRight", math.max(way.X, 0) / sum, 0.15)
	blend(b, "GunLeft", math.max(-way.X, 0) / sum, 0.15)
	for _, name in CYCLES do
		local t = b.tracks[name]
		if (b.weights[name] or 0) > 0 and math.abs(t.Speed - rate * t.Length) > 0.05 then t:AdjustSpeed(rate * t.Length) end
	end

	-- The reload takes as long as the gun's does
	if b.reloading ~= b.loads then
		b.loads = b.reloading
		local t = b.loads and kit and b.tracks[kit.Reload] or b.tracks.Reload
		if b.reloading and tool and spec and not spec.Melee then
			t:Play(0.1)
			if t.Length > 0 then t:AdjustSpeed(t.Length / math.max(Config.reload(b.model, tool), 0.2)) end
		else
			b.tracks.Reload:Stop(0.15)
			for _, k in KITS do b.tracks[k.Reload]:Stop(0.15) end
		end
	end
end

local function think(b)
	local now = os.clock()
	animate(b)
	if now > b.look then
		b.look = now + 0.25
		b.sees = look(b)
	end
	if b.sees and api.living(b.sees) then
		fight(b, b.sees)
		return
	end
	if b.target then -- lost sight of them
		b.target, b.nextShot = nil, now + 0.3
		b.hum.AutoRotate, b.face.Enabled = true, false
		b.hum:Move(Vector3.zero)
	end
	if now < (b.dark or 0) then
		b.hum:Move(Vector3.zero)
		return
	end
	local tool, spec = gun(b)
	if tool and spec and not spec.Melee and (tool:GetAttribute("Ammo") or 0) < Config.mag(b.model, tool) * 0.6 then reload(b, tool) end
	if b.hum.Health < 55 and (b.model:GetAttribute("Bandages") or 0) > 0 then Royale.heal(b.model) end
	if b.model:GetAttribute("Healing") then
		b.hum:Move(Vector3.zero)
		return
	end
	local rush = b.why == "Circle" or b.why == "Hunt"
	if b.goal then
		-- The circle doesn't wait for anyone who is on their way somewhere else
		if b.why ~= "Circle" and now > (b.check or 0) then
			b.check = now + 2
			local circle, wait = Royale.circleNext()
			local off = Vector2.new(b.root.Position.X - circle.X, b.root.Position.Z - circle.Y).Magnitude - circle.Z * 0.92
			if off > 0 and wait < off / RUN * 1.6 + 6 then
				b.goal = nil
				return
			end
		end
		follow(b, rush and RUN or WALK)
	elseif now > (b.idle or 0) or b.why ~= "Roam" then
		plan(b)
	end
end

-- Wakes them all up. Each one runs on its own clock until it goes down
function Bots.start(match, lent)
	Royale, api = match, lent
	for model, b in Bots.list do
		task.spawn(function()
			task.wait(rng:NextNumber(0, 1))
			while not b.gone and b.hum.Health > 0 and model.Parent do
				if Royale.live() then
					local ok, err = pcall(think, b)
					if not ok then
						warn("[Saltline] bot: " .. tostring(err))
						task.wait(1)
					end
				else
					b.hum:Move(Vector3.zero)
				end
				task.wait(0.1)
			end
			for _, t in b.tracks do t:Stop(0) end
			-- The body lies there while everyone's death effect plays
			task.wait(4)
			Bots.list[model] = nil
			model:Destroy()
		end)
	end
end
return Bots
