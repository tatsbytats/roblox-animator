-- SALTLINE BroodmawMoves: how the Broodmaw and her eggs move on your screen.
-- step(r, dt): r is what SaltlineMobs keeps of each mob. egg(r, dt, now): one of her eggs. Only for the eyes: where they are and what they hit is
-- the server's. Dead she goes limp (Ragdolls).
-- The forest's mother: a spider as high as a house, with antlers, a tree on her back, two blades and all her young in the orb under her belly.
-- Everything she does is slow and heavy, but the blows. Her feet come down one after another and all of her sinks into every step; the orb swings
-- on, and something in it kicks. She finds you: she gathers herself, rears up with her front legs and blades thrown open, screams, and comes down.
-- Stomp: up on four legs, and down with everything. Blades: both of them over her head and into the ground, and she has to tear them out again.
-- Spew: she digs her blades in and holds on. Volley: her head throws them, left and right.
-- With nobody there she grazes, listens with a foot in the air, cleans a blade, and looks after her orb. The more that is shot, the wilder it gets;
-- when it bursts she doubles up and presses out her eggs, one with each push. Badly hurt she hangs low and drags a leg.
local T, B = require(script.Parent:WaitForChild("MobTools")), require(script.Parent:WaitForChild("BugTools"))
local M = {}
local toward, smooth, spring, bend = T.toward, T.smooth, T.spring, T.bend
local sin, cos, clamp, random, pi, max, min, abs = math.sin, math.cos, math.clamp, math.random, math.pi, math.max, math.min, math.abs
local V = Vector3.new
local LEVEL = V(1, 0, 1)
local WALK = { lift = 5.2, long = 12, quick = 0.36, slow = 1.05, out = 2.6, up = 14, down = 14, jolt = 0.3, sound = "StepGiant", loud = 1 }
M.REAR = 3.2 -- seconds she threatens you
local lent = {}
function M.setup(what)
	B.setup(what)
	for name, value in what do lent[name] = value end
end
-- 0, up between a and b, 1, down between c and d
local function hill(u, a, b, c, d) return smooth((u - a) / (b - a)) * (1 - smooth((u - c) / (d - c))) end
-- From one place to another round a hinge, as a limb goes, not straight through it
local function arc(hinge, from, to, u)
	if u <= 0 then return from elseif u >= 1 then return to end
	local a, b = from - hinge, to - hinge
	local la, lb = a.Magnitude, b.Magnitude
	if la < 0.1 or lb < 0.1 then return from:Lerp(to, u) end
	local ua, ub = a / la, b / lb
	local angle = math.acos(clamp(ua:Dot(ub), -1, 1))
	local way = angle > 0.02 and angle < 3.1 and (ua * sin((1 - u) * angle) + ub * sin(u * angle)) / sin(angle) or ua:Lerp(ub, u)
	return hinge + way * (la + (lb - la) * u)
end
-- A blow from above: over the front and down, never through herself
local function chop(hinge, from, to, u)
	local a, b = from - hinge, to - hinge
	local pa, pb = math.atan2(a.Y, -a.Z), math.atan2(b.Y, -b.Z)
	if pa < -2 then pa += 2 * pi end -- it began behind her
	local p, long = pa + (pb - pa) * u, V(0, a.Y, a.Z).Magnitude + (V(0, b.Y, b.Z).Magnitude - V(0, a.Y, a.Z).Magnitude) * u
	return hinge + V(a.X + (b.X - a.X) * u, long * sin(p), -long * cos(p))
end
-- What she does with herself. Each: seconds
local MOODS = { graze = 4.6, groom = 3.6, shake = 1.5, listen = 2.8, tend = 4, stretch = 3.4, shift = 1.5, rattle = 1.9, sting = 1.5 }
local CALM, WATCH = { "graze", "graze", "groom", "shake", "listen", "tend", "tend", "stretch", "shift", "shift" }, { "rattle", "rattle", "shift", "sting", "shake" }

