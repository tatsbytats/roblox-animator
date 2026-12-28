-- SALTLINE BuzzerMoves: how the Buzzer moves on your screen.
-- step(r, dt): r is what SaltlineMobs keeps of each mob. Only for the eyes: where it flies and what it hits is the server's. Dead it goes limp (Ragdolls).
-- A wasp as big as you. It never hangs still: it jumps from spot to spot in the air, its head snaps round, its legs dangle and its tail comes after,
-- always a little late. To go it tips onto its nose with its legs swept back, to stop it rears up and everything swings forward. It finds you: up on
-- its tail, legs wide, two stabs at the air. Then it swings from side to side in front of you.
-- Squirt: tail drawn far back, then thrown under it until the stinger looks at you, and each drop kicks it back. Sting: it climbs away and coils up,
-- trembling, comes down nose first, turns over at the last moment and hits with the stinger, twice, and tears itself loose.
-- Badly hurt it hangs low on one tired wing and drops now and then.
local T = require(script.Parent:WaitForChild("MobTools"))
local M = {}
local bend, toward, smooth, spring = T.bend, T.toward, T.smooth, T.spring
local rad, sin, cos, clamp, random, pi, abs = math.rad, math.sin, math.cos, math.clamp, math.random, math.pi, math.abs
local LEVEL = Vector3.new(1, 0, 1)
local footing, puff = nil, function(_, _) end
M.REAR = 1.25 -- seconds it threatens you
function M.setup(lent) footing, puff = lent.footing or lent.ground, lent.puff or puff end
-- What it does with itself, and how many seconds that takes
local MOODS = { groom = 2.3, rub = 1.7, shake = 0.8, pump = 1.5, stretch = 2.1, dip = 1.2, zip = 1, listen = 1.5 }
local CALM, WATCH = { "groom", "groom", "rub", "shake", "pump", "stretch", "dip", "zip", "listen" }, { "zip", "zip", "pump", "shake", "dip" }
-- 0, up to 1 and down to 0 again: u from a to b, c to d
local function hill(u, a, b, c, d) return smooth((u - a) / (b - a)) * (1 - smooth((u - c) / (d - c))) end

