-- What the Broodmaws on the Animation Floor do, over and over. They only move: nothing here can hurt anyone. Speeds and times are those in Config.
local F = {}
local rad, exp, clamp = math.rad, math.exp, math.clamp
local V = Vector3.new
F.Kind, F.Health, F.Aim = "Broodmaw", 1500, "Body" -- (in the game she has 18000)
F.UP = V(0, 11.8, 0) -- her root above the ground
F.EXTRA = { Egg = 6 } -- models that lie ready for her
F.LIST = {
	{ Name = "Stomp", at = V(-116, 0, 44) }, { Name = "Blades", at = V(-58, 0, 44) }, { Name = "Spew", at = V(0, 0, 44) }, { Name = "Volley", at = V(58, 0, 44) }, { Name = "Orb", at = V(116, 0, 44) },
	{ Name = "Idle", at = V(-87, 0, -30) }, { Name = "Threat", at = V(-29, 0, -30) }, { Name = "Hit", at = V(29, 0, -30) }, { Name = "Weak", at = V(87, 0, -30) },
	{ Name = "Walk", at = V(-98, 0, -104) }, { Name = "Death", at = V(-10, 0, -104) }, { Name = "Hunt", at = V(50, 0, -104), way = -90 },
}
function F.new(model, def, floorAt, rules)
	local base = model.PrimaryPart
	local home = floorAt + def.at + F.UP
	local r = { base = base, joints = {}, ways = {}, sights = {}, mob = rules.Mobs.Broodmaw, t = #def.Name * 1.7, seed = #def.Name * 1.3, flow = Vector3.zero, turn = 0, near = true, group = 1, hip = 7.3,
		hurt = 0, stun = 0, aim = 0, kick = 0, track = 0, roundAt = -9, actAt = -9, fallen = 0, frail = def.Name == "Weak" and 1 or nil }
	for _, d in model:GetDescendants() do if d:IsA("Motor6D") then r.joints[d.Parent.Name] = d end end
	model:SetAttribute("Orb", 1)
	model:SetAttribute("Bare", nil)
	local core = model:FindFirstChild("Core")
	if core then
		if not model:GetAttribute("Whole") then model:SetAttribute("Whole", core.Size) end
		core.Transparency, core.Size = 0, model:GetAttribute("Whole")
	end
	local yaw = def.way or 180
	base.CFrame = CFrame.new(home) * CFrame.Angles(0, rad(yaw), 0)
	return { r = r, def = def, model = model, home = home, ground = floorAt + def.at, pos = home, vel = Vector3.zero, yaw = yaw, clock = 0, into = 0, step = 1, speed = 0, thick = 1.6 }
end
local function act(f, name)
	if f.r.busy == name then return end
	f.r.busy = name
	if name then f.r.act, f.r.actAt = name, f.r.t end
end
local function round(f, every)
	if f.into > every then f.into -= every f.fired = nil end
	return f.into
end
-- Walks there as a Humanoid does. She turns slowly
local function go(f, goal, fast, face, dt)
	local way = (goal - f.pos) * V(1, 0, 1)
	local want = way.Magnitude > 0.3 and way.Unit * math.min(fast, way.Magnitude * 4) or Vector3.zero
	f.vel = f.vel:Lerp(want, 1 - exp(-6 * dt))
	f.pos += f.vel * dt
	local to = face or f.vel.Magnitude > 1.5 and math.deg(math.atan2(-f.vel.X, -f.vel.Z)) or f.yaw
	f.yaw += clamp(((to - f.yaw + 180) % 360 - 180) * (1 - exp(-3 * dt)), -45 * dt, 45 * dt)
	return way.Magnitude
end
local FAST = 9
local DO = {}
local function face(f) return f.def.way or 180 end
-- so many studs ahead of her on the ground
local function ahead(f, far, side) return f.ground + CFrame.Angles(0, rad(face(f)), 0):VectorToWorldSpace(V(side or 0, 0, -far)) end
function DO.Idle(f, dt) go(f, f.home, FAST, face(f), dt) end
function DO.Weak(f, dt) go(f, f.home + V(0, 0, 7 * math.sin(f.clock * 0.35)), 5, face(f), dt) end
function DO.Threat(f, dt)
	go(f, f.home, FAST, face(f), dt)
	local t = round(f, 12)
	f.r.goal, f.r.tracked = ahead(f, 48, 22 * math.sin(f.clock * 0.6)) + V(0, 3, 0), t > 1.6 and t < 11
	if t > 11.9 then f.r.rearAt = nil end
