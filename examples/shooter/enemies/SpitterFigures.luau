-- What the Spitters on the Animation Floor do, over and over. They only move: nothing here can hurt anyone. Speeds and times are those in Config.
local F = {}
local rad, exp, clamp = math.rad, math.exp, math.clamp
local V = Vector3.new
F.Kind, F.Health, F.Aim = "Spitter", 300, "Body"
F.UP = V(0, 4.1, 0) -- its root above the ground
F.LIST = {
	{ Name = "Idle", at = V(-50, 0, 66) }, { Name = "Threat", at = V(-25, 0, 66) }, { Name = "Bite", at = V(0, 0, 66) }, { Name = "Volley", at = V(25, 0, 42) }, { Name = "Hit", at = V(50, 0, 66) },
	{ Name = "Run", at = V(-46, 0, 18), bumps = { { -13, -8, 6, 0.8, 5, 20 }, { 0, -16, 5, 0.6, 7, -15 }, { 9, -8, 7, 1.1, 4, 35 }, { 8, 8, 5, 0.7, 8, 10 }, { -2, 14, 6, 0.9, 4, -30 }, { -12, 6, 4, 0.5, 7, 0 } } },
	{ Name = "Spray", at = V(-8, 0, 0) }, { Name = "Hunt", at = V(18, 0, -30) }, { Name = "Stun", at = V(50, 0, 34) }, { Name = "Death", at = V(50, 0, 0) },
}
function F.new(model, def, floorAt, rules)
	local base = model.PrimaryPart
	local home = floorAt + def.at + F.UP
	local r = { base = base, joints = {}, ways = {}, sights = {}, mob = rules.Mobs.Spitter, t = #def.Name * 1.7, seed = #def.Name * 1.3, flow = Vector3.zero, turn = 0, near = true, group = 1, hip = 2.6,
		hurt = 0, stun = 0, aim = 0, kick = 0, track = 0, roundAt = -9, actAt = -9, fallen = 0 }
	for _, d in model:GetDescendants() do if d:IsA("Motor6D") then r.joints[d.Parent.Name] = d end end
	base.CFrame = CFrame.new(home) * CFrame.Angles(0, math.pi, 0)
	return { r = r, def = def, model = model, home = home, pos = home, vel = Vector3.zero, yaw = 180, clock = 0, into = 0, step = 1 }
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
-- Runs there as a Humanoid does: at once on speed, turning fast
local function go(f, goal, fast, face, dt)
	local way = (goal - f.pos) * V(1, 0, 1)
	local want = way.Magnitude > 0.3 and way.Unit * math.min(fast, way.Magnitude * 9) or Vector3.zero
	f.vel = f.vel:Lerp(want, 1 - exp(-12 * dt))
	f.pos += f.vel * dt
	local to = face or f.vel.Magnitude > 1.5 and math.deg(math.atan2(-f.vel.X, -f.vel.Z)) or f.yaw
	f.yaw += clamp(((to - f.yaw + 180) % 360 - 180) * (1 - exp(-11 * dt)), -520 * dt, 520 * dt)
	return way.Magnitude
end
local DO = {}
local FAST = 7
function DO.Idle(f, dt) go(f, f.home, FAST, 180, dt) end
function DO.Threat(f, dt)
	go(f, f.home, FAST, 180, dt)
	local t = round(f, 6.6)
	f.r.goal, f.r.tracked = f.home + V(6 * math.sin(f.clock * 1.1), 0, 16), t > 2.4
end
-- winds up, strikes, and is still for as long as the server holds it after that
local function attack(f, name, t, after)
	act(f, t > 0 and t < f.r.mob.Attacks[name].Wind + after and name or nil)
end
function DO.Bite(f, dt)
	go(f, f.home, FAST, 180, dt)
	f.r.goal, f.r.tracked = f.home + V(0, 0, 9), true
	attack(f, "Bite", round(f, 3.2) - 1, 0.45)
