-- SALTLINE WormMoves: how the Lugworm moves, on the screens and on the server alike (so a shot hits what it looks to hit).
-- A heavy worm standing out of its hole: whatever it does starts at the bottom and runs up to the head, which comes last and hardest.
-- step(r, dt) poses it once. r.out: it is up. r.strikes: studs ahead its bite comes down. r.down_: degrees from its head down to what the laser burns.
-- Its death is not here: then it goes limp (Ragdolls).
-- Joints 1 to 7 are Seg1 to Seg7, 8 is the Head. x leans back (minus: forward and down), z leans left, y turns round its own length (the head: looks left).
local M = {}
local rad, sin, clamp, abs, exp, pi = math.rad, math.sin, math.clamp, math.abs, math.exp, math.pi
M.DEEP = 34 -- studs it is down while it is under the sand, stretched out
local NEAR, FAR = 10.7, 15 -- studs ahead of it that its bite can come down
local UP, SINK = 0.5, 0.7 -- seconds it takes to come up, to go down
local STRAIGHT = { -8, -17, -22, -12, 12, 42, 72, 94 } -- degrees that take the bend out of each joint
local puff = function(_, _) end
function M.setup(lent) puff = lent.puff or puff end

local function smooth(u) u = clamp(u, 0, 1) return u * u * (3 - 2 * u) end
local function toward(now, goal, dt, pace) return now + (goal - now) * (1 - exp(-pace * dt)) end
local function new(r)
	r.worm = { x = {}, y = {}, z = {}, jaw = { 0, 0, 0, 0 }, since = r.out and 9 or 9, out = r.out == true, turn = 0, whirl = 0, hurt = 0, hitAt = -9, hitWay = 1, dust = 0, struck = -9, stun = 0, y0 = 0 }
	for i = 1, 8 do r.worm.x[i], r.worm.y[i], r.worm.z[i] = 0, 0, 0 end
	return r.worm
end
-- How far round it is t seconds into the whirl
local function whirl(t, wind) return -80 * smooth(t / (wind * 0.62)) + 440 * smooth((t - wind + 0.17) / 0.56) end

