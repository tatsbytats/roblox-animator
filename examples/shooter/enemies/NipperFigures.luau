-- What the Nippers on the Animation Floor do, over and over. They only move: nothing here can hurt anyone. Speeds and times are those in Config.
local F = {}
local rad, exp, clamp = math.rad, math.exp, math.clamp
local V = Vector3.new
F.Kind, F.Health, F.Aim = "Nipper", 45, "Body"
F.UP = V(0, 2.4, 0) -- its root above the ground
F.LIST = {
	{ Name = "Idle", at = V(-42, 0, 62) }, { Name = "Threat", at = V(-21, 0, 62) }, { Name = "Bite", at = V(0, 0, 62) }, { Name = "Hit", at = V(21, 0, 62) }, { Name = "Stun", at = V(42, 0, 62) },
	{ Name = "Run", at = V(-40, 0, 22) }, { Name = "Hunt", at = V(6, 0, 12) }, { Name = "Death", at = V(42, 0, 30) },
}
function F.new(model, def, floorAt, rules)
	local base = model.PrimaryPart
	local home = floorAt + def.at + F.UP
	local r = { base = base, joints = {}, ways = {}, sights = {}, mob = rules.Mobs.Nipper, t = #def.Name * 1.7, seed = #def.Name * 1.3, flow = Vector3.zero, turn = 0, near = true, group = 1, hip = 1.6,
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
function DO.Idle(f, dt) go(f, f.home, 15, 180, dt) end
function DO.Threat(f, dt)
	go(f, f.home, 15, 180, dt)
	local t = round(f, 5.6)
	f.r.goal, f.r.tracked = f.home + V(5 * math.sin(f.clock * 1.3), 1.5, 14), t > 2.2
end
function DO.Bite(f, dt)
	go(f, f.home, 15, 180, dt)
	local t = round(f, 2.2) - 0.7
	f.r.goal, f.r.tracked = f.home + V(0, 0.6, 6), true
	act(f, t > 0 and t < f.r.mob.Attacks.Bite.Wind + 0.25 and "Bite" or nil)
end
function DO.Hit(f, dt)
	go(f, f.home, 15, 180, dt)
	round(f, 1.3)
	if not f.fired and f.into > 0.6 then f.fired, f.r.hurt, f.wound = true, 1, "Head" end
end
function DO.Stun(f, dt)
	go(f, f.home, 15, 180, dt)
	f.stunned = round(f, 5) > 1.4 and f.into < 4
end
local ROUTE = { V(-13, 0, -15), V(12, 0, -13), V(3, 0, 0), V(14, 0, 14), V(-12, 0, 13), V(-4, 0, -2) }
function DO.Run(f, dt)
	-- in bursts, as they do
	if f.wait and f.clock < f.wait then return go(f, f.pos, 0, nil, dt) end
	if go(f, f.home + ROUTE[f.step], 15, nil, dt) < 2.5 then
		f.step = f.step % #ROUTE + 1
		if f.step % 3 == 1 then f.wait = f.clock + 1.1 end
	end
end
function DO.Hunt(f, dt)
	local t = round(f, 8)
	local you = f.home + V(0, 0, 22)
	f.r.goal, f.r.tracked = you + V(0, 0.6, 0), t > 1.2 and t < 6
	if t < 2.5 then go(f, f.home, 15, 180, dt) elseif t < 6 then go(f, you - V(0, 0, 5.2), 15, 180, dt) else go(f, f.home, 15, nil, dt) end
	local a, b = t - 4, t - 5.1
	act(f, (a > 0 and a < 0.67 or b > 0 and b < 0.67) and "Bite" or nil)
end
function DO.Death(f, dt)
	go(f, f.home + V(9 * math.sin(f.clock * 1.2), 0, 0), 12, nil, dt)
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
	return done
end
return F
