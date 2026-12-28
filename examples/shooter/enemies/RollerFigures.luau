-- What the Rollers on the Animation Floor do, over and over. They only move: nothing here can hurt anyone. Speeds and times are those in Config.
local F = {}
local rad, clamp, exp = math.rad, math.clamp, math.exp
local ROLL, BASH = { Wind = 0.8, Speed = 46, Daze = 1.8 }, { Wind = 0.6 }
local WALK = 11
local UP = Vector3.new(0, 2.4, 0) -- its root above the ground
F.Kind, F.Health, F.Aim, F.UP = "Roller", 170, "Body", UP
F.LIST = {
	{ Name = "Idle", at = Vector3.new(-64, 0, 74) }, { Name = "Walk", at = Vector3.new(-34, 0, 70) }, { Name = "Bash", at = Vector3.new(0, 0, 74) },
	{ Name = "Hit", at = Vector3.new(32, 0, 74) }, { Name = "Death", at = Vector3.new(64, 0, 74) },
	{ Name = "Roll", at = Vector3.new(-70, 0, 34), way = -90 }, { Name = "Crash", at = Vector3.new(20, 0, 34), way = -90, wall = 38 },
}
function F.new(model, def, floorAt)
	local base = model:FindFirstChild("HumanoidRootPart")
	local r = { base = base, joints = {}, mob = { Attacks = { Roll = ROLL, Bash = BASH } }, t = 0, seed = #def.Name * 1.3, flow = Vector3.zero, turn = 0, near = true, hurt = 0, stun = 0, fallen = 0, actAt = -9 }
	for _, d in model:GetDescendants() do if d:IsA("Motor6D") then r.joints[d.Parent.Name] = d end end
	local f = { r = r, def = def, model = model, home = floorAt + def.at + UP, clock = 0, yaw = def.way or 180, speed = 0, step = 1, into = 0, lane = 0, dir = 1 }
	f.pos = f.home
	return f
end
local function act(f, name)
	if f.r.busy == name then return end
	f.r.busy = name
	if name then f.r.act, f.r.actAt = name, f.r.t end
end
local function faceTo(f, yaw, dt, most) -- turns on the spot
	local off = (yaw - f.yaw + 180) % 360 - 180
	f.yaw += clamp(off, -most * dt, most * dt)
	return math.abs(off) < 2
end
local function nextStep(f, n) f.step, f.into = n or f.step + 1, 0 end
local DO = {}
function DO.Idle() end
function DO.Walk(f, dt)
	local on = f.clock % 9 < 7
	f.speed += clamp((on and WALK or 0) - f.speed, -40 * dt, 40 * dt)
	f.yaw += math.deg(f.speed / 10) * dt * (f.clock % 18 < 9 and 1 or -1)
end
function DO.Bash(f)
	local t = f.clock % 2.8 - 0.8
	act(f, t > 0 and t < BASH.Wind + 0.15 and "Bash" or nil)
end
function DO.Hit(f)
	if f.into > 1.5 then f.into = 0 f.r.hurt = 1 end
end
function DO.Death(f)
	if f.into > 1.5 then return "dies" end
end
function DO.Roll(f, dt)
	if f.step == 1 and f.into > 1 then nextStep(f) act(f, "Roll") end
	if f.step == 2 and f.into > ROLL.Wind then
		f.speed += clamp(ROLL.Speed - f.speed, 0, 220 * dt)
		if f.into > ROLL.Wind + 1.15 then nextStep(f) act(f, nil) end
	elseif f.step == 3 then
		f.speed += clamp(-f.speed, -150 * dt, 0)
		if f.into > 1.5 and faceTo(f, f.def.way + 180 * f.dir, dt, 150) then f.dir = 1 - f.dir nextStep(f, 1) end
	end
end
function DO.Crash(f, dt)
	if f.step == 1 and f.into > 1 then nextStep(f) act(f, "Roll") end
	if f.step == 2 and f.into > ROLL.Wind then
		f.speed += clamp(ROLL.Speed - f.speed, 0, 220 * dt)
		if f.pos.X > f.home.X + f.def.wall - 2.5 - 5.4 then
			f.speed = 0
			f.model:SetAttribute("Stun", true)
			nextStep(f) act(f, nil)
		end
	elseif f.step == 3 and f.into > ROLL.Daze then
		f.model:SetAttribute("Stun", nil) nextStep(f)
	elseif f.step == 4 then
		if f.into > 0.8 and faceTo(f, f.def.way + 180, dt, 150) then nextStep(f) end
	elseif f.step == 5 then
		f.speed += clamp(WALK - f.speed, 0, 40 * dt)
		if f.pos.X < f.home.X then f.speed = 0 nextStep(f) end
	elseif f.step == 6 and faceTo(f, f.def.way, dt, 150) then
		nextStep(f, 1)
	end
end
-- One frame. Returns "dies" when it is to be shot
function F.tick(f, dt)
	local r = f.r
	f.clock += dt
	f.into += dt
	r.t += dt
	local was = f.yaw
	local done = DO[f.def.Name](f, dt)
	local at = CFrame.Angles(0, rad(f.yaw), 0)
	f.pos += at.LookVector * f.speed * dt
	r.base.CFrame = at + f.pos
	-- the same as SaltlineMobs keeps
	r.flow = r.flow:Lerp(Vector3.new(0, 0, -f.speed), 1 - exp(-4 * dt))
	r.turn += (clamp(rad(f.yaw - was) / dt, -8, 8) - r.turn) * (1 - exp(-6 * dt))
	r.hurt *= exp(-9 * dt)
	r.stun += ((f.model:GetAttribute("Stun") and 1 or 0) - r.stun) * (1 - exp(-5 * dt))
	return done
end
return F