function M.step(r, dt)
	local j = r.joints
	if not j.Body or r.down then return end
	local b = r.worm or new(r)
	local t, now = r.t - r.actAt, r.t
	local beat = r.clock or now -- the slow swaying runs by the server's clock, so it is the same everywhere
	local busy = r.busy ~= nil
	local at = r.base.CFrame
	if r.out ~= b.out then b.out, b.since, b.burst = r.out, 0, false end
	b.since += dt
	local since = b.since

	---- out of the sand like a spear, a little too far, and it sinks back into its bend. Down: it stretches up first, then screws itself in
	local e, straight, turned, roar = 0, 0, 0, 0
	if b.out then
		local u = clamp(since / UP, 0, 1) - 1
		e = 1 + 2 * u ^ 3 + 1 * u ^ 2
		straight = 0.92 * (1 - smooth((since - 0.24) / 0.4)) - 0.13 * sin(pi * clamp((since - 0.62) / 0.5, 0, 1))
		turned = 300 * (1 - smooth(since / (UP + 0.1)))
		roar = smooth((since - 0.26) / 0.14) * (1 - smooth((since - 0.95) / 0.35))
	else
		local u = clamp((since - 0.14) / (SINK - 0.14), 0, 1)
		e = 1 - u * u
		straight = 0.92 * smooth(since / 0.34)
		turned = -300 * u * u
	end
	local up_ = clamp(e, 0, 1) -- 1: it is up

	local x, y, z, jaw = { 0, 0, 0, 0, 0, 0, 0, 0 }, { 0, 0, 0, 0, 0, 0, 0, 0 }, { 0, 0, 0, 0, 0, 0, 0, 0 }, { 0, 0, 0, 0 }
	local crouch, spin, quiet = 0, nil, up_ -- quiet: how much it sways by itself
	local wind = r.busy and r.mob.Attacks[r.busy] and r.mob.Attacks[r.busy].Wind or r.act and r.mob.Attacks[r.act].Wind or 0

	---- the bite: it draws all the way back with its jaws wide, hangs there trembling, and lashes down. Then it tears at what it has
	if r.act == "Bite" and (busy or t > wind) and t < wind + 1.6 then
		local far = clamp(((r.strikes or 12) - NEAR) / (FAR - NEAR), 0, 1)
		local back = smooth(t / (wind * 0.62))
		local hold = smooth((t - wind * 0.55) / 0.1)
		local away = smooth((t - wind - 0.62) / 0.6)
		for i = 1, 8 do
			local fall = clamp((t - wind + 0.2 - 0.0113 * i) / 0.11, 0, 1) ^ 1.6
			local rear = i <= 4 and 9 or i <= 6 and 7 or -13
			local hit = i <= 4 and -(22 + 6 * far) or 17 * far
			x[i] += (rear * back + 0.7 * hold * sin(now * 41 + i)) * (1 - fall) + hit * fall * (1 - away)
			-- the blow runs back down through it
			local u = t - wind - (8 - i) * 0.02
			if u > 0 then x[i] += 5 * sin(u * 26) * exp(-7 * u) end
			-- it shakes its catch
			local rip = smooth((t - wind - 0.12) / 0.08) * (1 - smooth((t - wind - 0.5) / 0.15))
			z[i] += rip * (i >= 5 and 3.4 or 1.2) * sin(now * 31 - i * 0.5)
			y[i] += i == 8 and rip * 11 * sin(now * 31 - 4) or 0
		end
		local shut = smooth((t - wind + 0.05) / 0.06)
		for k = 1, 4 do jaw[k] = (54 * back + 3 * hold * sin(now * 37 + k)) * (1 - shut) + 15 * shut * (1 - away) * abs(sin((t - wind) * 17)) * smooth((t - wind - 0.1) / 0.1) end
		quiet *= 0.15 + 0.85 * away
		if t > wind and b.struck < r.actAt then
			b.struck = now
			if r.near then puff(at * Vector3.new(0, -1, -(r.strikes or 12)), 22) end
		end
	end

	---- the whirl: it winds itself up like a spring and lashes round with its whole length, low over the ground, the head trailing behind
	if r.act == "Whirl" and (busy or t > wind) and t < wind + 1.3 then
		local back = smooth(t / (wind * 0.62))
		local go = smooth((t - wind + 0.2) / 0.16)
		local away = smooth((t - wind - 0.34) / 0.55)
		spin = whirl(t, wind)
		crouch = 1.1 * back * (1 - go)
		for i = 1, 8 do
			x[i] += (i <= 4 and 7 or i <= 6 and 3 or -8) * back * (1 - go) + (i <= 4 and -17 or i <= 6 and -3 or 9) * go * (1 - away) + 0.6 * back * (1 - go) * sin(now * 43 + i)
			if i < 8 then y[i] += clamp(whirl(t - i * 0.02, wind) - whirl(t - (i - 1) * 0.02, wind), -16, 16) end
			z[i] -= (i <= 4 and 5 or 3) * go * (1 - smooth((t - wind - 0.24) / 0.2)) -- thrown outward and back
		end
		for k = 1, 4 do jaw[k] = 12 * back * (1 - go) + 38 * go * (1 - away) end
		quiet *= 0.15 + 0.85 * away
		if r.near and go > 0.5 and t < wind + 0.32 and now > b.dust then
			b.dust = now + 0.035
			local a = rad(spin)
			puff(at.Position + (at * CFrame.Angles(0, a, 0)):VectorToWorldSpace(Vector3.new(0, 0, -9)) - Vector3.new(0, 1, 0), 5)
		end
	end

	---- the laser: it draws back, its jaws open one after the other like a flower, and it holds its mouth on you while the light gathers in there
	---- (LaserFX), shaking harder and harder. Then its whole body throws itself forward behind the beam. Spent, it sags
	if r.act == "Laser" and t < wind + 4.2 then
		local lasts = wind + (r.mob.Attacks.Laser.Time or 2)
		local open = busy and t < lasts + 0.05
		if open then b.ended = nil else b.ended = b.ended or now end
		local over = b.ended and now - b.ended or 0
		local shut, spent = smooth(over / 0.5), b.ended and smooth(over / 0.3) * (1 - smooth((over - 0.6) / 0.8)) or 0
		local aim = smooth(t / (wind * 0.38)) * (1 - shut)
		local fire = smooth((t - wind + 0.07) / 0.1) -- 0 drawn back, 1 thrown forward
		local burns = open and t > wind and 1 or 0
		local charge = clamp(t / wind, 0, 1) * (1 - fire)
		local top = (24 - clamp(r.down_ or 20, -15, 75)) / 4
		for i = 1, 8 do
			-- bent back below and down above, its mouth points the same way as when it burns
			x[i] += aim * (i <= 4 and 3 + 3 * charge - (9 + 3 * charge) * fire or top - (9 + 3 * charge) * (1 - fire))
			x[i] += (i <= 4 and -2 or -7) * spent + 1.5 * charge ^ 2 * sin(now * 47 + i * 1.3) + (i > 4 and 0.6 or 0.9) * burns * sin(now * 61 + i * 0.9)
			z[i] += burns * (i <= 4 and 1.1 or -1.1) * sin(now * 7.5) -- its body rides the push of the beam, its head stays on the mark
			local u = t - wind
			if u > 0 and i <= 4 then x[i] += 3.5 * sin(u * 24) * exp(-7 * u) end -- the kick
		end
		for k = 1, 4 do
			jaw[k] = (48 + 8 * charge ^ 2 - 10 * smooth((t - wind * 0.86) / 0.1) * (1 - fire)) * smooth((t - 0.05 * (k - 1)) / 0.24) * (1 - shut) + 2.5 * math.max(burns, charge ^ 2) * sin(now * 55 + k * 2) + spent * (15 + 9 * sin(now * 9))
		end
		quiet *= clamp(1 - aim, 0.12, 1)
	else
		b.ended = nil
	end

	---- stunned it hangs over, its mouth open, and its head rolls about
	local n = r.stun or 0
	if n > 0.01 then
		for i = 1, 8 do
			x[i] = x[i] * (1 - n) + n * ((i <= 4 and -9 or i <= 6 and -5 or 2) + 2 * sin(beat * 2.2 - i * 0.5))
			z[i] = z[i] * (1 - n) + n * 4.2 * sin(beat * 2.6 - i * 0.42)
		end
		y[8] += n * 14 * sin(beat * 2.6 - 3.8)
		for k = 1, 4 do jaw[k] = math.max(jaw[k], n * (30 + 6 * sin(beat * 3 + k))) end
		quiet *= 1 - 0.8 * n
	end

	---- hits run through it as a shudder, away from where it was struck
	if (r.hurt or 0) > b.hurt + 0.3 and now - b.hitAt > 0.16 then b.hitAt, b.hitWay = now, -b.hitWay end
	b.hurt = r.hurt or 0
	local hit = now - b.hitAt
	if hit < 0.7 then
		for i = 1, 8 do
			local u = hit - abs(i - 5) * 0.028
			if u > 0 then
				local w = sin(u * 25) * exp(-6.5 * u)
				x[i] += 4.2 * w
				z[i] += 3.4 * w * b.hitWay
			end
		end
		for k = 1, 4 do jaw[k] += 16 * sin(clamp(hit / 0.3, 0, 1) * pi) end
	end

	---- by itself: slow heavy coils, and now and then a long look to one side. When it turns, the top follows late
	b.turn = toward(b.turn, clamp(r.turn or 0, -5, 5), dt, 5)
	local glance = smooth(sin(beat * 0.43) * 4) * 2 - 1
	for i = 1, 8 do
		x[i] += quiet * (2.7 * sin(beat * 1.25 - i * 0.6) + 0.8 * sin(beat * 2.9 - i * 0.9))
		z[i] += quiet * (3.7 * sin(beat * 0.83 - i * 0.55) + (i >= 5 and 2.2 or 0.8) * glance) - 1.6 * b.turn
		if i < 8 then y[i] -= 2.4 * b.turn end
	end
	y[8] += quiet * (12 * glance + 5 * sin(beat * 1.1))
	local chew = quiet * (5 + 5 * sin(now * 1.9)) + quiet * 16 * math.max(0, sin(now * 0.77)) ^ 14 * abs(sin(now * 13))
	for k = 1, 4 do jaw[k] = jaw[k] + chew * (1 - roar) + roar * (52 + 4 * sin(now * 45 + k)) end
	-- the roar shakes it
	if roar > 0.01 then for i = 5, 8 do x[i] += 1.6 * roar * sin(now * 45 + i) end end

	---- and all of it together
	local pace = b.out and 38 or 30
	for i = 1, 8 do
		local joint = j[i < 8 and "Seg" .. i or "Head"]
		b.x[i] = toward(b.x[i], x[i] * (1 - 0.9 * clamp(straight, 0, 1)) + STRAIGHT[i] * straight, dt, pace)
		b.y[i], b.z[i] = toward(b.y[i], y[i], dt, pace), toward(b.z[i], z[i] * (1 - 0.9 * clamp(straight, 0, 1)), dt, pace)
		if joint then joint.Transform = CFrame.fromEulerAnglesYXZ(rad(b.x[i]), rad(b.y[i]), rad(b.z[i])) end
	end
	for k = 1, 4 do
		b.jaw[k] = toward(b.jaw[k], (b.out and since > 0.2 or since < 0.1) and jaw[k] or 0, dt, 40)
		local joint = j["Jaw" .. k]
		if joint then joint.Transform = CFrame.Angles(rad(clamp(b.jaw[k], -3, 62)), 0, 0) end
	end
	-- broken off in the middle of a whirl it turns back by itself
	if spin then b.whirl = spin else
		local rest = (b.whirl + 180) % 360 - 180
		b.whirl = toward(rest, 0, dt, 9)
	end
	j.Body.Transform = CFrame.new(0, -M.DEEP * (1 - e) - crouch + quiet * 0.35 * sin(beat * 1.25), 0) * CFrame.Angles(rad(quiet * 1.2 * sin(beat * 1.25 + 0.5)), rad(turned + b.whirl), rad(quiet * 1.5 * sin(beat * 0.83 + 0.5)))

	---- sand flies where it breaks out or goes in, boils before it comes, and a trail of it shows where it swims
	if not r.near then return end
	local hole = r.base.Position - Vector3.new(0, 1, 0)
	if b.out and not b.burst and since > 0.1 then
		b.burst = true
		for i = 1, 6 do puff(hole + CFrame.Angles(0, i * pi / 3, 0):VectorToWorldSpace(Vector3.new(0, 0, 4.5)), 9) end
	end
	if now > b.dust then
		local around = Vector3.new(math.random(-40, 40) / 10, 0, math.random(-40, 40) / 10)
		if b.out and since < 0.5 or not b.out and since > 0.12 and since < SINK then
			b.dust = now + 0.045
			puff(hole + around, 7)
		elseif not b.out and r.busy == "Breach" then
			b.dust = now + 0.1 - 0.06 * clamp(t, 0, 1)
			puff(hole + around, 2 + math.floor(5 * clamp(t, 0, 1)))
		elseif not b.out and (r.flow * Vector3.new(1, 0, 1)).Magnitude > 2 then
			b.dust = now + 0.1
			puff(hole, 3)
		end
	end
end
return M
