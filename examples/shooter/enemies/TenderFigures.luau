-- What the Tenders on the Animation Floor do, over and over. They only move: nothing here can hurt anyone. Speeds and times are those in Config.
local F = {}
local rad, exp, clamp = math.rad, math.exp, math.clamp
local V = Vector3.new
F.Kind, F.Health, F.Aim = "Tender", 90, "Body"
F.UP = V(0, 9, 0) -- how high it hangs
F.LIST = {
	{ Name = "Hover", at = V(-84, 0, 62) }, { Name = "Repair", at = V(-46, 0, 52) }, { Name = "Swat", at = V(0, 0, 40) },
	{ Name = "Hit", at = V(42, 0, 62) }, { Name = "Stun", at = V(84, 0, 62) }, { Name = "Fly", at = V(-50, 0, 0) }, { Name = "Death", at = V(40, 0, 0) },
}
-- a plain block of metal in place of the boss it mends
local function patient(model, at)
	local home = model.Parent or model
	local p = home:FindFirstChild("Patient")
	if not p then
		p = Instance.new("Model")
		p.Name = "Patient"
		local b = Instance.new("Part")
		b.Name, b.Size, b.Material, b.Color, b.Anchored = "Body", V(12, 12, 8), Enum.Material.Metal, Color3.fromRGB(88, 98, 108), true
		b.CanTouch, b.CFrame, b.Parent = false, CFrame.new(at), p
		p.PrimaryPart, p.Parent = b, home
	end
	local v = model:FindFirstChild("Mending") or Instance.new("ObjectValue")
	v.Name, v.Value, v.Parent = "Mending", p, model
end
function F.new(model, def, floorAt, rules)
	local base = model.PrimaryPart
	local home = floorAt + def.at + F.UP
	local r = { base = base, joints = {}, ways = {}, sights = {}, mob = rules.Mobs.Tender, t = #def.Name * 1.7, seed = #def.Name * 1.3, spin = 0, flow = Vector3.zero, turn = 0, near = true,
		hurt = 0, stun = 0, aim = 0, kick = 0, track = 0, roundAt = -9, actAt = -9, fallen = 0 }
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			r.joints[d.Parent.Name] = d
			local at = d.C0.Position * V(1, 0, 1)
			if d.Parent.Name:sub(1, 3) == "Arm" and at.Magnitude > 0.1 then r.ways[d.Parent.Name] = at.Unit end
		end
	end
	base.CFrame = CFrame.new(home) * CFrame.Angles(0, math.pi, 0)
	if def.Name == "Repair" then patient(model, home + V(0, -3, 15)) end
	return { r = r, def = def, model = model, home = home, pos = home, vel = Vector3.zero, yaw = 180, clock = 0, into = 0, step = 1, speed = 0, rounds = 0 }
end
local function act(f, name)
	if f.r.busy == name then return end
	f.r.busy = name
	if name then f.r.act, f.r.actAt = name, f.r.t end
end
local function round(f, every)
	if f.into > every then f.into -= every f.rounds += 1 f.fired = 0 end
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
	f.yaw += ((want - f.yaw + 180) % 360 - 180) * (1 - exp(-5 * dt))
end
local DO = {}
function DO.Hover(f, dt) go(f, f.home, 17, 6, 180, dt) end
local ROUTE = { V(26, 0, -14), V(34, 2, 8), V(4, 0, 22), V(-30, 1, 16), V(-36, -1, -10), V(-4, 0, -18) }
function DO.Fly(f, dt)
	local t = round(f, 12)
	if t < 8 then -- round and round
		local k = f.step
		go(f, f.home + ROUTE[k], 17, 6, nil, dt)
		if (f.home + ROUTE[k] - f.pos).Magnitude < 7 then f.step = k % #ROUTE + 1 end
	else -- it darts from side to side, facing you
		go(f, f.home + V(math.floor((t - 8) / 1.3) % 2 == 0 and -20 or 20, 0, 10), 26, 6, 180, dt)
	end
end
-- from one side of its work to the other
local SPOTS = { V(-4, 1, 0), V(3, -2, 1), V(5, 2, 0), V(-2, -1, -1) }
function DO.Repair(f, dt)
	if f.into > 6 then f.into = 0 f.step = f.step % #SPOTS + 1 end
	go(f, f.home + SPOTS[f.step], 10, 3, 180, dt)
end
function DO.Swat(f, dt)
	local a = f.r.mob.Attacks.Swat
	local t = round(f, 5) - 1.2
	local spot = f.home + V(0, a.Low - 9, 34)
	local dive = clamp((f.home - spot).Magnitude / a.Speed, 0.25, 1)
	act(f, t > 0 and t < a.Wind + dive + 0.3 and "Swat" or nil)
	if t > a.Wind and t < a.Wind + dive + 0.3 then go(f, spot, a.Speed * 1.5, 40, 180, dt) else go(f, f.home, 17, 6, 180, dt) end
end
function DO.Hit(f, dt)
	go(f, f.home, 17, 6, 180, dt)
	if f.into > 1.3 then f.into = 0 f.r.hurt = 1 end
end
function DO.Stun(f, dt)
	local t = round(f, 6)
	f.stunned = t > 1.5 and t < 4.3
	go(f, f.home, 17, 6, 180, dt)
end
function DO.Death(f, dt)
	go(f, f.home + V(18 * math.sin(f.clock * 1.4), 0, 0), 17, 6, 180, dt)
	if f.into > 2.2 then return "dies" end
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
	r.aim += ((r.busy == "Swat" and 1 or 0) - r.aim) * (1 - exp(-5 * dt))
	r.track += ((r.tracked and 1 or 0) - r.track) * (1 - exp(-6 * dt))
	r.kick *= exp(-7 * dt)
	r.hurt *= exp(-9 * dt)
	r.stun += ((f.stunned and 1 or 0) - r.stun) * (1 - exp(-5 * dt))
	return done
end
return F
