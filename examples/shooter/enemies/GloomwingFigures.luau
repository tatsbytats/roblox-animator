-- What the Gloomwings on the Animation Floor do, over and over. They only move: nothing here can hurt anyone. Speeds and times are those in Config.
local F = {}
local rad, exp, clamp = math.rad, math.exp, math.clamp
local V = Vector3.new
F.Kind, F.Health, F.Aim = "Gloomwing", 900, "Body" -- (in the game it has 5000)
F.UP = V(0, 21, 0) -- how high it hangs. up: another height, to see it from closer by
F.LIST = {
	{ Name = "Idle", at = V(-95, 0, 62), up = 13 }, { Name = "Threat", at = V(-57, 0, 62), up = 15 }, { Name = "Watch", at = V(-19, 0, 62), up = 15 },
	{ Name = "Hit", at = V(19, 0, 62), up = 13 }, { Name = "Weak", at = V(57, 0, 62), up = 16 }, { Name = "Stun", at = V(95, 0, 62), up = 17 },
	{ Name = "Breath", at = V(-38, 0, -8) }, { Name = "Volley", at = V(4, 0, -8) }, { Name = "Blades", at = V(46, 0, -8) }, { Name = "Death", at = V(98, 0, -8) },
	{ Name = "Fly", at = V(-94, 0, -14) }, { Name = "Hunt", at = V(20, 0, -96) },
}
function F.new(model, def, floorAt, rules)
	local base = model.PrimaryPart
	local ground = floorAt + def.at
	local home = ground + (def.up and V(0, def.up, 0) or F.UP)
	local r = { base = base, joints = {}, ways = {}, sights = {}, mob = rules.Mobs.Gloomwing, t = #def.Name * 1.7, seed = #def.Name * 1.3, flow = Vector3.zero, turn = 0, near = true,
		hurt = 0, stun = 0, aim = 0, kick = 0, track = 0, roundAt = -9, actAt = -9, fallen = 0, frail = def.Name == "Weak" and 1 or nil }
	for _, d in model:GetDescendants() do if d:IsA("Motor6D") then r.joints[d.Parent.Name] = d end end
	base.CFrame = CFrame.new(home) * CFrame.Angles(0, math.pi, 0)
	return { r = r, def = def, model = model, home = home, ground = ground, pos = home, vel = Vector3.zero, yaw = 180, clock = 0, into = 0, step = 1, speed = 0, thick = 1.3 }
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
	f.vel = f.vel:Lerp(way, 1 - exp(-(quick > 20 and 30 or 4) * dt))
	f.pos += f.vel * dt
	local flat = f.vel * V(1, 0, 1)
	local want = face or flat.Magnitude > 3 and math.deg(math.atan2(-flat.X, -flat.Z)) or f.yaw
	f.yaw += ((want - f.yaw + 180) % 360 - 180) * (1 - exp(-(face and 4 or 1.6) * dt))
end
local FAST = 13
local DO = {}
function DO.Idle(f, dt) go(f, f.home, FAST, 6, 180, dt) end
DO.Weak = DO.Idle
function DO.Threat(f, dt)
	go(f, f.home, FAST, 6, 180, dt)
	local t = round(f, 8)
	f.r.goal, f.r.tracked = f.ground + V(6 * math.sin(f.clock * 1.1), 3, 30), t > 2 and t < 7
	if t > 7.9 then f.r.rearAt = nil end
end
function DO.Watch(f, dt) -- you walk about under it
	go(f, f.home, FAST, 6, 180 + 24 * math.sin(f.clock * 0.6), dt)
	f.r.goal, f.r.tracked = f.ground + V(20 * math.sin(f.clock * 0.6), 3, 26), true
end
-- Every shots, each in an arc: the first to there, the others all round it
local function volley(f, t, to)
	local a = f.r.mob.Attacks.Volley
	act(f, t > 0 and t < a.Wind + (a.Count - 1) * a.Every + 0.4 and "Volley" or nil)
	if t < a.Wind then f.shots = 0 end
	f.lob = nil
	if t >= a.Wind + (f.shots or 0) * a.Every and (f.shots or 0) < a.Count then
		f.shots = (f.shots or 0) + 1
		f.r.kick = 1
		local turn = f.clock * 7 + f.shots * 2.4
		local spot = to + (f.shots > 1 and V(13 * math.sin(turn), 0, 11 * math.cos(turn)) or V(0, 0, 0))
		f.r.goal = spot
		f.lob = { to = spot, fly = math.max(0.35, (spot - f.pos).Magnitude / a.Speed), high = 2 + (spot - f.pos).Magnitude * 0.16, goo = true, size = 1.35, wide = a.Radius, pool = a.Pool }
	end
