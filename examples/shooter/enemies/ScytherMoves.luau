-- SALTLINE ScytherMoves: how the Scyther moves on your screen.
-- step(r, dt): r is what SaltlineMobs keeps of each mob. Only for the eyes: where it is and what it cuts is the server's. Dead it goes limp (Ragdolls).
-- A mantis. It stands tall and sways like a leaf, its head tilting at whatever it looks at, its body still. Now and then it whets one blade on the
-- other. It finds you: both blades fly open. Slash: three cuts: one blade
-- across, the other back, then both swing out wide and close like scissors. Cleave: up over its head, down where the ring is,
-- stuck in the ground a moment. Pounce: it sinks, jumps with its blades up, and lands with them first.
local T, B = require(script.Parent:WaitForChild("MobTools")), require(script.Parent:WaitForChild("BugTools"))
local M = {}
local toward, smooth = T.toward, T.smooth
local sin, cos, clamp, random, rad = math.sin, math.cos, math.clamp, math.random, math.rad
local LEVEL = Vector3.new(1, 0, 1)
local WALK = { step = 1.15, long = 3.4, quick = 0.12, slow = 0.3, climb = 3.4, sound = "StepClaw", loud = 1.3 }
M.REAR = 1.05 -- seconds it threatens you
M.CUTS = { 0, 0.36, 0.82 } -- when each cut of the slash lands, in seconds after its Wind
M.DASH = { 3.6, 3.6, 5.5 } -- studs it darts at you with each cut. It starts DART before the blow and lasts DASHES seconds
M.DART, M.DASHES = 0.14, 0.2
function M.setup(lent) B.setup(lent) end
-- Where the end of a blade is, seen from its shoulder: degrees out to its side, degrees up, studs away; then which way the elbow points (out, up, back)
local CALM = { 13, -35, 5.5, 0.75, 0.75, 0 }
local READY = { 21, -13, 5.9, 0.8, 0.7, 0.2 }
local RUN = { 26, -4, 4.9, 0.85, 0.5, 0.45 }
local OPEN = { 64, 50, 8.6, 0.7, -0.3, 0.5 }
local WIDE = { 104, 30, 8.4, 0.2, 0.7, 0.7 }
local SHUT = { -34, -27, 9.3, 0.9, 0.5, 0 }
local OVER = { 108, 46, 8.6, 0.2, 0.7, 0.7 } -- the first cut comes down across
local ACROSS = { -42, -38, 9.4, 0.9, 0.5, 0 }
local FLAT = { 112, 10, 8.4, 0.3, 0.7, 0.6 } -- the second is flat
local BACKHAND = { -44, -17, 9.5, 0.9, 0.6, 0 }
local HIGH = { 26, 112, 8.6, 0.9, 0, -0.4 }
local DOWN = { 8, -42, 8.8, 0.7, 0.7, 0 }
local BACK = { 58, 8, 5.2, 0.6, 0.6, 0.6 }
local LIMP = { 24, -50, 7.4, 0.95, 0.2, 0 }
-- 1 from just before `at`, for that long, then it dies away
local function pulse(now, at, long, fade) return now >= at - 0.05 and now < at + long + fade and 1 - smooth((now - at - long) / fade) or 0 end
local function mix(to, pose, k) if k > 0 then for i = 1, 6 do to[i] += (pose[i] - to[i]) * k end end end
function M.step(r, dt)
	local j, n, t = r.joints, r.stun, r.t
	if not j.Body or not j.BladeL or r.down then return end
	local base, live = r.base.CFrame, 1 - n
	if not r.legs then
		local man = r.base.Parent and r.base.Parent:FindFirstChildOfClass("Humanoid")
		r.floor = -r.base.Size.Y / 2 - (man and man.HipHeight or r.hip or 2.9)
		r.legs, r.span = B.legs(r, r.floor)
		r.arms = {}
		for _, k in { 1, -1 } do
			local arm = B.arm(r, k, Vector3.new(k * 2.25, -2.4, -6.5))
			arm.side, arm.s = k, T.zero("a", "b", "c", "d", "e", "f")
			for i, key in { "a", "b", "c", "d", "e", "f" } do arm.s.at[key] = CALM[i] end
			table.insert(r.arms, arm)
		end
		r.trunk, r.neck, r.rump, r.jaws = T.zero("x", "y", "z", "up", "back", "side"), T.zero("x", "y", "z"), T.zero("x", "y", "z"), T.zero("open")
		r.swift, r.swing, r.struck, r.hill, r.side, r.rise, r.off = Vector3.zero, 0, 0, 0, 0, 0, 0
		r.peek, r.peekAt, r.whetAt, r.clickAt, r.landAt = Vector3.zero, 0, t + 3 + 4 * random(), 0, -9
	end
	local trunk, neck, rump, jaws = r.trunk, r.neck, r.rump, r.jaws
	local step = r.mark and base.Position - r.mark or Vector3.zero
	r.mark = base.Position
	if step.Magnitude < 12 then r.swift = r.swift:Lerp(base:VectorToObjectSpace(step / math.max(dt, 1 / 240)), 1 - math.exp(-14 * dt)) end
	local v = r.swift * LEVEL
	local jerk = (r.swift - r.flow) * LEVEL
	local run = clamp(v.Magnitude / 9, 0, 1)

	---- what it does. since: seconds from the blow
	local what = r.act and r.mob.Attacks[r.act] and r.act or nil
	local wind = what and r.mob.Attacks[what].Wind or 1
	local b = what and t - r.actAt or 99
	local busy, since = r.busy == what and what ~= nil, b - wind
	local last = what == "Slash" and M.CUTS[3] or 0
	if what and not busy and since < last - 0.1 then r.stopped = r.actAt end -- broken off: no blow comes
	if r.stopped == r.actAt then since = 9 end
	-- slash. first: the side whose blade goes first. back1, back2: how far each blade is drawn back. cut1, cut2, shut: the three blows
	local slash, shut, cut1, cut2, back1, back2 = 0, 0, 0, 0, 0, 0
	local first = r.act == "Slash" and math.floor(r.actAt * 7) % 2 == 0 and 1 or -1
	if what == "Slash" then
		local c2, c3 = M.CUTS[2], M.CUTS[3]
		cut1, cut2, shut = pulse(since, 0, 0.12, 0.14) * live, pulse(since, c2, 0.12, 0.16) * live, pulse(since, c3, 0.3, 0.3)
		if busy and since < 0 then
			back1 = smooth(b / (wind * 0.6))
			back2 = 0.35 * back1
		elseif busy and since < c3 - 0.05 then
			back1 = smooth((since - 0.16) / 0.3)
			back2 = since < c2 and 0.35 + 0.65 * smooth((since + 0.02) / 0.2) or smooth((since - c2 - 0.16) / 0.2)
		end
		back1, back2 = back1 * live, back2 * live
		slash = since < c3 and math.max(back1, back2) or 0
		if not r.cutAt or r.cutAt ~= r.actAt then r.cutAt, r.cutsDone = r.actAt, 0 end
		-- the dust it kicks up behind it as it darts
		if not r.dartsAt or r.dartsAt ~= r.actAt then r.dartsAt, r.darts = r.actAt, 0 end
		if since < 3 and r.darts < 3 and since >= M.CUTS[r.darts + 1] - M.DART then
			r.darts += 1
			if r.near then for _, x in { -2.2, 2.2 } do B.puff(base * Vector3.new(x, r.floor + 0.3, 2.6), r.darts == 3 and 5 or 3) end end
		end
		if since < 3 and since >= 0 and r.cutsDone < 3 and since >= M.CUTS[r.cutsDone + 1] then
			-- each one throws its whole weight along
			r.cutsDone += 1
			local way = r.cutsDone == 1 and first or r.cutsDone == 2 and -first or 0
			trunk.v.y += 130 * way
			trunk.v.back -= way == 0 and 16 or 9
			trunk.v.up -= way == 0 and 6 or 3
			rump.v.y -= 150 * way
		end
	end
	-- cleave: up over its head, a long moment, down
	local lift, chop = 0, 0
	if what == "Cleave" then
		lift = busy and since < -0.06 and smooth(b / (wind * 0.62)) or 0
		chop = since >= -0.06 and since < 0.85 and 1 - smooth((since - 0.5) / 0.3) or 0
	end
	-- pounce: down and back, off, over, on them
	local sink, air = 0, false
	if what == "Pounce" then
		sink = busy and since < 0 and smooth(b / (wind * 0.7)) or 0
		air = busy and since >= 0 and (since < 0.15 or (not r.near and since < 0.7) or r.near and B.ground(base * Vector3.new(0, r.floor, 0), 0.5, 1.2) == nil)
	end
	r.slash, r.lift, r.sink = toward(r.slash or 0, slash, dt, slash > (r.slash or 0) and 40 or 30) * live, toward(r.lift or 0, lift, dt, 34) * live, toward(r.sink or 0, sink, dt, 34) * live
	slash, lift, sink, shut, chop = r.slash, r.lift, r.sink, shut * live, chop * live
	if air then
		if not r.flying then
			r.flying = true
			trunk.v.up += 9
			rump.v.x += 260
			if r.near then for _, leg in r.legs do if leg.at then B.puff(leg.at + Vector3.new(0, 0.3, 0), 3) end end end
		end
		for _, leg in r.legs do leg.at, leg.u = nil, nil end
	elseif r.flying then
		r.flying, r.landAt = false, t
		trunk.v.up -= 22
		trunk.v.x -= 130
		rump.v.x -= 420
		neck.v.x -= 260
		if r.near then for _, x in { -3, 0, 3 } do B.puff(base * Vector3.new(x, r.floor + 0.4, -4), 6) end end
	end
	r.off = toward(r.off, air and 1 or 0, dt, air and 22 or 40)
	local off = r.off
	local falls = clamp(0.5 - r.swift.Y / 60, 0, 1) -- going down again
	local l = t - r.landAt
	local stab = l < 0.6 and 1 - smooth((l - 0.28) / 0.3) or 0
	if chop > 0.9 and since >= 0 and r.choppedAt ~= r.actAt then
		r.choppedAt = r.actAt
		trunk.v.up -= 13
		trunk.v.x -= 120
		neck.v.x += 240
		rump.v.x -= 330
		if r.near and r.spot then B.puff(r.spot + Vector3.new(0, 0.4, 0), 7) end
	end

	---- it finds you: tall, blades wide open
	if r.track > 0.25 and (r.watched or 0) <= 0.25 and run < 0.4 and t - (r.rearAt or -9) > 6 then r.rearAt = t end
	r.watched = r.track
	local q = (t - (r.rearAt or -9)) / M.REAR
	local acts = math.max(slash, cut1, cut2, shut, lift, chop, sink, off, stab)
	local rear = q < 1 and smooth(q / 0.2) * (1 - smooth((q - 0.76) / 0.22)) * live * (1 - run) * (1 - acts) or 0

	---- hits
	if r.hurt > r.struck + 0.3 and t - (r.struckAt or -9) > 0.12 then
		r.struckAt = t
		local s = random() < 0.5 and -1 or 1
		r.hitSide = s
		trunk.v.x += 75
		trunk.v.z += 95 * s
		trunk.v.y += 80 * s
		trunk.v.back += 7
		neck.v.x += 300
		neck.v.z += 260 * s
		rump.v.y -= 170 * s
		jaws.at.open = 30
		for _, arm in r.arms do
			arm.s.v.b += arm.side == s and 420 or 160
			arm.s.v.a += arm.side == s and 300 or 90
		end
	end
	r.struck = r.hurt

	---- standing about: the head tilts at something new; now and then it whets its blades
	if t > r.peekAt then
		r.peekAt = t + 0.7 + 2.2 * random() ^ 2
		r.peek = Vector3.new(-8 + 18 * random(), -40 + 80 * random(), (random() < 0.5 and -1 or 1) * (6 + 20 * random()))
		if random() < 0.3 then r.clickAt = t end
	end
	local calm = live * (1 - run) * (1 - math.max(acts, rear))
	if t > r.whetAt + 2.6 then r.whetAt = t + 5 + 6 * random() end
	local whet = t > r.whetAt and smooth((t - r.whetAt) / 0.35) * (1 - smooth((t - r.whetAt - 2.1) / 0.4)) * calm * (1 - r.track) or 0
	local rub = sin((t - r.whetAt) * 9)
	local left, high = 0, 0
	if r.goal and r.track > 0.02 then
		local d = base:PointToObjectSpace(r.goal) - Vector3.new(0, 1.5, 0)
		left, high = clamp(math.deg(math.atan2(-d.X, -d.Z)), -50, 50), clamp(math.deg(math.atan2(d.Y, (d * LEVEL).Magnitude)), -24, 24)
	end

	---- the body
	local hill, side, rise = 0, 0, 0
	if not air then hill, side, rise = B.walk(r, dt, WALK, v) end
	r.hill, r.side, r.rise = toward(r.hill, hill, dt, 9), toward(r.side, side, dt, 9), toward(r.rise, rise, dt, 10)
	r.swing = toward(r.swing, (r.group == 1 and 1 or -1) * run * (1 - off), dt, 15)
	local pace = 2 * math.pi / math.max(0.24, 2 * clamp(WALK.long / math.max(v.Magnitude, 0.1), WALK.quick, WALK.slow))
	local breath = sin(t * 2.4 + r.seed)
	local blows = math.max(cut1, cut2, shut) -- it throws itself forward with them
	local leaf = sin(t * 1.15 + r.seed) + 0.4 * sin(t * 2.7 + r.seed) -- it rocks like a leaf in the wind
	T.spring(trunk, {
		x = clamp(-0.9 * jerk.Z, -10, 10) * (1 - blows) - 9 * run + 5 * calm + 1.5 * breath * calm + 9 * slash * (1 - math.max(cut1, cut2)) - 9 * math.max(cut1, cut2) - 13 * shut + 17 * lift - 17 * chop + 7 * sink + off * (20 - 38 * falls) - 15 * stab + 22 * rear - 9 * n,
		y = 4 * r.swing + 2.2 * leaf * calm + first * (since < 0 and -17 * back1 or 0) + first * 21 * cut1 - first * 21 * cut2,
		z = clamp(1 * jerk.X - 1.8 * r.turn * run, -11, 11) - 2.5 * r.swing + 5 * leaf * calm + first * 8 * (cut1 - cut2) + 6 * n * sin(t * 4.2),
		up = (-0.35 + 0.16 * sin(t * pace * 2)) * run + 0.25 * calm + 0.07 * breath * live + 0.2 * slash - 0.5 * math.max(cut1, cut2) - 0.8 * shut + 1.1 * lift - 1.35 * chop - 1.75 * sink - 1.2 * stab + 0.95 * rear - 1.5 * n,
		back = 1 * slash * (1 - math.max(cut1, cut2)) - 1.2 * math.max(cut1, cut2) - 2.1 * shut + 1.2 * lift - 1.7 * chop + 1.1 * sink - 0.9 * stab + 0.5 * rear,
		side = 0.42 * leaf * calm + 0.15 * r.swing + 0.3 * n * sin(t * 4.2 + 1),
	}, dt, 10 + 16 * math.max(shut, cut1, cut2, chop, stab), 1.2)
	local s = trunk.at
	local tense = (0.7 * slash + 0.9 * lift + 0.6 * sink) * sin(t * 47)
	local tilt = CFrame.new(s.side, s.up + r.rise, s.back) * B.turn(s.x + r.hill + tense, s.y, s.z + r.side)
	j.Body.Transform = tilt
	local pose = j.Body.C0 * tilt * j.Body.C0:Inverse()

	---- the head stays where it was while the body rocks under it
	T.spring(neck, {
		x = r.peek.X * calm + high * r.track - 0.75 * s.x * (1 - 0.6 * n) + 6 * lift - 10 * shut - 6 * chop - 10 * whet - 17 * n + 2 * run * sin(t * pace * 2 + 1),
		y = (r.peek.Y * calm * 0.8 * (1 - r.track) + left * r.track * live) * (1 - whet) - 0.9 * s.y + 7 * n * sin(t * 3.4),
		z = r.peek.Z * live * (1 - run) * (1 - acts) * (1 - 0.35 * r.track) - 0.9 * s.z + 6 * whet * rub + 14 * n,
	}, dt, 17, 1.1)
	j.Head.Transform = B.turn(clamp(neck.at.x, -34, 32), clamp(neck.at.y, -56, 56), clamp(neck.at.z, -32, 32))

	---- its long rump, late (-x lifts it)
	T.spring(rump, {
		x = -7 * run - 3 * run * sin(t * pace * 2) + clamp(1.1 * jerk.Z, -10, 10) - 0.75 * s.x + 3 * breath * live - 9 * rear + 9 * lift - 12 * chop + 6 * sink + off * (-14 + 26 * falls) + 11 * n,
		y = -9 * r.swing - clamp(6 * r.turn, -22, 22) - 1.1 * s.y - 5 * leaf * calm,
		z = 3 * r.swing - 0.5 * s.z,
	}, dt, 8.5, 0.8)
	j.Abdomen.Transform = B.turn(clamp(rump.at.x, -34, 20), clamp(rump.at.y, -30, 30), clamp(rump.at.z, -18, 18))

	---- the jaws
	local c = t - r.clickAt
	local click = c < 0.5 and math.abs(sin(c / 0.5 * 2 * math.pi)) or 0
	T.spring(jaws, { open = 3 + 18 * click + 6 * run + 26 * math.max(slash, lift, sink) + 30 * rear + 7 * rear * sin(t * 31) + 28 * off - 12 * math.max(shut, cut1, cut2, chop, stab) + 12 * n + 8 * whet }, dt, 28, 1.2)
	local open = clamp(jaws.at.open, -10, 38)
	if j.JawR then j.JawR.Transform = B.turn(0, -open, 0) end
	if j.JawL then j.JawL.Transform = B.turn(0, open, 0) end

	---- the blades
	for _, arm in r.arms do
		local k = arm.side
		local p = table.clone(CALM)
		p[1] += 2 * leaf * k
		p[2] += 3 * sin(t * 1.9 + r.seed + k)
		p[3] += 0.25 * breath
		mix(p, READY, r.track * live)
		mix(p, RUN, run * live)
		p[2] += 5 * run * sin(t * pace * 2 + k * 0.6)
		if whet > 0 then
			-- one blade lies still across, the other draws along it
			local up = k == 1
			mix(p, up and { -14 + 9 * rub, -16 + 5 * rub, 7.4 + 0.9 * rub, 0.9, 0.5, 0 } or { -17, -34, 7.8, 0.9, 0.6, 0 }, whet)
		end
		mix(p, OPEN, rear)
		p[2] += 5 * rear * sin(t * 26 + k)
		-- drawn back for its next cut: for the last one both go out wide
		local mine, own = k == first and back1 or back2, k == first and cut1 or cut2
		mix(p, since > (k == first and 0.1 or M.CUTS[2] + 0.1) and WIDE or k == first and OVER or FLAT, mine)
		mix(p, k == first and ACROSS or BACKHAND, own)
		mix(p, HIGH, lift)
		mix(p, BACK, sink)
		if off > 0 then
			mix(p, HIGH, off * (1 - falls))
			mix(p, { 20, 60, 9, 0.9, 0.2, 0 }, off * falls)
		end
		if shut > 0 then
			mix(p, SHUT, shut)
			p[2] += (k == first and 9 or -7) * shut
		end
		mix(p, DOWN, math.max(chop, stab))
		mix(p, LIMP, n)
		local quick = math.max(own, shut * (since < last + 0.3 and 1 or 0), chop * (since < 0.3 and 1 or 0), l < 0.25 and stab or 0)
		T.spring(arm.s, { a = p[1], b = p[2], c = p[3], d = p[4], e = p[5], f = p[6] }, dt, 13 + 12 * math.max(slash, lift, rear) + 30 * quick, 1 + 0.2 * quick)
		local at = arm.s.at
		local out, up = rad(clamp(at.a, -50, 125)), rad(clamp(at.b, -70, 130))
		local spot = pose * (arm.frame.Position + Vector3.new(k * sin(out) * cos(up), sin(up), -cos(out) * cos(up)) * clamp(at.c, 3.8, 9.8))
		-- struck into the ground, where the blow lands
		local dig = math.max(chop * clamp((since + 0.02) / 0.05, 0, 1), stab * clamp(l / 0.05, 0, 1))
		if dig > 0 then
			local mark = chop > 0 and r.spot and base:PointToObjectSpace(r.spot) or Vector3.new(0, r.floor, -7.6)
			if (mark * LEVEL).Magnitude > 12.5 then mark = Vector3.new(0, r.floor, -8.5) end
			spot = spot:Lerp(Vector3.new(mark.X + k * 1.1, mark.Y - 0.55, mark.Z), dig)
		end
		-- else they stay above it
		local least = r.floor + 0.15
		if spot.Y < least then spot = Vector3.new(spot.X, least + (spot.Y - least) * dig, spot.Z) end
		B.place(arm, pose, spot, Vector3.new(k * at.d, at.e, at.f))
	end

	---- the legs
	for _, leg in r.legs do
		local home = leg.tip
		local spot = leg.at and B.spot(r, leg, dt, 2.6, 46 + 40 * blows) or home
		if off > 0.01 then
			-- tucked under it going up, reaching for the ground coming down
			local tuck = Vector3.new(home.X * 0.8, home.Y + 2.1, home.Z + (leg.row == 1 and 1.6 or 2.6))
			local reach = Vector3.new(home.X * 1.05, home.Y + 0.3, home.Z - (leg.row == 1 and 1.2 or 0.2))
			spot = spot:Lerp(pose * tuck:Lerp(reach, falls), off)
			leg.seen = spot
		end
		if n > 0.01 then spot = spot:Lerp(Vector3.new(home.X * 1.13, r.floor, home.Z * 1.1), n * 0.7) end
		B.place(leg, pose, spot)
	end
end
return M
