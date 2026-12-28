-- SALTLINE PufferMoves: how the Puffer moves on your screen.
-- step(r, dt): r is what SaltlineMobs keeps of each mob. Only for the eyes: where it flies and what it hits is the server's. Dead it swells, bursts and
-- goes limp (Ragdolls).
-- A fat balloon full of gas with wings too small for it. Every few beats it sinks and has to heave itself up again, its tail swings below it like a
-- pendulum, and its belly is never still: it breathes, wobbles when something touches it, and really gets bigger and smaller (size below).
-- It finds you: two pumps and it is a ball, legs stiff, shivering. Vent: it breathes in until it trembles, then squeezes: the gas shoots out of its
-- top, it drops, and for a while it is empty and has to flap for its life. Bump: it backs off, swells and comes belly first; it squashes flat
-- on what it hits and is thrown back, dizzy. Badly hurt it leaks.
-- Chase and Boom: hurt enough it may go mad. It comes after you, low and fast, stops next to you, swells and flashes ever quicker, holds still for a
-- moment, and blows itself up. r.flash is the light over it: whoever makes its body has to take that away (M.calm)
local T = require(script.Parent:WaitForChild("MobTools"))
local M = {}
local bend, toward, smooth, spring = T.bend, T.toward, T.smooth, T.spring
local rad, sin, cos, clamp, random, abs, max = math.rad, math.sin, math.cos, math.clamp, math.random, math.abs, math.max
local LEVEL = Vector3.new(1, 0, 1)
local footing, puff, gas = nil, function(_, _) end, function(_, _, _) end
M.REAR = 1.6 -- seconds it threatens you
-- gas(where, much, way): a breath of gas. much: 0.1 a little leak, 1 all it has
function M.setup(lent) footing, puff, gas = lent.footing or lent.ground, lent.puff or puff, lent.gas or gas end
M.MORE = { Chase = { Wind = 0 }, Boom = { Wind = 1.5 } } -- where Config has none of its own
function M.calm(r) if r.flash then r.flash:Destroy() r.flash = nil end end
local MOODS = { burp = 1.7, doze = 3.4, scratch = 2.2, shake = 0.9, roll = 2.3, sniff = 1.9, stretch = 2.2, sigh = 1.9 }
local CALM, WATCH = { "burp", "burp", "doze", "scratch", "scratch", "shake", "roll", "sniff", "stretch", "sigh" }, { "burp", "shake", "sniff", "burp" }
local function hill(u, a, b, c, d) return smooth((u - a) / (b - a)) * (1 - smooth((u - c) / (d - c))) end
-- how big its parts were made. A mob keeps its size when it dies, so this has to be the one it came with
local FULL = setmetatable({}, { __mode = "k" })
local function full(p) FULL[p] = FULL[p] or p.Size return FULL[p] end
M.full = full