end
-- Every shots, each in an arc: the first to there, the others round it
local function volley(f, t, to)
	local a = f.r.mob.Attacks.Volley
	attack(f, "Volley", t, (a.Count - 1) * a.Every + 0.4)
	if t < a.Wind then f.shots = 0 end
	f.lob = nil
	if t >= a.Wind + (f.shots or 0) * a.Every and (f.shots or 0) < a.Count then
		f.shots = (f.shots or 0) + 1
		f.r.kick = 1
		local turn = f.clock * 7 + f.shots * 2.6
		f.lob = { to = to + (f.shots > 1 and V(7 * math.sin(turn), 0, 5 * math.cos(turn)) or V(0, 0, 0)), fly = math.max(0.35, (to - f.pos).Magnitude / a.Speed), high = 2 + (to - f.pos).Magnitude * 0.16, goo = true, size = 1.55, wide = a.Radius, pool = a.Pool }
	end
end
function DO.Volley(f, dt)
	go(f, f.home, FAST, 180, dt)
	local to = f.home + V(0, -F.UP.Y, 34)
	f.r.goal, f.r.tracked = to + V(0, 3, 0), true
	volley(f, round(f, 4.6) - 1, to)
end
-- a stream that starts beside you and runs after you. f.stream = { to }: no to yet, it drools
local function spray(f, t, to)
	local a = f.r.mob.Attacks.Spray
	attack(f, "Spray", t, a.Time + 0.4)
	local u = (t - a.Wind) / a.Time
	f.stream = nil
	if t > 0 and u < 1 then
		f.stream = {}
		if u >= 0 then
			f.stream.to = to + V(9 * math.cos(u * 4.6) * (1 - 0.35 * u), 0, 2 * math.sin(u * 7))
			f.r.goal = f.stream.to
		end
	end
end
function DO.Spray(f, dt)
	go(f, f.home, FAST, 180, dt)
	local to = f.home + V(0, -F.UP.Y, 27)
	f.r.goal, f.r.tracked = to + V(0, 3, 0), true
	spray(f, round(f, 4.6) - 1, to)
end
function DO.Hit(f, dt)
	go(f, f.home, FAST, 180, dt)
	round(f, 1.6)
	if not f.fired and f.into > 0.6 then f.fired, f.r.hurt, f.wound = true, 1, "Head" end
end
function DO.Stun(f, dt)
	go(f, f.home, FAST, 180, dt)
	f.stunned = round(f, 6) > 1.6 and f.into < 4.8
end
local ROUTE = { V(-13, 0, -17), V(13, 0, -14), V(4, 0, 0), V(14, 0, 15), V(-13, 0, 15) }
function DO.Run(f, dt)
	if go(f, f.home + ROUTE[f.step], FAST, nil, dt) < 3 then f.step = f.step % #ROUTE + 1 end
end
function DO.Hunt(f, dt)
	-- all of it: finds you, a volley, comes closer, sprays, comes at you, bites, and back
	local t = round(f, 19)
	local you = f.home + V(0, 0, 46)
	f.r.goal, f.r.tracked = you, t > 0.8 and t < 13.6
	local near = t < 4.8 and f.home or t < 9.2 and you - V(0, 0, 30) or you - V(0, 0, 8.5)
	if t < 13.8 then go(f, near, 11, 180, dt)
	else go(f, f.home, 11, (f.pos - f.home).Magnitude < 2 and 180 or nil, dt) end
	local under = you - V(0, F.UP.Y, 0)
	if t < 4.8 then volley(f, t - 2.6, under)
	elseif t < 9.2 then spray(f, t - 6.3, under)
	else
		f.stream = nil
		attack(f, "Bite", t - 11.8, 0.45)
	end
end
function DO.Death(f, dt)
	go(f, f.home + V(7 * math.sin(f.clock), 0, 0), FAST, nil, dt)
	if f.into > 2.6 then return "dies" end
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
	r.track += ((r.tracked and 1 or 0) - r.track) * (1 - exp(-6 * dt))
	r.stun += ((f.stunned and 1 or 0) - r.stun) * (1 - exp(-5 * dt))
	r.hurt *= exp(-9 * dt)
	r.kick *= exp(-7 * dt)
	return done
end
return F
