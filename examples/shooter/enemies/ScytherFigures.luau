-- What the Scythers on the Animation Floor do, over and over. They only move: nothing here can hurt anyone. Speeds and times are those in Config.
local F = {}
local rad, exp, clamp = math.rad, math.exp, math.clamp
local V = Vector3.new
F.Kind, F.Health, F.Aim = "Scyther", 270, "Body"
F.UP = V(0, 4.4, 0) -- its root above the ground
F.LIST = {
	{ Name = "Idle", at = V(-50, 0, 66) }, { Name = "Threat", at = V(-25, 0, 66) }, { Name = "Slash", at = V(0, 0, 54) }, { Name = "Cleave", at = V(25, 0, 66) }, { Name = "Hit", at = V(50, 0, 66) },
	{ Name = "Run", at = V(-46, 0, 18) }, { Name = "Pounce", at = V(-8, 0, 0) }, { Name = "Hunt", at = V(20, 0, -4) }, { Name = "Stun", at = V(50, 0, 36) }, { Name = "Death", at = V(50, 0, 4) },
}
function F.new(model, def, floorAt, rules)
	local base = model.PrimaryPart
	local home = floorAt + def.at + F.UP
	local r = { base = base, joints = {}, ways = {}, sights = {}, mob = rules.Mobs.Scyther, t = #def.Name * 1.7, seed = #def.Name * 1.3, flow = Vector3.zero, turn = 0, near = true, group = 1, hip = 2.9,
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
local FAST = 11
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
-- the combo: it darts at you with every cut, and turns to you in between. The same numbers as in ScytherMoves
local CUTS, DASH, DART, DASHES = { 0, 0.36, 0.82 }, { 3.6, 3.6, 5.5 }, 0.14, 0.2
local function combo(f, t, you, dt)
	local since, sum = t - f.r.mob.Attacks.Slash.Wind, 0
	for i, at in CUTS do
		local u = clamp((since - at + DART) / DASHES, 0, 1)
		sum += DASH[i] * u * (2 - u)
	end
	if since < -DART then f.gone = 0 end
	local gap = (you - f.pos) * V(1, 0, 1)
	local step = math.min(math.max(0, sum - (f.gone or 0)), math.max(0, gap.Magnitude - 5.5)) -- not through you
	f.gone = sum
	if step < 0.001 then
		local to = math.deg(math.atan2(-gap.X, -gap.Z))
		f.yaw += clamp(((to - f.yaw + 180) % 360 - 180) * (1 - exp(-11 * dt)), -520 * dt, 520 * dt)
	end
	local way = CFrame.Angles(0, rad(f.yaw), 0).LookVector * step
	f.pos += way
	f.vel = way / math.max(dt, 1 / 240)
end
function DO.Slash(f, dt)
	local t = round(f, 5) - 0.9
	-- you step aside a little while it comes
	local you = f.home + V(t > 0 and t < 2.4 and 5 * math.sin(t * 2.6) or 0, 0, 19)
	f.r.goal, f.r.tracked = you, true
	if t > 0 and t < 2.3 then combo(f, t, you, dt) else go(f, f.home, FAST, 180, dt) end
	attack(f, "Slash", t, 1.27)
end
function DO.Cleave(f, dt)
	go(f, f.home, FAST, 180, dt)
	f.r.goal, f.r.tracked, f.r.spot = f.home + V(0, 0, 10), true, f.home + V(0, -F.UP.Y, 9.5)
	attack(f, "Cleave", round(f, 3.4) - 0.9, 0.7)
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
-- jumps from here to there as the server throws it. t: since it began
local function jump(f, t, from, to, dt)
	local a = f.r.mob.Attacks.Pounce
	local gap = (to - from).Magnitude
	local fly = clamp(gap / a.Speed, 0.4, 0.95)
	local u = (t - a.Wind) / fly
	if u < 0 then return go(f, from, FAST, math.deg(math.atan2(-(to - from).X, -(to - from).Z)), dt) end
	local was = f.pos
	if u < 1 then f.pos = from:Lerp(to, u) + V(0, 196.2 / 2 * fly * fly * u * (1 - u), 0) else f.pos = to end
	f.vel = u < 1 and (f.pos - was) / math.max(dt, 1 / 240) or Vector3.zero
	return 0
end
function DO.Pounce(f, dt)
	local t = round(f, 7.2)
	local far = f.home + V(0, 0, 30)
	f.r.goal, f.r.tracked = far, t < 4
	if t < 1 then go(f, f.home, FAST, 180, dt) elseif t < 3.4 then jump(f, t - 1, f.home, far, dt) else go(f, f.home, FAST, (f.pos - f.home).Magnitude < 2 and 180 or nil, dt) end
	attack(f, "Pounce", t - 1, 0.52 + 0.5)
end
function DO.Hunt(f, dt)
	-- all of it: finds you, jumps, cuts, cleaves, goes back
	local t = round(f, 13)
	local you = f.home + V(0, 0, 42)
	local near = you - V(0, 0, 20)
	f.r.goal, f.r.tracked, f.r.spot = you, t > 1 and t < 9, you - V(0, F.UP.Y, 0)
	if t < 2.6 then go(f, f.home, FAST, 180, dt)
	elseif t < 4.6 then jump(f, t - 2.6, f.home, near, dt)
	elseif t < 5 then go(f, near, FAST, 180, dt)
	elseif t < 7.1 then combo(f, t - 5, you, dt)
	elseif t < 9 then go(f, f.pos, FAST, 180, dt)
	else go(f, f.home, FAST, (f.pos - f.home).Magnitude < 2 and 180 or nil, dt) end
	if t < 4.7 then attack(f, "Pounce", t - 2.6, 0.95)
	elseif t < 7 then attack(f, "Slash", t - 5, 1.27)
	else attack(f, "Cleave", t - 7.2, 0.7) end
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
	return done
end
return F
