-- Workspace.AnimationFloor.<Enemy>.Show (Script, RunContext = Client). Studio only: does nothing in the live game.
-- One figure for each move, over and over, while the floor's Show attribute has this enemy's name. Shoot any of them: out of health it goes
-- limp (Ragdolls), and goes on taking your bullets. The same script for every enemy: Figures says which one, Moves moves it.
if not game:GetService("RunService"):IsStudio() then return end
local RunService = game:GetService("RunService")
local home = script.Parent
local area = home.Parent
local Moves, Figures, Ragdolls = require(home:WaitForChild("Moves")), require(home:WaitForChild("Figures")), require(home:WaitForChild("Ragdolls"))
local saltline = game:GetService("ReplicatedStorage"):WaitForChild("Saltline")
local Config = require(saltline:WaitForChild("Config"))
local LaserFX = require(saltline:WaitForChild("LaserFX"))
task.spawn(LaserFX.prepare)
local DamageFX = require(saltline:WaitForChild("DamageFX")) -- smoke and sparks, from the Health attribute of a figure
local effect = saltline:WaitForChild("Remotes"):WaitForChild("Effect")
local floor = area:WaitForChild("Floor")
local top = floor.Position + Vector3.new(0, floor.Size.Y / 2, 0)
-- With: it is there beside another enemy, and shows whenever that one does
-- and only while you are near the floor: these figures are heavy, and nobody sees them from the lobby
local FAR = 260
local function showing()
	local me = game:GetService("Players").LocalPlayer.Character
	if not me or (me:GetPivot().Position - floor.Position).Magnitude > FAR then return false end
	local s = area:GetAttribute("Show")
	return s == home.Name or s == home:GetAttribute("With")
end
local KIND, HEALTH = Figures.Kind, Figures.Health
local BloodFX = Config.Mobs[KIND].Flesh and require(home:WaitForChild("BloodFX")) or nil -- only the living bleed
local AcidFX = home:FindFirstChild("AcidFX") and require(home.AcidFX) or nil
if AcidFX then task.spawn(AcidFX.prepare) end
local GasFX = home:FindFirstChild("GasFX") and require(home.GasFX) or nil

-- the same dust as in the game
local puffs, nextPuff = {}, 0
for i = 1, 8 do
	local at = Instance.new("Attachment")
	at.Name, at.Parent = "ShowDust", workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Enabled = "rbxasset://textures/particles/smoke_main.dds", false
	e.Color, e.LightInfluence = ColorSequence.new(Color3.fromRGB(206, 188, 150)), 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 6) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime, e.Speed, e.Drag = NumberRange.new(0.7, 1.3), NumberRange.new(5, 11), 4
	e.SpreadAngle, e.Rotation, e.RotSpeed = Vector2.new(75, 75), NumberRange.new(0, 360), NumberRange.new(-40, 40)
	e.Parent = at
	puffs[i] = { at = at, emitter = e }
end
local footing = RaycastParams.new()
footing.FilterType, footing.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { floor }
for _, x in home:GetChildren() do if x.Name == "Bump" then footing:AddToFilter(x) end end
local function dust(where, count)
	nextPuff = nextPuff % #puffs + 1
	puffs[nextPuff].at.WorldPosition = where
	puffs[nextPuff].emitter:Emit(count)
end
Moves.setup({ footing = footing, ground = footing, puff = dust, gas = GasFX and GasFX.puff,
	splat = AcidFX and function(at) AcidFX.burst(at, 2.4) end, hatch = AcidFX and function(at) AcidFX.burst(at - Vector3.new(0, 2, 0), 5) end })
if AcidFX then Ragdolls.burst = function(at, size) AcidFX.burst(at + Vector3.new(0, 0.2, 0), size * 1.25) end end
local function cloud(c) GasFX.cloud(c.at, c.radius, c.seconds) end
Ragdolls.thud = dust
if BloodFX then Ragdolls.bleed = function(at, way) BloodFX.hit(at, way, 1) end end
Ragdolls.listen(effect, Config)

local list, dead, health = {}, {}, {} -- dead: [name] = when it stands up again
for _, def in Figures.LIST do list[def.Name] = Figures.new(home:WaitForChild(KIND .. "_" .. def.Name), def, top, Config) end
for _, f in list do
	f.model:SetAttribute("MaxHealth", HEALTH)
	f.model:SetAttribute("Health", HEALTH)
	if not Config.Mobs[KIND].Flesh then DamageFX.watch(f.model) end -- only machines smoke
