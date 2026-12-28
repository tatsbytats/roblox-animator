-- What the Lanterns on the Animation Floor do, over and over. They only move: nothing here can hurt anyone. Speeds and times are those in Config.
local F = {}
local rad, exp, clamp = math.rad, math.exp, math.clamp
local V = Vector3.new
F.Kind, F.Health, F.Aim = "Lantern", 5000, "Body"
F.UP = V(0, 20, 0) -- how high it hangs
F.LIST = {
	{ Name = "Hover", at = V(-90, 0, 62) }, { Name = "Guns", at = V(-32, 0, 62) }, { Name = "Beam", at = V(32, 0, 62) }, { Name = "Charges", at = V(90, 0, 62) },
	{ Name = "Fly", at = V(-78, 0, -8) }, { Name = "Anchors", at = V(-10, 0, -14) }, { Name = "Hurt", at = V(42, 0, -8) }, { Name = "Death", at = V(94, 0, -8) },
}
function F.new(model, def, floorAt, rules)
	local base = model.PrimaryPart
	local home = floorAt + def.at + F.UP
	local r = { base = base, joints = {}, ways = {}, sights = {}, mob = rules.Mobs.Lantern, t = #def.Name * 1.7, seed = #def.Name * 1.3, flow = Vector3.zero, turn = 0, near = true,
		hurt = 0, stun = 0, aim = 0, kick = 0, track = 0, roundAt = -9, actAt = -9, fallen = 0, rounds = 0 }
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			r.joints[d.Parent.Name] = d
			local at = d.C0.Position * V(1, 0, 1)
			if d.Parent.Name:sub(1, 3) == "Arm" and at.Magnitude > 0.1 then r.ways[d.Parent.Name] = at.Unit end
		end
	end
	base.CFrame = CFrame.new(home) * CFrame.Angles(0, math.pi, 0)
	return { r = r, def = def, model = model, home = home, pos = home, vel = Vector3.zero, yaw = 180, clock = 0, into = 0, step = 1, speed = 0, fired = 0 }
end
local function act(f, name)
	if f.r.busy == name then return end
	f.r.busy = name
	if name then f.r.act, f.r.actAt = name, f.r.t end
end
local function round(f, every)
	if f.into > every then f.into -= every f.fired = 0 end
	return f.into
end
-- Flies there as the game's AlignPosition carries it
local function go(f, goal, fast, quick, face, dt)
	local way = (goal - f.pos) * quick
	if way.Magnitude > fast then way = way.Unit * fast end
	f.vel = f.vel:Lerp(way, 1 - exp(-(quick > 20 and 30 or 4) * dt))
	f.pos += f.vel * dt
	local flat = f.vel * V(1, 0, 1)
	local want = face or flat.Magnitude > 2 and math.deg(math.atan2(-flat.X, -flat.Z)) or f.yaw
	f.yaw += clamp(((want - f.yaw + 180) % 360 - 180) * (1 - exp(-3 * dt)), -46 * dt, 46 * dt)
end
local DO = {}
function DO.Hover(f, dt) go(f, f.home, 9, 3, 180, dt) end
local ROUTE = { V(16, 0, -10), V(18, 2, 8), V(0, 0, 16), V(-16, 1, 8), V(-16, -1, -10) }
function DO.Fly(f, dt)
	go(f, f.home + ROUTE[f.step], 9, 3, nil, dt)
	if (f.home + ROUTE[f.step] - f.pos).Magnitude < 5 then f.step = f.step % #ROUTE + 1 end
end
function DO.Guns(f, dt)
	go(f, f.home, 9, 3, 180, dt)
	local a, r = f.r.mob.Attacks.Guns, f.r
	local t = round(f, 7) - 1.2
	local lasts = a.Wind + a.Shots * a.Every
	act(f, t > 0 and t < lasts and "Guns" or nil)
	r.goal, r.tracked = f.home - F.UP + V(9 * math.sin(f.clock * 0.7), 2, 46), t > -0.8 and t < lasts + 1
	f.round = nil
	if t > a.Wind and f.fired < a.Shots and t > a.Wind + f.fired * a.Every then
		f.fired += 1
		r.rounds += 1
		r.kick, r.roundAt = 0.45, r.t
		f.from = f.model:FindFirstChild(r.rounds % 2 == 0 and "GunR" or "GunL"):FindFirstChild("GunMuzzle")
		f.round = r.goal + V(math.random() * 4 - 2, -2, math.random() * 4 - 2)
	end
