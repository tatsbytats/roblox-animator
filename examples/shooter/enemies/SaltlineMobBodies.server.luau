-- SALTLINE mobs that don't walk (server): the flyers, and the Lugworm that swims under the sand. SaltlineRoam says who they fight and when;
-- here is how they get about. An AlignPosition and an AlignOrientation (d.ap, d.face) carry them, nothing they touch stops them.
-- It also keeps the server's Roller, Lugworm, Lantern and dashing Diver in the pose the players see (their ...Moves), so shots hit what they look to hit.
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local root = RS:WaitForChild("Saltline")
local Config = require(root:WaitForChild("Config"))
local Fights = require(script.Parent:WaitForChild("SaltlineMobFights"))
local rng = Random.new()
local V = Vector3.new
local HIGH = 1.5 -- studs the Lugworm's root is above the ground

local Bodies = {}
local api -- what SaltlineServer lends: cast, groundY, drones
local function flat(v) return V(v.X, 0, v.Z) end
local function around(centre, a, r)
	local at = flat(centre) + V(math.cos(a), 0, math.sin(a)) * r
	return Config.inPlay(at)
end

---------------------------------------------------------------- in the air
local Fly = {}
function Fly.high(spec) return spec.Altitude end
function Fly.stop(d) d.ap.Position = d.base.Position end
function Fly.wake(d)
	d.goal, d.nextGoal = nil, 0
	Fly.stop(d)
end
Fly.rest = Fly.stop
-- Turns to that spot, its nose a little down
local function look(d, at)
	local here = d.base.Position
	local to = V(at.X, here.Y + math.clamp((at.Y - here.Y) * 0.4, -8, 8), at.Z)
	if flat(to - here).Magnitude > 1 then d.face.CFrame = CFrame.lookAt(here, to) end
end
-- A Tender on its way there would go through the boss it looks after
local function through(d, here, goal)
	local boss = d.ward
	if not boss then return false end
	local way, to = flat(goal - here), flat(boss.base.Position - here)
	local t = way.Magnitude > 0.1 and math.clamp(to:Dot(way) / way:Dot(way), 0, 1) or 0
	return (to - way * t).Magnitude < boss.spec.Size + d.spec.Mend.Gap - 6
end
-- Somewhere in the air this far from there, with no wall on the way
local function roomy(d, centre, near, far)
	local here = d.base.Position
	local from = math.atan2(here.Z - centre.Z, here.X - centre.X)
	for try = 1, 6 do
		local at = around(centre, from + rng:NextNumber(-0.5, 0.5) * (try + 1), rng:NextNumber(near, far))
		local y = math.max(api.groundY(at.X, at.Z), centre.Y - 8) + d.spec.Altitude
		local goal = V(at.X, y, at.Z)
		if y < centre.Y + d.spec.Altitude + 25 and not through(d, here, goal) and not api.cast(here, goal - here, false, false) then return goal end
	end
	return V(here.X, math.max(api.groundY(here.X, here.Z), centre.Y) + d.spec.Altitude + 6, here.Z) -- walls all round: up and out
end
-- Over whatever stands in the way
local function travel(d, speed)
	local here, goal = d.base.Position, d.goal
	local way, y = flat(goal - here), goal.Y
	if way.Magnitude > 4 then
		local ahead = here + way.Unit * math.min(way.Magnitude, 9)
		y = math.max(y, api.groundY(ahead.X, ahead.Z) + d.spec.Altitude * 0.6)
	end
	d.ap.MaxVelocity = speed
	d.ap.Position = y - here.Y > 6 and V(here.X, y, here.Z) or V(goal.X, y, goal.Z)
