-- What the Ramhorns on the Animation Floor do, over and over. They only move: nothing here can hurt anyone. Speeds and times are those in Config.
local F = {}
local rad, exp, clamp = math.rad, math.exp, math.clamp
local V = Vector3.new
F.Kind, F.Health, F.Aim = "Ramhorn", 700, "Body"
F.UP = V(0, 5.2, 0) -- its root above the ground
F.LIST = {
	{ Name = "Idle", at = V(-64, 0, 66) }, { Name = "Threat", at = V(-32, 0, 66) }, { Name = "Toss", at = V(0, 0, 66) }, { Name = "Stomp", at = V(32, 0, 66) }, { Name = "Hit", at = V(64, 0, 66) }, { Name = "Watch", at = V(98, 0, 66) }, { Name = "Weak", at = V(98, 0, 20) },
	{ Name = "Run", at = V(-50, 0, 18), bumps = { { -15, -9, 6, 0.8, 5, 20 }, { 0, -18, 5, 0.6, 7, -15 }, { 11, -9, 7, 1.1, 4, 35 }, { 9, 9, 5, 0.7, 8, 10 }, { -2, 16, 6, 0.9, 4, -30 }, { -14, 7, 4, 0.5, 7, 0 } } },
	{ Name = "Death", at = V(4, 0, 22) }, { Name = "Stun", at = V(48, 0, 26) },
	{ Name = "Charge", at = V(-40, 0, -28), way = -90 }, { Name = "Crash", at = V(-40, 0, -58), way = -90, wall = 62 }, { Name = "Hunt", at = V(80, 0, -75) },
}
function F.new(model, def, floorAt, rules)
	local base = model.PrimaryPart
	local home = floorAt + def.at + F.UP
	local r = { base = base, joints = {}, ways = {}, sights = {}, mob = rules.Mobs.Ramhorn, t = #def.Name * 1.7, seed = #def.Name * 1.3, flow = Vector3.zero, turn = 0, near = true, group = 1, hip = 3,
		hurt = 0, stun = 0, aim = 0, kick = 0, track = 0, roundAt = -9, actAt = -9, fallen = 0 }
	for _, d in model:GetDescendants() do if d:IsA("Motor6D") then r.joints[d.Parent.Name] = d end end
	local yaw = def.way or 180
	base.CFrame = CFrame.new(home) * CFrame.Angles(0, rad(yaw), 0)
	return { r = r, def = def, model = model, home = home, pos = home, vel = Vector3.zero, yaw = yaw, clock = 0, into = 0, step = 1 }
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
-- it sees you walk to and fro, and does nothing yet
function DO.Watch(f, dt)
	go(f, f.home, FAST, 180, dt)
	f.r.goal, f.r.tracked = f.home + V(26 * math.sin(f.clock * 0.55), -1, 22 + 5 * math.sin(f.clock * 0.9)), true
end
-- nearly out of health: a few steps, a rest, and back
function DO.Weak(f, dt)
	f.r.frail = 1
	local t = round(f, 12)
	go(f, f.home + V((t > 3 and t < 9) and 9 or -9, 0, 0), 4.5, nil, dt)
end
function DO.Threat(f, dt)
	go(f, f.home, FAST, 180, dt)
	local t = round(f, 7)
	f.r.goal, f.r.tracked = f.home + V(6 * math.sin(f.clock * 1.1), 0, 18), t > 2.4
end
-- winds up, strikes, and is still for as long as the server holds it after that
local function attack(f, name, t, after)
	act(f, t > 0 and t < f.r.mob.Attacks[name].Wind + after and name or nil)
end
function DO.Toss(f, dt)
	go(f, f.home, FAST, 180, dt)
	f.r.goal, f.r.tracked = f.home + V(0, 0, 13), true
	attack(f, "Toss", round(f, 3.2) - 1, 0.45)
end
function DO.Stomp(f, dt)
	go(f, f.home, FAST, 180, dt)
	f.r.goal, f.r.tracked = f.home + V(0, 0, 11), true
	attack(f, "Stomp", round(f, 3.8) - 1, 0.7)
