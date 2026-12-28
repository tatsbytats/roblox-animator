-- What the Buzzers on the Animation Floor do, over and over. They only move: nothing here can hurt anyone. Speeds and times are those in Config.
local F = {}
local rad, exp, clamp = math.rad, math.exp, math.clamp
local V = Vector3.new
F.Kind, F.Health, F.Aim = "Buzzer", 60, "Body"
F.UP = V(0, 10, 0) -- how high it hangs
F.LIST = {
	{ Name = "Idle", at = V(-50, 0, 66) }, { Name = "Threat", at = V(-25, 0, 66) }, { Name = "Watch", at = V(0, 0, 66) }, { Name = "Hit", at = V(25, 0, 66) }, { Name = "Weak", at = V(50, 0, 66) },
	{ Name = "Fly", at = V(-40, 0, 14) }, { Name = "Squirt", at = V(-4, 0, 14) }, { Name = "Sting", at = V(20, 0, 14) },
	{ Name = "Hunt", at = V(4, 0, -34) }, { Name = "Stun", at = V(50, 0, 34) }, { Name = "Death", at = V(50, 0, 0) },
}
function F.new(model, def, floorAt, rules)
	local base = model.PrimaryPart
	local home = floorAt + def.at + F.UP
	local r = { base = base, joints = {}, ways = {}, sights = {}, mob = rules.Mobs.Buzzer, t = #def.Name * 1.7, seed = #def.Name * 1.3, flow = Vector3.zero, turn = 0, near = true,
		hurt = 0, stun = 0, aim = 0, kick = 0, track = 0, roundAt = -9, actAt = -9, fallen = 0, frail = def.Name == "Weak" and 1 or nil }
	for _, d in model:GetDescendants() do if d:IsA("Motor6D") then r.joints[d.Parent.Name] = d end end
	base.CFrame = CFrame.new(home) * CFrame.Angles(0, math.pi, 0)
	return { r = r, def = def, model = model, home = home, pos = home, vel = Vector3.zero, yaw = 180, clock = 0, into = 0, step = 1, speed = 0 }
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
-- Flies there as the game's AlignPosition carries it. face: a yaw to keep, or nil: where it goes
local function go(f, goal, fast, quick, face, dt)
	local way = (goal - f.pos) * quick
	if way.Magnitude > fast then way = way.Unit * fast end
	f.vel = f.vel:Lerp(way, 1 - exp(-(quick > 20 and 30 or 7) * dt))
	f.pos += f.vel * dt
	local flat = f.vel * V(1, 0, 1)
	local want = face or flat.Magnitude > 3 and math.deg(math.atan2(-flat.X, -flat.Z)) or f.yaw
	f.yaw += ((want - f.yaw + 180) % 360 - 180) * (1 - exp(-7 * dt))
end
local FAST = 19
local DO = {}
function DO.Idle(f, dt) go(f, f.home, FAST, 6, 180, dt) end
DO.Weak = DO.Idle
function DO.Threat(f, dt)
	go(f, f.home, FAST, 6, 180, dt)
	local t = round(f, 7.4)
	f.r.goal, f.r.tracked = f.home - F.UP + V(6 * math.sin(f.clock * 1.1), 3, 24), t > 2 and t < 6.4
	if t > 7.3 then f.r.rearAt = nil end
end
function DO.Watch(f, dt) -- you walk about under it
	go(f, f.home, FAST, 6, 180 + 26 * math.sin(f.clock * 0.7), dt)
	f.r.goal, f.r.tracked = f.home - F.UP + V(16 * math.sin(f.clock * 0.7), 3, 22), true
end
-- Every shots, each in an arc: the first to there, the others round it
local function squirt(f, t, to)
	local a = f.r.mob.Attacks.Squirt
	act(f, t > 0 and t < a.Wind + (a.Count - 1) * a.Every + 0.4 and "Squirt" or nil)
	if t < a.Wind then f.shots = 0 end
	f.lob = nil
	if t >= a.Wind + (f.shots or 0) * a.Every and (f.shots or 0) < a.Count then
		f.shots = (f.shots or 0) + 1
		f.r.kick = 1
		local turn = f.clock * 7 + f.shots * 2.6
		f.lob = { to = to + (f.shots > 1 and V(4 * math.sin(turn), 0, 3.4 * math.cos(turn)) or V(0, 0, 0)), fly = math.max(0.35, (to - f.pos).Magnitude / a.Speed), high = 2 + (to - f.pos).Magnitude * 0.16, goo = true, size = 0.82, wide = a.Radius }
	end