end
local shown = true
if GasFX then
	Ragdolls.pop = function(at, _, own) -- it bursts, and what was in it stays there
		if not shown then return end
		if own then GasFX.boom(Vector3.new(at.X, top.Y, at.Z), Figures.MAD.Radius, Figures.MAD.Pool, AcidFX) return end
		local blow = Config.Mobs[KIND].Blow
		GasFX.burst(at, blow.Radius)
		if AcidFX then AcidFX.burst(at, 5) end
		cloud({ at = Vector3.new(at.X, top.Y + 2, at.Z), radius = blow.Radius, seconds = blow.Pool })
	end
end
local function fade(model, x) for _, d in model:GetDescendants() do if d:IsA("BasePart") and d.Transparency < 1 then d.LocalTransparencyModifier = x end end end
-- a blast, only as a picture (the engine's plain one, not the game's): it pushes nothing
local function boom(at, size)
	local e = Instance.new("Explosion")
	e.BlastPressure, e.DestroyJointRadiusPercent, e.BlastRadius, e.ExplosionType = 0, 0, size, Enum.ExplosionType.NoCraters
	e.Position, e.Parent = at, workspace
end
-- where you are, for one that comes after you
Figures.prey = function()
	local body = game:GetService("Players").LocalPlayer.Character
	return body and body.PrimaryPart and body.PrimaryPart.Position or nil
end
local function die(name, hit)
	local f = list[name]
	if dead[name] then return end
	if Moves.calm then Moves.calm(f.r) end
	local kind = Ragdolls.KINDS[KIND]
	dead[name] = os.clock() + (kind.Fuse or Ragdolls.LIFE + (kind.Dying or 0) + (kind.Slide or Ragdolls.FADE)) + (kind.Fuse and 1.5 or 0.6)
	f.r.down = f.r.t
	if f.r.ray then f.r.ray.at:Destroy() f.r.ray = nil end -- the Tender's beam
	if f.ray then f.ray.stop() f.ray = nil end
	local b = Ragdolls.make(f.model, KIND, f.vel or f.r.base.CFrame.LookVector * f.speed, hit, HEALTH)
	f.model:SetAttribute("Health", 0)
	if b and not Config.Mobs[KIND].Flesh then DamageFX.wreck(f.model, b.model) end
	if b and kind.Fuse then
		task.delay(kind.Fuse - 0.04, function() if shown and b.plates[1].Parent then boom(b.plates[1].Position, 10) end end)
	end
	return b
end