end
-- One way, a turn, and back again. It stops where its time is up, as in the game
function DO.Charge(f, dt)
	local a = f.r.mob.Attacks.Charge
	local side = f.back and -1 or 1
	local from, to = f.home + V(f.back and 76 or 0, 0, 0), f.home + V(f.back and 0 or 76, 0, 0)
	local t = f.into - 1.2
	f.r.goal, f.r.tracked = to + V(18 * side, 0, 0), true
	if t < a.Wind then
		go(f, from, 14, -90 * side, dt)
		act(f, t > 0 and "Charge" or nil)
		f.stopAt = nil
	else
		local far = (f.pos - from).Magnitude
		if not f.stopAt and far < 72 then
			go(f, f.pos + V(20 * side, 0, 0), a.Speed, -90 * side, dt)
		else
			f.stopAt = f.stopAt or t
			go(f, f.pos, 0, -90 * side, dt)
			if t > f.stopAt + 0.5 then act(f, nil) end
			if t > f.stopAt + 1.1 then f.back, f.into = not f.back, 0 end
		end
	end
end
-- Into the wall: dazed, and then it walks back
function DO.Crash(f, dt)
	local a = f.r.mob.Attacks.Charge
	local t = f.into - 1.2
	local nose = f.home.X + f.def.wall - 2.5 - 13 -- its horn is that far ahead of its root
	f.r.goal, f.r.tracked = f.home + V(90, 0, 0), not f.dazed and not f.walks
	if f.walks then
		if go(f, f.home, 13, f.pos.X - f.home.X < 3 and -90 or nil, dt) < 0.6 and math.abs((f.yaw + 90 + 180) % 360 - 180) < 6 then f.walks, f.into = nil, 0 end
	elseif f.dazed then
		f.vel = Vector3.zero
		f.stunned = t < f.dazed + a.Daze
		if t > f.dazed + a.Daze + 0.6 then f.dazed, f.walks = nil, true end
	elseif t < a.Wind then
		go(f, f.home, FAST, -90, dt)
		act(f, t > 0 and "Charge" or nil)
	else
		go(f, f.pos + V(20, 0, 0), a.Speed, -90, dt)
		if f.pos.X >= nose then
			f.pos, f.vel, f.dazed, f.stunned = V(nose, f.pos.Y, f.pos.Z), Vector3.zero, t, true
			act(f, nil)
		end
	end
end
function DO.Hit(f, dt)
	go(f, f.home, FAST, 180, dt)
	round(f, 1.6)
	if not f.fired and f.into > 0.6 then f.fired, f.r.hurt, f.wound = true, 1, "Head" end
end
function DO.Stun(f, dt)
	go(f, f.home, FAST, 180, dt)
	f.stunned = round(f, 6) > 1.6 and f.into < 4.6
end
local ROUTE = { V(-15, 0, -19), V(15, 0, -16), V(5, 0, 0), V(16, 0, 17), V(-15, 0, 17) }
function DO.Run(f, dt)
	if go(f, f.home + ROUTE[f.step], FAST, nil, dt) < 3 then f.step = f.step % #ROUTE + 1 end
end
-- all of it: finds you, comes at you, runs past, turns, tosses you, stomps, and goes home
function DO.Hunt(f, dt)
	local a = f.r.mob.Attacks
	local t = round(f, 21)
	local you = f.home + V(0, 0, 58)
	f.r.goal, f.r.tracked = you, t > 0.8 and t < 13.6
	if t < 3 then go(f, f.home, FAST, 180, dt) act(f, nil)
	elseif t < 3 + a.Charge.Wind then go(f, f.home, FAST, 180, dt) act(f, "Charge")
	elseif t < 7 then
		local over = f.pos.Z > you.Z + 14
		f.stopAt = over and (f.stopAt or t) or nil
		go(f, over and f.pos or f.pos + V(0, 0, 20), over and 0 or a.Charge.Speed, 180, dt)
		act(f, (not over or t < f.stopAt + 0.5) and "Charge" or nil)
		if over then f.r.goal = nil end
	elseif t < 13.8 then
		local close = you + V(0, 0, 12.5)
		go(f, close, FAST, 0, dt)
		if t < 11 then attack(f, "Toss", t - 9, 0.45) else attack(f, "Stomp", t - 11.6, 0.7) end
	else
		act(f, nil)
		go(f, f.home, 13, (f.pos - f.home).Magnitude < 2 and 180 or nil, dt)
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
