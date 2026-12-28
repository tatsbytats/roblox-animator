-- SALTLINE NipperMoves: how the Nipper moves on your screen.
-- step(r, dt): r is what SaltlineMobs keeps of each mob. Only for the eyes: where it is and what it bites is the server's. Dead it goes limp (Ragdolls).
-- Small, quick and nervous. It never holds still: the head jerks from one thing to the next, the jaws click, it wipes its face. It runs low with its
-- tail up, swinging with every three feet. When it finds you it rears up and spreads its claws. It coils, and then it is on you.
local T, B = require(script.Parent:WaitForChild("MobTools")), require(script.Parent:WaitForChild("BugTools"))
local M = {}
local toward, smooth = T.toward, T.smooth
local sin, clamp, random = math.sin, math.clamp, math.random
local LEVEL = Vector3.new(1, 0, 1)
local WALK = { step = 0.75, long = 2, quick = 0.08, slow = 0.19, climb = 2.4, sound = "StepClaw", loud = 0.7 }
M.REAR = 0.85 -- seconds it threatens you
function M.setup(lent) B.setup(lent) end
function M.step(r, dt)
	local j, n, t = r.joints, r.stun, r.t
	if not j.Body or r.down then return end
	local base, live = r.base.CFrame, 1 - n
	if not r.legs then
		local man = r.base.Parent and r.base.Parent:FindFirstChildOfClass("Humanoid")
		r.floor = -r.base.Size.Y / 2 - (man and man.HipHeight or r.hip or 1.6)
		r.legs, r.span = B.legs(r, r.floor)
		r.trunk, r.neck, r.rump, r.jaws = T.zero("x", "y", "z", "up", "back", "side"), T.zero("x", "y", "z"), T.zero("x", "y", "z"), T.zero("open")
		r.swift, r.swing, r.struck, r.hill, r.side, r.rise = Vector3.zero, 0, 0, 0, 0, 0
		r.peek, r.peekAt, r.wipeAt, r.sees, r.clickAt = Vector3.zero, 0, t + 2 + 4 * random(), 0, 0
	end
	local trunk, neck, rump, jaws = r.trunk, r.neck, r.rump, r.jaws
	local step = r.mark and base.Position - r.mark or Vector3.zero
	r.mark = base.Position
	if step.Magnitude < 12 then r.swift = r.swift:Lerp(base:VectorToObjectSpace(step / math.max(dt, 1 / 240)), 1 - math.exp(-14 * dt)) end
	local v = r.swift * LEVEL
	local jerk = (r.swift - r.flow) * LEVEL
	local run = clamp(v.Magnitude / 11, 0, 1)

	---- the bite: it sinks back on its hind legs with its jaws wide open, shaking, then it is there: jaws shut, and it tears at what it holds
	local wind = r.mob.Attacks.Bite.Wind
	local b = r.act == "Bite" and t - r.actAt or 9
	local coil = r.busy == "Bite" and b < wind and smooth(b / (wind * 0.62)) or 0
	r.coil = coil > (r.coil or 0) and coil or toward(r.coil or 0, coil, dt, 40)
	coil = r.coil * live
	local since = b - wind
	local dart = since > -0.05 and since < 0.55 and clamp((since + 0.05) / 0.07, 0, 1) * (1 - smooth((since - 0.16) / 0.32)) * live or 0
	if dart > 0.5 and r.bitAt ~= r.actAt then
		r.bitAt = r.actAt
		jaws.at.open, jaws.v.open = -10, 0
		rump.v.x -= 420
		if r.near then B.puff(base * Vector3.new(0, r.floor + 0.3, 1.2), 4) end
	end
	local tear = since > 0.02 and since < 0.42 and sin((since - 0.02) * 44) * (1 - since / 0.42) * live or 0

	---- it sees you: up on four legs, the front two spread wide, jaws open
	if r.track > 0.25 and (r.watched or 0) <= 0.25 and run < 0.4 and t - (r.rearAt or -9) > 5 then r.rearAt = t end
	r.watched = r.track
	local q = (t - (r.rearAt or -9)) / M.REAR
	local rear = q < 1 and smooth(q / 0.22) * (1 - smooth((q - 0.74) / 0.2)) * live * (1 - run) * (1 - math.max(coil, dart)) or 0
	if q > 0.92 and q < 1.4 and r.stampAt ~= r.rearAt then
		r.stampAt = r.rearAt
		trunk.v.up -= 5
		if r.near and rear > 0 then B.puff(base * Vector3.new(0, r.floor + 0.3, -2.4), 5) end
	end

	---- hits throw something this small about
	if r.hurt > r.struck + 0.3 and t - (r.struckAt or -9) > 0.1 then
		r.struckAt = t
		local s = random() < 0.5 and -1 or 1
		trunk.v.x += 190
		trunk.v.z += 260 * s
		trunk.v.y += 170 * s
		trunk.v.up -= 4
		trunk.v.back += 9
		neck.v.x += 420
		neck.v.y -= 300 * s
		rump.v.y -= 380 * s
		jaws.at.open = 34
	end
	r.struck = r.hurt

	---- standing about: the head jerks to something new, and now and then it wipes its face with one claw
	if t > r.peekAt then
		r.peekAt = t + 0.3 + 1.3 * random() ^ 2
		r.peek = Vector3.new(-9 + 20 * random(), -42 + 84 * random(), -10 + 20 * random())
		if random() < 0.35 then r.clickAt = t end
	end
	local calm = live * (1 - run) * (1 - math.max(coil, dart, rear)) * (1 - r.track)
	if t > r.wipeAt + 1.7 then r.wipeAt, r.wipes = t + 4 + 5 * random(), random() < 0.5 and 1 or -1 end
	local wipe = t > r.wipeAt and smooth((t - r.wipeAt) / 0.25) * (1 - smooth((t - r.wipeAt - 1.4) / 0.3)) * calm or 0
	local rub = sin((t - r.wipeAt) * 13)
	local left, high = 0, 0
	if r.goal and r.track > 0.02 then
		local d = base:PointToObjectSpace(r.goal)
		left, high = clamp(math.deg(math.atan2(-d.X, -d.Z)), -55, 55), clamp(math.deg(math.atan2(d.Y, (d * LEVEL).Magnitude)), -22, 30)
	end

	---- the body
	local hill, side, rise = B.walk(r, dt, WALK, v)
	r.hill, r.side, r.rise = toward(r.hill, hill, dt, 9), toward(r.side, side, dt, 9), toward(r.rise, rise, dt, 10)
	r.swing = toward(r.swing, (r.group == 1 and 1 or -1) * run, dt, 20) -- towards the three feet that stand
	local pace = 2 * math.pi / math.max(0.16, 2 * clamp(WALK.long / math.max(v.Magnitude, 0.1), WALK.quick, WALK.slow))
	local breath = sin(t * 5.5 + r.seed)
	T.spring(trunk, {
		x = clamp(-1.3 * jerk.Z, -13, 13) - 4 * run + 13 * coil - 9 * dart + 27 * rear - 7 * n - 4 * wipe + 0.8 * breath * calm,
		y = 6 * r.swing + 7 * tear + 0.25 * r.peek.Y * calm,
		z = clamp(1.2 * jerk.X - 2.2 * r.turn * run, -14, 14) - 4 * r.swing + 5 * wipe * (r.wipes or 1) + 5 * n * sin(t * 8),
		up = (-0.22 + 0.1 * sin(t * pace * 2)) * run - 0.42 * coil - 0.15 * dart + 0.55 * rear - 0.95 * n + 0.05 * breath * live,
		back = 0.85 * coil - 1.75 * dart + 0.35 * rear,
		side = 0.12 * r.swing,
	}, dt, 15 + 26 * dart, 1.3)
	local s = trunk.at
	local shake = (0.9 * coil + 0.8 * rear) * sin(t * 52)
	local tilt = CFrame.new(s.side, s.up + r.rise, s.back) * B.turn(s.x + r.hill + shake, s.y, s.z + r.side)
	j.Body.Transform = tilt
	local pose = j.Body.C0 * tilt * j.Body.C0:Inverse()

	---- the head keeps level while the body swings under it
	T.spring(neck, {
		x = (r.peek.X * calm + high * r.track) * (1 - wipe) - 0.35 * s.x * (1 - dart) + 7 * coil - 15 * dart - 6 * rear - 15 * wipe - 16 * n + 3 * run + 3 * run * sin(t * pace * 2 + 1),
		y = r.peek.Y * calm * 0.75 + left * r.track * live - 0.8 * s.y * (1 - math.abs(tear)) + 17 * tear - 10 * wipe * (r.wipes or 1) + 9 * n * sin(t * 6),
		z = r.peek.Z * calm - 0.6 * s.z + 15 * tear + 8 * wipe * rub,
	}, dt, 27, 1.15)
	j.Head.Transform = B.turn(clamp(neck.at.x, -34, 38), clamp(neck.at.y, -58, 58), clamp(neck.at.z, -28, 28))

	---- its rump: up while it runs, always late, breathing. (-x lifts it)
	T.spring(rump, {
		x = -13 * run - 9 * r.swing * sin(t * pace) + clamp(1.6 * jerk.Z, -14, 14) - 0.5 * s.x + 17 * coil - 22 * dart + 10 * rear + 12 * n + 3.2 * breath * live,
		y = -15 * r.swing - clamp(7 * r.turn, -24, 24) - 0.7 * s.y + 6 * sin(t * 1.3 + r.seed) * calm,
		z = 5 * r.swing - 0.4 * s.z,
	}, dt, 13, 0.75)
	j.Abdomen.Transform = B.turn(clamp(rump.at.x, -42, 26), clamp(rump.at.y, -34, 34), clamp(rump.at.z, -20, 20))

	---- the jaws: they click, two quick bites into the air
	local c = t - r.clickAt
	local click = c < 0.36 and math.abs(sin(c / 0.36 * 2 * math.pi)) or 0
	T.spring(jaws, {
		open = 4 + 24 * click * (1 - dart) + (12 + 7 * sin(t * 23)) * run + 42 * coil + 40 * rear + 8 * rear * sin(t * 40) - 24 * dart + 13 * n + 9 * wipe * math.max(0, rub),
	}, dt, 34, 1.2)
	local open = clamp(jaws.at.open, -12, 48)
	if j.JawR then j.JawR.Transform = B.turn(0, -open, 0) end
	if j.JawL then j.JawL.Transform = B.turn(0, open, 0) end

	---- the legs
	for _, leg in r.legs do
		local spot = B.spot(r, leg, dt, 1.35, 30)
		local k = leg.side
		if leg.row == 1 then
			-- the front two are its claws
			local held = math.max(coil, rear)
			if held > 0.001 then
				local wave = sin(t * 17 + k)
				local lifted = pose * (leg.tip + Vector3.new(k * (0.5 * rear - 0.2 * coil), 2.1 * rear + 1.15 * coil + 0.3 * rear * wave, -0.9 * rear - 0.1 * coil))
				spot = spot:Lerp(lifted, held)
			end
			if dart > 0.001 then spot = spot:Lerp(Vector3.new(leg.tip.X * 0.85, r.floor + 0.25 * (1 - dart), leg.tip.Z - 1.5), dart) end
			if wipe > 0.001 and k == (r.wipes or 1) then
				local face = pose * Vector3.new(k * (0.35 + 0.25 * rub), -0.75 + 0.35 * rub, -3.15 + 0.2 * rub)
				spot = spot:Lerp(face, wipe)
			end
		end
		-- stunned they slide out from under it, twitching
		if n > 0.01 then spot = spot:Lerp(Vector3.new(leg.tip.X * 1.12, r.floor + 0.25 * math.max(0, sin(t * 14 + leg.row * 2 + k)), leg.tip.Z * 1.1), n) end
		B.place(leg, pose, spot)
	end
end
return M