end
-- winds up, strikes, and is still for as long as the server holds her after that
local function attack(f, name, t, after) act(f, t > 0 and t < f.r.mob.Attacks[name].Wind + after and name or nil) end
function DO.Stomp(f, dt)
	go(f, f.home, FAST, face(f), dt)
	f.r.goal, f.r.tracked = ahead(f, 22) + V(0, 3, 0), true
	f.r.spot = f.ground
	attack(f, "Stomp", round(f, 5.4) - 1.6, 0.7)
end
function DO.Blades(f, dt)
	go(f, f.home, FAST, face(f), dt)
	f.r.goal, f.r.tracked = ahead(f, 28) + V(0, 3, 0), true
	f.r.spot = ahead(f, 28)
	attack(f, "Blades", round(f, 5.4) - 1.6, 0.7)
end
local function spew(f, t, far)
	local a = f.r.mob.Attacks.Spew
	act(f, t > 0 and t < a.Wind + a.Time + 0.4 and "Spew" or nil)
	local u = (t - a.Wind) / a.Time
	f.stream = nil
	if t > 0 and u < 1 then
		f.stream = {}
		if u >= 0 then
			f.stream.to = ahead(f, far + 3 * math.sin(u * 7), 15 * math.cos(u * 4.8) * (1 - 0.35 * u))
			f.r.goal = f.stream.to
		end
	end
end
function DO.Spew(f, dt)
	go(f, f.home, FAST, face(f), dt)
	f.r.goal, f.r.tracked = ahead(f, 50) + V(0, 3, 0), true
	spew(f, round(f, 8) - 1.6, 50)
end
local function volley(f, t, far)
	local a = f.r.mob.Attacks.Volley
	act(f, t > 0 and t < a.Wind + (a.Count - 1) * a.Every + 0.4 and "Volley" or nil)
	if t < a.Wind then f.shots = 0 end
	f.lob = nil
	if t >= a.Wind + (f.shots or 0) * a.Every and (f.shots or 0) < a.Count then
		f.shots = (f.shots or 0) + 1
		f.r.kick = 1
		local turn = f.clock * 7 + f.shots * 2.4
		local much = f.shots > 1 and 1 or 0
		local spot = ahead(f, far + 15 * math.cos(turn) * much, 19 * math.sin(turn) * much)
		f.r.goal = spot
		f.lob = { to = spot, fly = math.max(0.35, (spot - f.pos).Magnitude / a.Speed), high = 2 + (spot - f.pos).Magnitude * 0.16, goo = true, size = 1.5, wide = a.Radius, pool = a.Pool }
	end
end
function DO.Volley(f, dt)
	go(f, f.home, FAST, face(f), dt)
	f.r.goal, f.r.tracked = ahead(f, 52) + V(0, 3, 0), true
	volley(f, round(f, 7) - 1.6, 52)
end
function DO.Hit(f, dt)
	go(f, f.home, FAST, face(f), dt)
	round(f, 3.4)
	if f.into < 0.1 then f.count = 0 end
	if f.into > 0.6 + 0.24 * (f.count or 0) and (f.count or 0) < 4 then f.count = (f.count or 0) + 1 f.r.hurt, f.wound = 1, f.count % 2 == 1 and "Head" or "Body" end
