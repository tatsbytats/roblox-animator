-- SALTLINE TenderMoves: how the Tender moves on your screen.
-- step(r, dt): r is what SaltlineMobs keeps of each mob. Only the joints, and the green beam it mends with: its flight, speed, damage, timing
-- and how much it mends are the server's. Shot down it goes limp (Ragdolls).
-- It is a prawn of metal: it swims through the air, curls up to brake, and flicks its tail to get away.
local T = require(script.Parent:WaitForChild("MobTools"))
local M = {}
local bend, toward, smooth, point = T.bend, T.toward, T.smooth, T.point
local rad, sin, clamp = math.rad, math.sin, math.clamp
function M.setup(_) end
local MEND = Color3.fromRGB(110, 255, 150)
-- The beam: from its tool to a seam of the boss it mends (the server hangs that boss on it as "Mending"). Every second or two another seam
local function repair(r, dt)
	local link = not r.down and r.stun < 0.3 and r.base.Parent and r.base.Parent:FindFirstChild("Mending")
	local boss, lens = link and link.Value or nil, r.joints.ToolR and r.joints.ToolR.Parent:FindFirstChild("Mend")
	local on = boss ~= nil and boss.Parent ~= nil and lens ~= nil
	r.mend = toward(r.mend or 0, on and 1 or 0, dt, 7)
	if on and (boss ~= r.boss or r.t > r.seamAt or not r.seam.Parent) then
		local list = {}
		for _, name in { "Shell", "Body", "Tower", "Shell" } do table.insert(list, boss:FindFirstChild(name)) end
		local part = list[1] and list[math.random(#list)] or boss.PrimaryPart
		if part then
			local s = part.Size * 0.3
			local to = part.CFrame * Vector3.new(s.X * (math.random() * 2 - 1), s.Y * (math.random() * 2 - 1), s.Z * (math.random() * 2 - 1)) - lens.WorldPosition
			local only = RaycastParams.new()
			only.FilterType, only.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { boss }
			local hit = workspace:Raycast(lens.WorldPosition, to * 1.2, only)
			r.boss, r.seam, r.seamAt = boss, hit and hit.Instance or part, r.t + 1.4 + math.random()
			r.seamSpot = r.seam.CFrame:PointToObjectSpace(hit and hit.Position or lens.WorldPosition + to)
		else
			on = false
		end
	end
	local ray = r.ray
	if on and not ray then
		local at, beam, sparks, light = Instance.new("Attachment"), Instance.new("Beam"), Instance.new("ParticleEmitter"), Instance.new("PointLight")
		at.Name, at.WorldPosition = "MendSpot", r.seam.CFrame * r.seamSpot
		beam.Attachment0, beam.Attachment1, beam.FaceCamera, beam.Segments = lens, at, true, 1
		beam.LightEmission, beam.LightInfluence, beam.Color, beam.Transparency = 0.25, 0, ColorSequence.new(Color3.fromRGB(120, 255, 150), Color3.fromRGB(50, 235, 100)), NumberSequence.new(0.05, 0.2)
		sparks.Texture, sparks.LightEmission, sparks.LightInfluence, sparks.Color = "rbxasset://textures/particles/sparkles_main.dds", 1, 0, ColorSequence.new(MEND)
		sparks.Rate, sparks.Lifetime, sparks.Speed, sparks.SpreadAngle, sparks.Drag = 26, NumberRange.new(0.3, 0.7), NumberRange.new(4, 11), Vector2.new(180, 180), 3
		sparks.Size, sparks.Transparency = NumberSequence.new(0.9, 0), NumberSequence.new(0, 1)
		light.Color, light.Range, light.Brightness = MEND, 14, 2.5
		beam.Parent, sparks.Parent, light.Parent, at.Parent = at, at, at, workspace.Terrain
		ray = { at = at, beam = beam, sparks = sparks, light = light }
		r.ray = ray
	end
	if ray then
		ray.beam.Enabled, ray.sparks.Enabled, ray.light.Enabled = on, on, on
		if on then
			local pulse = 0.8 + 0.2 * sin(r.t * 24)
			ray.spot = (ray.spot or r.seam.CFrame * r.seamSpot):Lerp(r.seam.CFrame * r.seamSpot, 1 - math.exp(-9 * dt))
			ray.at.WorldPosition, ray.beam.Width0, ray.beam.Width1 = ray.spot, 0.3 * pulse, 0.7 * pulse
			r.goal = ray.spot
		else
			ray.spot = nil
		end
	end
	return on
end

local function bump(u) return u > 0 and u < 1 and sin(u * math.pi) or 0 end
function M.step(r, dt)
	local j, n = r.joints, r.stun
	if not j.Body then return end
	if r.down then
		if r.ray then repair(r, dt) end -- puts the beam out
		return
	end
	local on = repair(r, dt)
	local base, now, t = r.base.CFrame, r.t, r.t - r.actAt
	if not r.hull then
		r.hull = T.zero("x", "z", "y", "side", "up", "back")
		r.curl = T.zero("s1", "s2", "s3", "s4", "tail", "fan")
		r.arms = T.zero("rx", "rf", "lx", "lf", "lh")
		r.wind, r.pull, r.yawed, r.looked, r.struck, r.swim, r.row = Vector3.zero, Vector3.zero, 0, base.LookVector, 0, r.seed, r.seed
		r.lookX, r.lookY, r.lookAt, r.wantX, r.wantY = 0, 0, 0, 0, 0
		r.tapAt, r.cleanAt, r.checkAt = now, now + 2 + 3 * math.random(), now + 3
	end
	local hull, live, m = r.hull, 1 - n, (r.mend or 0) * (1 - n)
	local v = r.flow
	-- how it is being pulled along, and how quickly it turns (left is plus)
	local wind = base:VectorToWorldSpace(v)
	local pull = (wind - r.wind) / math.max(dt, 1 / 240)
	r.wind = wind
	if pull.Magnitude > 70 then pull = pull.Unit * 70 end
	r.pull = r.pull:Lerp(pull, 1 - math.exp(-9 * dt))
	local a = base:VectorToObjectSpace(r.pull)
	local look = base:VectorToObjectSpace(r.looked)
	r.looked = base.LookVector
	r.yawed = toward(r.yawed, clamp(math.atan2(look.X, -look.Z) / math.max(dt, 1 / 240), -6, 6), dt, 7)
	local fast = clamp(v.Magnitude / 18, 0, 1)

	---- the swat: it winds itself up into a tight, trembling ball, snaps open, goes over once head first, and its tail comes round like a hammer
	local dives, wound = r.busy == "Swat", r.mob.Attacks.Swat.Wind
	local late = t >= wound
	r.up, r.stab = toward(r.up or 0, dives and not late and live or 0, dt, dives and late and 26 or 7), toward(r.stab or 0, dives and late and live or 0, dt, 16)
	local up, stab = r.up, r.stab
	if r.act == "Swat" and dives and late and r.flipped ~= r.actAt then r.flipped, r.flipAt = r.actAt, now end
	if r.diving and not dives and late then r.leftAt = now end
	r.diving = dives
	local gone = r.flipAt and (now - r.flipAt) / 0.46 or 9
	local over = gone < 1 and -360 * smooth(gone) or 0
	local whip = bump((gone - 0.3) / 0.7) -- the tail lags, then it cracks
	local since = now - (r.leftAt or -9)
	local rise = since < 1 and smooth(since / 0.12) * (1 - smooth((since - 0.25) / 0.7)) * live or 0

	---- hit: one flick of the tail and it shoots back, as a prawn does
	if r.hurt > r.struck + 0.3 and live > 0.5 and now - (r.flickAt or -9) > 0.2 then
		r.flickAt = now
		local to = math.random() < 0.5 and -1 or 1
		hull.v.back += 26
		hull.v.up += 6
		hull.v.x += 190
		hull.v.z += 130 * to
		hull.v.y += 110 * to
	end
	r.struck = r.hurt
	local f = (now - (r.flickAt or -9)) / 0.42
	local flick = f < 1 and (f < 0.3 and smooth(f / 0.3) or (1 - smooth((f - 0.3) / 0.7))) or 0

	---- mending: it leans in, the beam steady on the seam, and hammers beside it with the other claw. Now and then it backs off to look at its work
	local tap, check = 0, 0
	if m > 0.3 then
		if now > r.checkAt + 1.5 then r.checkAt = now + 3.5 + 2 * math.random() end
		check = now > r.checkAt and smooth((now - r.checkAt) / 0.3) * (1 - smooth((now - r.checkAt - 1.1) / 0.35)) or 0
		local p = (now - r.tapAt) / 0.62
		if p >= 1 then r.tapAt, p, r.tapped = now, 0, false end
		tap = p < 0.62 and smooth(p / 0.62) or p < 0.76 and 1 - ((p - 0.62) / 0.14) ^ 2 or 0
		tap *= 1 - check
		if p > 0.76 and not r.tapped then
			r.tapped = true
			if check < 0.3 then
				hull.v.x -= 34
				hull.v.back += 2.6
				hull.v.z += 22 * (math.random() - 0.5)
				r.curl.v.s1 -= 60
			end
		end
	end
	tap *= m
	check *= m

	---- left alone it looks about in quick little turns, and brushes its feelers with both claws
	local calm = (1 - math.max(m, up, stab, rise, n)) * (1 - fast)
	if now > r.lookAt then r.lookAt, r.wantY, r.wantX = now + 0.7 + 1.5 * math.random(), (math.random() * 2 - 1) * 26, (math.random() * 2 - 1) * 12 end
	r.lookX, r.lookY = toward(r.lookX, r.wantX * calm, dt, 10), toward(r.lookY, r.wantY * calm, dt, 10)
	if now > r.cleanAt + 1.8 then r.cleanAt = now + 3 + 4 * math.random() end
	local clean = now > r.cleanAt and bump((now - r.cleanAt) / 1.8) ^ 0.5 * calm or 0

	---- the body. It swims: the wave that runs down its tail rocks its head too
	r.swim += dt * (3.2 + 7.5 * fast - 1.2 * m) * (1 - 0.75 * n)
	local wave = (1 - 0.75 * math.max(up, stab)) * live
	local tremble = up * up * sin(now * 52)
	T.spring(hull, {
		x = clamp(0.85 * v.Z + 0.55 * a.Z, -26, 24) * (1 - stab) + r.lookX + (2 + 3 * fast) * sin(r.swim) * wave + 34 * up - 16 * stab + 30 * rise - 13 * m + 26 * check + 9 * flick + n * (7 * sin(now * 4.1) - 10) + 1.6 * tremble,
		z = clamp(-1.05 * v.X - 0.55 * a.X + 3.5 * r.yawed * clamp(-v.Z / 10, 0, 1), -34, 34) + 2 * sin(now * 0.9 + r.seed) * wave + 15 * check + n * (25 + 11 * sin(now * 2.6)) + 2.4 * tremble,
		y = r.lookY + 4 * sin(now * 0.7 + r.seed) * m - 12 * check + 14 * n * sin(now * 1.7),
		side = 0.5 * sin(now * 0.7 + r.seed) * m + 0.15 * sin(now * 0.8 + r.seed) * live,
		up = 0.28 * sin(now * 1.5 + r.seed) * live + 0.9 * up + 0.4 * rise - 1.7 * n + 0.35 * check,
		back = 1.5 * up - 0.7 * m + 1.4 * check,
	}, dt, 9 + 4 * stab, 1.05)
	local q = hull.at
	j.Body.Transform = CFrame.new(q.side, q.up, q.back) * CFrame.fromEulerAnglesYXZ(rad(q.x + over), rad(q.y), rad(q.z))

	---- the tail: minus curls it under, plus stretches it
	local brake = clamp(0.5 * a.Z, 0, 20) * (1 - fast * 0.4)
	local hold = -30 * up + 17 * stab * (1 - whip) - 15 * rise - 24 * flick - brake + 11 * fast * (1 - stab) - 4 * m * (1 - check) + 6 * check - 9 * whip * stab
	-- stunned it twitches
	local twitch = n * (math.max(0, sin(now * 5.3 + r.seed)) ^ 6 * 22 - 7)
	local goal = {}
	for i = 1, 4 do goal["s" .. i] = hold * (0.55 + 0.18 * i) + (2.4 + 1.1 * i) * (1 + 0.8 * fast) * sin(r.swim - i * 0.85) * wave + twitch + tremble end
	goal.tail = hold * 0.9 + (7 + 6 * fast) * sin(r.swim - 4.2) * wave + twitch
	goal.fan = 9 + 5 * sin(now * 1.3) * live + 20 * stab + 22 * flick + 16 * rise - 14 * up + 0.7 * brake + 8 * m
	T.spring(r.curl, goal, dt, 15 + 12 * math.max(stab, flick), 0.95)
	local c = r.curl.at
	for i = 1, 4 do bend(j["Seg" .. i], clamp(c["s" .. i], -36, 24)) end
	bend(j.Tail, clamp(c.tail, -40, 30))
	bend(j.FanR, c.fan)
	bend(j.FanL, c.fan)
	-- its fins row, one pair after the other, quicker the faster it goes. Curled up it folds them in
	r.row += dt * (6.5 + 11 * fast + 9 * rise) * (1 - 0.8 * n)
	local stroke = (22 + 9 * fast) * (1 - 0.8 * math.max(up, stab)) * (1 - 0.7 * n)
	for i = 1, 3 do bend(j["Fins" .. i], stroke * sin(r.row - i * 1.1) - 6 - 22 * up - 16 * stab - 14 * n) end

	---- the arms. The right one holds the beam on the seam, the left one works
	local drift = 3 * sin(now * 1.2 + r.seed) * live
	local loose = clamp(0.5 * a.Z - 0.35 * v.Z, -16, 14) -- they trail in the wind
	T.spring(r.arms, {
		rx = drift - loose + 14 * m - 22 * up + 34 * stab - 12 * rise - 24 * n + 24 * clean - 10 * flick,
		rf = drift - loose + 30 * m - 24 * up + 26 * stab - 24 * n + 34 * clean + 9 * clean * sin(now * 13),
		lx = drift - loose + 6 * m + 26 * tap - 22 * up + 34 * stab - 12 * rise - 24 * n + 24 * clean - 12 * check - 10 * flick,
		lf = drift - loose + 14 * m + 34 * tap - 24 * up + 26 * stab - 24 * n + 34 * clean - 9 * clean * sin(now * 13) - 16 * check,
		lh = -10 * m + 24 * tap - 10 * up + 12 * stab - 14 * n,
	}, dt, 17 + 14 * m + 8 * stab, 1.1)
	local w = r.arms.at
	bend(j.ArmR, w.rx, 6 * m)
	bend(j.ForeR, w.rf)
	point(r, "ToolR", dt, on and m or 0, { 60, 55, 60 }, 0.5 * w.rx - 10 * n, 0)
	bend(j.ArmL, w.lx, -6 * m)
	bend(j.ForeL, w.lf)
	bend(j.HandL, w.lh, 7 * sin(now * 2.3) * m)
	-- the pincer: open to strike, shut when it lands, and a quick snap now and then
	bend(j.PincerL, 26 * math.max(0, sin(now * 0.7 + r.seed)) ^ 10 * live * (1 - m) + 30 * tap + 32 * up + 26 * clean * math.max(0, sin(now * 13)) + 12 * n)
	-- feelers and legs hang in the wind. Mending it braces its legs, curled up it draws them in
	for side, s in { R = 1, L = -1 } do
		bend(j["Feeler" .. side], 8 * sin(now * 1.3 + 1.4 * s) * live - clamp(-v.Z * 1.1 - 0.4 * a.Z, -10, 30) - 24 * math.max(up, stab) - 24 * n + 12 * check - 20 * clean + 5 * flick * sin(now * 40), (6 * sin(now * 0.9 + s * 2) + 9 * m * sin(now * 3.1 + s)) * live)
		for i = 1, 2 do
			bend(j[`Leg{side}_{i}`], (6 * sin(now * 1.6 + i * 1.4 + s) + 4 * sin(r.row - i)) * live + 16 * m + 24 * up - 10 * stab + 22 * n + 7 * n * sin(now * 9 + i * 2 + s))
		end
	end
end
return M
