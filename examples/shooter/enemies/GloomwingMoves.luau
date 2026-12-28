-- SALTLINE GloomwingMoves: how the Gloomwing moves on your screen.
-- step(r, dt): r is what SaltlineMobs keeps of each mob. Only for the eyes: where it flies and what it hits is the server's. Dead it goes limp (Ragdolls).
-- The forest's boss: a moth as big as a truck, with a mantis' arms. Every beat of its wings lifts all of it, and between beats it sinks; its legs and
-- its long tail hang below and come after. Now and then it stops beating, sinks on spread wings and catches itself with two hard strokes. It hones its
-- blades on one another, licks one, cracks its tail. It finds you: upright, wings thrown wide so their eyes stare at you, a scream, two cuts, and down.
-- Breath: head far back, mouth shut, it fills, whips forward and heaves the stream out in pumps that push it back. Volley: six, its head snapping to
-- where each one goes. Blades: two great strokes up, blades over its head, wings folded, it drops on you, throws the wings open and buries both blades
-- in the ground; it has to tear them loose. Badly hurt one wing is lame, and it hangs crooked and falls and catches itself.
local T = require(script.Parent:WaitForChild("MobTools"))
local M = {}
local bend, toward, smooth, spring = T.bend, T.toward, T.smooth, T.spring
local rad, sin, cos, clamp, random, pi, abs, max = math.rad, math.sin, math.cos, math.clamp, math.random, math.pi, math.abs, math.max
local LEVEL = Vector3.new(1, 0, 1)
local footing, puff = nil, function(_, _) end
M.REAR = 2.2 -- seconds it threatens you
function M.setup(lent) footing, puff = lent.footing or lent.ground, lent.puff or puff end
-- What it does with itself, and how many seconds that takes
local MOODS = { hone = 2.3, lick = 2.6, shake = 1.1, crack = 1.5, scan = 2.8, stretch = 2.6, roar = 1.3 }
local CALM, WATCH = { "hone", "lick", "shake", "crack", "scan", "scan", "stretch" }, { "hone", "crack", "shake", "roar" }
-- 0, up to 1 and down to 0 again: u from a to b, c to d
local function hill(u, a, b, c, d) return smooth((u - a) / (b - a)) * (1 - smooth((u - c) / (d - c))) end
-- dust off the ground under it, if that is near enough. wide: how far out on either side
local function wash(r, wide, count, ahead)
	if not r.near or not footing then return end
	for _, s in { -1, 1 } do
		local hit = workspace:Raycast(r.base.CFrame * Vector3.new(wide * s, 0, ahead or 0), Vector3.new(0, -13, 0), footing)
		if hit then puff(hit.Position + Vector3.new(0, 0.4, 0), count) end
	end
end