---- your bullets, from the message the server sends for every shot
local only = RaycastParams.new()
only.FilterType = Enum.RaycastFilterType.Include
effect.OnClientEvent:Connect(function(kind, a, b, c, d)
	if not showing() then return end
	if kind == "Shot" and Config.Weapons[b] then
		local live, hits, damage = {}, {}, Config.Weapons[b].Damage
		for name, f in list do if not dead[name] then table.insert(live, f.model) end end
		if #live == 0 then return end
		only.FilterDescendantsInstances = live
		for _, way in d do
			local hit = workspace:Raycast(c, way.Unit * 500, only)
			if hit then
				local name = hit.Instance:FindFirstAncestorOfClass("Model").Name:sub(#KIND + 2)
				local h = hits[name] or { count = 0, at = hit.Position, way = way }
				h.count += 1
				hits[name] = h
			end
		end
		for name, h in hits do
			health[name] = (health[name] or HEALTH) - damage * h.count
			list[name].model:SetAttribute("Health", math.max(0, health[name]))
			list[name].share = health[name] / HEALTH
			list[name].r.hurt = 1
			if BloodFX then BloodFX.hit(h.at, h.way, health[name] <= 0 and 2 or 1) end
			if health[name] <= 0 then die(name, { at = h.at, way = h.way, power = damage * h.count / HEALTH }) end
		end
	elseif kind == "Blast" or kind == "MobBoom" then
		for name, f in list do
			local gap = f.pos - a
			if dead[name] or gap.Magnitude > b then continue end
			health[name] = (health[name] or HEALTH) - 130
			f.model:SetAttribute("Health", math.max(0, health[name]))
			f.share = health[name] / HEALTH
			f.r.hurt = 1
			if BloodFX then BloodFX.hit(f.pos, gap, health[name] <= 0 and 2 or 1) end
			if health[name] <= 0 then die(name, { at = f.pos - gap.Unit * 2, way = gap + Vector3.new(0, 3, 0), power = 130 / HEALTH, boom = true }) end
		end
	end
end)

---- the one called Death is shot by nobody, each time with another weapon and from another side
local DEATHS = {
	{ "AK47", 9, 0.135, Vector3.new(-1, -0.05, 0.1), 1 },
	{ "Remington870", 1, 0, Vector3.new(0.1, -0.05, -1), 0 },
	{ "BarrettM82", 1, 0, Vector3.new(1, -0.05, -0.4), 2 },
}
local turn = 0
local function demo(name)
	turn = turn % #DEATHS + 1
	local how, f = DEATHS[turn], list[name]
	local spec = Config.Weapons[how[1]]
	local power = spec.Damage * (spec.Pellets or 1) / HEALTH
	home:SetAttribute("Weapon", how[1])
	local aim = f.model:FindFirstChild(Figures.Aim or "Body") or f.r.base
	-- where a bullet from that side goes in
	local function wound(p, big)
		if not BloodFX then return end
		only.FilterDescendantsInstances = { p }
		local hit = workspace:Raycast(p.Position - how[4].Unit * 8, how[4].Unit * 10, only)
		BloodFX.hit(hit and hit.Position or p.Position, how[4], big and 2 or 1)
	end
	wound(aim, true)
	local b = die(name, { at = aim.Position - how[4].Unit * 2, way = how[4], power = power })
	for i = 1, how[2] - 1 do
		task.delay(i * how[3], function()
			local p = b and b.plates[(i * 2) % #b.plates + 1]
			if p and p.Parent then
				wound(p)
				Ragdolls.push(b, p, p.Position - how[4].Unit * 0.8, how[4], power)
			end
		end)
	end
end

-- its laser, only as a picture: f.ready is how far it is charged (0 to 1), f.beam what it burns
local function beam(f, dt)
	if not f.ray and (f.beam or (f.ready or 0) > 0) then f.ray = LaserFX.new() end
	local muzzle = f.ray and f.model:FindFirstChild("Muzzle", true)
	if muzzle then f.ray.step(dt, muzzle.WorldPosition, muzzle.WorldCFrame.LookVector, f.ready or 0, f.beam) end
end

-- a stream of acid: f.stream = { to }, or {} while it only drools
local function jet(f)
	local s = f.stream
	if f.jet and (not s or not f.model.Parent) then f.jet.over, f.jet = true, nil end
	if not s or not AcidFX then return end
	if not f.jet then
		local muzzle = f.model:FindFirstChild("Muzzle", true)
		f.jet = muzzle and AcidFX.stream(function() return shown and muzzle:IsDescendantOf(workspace) and muzzle.WorldPosition or nil end, f.thick or 0.95) or nil
	end
	if f.jet and s.to then f.jet.to = s.to end
end

-- the mines it throws, as plain balls: f.lob = { to, fly, fuse } is one it throws this moment
local function lob(f)
	local l, muzzle = f.lob, f.lob and (f.from or f.model:FindFirstChild("Muzzle", true))
	if not muzzle then return end
	local from, p, t = muzzle.WorldPosition, Instance.new("Part"), 0
	if l.goo then -- acid: a torn green comet that lands in a low splash
		if not AcidFX then return end
		local function where(u) return from:Lerp(l.to, u) + Vector3.new(0, 4 * l.high * u * (1 - u), 0) end
		if not AcidFX.spit(where, l.fly, 1, l.size or 1.15) then return end
		AcidFX.burst(from, 1.3 * (l.size or 1.15), where(0.05) - from)
		task.delay(l.fly, function()
			if not shown then return end
			AcidFX.burst(l.to, l.wide or 5)
			if l.pool then AcidFX.pool(l.to, (l.wide or 5) * 0.75, l.pool) end
		end)
		return
	end
	p.Shape, p.Size, p.Material, p.Color = Enum.PartType.Ball, Vector3.new(1.3, 1.3, 1.3), Enum.Material.Metal, Color3.fromRGB(70, 76, 84)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Position, p.Parent = true, false, false, false, from, workspace.CurrentCamera
	local c
	c = RunService.PreSimulation:Connect(function(dt)
		t += dt
		local u = math.min(t / l.fly, 1)
		p.Position = from:Lerp(l.to + Vector3.new(0, 0.6, 0), u) + Vector3.new(0, 7 * u * (1 - u), 0)
		p.Color = u >= 1 and math.sin(t * t * 40) > 0 and Color3.fromRGB(255, 58, 36) or Color3.fromRGB(70, 76, 84)
		if t > l.fly + l.fuse then
			c:Disconnect()
			p:Destroy()
			if shown then boom(l.to, 6) end
		end
	end)
end
-- the eggs she lays: f.lay = { i, at, from, laid, hatch } is one she presses out this moment. f.now: the time those go by
local eggs, lain, nest = {}, {}, home:WaitForChild("Eggs", Figures.EXTRA and 10 or 0.01)
for i = 1, nest and Figures.EXTRA and Figures.EXTRA.Egg or 0 do
	eggs[i] = nest:WaitForChild("Egg_" .. i)
	eggs[i].Parent = nil
end
local function lay(f)
	local l = f.lay
	f.lay = nil
	if not l or not eggs[l.i] then return end
	local m = eggs[l.i]:Clone()
	m:SetAttribute("From", l.from)
	m:SetAttribute("Laid", l.laid)
	m:SetAttribute("Hatch", l.hatch)
	m.PrimaryPart.Anchored, m.PrimaryPart.CFrame = true, CFrame.new(l.at)
	m.Parent = nest
	lain[m] = { f = f, r = { base = m.PrimaryPart, joints = { Shell = m:FindFirstChildWhichIsA("Motor6D", true) }, t = 0, seed = l.i * 1.7, hurt = 0, near = true } }
end
local function hatch(dt)
	for m, e in lain do
		e.r.t += dt
		Moves.egg(e.r, dt, e.f.now)
		if e.r.popped or not shown then
			m:Destroy()
			lain[m] = nil
		end
	end
	Moves.skins(dt)
end
-- its rounds, only as a picture: f.round is where one goes this moment
local function tracer(f)
	local muzzle = f.round and (f.from or f.model:FindFirstChild("Muzzle", true)) -- f.from: which one. f.thick: studs
	if not muzzle then return end
	local from, to = muzzle.WorldPosition, f.round
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Material, p.Color, p.Size = Enum.Material.Neon, Color3.fromRGB(255, 196, 110), Vector3.new(f.thick or 0.14, f.thick or 0.14, (to - from).Magnitude)
	p.CFrame, p.Parent = CFrame.lookAt((from + to) / 2, to), workspace.CurrentCamera
	task.delay(f.thick and 0.16 or 0.045, p.Destroy, p)
end

RunService.PreSimulation:Connect(function(dt)
	Ragdolls.step()
	local on = showing()
	if on ~= shown then
		shown = on
		if not on then
			Ragdolls.clear()
			for _, f in list do
				if f.ray then f.ray.stop() f.ray = nil end
				if f.r.ray then f.r.ray.at:Destroy() f.r.ray = nil end
				f.model:SetAttribute("Health", HEALTH)
			end
			table.clear(health)
		end
		for _, x in home:GetChildren() do
			if x:IsA("BasePart") then
				x.LocalTransparencyModifier = on and 0 or 1
				if x:FindFirstChildOfClass("SurfaceGui") then x:FindFirstChildOfClass("SurfaceGui").Enabled = on end
			elseif x:IsA("Model") then
				fade(x, on and 0 or 1)
			end
		end
	end
	if not on then return end
	dt = math.min(dt, 0.1) * (home:GetAttribute("Speed") or 1) -- 0.3 is slow motion (not for the ragdolls: those are the engine's)
	if dt <= 0 then return end
	for name, f in list do
		if dead[name] then
			if os.clock() > dead[name] then
				dead[name], health[name] = nil, nil
				f.model:SetAttribute("Stun", nil)
				f.model:SetAttribute("Health", HEALTH)
				fade(f.model, 0)
				list[name] = Figures.new(f.model, f.def, top, Config)
			end
			continue
		end
		local what = Figures.tick(f, dt)
		Moves.step(f.r, dt)
		if f.wound then -- the figure Hit: struck by nobody, from the front
			local p = f.model:FindFirstChild(f.wound)
			f.wound = nil
			if BloodFX and p then
				local way = -f.r.base.CFrame.LookVector
				only.FilterDescendantsInstances = { p }
				local hit = workspace:Raycast(p.Position - way * 6, way * 8, only)
				BloodFX.hit(hit and hit.Position or p.Position, way, 1)
			end
		end
		beam(f, dt)
		tracer(f)
		lob(f)
		jet(f)
		if f.lay then lay(f) end
		if f.splash then
			if AcidFX then AcidFX.burst(f.splash.at, f.splash.size) end
			f.splash = nil
		end
		if f.cloud then -- the gas it lets out
			if GasFX then cloud(f.cloud) end
			f.cloud = nil
		end
		f.model:SetAttribute("At", f.into)
		if what == "dies" then demo(name)
		elseif what == "booms" then die(name, { at = f.pos - Vector3.new(0, 3, 0), way = Vector3.yAxis, power = 1, boom = true, own = true }) end
	end
	if Moves.egg then hatch(dt) end
end)