end
function DO.Beam(f, dt)
	go(f, f.home, 9, 3, 180, dt)
	local r = f.r
	local t = round(f, 6) - 1.2
	local lasts = r.mob.Track + r.mob.Lock
	r.goal, r.tracked = f.home - F.UP + V(6 * math.sin(f.clock * 0.6), 2, 50), t > -0.6 and t < 3.4
	r.aiming, r.from = t > 0 and t < lasts, "Muzzle"
	f.round, f.from, f.thick = nil, f.model:FindFirstChild("Muzzle", true), 1
	if t > lasts and f.fired == 0 then
		f.fired = 1
		r.kick, f.round = 1, r.goal
	end
end
function DO.Charges(f, dt)
	go(f, f.home, 9, 3, 180, dt)
	local a, r = f.r.mob.Attacks.Charges, f.r
	local t = round(f, 5.5) - 1.2
	act(f, t > 0 and t < a.Wind + a.Count * a.Every + 0.4 and "Charges" or nil)
	f.lob, f.from = nil, f.model:FindFirstChild("BombMuzzle", true)
	if t > a.Wind and f.fired < a.Count and t > a.Wind + f.fired * a.Every then
		f.fired += 1
		r.shell, r.roundAt = true, r.t
		local turn, off = math.random() * 6.28, f.fired == 1 and 0 or 5 + 7 * math.random()
		f.lob = { to = f.home - F.UP + V(math.cos(turn) * off, 0, 22 + math.sin(turn) * off), fly = 0.35, fuse = a.Fuse }
	end
end
function DO.Anchors(f, dt)
	local a = f.r.mob.Attacks.Anchors
	local t = round(f, 7.5) - 1.5
	local spot = f.home + V(0, a.Low - F.UP.Y, 24)
	local dive = clamp((f.home - spot).Magnitude / a.Speed, 0.25, 1)
	act(f, t > 0 and t < a.Wind + dive + 0.8 and "Anchors" or nil)
	if t > a.Wind and t < a.Wind + dive + 0.8 then go(f, spot, a.Speed * 1.5, 40, 180, dt) else go(f, f.home, 9, 3, 180, dt) end
end
-- nearly out of health, and hit now and then
function DO.Hurt(f, dt)
	go(f, f.home, 9, 3, 180, dt)
	if not f.weak then
		f.weak = true
		f.model:SetAttribute("Health", 0.12 * F.Health)
	end
	if f.into > 1.1 then f.into = 0 f.r.hurt = 1 end
end
function DO.Death(f, dt)
	go(f, f.home + V(4 * math.sin(f.clock * 0.7), 0, 0), 9, 3, 180, dt)
	if f.into > 3 then return "dies" end
end
function F.tick(f, dt)
	local r = f.r
	f.clock += dt
	f.into += dt
	r.t += dt
	local was = f.yaw
	local done = DO[f.def.Name](f, dt)
	local at = CFrame.new(f.pos) * CFrame.Angles(0, rad(f.yaw), 0)
	r.base.CFrame = at
	-- the same as SaltlineMobs keeps
	r.flow = r.flow:Lerp(at:VectorToObjectSpace(f.vel), 1 - exp(-4 * dt))
	r.turn += (clamp(rad(f.yaw - was) / dt, -8, 8) - r.turn) * (1 - exp(-6 * dt))
	r.aim += (((r.aiming or r.busy == "Guns" or r.busy == "Charges") and 1 or 0) - r.aim) * (1 - exp(-5 * dt))
	r.track += ((r.tracked and 1 or 0) - r.track) * (1 - exp(-6 * dt))
	r.kick *= exp(-7 * dt)
	r.hurt *= exp(-9 * dt)
	return done
end
return F