function M.step(r, dt)
	local j, n, t = r.joints, r.stun, r.t
	if not j.Body or not j.Abd4 or not j.Head or not j.Neck or r.down then return end
	local base, live = r.base.CFrame, 1 - n
	if not r.hull then
		r.hull, r.neck, r.skull, r.jaws = T.zero("x", "y", "z", "side", "up", "back"), T.zero("x", "y"), T.zero("x", "y", "z"), T.zero("open")
		r.tail = T.zero("x1", "x2", "x3", "x4", "y1", "y2", "y3", "y4")
		r.limbs, r.arms, r.blades = {}, {}, {}
		for _, side in { 1, -1 } do
			local s = side == 1 and "R" or "L"
			table.insert(r.arms, { side = side, arm = j["Arm" .. s], blade = j["Blade" .. s], s = T.zero("x", "y", "b", "c") })
			for row = 1, 2 do table.insert(r.limbs, { side = side, row = row, thigh = j[`Thigh{s}_{row}`], shin = j[`Shin{s}_{row}`], s = T.zero("x", "y", "s", "f"), at = row * 1.9 + side }) end
			for k = 1, 2 do table.insert(r.blades, { side = side, k = k, joint = j[`Wing{s}_{k}`] }) end
		end
		r.swift, r.beat, r.power, r.struck, r.kicked, r.flap = Vector3.zero, r.seed, 1, 0, 0, 1
		r.open, r.sweep, r.boost, r.glide, r.glideNext = 0, 0, 0, 0, t + 1.5 + 3 * random()
		r.peekAt, r.peek, r.lame = 0, Vector3.zero, random() < 0.5 and -1 or 1
		r.moodNext, r.moodAt, r.moodSide, r.moodDone, r.worn, r.wornAt = t + 1 + 2 * random(), -9, 1, 0, r.worn or 0, 0
	end
	local hull, neck, skull, tail, jaws = r.hull, r.neck, r.skull, r.tail, r.jaws
	local step = r.mark and base.Position - r.mark or Vector3.zero
	r.mark = base.Position
	if step.Magnitude < 14 then r.swift = r.swift:Lerp(base:VectorToObjectSpace(step / max(dt, 1 / 240)), 1 - math.exp(-14 * dt)) end
	local v, jerk = r.swift, r.swift - r.flow
	local fast = (v * LEVEL).Magnitude
	-- worn: 0 to 1, how badly it is hurt
	if t > r.wornAt then
		r.wornAt = t + 0.3
		local model = r.base.Parent
		local full, now = model and model:GetAttribute("MaxHealth"), model and model:GetAttribute("Health")
		r.wornTo = r.frail or full and now and full > 0 and clamp((0.55 - now / full) / 0.35, 0, 1) or 0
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

	-- the breath. suck: it fills itself. pour: the stream
	local suck = what == "Breath" and busy and since < -0.09 and smooth(b / (wind * 0.62)) or 0
	local pour = what == "Breath" and busy and since >= 0 and since < spec.Time and 1 or 0
	r.suck, r.pour = toward(r.suck or 0, suck, dt, suck > 0 and 11 or 26) * live, toward(r.pour or 0, pour, dt, pour > 0 and 30 or 9) * live
	if what == "Breath" and busy and since > -0.09 and since < 0.3 and r.whipAt ~= r.actAt then -- the whip: head first, then the body, the tail last
		r.whipAt = r.actAt
		skull.v.x -= 330
		neck.v.x -= 300
		hull.v.x -= 130
		hull.v.back -= 17
		tail.v.x3 += 160
		tail.v.x4 += 260
	end
	if pour > 0 then r.pourAt = r.actAt end
	suck, pour = r.suck, r.pour
	-- surge: 0 to 1, each heave, in time with the jet (PULSE in AcidFX)
	local surge = pour * (0.5 + 0.5 * sin(since * 2.2 * 2 * pi + 1.2))
	if r.pourAt == r.actAt and what == "Breath" and since < 9 and since >= spec.Time and r.driedAt ~= r.actAt then -- the last of it comes up
		r.driedAt, r.dryAt = r.actAt, t
		skull.v.x += 180
		neck.v.x += 150
		hull.v.up += 5
		hull.v.back -= 6
	end
	local dry = t - (r.dryAt or -9)
	local tired = dry < 1.7 and hill(dry, 0, 0.2, 1.1, 1.6) * live or 0
	local clean = dry < 1.7 and hill(dry, 0.5, 0.62, 0.8, 1.25) * live or 0

	-- the volley: r.kick is 1 with each shot that leaves it
	local draw = what == "Volley" and busy and (since < 0 and smooth(b / (wind * 0.7)) or since < (spec.Count - 1) * spec.Every and 0.55 or 0) or not r.mob and smooth(r.aim) * 0.8 or 0
	r.draw = toward(r.draw or 0, draw, dt, 16) * live
	draw = r.draw
	if r.kick > r.kicked + 0.3 and (what == "Volley" or not r.mob) then
		r.spat = -(r.spat or 1)
		skull.v.x -= 420
		skull.v.z += 130 * r.spat
		neck.v.x -= 190
		hull.v.back += 10
		hull.v.up += 2.5
		hull.v.x += 46
		hull.v.z += 46 * r.spat
		tail.v.x2 += 90
		tail.v.x3 += 150
		tail.v.x4 += 230
		jaws.at.open = 40
		for _, l in r.limbs do l.s.v.y += 120 end
	end
	r.kicked = r.kick

	-- the blades. coil: up and back. stoop: it falls on you, wings folded. flare: wings thrown open. cut: the blades come down. stuck: they are in the ground
	local coil, stoop, flare, cut, stuck = 0, 0, 0, 0, 0
	local k = -9 -- seconds from when it hits the ground
	if what == "Blades" and busy then
		if since < 0 then
			coil = smooth(b / (0.5 * wind))
			r.diveFor = nil
			for i = 1, 2 do -- two great strokes
				if b > (i - 1) * 0.42 * wind and (r.strokeAt ~= r.actAt or r.strokes < i) then
					r.strokeAt, r.strokes = r.actAt, i
					hull.v.up += 11
					hull.v.back += 5
					r.boost = 1
				end
			end
		else
			if not r.diveFor then
				r.diveFor = r.spot and clamp((base.Position - r.spot).Magnitude / spec.Speed, 0.25, 1) or 0.35
				hull.v.x -= 260
				hull.v.back -= 26
				tail.v.x2 -= 160
				tail.v.x3 -= 220
			end
			k = since - r.diveFor
			local close = r.spot and (base.Position - r.spot - Vector3.new(0, spec.Low, 0)).Magnitude < 15 or k > -0.17
			if close then r.closeAt = r.actAt end
			local shut = r.closeAt == r.actAt
			stoop = shut and 0 or 1
			flare = shut and k < 0.02 and 1 or 0
			cut = (shut and k > -0.07 or k > 0) and 1 or 0
			stuck = k > 0 and k < 0.56 and 1 or 0
			if shut and r.flaredAt ~= r.actAt then
				r.flaredAt = r.actAt
				hull.v.x += 230
				for _, l in r.limbs do l.s.v.y += 420 end
			end
			if k > 0 and r.slamAt ~= r.actAt then -- it hits: all of it sags into the blades, and the tail is thrown up
				r.slamAt, r.tugs = r.actAt, 0
				hull.v.up -= 17
				hull.v.x -= 150
				skull.v.x += 260
				neck.v.x += 130
				tail.v.x1 -= 60
				tail.v.x2 -= 110
				tail.v.x3 -= 170
				tail.v.x4 -= 230
				for _, l in r.limbs do l.s.v.x += 330 end
				wash(r, 3.2, 12, -6)
				wash(r, 11, 10, -1)
				wash(r, 9, 8, 6)
			elseif k > 0.24 and k < 0.5 and r.tugs < (k > 0.4 and 2 or 1) then -- stuck: it tugs
				r.tugs += 1
				hull.v.back += 8
				hull.v.up += 6
				hull.v.z += 60 * r.lame
				wash(r, 3, 3, -6)
			elseif k > 0.56 and r.rippedAt ~= r.actAt then -- and out they come
				r.rippedAt = r.actAt
				hull.v.up += 13
				hull.v.back += 9
				hull.v.x += 130
				r.boost = 1
				for _, a in r.arms do a.s.v.x += 420 a.s.v.b += 520 end
				wash(r, 3, 8, -6)
			end
		end
	end
	r.coil, r.stoop = toward(r.coil or 0, coil, dt, coil > 0 and 9 or 26) * live, toward(r.stoop or 0, stoop, dt, stoop > 0 and 22 or 30) * live
	r.flare, r.cut, r.stuck = toward(r.flare or 0, flare, dt, flare > 0 and 34 or 22) * live, toward(r.cut or 0, cut, dt, cut > 0 and 44 or 7) * live, toward(r.stuck or 0, stuck, dt, stuck > 0 and 40 or 12) * live
	coil, stoop, flare, cut, stuck = r.coil, r.stoop, r.flare, r.cut, r.stuck
	-- low: 1 when it is right above the ground. Its wings may not beat into it then
	local low = 0
	if what == "Blades" and footing and since > 0 and since < 4 then
		local hit = workspace:Raycast(base.Position, Vector3.new(0, -18, 0), footing)
		low = hit and clamp((17 - hit.Distance) / 9, 0, 1) or 0
	end
	r.low = toward(r.low or 0, low, dt, 12)
	-- up again: hard work
	local climb = r.slamAt == r.actAt and what == "Blades" and (k > 0.56 and 1 or not busy and hill(left, -0.1, 0, 1.1, 2)) or 0
	r.climb = toward(r.climb or 0, climb * live, dt, 7)
	climb = r.climb

	---- it finds you
	if r.track > 0.25 and (r.watched or 0) <= 0.25 and t - (r.rearAt or -9) > 9 then r.rearAt, r.cuts = t, 0 end
	r.watched = r.track
	local acts = max(suck, pour, draw, coil, stoop, flare, cut, stuck, 0.6 * climb)
	local free = live * (1 - acts)
	local q = (t - (r.rearAt or -9)) / M.REAR
	local rear = q < 1 and hill(q, 0, 0.17, 0.74, 0.9) * free or 0
	local scream = q < 1 and hill(q, 0.16, 0.22, 0.44, 0.52) * free or 0
	if q > 0.5 + 0.14 * (r.cuts or 9) and q < 0.8 and (r.cuts or 9) < 2 and free > 0.5 then -- one blade, then the other
		r.cuts += 1
		local s = r.cuts == 1 and 1 or -1
		for _, a in r.arms do if a.side == s then a.cutAt = t end end
		hull.v.y += 80 * s
		hull.v.z -= 60 * s
		hull.v.back -= 6
		skull.v.y += 120 * s
	end
	if q > 0.79 and q < 1 and free > 0.5 and r.snapAt ~= r.rearAt then
		r.snapAt = r.rearAt
		hull.v.x -= 150
		hull.v.back -= 12
		r.boost = 1
	end

	---- a hit: it is too big to be thrown about. Its head jerks, a wave runs down the tail
	if r.hurt > r.struck + 0.3 and t - (r.struckAt or -9) > 0.17 then
		r.struckAt = t
		local s = random() < 0.5 and -1 or 1
		skull.v.y -= 210 * s
		skull.v.z += 190 * s
		skull.v.x += 110
		neck.v.y -= 60 * s
		hull.v.z += 52 * s
		hull.v.up -= 3.4
		hull.v.back += 2.6
		tail.v.y2 += 90 * s
		tail.v.y3 += 150 * s
		tail.v.y4 += 210 * s
		jaws.at.open = max(jaws.at.open, 26)
		for _, a in r.arms do a.s.v.x += 120 * random() a.s.v.b += 200 * random() end
		if t > (r.angryAt or 0) and random() < 0.3 then r.angryAt, r.moodNext, r.moodWant = t + 5, t + 0.15, "roar" end
	end
	r.struck = r.hurt

	---- left alone
	local calm = free * (1 - rear) * clamp(1.5 - fast / 8, 0, 1)
	if calm < 0.25 then
		if r.mood then r.mood, r.moodNext = nil, t + 0.6 + random() end
	elseif not r.mood and t > r.moodNext and q > 1 then
		local list = r.track > 0.3 and WATCH or CALM
		local name = r.moodWant or list[random(#list)]
		if name == r.moodWas and not r.moodWant then name = list[random(#list)] end
		r.moodWant, r.moodWas = nil, name
		r.mood, r.moodAt, r.moodSide, r.moodDone = name, t, random() < 0.5 and -1 or 1, 0
	end
	-- what that adds. h: head, b: body, a: tail
	local hx, hy, hz, bx, ax, gape, still, wag, hone, lick, reach_, roar, chew = 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
	local side, u = r.moodSide, 0
	if r.mood then
		u = (t - r.moodAt) / MOODS[r.mood]
		local on = hill(u, 0, 0.16, 0.84, 1) * calm
		if r.mood == "hone" then
			hone, still = on, 0.6 * on
			hx, hy, hz = -15 * on, 8 * side * sin(u * 14) * on, 7 * side * on
		elseif r.mood == "lick" then
			-- it holds one blade up to its mouth, and draws it through
			lick, still = on, 0.7 * on
			hx, hy, hz, chew = (-11 + 5 * sin(t * 6.5)) * on, -17 * side * on, (12 + 5 * sin(t * 6.5 - 0.8)) * side * on, on
		elseif r.mood == "shake" then
			wag = hill(u, 0, 0.2, 0.45, 0.95) * calm
			gape = 12 * wag
		elseif r.mood == "crack" then
			-- the tail winds up, and cracks like a whip
			ax = -13 * hill(u, 0, 0.3, 0.36, 0.44) * calm
			if u > 0.4 and r.moodDone == 0 then
				r.moodDone = 1
				tail.v.x1 += 90
				tail.v.x2 += 200
				tail.v.x3 += 330
				tail.v.x4 += 460
				hull.v.x += 26
			end
		elseif r.mood == "scan" then
			-- slowly from one side to the other, a stop, and back to something it saw
			still = on
			local s = u < 0.6 and -1 + 2 * smooth((u - 0.12) / 0.42) or 1 - 1.25 * smooth((u - 0.68) / 0.05)
			hy, hx, hz = -34 * side * s * on, (-13 + 5 * sin(u * 9)) * on, 9 * side * (u > 0.68 and 1 or 0) * on
		elseif r.mood == "stretch" then
			-- neck, arms and tail as long as they go, with a yawn
			reach_ = hill(u, 0.05, 0.4, 0.62, 0.85) * calm
			hx, gape, ax, bx = 15 * reach_, 36 * reach_, -11 * reach_, 7 * reach_
		elseif r.mood == "roar" then
			roar = hill(u, 0.08, 0.2, 0.62, 0.95) * calm
			hx, gape, bx = -8 * hill(u, 0, 0.08, 0.1, 0.22) + 12 * roar, 44 * roar, 7 * roar
		end
		if u >= 1 then r.mood, r.moodNext = nil, t + 0.5 + (r.track > 0.3 and 2.6 or 1.8) * random() end
	end
	local quiet = 1 - 0.85 * still
	if t > r.peekAt then
		r.peekAt = t + 0.7 + 2.2 * random() ^ 2
		r.peek = Vector3.new(-20 + 24 * random(), -38 + 76 * random(), -9 + 18 * random())
	end
	local go = clamp(-v.Z / 13, 0, 1) * (1 - acts)
	-- in front of you it weaves, slowly, in an eight
	local cast = r.track * free * (1 - rear) * clamp(1.3 - fast / 9, 0, 1) * (1 - 0.6 * worn)
	local weave = t * 1.25 + r.seed

	---- the wings
	r.boost = toward(r.boost, 0, dt, 1.7)
	if r.glide_ then
		if t > r.glide_ or free < 0.6 or rear > 0.1 then -- two hard strokes catch it
			r.glide_, r.glideNext, r.boost = nil, t + 2.2 + 3.5 * random() * (1 - 0.6 * worn), 1
			hull.v.up += 6 + 3 * worn
			hull.v.x += 24
		end
	elseif t > r.glideNext and free > 0.8 and rear < 0.05 and not r.mood then
		r.glide_ = t + 0.55 + 0.55 * random() + 0.35 * go
		if worn > 0.4 then hull.v.up -= 6 hull.v.z -= 60 * r.lame end -- hurt it drops
	end
	r.glide = toward(r.glide, r.glide_ and 1 or 0, dt, r.glide_ and 6 or 14)
	local glide = r.glide * free
	local spread = max(rear, 0.75 * roar)
	local flap = (1 - 0.9 * glide) * (1 - 0.94 * spread) * (1 - stoop) * (1 - 0.95 * flare) * (1 - 0.9 * stuck)
	r.flap = toward(r.flap, flap, dt, 16)
	flap = r.flap
	local cough = n > 0.15 and 0.45 + 0.35 * sin(t * 5.3) * sin(t * 3.1) or 1 -- stunned they hardly hold it
	r.power = toward(r.power, clamp(0.92 + 0.02 * v.Y + 0.32 * r.boost + 0.28 * climb + 0.12 * pour + 0.2 * coil - 0.14 * go - 0.1 * hone, 0.5, 1.4) * cough, dt, 10)
	local power = r.power
	r.beat += dt * (9.6 + 3.8 * r.boost + 4.4 * climb + 4.2 * pour + 2 * coil + 0.9 * go + 0.8 * sin(t * 0.7 + r.seed) + 1.6 * n) * (1 - 0.8 * glide) * (0.25 + 0.75 * flap)
	-- each stroke down, when it is low, blows the dust off the ground
	local count = math.floor((r.beat - 2.4) / (2 * pi))
	if count ~= r.count then
		r.count = count
		if flap > 0.5 then wash(r, 7, power > 1.1 and 5 or 2) end
	end
	r.open = toward(r.open, 9 * glide + 27 * spread + 20 * coil * (since < -0.25 and 0.3 or 1) - 17 * stoop + 26 * flare - 33 * max(stuck, k > 0 and cut or 0) + 21 * r.low * flap * (1 - stuck) - 13 * n - 3 * worn, dt, flare > 0.3 and 26 or stuck > 0.2 and 30 or stoop > 0.2 and 24 or 11)
	r.sweep = toward(r.sweep, 17 * spread - 9 * go - 63 * stoop + 24 * flare + 8 * coil + 6 * pour - 6 * n + 5 * suck, dt, max(stoop, flare) > 0.2 and 24 or 10)
	local rattle = (3 * rear + 4 * scream + 2.4 * roar) * sin(t * 57) + 1.3 * stoop * sin(t * 71) + 1.2 * glide * sin(t * 17)
	local heave = 0 -- what the stroke does to all of it
	for _, w in r.blades do
		local a = r.beat - (w.k == 2 and 0.95 or 0)
		a -= 0.42 * sin(a) -- down quick, up slow
		local bad = w.side == r.lame and worn or 0
		local wide = (w.k == 1 and 35 or 29) * power * flap * (1 - 0.45 * bad) * (1 - 0.3 * r.low)
		if w.k == 1 then heave += 0.5 * cos(a) * power * flap end
		bend(w.joint, (w.k == 1 and 5 or 3) + r.open * (w.k == 1 and 1 or 0.8) + wide * sin(a) - 11 * bad + rattle + 5 * bad * sin(t * 13) * flap - 15 * wag * sin(t * 43),
			((w.k == 1 and 1 or 0.62) * r.sweep - 10 * power * flap * sin(a)) * w.side,
			(-19 * power * flap * cos(a) - (w.k == 1 and 24 or 18) * spread + 14 * flare) * w.side)
	end

	---- the body
	-- which way it falls, degrees down
	local fall = clamp(math.deg(math.atan2(v.Y, max(2, -v.Z))), -66, 0)
	local sag = worn * max(0, sin(t * 1.3 + r.seed) + sin(t * 2.2)) ^ 2 * 0.3
	local shiver = 0.9 * scream * sin(t * 47) + 0.6 * roar * sin(t * 47) + 0.7 * suck * suck * sin(t * 40) + 0.35 * pour * sin(t * 46) + 0.8 * coil * coil * sin(t * 43) * (since > -0.35 and 1 or 0)
	local loose = 1 - max(coil, stoop, flare, cut, stuck)
	spring(hull, {
		x = ((1.05 * clamp(v.Z, -16, 12) + clamp(1 * jerk.Z, -12, 16)) * loose + 2 * sin(t * 0.9 + r.seed) * quiet - 7 * cast + bx + 5 * worn + 4 * glide) * live
			+ 47 * rear + 23 * suck - 9 * pour + 5 * surge - 7 * tired + 13 * draw + 33 * coil + (0.8 * fall - 15) * stoop + 13 * flare - 13 * max(stuck, k > 0 and cut or 0) + 15 * climb * (1 - cut) * (1 - 0.7 * r.low) + n * (9 + 6 * sin(t * 2.6)),
		y = (0.22 * r.peek.Y * calm * (1 - r.track) * quiet + 6 * cast * cos(weave)) * live + 12 * n * sin(t * 1.5) + 0.12 * skull.at.y * pour,
		z = (clamp(-1.15 * v.X - 0.7 * jerk.X + 13 * r.turn * clamp(fast / 8, 0.3, 1), -30, 30) * loose - 10 * cast * cos(weave) + 3 * sin(t * 0.77 + r.seed) * quiet - r.lame * worn * (11 + 13 * sag)) * live + n * (11 * sin(t * 2.3) + 7),
		side = 1.7 * cast * sin(weave) + 0.35 * sin(t * 0.8 + r.seed) * quiet * live + n * 0.9 * sin(t * 1.5),
		up = 0.3 * sin(t * 1.1 + r.seed) * quiet + 0.7 * cast * sin(2 * weave) - 1.3 * glide + 1.1 * rear + 1 * suck - 0.5 * surge + 0.6 * draw + 3.4 * coil + 0.9 * flare - 1.15 * max(stuck, k > 0 and k < 0.56 and cut or 0) - 0.8 * worn - 1.5 * sag - 2.4 * n - 0.5 * tired,
		back = 0.3 * sin(t * 0.63 + r.seed) * quiet + 0.9 * rear + 2.1 * suck - 0.9 * pour + 1.1 * surge + 1.1 * draw + 3 * coil - 0.5 * roar,
	}, dt, 6.5 + 9 * max(stoop, flare, cut, stuck) + 3 * max(pour, suck, rear, coil, draw), 0.95)
	local p = hull.at
	j.Body.Transform = CFrame.new(p.side, p.up + heave, p.back + 0.05 * shiver)
		* CFrame.fromEulerAnglesYXZ(rad(p.x + 1.7 * heave + 1.3 * shiver), rad(p.y), rad(p.z + 7 * wag * sin(t * 31) + shiver))
	-- its belly is full: it swings in there, and is pumped
	if j.Core then
		local pump = 0.16 * suck * sin(b * b * 20) + 0.2 * draw * sin(t * 17) + 0.16 * surge + 0.1 * rear * sin(t * 31) + 0.05 * sin(t * 2.2 + r.seed)
		j.Core.Transform = CFrame.new(clamp(0.012 * hull.v.z, -0.2, 0.2), clamp(-0.03 * hull.v.up - 0.12 * heave, -0.28, 0.28) + pump, 0)
	end

	---- the tail: every piece a little later than the one before
	local lagX, lagY = clamp(0.55 * jerk.Z, -9, 11) + clamp(0.5 * v.Y, -7, 7), clamp(-5 * r.turn + 0.45 * jerk.X, -13, 13)
	local goal = {}
	for i = 1, 4 do
		local roll = i - 1 -- the wave runs down it
		goal["x" .. i] = (({ 2, 0, -2, -4 })[i] - ({ 5, 6, 6, 5 })[i] * go + lagX * (0.5 + 0.2 * i) + ax * (0.4 + 0.25 * i)) * (1 - 0.8 * stoop) * (1 - rear)
			- 1.7 * i * heave * live + (1.4 + 0.7 * i) * sin(t * 1.5 + r.seed - 0.75 * roll) * quiet * live
			+ ({ 13, 16, 18, 20 })[i] * rear + ({ 12, 13, 15, 17 })[i] * suck - ({ 2, 3, 5, 7 })[i] * pour + ({ 2, 3, 4, 5 })[i] * surge + ({ 7, 9, 10, 12 })[i] * draw
			+ ({ 12, 14, 16, 18 })[i] * coil - ({ 0, 2, 5, 7 })[i] * stoop - ({ 3, 5, 6, 7 })[i] * flare - ({ 5, 4, 2, 2 })[i] * max(stuck, k > 0 and cut or 0)
			- ({ 5, 7, 8, 8 })[i] * r.low + ({ 3, 4, 6, 8 })[i] * worn + ({ 7, 9, 11, 12 })[i] * n
		goal["y" .. i] = ((lagY * (0.4 + 0.2 * i) + (1.8 + 0.9 * i) * sin(t * 1.02 + r.seed - 0.7 * roll) - (2 + 1.6 * i) * cast * cos(weave - 0.6 * roll)) * quiet) * (1 - 0.8 * acts) - 0.16 * p.y
			+ (2 + 2 * i) * n * sin(t * 1.9 - 0.7 * roll) + 1.4 * i * stoop * sin(t * 19 - 1.1 * roll)
	end
	spring(tail, goal, dt, 8.5 + 7 * max(stoop, flare, cut), 0.62)
	for i = 1, 4 do bend(j["Abd" .. i], clamp(tail.at["x" .. i], -24, 34 - 29 * r.low), clamp(tail.at["y" .. i], -26, 26) - (3 + 2.5 * i) * wag * sin(t * 31 - 0.8 * i)) end

	---- the head: on you, whatever the rest does. The neck does a part of it, the head the rest
	local lookY, lookX = 0, 0
	if r.goal and r.track > 0.02 then
		local d = base:PointToObjectSpace(r.goal) - Vector3.new(p.side, 2 + p.up, -5 + p.back)
		lookY, lookX = clamp(math.deg(math.atan2(-d.X, -d.Z)), -62, 62), clamp(math.deg(math.atan2(d.Y, (d * LEVEL).Magnitude)), -76, 30)
	end
	local see = r.track * live * (1 - 0.8 * max(stoop, flare, cut)) * (1 - 0.45 * climb)
	local lone = (1 - r.track) * quiet * calm
	-- before the blow it looks away from you, up: that is where it takes the swing from
	local up = 31 * suck * (1 - pour) + 17 * draw * (since < 0 and 1 or 0.4)
	spring(neck, {
		x = clamp((0.4 * lookX - 0.45 * p.x) * see - 0.35 * p.x * (1 - r.track) * live + 0.35 * r.peek.X * lone, -34, 26) + 0.4 * up - 8 * rear + 10 * scream + 0.4 * hx - 11 * n - 6 * worn + 6 * surge + 5 * coil - 5 * tired - 4 * max(stuck, k > 0 and cut or 0),
		y = 0.4 * (lookY - p.y) * see + 0.4 * r.peek.Y * lone + 0.4 * hy + 5 * n * sin(t * 1.9),
	}, dt, 13 + 9 * max(pour, draw), 0.95)
	local tight = max(pour, draw * (since > 0 and 1 or 0))
	spring(skull, {
		x = (lookX - p.x - neck.at.x) * see + (0.65 * r.peek.X * lone - 0.4 * p.x * (1 - r.track)) * live + 0.7 * up + 0.7 * hx - 6 * scream - 17 * n - 8 * worn - 12 * tired + 2.5 * surge,
		y = (lookY - p.y - neck.at.y) * see + 0.65 * r.peek.Y * lone + 0.65 * hy + 9 * n * sin(t * 1.9 - 0.5) + 6 * scream * sin(t * 13),
		z = -0.5 * p.z * live + r.peek.Z * lone + hz + 8 * n * sin(t * 1.7) + 6 * cast * sin(weave + 1) * (1 - tight),
	}, dt, 15 + 11 * tight, 0.92)
	bend(j.Neck, clamp(neck.at.x, -32, 34) + 0.5 * shiver, clamp(neck.at.y, -30, 30))
	bend(j.Head, clamp(skull.at.x, -48, 42) + shiver, clamp(skull.at.y, -48, 48) + 13 * clean * sin(t * 24), clamp(skull.at.z, -28, 28) + 13 * clean * sin(t * 24 + 0.8) - 11 * wag * sin(t * 31 + 0.8))
	local gnaw = max(0, sin(t * 1.3 + r.seed)) ^ 10 * (0.5 + 0.5 * sin(t * 23)) * 12 * live
	spring(jaws, { open = 3 + gnaw + gape + (7 + 6 * sin(t * 6.5)) * chew + 20 * rear + 26 * scream - 6 * suck + 34 * pour + 6 * surge + 9 * draw + 24 * coil + 30 * max(stoop, flare) + 12 * stuck + 4 * see + 12 * n + 9 * worn + 13 * tired }, dt, 22, 0.85)
	local open = clamp(jaws.at.open, -5, 48)
	bend(j.Jaw, -0.72 * open)
	bend(j.JawR, 0, -0.85 * open)
	bend(j.JawL, 0, 0.85 * open)

	---- the arms. x: the arm up, y: in, b: the blade up and out in front, c: the blade in
	local ready = r.track * free * (1 - rear)
	for _, l in r.arms do
		if not l.arm or not l.blade then continue end
		local s = l.side
		local w = sin(t * 1.4 + r.seed + 0.9 * s)
		local swing = clamp(1.4 * jerk.Z, -14, 18)
		local x = (4 + 2.5 * w - 2.2 * heave * 2 - 0.4 * clamp(v.Y, -12, 12) - 9 * worn) * free + 11 * ready
		local y = (3 + 2 * w) * free + 5 * ready
		local bl = (-7 + 4 * sin(t * 1.4 + r.seed + 0.9 * s - 0.8) - 4 * heave - 17 * go + swing - 11 * worn) * free + 21 * ready
		local c = (2 + 3 * sin(t * 1.1 + s)) * free + 5 * ready
		-- wide open to threaten
		x += 30 * rear - 12 * scream + 16 * suck + 5 * pour - 4 * surge + 11 * draw + 47 * coil + 18 * stoop + 44 * flare * (1 - cut) - 16 * cut * (1 - climb) + 8 * climb - 15 * n
		y += -26 * rear - 8 * suck - 9 * pour - 6 * draw - 4 * coil + 6 * cut
		bl += 34 * rear + 14 * suck + 20 * pour + 8 * surge + 14 * draw + 74 * coil + 50 * stoop + 84 * flare * (1 - cut) - 12 * cut * (1 - climb) + 6 * climb - 17 * n + 7 * n * sin(t * 2.3 + s)
		c += -22 * rear - 14 * suck - 18 * pour - 8 * draw - 9 * coil + 9 * cut
		if hone > 0 then -- one along the other, three long strokes and a twist
			local g = sin(u * 21) * s
			x, y, bl, c = x + (19 + 9 * g - x) * hone, y + (15 + 4 * g - y) * hone, bl + (31 + 17 * g - bl) * hone, c + (33 + 6 * g - c) * hone
		elseif lick > 0 and s == side then
			local g = sin(t * 3.25)
			x, y, bl, c = x + (29 + 4 * g - x) * lick, y + (8 - y) * lick, bl + (50 + 15 * g - bl) * lick, c + (13 + 9 * g - c) * lick
		elseif reach_ > 0 then
			x, y, bl, c = x + 22 * reach_, y - 15 * reach_, bl + 66 * reach_, c - 16 * reach_
		end
		-- the two cuts of the threat
		local e = l.cutAt and t - l.cutAt or 9
		if e < 0.5 then
			local over = 1 - smooth((e - 0.2) / 0.3)
			local down = smooth(e / 0.09)
			x += (24 * (1 - down) - 52 * down) * over
			bl += (40 * (1 - down) - 48 * down) * over
			y += 40 * down * over
			c += 36 * down * over
		end
		x += 12 * roar
		bl += 26 * roar
		c -= 12 * roar
		spring(l.s, { x = x, y = y, b = bl, c = c }, dt, 12 + 20 * max(cut, flare, e < 0.3 and 1 or 0) + 4 * max(hone, lick, rear), 0.8)
		local at = l.s.at
		bend(l.arm, clamp(at.x, -34, 68), clamp(at.y, -44, 44) * s)
		bend(l.blade, clamp(at.b, -38, 118) + 6 * wag * sin(t * 31 + s), clamp(at.c, -46, 58) * s)
	end

	---- the legs hang there. x: out, y: forward, s: the shin out, f: the shin forward
	local slack = 1 - max(coil, stoop, flare, cut, rear, 0.6 * pour)
	for _, l in r.limbs do
		if not l.thigh or not l.shin then continue end
		local s, i = l.side, l.row
		local w = sin(t * 1.35 + l.at + r.seed)
		local x = (-4 + 3 * w - s * clamp(0.8 * jerk.X, -12, 12) - 3.4 * heave - 0.7 * clamp(v.Y, -9, 9) - 5 * worn) * slack
		local y = (({ 7, -7 })[i] + 4 * cos(t * 1.1 + l.at) - 28 * go + clamp(1.5 * jerk.Z, -18, 30)) * slack
		local h = (-6 + 4 * sin(t * 1.35 + l.at + r.seed - 0.9) - 5 * heave - 8 * go) * slack
		local f = (-3 - 25 * go + clamp(1.5 * jerk.Z, -18, 28) + 4 * w) * slack
		x += 27 * rear + 14 * coil - 10 * stoop + 26 * flare + 15 * cut + 12 * pour - 6 * n
		y += ({ 20, -8 })[i] * rear + ({ 18, -10 })[i] * coil - 40 * stoop + 38 * flare + ({ 12, -12 })[i] * cut + ({ 15, 2 })[i] * pour + 5 * surge - 16 * reach_
		h += 20 * rear + 4 * sin(t * 33 + l.at) * scream - 26 * coil - 16 * stoop + 12 * flare + 22 * cut - 8 * pour
		f += 8 * rear + 10 * coil - 38 * stoop + 36 * flare + 6 * cut + 12 * pour - 14 * reach_ + 6 * n * sin(t * 2.7 + l.at)
		spring(l.s, { x = x, y = y, s = h, f = f }, dt, 9 + 1.2 * i + 8 * max(stoop, flare, cut), 0.58)
		local at = l.s.at
		bend(l.thigh, clamp(at.x, -26, 52), clamp(at.y, -54, 50) * s)
		bend(l.shin, clamp(at.s, -46, 46), clamp(at.f, -52, 50) * s)
	end
end
return M