end
function DO.Volley(f, dt)
	go(f, f.home, FAST, 6, 180, dt)
	local to = f.ground + V(0, 0, 36)
	f.r.goal, f.r.tracked = to + V(0, 3, 0), true
	volley(f, round(f, 6) - 1.4, to)
end
-- a stream that starts beside you and runs after you. f.stream = { to }: no to yet, it drools
local function breath(f, t, to)
	local a = f.r.mob.Attacks.Breath
	act(f, t > 0 and t < a.Wind + a.Time + 0.4 and "Breath" or nil)
	local u = (t - a.Wind) / a.Time
	f.stream = nil
	if t > 0 and u < 1 then
		f.stream = {}
		if u >= 0 then
			f.stream.to = to + V(12 * math.cos(u * 4.6) * (1 - 0.35 * u), 0, 3 * math.sin(u * 7))
			f.r.goal = f.stream.to
		end
	end
end
function DO.Breath(f, dt)
	go(f, f.home, FAST, 6, 180, dt)
	local to = f.ground + V(0, 0, 36)
	f.r.goal, f.r.tracked = to + V(0, 3, 0), true
	breath(f, round(f, 6.4) - 1.2, to)
end
-- down on that spot on the ground, and up again to there
local function blades(f, t, spot, home, dt)
	local a = f.r.mob.Attacks.Blades
	if t < 0 then f.fly = nil end
	if not f.fly and t >= 0 then f.fly = clamp((f.pos - spot).Magnitude / a.Speed, 0.25, 1) end
	local lasts = a.Wind + (f.fly or 0) + 0.8
	act(f, t > 0 and t < lasts and "Blades" or nil)
	f.r.spot = spot
	if t > a.Wind and t < lasts then go(f, spot + V(0, a.Low, 0), a.Speed * 1.5, 40, 180, dt) else go(f, home, FAST, 6, 180, dt) end
end
function DO.Blades(f, dt)
	local spot = f.ground + V(0, 0, 32)
	f.r.goal, f.r.tracked = spot + V(0, 3, 0), true
	blades(f, round(f, 8.6) - 1.4, spot, f.home, dt)
end
function DO.Hit(f, dt)
	go(f, f.home, FAST, 6, 180, dt)
	round(f, 2.4)
	if f.into < 0.1 then f.count = 0 end
	if f.into > 0.6 + 0.2 * (f.count or 0) and (f.count or 0) < 4 then f.count = (f.count or 0) + 1 f.r.hurt, f.wound = 1, f.count % 2 == 1 and "Head" or "Body" end
end
function DO.Stun(f, dt)
	go(f, f.home, FAST, 6, 180, dt)
	f.stunned = round(f, 7.5) > 1.8 and f.into < 5.6
end
local ROUTE = { V(20, 0, -22), V(24, 3, 8), V(4, -1, 26), V(-20, 1, 18), V(-24, -2, -10), V(-4, 0, -28) }
function DO.Fly(f, dt)
	local k = f.step
	go(f, f.home + ROUTE[k], FAST, 6, nil, dt)
	if ((f.home + ROUTE[k] - f.pos) * V(1, 0, 1)).Magnitude < 11 then f.step = k % #ROUTE + 1 end
end
function DO.Hunt(f, dt)
	-- all of it: finds you, breathes, another spot, comes down, up again, six more, and home
	local t = round(f, 26)
	local under = f.ground + V(0, 0, 46)
	f.r.goal, f.r.tracked = under + V(0, 3, 0), t > 1 and t < 22
	if t < 8 then
		go(f, f.home, FAST, 6, 180, dt)
		breath(f, t - 3.8, under)
	elseif t < 16.4 then
		f.stream = nil
		blades(f, t - 10, under, f.home + V(-14, 0, 14), dt)
	elseif t < 21 then
		go(f, f.home + V(14, 0, 6), FAST, 6, 180, dt)
		volley(f, t - 17.8, under)
	else
		f.lob = nil
		go(f, f.home, FAST, 6, (f.pos - f.home).Magnitude < 4 and 180 or nil, dt)
	end
end
function DO.Death(f, dt)
	go(f, f.home + V(6 * math.sin(f.clock * 1.1), 0, 0), FAST, 6, 180, dt)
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
	r.aim += (((r.busy == "Volley" or r.busy == "Breath") and 1 or 0) - r.aim) * (1 - exp(-5 * dt))
	r.track += ((r.tracked and 1 or 0) - r.track) * (1 - exp(-6 * dt))
	r.stun += ((f.stunned and 1 or 0) - r.stun) * (1 - exp(-5 * dt))
	r.hurt *= exp(-9 * dt)
	r.kick *= exp(-7 * dt)
	return done
end
return F