end
function Fly.fight(d, hrp, now)
	if d.dive then return end -- SaltlineMobFights brings it down and lets it go again
	if d.foe ~= d.target then d.foe, d.goal = d.target, nil end
	if not d.locked then look(d, hrp.Position) end
	if d.hold then
		if not d.held then
			d.held = true
			Fly.stop(d)
		end
		return
	end
	d.held = false
	if not d.goal or now > d.nextGoal or (d.base.Position - d.goal).Magnitude < 4 then
		d.goal = d.sees and roomy(d, hrp.Position, d.spec.Near, d.spec.Far) or roomy(d, hrp.Position, 0, d.spec.Near)
		d.nextGoal = now + rng:NextNumber(2, 4.5)
	end
	travel(d, d.spec.Speed)
end
function Fly.idle(d, now)
	if d.foe then d.foe, d.nextGoal = nil, now + 1 end
	if d.ward then return Fly.tend(d, d.ward, nil, now, true) end
	if d.goal and ((d.base.Position - d.goal).Magnitude < 4 or now > d.nextGoal) then d.goal, d.nextGoal = nil, now + rng:NextNumber(1, 4) end
	if not d.goal then
		if now < d.nextGoal then return end
		d.goal, d.nextGoal = roomy(d, d.home, 0, 34), now + 12
	end
	travel(d, d.spec.Speed * 0.5)
	look(d, V(d.goal.X, d.base.Position.Y, d.goal.Z))
end

-- Looking after a boss (SaltlineMender): it hangs beside it, on the side away from whoever is after the boss (threat), and when it is hit it
-- darts somewhere else. It goes round the boss, not through it, and moves along with it. calm: nobody is after the boss
function Fly.tend(d, boss, threat, now, calm)
	local here, at = d.base.Position, boss.base.Position
	local stand = boss.spec.Size + d.spec.Mend.Gap
	local out = flat(here - at)
	if d.goal and d.beside == boss then d.goal += flat(at - d.wardAt) end
	d.beside, d.wardAt = boss, at
	if d.angryAt and d.angryAt > (d.dodged or 0) + 1.2 then d.dodged, d.goal = d.angryAt, nil end
	if d.goal and (now > d.nextGoal or flat(d.goal - at).Magnitude > stand + 7 or d.around and (here - d.goal).Magnitude < 5) then d.goal = nil end
	if not d.goal then
		local now_, from = math.atan2(out.Z, out.X), threat and flat(at - threat) or out
		local turn = math.atan2(from.Z, from.X) + (threat and (d.side or 0) * 0.95 or rng:NextNumber(-0.6, 0.6)) + rng:NextNumber(-0.3, 0.3) - now_
		turn = (turn + math.pi) % (math.pi * 2) - math.pi
		d.around = math.abs(turn) > 0.8 and out.Magnitude < stand * 2
		if d.around then turn = 0.8 * math.sign(turn) end
		local spot = around(at, now_ + turn, stand)
		d.goal = V(spot.X, math.max(api.groundY(spot.X, spot.Z) + d.spec.Altitude, at.Y + rng:NextNumber(4, 8)), spot.Z)
		d.nextGoal = now + rng:NextNumber(3, 6)
	end
	travel(d, d.spec.Speed * (calm and 0.5 or (here - d.goal).Magnitude > 14 and 1.5 or 1))
	look(d, at)
end

---------------------------------------------------------------- under the sand
local Dig = {}
function Dig.high() return HIGH end
function Dig.stop(d) d.ap.Position = d.base.Position end
-- Comes up, or goes down again. While it is down nothing can hit it: it isn't in the server's `drones` then
function Dig.surface(d, out)
	if d.out == out then return end
	local model, now = d.base.Parent, os.clock()
	d.out, d.outAt = out, now
	model:SetAttribute("Out", out)
	if out then
		local stay = d.spec.Stay
		d.sinkAt = now + rng:NextNumber(stay[1], stay[2])
		api.drones[model] = d
	else
		task.delay(0.35, function()
			if not d.out and not d.gone and api.drones[model] == d then api.drones[model] = nil end
		end)
	end
end
function Dig.wake(d)
	d.goal, d.near = nil, nil
	Dig.stop(d)
end
function Dig.rest(d)
	Dig.stop(d)
	Dig.surface(d, false)