end
-- Her orb is shot to pieces, she lays her eggs, they hatch, and it grows back. f.laid: eggs that fly now, f.now: the time they go by
local EGGS = { { -18, 5 }, { 17, 9 }, { -12, 17 }, { 13, 18 }, { -19, -7 }, { 19, -5 } }
function DO.Orb(f, dt)
	go(f, f.home, FAST, face(f), dt)
	local rules, m = f.r.mob.Brood, f.model
	local t = f.into
	local core = m:FindFirstChild("Core")
	f.now = f.clock
	f.r.goal, f.r.tracked = ahead(f, 40) + V(0, 3, 0), t > 1 and t < 5.4
	if t < 5.4 then
		m:SetAttribute("Orb", 1 - clamp((t - 1.4) / 4, 0, 0.98))
		if t > 1.4 and t > (f.shotAt or 0) then f.shotAt = t + 0.4 f.r.hurt, f.wound = 1, "Core" end
	elseif not f.burst then
		f.burst, f.eggs = true, 0
		m:SetAttribute("Orb", 0)
		m:SetAttribute("Bare", true)
		if core then
			f.splash = { at = core.Position, size = 15 }
			core.Transparency = 1
		end
	else
		local g = t - 5.4
		f.stunned = g < rules.Stun
		if core and f.eggs < rules.Eggs and g > 0.5 + f.eggs * rules.Stun / rules.Eggs * 0.8 then
			f.eggs += 1
			local e = EGGS[f.eggs]
			f.lay = { i = f.eggs, at = f.ground + V(e[1], 2.35, e[2]), from = core.Position, laid = f.now, hatch = f.now + rules.Hatch }
		end
		local grown = clamp((g - 9) / 2, 0, 1)
		if core and grown > 0 then
			core.Transparency, core.Size = 0, m:GetAttribute("Whole") * (0.1 + 0.9 * grown)
			if grown >= 1 then
				m:SetAttribute("Orb", 1)
				m:SetAttribute("Bare", nil)
				f.burst, f.into, f.shotAt = nil, -1, 0
			end
		end
	end
end
local ROUTE = { V(24, 0, -14), V(24, 0, 12), V(-22, 0, 14), V(-24, 0, -12) }
function DO.Walk(f, dt)
	if go(f, f.home + ROUTE[f.step], FAST, nil, dt) < 6 then f.step = f.step % #ROUTE + 1 end
end
-- all of it: finds you, comes nearer, spits, brings her blades down, stomps, and goes home
function DO.Hunt(f, dt)
	local t = round(f, 34)
	local you = ahead(f, 74)
	f.r.goal, f.r.tracked = you + V(0, 3, 0), t > 1 and t < 26
	if t < 5 then go(f, f.home, FAST, -90, dt)
	elseif t < 11 then
		go(f, f.home, FAST, -90, dt)
		spew(f, t - 5.2, 74)
	elseif t < 19.6 then
		f.stream = nil
		go(f, f.home + V(46, 0, 0), FAST, -90, dt)
		f.r.spot = you
		attack(f, "Blades", t - 16.8, 0.7)
	elseif t < 25 then
		go(f, f.home + V(52, 0, 0), FAST, -90, dt)
		attack(f, "Stomp", t - 21.4, 0.7)
	else
		act(f, nil)
		go(f, f.home, FAST, -90, dt)
	end
end
function DO.Death(f, dt)
	go(f, f.home + V(10 * math.sin(f.clock * 0.6), 0, 0), FAST, face(f), dt)
	if f.into > 3 then return "dies" end
end
function F.tick(f, dt)
	local r = f.r
	f.clock += dt
	f.into += dt
	r.t += dt
	local was = f.yaw
	local done = DO[f.def.Name](f, dt)
	if done ~= "dies" then done = nil end
	local at = CFrame.new(f.pos) * CFrame.Angles(0, rad(f.yaw), 0)
	r.base.CFrame = at
	-- the same as SaltlineMobs keeps
	r.flow = r.flow:Lerp(at:VectorToObjectSpace(f.vel), 1 - exp(-4 * dt))
	r.turn += (clamp(rad((f.yaw - was + 180) % 360 - 180) / dt, -8, 8) - r.turn) * (1 - exp(-6 * dt))
	r.aim += (((r.busy == "Volley" or r.busy == "Spew") and 1 or 0) - r.aim) * (1 - exp(-5 * dt))
	r.track += ((r.tracked and 1 or 0) - r.track) * (1 - exp(-6 * dt))
	r.stun += ((f.stunned and 1 or 0) - r.stun) * (1 - exp(-5 * dt))
	r.hurt *= exp(-9 * dt)
	r.kick *= exp(-7 * dt)
	return done
end
return F