function M.step(r, dt)
	local j, n, t = r.joints, r.stun, r.t
	if not j.Body or not j.Abd3 or not j.Head or r.down then return end
	local base, live = r.base.CFrame, 1 - n
	if not r.hull then
		r.hull, r.neck, r.jaws = T.zero("x", "y", "z", "side", "up", "back"), T.zero("x", "y", "z"), T.zero("open")
		r.tail = T.zero("x1", "x2", "x3", "y1", "y2", "y3")
		r.limbs, r.blades = {}, {}
		for _, side in { 1, -1 } do
			local s = side == 1 and "R" or "L"
			for row = 1, 3 do table.insert(r.limbs, { side = side, row = row, thigh = j[`Thigh{s}_{row}`], shin = j[`Shin{s}_{row}`], s = T.zero("x", "y", "s", "f"), at = row * 1.9 + side }) end
			for k = 1, 2 do table.insert(r.blades, { side = side, k = k, joint = j[`Wing{s}_{k}`], part = j[`Wing{s}_{k}`] and j[`Wing{s}_{k}`].Part1 }) end
		end
		r.swift, r.beat, r.power, r.struck, r.kicked = Vector3.zero, r.seed, 1, 0, 0
		r.spotAt, r.spot3, r.peekAt, r.peek = 0, Vector3.zero, 0, Vector3.zero
		r.moodNext, r.moodAt, r.moodSide, r.moodDone, r.worn, r.wornAt = t + 0.8 + 2 * random(), -9, 1, 0, r.worn or 0, 0
	end
	local hull, neck, tail, jaws = r.hull, r.neck, r.tail, r.jaws
	local step = r.mark and base.Position - r.mark or Vector3.zero
	r.mark = base.Position
	if step.Magnitude < 12 then r.swift = r.swift:Lerp(base:VectorToObjectSpace(step / math.max(dt, 1 / 240)), 1 - math.exp(-16 * dt)) end
	local v, jerk = r.swift, r.swift - r.flow
	local fast = (v * LEVEL).Magnitude
	-- worn: 0 to 1, how badly it is hurt
	if t > r.wornAt then
		r.wornAt = t + 0.3
		local model = r.base.Parent
		local full, now = model and model:GetAttribute("MaxHealth"), model and model:GetAttribute("Health")
		r.wornTo = r.frail or full and now and full > 0 and clamp((0.55 - now / full) / 0.3, 0, 1) or 0
	end
	r.worn = toward(r.worn, r.wornTo or 0, dt, 2)
	local worn = r.worn * live

	---- what it does. since: seconds from the blow
	local spec = r.mob and r.act and r.mob.Attacks[r.act]
	local what = spec and r.act or nil
	local wind = spec and spec.Wind or 1
	local b = what and t - r.actAt or 99
	local busy, since = what ~= nil and r.busy == what, b - wind
	if what and not busy and since < -0.1 then r.stopped = r.actAt end -- broken off: no blow comes
	if r.stopped == r.actAt then since = 9 end
	if what and r.wasBusy and not busy then r.leftAt = t end
	r.wasBusy = busy
	local left = t - (r.leftAt or -9)

	-- the squirt. draw: its tail goes back. set: the stinger looks at you. spent: empty
	local draw, set, spent = 0, 0, 0
	if what == "Squirt" and busy then
		draw = since < 0 and hill(b, 0, 0.3 * wind, 0.44 * wind, 0.62 * wind) or 0
		set = smooth((b - 0.46 * wind) / (0.3 * wind))
		if b > 0.46 * wind and r.thrownAt ~= r.actAt then
			r.thrownAt = r.actAt
			hull.v.x += 230
			hull.v.back -= 9
			tail.v.x2 += 260
			tail.v.x3 += 420
		end
	elseif not r.mob then
		set = smooth(r.aim) -- Lantern Hunt's
	end
	if what == "Squirt" and not busy and r.stopped ~= r.actAt then spent = hill(left, 0, 0.18, 0.7, 1.15) * live end
	r.draw, r.set = toward(r.draw or 0, draw, dt, 26) * live, toward(r.set or 0, set, dt, set > 0.5 and 24 or 11) * live
	draw, set = r.draw, r.set

	-- the sting. coil: it climbs away from you. dart: nose first. stab: stinger first
	local coil, dart, stab = 0, 0, 0
	if what == "Sting" and busy then
		if since < 0 then
			coil = smooth(b / (0.6 * wind))
			r.diveFor = nil
		else
			if not r.diveFor then
				r.diveFor = r.spot and clamp((base.Position - r.spot).Magnitude / spec.Speed, 0.25, 1) or 0.35
				hull.v.x -= 420
				hull.v.back -= 34
				tail.v.x1 -= 300
				tail.v.x2 -= 380
			end
			-- it turns over when it is that close, so the stinger is there first
			local close = r.spot and (base.Position - r.spot - Vector3.new(0, spec.Low, 0)).Magnitude < 16 or since > r.diveFor - 0.17
			if close then r.closeAt = r.actAt end
			stab = r.closeAt == r.actAt and 1 or 0
			dart = 1 - stab
			if stab == 1 and r.turnedAt ~= r.actAt then
				r.turnedAt = r.actAt
				hull.v.x += 900
				tail.v.x1 += 420
				tail.v.x2 += 520
				tail.v.x3 += 300
			end
			-- in it goes, and once more
			local k = since - r.diveFor
			if k > -0.03 and r.stungAt ~= r.actAt then
				r.stungAt = r.actAt
				tail.v.x2 += 330
				tail.v.x3 += 560
				hull.v.up -= 7
				neck.v.x += 300
				jaws.at.open = 34
				if r.near and footing then
					local hit = workspace:Raycast(base.Position, Vector3.new(0, -9, 0), footing)
					if hit then puff(hit.Position + Vector3.new(0, 0.3, 0), 6) end
				end
			elseif k > 0.13 and r.stungTwice ~= r.actAt then
				r.stungTwice = r.actAt
				tail.v.x2 += 200
				tail.v.x3 += 460
				hull.v.up -= 5
			end
		end
	end
	r.coil = toward(r.coil or 0, coil, dt, coil > 0 and 15 or 40) * live
	r.dart, r.stab = toward(r.dart or 0, dart, dt, 34) * live, toward(r.stab or 0, stab, dt, stab > 0 and 30 or 9) * live
	coil, dart, stab = r.coil, r.dart, r.stab
	-- it tears itself loose and climbs
	local pull = what == "Sting" and not busy and r.stungAt == r.actAt and hill(left, 0, 0.12, 0.45, 1.1) * live or 0
	if pull > 0.3 and r.pulledAt ~= r.actAt then
		r.pulledAt = r.actAt
		hull.v.x += 210
		hull.v.z += 190 * (random() < 0.5 and -1 or 1)
		hull.v.up += 9
		tail.v.x3 -= 160
		r.moodWant, r.moodNext = "shake", t + 0.75
	end

	---- it finds you: up on its tail, legs wide, two stabs, and down
	if r.track > 0.25 and (r.watched or 0) <= 0.25 and t - (r.rearAt or -9) > 7 then r.rearAt, r.stabs = t, 0 end
	r.watched = r.track
	local acts = math.max(draw, set, coil, dart, stab, pull)
	local free = live * (1 - acts)
	local q = (t - (r.rearAt or -9)) / M.REAR
	local rear = q < 1 and hill(q, 0, 0.16, 0.7, 0.86) * free or 0
	if q < 0.7 and free > 0.5 and q > 0.26 + 0.2 * (r.stabs or 9) and (r.stabs or 9) < 2 then
		r.stabs += 1
		tail.v.x2 += 330
		tail.v.x3 += 620
		hull.v.up -= 4
		jaws.at.open = 36
	end
	if q > 0.74 and q < 1 and free > 0.5 and r.snapAt ~= r.rearAt then
		r.snapAt = r.rearAt
		hull.v.x -= 330
		hull.v.back -= 17
	end

	---- each drop throws it back
	if r.kick > r.kicked + 0.3 then
		hull.v.back += 11
		hull.v.up += 3
		hull.v.x += 130
		hull.v.z += (random() - 0.5) * 170
		tail.v.x2 += 230
		tail.v.x3 -= 520
		neck.v.x -= 170
		for _, l in r.limbs do l.s.v.y += 190 l.s.v.x += 90 * random() end
	end
	r.kicked = r.kick
	---- a hit sends it reeling: it is light
	if r.hurt > r.struck + 0.3 and t - (r.struckAt or -9) > 0.1 then
		r.struckAt = t
		local s = random() < 0.5 and -1 or 1
		hull.v.z += 270 * s
		hull.v.y += 170 * s
		hull.v.x += 120
		hull.v.side -= 9 * s
		hull.v.up -= 8
		hull.v.back += 7
		neck.v.y -= 330 * s
		neck.v.x += 160
		tail.v.y1 -= 260 * s
		tail.v.y2 -= 340 * s
		tail.v.x3 -= 380
		jaws.at.open = 30
		for _, l in r.limbs do l.s.v.x += 260 + 160 * random() l.s.v.y += 300 * (random() - 0.5) end
		if random() < 0.45 and t > (r.angryAt or 0) then r.angryAt, r.moodNext, r.moodWant = t + 1.6, t + 0.3, random() < 0.6 and "zip" or "shake" end
	end
	r.struck = r.hurt
	local reel = math.exp(-5 * (t - (r.struckAt or -9)))

	---- left alone
	local calm = free * (1 - rear) * clamp(1.4 - fast / 8, 0, 1)
	if calm < 0.25 then
		if r.mood then r.mood, r.moodNext = nil, t + 0.4 + random() end
	elseif not r.mood and t > r.moodNext and q > 1 then
		local list = r.track > 0.3 and WATCH or CALM
		local name = r.moodWant or list[random(#list)]
		if name == r.moodWas and not r.moodWant then name = list[random(#list)] end
		r.moodWant, r.moodWas = nil, name
		r.mood, r.moodAt, r.moodSide, r.moodDone = name, t, random() < 0.5 and -1 or 1, 0
	end
	-- what that adds. h: head, b: body, a: tail. Of the legs: groom and rub are 0 to 1
	local hx, hy, hz, bx, bz, up_, ax, gape, still, wag, groom, rub, reach_, gust = 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
	local side = r.moodSide
	if r.mood then
		local u = (t - r.moodAt) / MOODS[r.mood]
		local on = hill(u, 0, 0.16, 0.82, 1) * calm
		if r.mood == "groom" then
			-- both front feet over its face, again and again
			groom = on
			hx, hy, hz, gape, bx = (-13 + 7 * sin(t * 15)) * on, 9 * sin(t * 3.7) * on, 9 * side * on, (9 + 8 * sin(t * 15)) * on, 5 * on
		elseif r.mood == "rub" then
			rub = on
			bx, ax = -6 * on, -10 * on
		elseif r.mood == "shake" then
			wag = hill(u, 0, 0.2, 0.45, 0.95) * calm
			gape = 12 * wag
		elseif r.mood == "pump" then
			-- its tail works, and the stinger shows
			if u > 0.1 + 0.2 * r.moodDone and r.moodDone < 4 then
				r.moodDone += 1
				tail.v.x2 += 170
				tail.v.x3 += 400
				hull.v.up -= 1.6
			end
			bx = 7 * on
		elseif r.mood == "stretch" then
			-- everything straight back, then everything forward, with a yawn
			reach_ = -hill(u, 0, 0.22, 0.4, 0.56) * calm + 0.8 * hill(u, 0.46, 0.66, 0.78, 1) * calm
			ax, bx, gape, hx = 34 * math.min(reach_, 0) + 12 * math.max(reach_, 0), 11 * reach_, 32 * math.max(0, reach_), 13 * abs(reach_)
		elseif r.mood == "dip" then
			-- its wings miss a beat
			if r.moodDone == 0 and u > 0.06 then
				r.moodDone = 1
				hull.v.up -= 15
				hull.v.z += 130 * side
				for _, l in r.limbs do l.s.v.x += 230 end
			elseif r.moodDone == 1 and u > 0.3 then
				r.moodDone = 2
				hull.v.up += 13
				hull.v.x += 110
			end
			gust = u < 0.24 and -0.7 or 0.7 * (1 - smooth((u - 0.3) / 0.5))
		elseif r.mood == "zip" then
			-- off to one side, a stop, and back
			if r.moodDone < 2 and u > 0.05 + 0.5 * r.moodDone then
				r.moodDone += 1
				local s = r.moodDone == 1 and side or -side
				hull.v.side += 17 * s
				hull.v.z -= 210 * s
				r.spot3, r.spotAt = r.moodDone == 1 and Vector3.new(0.85 * s, 0.25, 0) or Vector3.zero, t + 0.42
			end
			gust = 0.4 * on
		elseif r.mood == "listen" then
			still = on
			hx, hy, hz = 9 * on, 26 * side * on, 15 * side * on
		end
		if u >= 1 then r.mood, r.moodNext = nil, t + 0.35 + (r.track > 0.3 and 1.2 or 1.7) * random() end
	end
	local quiet = 1 - 0.85 * still
	-- it holds one spot in the air, then it is at another
	if t > r.spotAt then
		r.spotAt = t + 0.22 + 0.75 * random() ^ 1.5
		r.spot3 = Vector3.new(random() - 0.5, (random() - 0.5) * 0.9, (random() - 0.5) * 0.7) * (1 + 0.35 * r.track)
	end
	if t > r.peekAt then
		r.peekAt = t + (random() < 0.35 and 0.22 or 0.6 + 1.6 * random() ^ 2)
		r.peek = Vector3.new(-16 + 26 * random(), -42 + 84 * random(), -13 + 26 * random())
	end
	local hang, go = (1 - smooth(fast / 11)) * (1 - math.max(dart, stab)), clamp(-v.Z / 17, 0, 1) * (1 - acts)
	local spots = r.spot3 * quiet * live * (0.35 + 0.65 * hang) * (1 - 0.8 * acts)
	-- in front of you it swings from side to side, looking for a way in
	local cast = r.track * free * (1 - rear) * hang * (1 - worn)
	local swing = sin(t * 4.6 + r.seed)

	---- wings: too quick to see
	local cough = n > 0.15 and (sin(t * 23) + sin(t * 9.1) > 0.2 and 0.25 or 1) or 1 -- stunned they miss half their beats
	local lame = worn > 0.05 and (sin(t * 13) + sin(t * 5.3) > 0.9 and 0.5 or 1) or 1
	local power = clamp(1 + 0.03 * (jerk.Magnitude + v.Y) + 0.35 * coil + 0.45 * pull + 0.25 * rear + 0.3 * set + gust - 0.4 * dart - 0.35 * reel, 0.25, 1.5) * (1 - 0.45 * n) * cough
	r.power = toward(r.power, power, dt, 22)
	r.beat += dt * (152 + 16 * sin(t * 1.7 + r.seed) - 40 * n - 30 * coil)
	local open = 9 * coil + 10 * rear + 7 * stab - 9 * n - 4 * worn
	local back = -34 * dart - 11 * go + 12 * math.max(coil, stab) -- swept
	for _, w in r.blades do
		local tired = w.side == 1 and 1 - (0.42 * worn) * (lame < 1 and 1.6 or 1) or 1
		local a = r.beat - (w.k == 2 and 0.8 or 0)
		local wide = (w.k == 1 and 35 or 29) * r.power * tired
		bend(w.joint, (w.k == 1 and 10 or 5) + open + wide * sin(a) - 9 * (1 - tired), (back + 9 * r.power * cos(a)) * w.side, -21 * r.power * cos(a) * w.side)
		if w.part then w.part.LocalTransparencyModifier = r.near and 0.42 * clamp(r.power, 0, 1) or 0 end -- the blur
	end
	local hum = r.near and r.power * 0.55 or 0

	---- the body
	local shiver = coil * coil * sin(t * 61) + rear * 0.7 * sin(t * 53)
	local sag = worn * math.max(0, sin(t * 1.9 + r.seed) + sin(t * 3.1)) ^ 2 * 0.35
	spring(hull, {
		x = (12 * hang + clamp(1.35 * v.Z, -27, 15) * (1 - math.max(dart, stab)) + clamp(1.3 * jerk.Z, -16, 30) * (1 - math.max(dart, stab)) - 3 * cast + bx + 5 * worn) * live
			+ 30 * rear - 17 * draw + 34 * set + 6 * spent + 32 * coil - 40 * dart + 42 * stab + 8 * pull + n * (20 + 11 * sin(t * 6.1)),
		y = (0.25 * r.peek.Y * calm * (1 - r.track) * quiet + 5 * cast * cos(t * 4.6 + r.seed)) * live + 26 * n * sin(t * 2.7),
		z = (clamp(-1.2 * v.X - 1.1 * jerk.X + 7 * r.turn * clamp(fast / 8, 0.25, 1), -38, 38) * (1 - 0.7 * dart) - 12 * cast * cos(t * 4.6 + r.seed) + bz - 9 * spots.X
			- worn * (9 + 7 * sag * 4)) * live + n * (18 * sin(t * 4.9) + 9),
		side = spots.X + 0.62 * cast * swing + n * 0.7 * sin(t * 2.7),
		up = spots.Y + 0.16 * sin(t * 2.3 + r.seed) * quiet - 0.02 * clamp(v.Y, -12, 12) + up_ + 0.25 * cast * abs(swing) + 0.5 * rear + 0.45 * draw + 1.5 * coil + 1.3 * stab - 0.35 * spent - 0.6 * worn - 0.9 * sag - 2.1 * n + 1.5 * pull,
		back = spots.Z + 0.6 * rear + 0.9 * draw + 0.35 * set + 2.2 * coil + 2.2 * stab,
	}, dt, 11 + 12 * math.max(dart, stab), 0.95)
	local p = hull.at
	-- too quick for the springs: these go on top
	local tremble, shake = hum * 0.8, t * 41
	j.Body.Transform = CFrame.new(p.side, p.up, p.back)
		* CFrame.fromEulerAnglesYXZ(rad(p.x + tremble * sin(t * 97) + 1.6 * shiver), rad(p.y), rad(p.z + tremble * sin(t * 83) + 11 * wag * sin(shake) + 1.8 * shiver))

	---- the tail. aim: what the stinger looks at, degrees up
	local aim = 0
	if set > 0.01 then
		local goal = r.goal and base:PointToObjectSpace(r.goal) or Vector3.new(0, -8, -30)
		local far = math.max(6, (goal * LEVEL).Magnitude)
		aim = clamp(math.deg(math.atan((goal.Y + 2.5 + 8 + 0.6 * far) / far)), -20, 48) -- its drops go up first
	end
	local breath = quiet * live * (0.6 + 0.8 * worn + 0.6 * r.track) * math.max(0, sin(t * (5.2 + 2 * worn) + r.seed)) ^ 2
	local lagX, lagY = clamp(0.9 * jerk.Z, -20, 26), clamp(-3.4 * r.turn + 0.7 * jerk.X, -24, 24)
	local loose = (1 - acts) * (1 - rear)
	local x1 = (-3 - 15 * go + lagX * 0.5 + 0.4 * ax) * loose - 6 * spent - 20 * draw + 15 * set + 12 * rear + 17 * coil - 14 * dart + 15 * stab + 2 * pull - 8 * worn - 14 * n
	local x2 = (-8 - 24 * go + lagX * 0.8 + 5 * breath + 0.7 * ax) * loose - 12 * spent - 32 * draw + 12 * set + 8 * rear + 14 * coil - 24 * dart + 7 * stab + 2 * pull - 11 * worn - 18 * n
	local x3 = (-15 - 34 * go + lagX + 9 * breath + ax) * loose - 22 * spent - 46 * draw - 48 * rear - 4 * coil - 40 * dart - 44 * stab - 8 * pull - 14 * worn - 24 * n
	local sway = quiet * (1 - 0.8 * acts)
	spring(tail, {
		x1 = x1, x2 = x2,
		x3 = x3 + set * (clamp(aim - p.x - tail.at.x1 - tail.at.x2 + 6, -80, 26) + 5 * sin(t * 48) * (since < 0 and 1 or 0)),
		y1 = (lagY * 0.5 + 3.5 * sin(t * 1.7 + r.seed) - 6 * cast * swing) * sway + 6 * n * sin(t * 3.3),
		y2 = (lagY * 0.8 + 5 * sin(t * 1.7 + r.seed - 0.7) - 8 * cast * swing) * sway + 9 * n * sin(t * 3.3 - 0.6),
		y3 = (lagY + 6 * sin(t * 1.7 + r.seed - 1.4) - 9 * cast * swing) * sway + 12 * n * sin(t * 3.3 - 1.2),
	}, dt, 13 + 9 * math.max(stab, dart, set), 0.72)
	local a = tail.at
	for k = 1, 3 do bend(j["Abd" .. k], clamp(a["x" .. k], k == 3 and -88 or -46, k == 3 and 30 or 28), clamp(a["y" .. k], -30, 30) - (4 + 4 * k) * wag * sin(shake - 0.7 * k)) end

	---- the head stays on you, whatever the rest does
	local lookY, lookX = 0, 0
	if r.goal and r.track > 0.02 then
		local d = base:PointToObjectSpace(r.goal) - Vector3.new(p.side, 0.8 + p.up, -2)
		lookY, lookX = clamp(math.deg(math.atan2(-d.X, -d.Z)), -50, 50), clamp(math.deg(math.atan2(d.Y, (d * LEVEL).Magnitude)), -34, 28)
	end
	local see = r.track * live
	spring(neck, {
		x = clamp((lookX - 0.8 * p.x) * see + (r.peek.X * quiet * calm - 0.6 * p.x) * (1 - r.track) * live + hx + 10 * coil + 12 * dart - 26 * n - 9 * worn, -46, 40),
		y = (lookY - p.y) * see + r.peek.Y * (1 - r.track) * quiet * calm * (1 - groom) + hy + 7 * n * sin(t * 5.1),
		z = -0.45 * p.z * live + r.peek.Z * quiet * calm * (0.4 + 0.6 * (1 - r.track)) + hz + 12 * n * sin(t * 4.3),
	}, dt, 23, 0.9)
	bend(j.Head, clamp(neck.at.x, -50, 44), clamp(neck.at.y, -56, 56), clamp(neck.at.z, -34, 34) - 15 * wag * sin(shake + 0.8))
	local chew = math.max(0, sin(t * 2.1 + r.seed)) ^ 8 * (0.5 + 0.5 * sin(t * 31)) * 14
	spring(jaws, { open = chew * live + gape + 26 * rear + 16 * draw + 24 * coil + 20 * stab + 12 * set + 9 * see + 16 * n + 6 * worn }, dt, 30, 0.8)
	bend(j.JawR, 0, -clamp(jaws.at.open, -4, 42))
	bend(j.JawL, 0, clamp(jaws.at.open, -4, 42))

	---- the legs hang there. x: out, y: forward, s: the shin out, f: the shin forward
	local slack = 1 - math.max(coil, dart, stab, rear, set * 0.7, abs(reach_))
	for _, l in r.limbs do
		if not l.thigh or not l.shin then continue end
		local k, i = l.side, l.row
		local w = sin(t * 2.1 + l.at + r.seed)
		local x = (-9 + 4 * w - k * clamp(0.9 * jerk.X, -16, 16) + 8 * go - 0.8 * clamp(v.Y, -9, 9) - 7 * worn) * slack
		local y = (({ 14, 0, -16 })[i] + 4 * cos(t * 1.6 + l.at) - 40 * go + clamp(1.7 * jerk.Z, -22, 42)) * slack
		local s = (-15 + 6 * sin(t * 2.1 + l.at + r.seed - 0.9) - 17 * go - 6 * worn) * slack
		local f = (-6 - 30 * go + clamp(1.5 * jerk.Z, -20, 34) + 4 * w) * slack
		-- wide open to threaten and before it comes down, swept back on the way, round you when it hits
		x += 34 * rear + 30 * coil - 6 * dart + 10 * stab + 12 * set - 9 * n
		y += ({ 24, 6, -14 })[i] * rear + ({ 20, 0, -24 })[i] * coil - 46 * dart + ({ 46, 34, 24 })[i] * stab + ({ 22, 10, -6 })[i] * set + 46 * reach_
		s += 16 * rear + 5 * sin(t * 37 + l.at) * rear - 46 * coil - 26 * dart - 20 * stab - 14 * set + 22 * abs(reach_) - 6 * n
		f += 8 * rear - 34 * dart + 32 * stab + 20 * set + 34 * reach_ + 9 * n * sin(t * 8 + l.at)
		if groom > 0 and i == 1 then
			local g = sin(t * 15 + (k == 1 and 0 or 0.5))
			x, y, s, f = x + (16 + 11 * g - x) * groom, y + (46 + 5 * g - y) * groom, s + (-66 - 13 * g - s) * groom, f + (44 + 16 * g - f) * groom
		elseif rub > 0 and i == 3 then
			local g = sin(t * 19) * k
			x, y, s, f = x + (-14 - x) * rub, y + (-20 + 13 * g - y) * rub, s + (-33 + 5 * g - s) * rub, f + (-14 + 17 * g - f) * rub
		end
		spring(l.s, { x = x, y = y, s = s, f = f }, dt, 14 + 0.9 * i + 9 * math.max(groom, rub, coil, stab), 0.68)
		local at = l.s.at
		bend(l.thigh, clamp(at.x, -38, 62) + 13 * wag * sin(shake + l.at), clamp(at.y, -62, 62) * k)
		bend(l.shin, clamp(at.s, -84, 46), clamp(at.f, -60, 60) * k)
	end
end
return M
