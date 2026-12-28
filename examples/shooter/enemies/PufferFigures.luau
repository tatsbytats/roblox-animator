-- What the Puffers on the Animation Floor do, over and over. They only move: nothing here can hurt anyone. Speeds and times are those in Config.
local F = {}
local rad, exp, clamp = math.rad, math.exp, math.clamp
local V = Vector3.new
F.Kind, F.Health, F.Aim = "Puffer", 170, "Body"
F.UP = V(0, 8.5, 0) -- how high it hangs
-- It goes mad: only below half its health, and only by chance: once, when it gets there, it is decided. The figure Explode always does, to show it. Then it comes after you. Not in the game yet
F.MAD = { Under = 0.5, Chance = 0.5, Speed = 19, Low = 6.6, Stop = 9, Wind = 1.5, Radius = 15, Pool = 6 }
F.prey = nil -- set by whoever shows it: where you are, or nil
F.LIST = {
	{ Name = "Idle", at = V(-52, 0, 66) }, { Name = "Threat", at = V(-26, 0, 66) }, { Name = "Watch", at = V(0, 0, 66) }, { Name = "Hit", at = V(26, 0, 66) }, { Name = "Weak", at = V(52, 0, 66) },
	{ Name = "Fly", at = V(-40, 0, 14) }, { Name = "Vent", at = V(-4, 0, 14) }, { Name = "Bump", at = V(22, 0, 8) },
	{ Name = "Hunt", at = V(4, 0, -38) }, { Name = "Stun", at = V(52, 0, 34) }, { Name = "Death", at = V(52, 0, -4) },
	{ Name = "Explode", at = V(-46, 0, -60) },
}
function F.new(model, def, floorAt, rules)
	local base = model.PrimaryPart
	local home = floorAt + def.at + F.UP
	local r = { base = base, joints = {}, ways = {}, sights = {}, mob = rules.Mobs.Puffer, t = #def.Name * 1.7, seed = #def.Name * 1.3, flow = Vector3.zero, turn = 0, near = true,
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
	local want = face or flat.Magnitude > 2 and math.deg(math.atan2(-flat.X, -flat.Z)) or f.yaw
	f.yaw += ((want - f.yaw + 180) % 360 - 180) * (1 - exp(-6 * dt))
end
local FAST = 10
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
-- the gas: in, in, in, and out
local function vent(f, t)
	local a = f.r.mob.Attacks.Vent
	act(f, t > 0 and t < a.Wind + 0.6 and "Vent" or nil)
	if t < a.Wind then f.let = nil elseif not f.let and t < a.Wind + 0.6 then f.let, f.cloud = true, { at = f.pos - F.UP + V(0, 2, 0), radius = a.Radius, seconds = a.Pool } end
end
function DO.Vent(f, dt)
	go(f, f.home, FAST, 6, 180, dt)
	f.r.goal, f.r.tracked = f.home - F.UP + V(0, 3, 14), true
	vent(f, round(f, 8.2) - 1.2)
end
-- belly first onto that spot on the ground, and up again to there
local function bump(f, t, spot, home, dt)
	local a = f.r.mob.Attacks.Bump
	if t < 0 then f.fly = nil end
	if not f.fly and t >= 0 then f.fly = clamp((f.pos - spot).Magnitude / a.Speed, 0.25, 1) end
	local lasts = a.Wind + (f.fly or 0) + 0.3
	act(f, t > 0 and t < lasts and "Bump" or nil)
	f.r.spot = spot
	if t > a.Wind and t < lasts then go(f, spot + V(0, a.Low, 0), a.Speed * 1.5, 40, 180, dt) else go(f, home, FAST, 6, 180, dt) end
end
function DO.Bump(f, dt)
	local spot = f.home - F.UP + V(0, 0, 26)
	f.r.goal, f.r.tracked = spot + V(0, 3, 0), true
	bump(f, round(f, 7) - 1.2, spot, f.home, dt)
end
function DO.Hit(f, dt)
	go(f, f.home, FAST, 6, 180, dt)
	round(f, 1.9)
	if not f.fired and f.into > 0.6 then f.fired, f.r.hurt, f.wound = true, 1, "Body" end
end
function DO.Stun(f, dt)
	go(f, f.home, FAST, 6, 180, dt)
	f.stunned = round(f, 6) > 1.6 and f.into < 4.8
end
local ROUTE = { V(14, 0, -16), V(15, 1, 6), V(2, 0, 16), V(-14, 1, 10), V(-15, -1, -8), V(-2, 0, -17) }
function DO.Fly(f, dt)
	local t = round(f, 17)
	if t < 12.5 then -- round and round
		local k = f.step
		go(f, f.home + ROUTE[k], FAST, 6, nil, dt)
		if (f.home + ROUTE[k] - f.pos).Magnitude < 4 then f.step = k % #ROUTE + 1 end
	else -- it drifts from side to side, facing you
		go(f, f.home + V(math.floor((t - 12.5) / 2.2) % 2 == 0 and -9 or 9, 0, 8), FAST, 6, 180, dt)
	end
end
function DO.Hunt(f, dt)
	-- all of it: finds you, comes over, rams, is dizzy, comes closer, lets it out, and home
	local t = round(f, 21)
	local under = f.home - F.UP + V(0, 0, 40)
	f.r.goal, f.r.tracked = under + V(0, 3, 0), t > 1 and t < 16
	if t < 9 then bump(f, t - 4.4, under, t < 2.8 and f.home or f.home + V(0, 0, 14), dt)
	elseif t < 16 then
		go(f, f.home + V(3, 0, 30), FAST, 6, 180, dt)
		vent(f, t - 11.6)
	else
		act(f, nil)
		go(f, f.home, FAST, 6, (f.pos - f.home).Magnitude < 3 and 180 or nil, dt)
	end
end
-- After you, wherever you go; or, when you are too far off, after somebody nobody can see
local function mad(f, dt)
	local m, r = F.MAD, f.r
	f.stunned = false
	f.since = (f.since or 0) + dt
	if f.charging then
		-- it hangs there and swells
		go(f, f.stay, FAST, 9, nil, dt)
		local t = r.t - r.actAt
		if t >= m.Wind then return "booms" end
		return
	end
	local you = F.prey and F.prey()
	if you and ((you - f.home) * V(1, 0, 1)).Magnitude > 85 then you = nil end
	local at = you or f.home - F.UP + V(26 * math.sin(f.since * 0.9), 0, 10 + 7 * f.since)
	r.goal, r.tracked = at + V(0, you and 0.5 or 3, 0), true
	act(f, "Chase")
	local gap = (at - f.pos) * V(1, 0, 1)
	-- never straight: it sways as it comes
	local side = gap.Magnitude > 0.1 and gap.Unit:Cross(Vector3.yAxis) or Vector3.zero
	local to = f.pos + (gap.Magnitude > 0.1 and gap.Unit * math.max(gap.Magnitude - m.Stop + 3, 0) or Vector3.zero) + side * 3 * math.sin(f.since * 3.1)
	go(f, V(to.X, f.home.Y - F.UP.Y + m.Low, to.Z), m.Speed, 6, nil, dt)
	if gap.Magnitude < m.Stop and f.since > 0.7 or f.since > 12 then
		f.charging, f.stay = true, f.pos + f.vel * 0.12
		act(f, "Boom")
	end
end
function DO.Explode(f, dt)
	if f.into > 1.6 then f.mad = true end
	go(f, f.home, FAST, 6, 180, dt)
end
function DO.Death(f, dt)
	go(f, f.home + V(6 * math.sin(f.clock * 1.3), 0, 0), FAST, 6, 180, dt)
	if f.into > 2.4 then return "dies" end
end
function F.tick(f, dt)
	local r = f.r
	f.clock += dt
	f.into += dt
	r.t += dt
	local was = f.yaw
	-- shot down to half: it may go mad, whatever it was doing
	if f.share and f.share < F.MAD.Under and not f.rolled and f.def.Name ~= "Death" then f.rolled, f.mad = true, f.mad or math.random() < F.MAD.Chance end
	local done = (f.mad and mad or DO[f.def.Name])(f, dt)
	if done ~= "dies" and done ~= "booms" then done = nil end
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
