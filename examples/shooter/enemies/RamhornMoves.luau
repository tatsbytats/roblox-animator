-- SALTLINE RamhornMoves: how the Ramhorn moves on your screen.
-- step(r, dt): r is what SaltlineMobs keeps of each mob. Only for the eyes: where it is and what it hits is the server's. Dead it goes limp (Ragdolls).
-- A rhino beetle, the heaviest of the walkers. Every step lands. It breathes, snorts and scrapes the ground. It finds you: horn up, a swing to each
-- side, a stamp, and the horn comes down on you. Charge: it scrapes twice, sinks back on its hind legs, and goes: a gallop, hind legs, middle, front,
-- the horn level the whole way. It skids to a stop, or runs into something: then its tail flies up and it lies there dazed with its core in the air.
-- It is never quite still: it breathes (and pants after an effort), leans from foot to foot, sniffs, shakes itself, wipes its horn, stretches,
-- and turns all of itself after you. Badly hurt it droops, pants and spares one leg.
-- Toss: horn to the ground, under you, and up. Stomp: up on its hind legs, and down with everything it has.
local T, B = require(script.Parent:WaitForChild("MobTools")), require(script.Parent:WaitForChild("BugTools"))
local M = {}
local toward, smooth = T.toward, T.smooth
local sin, cos, clamp, random, pi = math.sin, math.cos, math.clamp, math.random, math.pi
local LEVEL = Vector3.new(1, 0, 1)
local WALK = { lift = 1.15, long = 3.2, quick = 0.17, slow = 0.44, out = 0.8, up = 4, down = 4, jolt = 1.5, sound = "StepHeavy", loud = 1.1 }
local RUSH = table.clone(WALK) -- in the gallop its feet are done here, this only feels for the ground
RUSH.jolt, RUSH.loud = 0, 0.8
-- the gallop. BEAT: seconds for all six legs. For each row: when it lands in that, studs it reaches ahead and behind, where the middle of that is
local BEAT = 0.3
local LAND = { 0.52, 0.27, 0 }
local STRIDE = { 1.9, 2.7, 2.6 }
local MIDDLE = { 0.7, 0, -0.5 }
M.REAR = 1.6 -- seconds it threatens you
function M.setup(lent) B.setup(lent) end
-- A front foot that scrapes the ground: u 0 to 1. Returns studs forward and up
local function scrape(u)
	if u < 0.42 then
		local k = smooth(u / 0.42)
		return -1.2 + 2.5 * k, 1.5 * sin(pi * k)
	end
	return 1.3 - 2.5 * ((u - 0.42) / 0.58) ^ 1.6, 0
end
-- What it does with itself. Each: seconds, and whether it also does that while it watches you
local MOODS = { sniff = { 2.6 }, shake = { 1, true }, wipe = { 2.3 }, stretch = { 2.8 }, shift = { 1.1, true }, flick = { 1.2, true }, listen = { 1.7 } }
local CALM, WATCH = { "sniff", "shake", "wipe", "stretch", "shift", "shift", "flick", "listen" }, { "flick", "shift", "shift", "shake" }
local function mood(r, name, k)
	r.mood, r.moodAt, r.moodSide, r.moodDone = name, r.t, k or (random() < 0.5 and -1 or 1), 0