end
function DO.Squirt(f, dt)
	go(f, f.home, FAST, 6, 180, dt)
	local to = f.home - F.UP + V(0, 0, 32)
	f.r.goal, f.r.tracked = to + V(0, 3, 0), true
	squirt(f, round(f, 4.4) - 1.2, to)
end
-- down on that spot on the ground, and up again to there
local function sting(f, t, spot, home, dt)
	local a = f.r.mob.Attacks.Sting
	if t < 0 then f.fly = nil end
	if not f.fly and t >= 0 then f.fly = clamp((f.pos - spot).Magnitude / a.Speed, 0.25, 1) end
	local lasts = a.Wind + (f.fly or 0) + 0.3
	act(f, t > 0 and t < lasts and "Sting" or nil)
	f.r.spot = spot
	if t > a.Wind and t < lasts then go(f, spot + V(0, a.Low, 0), a.Speed * 1.5, 40, 180, dt) else go(f, home, FAST, 6, 180, dt) end
end
function DO.Sting(f, dt)
	local spot = f.home - F.UP + V(0, 0, 24)
	f.r.goal, f.r.tracked = spot + V(0, 3, 0), true
	sting(f, round(f, 5) - 1.2, spot, f.home, dt)
end
function DO.Hit(f, dt)
	go(f, f.home, FAST, 6, 180, dt)
	round(f, 1.7)
	if not f.fired and f.into > 0.6 then f.fired, f.r.hurt, f.wound = true, 1, "Head" end
end
function DO.Stun(f, dt)
	go(f, f.home, FAST, 6, 180, dt)
	f.stunned = round(f, 6) > 1.6 and f.into < 4.8
end
local ROUTE = { V(15, 0, -20), V(17, 2, 6), V(2, 0, 18), V(-15, 1, 12), V(-17, -1, -10), V(-2, 0, -20) }
function DO.Fly(f, dt)
	local t = round(f, 12)
	if t < 8 then -- round and round
		local k = f.step
		go(f, f.home + ROUTE[k], FAST, 6, nil, dt)
		if (f.home + ROUTE[k] - f.pos).Magnitude < 6 then f.step = k % #ROUTE + 1 end
	else -- it darts from side to side, facing you
		go(f, f.home + V(math.floor((t - 8) / 1.3) % 2 == 0 and -13 or 13, 0, 10), FAST, 6, 180, dt)
	end
end
function DO.Hunt(f, dt)
	-- all of it: finds you, a squirt, another spot, stings, up again, another squirt, and home
	local t = round(f, 18)
	local under = f.home - F.UP + V(0, 0, 44)
	f.r.goal, f.r.tracked = under + V(0, 3, 0), t > 1 and t < 15
	if t < 5.4 then go(f, f.home, FAST, 6, 180, dt) squirt(f, t - 2.8, under)
	elseif t < 12 then
		f.lob = nil
		sting(f, t - 7.6, under, f.home + V(-15, 1, 18), dt)
	elseif t < 15.2 then go(f, f.home + V(13, 0, 6), FAST, 6, 180, dt) squirt(f, t - 13.2, under)
	else
		f.lob = nil
		go(f, f.home, FAST, 6, (f.pos - f.home).Magnitude < 3 and 180 or nil, dt)
	end
end
function DO.Death(f, dt)
	go(f, f.home + V(9 * math.sin(f.clock * 1.5), 0, 0), FAST, 6, 180, dt)
	if f.into > 2.4 then return "dies" end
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
	r.aim += ((r.busy == "Squirt" and 1 or 0) - r.aim) * (1 - exp(-5 * dt))
	r.track += ((r.tracked and 1 or 0) - r.track) * (1 - exp(-6 * dt))
	r.stun += ((f.stunned and 1 or 0) - r.stun) * (1 - exp(-5 * dt))
	r.hurt *= exp(-9 * dt)
	r.kick *= exp(-7 * dt)
	return done
end
return F