end
local function sand(at)
	local hit = api.cast(at + V(0, 9, 0), V(0, -40, 0), false, false)
	return hit and hit.Instance == workspace.Terrain and hit.Material ~= Enum.Material.Water and hit.Normal.Y > 0.7 and hit.Position or nil
end
-- One step on the way there, round whatever isn't sand. Returns "there", "going" or "blocked"
local function swim(d, goal, speed)
	local here = d.base.Position
	local way = flat(goal - here)
	if way.Magnitude < 2 then return "there" end
	d.ap.MaxVelocity = speed
	for _, turn in { 0, 40, -40, 85, -85 } do
		local dir = CFrame.Angles(0, math.rad(turn), 0):VectorToWorldSpace(way.Unit)
		local at = sand(here + dir * 5)
		if at then
			d.ap.Position, d.face.CFrame = at + V(0, HIGH, 0), CFrame.lookAt(Vector3.zero, dir)
			return "going"
		end
	end
	Dig.stop(d)
	return "blocked"
end
local function turnTo(d, at)
	local way = flat(at - d.base.Position)
	if way.Magnitude > 0.5 then d.face.CFrame = CFrame.lookAt(Vector3.zero, way) end
end
function Dig.fight(d, hrp, now)
	if d.busy then
		if not d.locked then turnTo(d, d.aim or hrp.Position) end
		return
	end
	local gap = flat(hrp.Position - d.base.Position).Magnitude
	if d.out then
		turnTo(d, hrp.Position)
		if now > d.sinkAt or gap > d.spec.Far then Dig.surface(d, false) end
		return
	end
	if now - d.outAt < 1 then return end -- still on its way down
	-- it comes up right under them, or a little way off
	d.near = d.near or rng:NextNumber(1, d.spec.Near)
	local how = gap > d.near and swim(d, hrp.Position, d.spec.Speed) or "there"
	if how ~= "going" and gap < d.spec.Far and now > d.nextFire then
		d.near = nil
		Dig.stop(d)
		task.spawn(Fights.run, d, "Breach", d.target)
	end
end
-- Nobody about: it swims round its home, and now and then it puts its head out
function Dig.idle(d, now)
	if d.out then
		if now > d.sinkAt then
			Dig.surface(d, false)
		elseif now > (d.nextLook or 0) then
			d.nextLook = now + rng:NextNumber(1.5, 3)
			d.face.CFrame = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
		end
		return
	end
	if now - d.outAt < 1 then return end
	if d.goal then
		if now > d.idle or swim(d, d.goal, d.spec.Speed * 0.5) ~= "going" then
			d.goal, d.idle = nil, now + rng:NextNumber(1, 4)
			Dig.stop(d)
		end
	elseif now > d.idle then
		if rng:NextNumber() < 0.45 then
			Dig.surface(d, true)
		else
			d.goal, d.idle = d.home + V(rng:NextNumber(-24, 24), 0, rng:NextNumber(-24, 24)), now + 7
		end
	end
end

---------------------------------------------------------------- the pose the server keeps them in
local posed = {} -- [state] = its joints and how it is bent
local bend = {}
local Roller, Worm = require(root:WaitForChild("RollerMoves")), require(root:WaitForChild("WormMoves"))
local Lantern, Diver = require(root:WaitForChild("LanternMoves")), require(root:WaitForChild("DiverMoves"))
local function toward(now, goal, dt, pace) return now + (goal - now) * (1 - math.exp(-pace * dt)) end
local function fresh(d, joints)
	local ways = {} -- which way an arm hangs out from the middle
	for name, j in joints do
		local at = flat(j.C0.Position)
		if name:sub(1, 3) == "Arm" and at.Magnitude > 0.1 then ways[name] = at.Unit end
	end
	return { base = d.base, joints = joints, mob = d.spec, t = 0, seed = 0, flow = Vector3.zero, turn = 0, near = false, hurt = 0, stun = 0, actAt = -9,
		ways = ways, sights = {}, pivots = {}, aim = 0, kick = 0, track = 0, roundAt = -9, fallen = 0 }