end
function M.step(r, dt)
	local j, n, t = r.joints, r.stun, r.t
	if not j.Body or not j.Abdomen or not j.Head or r.down then return end
	local base, live = r.base.CFrame, 1 - n
	if not r.legs then
		local man = r.base.Parent and r.base.Parent:FindFirstChildOfClass("Humanoid")
		r.floor = -r.base.Size.Y / 2 - (man and man.HipHeight or r.hip or 3)
		r.legs, r.span = B.legs(r, r.floor)
		for _, leg in r.legs do
			leg.tip += Vector3.new(leg.side * 0.25, 0, ({ 0.5, 0, 0.2 })[leg.row])
			leg.much = ({ 0.95, 1, 1.1 })[leg.row]
		end
		r.trunk, r.neck, r.rump, r.jaws = T.zero("x", "y", "z", "up", "back", "side"), T.zero("x", "y", "z"), T.zero("x", "y", "z"), T.zero("open")
		r.swift, r.swing, r.struck, r.hill, r.side, r.rise, r.beat, r.gallop, r.paw = Vector3.zero, 0, 0, 0, 0, 0, 0, 0, 1
		r.peek, r.peekAt, r.snortAt, r.chewAt, r.pawAt = Vector3.zero, 0, t + 1 + 3 * random(), 0, -9
		r.tire, r.lungs, r.moodNext, r.moodAt, r.moodSide, r.worn, r.wornAt = 0, r.seed, t + 1 + 2 * random(), -9, 1, r.worn or 0, 0
	end
	local trunk, neck, rump, jaws = r.trunk, r.neck, r.rump, r.jaws
	local step = r.mark and base.Position - r.mark or Vector3.zero
	r.mark = base.Position
	if step.Magnitude < 12 then r.swift = r.swift:Lerp(base:VectorToObjectSpace(step / math.max(dt, 1 / 240)), 1 - math.exp(-14 * dt)) end
	local v = r.swift * LEVEL
	local jerk = (r.swift - r.flow) * LEVEL
	local fast = v.Magnitude
	local run = clamp(fast / 6, 0, 1)
	-- worn: 0 to 1, how badly it is hurt
	if t > r.wornAt then
		r.wornAt = t + 0.3
		local full, now = r.base.Parent and r.base.Parent:GetAttribute("MaxHealth"), r.base.Parent and r.base.Parent:GetAttribute("Health")
		r.wornTo = r.frail or full and now and full > 0 and clamp((0.45 - now / full) / 0.3, 0, 1) or 0
	end
	r.worn = toward(r.worn, r.wornTo or 0, dt, 2)
	local worn = r.worn * live
	local function puff(x, z, count) if r.near then B.puff(base * Vector3.new(x, r.floor + 0.3, z), count) end end

	---- what it does. since: seconds from the blow
	local what = r.act and r.mob.Attacks[r.act] and r.act or nil
	local spec = what and r.mob.Attacks[what]
	local wind = spec and spec.Wind or 1
	local b = what and t - r.actAt or 99
	local busy, since = r.busy == what and what ~= nil, b - wind
	if what and not busy and since < -0.1 then r.stopped = r.actAt end -- broken off: no blow comes
	if r.stopped == r.actAt then since = 9 end

	-- the charge: two scrapes, back on its hind legs, and off
	local load, paw = 0, nil
	if what == "Charge" and busy and since < 0 then
		if r.pawFor ~= r.actAt then r.pawFor, r.paw = r.actAt, -r.paw end
		load = smooth((b - 0.25 * wind) / (0.5 * wind))
		local u = (b - 0.04) / (0.33 * wind)
		if u > 0 and u < 2 then
			paw = u % 1
			if paw > 0.42 and r.scraped ~= math.floor(u) then
				r.scraped = math.floor(u)
				puff(4 * r.paw, -4.6, 5)
				trunk.v.x -= 26
				neck.v.x -= 60
			end
		end
	else
		r.scraped = nil
	end
	r.load = toward(r.load or 0, load, dt, load > 0 and 22 or 40) * live
	load = r.load
	local going = what == "Charge" and busy and since >= 0
	if going and r.goAt ~= r.actAt then
		r.goAt = r.actAt
		trunk.v.back -= 20
		trunk.v.x += 90 -- the front comes up as the hind legs push
		rump.v.x += 200
		r.beat = 0
		for _, x in { -5, 5 } do puff(x, 5.4, 7) end
	end
	r.gallop = toward(r.gallop, smooth((fast - 17) / 14), dt, 16)
	if r.gallop < 0.002 then r.gallop = 0 end
	local g = r.gallop
	local was = r.beat
	r.beat = (r.beat + dt / BEAT) % 1
	if g > 0.5 then
		-- the front feet and the hind feet throw the dust
		for _, row in { 1, 3 } do
			local at = LAND[row]
			if (r.beat - at) % 1 < (was - at) % 1 then puff(row == 1 and 0 or 5.4 * (random() < 0.5 and -1 or 1), row == 1 and -5 or 5, 4) end
		end
	end
	local round = 2 * pi * r.beat
	-- 1 while it digs its feet in after a run
	local brake = clamp((jerk.Z - 8) / 16, 0, 1) * live * (1 - 0.6 * g)
	if brake > 0.5 and t - (r.skidAt or -9) > 0.09 then
		r.skidAt = t
		puff(4.6 * (random() < 0.5 and -1 or 1), -5.4, 4)
	end
	-- it ran into something
	if n > (r.wasStun or 0) + 0.01 and (g > 0.2 or t - (r.fastAt or -9) < 0.35) and t - (r.crashAt or -9) > 1.5 then
		r.crashAt = t
		trunk.v.back -= 30
		trunk.v.x -= 260
		trunk.v.up += 27
		neck.v.x += 480
		neck.v.z += 160 * r.paw
		rump.v.x -= 420
		jaws.at.open = 34
		for _, x in { -4, 0, 4 } do puff(x, -9, 7) end
	end
	if n < 0.45 and (r.wasStun or 0) >= 0.45 then r.moodWant, r.moodNext = "shake", t + 0.15 end
	r.wasStun = n
	if fast > 25 then r.fastAt = t end

	-- the toss
	local sink, scoop = 0, 0
	if what == "Toss" and since < 1.2 then
		sink = since < -0.11 and busy and smooth(b / (wind * 0.62)) or 0
		scoop = since >= -0.11 and since < 0.5 and 1 - smooth((since - 0.17) / 0.24) or 0
		if since >= -0.11 and r.toredAt ~= r.actAt then
			r.toredAt, r.hook = r.actAt, -(r.hook or 1)
			trunk.v.back -= 24
			trunk.v.x += 110
			neck.v.x += 380
			rump.v.x += 240
			puff(0, -8, 6)
		end
		if since >= 0.36 and r.fellAt ~= r.actAt then
			r.fellAt = r.actAt
			trunk.v.up -= 7
			trunk.v.x -= 40
			neck.v.x -= 90
			for _, x in { -4, 4 } do puff(x, -5, 5) end
		end
	end
	r.sink, r.scoop = toward(r.sink or 0, sink, dt, 24) * live, toward(r.scoop or 0, scoop, dt, scoop > 0.9 and 60 or 26) * live
	sink, scoop = r.sink, r.scoop
	local hook = r.hook or 1

	-- the stomp
	local lift, slam = 0, 0
	if what == "Stomp" and since < 1.2 then
		lift = since < -0.17 and busy and smooth((b - 0.05) / (wind * 0.62)) or 0
		slam = since >= -0.17 and since < 0.62 and 1 - smooth((since - 0.24) / 0.34) or 0
		if since >= -0.17 and r.slamAt ~= r.actAt then
			r.slamAt = r.actAt
			trunk.v.x -= 210
			trunk.v.up -= 16
			neck.v.x += 60
		end
		if since >= -0.01 and r.landAt ~= r.actAt then
			r.landAt = r.actAt
			trunk.v.up -= 9
			neck.v.x -= 170
			rump.v.x += 330
			jaws.at.open = 24
			for _, p in { { -4.6, -6 }, { 4.6, -6 }, { 0, -8.5 }, { -7, -1 }, { 7, -1 } } do puff(p[1], p[2], 8) end
		end
	end
	r.lift, r.slam = toward(r.lift or 0, lift, dt, lift > 0 and 20 or 30) * live, toward(r.slam or 0, slam, dt, slam > 0.9 and 30 or 14) * live
	lift, slam = r.lift, r.slam

	---- it finds you: horn up, a swing to each side, a stamp, horn down
	if r.track > 0.25 and (r.watched or 0) <= 0.25 and run < 0.5 and t - (r.rearAt or -9) > 7 then r.rearAt = t end
	r.watched = r.track
	local q = (t - (r.rearAt or -9)) / M.REAR
	local acts = math.max(load, sink, scoop, lift, slam, g)
	local free = live * (1 - run) * (1 - acts)
	-- an effort leaves it out of breath
	r.tire = clamp(r.tire + dt * (0.55 * g + 0.5 * math.max(scoop, lift, slam) + 0.4 * n - 0.11), 0.75 * worn, 1)
	local tire = r.tire
	local rear = q < 1 and smooth(q / 0.16) * (1 - smooth((q - 0.62) / 0.12)) * free or 0
	local level = q < 1 and smooth((q - 0.62) / 0.12) * (1 - smooth((q - 0.84) / 0.16)) * free or 0
	local stamp = q < 1 and smooth((q - 0.44) / 0.14) * (1 - smooth((q - 0.62) / 0.08)) * free or 0
	if q > 0.69 and q < 1 and free > 0.5 and r.stampAt ~= r.rearAt then
		r.stampAt = r.rearAt
		trunk.v.up -= 7
		trunk.v.z += 50 * r.paw
		rump.v.x += 130
		puff(4 * r.paw, -4.8, 7)
	end
	local bellow = rear * sin(t * 34)

	---- hits: they hardly move it, the shell takes them
	if r.hurt > r.struck + 0.3 and t - (r.struckAt or -9) > 0.12 then
		r.struckAt = t
		local s = random() < 0.5 and -1 or 1
		trunk.v.x += 34
		trunk.v.z += 50 * s
		trunk.v.up -= 3.5
		trunk.v.back += 3
		neck.v.x += 130
		neck.v.y -= 170 * s
		neck.v.z += 90 * s
		rump.v.y -= 110 * s
		rump.v.x += 60
		jaws.at.open = 22
		if random() < 0.35 and t > (r.angryAt or 0) then r.angryAt, r.moodNext, r.moodWant = t + 2.5, t + 0.35, random() < 0.6 and "flick" or "shake" end
	end
	r.struck = r.hurt

	---- standing about: it looks round, snorts at the ground, scrapes it, chews
	if t > r.peekAt then
		r.peekAt = t + (random() < 0.3 and 0.35 or 1.1 + 2.6 * random() ^ 2)
		r.peek = Vector3.new(-10 + 16 * random(), -27 + 54 * random(), -8 + 16 * random())
		if random() < 0.5 then r.chewAt = t end
	end
	local calm = live * (1 - run) * (1 - math.max(acts, rear, level))
	if t > r.snortAt then
		r.snortAt = t + 3 + 4 * random()
		if calm > 0.6 and not r.mood then
			neck.v.x += 150
			trunk.v.up += 2
			rump.v.x -= 40
			jaws.at.open = 14
			puff(0, -9, 3)
			if random() < 0.5 then r.pawAt, r.paw = t + 0.3, random() < 0.5 and -1 or 1 end
		end
	end
	-- one thing after another, never the same twice
	if calm < 0.25 then
		if r.mood then r.mood, r.moodNext = nil, t + 0.5 + random() end
	elseif not r.mood and t > r.moodNext and t > r.pawAt + 0.7 then
		local list = r.track > 0.3 and WATCH or CALM
		local name = r.moodWant or list[random(#list)]
		if name == r.moodWas and not r.moodWant then name = list[random(#list)] end
		r.moodWant, r.moodWas = nil, name
		mood(r, name)
	end
	-- what that adds. h: head, b: body, a: tail end
	local hx, hy, hz, bx, by, bz, up_, back_, side_, ax, gape, still, wag = 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
	local k_, wipe, shift, bow = r.moodSide, 0, 0, 0
	if r.mood then
		local long = MOODS[r.mood][1]
		local u = (t - r.moodAt) / long
		local on = smooth(u / 0.16) * (1 - smooth((u - 0.82) / 0.18)) * calm
		if r.mood == "sniff" then
			-- nose to the ground, along it, in short breaths
			hx, hy, hz = -15 * on + 2.6 * on * sin(t * 27) * clamp(3 * sin(t * 4.2), 0, 1), k_ * on * 17 * cos(u * 6.5), 5 * k_ * on
			bx, up_, back_, gape = -3.5 * on, -0.12 * on, -0.5 * on, 5 * on * math.abs(sin(t * 13))
			if u > 0.35 * (r.moodDone + 1) and r.moodDone < 2 then r.moodDone += 1 puff(-3 * k_ * cos(u * 6.5), -10, 2) end
		elseif r.mood == "shake" then
			-- all of it, from the head to the tail
			wag, gape, hx = smooth(u / 0.2) * (1 - smooth((u - 0.45) / 0.5)) * calm, 9 * on, -5 * on
			if u > 0.3 and r.moodDone == 0 then r.moodDone = 1 puff(4, 0, 4) puff(-4, 1, 4) end
		elseif r.mood == "wipe" then
			-- a front foot up to its mouth, down along the jaw, three times
			wipe = smooth(u / 0.2) * (1 - smooth((u - 0.78) / 0.2)) * calm
			hx, hy, hz, gape = (-10 + 4 * sin(u * 26)) * wipe, 15 * -k_ * wipe, -11 * k_ * wipe, (8 + 7 * sin(u * 26)) * wipe
			bz, side_ = 2.5 * k_ * wipe, -0.55 * k_ * wipe
		elseif r.mood == "stretch" then
			-- front down, tail end up, a yawn, and the head comes up last
			bow = smooth(u / 0.3) * (1 - smooth((u - 0.6) / 0.22)) * calm
			local late = smooth((u - 0.6) / 0.2) * (1 - smooth((u - 0.84) / 0.16)) * calm
			bx, back_, up_, ax = -8 * bow + 5 * late, 1.5 * bow - 0.5 * late, 0.05 * bow + 0.3 * late, -11 * bow
			hx, gape = 13 * bow + 9 * late, 32 * bow * smooth((u - 0.2) / 0.2)
			hy = 2.5 * bow * sin(t * 25)
		elseif r.mood == "shift" then
			-- a foot up, and down a little further on, with its weight after it
			shift = math.max(0, sin(pi * clamp((u - 0.15) / 0.5, 0, 1))) * calm
			side_, bz = -0.6 * k_ * on, 2.2 * k_ * on
			if u > 0.65 and r.moodDone == 0 then
				r.moodDone = 1
				trunk.v.up -= 3
				trunk.v.z -= 22 * k_
				rump.v.x += 45
				puff(5.6 * k_, 1, 2)
			end
		elseif r.mood == "flick" then
			-- the horn, up and to one side, twice
			if u > 0.12 + 0.3 * r.moodDone and r.moodDone < 2 then
				r.moodDone += 1
				neck.v.x += 260
				neck.v.y += 150 * k_ * (r.moodDone == 1 and 1 or -1)
				neck.v.z -= 130 * k_ * (r.moodDone == 1 and 1 or -1)
				trunk.v.x += 30
				jaws.at.open = 18
				puff(0, -9.5, 2)
			end
			hx = -7 * on
		elseif r.mood == "listen" then
			-- it holds its breath
			still = on
			hx, hy, hz = 7 * on, 24 * k_ * on, 11 * k_ * on
		end
		if u >= 1 then r.mood, r.moodNext = nil, t + 0.4 + 1.9 * random() end
	end
	local p = (t - r.pawAt) / 0.62
	if not paw and p > 0 and p < 1 and calm > 0.4 then
		if p > 0.42 and r.dustAt ~= r.pawAt then
			r.dustAt = r.pawAt
			puff(4 * r.paw, -4.6, 3)
		end
		paw = p
	end
	local left, high = 0, 0
	if r.goal and r.track > 0.02 then
		local d = base:PointToObjectSpace(r.goal) - Vector3.new(0, 0, -5)
		left, high = clamp(math.deg(math.atan2(-d.X, -d.Z)), -38, 38), clamp(math.deg(math.atan2(d.Y, (d * LEVEL).Magnitude)), -16, 22)
	end

	---- the body
	local hill, side, rise, three = B.scurry(r, dt, g > 0.3 and RUSH or WALK, v)
	r.hill, r.side, r.rise = toward(r.hill, hill, dt, 8), toward(r.side, side, dt, 8), toward(r.rise, rise, dt, 9)
	r.swing = toward(r.swing, three * (1 - g), dt, 18) -- towards the three feet that stand
	r.lungs += dt * (1.6 + 5.4 * tire) * (1 - 0.9 * still)
	local breath = sin(r.lungs + 0.55 * sin(r.lungs)) * (1 + 0.9 * tire) * (1 - 0.7 * still)
	local lean = (0.6 * sin(t * 0.53 + r.seed) + 0.4 * sin(t * 1.17 + 2.3 * r.seed)) * calm * (1 - still)
	local lame = worn * run * math.max(0, r.swing) -- it hurts to stand on those three
	T.spring(trunk, {
		x = clamp(-0.9 * jerk.Z, -8, 6) * (1 - 0.7 * g) - 1.5 * run + 0.9 * breath * calm + bx - 2.5 * worn - 2.5 * lame + 9 * rear - 6 * level + 3 * stamp - 5 * load - 7 * sink + 12 * scoop + 30 * lift - 7 * slam - 3 * g - 5 * n,
		y = 0.17 * r.peek.Y * calm * (1 - r.track) + 0.24 * left * r.track * calm + by + 1.2 * lean + 4.5 * r.swing * run + 6 * hook * (sink - scoop),
		z = clamp(1.1 * jerk.X - 1.6 * r.turn * math.max(run, g), -8, 8) - 3.4 * r.swing + 1.5 * lean + bz + 3 * lame + 3 * stamp * r.paw + 4 * hook * scoop + 3.5 * n * sin(t * 3.1),
		up = -0.45 + 0.17 * breath * live + up_ - 0.3 * worn - 0.35 * lame - 0.1 * run + 0.22 * math.abs(r.swing) + 0.35 * rear - 0.3 * level - 0.6 * load - 0.3 * sink + 1 * scoop + 2.2 * lift - 0.6 * slam - 0.35 * g - 0.5 * brake - 1.3 * n,
		back = back_ + 0.3 * rear - 0.5 * level + 1.7 * load + 1.3 * sink - 2.4 * scoop + 1.3 * lift - 1.1 * slam - 0.6 * g + 0.5 * brake,
		side = 0.24 * r.swing + 0.32 * lean + side_ + 0.02 * left * r.track * calm,
	}, dt, 11 + 17 * math.max(slam, scoop) + 6 * math.max(g, load), 1.1)
	local s = trunk.at
	-- the gallop rocks it: front up while the hind legs push, down on its front feet, and off the ground in between
	local rock, hop = 4.5 * g * cos(round - 2 * pi * 0.2), -0.32 * g * cos(round - 2 * pi * 0.45)
	local shiver = math.max(load * smooth((b - 0.7 * wind) / (0.2 * wind)), 0.7 * lift) * sin(t * 47)
	local tilt = CFrame.new(s.side + 0.05 * shiver, s.up + r.rise + hop, s.back) * B.turn(s.x + r.hill + rock + 0.4 * bellow, s.y + 1.6 * wag * sin(t * 33 - 0.9), s.z + r.side + 0.6 * shiver + 5 * wag * sin(t * 33 - 0.9))
	j.Body.Transform = tilt
	local c0 = j.Body.C0
	local pose = c0 * tilt * c0:Inverse()

	---- the head: a third of all its weight. In the charge the horn stays level whatever the body does
	local aim = r.track * live
	T.spring(neck, {
		x = r.peek.X * calm * (1 - r.track) + high * aim * (1 - math.max(sink, scoop, lift, slam)) - 0.55 * s.x * (1 - 0.8 * math.max(scoop, sink, lift)) + 25 * rear - 9 * level
			- 9 * load - 9 * sink + 27 * scoop + 7 * lift - 1 * slam - 11 * g - 3 * n + 2.2 * breath * (calm + 0.5 * run) - 2 * run * (1 - g) + hx - 1.5 * worn - 4 * r.track * calm - 3.2 * math.abs(r.swing) * run,
		y = r.peek.Y * calm * (1 - r.track) * (1 - 0.8 * still) + hy + 4.5 * sin(t * 0.9 + r.seed) * r.track * calm - 4 * r.swing * run + (left - s.y) * aim * (1 - 0.6 * math.max(rear, sink, lift)) + 21 * sin((q - 0.1) * 11.5) * rear + 7 * hook * (scoop - sink) + 6 * n * sin(t * 2.6) - 0.5 * s.y,
		z = r.peek.Z * calm + hz + 3 * lean + 0.16 * left * r.track * calm + 3 * r.swing * run - 0.6 * s.z - 9 * sin((q - 0.1) * 11.5) * rear + 13 * hook * (sink - scoop) + 7 * n * sin(t * 2.6 + 0.8),
	}, dt, 15 + 14 * math.max(scoop, slam) + 7 * g, 1.05)
	j.Head.Transform = B.turn(clamp(neck.at.x - 0.75 * rock, -28, 34) + bellow, clamp(neck.at.y, -40, 40) + 3 * wag * sin(t * 33), clamp(neck.at.z, -20, 20) + 13 * wag * sin(t * 33))

	---- the tail end (-x lifts it). Dazed, it stands up in the air with the core in it
	T.spring(rump, {
		x = -0.5 * s.x + clamp(0.9 * jerk.Z, -10, 10) * (1 - 0.6 * g) + 2.8 * breath * live + ax + 4 * worn - 0.08 * trunk.v.x + 4 * rear - 9 * load - 7 * sink + 9 * scoop + 6 * lift - 5 * slam - 9 * n + 1.5 * n * sin(t * 6),
		y = -clamp(7 * r.turn, -16, 16) - 0.8 * s.y - 7 * r.swing * run - 0.25 * neck.at.y * calm - 2.5 * lean + 5 * n * sin(t * 2.6 - 1),
		z = -0.8 * s.z + clamp(1.2 * jerk.X, -7, 7),
	}, dt, 10, 0.55)
	j.Abdomen.Transform = B.turn(clamp(rump.at.x + 5 * g * sin(round - 0.6), -22, 14), clamp(rump.at.y, -20, 20) + 8 * wag * sin(t * 33 - 1.9), clamp(rump.at.z, -14, 14) + 4 * wag * sin(t * 33 - 1.9))
	if j.Core then j.Core.Transform = CFrame.new(clamp(-0.004 * rump.v.y, -0.18, 0.18), clamp(0.003 * rump.v.x + 0.05 * breath, -0.18, 0.18), 0) end

	---- the jaws
	local c = t - r.chewAt
	local chew = c < 0.7 and math.abs(sin(c / 0.7 * 2 * pi)) or 0
	T.spring(jaws, { open = 2 + 13 * chew * calm + gape + 9 * tire * live * (0.6 - 0.4 * breath / (1 + 0.9 * tire)) + 5 * g * cos(round) + 28 * rear + 4 * bellow + 10 * load + 16 * g + 20 * sink - 6 * scoop + 24 * lift - 4 * slam + 14 * n }, dt, 24, 1)
	local open = clamp(jaws.at.open, -8, 40)
	if j.JawR then j.JawR.Transform = B.turn(0, -open, 0) end
	if j.JawL then j.JawL.Transform = B.turn(0, open, 0) end

	---- the legs
	local way = fast > 1 and v.Unit or -Vector3.zAxis
	r.knees = toward(r.knees or 0, lift > 0.05 and 1 or 0, dt, 8)
	for _, leg in r.legs do
		local home, k = leg.tip, leg.side
		local spot = B.spot(r, leg, dt, ({ 1.3, 2.3, 2.8 })[leg.row], 45) -- its front legs are short
		if g > 0 then
			-- a foot that is down goes back exactly as fast as the ground does
			local u = (r.beat - LAND[leg.row] + 0.05 * k * r.paw) % 1
			local far = STRIDE[leg.row]
			local down = clamp(2 * far / (math.max(fast, 17) * BEAT), 0.2, 0.7)
			local ahead, up = 0, 0
			if u < down then
				ahead = far * (1 - 2 * u / down)
			else
				local s2 = (u - down) / (1 - down)
				ahead, up = far * (2 * smooth(s2) - 1), 1.7 * sin(pi * s2)
			end
			local to = home + Vector3.new(0, 0, MIDDLE[leg.row]) + way * ahead
			local floor = r.near and B.ground(base * Vector3.new(to.X, r.floor, to.Z), 4, 4)
			spot = spot:Lerp(Vector3.new(to.X, (floor and base:PointToObjectSpace(floor).Y or r.floor) + up, to.Z), g)
		end
		if leg.row == 1 then
			if paw and k == r.paw then
				local z, y = scrape(paw)
				spot = spot:Lerp(Vector3.new(home.X, spot.Y + y, home.Z - z), live * (1 - run))
			end
			if wipe > 0.001 and k == k_ then
				local stroke = sin((t - r.moodAt) / 2.3 * 26)
				spot = spot:Lerp(pose * Vector3.new((1.9 + 0.3 * stroke) * k, -2.5 + 0.7 * stroke, -6.9 - 0.7 * stroke), wipe)
			end
			if bow > 0.001 then spot = spot:Lerp(Vector3.new(home.X + 0.3 * k, spot.Y, home.Z - 1.2), bow) end
			if stamp > 0.001 and k == r.paw then spot = spot:Lerp(pose * (home + Vector3.new(0.3 * k, 2.4, -1)), stamp) end
			if scoop > 0.001 then spot = spot:Lerp(pose * (home + Vector3.new(0.4 * k, 0.9, 0.3)), math.min(1, scoop * 1.1)) end
			if lift > 0.001 then spot = spot:Lerp(pose * (home + Vector3.new(0.9 * k, 3.7 + 0.35 * sin(t * 13 + 1.5 * k), -1.9)), lift) end
			if slam > 0.001 then spot = spot:Lerp(Vector3.new(home.X + 0.3 * k, r.floor, home.Z - 1.1), slam) end
			if brake > 0.001 then spot = spot:Lerp(Vector3.new(home.X + 0.4 * k, spot.Y, home.Z - 1), 0.7 * brake) end
		end
		if shift > 0.001 and leg.row == 2 and k == k_ then spot += Vector3.new(0.3 * k * shift, 1.25 * shift, 0) end
		if worn > 0.01 and leg.row == 3 and k == 1 and g < 0.05 then spot += Vector3.new(-0.5 * worn, 0.35 * worn * (1 - run) * (0.6 + 0.4 * sin(t * 2.1)), 0) end
		if n > 0.01 then spot = spot:Lerp(Vector3.new(home.X * 1.12, r.floor + 0.25 * math.max(0, sin(t * 6 + leg.row * 2 + k)), home.Z + (leg.row == 1 and -0.5 or 0.2)), n * 0.8) end
		-- with its front feet up, the knees point out and up
		local knee = nil
		if leg.row == 1 then
			if r.knees > 0.01 then knee = leg.pole:Lerp(Vector3.new(0.75 * k, 0.65, -0.1), r.knees) end
			-- quick, but never there at once
			local go = leg.was and spot - leg.was or Vector3.zero
			if g < 0.05 and go.Magnitude > 68 * dt then spot = leg.was + go.Unit * 68 * dt end
		end
		leg.was = spot
		B.place(leg, pose, spot, knee)
		leg.spot = spot
	end
end
return M