function M.step(r, dt)
	local j, n, t = r.joints, r.stun, r.t
	if not j.Body or not j.Neck or not j.Head or r.down then return end
	local base, live, model = r.base.CFrame, 1 - n, r.base.Parent
	if not r.legs then
		local man = model and model:FindFirstChildOfClass("Humanoid")
		r.floor = -r.base.Size.Y / 2 - (man and man.HipHeight or r.hip or 7.3)
		r.legs, r.span = B.legs(r, r.floor)
		for _, leg in r.legs do leg.much = ({ 1.15, 1, 0.9 })[leg.row] end
		r.arms = {}
		for _, k in { 1, -1 } do
			local arm = B.arm(r, k, V(k * 6.96, -0.6, -23.3))
			if arm then
				arm.side, arm.s = k, { at = { x = arm.tip.X, y = arm.tip.Y, z = arm.tip.Z }, v = { x = 0, y = 0, z = 0 } }
				table.insert(r.arms, arm)
			end
		end
		r.trunk, r.neck, r.skull = T.zero("x", "y", "z", "up", "back", "side"), T.zero("x", "y"), T.zero("x", "y", "z")
		r.tail, r.jaws, r.orb = T.zero("x1", "x2", "x3", "x4", "y1", "y2", "y3", "y4"), T.zero("open"), T.zero("x", "z", "up")
		r.swift, r.swing, r.struck, r.hill, r.side, r.rise = Vector3.zero, 0, 0, 0, 0, 0
		r.peek, r.peekAt, r.lungs, r.tire, r.worn, r.wornAt = Vector3.zero, 0, r.seed, 0, 0, 0
		r.moodNext, r.moodAt, r.moodSide, r.kickedAt, r.shots = t + 1.5 + 2 * random(), -9, 1, t + 1, 0
		r.lift, r.slam, r.coil, r.lunge, r.suck, r.pour, r.draw, r.gone = 0, 0, 0, 0, 0, 0, 0, 0
	end
	local trunk, neck, skull, tail, jaws, orb = r.trunk, r.neck, r.skull, r.tail, r.jaws, r.orb
	local step = r.mark and base.Position - r.mark or Vector3.zero
	r.mark = base.Position
	if step.Magnitude < 12 then r.swift = r.swift:Lerp(base:VectorToObjectSpace(step / max(dt, 1 / 240)), 1 - math.exp(-10 * dt)) end
	local v = r.swift * LEVEL
	local jerk = (r.swift - r.flow) * LEVEL
	local fast = v.Magnitude
	local run = clamp(fast / 6, 0, 1)
	if t > r.wornAt then
		r.wornAt = t + 0.3
		local full, now = model and model:GetAttribute("MaxHealth"), model and model:GetAttribute("Health")
		r.wornTo = r.frail or full and now and full > 0 and clamp((0.45 - now / full) / 0.3, 0, 1) or 0
		-- full: 1 her orb is whole, 0 it is shot to pieces
		r.full = model and model:GetAttribute("Orb") or 1
	end
	r.worn = toward(r.worn, r.wornTo or 0, dt, 1.5)
	local worn = r.worn * live
	local function puff(x, z, count) if r.near then B.puff(base * V(x, r.floor + 0.4, z), count) end end

	---- what she does. since: seconds from the blow
	local what = r.act and r.mob and r.mob.Attacks[r.act] and r.act or nil
	local spec = what and r.mob.Attacks[what]
	local wind = spec and spec.Wind or 1
	local b = what and t - r.actAt or 99
	local busy, since = r.busy == what and what ~= nil, b - wind
	if what and not busy and since < -0.1 then r.stopped = r.actAt end -- broken off: no blow comes
	if r.stopped == r.actAt then b, since = 99, 99 end

	-- the stomp: front legs and blades up, a moment up there, and down
	local lift, slam = 0, 0
	if what == "Stomp" and since < 1.6 then
		lift = since < -0.19 and busy and smooth((b - 0.03) / (wind * 0.58)) or 0
		slam = since >= -0.19 and since < 1 and 1 - smooth((since - 0.3) / 0.6) or 0
		if since >= -0.19 and r.slamAt ~= r.actAt then
			r.slamAt = r.actAt
			trunk.v.x -= 120
			trunk.v.up -= 30
			neck.v.x += 40
		end
	end
	-- both blades: over her head, and down on that spot
	local coil, lunge, cut = 0, 0, 0
	if what == "Blades" and since < 2 then
		coil = since < -0.18 and busy and smooth(b / (wind * 0.6)) or 0
		lunge = since >= -0.18 and since < 1.1 and 1 - smooth((since - 0.35) / 0.7) or 0
		cut = since >= -0.18 and clamp((since + 0.18) / 0.18, 0, 1) ^ 1.5 or 0
		if since >= -0.18 and r.cutAt ~= r.actAt then
			r.cutAt = r.actAt
			trunk.v.back -= 34
			trunk.v.x -= 70
			trunk.v.up -= 12
		end
	else
		cut = 0
	end
	-- the stream
	local suck, pour, tired = 0, 0, 0
	if what == "Spew" and since < 5 then
		local lasts = spec.Time
		suck = since < 0 and busy and smooth(b / (wind * 0.8)) or 0
		pour = since >= -0.04 and since < lasts and busy and 1 or 0
		if r.endAt and r.pourAt == r.actAt then tired = hill(since - r.endAt, 0.05, 0.5, 1, 2) end
		if since >= -0.04 and r.pourAt ~= r.actAt then
			r.pourAt, r.endAt = r.actAt, nil
			neck.v.x -= 190
			skull.v.x -= 210
			trunk.v.back += 16
		end
		if since > 0.3 and pour == 0 and not r.endAt then
			r.endAt = since
			skull.v.x += 90
		end
	end
	-- the nine: r.kick jumps to 1 with each
	local draw = 0
	if what == "Volley" and since < 3 then
		draw = busy and smooth(b / (wind * 0.7)) or 0
		if r.kick > (r.kicked or 0) + 0.25 then
			r.shots += 1
			local s = r.shots % 2 == 0 and 1 or -1
			skull.v.x -= 250
			skull.v.y += 190 * s
			skull.v.z -= 120 * s
			neck.v.x -= 90
			trunk.v.back += 9
			trunk.v.x += 9
			trunk.v.z += 9 * s
			tail.v.x4 -= 90
			jaws.at.open = 40
		end
	end
	r.kicked = r.kick
	r.lift, r.slam = toward(r.lift, lift, dt, lift > 0 and 9 or 40) * live, toward(r.slam, slam, dt, slam > 0.9 and 40 or 12) * live
	r.coil, r.lunge = toward(r.coil, coil, dt, coil > 0 and 10 or 40) * live, toward(r.lunge, lunge, dt, lunge > 0.9 and 40 or 10) * live
	r.suck, r.pour, r.draw = toward(r.suck, suck, dt, suck > 0 and 9 or 20) * live, toward(r.pour, pour, dt, pour > 0 and 24 or 6) * live, toward(r.draw, draw, dt, 9) * live
	lift, slam, coil, lunge, suck, pour, draw = r.lift, r.slam, r.coil, r.lunge, r.suck, r.pour, r.draw

	-- the stomp lands: feet, blades, belly, dust all round
	if what == "Stomp" and since >= -0.01 and since < 1 and r.landAt ~= r.actAt then
		r.landAt = r.actAt
		trunk.v.up -= 20
		neck.v.x -= 130
		skull.v.x -= 160
		tail.v.x1 -= 110
		tail.v.x3 -= 150
		orb.v.x += 150
		orb.v.up -= 14
		jaws.at.open = 34
		for _, p in { { -17, -18 }, { 17, -18 }, { -22, 2 }, { 22, 2 }, { -18, 18 }, { 18, 18 } } do puff(p[1], p[2], 12) end
	end

	---- she finds you: down, up, a scream, and down on you
	if r.track > 0.25 and (r.watched or 0) <= 0.25 and run < 0.6 and n < 0.2 and t - (r.rearAt or -9) > 11 then r.rearAt = t end
	r.watched = r.track
	local acts = max(lift, slam, coil, lunge, suck, pour, draw)
	r.free = toward(r.free or 1, acts > 0.05 and 0 or 1, dt, 10)
	local free = live * r.free
	local q = (t - (r.rearAt or -9)) / M.REAR
	local gather = q < 1 and hill(q, 0, 0.11, 0.13, 0.24) * free or 0
	local rear = q < 0.665 and smooth((q - 0.13) / 0.15) * free or 0
	local fell = q >= 0.665 and q < 1 and (1 - smooth((q - 0.72) / 0.2)) * free or 0
	local scream = hill(q, 0.27, 0.33, 0.6, 0.66) * rear
	if q >= 0.665 and q < 1 and r.fellAt ~= r.rearAt then
		r.fellAt = r.rearAt
		if free > 0.5 then
			trunk.v.up -= 26
			trunk.v.x -= 90
		end
	end
	if q >= 0.722 and q < 1 and r.thudAt ~= r.rearAt then
		r.thudAt = r.rearAt
		if free > 0.5 then
			trunk.v.up -= 12
			neck.v.x -= 90
			tail.v.x2 -= 120
			orb.v.x += 110
			if r.near and lent.sound then lent.sound("StepGiant", base * V(0, r.floor, -18), 1.4) end
			for _, x in { -17, 17 } do puff(x, -18, 14) end
		end
	end
	r.reared = toward(r.reared or 0, rear, dt, rear > 0 and 9 or 40)
	rear = r.reared

	---- hits. She is far too big to be thrown about: her head jerks away from it, and her tail lashes
	if r.hurt > r.struck + 0.3 and t - (r.struckAt or -9) > 0.22 then
		r.struckAt = t
		local s = random() < 0.5 and -1 or 1
		trunk.v.x += 12
		trunk.v.z += 13 * s
		trunk.v.up -= 2
		skull.v.x += 95
		skull.v.y -= 130 * s
		skull.v.z += 80 * s
		neck.v.y -= 45 * s
		tail.v.y2 += 100 * s
		tail.v.y4 += 150 * s
		jaws.at.open = max(jaws.at.open, 20)
		orb.v.z += 24 * s
		if random() < 0.25 and t > (r.angryAt or 0) then r.angryAt, r.moodNext, r.moodWant = t + 4, t + 0.4, "rattle" end
	end
	r.struck = r.hurt

	---- the orb. bare: it has burst. She doubles up, and presses once for each egg
	local bare = model and model:GetAttribute("Bare") == true
	if bare and not r.bare then
		r.burstAt, r.pushed = t, 0
		trunk.v.up += 24
		trunk.v.x += 60
		neck.v.x += 120
		skull.v.x += 260
		tail.v.x1 -= 160
		tail.v.x3 -= 190
		jaws.at.open = 46
	end
	r.bare = bare
	local rules = r.mob and r.mob.Brood
	local labour, push = 0, 0
	local gone = r.burstAt and t - r.burstAt or 99
	if rules and gone < rules.Stun + 0.4 then
		local every = rules.Stun / rules.Eggs * 0.8
		labour = hill(gone, 0.12, 0.45, rules.Stun - 0.2, rules.Stun + 0.4)
		local u = (gone - 0.38) / every
		if u >= 0 and u < rules.Eggs then
			push = hill(u % 1, 0, 0.3, 0.42, 0.95) * labour
			if math.floor(u) + 1 > r.pushed then
				r.pushed = math.floor(u) + 1
				local s = r.pushed % 2 == 0 and 1 or -1
				trunk.v.up -= 13
				trunk.v.z += 16 * s
				trunk.v.x += 14
				skull.v.x += 120
				skull.v.y += 90 * s
				tail.v.x2 -= 90
				jaws.at.open = 38
			end
		end
	end
	if n < 0.4 and (r.wasStun or 0) >= 0.4 then r.moodWant, r.moodNext = r.burstAt and t - r.burstAt < 6 and "tend" or "shake", t + 0.2 end
	r.wasStun = n

	---- with nobody there, or waiting
	if t > r.peekAt then
		r.peekAt = t + 1.2 + 3.4 * random() ^ 2
		r.peek = V(-7 + 14 * random(), -30 + 60 * random(), -7 + 14 * random())
	end
	r.tire = clamp(r.tire + dt * (0.3 * max(lift, coil, draw) + 0.35 * pour + 0.6 * labour - 0.09), 0.7 * worn, 1)
	local tire = r.tire
	local calm = free * (1 - run) * (1 - max(rear, gather, fell))
	if calm < 0.3 then
		if r.mood then r.mood, r.moodNext = nil, t + 0.8 + random() end
	elseif not r.mood and t > r.moodNext and q > 1.05 then
		local list = r.track > 0.3 and WATCH or CALM
		local name = r.moodWant or list[random(#list)]
		if name == r.moodWas and not r.moodWant then name = list[random(#list)] end
		r.moodWant, r.moodWas = nil, name
		r.mood, r.moodAt, r.moodSide, r.moodDone = name, t, random() < 0.5 and -1 or 1, 0
	end
	-- what that adds. h: head, b: body, a: tail
	local hx, hy, hz, bx, by, bz, up_, back_, side_, ax, gape, still, wag = 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
	local groom, tend, paw, bow, shift, flare = 0, 0, 0, 0, 0, 0
	local k_, u = r.moodSide, 0
	if r.mood then
		u = (t - r.moodAt) / MOODS[r.mood]
		local on = hill(u, 0, 0.2, 0.8, 1) * calm
		if r.mood == "graze" then
			-- down on her front legs, nose along the ground, in short breaths
			hx, hy, hz = -36 * on + 1.4 * on * sin(t * 21) * clamp(3 * sin(t * 3.1), 0, 1), 22 * k_ * on * cos(u * 6.2), 5 * k_ * on * sin(u * 6.2)
			bx, up_, back_, gape = -9 * on, -5.2 * on, -1.5 * on, 5 * on * abs(sin(t * 7))
			if u > 0.3 + 0.2 * r.moodDone and r.moodDone < 3 then
				r.moodDone += 1
				puff(-9 * k_ * cos(u * 6.2), -29, 3)
			end
		elseif r.mood == "groom" then
			-- one blade through her jaws, from the elbow to the tip, twice
			groom, still = on, 0.5 * on
			hx, hy, hz, gape = (-6 + 5 * sin(u * 25)) * on, -13 * k_ * on, 11 * k_ * on, (9 + 7 * sin(t * 13)) * on
		elseif r.mood == "shake" then
			wag = hill(u, 0, 0.25, 0.5, 1) * calm
			gape, up_ = 12 * wag, -1.2 * on
		elseif r.mood == "listen" then
			-- head up like a deer, one foot off the ground, no breath
			paw, still = hill(u, 0.05, 0.3, 0.76, 0.95) * calm, on
			hx, hy, hz, up_ = 15 * on, 26 * k_ * on * (u < 0.5 and 1 or 1 - 1.7 * smooth((u - 0.5) / 0.12)), 9 * k_ * on, 1.4 * on
		elseif r.mood == "tend" then
			-- she looks back under herself, and strokes the orb with the flat of a blade
			tend = on
			hx, hy, hz = -31 * on, 40 * k_ * on, -13 * k_ * on
			up_, bz, by, side_ = 1.6 * on, -5 * k_ * on, 5 * k_ * on, -1.4 * k_ * on
			if u > 0.3 + 0.18 * r.moodDone and r.moodDone < 3 then
				r.moodDone += 1
				orb.v.z += 26 * k_
				orb.v.x -= 20
				if r.moodDone == 2 then r.kickedAt = 0 end -- it kicks back
			end
		elseif r.mood == "stretch" then
			bow = hill(u, 0, 0.3, 0.62, 0.85) * calm
			local late = hill(u, 0.66, 0.8, 0.86, 1) * calm
			bx, up_, back_, ax = -12 * bow + 5 * late, -5 * bow + 1.6 * late, 5 * bow - 1 * late, -9 * bow
			hx, gape = 20 * bow + 8 * late, 40 * hill(u, 0.22, 0.4, 0.55, 0.7) * calm
			hy = 1.6 * bow * sin(t * 23)
		elseif r.mood == "shift" then
			-- a foot up and down again a little further on, with all her weight after it
			shift = hill(u, 0.05, 0.4, 0.45, 0.62) * calm
			side_, bz = -1.5 * k_ * on, 2 * k_ * on
			if u > 0.6 and r.moodDone == 0 then
				r.moodDone = 1
				trunk.v.up -= 7
				trunk.v.z -= 14 * k_
				orb.v.z -= 40 * k_
				if r.near and lent.sound and calm > 0.6 then lent.sound("StepGiant", base * V(20 * k_, r.floor, 2), 0.6) end
				puff(20 * k_, 2, 6)
			end
		elseif r.mood == "rattle" then
			-- antlers down, swept from side to side, and the tail trembles over her
			hx, hy, hz = -13 * on, 25 * sin(u * 15) * k_ * on, -15 * sin(u * 15 - 0.5) * k_ * on
			bx, up_, gape, ax, flare = -3 * on, -1.5 * on, 16 * on, -7 * on, on
		elseif r.mood == "sting" then
			-- the tail draws back and stabs over her head
			ax = 8 * hill(u, 0, 0.28, 0.34, 0.42) * calm - 17 * hill(u, 0.36, 0.44, 0.5, 0.95) * calm
			hx, up_ = -10 * hill(u, 0.3, 0.42, 0.55, 0.9) * calm, -1.4 * on
			if u > 0.4 and r.moodDone == 0 then
				r.moodDone = 1
				trunk.v.back -= 9
				trunk.v.x -= 18
			end
		end
		if u >= 1 then r.mood, r.moodNext = nil, t + 0.8 + 2.6 * random() end
	end

	---- the feet
	for _, leg in r.legs do leg.was = leg.u end
	local hillUp, sideUp, rise, three = B.scurry(r, dt, WALK, v)
	r.hill, r.side, r.rise = toward(r.hill, hillUp, dt, 5), toward(r.side, sideUp, dt, 5), toward(r.rise, rise, dt, 6)
	r.swing = toward(r.swing, three, dt, 9) -- towards the three feet that stand
	for _, leg in r.legs do
		if leg.was and not leg.u and not r.loft then -- one comes down
			trunk.v.up -= 2.6 + 2.4 * run
			trunk.v.z -= leg.side * 6
			trunk.v.x += (leg.row == 1 and -6 or leg.row == 3 and 5 or 0)
			orb.v.z += leg.side * 13
			orb.v.x += leg.row == 1 and 12 or -8
			skull.v.x -= 14
			if r.near and fast > 1 then B.puff(leg.at + V(0, 0.4, 0), 6) end
		end
	end
	r.lungs += dt * (1.15 + 3.4 * tire) * (1 - 0.9 * still)
	local breath = sin(r.lungs + 0.5 * sin(r.lungs)) * (1 + 0.8 * tire) * (1 - 0.8 * still)
	local lean = (0.6 * sin(t * 0.41 + r.seed) + 0.4 * sin(t * 0.93 + 2.3 * r.seed)) * calm * (1 - still)
	local lame = worn * run * max(0, r.swing)
	local shiver = (0.9 * scream + 0.75 * suck * suck * (1 - pour) + 0.55 * pour + 0.7 * lift * (since > -0.5 and 1 or 0) + 0.6 * coil * (since > -0.45 and 1 or 0) + 0.9 * push) * sin(t * 43)

	---- where you are, seen from her neck
	local left, high = 0, 0
	if r.goal and r.track > 0.02 then
		local d = base:PointToObjectSpace(r.goal) - V(trunk.at.side, 14 + trunk.at.up, -14 + trunk.at.back)
		left, high = clamp(math.deg(math.atan2(-d.X, -d.Z)), -58, 58), clamp(math.deg(math.atan2(d.Y, (d * LEVEL).Magnitude)), -52, 26)
	end
	local see = r.track * live * (1 - 0.8 * max(lift, coil, slam, lunge)) * (1 - 0.6 * rear)

	---- the body
	spring(trunk, {
		x = clamp(-0.7 * jerk.Z, -5, 5) - 1.5 * run + 0.7 * breath * live + bx - 2.5 * worn - 2 * lame - 7 * gather + 17 * rear - 8 * fell + 21 * lift - 8 * slam + 10 * coil - 13 * lunge
			+ 4 * suck * (1 - pour) - 2 * pour - 3 * tired + 6 * draw - 4 * n * (1 - labour) + labour * (6 + 9 * push),
		y = 0.12 * r.peek.Y * calm * (1 - r.track) + 0.2 * left * see * (1 - run) + by + 1.5 * lean + 2.4 * r.swing * run,
		z = clamp(0.8 * jerk.X - 2 * r.turn, -6, 6) - 2.6 * r.swing + 1.3 * lean + bz + 3 * lame + 3 * n * sin(t * 1.9) * (1 - labour),
		up = 0.4 * breath * live + up_ - 1.8 * worn - 1.3 * lame - 0.8 * run + 0.7 * abs(r.swing) - 5 * gather + 5.5 * rear - 4.5 * fell + 4.5 * lift - 5 * slam + 2.2 * coil - 4 * lunge
			- 4 * suck * (1 - pour) - 4.6 * pour - 2 * tired - 1.5 * draw - 6 * n * (1 - labour) - labour * (4.5 + 3.4 * push),
		back = back_ + 0.8 * gather + 2.4 * rear - 2.5 * fell + 2.6 * lift - 2.4 * slam + 4.6 * coil - 6.5 * lunge + 3 * suck * (1 - pour) + 1.4 * pour + 2.2 * draw + 1.5 * labour,
		side = 1 * r.swing + 1.1 * lean + side_,
	}, dt, 6 + 15 * max(slam, lunge, fell) + 3 * max(lift, coil, rear), 1)
	local s = trunk.at
	local tilt = CFrame.new(s.side + 0.05 * shiver, s.up + r.rise, s.back) * B.turn(s.x + 0.7 * r.hill + 0.6 * shiver, s.y + 1.4 * wag * sin(t * 19 - 1), s.z + 0.7 * r.side + 5.5 * wag * sin(t * 19 - 1))
	j.Body.Transform = tilt
	local c0 = j.Body.C0
	local pose = c0 * tilt * c0:Inverse()

	---- the orb hangs in her on a stalk and swings after everything. Something in it kicks: the more is shot off it, the more
	local wild = 1 - (r.full or 1)
	if t > r.kickedAt then
		r.kickedAt = t + (0.9 + 2.6 * random()) / (1 + 5 * wild)
		orb.v.x += (random() < 0.5 and -1 or 1) * (22 + 50 * wild)
		orb.v.z += (random() < 0.5 and -1 or 1) * (22 + 60 * wild)
		orb.v.up += 3 + 5 * wild
	end
	spring(orb, { x = clamp(1.1 * jerk.Z - 0.05 * trunk.v.x, -9, 9) - 0.7 * s.x, z = clamp(-1.1 * jerk.X - 0.06 * trunk.v.z, -9, 9) - 0.7 * s.z, up = clamp(-0.02 * trunk.v.up, -0.5, 0.5) }, dt, 4.8, 0.42)
	if j.Core then
		j.Core.Transform = CFrame.new(0, clamp(orb.at.up, -0.7, 0.5), 0) * B.turn(clamp(orb.at.x, -17, 17) + wild * 1.6 * sin(t * 29), 0, clamp(orb.at.z, -17, 17) + wild * 1.6 * sin(t * 33))
	end
	if j.Sacs then j.Sacs.Transform = B.turn(clamp(0.35 * orb.at.x, -5, 5) + 0.5 * breath, 0, clamp(0.4 * orb.at.z, -6, 6)) end

	---- the tail: every piece a little later than the one before. (-x lifts it, and brings the sting forward)
	local lagX, lagY = clamp(0.5 * jerk.Z, -6, 7), clamp(-5 * r.turn, -11, 11)
	local goal = {}
	for i = 1, 4 do
		goal["x" .. i] = lagX * 0.6 + ax * (0.5 + 0.2 * i) + (0.8 + 0.5 * i) * sin(t * 1.05 + r.seed - 0.7 * i) * live + 3 * gather - ({ 7, 9, 12, 14 })[i] * rear + 6 * fell - ({ 5, 7, 9, 10 })[i] * lift + 5 * slam
			- ({ 4, 6, 8, 9 })[i] * coil + ({ 5, 6, 7, 7 })[i] * lunge - ({ 4, 5, 7, 8 })[i] * suck + 2 * pour - 4 * draw + ({ 3, 4, 5, 6 })[i] * worn + ({ 5, 7, 8, 9 })[i] * n * (1 - labour) - (3 + 4 * push) * labour - 0.35 * s.x
		goal["y" .. i] = lagY * (0.4 + 0.25 * i) + (1.4 + 0.9 * i) * sin(t * 0.77 + r.seed - 0.7 * i) * live * (1 - 0.7 * acts) - 3 * r.swing * run * (0.6 + 0.2 * i) - 0.25 * s.y + 2 * i * n * sin(t * 1.7 - 0.6 * i)
	end
	spring(tail, goal, dt, 6.5 + 8 * max(slam, lunge, fell) + 6 * hill(u, 0.34, 0.4, 0.5, 0.6) * (r.mood == "sting" and 1 or 0), 0.6)
	for i = 1, 4 do
		bend(j["Tail" .. i], clamp(tail.at["x" .. i], -21, 17) + 0.5 * i * scream * sin(t * 37 - i) , clamp(tail.at["y" .. i], -20, 20) + (1.5 + 1.2 * i) * flare * sin(t * 46 - 0.9 * i) - (2 + 1.6 * i) * wag * sin(t * 19 - 0.8 * i - 1))
	end

	---- neck and head
	local lone = (1 - r.track) * calm * (1 - (r.mood and 0.75 or 0))
	local toss = 27 * suck * (1 - pour) + 17 * draw * (since < 0 and 1 or 0.35)
	spring(neck, {
		x = (0.4 * high - 0.45 * s.x) * see - 0.4 * s.x * (1 - r.track) * live + 0.4 * r.peek.X * lone + 0.45 * hx + 0.4 * toss - 9 * gather + 9 * rear - 7 * fell + 8 * lift - 6 * slam - 9 * coil + 6 * lunge - 9 * tired - 5 * worn - 11 * n * (1 - labour) + labour * (6 + 8 * push) + 0.9 * breath * calm - 1.4 * run,
		y = 0.42 * (left - s.y) * see + 0.45 * r.peek.Y * lone + 0.45 * hy - 1.8 * r.swing * run + 4 * n * sin(t * 1.5),
	}, dt, 8 + 9 * max(pour, draw, slam, lunge), 0.95)
	local tight = max(pour, draw * (since > 0 and 1 or 0))
	spring(skull, {
		x = (high - s.x - neck.at.x) * see + (0.6 * r.peek.X * lone - 0.4 * s.x * (1 - r.track)) * live + 0.55 * hx + 0.6 * toss - 9 * gather + 10 * rear - 6 * fell + 9 * lift - 5 * slam - 11 * coil + 13 * lunge - 13 * tired - 6 * worn - 15 * n * (1 - labour) + labour * (6 + 10 * push) - 1.1 * breath * calm + 1.6 * run * sin(t * 6),
		y = (left - s.y - neck.at.y) * see + 0.55 * r.peek.Y * lone + 0.55 * hy + 21 * sin((q - 0.3) * 13) * scream + 7 * n * sin(t * 1.5 - 0.5) + 1.5 * r.swing * run,
		z = -0.6 * s.z * live + r.peek.Z * lone + hz - 9 * sin((q - 0.3) * 13 - 0.5) * scream + 7 * n * sin(t * 1.3) + 2.5 * r.swing * run + 0.1 * left * see,
	}, dt, 9.5 + 13 * tight + 6 * max(slam, lunge), 0.9)
	bend(j.Neck, clamp(neck.at.x, -30, 26) + 0.4 * shiver, clamp(neck.at.y, -30, 30))
	bend(j.Head, clamp(skull.at.x, -44, 30) + 0.8 * shiver, clamp(skull.at.y, -42, 42) + 9 * wag * sin(t * 19), clamp(skull.at.z, -26, 26) - 10 * wag * sin(t * 19 + 0.8))
	if j.Throat then j.Throat.Transform = CFrame.new(0, clamp(-0.5 * suck * (1 - pour) * abs(sin(t * 9)) - 0.35 * pour * abs(sin(t * 17)) - 0.06 * breath, -0.7, 0.2), 0) end
	local chew = max(0, sin(t * 0.9 + r.seed)) ^ 8 * (0.5 + 0.5 * sin(t * 17)) * 11 * live
	spring(jaws, { open = 3 + chew + gape + 20 * rear + 24 * scream + 10 * fell + 24 * lift + 18 * coil + 10 * lunge - 5 * suck * (1 - pour) + 38 * pour + 14 * draw + 9 * tire * (0.6 + 0.4 * breath) + 13 * tired + 14 * n + 14 * push + 5 * see }, dt, 15, 0.85)
	local open = clamp(jaws.at.open, -4, 50) + 2.5 * scream * sin(t * 51)
	bend(j.Jaw, -0.62 * open)
	bend(j.JawR, 0, -0.72 * open)
	bend(j.JawL, 0, 0.72 * open)
	bend(j.FangR, 0.25 * open, -0.5 * open)
	bend(j.FangL, 0.25 * open, 0.5 * open)

	---- the blades. Each tip goes to a place, seen from the root; the arm follows
	local ready = r.track * free * (1 - rear) * (1 - fell)
	local brace = what == "Spew" and busy and r.stopped ~= r.actAt and since < (spec and spec.Time or 0) - 0.05 and b > 0.3 and live > 0.6
	local falls = live > 0.5 and (what == "Stomp" and since >= -0.19 and since < 0.45 or q >= 0.665 and q < 0.8 and free > 0.5)
	for _, arm in r.arms do
		local k = arm.side
		local hinge = (pose * arm.frame).Position
		local w = sin(t * 0.95 + r.seed + 0.9 * k)
		local bad = k == -1 and worn or 0
		-- they hang there, and rock with her steps
		local want = pose * (arm.tip + V(k * (0.6 * w + 0.6), 0.9 * w + 0.5 * breath - 5 * bad, 0.7 * sin(t * 0.8 + k) + 2.6 * k * r.swing * run + clamp(0.35 * jerk.Z, -2, 2)))
		want += V(0, max(0, r.floor + 1.5 - 1.8 * bad - want.Y), 0) -- the lame one drags its tip along the ground
		local elbow = arm.pole
		local function to(place, much, pole)
			if much < 0.002 then return end
			want = arc(hinge, want, place, much)
			if pole then elbow = elbow:Lerp(pole, much) end
		end
		to(pose * (arm.tip + V(k * 2.5, 5 + 1.2 * w, 0.5)), 0.9 * ready * (1 - bad))
		if groom > 0 and k == k_ then
			local g = cos(u * 25)
			to(pose * V(-k * (5 + 3.5 * g), 3 - 2.5 * g, -24 + 2 * g), groom, V(k * 0.8, 0.6, 0.1))
		elseif tend > 0 and k == k_ then
			local g = sin((u - 0.3) * 35)
			to(pose * V(k * (9 - 0.8 * abs(g)), -5 - 1.2 * g, -6 + 2.5 * g), tend, V(k * 1, 0.3, -0.4))
		end
		to(pose * (arm.tip + V(k * 5, 5, 3)), 0.7 * bow)
		to(pose * (arm.frame.Position + V(k * 7, -13, -13)), gather)
		to(pose * (arm.frame.Position + V(k * 16, 12 + 1.5 * sin(t * 5 + k) * rear, -8)), rear, V(k * 0.7, 0.3, 0.6))
		to(pose * (arm.frame.Position + V(k * 11.5, 15.5, -9)), lift, V(k * 0.9, 0.2, 0.4))
		to(pose * (arm.frame.Position + V(k * 12, 6 + 1.5 * r.kick, -17)), draw)
		to(pose * (arm.frame.Position + V(k * 10, -16, -8)), 0.8 * n + 0.2 * labour)
		local over = pose * (arm.frame.Position + V(k * 4, 19.5, 3))
		to(over, coil, V(k, 0.15, 0))
		local at, vel = arm.s.at, arm.s.v
		if falls then
			-- they come down with her
			arm.start = arm.start or V(at.x, at.y, at.z)
			arm.downs = min(1, (arm.downs or 0) + dt / 0.19)
			local tip = chop(hinge, arm.start, V(k * 12.5, r.floor - 0.6, -21.5), arm.downs ^ 1.7)
			at.x, at.y, at.z, vel.x, vel.y, vel.z = tip.X, tip.Y, tip.Z, 0, 0, 0
			elbow = V(k, 0.2, 0.1)
		elseif cut > 0 and since < 0 then
			elbow = V(k, 0.15, 0)
			-- down on it, faster and faster
			local aim = r.spot and base:PointToObjectSpace(r.spot) or V(0, r.floor, -28)
			aim = V(aim.X + 3.2 * k, r.floor - 2, min(aim.Z, -15))
			arm.from = arm.cutFor == r.actAt and arm.from or V(at.x, at.y, at.z)
			arm.cutFor = r.actAt
			local tip = chop(hinge, arm.from, aim, cut)
			at.x, at.y, at.z, vel.x, vel.y, vel.z = tip.X, tip.Y, tip.Z, 0, 0, 0
			arm.hold = base * aim
		elseif cut >= 1 and arm.hold and since < (k == 1 and 0.46 or 0.68) and live > 0.5 then
			-- stuck in the ground
			elbow = V(k, 0.15, 0)
			if arm.stuckFor ~= r.actAt then
				arm.stuckFor = r.actAt
				local p = base:PointToObjectSpace(arm.hold)
				puff(p.X, p.Z, 14)
				if k == 1 then
					skull.v.x -= 130
					tail.v.x2 -= 130
					orb.v.x += 90
					trunk.v.up -= 8
				end
			end
			local p = base:PointToObjectSpace(arm.hold)
			at.x, at.y, at.z = p.X, p.Y, p.Z
		elseif arm.stuckFor and arm.stuckFor == arm.cutFor and arm.outFor ~= arm.stuckFor then
			-- and out again, with a jerk
			arm.outFor = arm.stuckFor
			puff(at.x, at.z, 9)
			vel.y += 85
			vel.z += 25
			trunk.v.back += 8
			trunk.v.x += 16
			trunk.v.z += 12 * k
			arm.hold = nil
		elseif brace then
			-- she holds on to the ground with them
			if not arm.dig then
				arm.dig = base * V(k * 10, r.floor - 1.4, -17)
				arm.digAt = t
			end
			local p = base:PointToObjectSpace(arm.dig)
			local e = clamp((t - arm.digAt) / 0.3, 0, 1)
			local tip = arc(hinge, V(at.x, at.y, at.z), p, e ^ 2)
			at.x, at.y, at.z, vel.x, vel.y, vel.z = tip.X, tip.Y, tip.Z, 0, 0, 0
			if e >= 1 and not arm.dug then
				arm.dug = true
				puff(p.X, p.Z, 9)
				trunk.v.up -= 5
			end
		else
			if arm.dig then
				if arm.dug then
					puff(at.x, at.z, 6)
					vel.y += 45
				end
				arm.dig, arm.dug = nil, nil
			end
			spring(arm.s, { x = want.X, y = want.Y, z = want.Z }, dt, 7 + 6 * max(coil, lift, rear, groom, tend), 0.85)
		end
		if not falls then arm.start, arm.downs = nil, nil end
		if not falls and not arm.hold and not arm.dig and at.y < r.floor - 0.4 then at.y, vel.y = r.floor - 0.4, max(vel.y, 0) end
		local tip = V(at.x, at.y, at.z)
		if wag > 0 then tip += V(1.2 * wag * sin(t * 19 + k), 0.8 * wag * cos(t * 19), 0) end
		if scream > 0 then tip += V(0.3 * sin(t * 47 + k), 0.4 * sin(t * 41), 0) * scream end
		-- the elbow never jumps over
		arm.elbow = arm.elbow and arm.elbow:Lerp(elbow, 1 - math.exp(-9 * dt)) or elbow
		B.place(arm, pose, tip, arm.elbow)
		arm.spot = tip
	end

	---- the legs
	local down = slam > 0.5 and what == "Stomp" and since >= -0.02 or fell > 0.5 and q >= 0.665
	for _, leg in r.legs do
		local home, k = leg.tip, leg.side
		local spot = B.spot(r, leg, dt, 13, 70)
		local knee = nil
		if leg.row == 1 then
			local hinge = (pose * leg.frame).Position
			local up = max(lift, rear)
			local fall = max(slam, fell)
			if up > 0.01 or fall > 0.01 then
				-- thrown open like a spider's
				local open_ = pose * (leg.frame.Position + V(k * (15 + 2 * rear), 20 + 3 * rear + 1.6 * sin(t * 3.4 + 1.6 * k) * rear, -21 + 3 * rear))
				local land = V(home.X + 0.5 * k, r.floor, home.Z - 4)
				if fall > 0.01 and leg.thrown then
					-- down in a tenth of a second or two, and there it stays
					leg.drop = min(1, (leg.drop or 0) + dt / 0.17)
					spot = arc(hinge, leg.thrown, land, leg.drop ^ 1.6)
					leg.wide = min(leg.wide or 1, 1 - leg.drop ^ 2)
					if leg.drop >= 1 then
						leg.at, leg.u, leg.seen, leg.thrown, leg.drop, leg.wide = base * land, nil, land, nil, nil, nil
						local floor = r.near and B.ground(leg.at, 14, 14)
						if floor then leg.at, leg.seen = floor, base:PointToObjectSpace(floor) end
						spot = leg.seen
					end
				elseif up > 0.01 and not down then
					spot = arc(hinge, spot, open_, up)
					leg.thrown = up > 0.3 and spot or nil
					leg.wide = up
				end
			else
				leg.thrown, leg.drop, leg.wide = nil, nil, nil
			end
			-- in the air its knee points out and back, or it would snap over on the way down
			if leg.wide then knee = leg.pole:Lerp(V(0.75 * k, 0.16, 0.68), leg.wide) end
			if paw > 0.001 and k == k_ then spot = arc(hinge, spot, pose * (leg.frame.Position + V(k * 11, -15, -17)), paw) end
			if bow > 0.001 then spot = spot:Lerp(V(home.X + 0.5 * k, spot.Y, home.Z - 6), bow) + V(0, 8 * bow * (1 - bow), 0) end
			if worn > 0.01 and k == -1 and up < 0.01 then spot += V(1.5 * worn, 0.9 * worn * run * (0.5 + 0.5 * sin(t * 2.1)), 2.5 * worn) end
		end
		if shift > 0.001 and leg.row == 2 and k == k_ then spot += V(1.2 * k * shift, 5 * shift, 0) end
		if labour > 0.01 or n > 0.01 then
			local much = max(labour, 0.7 * n)
			spot = spot:Lerp(V(home.X * 1.13, r.floor + (leg.row == 1 and 0.6 * push or 0), home.Z * 1.1), 0.8 * much)
		end
		-- quick, but never there at once
		local go = leg.last and spot - leg.last or Vector3.zero
		local most = (leg.row == 1 and (leg.drop or max(slam, fell) > 0.01) and 420 or 120) * dt
		if go.Magnitude > most then spot = leg.last + go.Unit * most end
		leg.last = spot
		B.place(leg, pose, spot, knee)
		leg.spot = spot
	end
end

---------------------------------------------------------------- an egg
-- It is thrown out of her in a bow, slaps down, wobbles, and then there is a heart in it. What is inside pushes at the shell, harder and harder,
-- until it stands up in it and it bursts. Attributes on it: From, Laid and Hatch (server times). now: the time, if not the server's
local FLY = 0.8
local skins = {}
-- What is left of it: it sinks together, goes dark, and is gone
local function skin(shell, size)
	local p = shell:Clone()
	for _, d in p:GetChildren() do if not d:IsA("SurfaceAppearance") then d:Destroy() end end
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CFrame = true, false, false, false, shell.CFrame
	p.Name, p.Parent = "EggSkin", workspace.CurrentCamera
	table.insert(skins, { part = p, at = CFrame.new(shell.Position - V(0, size.Z / 2, 0)) * shell.CFrame.Rotation, size = size, tint = p.Color, t = 0, tall = 1.3, v = -2 })
end
function M.skins(dt)
	for i = #skins, 1, -1 do
		local s = skins[i]
		s.t += dt
		s.v += ((0.13 - s.tall) * 190 - s.v * 15) * dt
		s.tall = max(0.07, s.tall + s.v * dt)
		local wide = 1 + 0.42 * clamp(1 - s.tall, 0, 1)
		s.part.Size = V(s.size.X * wide, s.size.Y * wide, s.size.Z * s.tall)
		s.part.CFrame = CFrame.new(0, s.size.Z * s.tall / 2, 0) * s.at
		s.part.Color = s.tint:Lerp(Color3.fromRGB(26, 44, 14), clamp(s.t * 2.2, 0, 0.85))
		s.part.Transparency = clamp((s.t - 1.3) / 0.7, 0, 1)
		if s.t > 2 or not s.part.Parent then
			s.part:Destroy()
			table.remove(skins, i)
		end
	end
end
function M.egg(r, dt, now)
	local model, joint = r.base.Parent, r.joints.Shell
	local shell = joint and joint.Part1
	if not model or not shell then return end
	now = now or workspace:GetServerTimeNow()
	local laid, hatch, from, t = model:GetAttribute("Laid"), model:GetAttribute("Hatch"), model:GetAttribute("From"), r.t
	if not laid or not hatch then return end
	if not r.whole then
		r.whole, r.tint, r.shape, r.beatAt, r.pushAt = shell.Size, shell.Color, T.zero("tall", "x", "z"), 0, 0
		r.shape.at.tall = 1
	end
	local shape = r.shape
	local u, late = clamp((now - laid) / FLY, 0, 1), clamp((now - laid - FLY) / max(hatch - laid - FLY, 0.1), 0, 1)
	local off, round, glow = Vector3.zero, CFrame.identity, 0
	if u < 1 and from then
		-- long in the air, end over end
		off = r.base.CFrame:PointToObjectSpace(from) * (1 - u) + V(0, 4 * 9 * u * (1 - u), 0)
		round = B.turn(-(1 - u) ^ 1.3 * 460, r.seed * 57)
		shape.at.tall, shape.v.tall = 1 + 0.22 * sin(pi * min(1, u * 1.15)), 0
	else
		if not r.lies then
			r.lies = t
			if now - laid < FLY + 0.7 then
				shape.v.tall, shape.v.x, shape.v.z = -13, 170 * (random() - 0.5), 170 * (random() - 0.5)
				if lent.splat then lent.splat(r.base.Position - V(0, 2.2, 0)) end
			end
		end
		-- its heart: two beats and a rest, ever quicker
		local pace = 1.1 + 2.6 * late ^ 1.5
		r.beatAt += dt * pace
		local h = r.beatAt % 1
		local beat = math.exp(-((h - 0.12) / 0.06) ^ 2) + 0.6 * math.exp(-((h - 0.34) / 0.06) ^ 2)
		glow = beat * (0.25 + 0.45 * late)
		-- and what is in it pushes
		if t > r.pushAt then
			r.pushAt = t + (0.75 - 0.6 * late) * (0.6 + 0.8 * random())
			local a, much = random() * 2 * pi, 60 + 260 * late ^ 1.6
			shape.v.x += much * cos(a)
			shape.v.z += much * sin(a)
			shape.v.tall += (random() < 0.5 and -1 or 1) * (0.6 + 2.6 * late)
		end
		local last = smooth((late - 0.88) / 0.12)
		spring(shape, { tall = 1 + 0.035 * beat + 0.24 * last, x = 0, z = 0 }, dt, 17, 0.5)
		if r.hurt > 0.5 and not r.stung then shape.v.x += 190 * (random() - 0.5) shape.v.z += 190 * (random() - 0.5) shape.v.tall -= 3 end
		r.stung = r.hurt > 0.5
		round = B.turn(clamp(shape.at.x, -24, 24) + 1.6 * last * sin(t * 47), r.seed * 57, clamp(shape.at.z, -24, 24) + 1.6 * last * sin(t * 53))
	end
	local tall = clamp(shape.at.tall, 0.55, 1.5)
	local wide = 1 / math.sqrt(tall)
	shell.Size = V(r.whole.X * wide, r.whole.Y * wide, r.whole.Z * tall) -- it lies on its side in its mesh: z is up
	joint.Transform = CFrame.new(off) * round * CFrame.new(0, r.whole.Z * (tall - 1) / 2, 0)
	shell.Color = r.tint:Lerp(Color3.new(1, 1, 1), clamp(glow, 0, 0.8))
	if late >= 1 and not r.popped then
		r.popped = true
		skin(shell, r.whole)
		if lent.hatch then lent.hatch(r.base.Position) end
	end
end
return M
