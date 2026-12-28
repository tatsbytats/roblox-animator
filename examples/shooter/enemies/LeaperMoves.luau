-- SALTLINE LeaperMoves: how the Leaper moves on your screen.
-- step(r, dt): r is what SaltlineMobs keeps of each mob. Only for the eyes: where it is and what it hits is the server's. Dead it goes limp (Ragdolls).
-- A locust, all spring. Its legs are never still, each on its own; the big ones
-- fold and snap behind it. It chirps with a hind leg on its wing, and rocks from side to side to judge how far
-- you are. Leap: folded up like a jack-knife, off with its wings roaring, down on its front legs. Kick: it whirls round and lashes out behind it
-- with both hind legs. Spit: its head goes back, its rump pumps, and it throws its head at you with every drop.
local T, B = require(script.Parent:WaitForChild("MobTools")), require(script.Parent:WaitForChild("BugTools"))
local M = {}
local toward, smooth = T.toward, T.smooth
local sin, clamp, random, rad = math.sin, math.clamp, math.random, math.rad
local LEVEL = Vector3.new(1, 0, 1)
local WALK = { lift = 1.1, long = 2.25, quick = 0.115, slow = 0.27, out = 0.45, up = 3, down = 3, jolt = 1, sound = "StepClaw", loud = 0.7 }
M.REAR = 0.95 -- seconds it threatens you
function M.setup(lent) B.setup(lent) end
function M.step(r, dt)
	local j, n, t = r.joints, r.stun, r.t
	if not j.Body or not j.WingL or r.down then return end
	local base, live = r.base.CFrame, 1 - n
	if not r.legs then
		local man = r.base.Parent and r.base.Parent:FindFirstChildOfClass("Humanoid")
		r.floor = -r.base.Size.Y / 2 - (man and man.HipHeight or r.hip or 2.4)
		r.legs, r.span = B.legs(r, r.floor)
		for _, leg in r.legs do
			-- they stand a little wider than it is built, the front ones ahead, the hind ones behind; those go up highest
			leg.tip += Vector3.new(leg.side * ({ 0.55, 0.5, 0.7 })[leg.row], 0, ({ -0.1, 0.1, 0.5 })[leg.row])
			leg.much = ({ 0.8, 0.7, 1.5 })[leg.row]
		end
		r.trunk, r.neck, r.rump, r.jaws, r.wings = T.zero("x", "y", "z", "up", "back", "side"), T.zero("x", "y", "z"), T.zero("x", "y", "z"), T.zero("open"), T.zero("open", "lift")
		r.swift, r.swing, r.struck, r.hill, r.side, r.rise, r.off, r.about, r.flick = Vector3.zero, 0, 0, 0, 0, 0, 0, 0, 0
		r.peek, r.peekAt, r.chirpAt, r.clickAt, r.landAt, r.chirps = Vector3.zero, 0, t + 1.5 + 3 * random(), 0, -9, 1
	end
	local trunk, neck, rump, jaws, wings = r.trunk, r.neck, r.rump, r.jaws, r.wings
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
	if what and not busy and since < -0.1 then r.stopped = r.actAt end -- broken off: no blow comes
	if r.stopped == r.actAt then since = 9 end
	local sink, air = 0, false
	if what == "Leap" then
		sink = busy and since < 0 and smooth(b / (wind * 0.65)) or 0
		air = busy and since >= 0 and (since < 0.15 or (not r.near and since < 0.7) or r.near and B.ground(base * Vector3.new(0, r.floor, 0), 0.5, 1.2) == nil)
	end
	r.sink = toward(r.sink or 0, sink, dt, 36) * live
	sink = r.sink
	if air then
		if not r.flying then
			r.flying = true
			trunk.v.up += 12
			trunk.v.x += 150
			rump.v.x += 300
			if r.near then for _, x in { -2.2, 0, 2.2 } do B.puff(base * Vector3.new(x, r.floor + 0.3, 2.4), 5) end end
		end
		for _, leg in r.legs do leg.at, leg.u = nil, nil end
	elseif r.flying then
		r.flying, r.landAt = false, t
		trunk.v.up -= 20
		trunk.v.x -= 50
		rump.v.x -= 380
		neck.v.x -= 110
		if r.near then for _, x in { -2, 2 } do B.puff(base * Vector3.new(x, r.floor + 0.3, -2.6), 6) end end
	end
	r.off = toward(r.off, air and 1 or 0, dt, air and 26 or 40)
	local off, falls = r.off, clamp(0.5 - r.swift.Y / 60, 0, 1)
	local l = t - r.landAt
	local crash = l < 0.5 and 1 - smooth((l - 0.12) / 0.38) or 0
	-- the kick: half way round, both hind legs out, the other half
	local dip, lash = 0, 0
	local round = r.about > 180 and 360 or 0
	if what == "Kick" and since < 0.75 and r.turned ~= r.actAt then
		if since < 0 and not busy then round = r.about
		elseif since < 0.24 then round = 180 * smooth((b - 0.06) / (wind * 0.74))
		else round = 180 + 180 * smooth((since - 0.24) / 0.36) end
		dip = since < -0.05 and smooth(b / 0.1) or 0
		lash = since >= -0.05 and since < 0.3 and 1 - smooth((since - 0.13) / 0.17) or 0
		if r.kickAt ~= r.actAt then r.kickAt, r.whirl, r.kicked = r.actAt, random() < 0.5 and 1 or -1, false end
		if since >= -0.03 and not r.kicked then
			r.kicked = true
			trunk.v.back -= 9
			trunk.v.x -= 110
			rump.v.x -= 260
			if r.near then B.puff(base * Vector3.new(0, r.floor + 0.4, 0), 6) end
		end
	end
	r.about = math.abs(round - r.about) > 0.05 and toward(r.about, round, dt, 48) or round
	if r.about > 359 then r.about, round, r.turned = 0, 0, r.actAt end
	local spin = sin(rad(clamp(r.about / 2, 0, 180))) -- 1 with its back to you
	dip, lash = dip * live, lash * live
	-- the spit: r.kick is 1 with each drop that leaves it
	local draw = what == "Spit" and busy and (since < 0 and smooth(b / (wind * 0.7)) or 0.75) or 0
	r.draw = toward(r.draw or 0, draw, dt, 26) * live
	local spat = what == "Spit" and since < 1.2 and r.kick * live or 0
	if spat > 0.8 and t - (r.spatAt or -9) > 0.12 then
		r.spatAt = t
		neck.v.x -= 330
		trunk.v.back += 7
		rump.v.x += 220
	end
	draw = r.draw * (1 - spat)

	---- it finds you: up on its hind legs, wings wide and roaring
	if r.track > 0.25 and (r.watched or 0) <= 0.25 and run < 0.4 and t - (r.rearAt or -9) > 6 then r.rearAt = t end
	r.watched = r.track
	local q = (t - (r.rearAt or -9)) / M.REAR
	local acts = math.max(sink, off, crash, dip, lash, spin, r.draw, spat)
	local rear = q < 1 and smooth(q / 0.2) * (1 - smooth((q - 0.76) / 0.22)) * live * (1 - run) * (1 - acts) or 0

	---- hits: it starts, and its wings fly open a moment
	if r.hurt > r.struck + 0.3 and t - (r.struckAt or -9) > 0.12 then
		r.struckAt, r.flick = t, 1
		local s = random() < 0.5 and -1 or 1
		trunk.v.x += 130
		trunk.v.z += 170 * s
		trunk.v.y += 110 * s
		trunk.v.up += 5
		trunk.v.back += 8
		neck.v.x += 240
		neck.v.y -= 260 * s
		rump.v.y -= 240 * s
		jaws.at.open = 30
	end
	r.struck = r.hurt
	r.flick *= math.exp(-6 * dt)

	---- standing about
	if t > r.peekAt then
		r.peekAt = t + 0.4 + 1.6 * random() ^ 2
		r.peek = Vector3.new(-6 + 14 * random(), -26 + 52 * random(), -9 + 18 * random())
		if random() < 0.35 then r.clickAt = t end
	end
	local calm = live * (1 - run) * (1 - math.max(acts, rear))
	if t > r.chirpAt + 1.9 then r.chirpAt, r.chirps = t + 2.5 + 4 * random(), random() < 0.5 and 1 or -1 end
	local chirp = t > r.chirpAt and smooth((t - r.chirpAt) / 0.2) * (1 - smooth((t - r.chirpAt - 1.6) / 0.25)) * calm * (1 - r.track) or 0
	local rasp = sin((t - r.chirpAt) * 30) * (0.45 + 0.55 * math.max(0, sin((t - r.chirpAt) * 11)))
	local left, high = 0, 0
	if r.goal and r.track > 0.02 then
		local d = base:PointToObjectSpace(r.goal)
		left, high = clamp(math.deg(math.atan2(-d.X, -d.Z)), -40, 40), clamp(math.deg(math.atan2(d.Y, (d * LEVEL).Magnitude)), -20, 26)
	end

	---- the body
	local hill, side, rise, three = 0, 0, 0, 0
	if not air and spin < 0.02 then
		hill, side, rise, three = B.scurry(r, dt, WALK, v)
	elseif not air then
		for _, leg in r.legs do leg.at, leg.u = nil, nil end
	end
	r.hill, r.side, r.rise = toward(r.hill, hill, dt, 9), toward(r.side, side, dt, 9), toward(r.rise, rise, dt, 10)
	r.swing = toward(r.swing, three, dt, 30) -- towards the three feet that stand
	local breath = sin(t * 4 + r.seed)
	local sway = sin(t * 2.3 + r.seed) * calm * (0.35 + 0.65 * r.track) -- it peers
	T.spring(trunk, {
		x = clamp(-1 * jerk.Z, -11, 11) * (1 - spin) - 3 * run + 1 * breath * calm + 11 * sink + off * (24 - 34 * falls) - 7 * crash + 21 * rear + 4 * dip - 21 * lash + 13 * draw - 9 * spat - 5 * n,
		y = 0.2 * r.peek.Y * calm * (1 - r.track) + 5 * r.swing,
		z = clamp(1.1 * jerk.X - 2 * r.turn * run, -12, 12) * (1 - spin) - 3 * r.swing - 5 * sway + 3 * chirp * r.chirps + 5 * n * sin(t * 6),
		up = -0.1 * run + 0.2 * math.abs(r.swing) + 0.05 * breath * live - 1.35 * sink - 1.15 * crash + 0.8 * rear - 0.55 * dip + 0.35 * lash - 0.25 * draw - 1.35 * n,
		back = 0.9 * sink - 0.7 * crash + 0.5 * rear + 0.9 * lash + 0.7 * draw - 0.7 * spat,
		side = 0.75 * sway,
	}, dt, 15 + 14 * math.max(crash, lash, spat), 1.15)
	local s = trunk.at
	local tense = (0.8 * sink + 0.5 * dip + 0.5 * draw) * sin(t * 50)
	local whirl = CFrame.Angles(0, rad(r.about * (r.whirl or 1)), 0)
	local tilt = whirl * CFrame.new(s.side, s.up + r.rise, s.back) * B.turn(s.x + r.hill + tense, s.y, s.z + r.side)
	j.Body.Transform = tilt
	local c0 = j.Body.C0
	local pose, flat = c0 * tilt * c0:Inverse(), c0 * whirl * c0:Inverse()

	---- the head
	local face = (1 - spin)
	T.spring(neck, {
		x = (r.peek.X * calm * (1 - r.track) + high * r.track * live) * face - 0.6 * s.x * (1 - 0.7 * math.max(crash, spat)) + 5 * sink + 9 * crash + 19 * draw - 15 * spat - 8 * lash - 12 * n,
		y = (r.peek.Y * calm * 0.7 * (1 - r.track) + left * r.track * live) * face - 0.8 * s.y + 8 * n * sin(t * 4.4),
		z = r.peek.Z * calm - 0.7 * s.z,
	}, dt, 23, 1.1)
	j.Head.Transform = B.turn(clamp(neck.at.x, -26, 34), clamp(neck.at.y, -42, 42), clamp(neck.at.z, -22, 22))

	---- its rump (-x lifts it). It pumps before it spits
	T.spring(rump, {
		x = -4 * run - 0.05 * trunk.v.x + clamp(1.3 * jerk.Z, -12, 12) * face - 0.5 * s.x + 2.6 * breath * live + 7 * sink + off * (-13 + 24 * falls) - 14 * crash + 8 * rear - 12 * lash + (11 + 9 * sin(t * 21)) * draw - 12 * spat + 9 * n,
		y = -clamp(6 * r.turn, -20, 20) * face - 1 * s.y - 9 * r.swing - 6 * sway,
		z = -0.4 * s.z,
	}, dt, 12, 0.78)
	j.Abdomen.Transform = B.turn(clamp(rump.at.x, -36, 24), clamp(rump.at.y, -28, 28), clamp(rump.at.z, -16, 16))

	---- the jaws
	local c = t - r.clickAt
	local click = c < 0.36 and math.abs(sin(c / 0.36 * 2 * math.pi)) or 0
	T.spring(jaws, { open = 3 + 18 * click + 5 * run + 14 * sink + 24 * rear + 6 * rear * sin(t * 34) + 20 * off + 32 * draw + 38 * spat - 10 * crash + 11 * n }, dt, 32, 1.2)
	local open = clamp(jaws.at.open, -10, 40)
	if j.JawR then j.JawR.Transform = B.turn(0, -open, 0) end
	if j.JawL then j.JawL.Transform = B.turn(0, open, 0) end

	---- the wings: shut like a knife, or open and roaring
	local roar = math.max(off, rear, 0.75 * lash, 0.5 * r.flick * live)
	T.spring(wings, { open = 74 * roar + 5 * sink + 7 * chirp + 5 * run + 26 * n, lift = 24 * roar - 3 * sink - 7 * n + 2 * chirp }, dt, 24, 1)
	local wide, up = clamp(wings.at.open, -2, 92), wings.at.lift
	local beat = clamp(roar * 1.2, 0, 1)
	for name, k in { WingR = 1, WingL = -1 } do j[name].Transform = B.turn(up + 34 * beat * sin(t * 66) + 2.5 * chirp * rasp, k * wide, 0) end
	for name, k in { FanR = 1, FanL = -1 } do if j[name] then j[name].Transform = B.turn(0.8 * up + 30 * beat * sin(t * 66 - 1.1), k * wide * 1.12, 0) end end

	---- the legs
	for _, leg in r.legs do
		local home, k, hind = leg.tip, leg.side, leg.row == 3
		local spot
		if leg.at then
			spot = B.spot(r, leg, dt, hind and 2.8 or 2, 60)
		else
			-- whirling round: they patter along underneath it
			spot = flat * home + Vector3.new(0, 0.9 * math.max(0, sin(rad(r.about * 3) + leg.row * 2 + k)) * (1 - lash) * (r.about % 180 > 4 and 1 or 0), 0)
			leg.seen = spot
		end
		if off > 0.01 then
			-- off: the hind legs straight out behind it. Down: folded, the front ones first
			local gone = hind and Vector3.new(k * 1.5, -1.9, 10.6) or Vector3.new(home.X * 0.62, home.Y + 1.7, home.Z + (leg.row == 1 and 1.2 or 2))
			local reach = hind and Vector3.new(home.X * 1.1, home.Y + 1.5, home.Z + 0.8) or Vector3.new(home.X * 1.1, home.Y + 0.2, home.Z - 1)
			spot = spot:Lerp(pose * gone:Lerp(reach, falls), off)
			leg.seen = spot
		end
		if lash > 0.001 and hind then
			spot = spot:Lerp(pose * Vector3.new(k * 1.25, 0.7, 11.2), lash)
			leg.seen = spot
		end
		if chirp > 0.001 and hind and k == r.chirps then spot = spot:Lerp(pose * (home + Vector3.new(-0.3 * k, 1.5 + 0.55 * rasp, -0.7 + 0.35 * rasp)), chirp) end
		if rear > 0.001 and leg.row == 1 then spot = spot:Lerp(pose * (home + Vector3.new(0.5 * k, 1.1 + 0.25 * sin(t * 19 + k), -0.5)), rear) end
		if n > 0.01 then spot = spot:Lerp(Vector3.new(home.X * 1.14, r.floor + 0.3 * math.max(0, sin(t * 11 + leg.row * 2 + k)), home.Z * 1.08), n * 0.8) end
		B.place(leg, pose, spot)
	end
end
return M
