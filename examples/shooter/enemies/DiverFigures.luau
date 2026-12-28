-- What the Divers on the Animation Floor do, over and over. They only move: nothing here can hurt anyone. Speeds and times are those in Config.
local F = {}
local rad, exp, clamp = math.rad, math.exp, math.clamp
local V = Vector3.new
F.Kind, F.Health, F.Aim = "Brute", 320, "Chest"
F.UP = V(0, 4.5, 0)
F.LIST = {
	{ Name = "Idle", at = V(-84, 0, 62) }, { Name = "Anchor", at = V(-50, 0, 62) }, { Name = "Harpoon", at = V(-16, 0, 62) },
	{ Name = "Hit", at = V(18, 0, 62) }, { Name = "Stun", at = V(50, 0, 62) }, { Name = "Death", at = V(84, 0, 62) },
	{ Name = "Walk", at = V(-50, 0, 8) }, { Name = "Charge", at = V(0, 0, 14) },
}
function F.new(model, def, floorAt, rules)
	local base = model.PrimaryPart
	local home = floorAt + def.at + V(0, base.Size.Y / 2 + 2.5, 0)
	local r = { base = base, joints = {}, sights = {}, pivots = {}, mob = rules.Mobs.Brute, t = #def.Name * 1.7, seed = #def.Name * 1.3, flow = Vector3.zero, turn = 0, near = true,
		hurt = 0, stun = 0, aim = 0, kick = 0, track = 0, roundAt = -9, actAt = -9, fallen = 0 }
	for _, d in model:GetDescendants() do if d:IsA("Motor6D") then r.joints[d.Parent.Name] = d end end
	-- the streak its hooks leave in the air, as in the game
	local anchor = model:FindFirstChild("HandL")
	if anchor then
		local a, b, t = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Trail")
		a.Position, b.Position = V(0, 0, anchor.Size.Z / 2), V(0, 0, anchor.Size.Z * 0.12)
		t.Attachment0, t.Attachment1, t.Enabled, t.Lifetime, t.LightEmission, t.MinLength = a, b, false, 0.24, 0.7, 0.05
		t.Color = ColorSequence.new(Color3.fromRGB(255, 244, 214), Color3.fromRGB(255, 168, 70))
		t.Transparency = NumberSequence.new(0.25, 1)
		a.Parent, b.Parent, t.Parent = anchor, anchor, anchor
		r.trail = t
	end
	local yaw = def.Name == "Charge" and -90 or 180
	base.CFrame = CFrame.new(home) * CFrame.Angles(0, rad(yaw), 0)
	return { r = r, def = def, model = model, home = home, pos = home, vel = Vector3.zero, yaw = yaw, clock = 0, into = 0, step = 1, speed = 0, way = 1 }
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
-- Walks straight ahead at up to this speed, turning at so many degrees a second
local function walk(f, speed, turn, dt)
	f.yaw += turn * dt
	f.speed += clamp(speed - f.speed, -30 * dt, 22 * dt)
	f.vel = CFrame.Angles(0, rad(f.yaw), 0).LookVector * f.speed
	f.pos += f.vel * dt
end
local DO = {}
function DO.Idle() end
function DO.Walk(f, dt)
	local t = round(f, 9)
	walk(f, t < 7 and 7 or 0, f.speed / 12 * 57, dt)
end
function DO.Charge(f, dt)
	local t = round(f, 5)
	if t < 3.2 then
		walk(f, 12, 0, dt)
	elseif t < 4 then
		walk(f, 0, 0, dt)
	else
		local want = f.way > 0 and 90 or -90
		f.yaw += clamp((want - f.yaw + 180) % 360 - 180, -200 * dt, 200 * dt)
		walk(f, 0, 0, dt)
		if t + dt >= 5 then f.way = -f.way end
	end
end
function DO.Anchor(f)
	local a = f.r.mob.Attacks.Anchor
	local t = round(f, 4.2) - 1.2
	act(f, t > 0 and t < a.Wind + 0.35 and "Anchor" or nil)
end
function DO.Harpoon(f)
	local a, r = f.r.mob.Attacks.Harpoon, f.r
	local t = round(f, 5) - 1.2
	act(f, t > 0 and t < a.Wind + 0.4 and "Harpoon" or nil)
	r.goal, r.tracked = f.home + V(8 * math.sin(f.clock * 0.7), -3, 40), t > -0.8 and t < 3
	f.lob = nil
	if t > a.Wind and t < a.Wind + 0.4 and not f.fired then
		f.fired = true
		r.shell, r.kick, r.roundAt = true, 1, r.t
		local to = V(r.goal.X, f.home.Y - f.r.base.Size.Y / 2 - 2.5, r.goal.Z)
		f.lob = { to = to, fly = (to - f.pos).Magnitude / a.Speed, fuse = a.Fuse }
	end
end
function DO.Hit(f)
	if f.into > 1.4 then f.into = 0 f.r.hurt = 1 end
end
function DO.Stun(f)
	local t = round(f, 6)
	f.stunned = t > 1.5 and t < 4.3
end
function DO.Death(f) if f.into > 1.8 then return "dies" end end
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
	r.aim += ((r.busy == "Harpoon" and 1 or 0) - r.aim) * (1 - exp(-5 * dt))
	r.track += ((r.tracked and 1 or 0) - r.track) * (1 - exp(-6 * dt))
	r.kick *= exp(-7 * dt)
	r.hurt *= exp(-9 * dt)
	r.stun += ((f.stunned and 1 or 0) - r.stun) * (1 - exp(-5 * dt))
	return done
end
return F