end
-- Exactly what the screens do, fed with the same things
local function keep(d, r, dt)
	local model, at = d.base.Parent, d.base.CFrame
	if not model then return false end
	r.t += dt
	local act = model:GetAttribute("Act")
	if act ~= r.busy then
		r.busy = act
		if act then r.act, r.actAt = act, r.t end
	end
	r.flow = r.flow:Lerp(at:VectorToObjectSpace(d.base.AssemblyLinearVelocity), 1 - math.exp(-4 * dt))
	r.turn = toward(r.turn, math.clamp(d.base.AssemblyAngularVelocity.Y, -8, 8), dt, 6)
	r.stun = toward(r.stun, model:GetAttribute("Stun") and 1 or 0, dt, 5)
	return true
end
function bend.Roller(d, p, dt) if keep(d, p.s, dt) then Roller.step(p.s, dt) end
end
function bend.Lugworm(d, p, dt)
	local r = p.s
	if not keep(d, r, dt) then return end
	local to = d.aim and d.aim - d.base.Position - V(0, 14, 0)
	r.out, r.strikes, r.down_ = d.out == true, d.strikes or 12, to and math.deg(math.atan2(-to.Y, flat(to).Magnitude)) or r.down_
	r.clock = workspace:GetServerTimeNow() % 86400
	Worm.step(r, dt)
end
function bend.Lantern(d, p, dt)
	local r, a = p.s, d.spec.Attacks.Charges
	if not keep(d, r, dt) then return end
	-- each charge it drops kicks it up
	if r.busy == "Charges" then
		if r.dropsAt ~= r.actAt then r.dropsAt, r.drops = r.actAt, 0 end
		if r.drops < a.Count and r.t - r.actAt > a.Wind + r.drops * a.Every then r.drops, r.shell = r.drops + 1, true end
	end
	Lantern.step(r, dt)
end
-- The Diver only while it dashes, flat on the air. Else it stands as it is built
function bend.Brute(d, p, dt)
	local r = p.s
	if flat(d.base.AssemblyLinearVelocity).Magnitude > 8.5 or (r.dash or 0) > 0.03 then
		if not keep(d, r, dt) then return end
		p.bent = true
		Diver.step(r, dt)
	elseif p.bent then
		p.bent = false
		for _, j in p.joints do j.Transform = CFrame.identity end
	end
end
RunService.PreSimulation:Connect(function(dt)
	for d, p in posed do
		if d.gone then
			posed[d] = nil
		elseif not d.base.Anchored or os.clock() - p.at < 2 then
			p.bend(d, p, dt)
			if not d.base.Anchored then p.at = os.clock() end -- goes on a little after it fell asleep, so it lies still in the right pose
		end
	end
end)

-- For every new mob, whatever its body
function Bodies.make(d, model)
	local how = d.body
	if how then
		d.ap = Instance.new("AlignPosition")
		d.ap.Mode, d.ap.Attachment0, d.ap.ApplyAtCenterOfMass = Enum.PositionAlignmentMode.OneAttachment, d.face.Attachment0, true
		d.ap.MaxForce, d.ap.Responsiveness, d.ap.MaxVelocity, d.ap.Position = math.huge, d.spec.Body == "Fly" and 6 or 10, d.spec.Speed, d.base.Position
		d.face.Enabled, d.ap.Parent = true, d.base
	end
	if how == Dig then
		d.out, d.outAt, d.sinkAt = false, 0, 0
		model:SetAttribute("Out", false)
	end
	if bend[d.kind] then
		local joints = {}
		for _, j in model:GetDescendants() do if j:IsA("Motor6D") then joints[j.Parent.Name] = j end end
		posed[d] = { bend = bend[d.kind], joints = joints, s = fresh(d, joints), at = os.clock() }
	end
end
Bodies.Fly, Bodies.Dig = Fly, Dig
function Bodies.setup(lent) api = lent end
return Bodies