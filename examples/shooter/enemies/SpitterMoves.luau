-- SALTLINE SpitterMoves: how the Spitter moves on your screen.
-- step(r, dt): r is what SaltlineMobs keeps of each mob. Only for the eyes: where it is and what it hits is the server's. Dead it goes limp (Ragdolls).
-- A tank full of acid on six legs. Its belly is heavier than all the rest: it swings after every step, sags and slops. Its throat gulps. It rears up
-- and shows its fangs when it finds you. Volley: it squats, pumps its belly up over its back and hurls with its whole body, three times.
-- Spray: it rears back with its mouth shut and fills itself, whips forward, and heaves the acid out in pumps that push it back while its whole front swings
-- after you. Empty, it coughs up the last of it, drips, and shakes its head clean. Bite: up, fangs out, and down on you.
local T, B = require(script.Parent:WaitForChild("MobTools")), require(script.Parent:WaitForChild("BugTools"))
local M = {}
local toward, smooth = T.toward, T.smooth
local sin, clamp, random, rad = math.sin, math.clamp, math.random, math.rad
local LEVEL = Vector3.new(1, 0, 1)
local WALK = { lift = 1.25, long = 2.5, quick = 0.16, slow = 0.36, out = 0.6, up = 3.4, down = 3.4, jolt = 1.35, sound = "StepClaw", loud = 1.2 }
M.REAR = 1.35 -- seconds it threatens you
function M.setup(lent) B.setup(lent) end
function M.step(r, dt)
	local j, n, t = r.joints, r.stun, r.t
	if not j.Body or not j.Abdomen or r.down then return end
	local base, live = r.base.CFrame, 1 - n
	if not r.legs then
		local man = r.base.Parent and r.base.Parent:FindFirstChildOfClass("Humanoid")
		r.floor = -r.base.Size.Y / 2 - (man and man.HipHeight or r.hip or 2.6)
		r.legs, r.span = B.legs(r, r.floor)
		for _, leg in r.legs do
			leg.tip += Vector3.new(leg.side * 0.35, 0, ({ -0.4, 0, 0.1 })[leg.row]) -- it stands wide under all that weight
			leg.much = ({ 1.1, 0.9, 1.15 })[leg.row]
		end
		r.trunk, r.neck, r.rump, r.jaws, r.gulp = T.zero("x", "y", "z", "up", "back", "side"), T.zero("x", "y", "z"), T.zero("x", "y", "z"), T.zero("open", "fang"), T.zero("low")
		r.swift, r.swing, r.struck, r.hill, r.side, r.rise = Vector3.zero, 0, 0, 0, 0, 0
		r.peek, r.peekAt, r.gulpAt, r.clickAt = Vector3.zero, 0, t + 1 + 2 * random(), 0
	end
	local trunk, neck, rump, jaws, gulp = r.trunk, r.neck, r.rump, r.jaws, r.gulp
	local step = r.mark and base.Position - r.mark or Vector3.zero
	r.mark = base.Position
	if step.Magnitude < 12 then r.swift = r.swift:Lerp(base:VectorToObjectSpace(step / math.max(dt, 1 / 240)), 1 - math.exp(-14 * dt)) end
	local v = r.swift * LEVEL
	local jerk = (r.swift - r.flow) * LEVEL
	local run = clamp(v.Magnitude / 6, 0, 1)

	---- what it does. since: seconds from the blow
	local what = r.act and r.mob.Attacks[r.act] and r.act or nil
	local spec = what and r.mob.Attacks[what]
	local wind = spec and spec.Wind or 1
	local b = what and t - r.actAt or 99
	local busy, since = r.busy == what and what ~= nil, b - wind
	if what and not busy and since < -0.1 then r.stopped = r.actAt end -- broken off: no blow comes
	if r.stopped == r.actAt then since = 9 end
	-- the volley: r.kick is 1 with each shot that leaves it. It pumps itself full again for the next one
	local draw = what == "Volley" and busy and (since < 0 and smooth(b / (wind * 0.75)) or since < (spec.Count - 1) * spec.Every and 0.9 or 0) or 0
	r.draw = toward(r.draw or 0, draw, dt, 20) * live
	local spat = what == "Volley" and since < 2.4 and r.kick * live or 0
	if spat > 0.8 and t - (r.spatAt or -9) > 0.12 then
		r.spatAt = t
		neck.v.x -= 300
		trunk.v.back -= 13
		trunk.v.x -= 120
		trunk.v.up += 4
		rump.v.x += 260
		gulp.v.low += 9
		if r.near then B.puff(base * Vector3.new(0, r.floor + 0.4, 3), 3) end
	end
	draw = r.draw * (1 - spat)
	-- the stream
	local suck = what == "Spray" and busy and since < -0.09 and smooth(b / (wind * 0.6)) or 0
	local pour = what == "Spray" and busy and since >= 0 and since < spec.Time and 1 or 0
	r.suck, r.pour = toward(r.suck or 0, suck, dt, suck > 0 and 16 or 30) * live, toward(r.pour or 0, pour, dt, pour > 0 and 34 or 12) * live
	if what == "Spray" and busy and since > -0.09 and since < 0.3 and r.whipAt ~= r.actAt then -- the whip: head first, then the body, the belly last
		r.whipAt = r.actAt
		neck.v.x -= 420
		trunk.v.back -= 15
		trunk.v.x -= 100
		rump.v.x += 200
	end
	if pour > 0 and r.pourAt ~= r.actAt then
		r.pourAt, r.dryAt = r.actAt, nil
		if r.near then for _, x in { -4, 4 } do B.puff(base * Vector3.new(x, r.floor + 0.3, 3.6), 4) end end
	end
	suck, pour = r.suck, r.pour
	-- surge: 0 to 1, each heave, in time with the jet (PULSE in AcidFX). spent: how empty it is
	local surge, spent = pour * (0.5 + 0.5 * sin(since * 2.2 * 2 * math.pi + 1.2)), what == "Spray" and since >= 0 and clamp(since / spec.Time, 0, 1) * pour or 0
	-- the last of it comes up, and then it shakes its head
	if r.pourAt == r.actAt and what == "Spray" and since < 9 and since >= spec.Time and not r.dryAt then
		r.dryAt = t
		neck.v.x += 210
		trunk.v.up += 4
		trunk.v.back -= 7
		rump.v.x -= 170
		gulp.v.low += 8
	end
	local dry = t - (r.dryAt or -9)
	local tired = dry < 1.5 and smooth(dry / 0.2) * (1 - smooth((dry - 1.05) / 0.4)) * live * (1 - run) or 0
	local shakes = dry < 1.5 and smooth((dry - 0.42) / 0.12) * (1 - smooth((dry - 0.7) / 0.4)) * live or 0
	-- the bite
	local lift, snap, held = 0, 0, 0
	if what == "Bite" and since < 1 then
		lift = since < -0.1 and smooth(b / (wind * 0.6)) or 0
		snap = since >= -0.1 and since < 0.42 and 1 - smooth((since - 0.14) / 0.28) or 0
		held = since >= 0 and snap or 0
		if since >= -0.02 and r.bitAt ~= r.actAt then
			r.bitAt = r.actAt
			trunk.v.x -= 90
			trunk.v.up -= 6
			trunk.v.back -= 14
			neck.v.x -= 110
			rump.v.x -= 260
			if r.near then for _, x in { -2.4, 2.4 } do B.puff(base * Vector3.new(x, r.floor + 0.3, -5.5), 5) end end
		end
	end
	r.lift, r.snap = toward(r.lift or 0, lift, dt, 24) * live, toward(r.snap or 0, snap, dt, 60) * live
	lift, snap = r.lift, r.snap

	---- it finds you: up in front, legs out, fangs out, all of it shaking
	if r.track > 0.25 and (r.watched or 0) <= 0.25 and run < 0.5 and t - (r.rearAt or -9) > 7 then r.rearAt = t end
	r.watched = r.track
	local q = (t - (r.rearAt or -9)) / M.REAR
	local acts = math.max(lift, snap, r.draw, spat, suck, pour, tired)
	local rear = q < 1 and smooth(q / 0.2) * (1 - smooth((q - 0.78) / 0.2)) * live * (1 - run) * (1 - acts) or 0
	local rage = rear * sin(t * 38)

	---- hits: the belly takes it
	if r.hurt > r.struck + 0.3 and t - (r.struckAt or -9) > 0.12 then
		r.struckAt = t
		local s = random() < 0.5 and -1 or 1
		trunk.v.x += 80
		trunk.v.z += 120 * s
		trunk.v.y += 60 * s
		trunk.v.up -= 6
		trunk.v.back += 6
		neck.v.x += 200
		neck.v.y -= 230 * s
		rump.v.y -= 230 * s
		rump.v.z += 160 * s
		rump.v.x += 90
		jaws.at.open = 32
	end
	r.struck = r.hurt

	---- standing about: it looks round, gulps, chews
	if t > r.peekAt then
		r.peekAt = t + 0.8 + 2.4 * random() ^ 2
		r.peek = Vector3.new(-8 + 14 * random(), -24 + 48 * random(), -7 + 14 * random())
		if random() < 0.45 then r.clickAt = t end
	end
	if t > r.gulpAt then
		r.gulpAt = t + (acts > 0.3 and 0.16 or 1.6 + 2.6 * random())
		gulp.v.low += 6 + 4 * acts
		if acts < 0.3 then
			neck.v.x += 60
			rump.v.x -= 36
		end
	end
	local calm = live * (1 - run) * (1 - math.max(acts, rear))
	local left, high = 0, 0
	if r.goal and r.track > 0.02 then
		local d = base:PointToObjectSpace(r.goal) - Vector3.new(0, -0.8, -4)
		left, high = clamp(math.deg(math.atan2(-d.X, -d.Z)), -46, 46), clamp(math.deg(math.atan2(d.Y, (d * LEVEL).Magnitude)), -30, 24)
	end

	---- the body
	local hill, side, rise, three = B.scurry(r, dt, WALK, v)
	r.hill, r.side, r.rise = toward(r.hill, hill, dt, 8), toward(r.side, side, dt, 8), toward(r.rise, rise, dt, 9)
	r.swing = toward(r.swing, three, dt, 24) -- towards the three feet that stand
	local breath = sin(t * 2.4 + r.seed)
	local shake = 0.3 * pour * sin(t * 46) + 0.5 * suck * suck * sin(t * 40) * clamp((b / wind - 0.45) * 4, 0, 1)
	T.spring(trunk, {
		x = clamp(-1.6 * jerk.Z, -9, 9) - 2 * run + 1 * breath * calm + 15 * rear + 11 * lift - 9 * snap - 9 * draw - 6 * spat + 21 * suck + 2 * pour + 6 * surge - 2 * spent - 5 * tired - 4 * n,
		y = 0.16 * r.peek.Y * calm * (1 - r.track) + 4 * r.swing * run + 0.45 * left * pour + 3 * shakes * sin(t * 24 - 0.7),
		z = clamp(1.4 * jerk.X - 2 * r.turn * run, -9, 9) + 0.1 * left * pour - 3.6 * r.swing + 2 * breath * calm * 0.6 + 6 * n * sin(t * 4.6),
		up = 0.1 * breath * live - 0.1 * run + 0.18 * math.abs(r.swing) + 0.9 * rear + 0.7 * lift - 0.35 * snap - 0.75 * draw + 0.25 * spat + 0.3 * suck - 0.1 * pour - 0.35 * surge + 0.35 * spent - 0.45 * tired - 1.5 * n,
		back = 0.5 * rear + 1.5 * lift - 2.7 * snap + 1 * draw - 1.1 * spat + 0.9 * suck - 0.7 * pour + 0.5 * surge + 1.5 * spent,
		side = 0.16 * r.swing,
	}, dt, 13 + 15 * math.max(snap, spat, 0.35 * pour), 1.1)
	local s = trunk.at
	local tilt = CFrame.new(s.side + 0.05 * shake, s.up + r.rise, s.back + 0.06 * shake) * B.turn(s.x + r.hill + 0.8 * rage + 0.7 * shake, s.y, s.z + r.side + 0.6 * draw * sin(t * 44))
	j.Body.Transform = tilt
	local c0 = j.Body.C0
	local pose = c0 * tilt * c0:Inverse()

	---- the head
	local aim = r.track * live
	T.spring(neck, {
		x = r.peek.X * calm * (1 - r.track) + high * aim * (1 - 0.6 * draw) - 0.7 * s.x * (1 - 0.8 * math.max(snap, spat)) + 9 * rear + 22 * lift - 9 * snap + 20 * draw - 14 * spat + 33 * suck + 10 * pour + 6 * surge - 14 * tired - 14 * n + 1.5 * breath * calm,
		y = r.peek.Y * calm * (1 - r.track) + (left - s.y) * aim * (1 - 0.4 * lift) - 0.6 * s.y * (1 - aim) + 15 * shakes * sin(t * 24) + 7 * n * sin(t * 3.7),
		z = r.peek.Z * calm - 0.7 * s.z - 0.16 * left * pour + 17 * shakes * sin(t * 24 + 0.8),
	}, dt, 20 + 6 * pour + 16 * shakes, 1.1)
	j.Head.Transform = B.turn(clamp(neck.at.x, -34, 34) + 1.2 * shake, clamp(neck.at.y, -48, 48), clamp(neck.at.z, -20, 20))

	---- the belly (-x lifts it): full to the top, on a soft spring. It pumps before every shot and all through the stream
	T.spring(rump, {
		x = -0.55 * s.x + clamp(1.8 * jerk.Z, -13, 13) + 1.8 * breath * live - 0.12 * trunk.v.x + 5 * rear - 15 * draw + 11 * spat - 17 * suck - 3 * pour + 11 * surge + 5 * spent + 4 * tired + 8 * lift - 12 * snap + 9 * n - 2 * run,
		y = -clamp(9 * r.turn, -20, 20) - 0.9 * s.y - 8 * r.swing * (0.3 + 0.7 * run) - 0.2 * neck.at.y * calm,
		z = -1.1 * s.z + clamp(1.6 * jerk.X, -8, 8),
	}, dt, 9.5, 0.42)
	local pump = (7 * draw * sin(t * 19)) + 5 * suck * sin(b * b * 24) + 1.2 * pour * sin(t * 40) + 2.2 * rage
	j.Abdomen.Transform = CFrame.new(0, 0.12 * math.abs(pump) / 7, 0) * B.turn(clamp(rump.at.x + pump, -30, 15), clamp(rump.at.y, -26, 26), clamp(rump.at.z, -18, 18))
	-- the glow in it slops about
	if j.Core then j.Core.Transform = CFrame.new(clamp(-0.004 * rump.v.y, -0.22, 0.22), clamp(0.004 * rump.v.x + 0.06 * breath, -0.22, 0.22), 0) end

	---- throat, jaws, fangs, mouth
	T.spring(gulp, { low = 0.1 + 0.55 * draw + 0.6 * suck + pour * (0.7 - 0.6 * surge) + 0.25 * rear + 0.08 * breath }, dt, 17, 0.6)
	if j.Throat then j.Throat.Transform = CFrame.new(0, -clamp(0.5 * gulp.at.low, -0.15, 0.42), 0.2 * clamp(gulp.at.low, 0, 1)) end
	local c = t - r.clickAt
	local click = c < 0.5 and math.abs(sin(c / 0.5 * 2 * math.pi)) or 0
	T.spring(jaws, {
		open = 3 + 16 * click + 3 * run + 26 * rear + 5 * rage + 34 * lift - 8 * snap + 14 * draw + 36 * spat - 6 * suck + 33 * pour + 6 * surge + 9 * tired + 13 * n,
		fang = 5 * click + 46 * rear + 5 * rage + 58 * lift - 24 * snap + 16 * draw + 40 * spat - 12 * suck + 46 * pour + 8 * surge + 6 * tired + 8 * n + 3 * breath * calm,
	}, dt, 28, 1.1)
	local open, fang = clamp(jaws.at.open, -10, 44), clamp(jaws.at.fang, -26, 66)
	if j.JawR then j.JawR.Transform = B.turn(0, -open, 0) end
	if j.JawL then j.JawL.Transform = B.turn(0, open, 0) end
	if j.FangR then j.FangR.Transform = B.turn(fang, -0.2 * open, 0) end
	if j.FangL then j.FangL.Transform = B.turn(fang, 0.2 * open, 0) end
	if j.Mouth then j.Mouth.Transform = CFrame.new(0, -0.25 * math.max(spat, pour), -0.2 * math.max(spat, pour)) end

	---- the legs
	for _, leg in r.legs do
		local home, k = leg.tip, leg.side
		local spot = B.spot(r, leg, dt, 2.6, 55)
		-- it steps wide before the stream, one row after the other, and holds on
		leg.brace = toward(leg.brace or 0, (suck > 0.3 or pour > 0.3) and 1 or 0, dt, ({ 15, 10, 12 })[leg.row])
		local hold = leg.brace * live * (1 - run)
		if hold > 0.01 then spot += Vector3.new(({ 0.5, 0.5, 0.6 })[leg.row] * k * hold, 3 * hold * (1 - hold), ({ -0.2, 0, 1.1 })[leg.row] * hold) end
		if leg.row == 1 then
			-- up at you when it threatens and before it bites; they come down with its fangs
			local up = math.max(rear, lift)
			if up > 0.001 then
				local wave = 0.5 * sin(t * 15 + 1.6 * k) * rear
				spot = spot:Lerp(pose * (home + Vector3.new(0.9 * k, 5.1 + wave - 0.9 * lift, -1.5)), up)
			end
			if held > 0.001 then spot = spot:Lerp(Vector3.new(home.X * 0.86, r.floor, home.Z - 2.1), held) end
		end
		if n > 0.01 then spot = spot:Lerp(Vector3.new(home.X * 1.1, r.floor + 0.35 * math.max(0, sin(t * 8 + leg.row * 2 + k)), home.Z * 1.05), n * 0.8) end
		B.place(leg, pose, spot)
	end
end
return M