function M.step(r, dt)
	local j, n, t = r.joints, r.stun, r.t
	if r.down then M.calm(r) end
	if not j.Body or not j.Tail or not j.Head or r.down then return end
	local base, live = r.base.CFrame, 1 - n
	if not r.hull then
		r.hull, r.neck, r.jaws = T.zero("x", "y", "z", "side", "up", "back"), T.zero("x", "y", "z"), T.zero("open")
		r.tail, r.gut = T.zero("x", "z"), T.zero("swell", "squash", "lean")
		r.limbs, r.blades = {}, {}
		for _, side in { 1, -1 } do
			local s = side == 1 and "R" or "L"
			for row = 1, 3 do
				local thigh = j[`Thigh{s}_{row}`]
				table.insert(r.limbs, { side = side, row = row, thigh = thigh, shin = j[`Shin{s}_{row}`], turn = thigh and thigh.C0.Rotation:Inverse(), s = T.zero("x", "y", "s", "f"), at = row * 1.9 + side })
			end
			for k = 1, 2 do
				local w = j[`Wing{s}_{k}`]
				table.insert(r.blades, { side = side, k = k, joint = w, part = w and w.Part1, turn = w and w.C0.Rotation:Inverse() })
			end
		end
		r.skin = { j.Body.Part1, j.Core and j.Core.Part1, j.Body.Part1.Parent:FindFirstChild("BodyGlow") }
		for _, p in r.skin do full(p) end
		r.vent = j.Body.Part1:FindFirstChild("Muzzle")
		r.swift, r.beat, r.bob, r.power, r.struck = Vector3.zero, r.seed, r.seed * 2, 1, 0
		r.peekAt, r.peek, r.big, r.flat = 0, Vector3.zero, 0, 0
		r.moodNext, r.moodAt, r.moodSide, r.moodDone, r.worn, r.wornAt, r.leakAt = t + 0.8 + 2 * random(), -9, 1, 0, r.worn or 0, 0, t + 1
	end
	local hull, neck, tail, jaws, gut = r.hull, r.neck, r.tail, r.jaws, r.gut
	local step = r.mark and base.Position - r.mark or Vector3.zero
	r.mark = base.Position
	if step.Magnitude < 12 then r.swift = r.swift:Lerp(base:VectorToObjectSpace(step / max(dt, 1 / 240)), 1 - math.exp(-14 * dt)) end
	local v, jerk = r.swift, r.swift - r.flow
	local fast = (v * LEVEL).Magnitude
	if t > r.wornAt then
		r.wornAt = t + 0.3
		local model = r.base.Parent
		local most, now = model and model:GetAttribute("MaxHealth"), model and model:GetAttribute("Health")
		r.wornTo = r.frail or most and now and most > 0 and clamp((0.55 - now / most) / 0.3, 0, 1) or 0
	end
	r.worn = toward(r.worn, r.wornTo or 0, dt, 2)
	local worn = r.worn * live
	local function breath(much, yellow) -- out of the hole in its back
		if r.near and r.vent then gas(r.vent.WorldPosition, much, r.vent.Parent.CFrame.UpVector, yellow) end
	end

	---- what it does. since: seconds from the blow
	local spec = r.mob and r.act and (r.mob.Attacks[r.act] or M.MORE[r.act])
	local what = spec and r.act or nil
	local wind = spec and spec.Wind or 1
	local b = what and t - r.actAt or 99
	local busy, since = what ~= nil and r.busy == what, b - wind
	if what and not busy and since < -0.1 then r.stopped = r.actAt end -- broken off: no blow comes
	if r.stopped == r.actAt then since = 9 end
	if what and r.wasBusy and not busy then r.leftAt = t end
	r.wasBusy = busy
	local left = t - (r.leftAt or -9)

	-- the gas. full_: it breathes in. squeeze: out with it
	local full_, squeeze = 0, 0
	if what == "Vent" and busy then
		if since < 0 then
			-- three gulps, each bigger
			local u = b / wind
			full_ = 0.36 * smooth(u / 0.22) + 0.34 * smooth((u - 0.27) / 0.2) + 0.3 * smooth((u - 0.52) / 0.2)
		else
			squeeze = hill(since, -0.01, 0.06, 0.34, 0.62)
			if r.ventedAt ~= r.actAt then
				r.ventedAt, r.emptyAt = r.actAt, t
				hull.v.up -= 17
				hull.v.x -= 60
				gut.v.swell -= 5
				gut.v.squash -= 2.2 -- long and thin for a moment
				tail.v.x += 420
				for _, l in r.limbs do l.s.v.x -= 420 l.s.v.s -= 520 end
				breath(1)
			end
		end
	end
	r.fill = toward(r.fill or 0, full_, dt, full_ > 0 and 22 or 30) * live
	full_ = r.fill
	local empty = clamp(1 - (t - (r.emptyAt or -9)) / 2.4, 0, 1) * live
	-- on it goes, in bursts, until it has nothing left
	if empty > 0.62 and t > (r.spurtAt or 0) then
		r.spurtAt = t + 0.13
		breath(0.55 * empty)
		hull.v.up -= 2.4 * empty
		gut.v.squash += 1.1 * (random() - 0.5)
	end

	-- the ram. coil: back and up. ram: belly first. flat: it hit
	local coil, ram = 0, 0
	if what == "Bump" and busy then
		if since < 0 then
			coil = smooth(b / (0.62 * wind))
			r.diveFor = nil
		else
			if not r.diveFor then
				r.diveFor = r.spot and clamp((base.Position - r.spot).Magnitude / spec.Speed, 0.25, 1) or 0.4
				hull.v.back -= 30
				hull.v.x += 260
				gut.v.squash -= 2.6
				breath(0.5) -- that is what pushes it
			end
			local k = since - r.diveFor
			ram = k < 0.02 and 1 or 0
			if k > -0.02 and r.bumpedAt ~= r.actAt then
				r.bumpedAt, r.dizzyAt = r.actAt, t
				gut.v.squash += 7.5
				hull.v.back += 34
				hull.v.up += 15
				hull.v.x -= 420
				hull.v.z += 130 * (random() < 0.5 and -1 or 1)
				neck.v.x -= 420
				tail.v.x += 700
				jaws.v.open += 760
				for _, l in r.limbs do l.s.v.x += 420 l.s.v.y += 300 * (random() - 0.5) l.s.v.s += 340 end
				breath(0.35)
				if r.near and footing then
					local hit = workspace:Raycast(base.Position, Vector3.new(0, -9, 0), footing)
					if hit then puff(hit.Position + Vector3.new(0, 0.3, 0), 9) end
				end
			end
		end
	end
	r.coil, r.ram = toward(r.coil or 0, coil, dt, coil > 0 and 13 or 30) * live, toward(r.ram or 0, ram, dt, ram > 0 and 26 or 14) * live
	coil, ram = r.coil, r.ram
	local dizzy = clamp(1 - (t - (r.dizzyAt or -9)) / 1.9, 0, 1) * live

	-- mad. chase: after you. boom: it swells until it can't. still: the last moment, when nothing on it moves
	local chase, charge, still, lit = 0, 0, 0, 0
	if what == "Chase" and busy then
		chase = 1
		if t > (r.spurtAt or 0) then -- it lets go a little with every hop
			r.spurtAt = t + 0.3
			breath(0.3, true)
			gut.v.squash -= 1.5
			hull.v.up += 5
			hull.v.x -= 60
		end
	elseif what == "Boom" and busy then
		charge = clamp(b / wind, 0, 1)
		if r.stoodAt ~= r.actAt then -- it stops dead, and everything on it swings on
			r.stoodAt, r.beats = r.actAt, 0
			hull.v.x += 210
			hull.v.back -= 12
			gut.v.squash += 3
			tail.v.x += 380
			neck.v.x -= 200
			for _, l in r.limbs do l.s.v.y += 320 l.s.v.f += 260 end
		end
		still = smooth((charge - 0.86) / 0.05)
		-- slow at first, then ever quicker
		local round_ = 2.6 * charge + 7.4 * charge ^ 3
		lit = still > 0.5 and 1 or round_ % 1 > 0.5 and 1 or 0
		if math.floor(round_ + 0.5) > r.beats and still < 0.5 then
			r.beats += 1
			gut.v.swell += 1.5
			gut.v.squash += 1.3 * (1 - 0.7 * charge) * (r.beats % 2 == 0 and 1 or -1)
			hull.v.up += 4
			hull.v.z += 70 * (r.beats % 2 == 0 and 1 or -1)
			for _, l in r.limbs do l.s.v.x += 170 end
			breath(0.25 + 0.3 * charge, true)
		end
	end
	r.chase, r.charge = toward(r.chase or 0, chase, dt, 7) * live, charge > 0 and charge * live or toward(r.charge or 0, 0, dt, 9)
	chase, charge = r.chase, r.charge
	local boom = smooth(charge / 0.25)
	if r.near and what == "Boom" and busy then
		if not r.flash and r.base.Parent then
			r.flash = Instance.new("Highlight")
			r.flash.FillColor, r.flash.OutlineTransparency, r.flash.FillTransparency, r.flash.DepthMode = Color3.fromRGB(255, 206, 92), 1, 1, Enum.HighlightDepthMode.Occluded
			r.flash.Parent = r.base.Parent
		end
		if r.flash then r.flash.FillTransparency = toward(r.flash.FillTransparency, 1 - lit * (0.42 + 0.3 * charge), dt, 34) end
	elseif r.flash then
		M.calm(r)
	end

	---- it finds you: uff, uff, and it is a ball
	if r.track > 0.25 and (r.watched or 0) <= 0.25 and t - (r.rearAt or -9) > 7 then r.rearAt, r.pumps = t, 0 end
	r.watched = r.track
	local acts = max(full_, squeeze, coil, ram, chase, boom)
	local free = live * (1 - acts)
	local q = (t - (r.rearAt or -9)) / M.REAR
	local rear = q < 1 and (0.5 * smooth(q / 0.13) + 0.5 * smooth((q - 0.24) / 0.12)) * (1 - smooth((q - 0.76) / 0.12)) * free or 0
	if q < 0.7 and free > 0.5 and (r.pumps or 9) < 2 and q > 0.02 + 0.22 * r.pumps then
		r.pumps += 1
		gut.v.swell += 2
		hull.v.up += 6
		neck.v.x += 240
		jaws.v.open += 720
		for _, l in r.limbs do l.s.v.x += 260 end
	end
	if q > 0.78 and q < 1 and free > 0.5 and r.snapAt ~= r.rearAt then -- and at you, with a hiss
		r.snapAt = r.rearAt
		hull.v.back -= 16
		hull.v.x -= 190
		gut.v.squash -= 1.8
		neck.v.x -= 160
		breath(0.3)
	end

	---- a hit goes all the way through it, like through a bag of water
	if r.hurt > r.struck + 0.3 and t - (r.struckAt or -9) > 0.1 then
		r.struckAt = t
		local s = random() < 0.5 and -1 or 1
		gut.v.squash += 3.4 * (random() < 0.5 and -1 or 1)
		gut.v.lean += 3.2 * s
		gut.v.swell -= 1
		hull.v.z += 150 * s
		hull.v.y += 90 * s
		hull.v.side -= 6 * s
		hull.v.back += 6
		hull.v.up -= 4
		neck.v.y -= 260 * s
		neck.v.x += 180
		tail.v.z -= 330 * s
		tail.v.x += 190
		jaws.v.open += 560
		for _, l in r.limbs do l.s.v.x += 200 + 140 * random() l.s.v.y += 260 * (random() - 0.5) end
		breath(0.22)
		if random() < 0.4 and t > (r.angryAt or 0) then r.angryAt, r.moodNext, r.moodWant = t + 1.8, t + 0.3, random() < 0.6 and "burp" or "shake" end
	end
	r.struck = r.hurt
	-- badly hurt it leaks, and each leak pushes it
	if worn > 0.25 and t > r.leakAt then
		r.leakAt = t + 0.35 + 0.9 * random()
		breath(0.16 + 0.14 * random())
		hull.v.z += 50 * (random() - 0.5)
		hull.v.side += 2.6 * (random() - 0.5)
		hull.v.up -= 2.2
		gut.v.squash += 0.8
	end

	---- left alone
	local calm = free * (1 - rear) * (1 - dizzy) * (1 - empty) * clamp(1.5 - fast / 7, 0, 1)
	if calm < 0.25 then
		if r.mood then r.mood, r.moodNext = nil, t + 0.5 + random() end
	elseif not r.mood and t > r.moodNext and q > 1 then
		local list = r.track > 0.3 and WATCH or CALM
		local name = r.moodWant or list[random(#list)]
		if name == r.moodWas and not r.moodWant then name = list[random(#list)] end
		r.moodWant, r.moodWas = nil, name
		r.mood, r.moodAt, r.moodSide, r.moodDone = name, t, random() < 0.5 and -1 or 1, 0
	end
	local hx, hy, hz, bx, bz, up_, tx, gape, swell, wag, scratch, limp, reach_, lazy = 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
	local side = r.moodSide
	if r.mood then
		local u = (t - r.moodAt) / MOODS[r.mood]
		local on = hill(u, 0, 0.16, 0.82, 1) * calm
		if r.mood == "burp" then
			-- something comes up: it holds still, swells, and out it goes. It looks surprised
			swell = 0.1 * hill(u, 0, 0.34, 0.4, 0.46) * calm
			hx, gape = (-12 * hill(u, 0, 0.3, 0.38, 0.44) + 20 * hill(u, 0.42, 0.48, 0.7, 0.95)) * calm, 30 * hill(u, 0.4, 0.46, 0.62, 0.8) * calm
			if r.moodDone == 0 and u > 0.42 then
				r.moodDone = 1
				gut.v.squash -= 2.4
				hull.v.up -= 6
				tail.v.x += 260
				neck.v.x += 160
				breath(0.4)
			end
		elseif r.mood == "doze" then
			-- it nods off, sinks, and wakes with a start
			local down = smooth(u / 0.62) * (1 - smooth((u - 0.66) / 0.05)) * calm
			lazy, up_, hx, hz, limp, bx = 0.55 * down, -1.5 * down, -30 * down, 12 * side * down, down, -9 * down
			if r.moodDone == 0 and u > 0.66 then
				r.moodDone = 1
				hull.v.up += 15
				neck.v.x += 420
				neck.v.y += 260 * side
				gut.v.squash -= 1.8
				for _, l in r.limbs do l.s.v.x += 420 end
			end
		elseif r.mood == "scratch" then
			scratch = on
			bz, hy, hx = 11 * side * on, -20 * side * on, -10 * on
			if t > (r.itchAt or 0) then r.itchAt = t + 0.16 gut.v.squash += 0.5 * on gut.v.lean += 0.5 * side * on end
		elseif r.mood == "shake" then
			wag = hill(u, 0, 0.2, 0.45, 0.95) * calm
			gape = 12 * wag
		elseif r.mood == "roll" then
			-- a gust takes it: over to one side, and it rights itself, too far
			bz = (34 * hill(u, 0, 0.26, 0.36, 0.58) - 15 * hill(u, 0.5, 0.68, 0.72, 1)) * side * calm
			hz, hy = -0.7 * bz, -12 * side * on
		elseif r.mood == "sniff" then
			hx, hy, gape, bx = (-16 + 5 * sin(t * 21)) * on, 26 * sin(u * 8.5) * side * on, (6 + 6 * sin(t * 21)) * on, -8 * on
		elseif r.mood == "stretch" then
			reach_ = hill(u, 0, 0.3, 0.62, 0.86) * calm
			swell, bx, hx, gape, tx = 0.09 * reach_, 9 * reach_, 16 * reach_, 32 * reach_, -26 * reach_
		elseif r.mood == "sigh" then
			swell = (0.09 * hill(u, 0, 0.3, 0.38, 0.6) - 0.06 * hill(u, 0.42, 0.62, 0.7, 1)) * calm
			up_, hx = (0.7 * hill(u, 0, 0.3, 0.38, 0.6) - 0.8 * hill(u, 0.42, 0.62, 0.7, 1)) * calm, -14 * hill(u, 0.42, 0.62, 0.8, 1) * calm
			if r.moodDone == 0 and u > 0.42 then r.moodDone = 1 breath(0.2) end
		end
		if u >= 1 then r.mood, r.moodNext = nil, t + 0.4 + (r.track > 0.3 and 1.4 or 1.8) * random() end
	end
	if t > r.peekAt then
		r.peekAt = t + 0.7 + 1.9 * random() ^ 2
		r.peek = Vector3.new(-14 + 22 * random(), -36 + 72 * random(), -10 + 20 * random())
	end

	---- the wings. It sinks, then it heaves: the harder they beat the more it comes up, a moment later
	local work = 1 + 0.5 * empty + 0.35 * coil + 0.35 * chase + 0.3 * boom - 0.95 * still + 0.04 * clamp(v.Y, -4, 12)
	r.bob += dt * (6.3 + 2.6 * empty + 1.2 * clamp(fast / 10, 0, 1) + 5 * chase) * (1 - 0.45 * n)
	local heave = sin(r.bob)
	local cough = n > 0.15 and (sin(t * 19) + sin(t * 7.3) > 0.3 and 0.2 or 1) or 1
	r.power = toward(r.power, clamp((work + 0.3 * cos(r.bob) - lazy + 0.3 * rear - 0.5 * ram) * (1 - 0.4 * n) * cough, 0.15, 1.6), dt, 20)
	r.beat += dt * (1 - 0.9 * still) * (84 + 22 * empty + 14 * max(chase, boom) + 10 * coil - 26 * n - 34 * lazy)
	local tall = 0.6 + 0.38 * boom -- blown up all the way it is a round ball
	local size, thick = 1 + r.big + 0.5 * r.flat, tall * r.big - r.flat -- as it was a moment ago
	for _, w in r.blades do
		if not w.joint then continue end
		local tired = w.side == 1 and 1 - 0.45 * worn or 1
		local a = r.beat - (w.k == 2 and 0.9 or 0)
		local wide = (w.k == 1 and 38 or 31) * r.power * tired
		w.joint.Transform = CFrame.new(w.turn * Vector3.new((size - 1) * 3.2 * w.side, thick * 1.2, 0))
			* CFrame.fromEulerAnglesYXZ(rad(6 + 13 * rear + 15 * coil - 16 * n + wide * sin(a) - 9 * (1 - tired)), rad((-22 * ram + 10 * r.power * cos(a)) * w.side), rad(-15 * r.power * cos(a) * w.side))
		if w.part then w.part.LocalTransparencyModifier = r.near and 0.3 * clamp(r.power, 0, 1) or 0 end
	end

	---- the belly: how big, how flat
	local shiver = max(full_ ^ 3, rear * 0.7, 2.6 * charge * charge * (1 - still)) * sin(t * 57)
	spring(gut, {
		swell = 0.032 * sin(t * (1.7 + 1.4 * worn + 2 * empty) + r.seed) + 0.15 * rear + 0.2 * full_ + 0.11 * coil + 0.05 * ram + 0.05 * chase + (0.1 + 0.26 * charge ^ 1.6 + 0.05 * still) * boom - 0.17 * squeeze - 0.11 * empty - 0.06 * worn - 0.1 * n + swell,
		squash = 0.022 * heave * (1 - boom) - 0.07 * ram, lean = 0,
	}, dt, 17, 0.42)
	r.big, r.flat = clamp(gut.at.swell, -0.2, 0.26 + 0.2 * boom) + 0.008 * shiver, clamp(gut.at.squash, -0.2, 0.3) * (1 - 0.9 * smooth(charge / 0.6))
	if r.near or r.sized then
		-- a new size only when you can see the difference
		local wide, high = r.near and 1 + r.big + 0.5 * r.flat or 1, r.near and 1 + tall * r.big - r.flat or 1
		local s = clamp(gut.at.lean, -0.2, 0.2) * (r.near and 1 or 0)
		local want = Vector3.new(wide + 0.5 * s, high, wide - 0.5 * s)
		if not r.sized or (want - r.sized).Magnitude > 0.006 then
			r.sized = want
			local skin, core, glow = r.skin[1], r.skin[2], r.skin[3]
			skin.Size = full(skin) * want
			if core then core.Size = full(core) * want end
			-- the glowing hole on top stays on top
			if glow then glow.Size = full(glow) * Vector3.new(want.X, clamp(1 + 5.6 * (want.Y - 1), 0.55, 2.4), want.Z) end
		end
		if not r.near then r.sized = nil end
	end

	-- close to the ground it keeps its belly and its feet off it
	local low = r.floorAt and clamp((r.floorAt + 8 - base.Position.Y) / 2.6, 0, 1) or 0

	---- the body hangs in the air
	local cast = r.track * free * (1 - rear) * (1 - worn) * (1 - empty) * clamp(1.4 - fast / 8, 0, 1)
	local swing = sin(t * 1.5 + r.seed)
	local reel = dizzy * sin(t * 7.5)
	spring(hull, {
		x = (4 + clamp(1.5 * v.Z, -17, 12) + clamp(1.5 * jerk.Z, -14, 20)) * (1 - max(coil, ram)) * live + bx * live + 13 * rear + 10 * full_ - 8 * squeeze - 16 * coil + 58 * ram - 13 * chase + 7 * boom - 5 * worn + 9 * dizzy * cos(t * 7.5) + n * (-14 + 8 * sin(t * 3.7)),
		y = (0.35 * r.peek.Y * calm * (1 - r.track) + 7 * cast * cos(t * 1.5 + r.seed)) * live + 20 * n * sin(t * 1.9) + 30 * reel,
		z = (clamp(-1.6 * v.X - 1.3 * jerk.X + 7 * r.turn * clamp(fast / 6, 0.2, 1), -26, 26) - 7 * cast * swing + 3 * sin(r.bob * 0.5) + bz - worn * (10 + 5 * sin(t * 2.3))) * live + 15 * reel + n * (17 * sin(t * 3.1) + 7),
		side = 0.5 * sin(t * 0.9 + r.seed) * live + 0.8 * cast * swing + n * 0.7 * sin(t * 1.9),
		up = (0.5 + 0.22 * empty) * heave * (1 - 0.8 * max(full_, ram)) + up_ + 0.9 * rear + 1.2 * full_ - 0.7 * squeeze - 0.9 * empty + 1.7 * coil + 1.5 * ram + 1.3 * low + 0.9 * charge - 0.5 * worn - 1.3 * n,
		back = 0.35 * sin(t * 0.7 + r.seed * 2) * live + 0.5 * rear + 2.6 * coil - 1.2 * ram,
	}, dt, 9 + 11 * max(coil, ram, squeeze), 0.8)
	local p = hull.at
	local tremble, shake = r.near and r.power * 0.35 or 0, t * 34
	j.Body.Transform = CFrame.new(clamp(p.side, -3, 3), clamp(p.up, -1.9, 4), clamp(p.back, -4, 5))
		* CFrame.fromEulerAnglesYXZ(rad(p.x + tremble * sin(t * 84) + 1.3 * shiver), rad(p.y), rad(p.z + 12 * wag * sin(shake) + 1.6 * shiver))

	---- the tail: a weight on a string
	spring(tail, {
		x = (7 * sin(r.bob - 0.9) + clamp(-2.2 * v.Z, -10, 26) * -1 + clamp(-1.8 * jerk.Z, -26, 26) - 0.8 * p.x + tx) * (1 - max(coil, ram, boom)) - 16 * rear - 16 * chase - 20 * boom + 14 * full_ - 24 * squeeze - 34 * coil - 74 * ram - 12 * n,
		z = clamp(1.9 * v.X + 1.6 * jerk.X, -24, 24) + 5 * sin(t * 1.3 + r.seed) - 0.8 * p.z + 13 * reel + 9 * scratch * sin(t * 9),
	}, dt, 8 + 9 * max(ram, squeeze), 0.5)
	-- it never goes into the ground: too low, the tail is folded up behind it
	if r.near and footing and t > (r.sounded or 0) then
		r.sounded = t + 0.35
		local hit = workspace:Raycast(base.Position, Vector3.new(0, -16, 0), footing)
		r.floorAt = hit and hit.Position.Y or nil
	end
	local hang = clamp(tail.at.x, -84, 44)
	if r.floorAt then
		local room = base.Position.Y + p.up - 3.1 * cos(rad(p.x)) - r.floorAt - 1.2
		local least = room < 4 and math.deg(math.acos(clamp(room / 4, 0, 1))) or 0
		r.fold = toward(r.fold or 0, least, dt, 24)
		hang += (math.min(hang, -r.fold - p.x) - hang) * smooth(r.fold / 34)
	end
	bend(j.Tail, clamp(hang, -100, 44), 0, clamp(tail.at.z, -38, 38) + 16 * wag * sin(shake - 1.1))
	j.Tail.Transform = CFrame.new(0, -thick * 3, 0) * j.Tail.Transform

	---- the head: a small one on a big ball
	local lookY, lookX = 0, 0
	if r.goal and r.track > 0.02 then
		local d = base:PointToObjectSpace(r.goal) - Vector3.new(p.side, -0.7 + p.up, -3)
		lookY, lookX = clamp(math.deg(math.atan2(-d.X, -d.Z)), -46, 46), clamp(math.deg(math.atan2(d.Y, (d * LEVEL).Magnitude)), -36, 24)
	end
	local see = r.track * live * (1 - dizzy)
	spring(neck, {
		x = clamp((lookX - 0.7 * p.x) * see + (r.peek.X * calm - 0.5 * p.x) * (1 - r.track) * live + hx + 9 * rear - 14 * full_ + 16 * squeeze - 10 * coil - 20 * n - 8 * worn, -46, 36),
		y = (lookY - p.y) * see + r.peek.Y * (1 - r.track) * calm * (1 - scratch) + hy + 14 * reel + 8 * n * sin(t * 3.4),
		z = -0.4 * p.z * live + r.peek.Z * calm * (1 - 0.6 * r.track) + hz + 17 * dizzy * cos(t * 7.5) + 11 * n * sin(t * 2.8),
	}, dt, 17, 0.8)
	j.Head.Transform = CFrame.new(0, 0, -(size - 1) * 3.1)
		* CFrame.fromEulerAnglesYXZ(rad(clamp(neck.at.x, -48, 40)), rad(clamp(neck.at.y, -52, 52)), rad(clamp(neck.at.z, -32, 32) - 15 * wag * sin(shake + 0.8)))
	local chew = max(0, sin(t * 1.7 + r.seed)) ^ 6 * (0.5 + 0.5 * sin(t * 19)) * 13
	spring(jaws, { open = chew * live * (1 - full_) + gape + 26 * rear + 22 * (full_ > 0.02 and 0.5 + 0.5 * sin(b * 22) or 0) * full_ - 3 * coil + 30 * ram + 20 * squeeze + (17 + 9 * sin(t * 13)) * chase + 34 * still + 7 * see + 15 * n + 8 * worn + 12 * empty }, dt, 26, 0.8)
	bend(j.JawR, 0, -clamp(jaws.at.open, -4, 40))
	bend(j.JawL, 0, clamp(jaws.at.open, -4, 40))

	---- six legs that hang there. x: out, y: forward, s: the shin out, f: the shin forward
	local slack = (1 - max(full_, coil, ram, rear, squeeze, reach_, boom)) * (1 - 0.6 * empty) * (1 - 0.5 * chase)
	for _, l in r.limbs do
		if not l.thigh or not l.shin then continue end
		local k, i = l.side, l.row
		local w = sin(t * 1.7 + l.at + r.seed)
		local paddle = sin(t * 21 + l.at * 2.1) * empty -- empty, it treads the air
		local x = (-6 + 5 * w - 6 * heave - k * clamp(1.1 * jerk.X, -16, 16) - 0.8 * clamp(v.Y, -9, 9) - 6 * worn - 6 * limp) * slack
		local y = (({ 10, 0, -12 })[i] + 4 * cos(t * 1.3 + l.at) + clamp(2 * v.Z, -20, 14) + clamp(1.8 * jerk.Z, -20, 30)) * slack
		local s = (-10 + 7 * sin(t * 1.7 + l.at + r.seed - 0.9) - 8 * sin(r.bob - 0.7) - 8 * limp) * slack
		local f = (-3 + clamp(2.2 * v.Z, -20, 14) + clamp(1.6 * jerk.Z, -18, 28) + 5 * w) * slack
		x += 20 * low * (1 - ram) + 34 * rear + 30 * full_ - 24 * squeeze + 22 * coil + 44 * ram + 38 * boom + (12 + 9 * sin(t * 13 + l.at * 2.4)) * chase + 38 * reach_ - 8 * n + 13 * paddle
		y += ({ 20, 0, -20 })[i] * max(rear, full_, reach_, boom) + (({ 30, 16, 2 })[i] + 14 * cos(t * 13 + l.at * 2.4)) * chase + ({ -14, 0, 14 })[i] * squeeze + ({ 12, 0, -12 })[i] * coil + ({ 18, 8, -4 })[i] * ram + 15 * paddle * k
		s += 22 * rear + 20 * full_ - 46 * squeeze - 34 * coil + 26 * ram + 30 * boom + 14 * chase + 30 * reach_ + 6 * shiver - 6 * n - 14 * paddle
		f += ({ 10, 0, -10 })[i] * max(rear, full_) + 22 * ram + 8 * n * sin(t * 5 + l.at)
		if scratch > 0 and k == side and i == 2 then
			-- one leg digs into its own belly
			local g = sin(t * 26)
			x, y, s, f = x + (18 + 5 * g - x) * scratch, y + (-6 + 9 * g - y) * scratch, s + (-74 - 14 * g - s) * scratch, f + (6 + 9 * g - f) * scratch
		end
		spring(l.s, { x = x, y = y, s = s, f = f }, dt, 12 + 0.9 * i + 10 * max(scratch, squeeze, ram, empty), 0.6)
		local at = l.s.at
		l.thigh.Transform = CFrame.new(l.turn * Vector3.new((size - 1) * 2.4 * k, -thick * 2.5, (size - 1) * (i - 2) * 2))
			* CFrame.fromEulerAnglesYXZ(rad(clamp(at.x, -34, 62) + 12 * wag * sin(shake + l.at)), rad(clamp(at.y, -50, 50) * k), 0)
		bend(l.shin, clamp(at.s, -88, 52), clamp(at.f, -50, 50) * k)
	end
end
return M
