-- ReplicatedStorage.Saltline.GunParts: how the parts of a handgun or shotgun move when it is fired, reloaded and drawn. Looks only.
-- SaltlineKit calls it for everybody's gun, Workspace.MeleeFloor.Show for the figures. What each part can do is in WeaponPack.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Pack = require(script.Parent:WaitForChild("WeaponPack"))
local GunParts = {}
-- How hard the body is thrown by a shot: 1 = all of PistolFire, or of PumpFire and BreakFire. The guns named here are the ones that move
GunParts.KICK = { Glock17 = 0.6, M1911 = 0.75, ColtPython = 0.9, DesertEagle = 1, Remington870 = 1, DoubleBarrel = 1, AWM = 1, SVD = 1, BarrettM82 = 1, M4A1 = 1, AK47 = 1, SCARL = 1, AUG = 1, MP5 = 1, P90 = 1, Vector = 1, Uzi = 1, M249 = 1 } :: { [string]: number }
local Rare = require(script.Parent:WaitForChild("NewGuns"))
Rare.fill(GunParts.KICK, true)
GunParts.LENGTH = 0.4 -- seconds a shot takes to settle

local SHUT, BOLT = 0.86, 0.807 -- share of the reload at which the slide is let go, and at which the hand starts to pull it
local function ramp(t: number, from: number, to: number): number
	local k = math.clamp((t - from) / (to - from), 0, 1)
	return k * k * (3 - 2 * k)
end

