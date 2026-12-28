-- What the Lugworms on the Animation Floor do, over and over. They only move: nothing here can hurt anyone. Times are those in Config.
local F = {}
local rad, exp = math.rad, math.exp
F.Kind, F.Health, F.Aim = "Lugworm", 1600, "Seg4"
F.UP = Vector3.new(0, 1.5, 0) -- its root above the ground
F.LIST = {
	{ Name = "Idle", at = Vector3.new(-96, 0, 58) }, { Name = "Surface", at = Vector3.new(-48, 0, 58) }, { Name = "Bite", at = Vector3.new(0, 0, 58) },
	{ Name = "Whirl", at = Vector3.new(48, 0, 58) }, { Name = "Laser", at = Vector3.new(96, 0, 58) },
	{ Name = "Stun", at = Vector3.new(-26, 0, 6) }, { Name = "Death", at = Vector3.new(26, 0, 6) },
}
function F.new(model, def, floorAt, rules)
	local base = model.PrimaryPart
	local r = { base = base, joints = {}, mob = rules.Mobs.Lugworm, t = 0, seed = #def.Name * 1.3, flow = Vector3.zero, turn = 0, near = true, hurt = 0, stun = 0, actAt = -9, out = def.Name ~= "Surface", strikes = 12, down_ = 20 }
	for _, d in model:GetDescendants() do if d:IsA("Motor6D") then r.joints[d.Parent.Name] = d end end
	r.t = #def.Name * 1.7
	local f = { r = r, def = def, model = model, pos = floorAt + def.at + F.UP, clock = 0, into = 0, step = 1, speed = 0, yaw = 180, rounds = 0 }
	base.CFrame = CFrame.new(f.pos) * CFrame.Angles(0, rad(180), 0)
	return f
end
local function act(f, name)
	if f.r.busy == name then return end
	f.r.busy = name
	if name then f.r.act, f.r.actAt = name, f.r.t end
end
local function round(f, every)
	if f.into > every then f.into -= every f.rounds += 1 end
	return f.into
end
local DO = {}
function DO.Idle() end
function DO.Surface(f)
	local t = round(f, 7)
	act(f, t > 0.6 and t < 2.1 and "Breach" or nil)
	f.r.out = t > 1.6 and t < 5.6
end
function DO.Bite(f)
	local t = round(f, 3.6)
	if t < 0.5 then f.r.strikes = f.rounds % 2 == 0 and 11 or 15 end -- close by, then as far as it can
	act(f, t > 1 and t < 2.5 and "Bite" or nil)
end
function DO.Whirl(f)
	local t = round(f, 3.6)
	act(f, t > 1 and t < 2.5 and "Whirl" or nil)
end
function DO.Laser(f)
	local t = round(f, 6)
	act(f, t > 1 and t < 4.4 and "Laser" or nil)
	f.ready = t > 1 and t < 2 and t - 1 or 0 -- light gathers in its mouth
	-- what it burns, on the ground before it
	local u = t - 2
	f.beam = u > 0 and u < 2 and (f.pos - F.UP + Vector3.new(-9 + 9 * u, 0, 26 - 3 * u)) or nil
	if u > -0.6 and u < 2 then f.r.down_ = 33 end
end
function DO.Stun(f)
	local t = round(f, 6)
	f.r.stunned = t > 1.5 and t < 4.5
end
function DO.Death(f) if f.into > 1.8 then return "dies" end end
function F.tick(f, dt)
	local r = f.r
	f.clock += dt
	f.into += dt
	r.t += dt
	local done = DO[f.def.Name](f, dt)
	r.hurt *= exp(-9 * dt)
	r.stun += ((r.stunned and 1 or 0) - r.stun) * (1 - exp(-5 * dt))
	return done
end
return F