local last: { [Model]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any
local function move(model: Model, name: string, to: number)
	local now = last[model]
	if now[name] == to then return end
	now[name] = to
	if not (model.PrimaryPart :: BasePart):FindFirstChild(name) then return end -- the light rifle has no bolt
	Pack.Move(model, name, to)
end

-- now.since: seconds since the last shot. now.count: shots so far, which turns a revolver's cylinder. now.empty: nothing left, the
-- slide stays back. now.load: how far the reload is, 0 to 1. now.drawn: seconds since the gun left its holster
-- now.hand: the left hand, which a revolver's fresh rounds are in; now.loader: they are in a speed loader
-- now.prone: whoever holds it lies down (seen by itself in the game)
export type Now = { since: number?, count: number?, empty: boolean?, load: number?, drawn: number?, hand: BasePart?, loader: boolean?, prone: boolean? }

-- A revolver's reload, in shares of it: the beats of PythonReload and of SaltlineSounds
local OPEN, SHELLS, TAKEN, PUSHES, SHUTS = 0.08, 0.2, 0.31, { 0.40, 0.52, 0.64 }, 0.87
local BRASS = Color3.fromRGB(196, 152, 74)
local function brass(name: string, long: number, wide: number): Part
	local p = Instance.new("Part")
	p.Name, p.Shape, p.Size = name, Enum.PartType.Cylinder, Vector3.new(long, wide, wide)
	p.Color, p.Material, p.Reflectance = BRASS, Enum.Material.Metal, 0.1
	p.CanTouch, p.CanQuery, p.CastShadow = false, false, false
	return p
end
local function around(i: number): (number, number) -- the six chambers
	local a = i * math.pi / 3
	return math.cos(a) * 0.09, math.sin(a) * 0.09
end
local held: { [Model]: { Shown: number, Parts: { Instance }, Spent: boolean } } = setmetatable({}, { __mode = "k" }) :: any
local function rounds(model: Model, now: Now)
	local h = held[model]
	if not now.load or not now.hand then
		if h then
			for _, p in h.Parts do p:Destroy() end
			held[model] = nil
		end
		return
	end
	if not h then
		h = { Shown = 0, Parts = {}, Spent = now.load > SHELLS + 0.1 }
		held[model] = h
	end
	local load, hand = now.load :: number, now.hand :: BasePart
	local cylinder = model:FindFirstChild("Cylinder") :: BasePart
	if not h.Spent and load >= SHELLS then -- the empty shells slide out of the back of the cylinder
		h.Spent = true
		for i = 1, 6 do
			local x, y = around(i)
			local p = brass("Shell", 0.26, 0.085)
			p.CFrame = cylinder.CFrame * CFrame.new(x, y, 0.42) * CFrame.Angles(0, math.pi / 2, 0)
			p.AssemblyLinearVelocity = cylinder.CFrame.LookVector * -(5 + math.random() * 3) + Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 3
			p.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 40
			p.Parent = workspace
			Debris:AddItem(p, 1.6)
		end
	end
	local left = if load < TAKEN then 0 elseif load < PUSHES[1] then 6 elseif load < PUSHES[2] then 4 elseif load < PUSHES[3] then 2 else 0
	if now.loader and left > 0 then left = 6 end
	if left == h.Shown then return end
	h.Shown = left
	for _, p in h.Parts do p:Destroy() end
	table.clear(h.Parts)
	local function take(p: BasePart, at: CFrame) -- in the gun's own model, so they are gone when it is put away
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, false, true
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.C0, weld.Parent = hand, p, at, p
		p.Parent = model
		table.insert(h.Parts, p)
	end
	local grip = hand:FindFirstChild("LeftGripAttachment")
	local palm = CFrame.new(if grip then (grip :: Attachment).Position else Vector3.new(0, -0.15, 0))
	local from = now.loader and ReplicatedStorage.Weapons.Attachments:FindFirstChild("SpeedLoader")
	if left > 0 and from then
		take((from :: any).Body:Clone(), palm * CFrame.new(0, -0.24, 0) * CFrame.Angles(-math.pi / 2, 0, 0))
	else
		for i = 1, left do
			local x, y = around(i)
			take(brass("Round", 0.34, 0.085), palm * CFrame.new(x, -0.17, y) * CFrame.Angles(0, 0, math.pi / 2))
		end
	end
end

---------------------------------------------------------------- shotguns: by the clocks of the Pump and Break clips and of SaltlineSounds
local RED = Color3.fromRGB(168, 38, 34)
local function cartridge(name: string): Part -- points along its X, brass at the back
	local p = brass(name, 0.36, 0.13)
	p.Color, p.Material, p.Reflectance = RED, Enum.Material.SmoothPlastic, 0
	local cap = brass("Cap", 0.1, 0.145)
	cap.CanCollide, cap.Massless = false, true
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0, weld.Parent = p, cap, CFrame.new(-0.16, 0, 0), cap
	cap.Parent = p
	return p
end
local function throw(at: CFrame, speed: Vector3, case: Part?)
	local p = case or cartridge("Hull")
	p.CFrame = at
	p.AssemblyLinearVelocity = speed + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 3
	p.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 40
	p.Parent = workspace
	Debris:AddItem(p, 1.6)
end
-- How many fresh shells are in the left hand: the pump gun takes them one at a time, the double barrel both at once
local function shellsLeft(pump: boolean, load: number): number
	if not pump then return if load > 0.34 and load < 0.45 then 2 elseif load >= 0.45 and load < 0.62 then 1 else 0 end
	for i = 0, 4 do
		if load > 0.03 + i * 0.15 and load < 0.1 + i * 0.15 then return 1 end
	end
	return 0
end
local thrown: { [Model]: { Shot: number?, Load: boolean } } = setmetatable({}, { __mode = "k" }) :: any
-- own: the AR-17 works itself. That is where its hulls come out
local function shotgun(model: Model, now: Now, pump: boolean, own: Vector3?)
	local body = model.PrimaryPart :: BasePart
	local since, load, drawn = now.since or math.huge, now.load, now.drawn or math.huge
	local gone = thrown[model]
	if not gone then
		gone = { Load = false, Shot = if since > 0.27 then now.count else nil }
		thrown[model] = gone
	end
	if pump then
		local back = if load then ramp(load, 0.815, 0.86) * (1 - ramp(load, 0.875, 0.92))
			elseif since < 0.6 then ramp(since, 0.21, 0.32) * (1 - ramp(since, 0.36, 0.47))
			elseif drawn < 1.1 then ramp(drawn, 0.80, 0.88) * (1 - ramp(drawn, 0.93, 1.01)) else 0
		move(model, "Pump", back)
		if own then move(model, "Bolt", if load then back else ramp(since, -0.012, 0.03) * (1 - ramp(since, 0.06, 0.13))) end
		if not load and since > (if own then 0.02 else 0.27) and since < 0.6 and gone.Shot ~= now.count then -- the empty hull jumps out to the right
			gone.Shot = now.count
			local cf = body.CFrame
			throw(cf * CFrame.new(own or Vector3.new(0.2, 0.58, -1.13)) * CFrame.Angles(0, math.pi / 2, 0), cf.RightVector * 8 + cf.UpVector * 5)
		end
	else
		local open = if load then ramp(load, 0.03, 0.10) * (1 - ramp(load, 0.78, 0.86))
			elseif drawn < 1.1 and since > 1.1 then 0.406 * ramp(drawn, 0.80, 0.88) * (1 - ramp(drawn, 0.93, 1.01)) else 0
		move(model, "Barrels", open)
		if load and load >= 0.2 and load < 0.4 and not gone.Load then -- both hulls fly out over the shoulder
			gone.Load = true
			local barrels = (model:FindFirstChild("Barrels") :: BasePart).CFrame
			for _, x in { -0.08, 0.08 } do
				throw(barrels * CFrame.new(x, 0.05, 1.85) * CFrame.Angles(0, math.pi / 2, 0), barrels.LookVector * -(8 + math.random() * 3) + Vector3.yAxis * 5)
			end
		elseif not load then
			gone.Load = false
		end
		if body:FindFirstChild("Lever") then move(model, "Lever", if load then ramp(load, 0.01, 0.04) * (1 - ramp(load, 0.85, 0.87)) else 0) end
	end
	local pulled = 1 - ramp(since, 0.06, 0.13)
	for _, name in { "Trigger", if (now.count or 0) % 2 == 1 then "TriggerFront" else "TriggerRear" } do
		if body:FindFirstChild(name) then move(model, name, pulled) end
	end
	-- fresh shells between the fingers
	local h = held[model]
	local left = if load and now.hand then shellsLeft(pump, load) else 0
	if (if h then h.Shown else 0) == left then return end
	if h then
		for _, p in h.Parts do p:Destroy() end
	end
	h = { Shown = left, Parts = {}, Spent = true }
	held[model] = if left > 0 then h else nil
	local hand = now.hand
	if not hand then return end
	local grip = hand:FindFirstChild("LeftGripAttachment")
	local palm = CFrame.new(if grip then (grip :: Attachment).Position else Vector3.new(0, -0.15, 0))
	for i = 1, left do
		local p = cartridge("Round")
		p.CanCollide, p.Massless = false, true
		local weld = Instance.new("Weld") -- lies across the fingertips, nose ahead
		weld.Part0, weld.Part1, weld.C0, weld.Parent = hand, p, palm * CFrame.new((i - (left + 1) / 2) * 0.17, -0.12, -0.1) * CFrame.Angles(0, 0, math.pi / 2) * CFrame.Angles(0, 0, math.pi), p
		p.Parent = model
		table.insert(h.Parts, p)
	end
end

---------------------------------------------------------------- snipers and rifles: by the clocks of their clips
-- Turned: the handle is lifted before it comes back, and the right hand does it after every shot. The other two are thrown back by the shot itself
-- Rests: a shot does not move the handle. Still: a reload does not either (on the M4 the hand only slaps the bolt release). Long: of the empty case. Down: that is where the P90 throws it. Legs: how far a bipod opens
type Rifle = { Part: string, Turned: boolean, Back: number, Shut: number, Case: number, From: Vector3, Rests: boolean?, Still: boolean?, Long: number?, Down: boolean?, Legs: number? }
local SNIPERS: { [string]: Rifle } = {
	AWM = { Part = "Bolt", Turned = true, Back = 0, Shut = 0, Case = 0.48, From = Vector3.new(0.15, 0.6, -0.9) },
	SVD = { Part = "Bolt", Turned = false, Back = 0.03, Shut = 0.11, Case = 0, From = Vector3.new(0.15, 0.48, -0.93) },
	BarrettM82 = { Part = "ChargingHandle", Turned = false, Back = 0.045, Shut = 0.17, Case = 0, From = Vector3.new(0.2, 0.65, -1.1) },
	M4A1 = { Part = "ChargingHandle", Turned = false, Back = 0, Shut = 0, Case = 0, From = Vector3.new(0.16, 0.58, -0.70), Rests = true, Still = true, Long = 0.26 },
	AK47 = { Part = "Bolt", Turned = false, Back = 0.025, Shut = 0.085, Case = 0, From = Vector3.new(0.16, 0.62, -0.89), Long = 0.28 },
	SCARL = { Part = "ChargingHandle", Turned = false, Back = 0.025, Shut = 0.08, Case = 0, From = Vector3.new(0.18, 0.53, -0.75), Long = 0.26 },
	AUG = { Part = "ChargingHandle", Turned = false, Back = 0, Shut = 0, Case = 0, From = Vector3.new(0.18, 0.43, 0.19), Rests = true, Long = 0.26 },
	MP5 = { Part = "CockingHandle", Turned = false, Back = 0, Shut = 0, Case = 0, From = Vector3.new(0.17, 0.71, -0.70), Rests = true, Long = 0.18 },
	P90 = { Part = "ChargingHandle", Turned = false, Back = 0, Shut = 0, Case = 0, From = Vector3.new(0, -0.42, 0.42), Rests = true, Long = 0.2, Down = true },
	Vector = { Part = "ChargingHandle", Turned = false, Back = 0, Shut = 0, Case = 0, From = Vector3.new(0.18, 0.40, -1.38), Rests = true, Long = 0.18 },
	M249 = { Part = "ChargingHandle", Turned = false, Back = 0, Shut = 0, Case = 0, From = Vector3.new(0.2, 0.70, -0.13), Rests = true, Long = 0.27, Legs = 0.6 },
	Uzi = { Part = "ChargingHandle", Turned = false, Back = 0, Shut = 0, Case = 0, From = Vector3.new(0.18, 0.50, -0.05), Rests = true, Long = 0.18 },
}
Rare.fill(SNIPERS :: any, true, function(like: any, kind: string) -- the same clock, but its own handle, and its own place where the case comes out
	local new, data = table.clone(like), Pack.Data.Guns[kind]
	new.Legs = nil
	for _, name in { "Bolt", "ChargingHandle", "CockingHandle" } do
		if data.Parts[name] then new.Part = name break end
	end
	local out = data.Points.Eject
	new.From = out or like.From
	if not out then new.Case = math.huge end -- it throws none: the light rifle, the grenade launcher
	new.Down = like.Down or out ~= nil and math.abs(out.X) < 0.01 -- under the gun
	return new
end)
local cased: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local down: { [Model]: { At: number, Share: number } } = setmetatable({}, { __mode = "k" }) :: any
local function sniper(model: Model, now: Now, rifle: Rifle)
	local body = model.PrimaryPart :: BasePart
	local since, load = now.since or math.huge, now.load
	local lift, back = 0, 0
	if load and rifle.Still then
		back = 0
	elseif load then
		lift = ramp(load, 0.84, 0.86) * (1 - ramp(load, 0.92, 0.94))
		back = ramp(load, 0.86, 0.885) * (1 - ramp(load, 0.90, 0.925))
	elseif rifle.Turned then
		lift = ramp(since, 0.34, 0.42) * (1 - ramp(since, 0.66, 0.73))
		back = ramp(since, 0.42, 0.53) * (1 - ramp(since, 0.56, 0.66))
	elseif since < 1 and not rifle.Rests then
		back = ramp(since, -0.012, rifle.Back) * (1 - ramp(since, rifle.Back + 0.02, rifle.Shut))
	end
	move(model, rifle.Part, if rifle.Turned then 0.5 * lift + 0.5 * back else back)
	move(model, "Trigger", 1 - ramp(since, 0.06, 0.13))
	local count = now.count or 0
	if body:FindFirstChild("Cylinder") then move(model, "Cylinder", math.max(count - 1, 0) + ramp(since, 0.05, 0.25)) end -- the grenade launcher: one chamber further
	if since >= rifle.Case and since < rifle.Case + 0.2 and cased[model] ~= count then -- the long empty case jumps out to the right
		cased[model] = count
		local cf, long = body.CFrame * body.CFrame:ToObjectSpace(model:GetPivot()), rifle.Long or if rifle.Part == "ChargingHandle" then 0.62 else 0.42
		throw(cf * CFrame.new(rifle.From) * CFrame.Angles(0, math.pi / 2, 0), if rifle.Down then cf.RightVector * 2 - cf.UpVector * 6 else cf.RightVector * 9 + cf.UpVector * 5, brass("Shell", long, long * 0.2))
	end
	-- the M249: the cover stands open while the box is changed, and the belt goes with the box
	if body:FindFirstChild("Cover") then
		move(model, "Cover", if load then ramp(load, 0.085, 0.135) * (1 - ramp(load, 0.762, 0.785)) else 0)
		local belt = model:FindFirstChild("Belt", true)
		if belt and belt:IsA("BasePart") then belt.LocalTransparencyModifier = if load and load > 0.19 and load < 0.715 then 1 else 0 end
	end
	-- the legs of the Barrett and the M249 come down when whoever holds it lies down, just far enough to stand on the ground
	if body:FindFirstChild("BipodL") then
		local holder = model:FindFirstAncestorWhichIsA("Model")
		while holder and not holder:FindFirstChild("UpperTorso") do holder = holder:FindFirstAncestorWhichIsA("Model") end
		local torso = holder and holder:FindFirstChild("UpperTorso") :: BasePart?
		local d, at = down[model], os.clock()
		if not d then
			d = { At = at, Share = if now.prone then 1 else 0 }
			down[model] = d
		end
		local lying = now.prone or torso ~= nil and torso.CFrame.LookVector.Y < -0.55 and body.CFrame.LookVector:Dot(torso.CFrame.UpVector) > 0.5 -- not while it lies across at a wall
		d.Share = math.clamp(d.Share + (if lying then 1 else -1) * math.min(at - d.At, 0.1) / 0.3, 0, 1)
		d.At = at
		local out = math.round(d.Share * d.Share * (3 - 2 * d.Share) * 100) / 100 * (rifle.Legs or 0.60)
		move(model, "BipodL", out)
		move(model, "BipodR", out)
	end
end


function GunParts.pose(model: Model, now: Now)
	local body = model.PrimaryPart
	if not body then return end
	last[model] = last[model] or {}
	local rifle = SNIPERS[model:GetAttribute("WeaponPack") :: string]
	if rifle then
		sniper(model, now, rifle)
		return
	end
	local new = Rare.List[model:GetAttribute("WeaponPack") :: string]
	local own = if new and new.Own then Pack.Data.Guns[model:GetAttribute("WeaponPack")] else nil
	if body:FindFirstChild("Pump") or body:FindFirstChild("Barrels") or own then
		shotgun(model, now, body:FindFirstChild("Barrels") == nil, own and own.Points.Eject - own.Parts.Body.Center)
		return
	end
	local since = now.since or math.huge
	local revolver = body:FindFirstChild("Cylinder") :: Weld?

	local slide = body:FindFirstChild("Slide") or body:FindFirstChild("Toggle") or body:FindFirstChild("Bolt") -- the knobs of the Luger and the bolt of the Mauser go back like a slide
	if slide then
		local back = ramp(since, -0.012, 0.03) * (1 - ramp(since, 0.05, 0.11))
		if since == math.huge then back = 0 end
		if now.empty then back = math.max(back, if since < 0.03 then 0 else 1) end
		if now.load then
			local pulled = ramp(now.load, BOLT, 0.844) * (1 - ramp(now.load, SHUT, SHUT + 0.02))
			back = if now.empty then 1 - ramp(now.load, SHUT, SHUT + 0.02) else pulled
		elseif now.drawn and now.drawn < 1 then -- a look into the chamber
			back = math.max(back, 0.4 * ramp(now.drawn, 0.78, 0.84) * (1 - ramp(now.drawn, 0.90, 0.94)))
		end
		move(model, slide.Name, back)
		if slide.Name == "Toggle" then -- the barrel, the breech and the front link of the Luger go with its knobs
			for _, part in { "Barrel", "Bolt", "ToggleArm" } do move(model, part, back) end
		end
	end
	if revolver then
		move(model, "Cylinder", if now.load then ramp(now.load, OPEN - 0.03, OPEN + 0.015) * (1 - ramp(now.load, SHUTS - 0.03, SHUTS)) else 0)
		rounds(model, now)
	end
	if body:FindFirstChild("Hammer") then -- falls with the shot; the slide cocks it again, on a revolver the thumb does
		move(model, "Hammer", if revolver and now.load then ramp(now.load, 0.92, 0.98) elseif since < 0.03 then 0 elseif revolver then ramp(since, 0.10, 0.24) else ramp(since, 0.03, 0.05))
	end
	if body:FindFirstChild("Trigger") then move(model, "Trigger", 1 - ramp(since, 0.06, 0.13)) end
	if revolver and now.count then -- one chamber further with every shot, while the hammer goes back
		local turned = math.floor(((now.count - 1 + ramp(since, 0.10, 0.24)) % 6) * 200) / 200
		if last[model].Turned ~= turned then
			last[model].Turned = turned
			local hinge = revolver:GetAttribute("Hinge") -- C1 as it was made, before any turning
			if not hinge then
				hinge = revolver.C1
				revolver:SetAttribute("Hinge", hinge)
			end
			revolver.C1 = CFrame.Angles(0, 0, -turned * math.pi / 3) * hinge
		end
	end
end

---------------------------------------------------------------- the left hand on the gun, on any body
-- The clips are made on a plain block body. On other shoulders and arms the same joint angles take the left hand past the gun. So this
-- looks where the clip puts that hand on the block body, as seen from the gun, and bends the real arm to the same place on the real gun.
-- Call it right after the engine has posed the body (RunService.PreSimulation).
local SMALL, LONG = Vector3.new(0, 0.3, -1), Vector3.new(-0.1, 0.15, -1.8) -- from the grip to the front of a handgun, and to the fore-end of a shotgun
local NEAR, FAR = 0.9, 1.5 -- studs from that line: up to here the hand belongs on the gun, from there on it does something else
local JOINTS = { { "LeftUpperArm", "LeftShoulder" }, { "LeftLowerArm", "LeftElbow" }, { "LeftHand", "LeftWrist" }, { "RightUpperArm", "RightShoulder" }, { "RightLowerArm", "RightElbow" }, { "RightHand", "RightWrist" } }
local BLOCK: { { CFrame } } = {
	{ CFrame.new(-1, 0.563, 0), CFrame.new(-0.5, -0.3943, 0) }, -- shoulder
	{ CFrame.new(0, -0.3341, 0), CFrame.new(0, -0.2587, 0) }, -- elbow
	{ CFrame.new(0, -0.5009, 0), CFrame.new(0, -0.125, 0) }, -- wrist
	{ CFrame.new(1, 0.563, 0), CFrame.new(0.5, -0.3943, 0) }, -- shoulder
	{ CFrame.new(0, -0.3341, 0), CFrame.new(0, -0.2587, 0) }, -- elbow
	{ CFrame.new(0, -0.5009, 0), CFrame.new(0, -0.125, 0) }, -- wrist
}
local BLOCK_GRIP, BLOCK_PALM = CFrame.new(0, -0.15, 0) * CFrame.Angles(-math.pi / 2, 0, 0), Vector3.new(0, -0.15, 0)
type Arms = { Joints: { any }, At: { { CFrame } }, Grip: CFrame, Palm: Vector3, Set: CFrame? }
local bodies: { [Instance]: Arms } = setmetatable({}, { __mode = "k" }) :: any
local function armsOf(model: Instance): Arms?
	local known = bodies[model]
	if known then return known end
	local joints, at = {}, {}
	for i, names in JOINTS do
		local limb = model:FindFirstChild(names[1])
		local joint: any = limb and limb:FindFirstChild(names[2])
		if joint and joint:IsA("AnimationConstraint") and joint.Attachment0 and joint.Attachment1 then
			at[i] = { joint.Attachment0.CFrame, joint.Attachment1.CFrame:Inverse() }
		elseif joint and joint:IsA("Motor6D") then
			at[i] = { joint.C0, joint.C1:Inverse() }
		else
			return nil
		end
		joints[i] = joint
	end
	local left, right = (model :: any).LeftHand:FindFirstChild("LeftGripAttachment"), (model :: any).RightHand:FindFirstChild("RightGripAttachment")
	if not left or not right then return nil end
	local new: Arms = { Joints = joints, At = at, Grip = right.CFrame, Palm = left.Position }
	bodies[model] = new
	return new
end
-- While the right hand works a bolt the rifle stays in the shoulder, so it moves in that hand: the pose Handle of the clip. On a real body the
-- gun hangs on the hand by a weld that no clip can turn, so it is turned here, on every screen for everybody.
type Turn = { Time: number, CF: CFrame }
local turning: { [string]: { Turn } } | false = false -- [animation id]
local function known(): { [string]: { Turn } }
	if turning then return turning end
	local all = {}
	for _, clip in (ReplicatedStorage:FindFirstChild("MovementClips") :: Instance):GetChildren() do
		local id = clip:GetAttribute("AssetId") or clip.Name -- not uploaded yet: Studio only, by the name MovementAnimations gives it
		if not (clip.Name:find("^AWM") or clip.Name:find("^SVD") or clip.Name:find("^Barrett") or clip.Name:find("^AK") or clip.Name:find("^M249")) then continue end
		local list: { Turn } = {}
		for _, key in (clip :: KeyframeSequence):GetKeyframes() do
			for _, d in key:GetDescendants() do
				if d.Name == "Handle" and d:IsA("Pose") then table.insert(list, { Time = (key :: Keyframe).Time, CF = d.CFrame }) end
			end
		end
		table.sort(list, function(a, b) return a.Time < b.Time end)
		if #list > 1 then all[id] = list end
	end
	turning = all
	return all
end
local function turned(model: Instance): CFrame
	local body = model:FindFirstChildOfClass("Humanoid")
	local animator = body and body:FindFirstChildOfClass("Animator")
	if not animator then return CFrame.identity end
	local all, turn, sum = known(), CFrame.identity, 0
	for _, track in animator:GetPlayingAnimationTracks() do
		local id, weight = if track.Animation then track.Animation.AnimationId else "", track.WeightCurrent
		if not all[id] and all[track.Name] then id = track.Name end
		if weight < 0.01 then continue end
		local list = all[id]
		if not list then continue end
		local at, i = track.TimePosition, 2
		while i < #list and list[i].Time < at do i += 1 end
		local a, b = list[i - 1], list[i]
		local cf = a.CF:Lerp(b.CF, math.clamp((at - a.Time) / (b.Time - a.Time), 0, 1))
		sum += weight
		turn = turn:Lerp(cf, weight / math.max(sum, 1))
	end
	return turn
end
-- A left hand that does not belong where the shared clips have it, seen from the right palm: the foregrip of the AUG, the front of the short
-- guns. From, Full: how far ahead the clip has the hand when this begins to count and when it counts fully; nearer, it is on its way elsewhere
local FOREGRIP: { [string]: { At: Vector3, From: number, Full: number, Push: number? } } = {
	AUG = { At = Vector3.new(-0.08, 0.17, -1.08), From = 1.1, Full = 1.35 }, Vector = { At = Vector3.new(-0.08, 0.18, -1.47), From = 1.1, Full = 1.35 },
	P90 = { At = Vector3.new(-0.08, 0, -0.55), From = 0.6, Full = 0.85 }, Uzi = { At = Vector3.new(-0.08, 0.40, -0.83), From = 0.84, Full = 0.92 },
}
local SHORT = { Glock17 = true, M1911 = true, ColtPython = true, DesertEagle = true } -- both hands on the grip
for kind, new in Rare.List do -- the new long guns: each has its own place for it (LeftHand in NewPack), here as the palm sees it
	local data = Pack.Data.Guns[kind]
	if not data or FOREGRIP[kind] or SHORT[new.Like] then continue end
	local at = data.Points.LeftHand + Vector3.new(-0.08, 0.16, 0.1)
	local near = if at.Z > -0.8 then 0.6 elseif new.Clips or new.Like == "SVD" or new.Like == "AWM" then 1 else 1.1
	FOREGRIP[kind] = { At = at, From = near, Full = near + 0.25, Push = new.Reach }
end
local function reachOut(at: { { CFrame } }, turns: { CFrame }, first: number): CFrame -- a hand as the chest sees it
	return at[first][1] * turns[first] * at[first][2] * at[first + 1][1] * turns[first + 1] * at[first + 1][2] * at[first + 2][1] * turns[first + 2] * at[first + 2][2]
end
function GunParts.fitHand(model: Instance, long: boolean?)
	local ALONG = if long then LONG else SMALL
	local arms = armsOf(model)
	if not arms then return end
	local j, tool = arms.Joints, model:FindFirstChildOfClass("Tool")
	if j[1].Transform == arms.Set then return end -- far away the engine skips frames: this one is done already
	local turns = {}
	for i = 1, 6 do turns[i] = j[i].Transform end
	local turn = CFrame.identity
	if tool and SNIPERS[tool.Name] then
		turn = turned(model)
		local weld: any = (model :: any).RightHand:FindFirstChild("RightGrip")
		if weld and weld:IsA("JointInstance") and weld.C0 ~= arms.Grip * turn then weld.C0 = arms.Grip * turn end
	end
	local seen = (reachOut(BLOCK, turns, 4) * BLOCK_GRIP * turn):PointToObjectSpace(reachOut(BLOCK, turns, 1) * BLOCK_PALM)
	local share = 1 - ramp((seen - ALONG * math.clamp(seen:Dot(ALONG) / ALONG:Dot(ALONG), 0, 1)).Magnitude, NEAR, FAR)
	if share <= 0 then return end
	local grip = tool and FOREGRIP[tool.Name]
	if grip then seen = seen:Lerp(grip.At, ramp(-seen.Z, grip.From, grip.Full)) end
	local gun = reachOut(arms.At, turns, 4) * arms.Grip * turn
	-- the elbow opens or closes until the reach is right ...
	local at = arms.At
	local upper = (at[1][2] * at[2][1]).Position
	local fore = (at[2][2] * at[3][1] * turns[3] * at[3][2]) * arms.Palm
	local long, push, on = (upper.Magnitude + fore.Magnitude) * 0.985, Vector3.zero, grip and grip.Push
	if on then -- a fore-end further out than the arm: the hand stays on the gun, as far along it as it gets
		local from = gun:PointToObjectSpace(at[1][1].Position)
		local off = seen - from
		local far = math.sqrt(math.max((long + on) ^ 2 - off.X ^ 2 - off.Y ^ 2, 0))
		if -off.Z > far then seen = Vector3.new(seen.X, seen.Y, from.Z - far) end
	end
	local goal = at[1][1]:PointToObjectSpace(gun * seen) -- from the left shoulder
	if on then -- and the shoulder goes forward with it
		push = goal.Unit * math.clamp(goal.Magnitude - long, 0, on) * share
		goal -= push
	end
	local b, c = upper.Y * fore.Y + upper.Z * fore.Z, upper.Z * fore.Y - upper.Y * fore.Z
	local want = (goal.Magnitude ^ 2 - upper.Magnitude ^ 2 - fore.Magnitude ^ 2) / 2 - upper.X * fore.X
	local bend = math.clamp(math.atan2(c, b) + math.acos(math.clamp(want / math.sqrt(b * b + c * c), -1, 1)), 0, 2.6)
	local elbow = turns[2]:Lerp(CFrame.Angles(bend, 0, 0), share)
	-- ... and the shoulder swings the hand onto its place the shortest way
	local now = (turns[1] * (upper + elbow * fore)).Unit
	local to = goal.Unit
	local axis = now:Cross(to)
	local shoulder = turns[1]
	if axis.Magnitude > 1e-4 then shoulder = CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, now:Dot(to)) * share) * shoulder end
	j[1].Transform, j[2].Transform = CFrame.new(push) * shoulder, elbow
	arms.Set = j[1].Transform
end
GunParts.arms = armsOf -- for GunWall, which moves both arms at a wall
return GunParts
