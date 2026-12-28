-- SALTLINE RollerMoves: how the Roller moves on your screen. An armoured bug: heavy plates, six pairs of short quick legs.
-- Its death is not here: then it goes limp (Ragdolls).
-- step(r, dt) poses it once; r is what SaltlineMobs keeps of each mob. It changes nothing but the joints: speed, damage and timing are the server's.
-- Angles are degrees. In front of its middle x lifts, behind it x lowers; y is to the left, z leans it to the left.
local M = {}
local rad, sin, clamp, abs, exp = math.rad, math.sin, math.clamp, math.abs, math.exp
local LEVEL = Vector3.new(1, 0, 1)
local CHAIN = { { "Head", -3 }, { "Seg1", -2 }, { "Seg2", -1 }, { "Seg3", 1 }, { "Seg4", 2 }, { "Seg5", 3 }, { "Tail", 4 } }
local LEGS = { -2, -1, 0, 1, 2, 3 } -- which part each pair hangs from
local MIDDLE = CFrame.new(0, -1.45, -0.6) -- of the ball, seen from the Body's joint
local BALL = 3.15 -- its radius
local STRIDE, HALF = 21, 2.1 -- degrees a pair of legs swings, studs from its middle to a foot
local puff, ground = function(_, _) end, nil
function M.setup(lent) puff, ground = lent.puff or puff, lent.ground end

local function smooth(u) u = clamp(u, 0, 1) return u * u * (3 - 2 * u) end
local function toward(now, goal, dt, pace) return now + (goal - now) * (1 - exp(-pace * dt)) end
-- Weight on a spring: it swings a little past where it should be, and settles
local function spring(s, dt, pace, soft)
	local n = math.max(1, math.ceil(dt * 120))
	local h = math.min(dt, 0.1) / n
	for name, now in s.at do
		local v, goal = s.v[name], s.to[name]
		for _ = 1, n do
			v += ((goal - now) * pace * pace - v * 2 * soft * pace) * h
			now += v * h
		end
		s.at[name], s.v[name] = now, v
	end
end
local function new(r)
	local function zero() return { y = 0, z = 0, pitch = 0, roll = 0, bend = 0 } end
	r.bug = { front = 0, back = 0, wheel = 0, walk = 0, go = 0, lies = 0, sits = 0, pitch = 0, rise = 0, probe = 0, dust = 0, side = 1, look = 0, lookAt = 0, lookTo = 0,
		body = { at = zero(), v = zero(), to = zero() }, shakeAt = -9, hurt = 0, open = true, turn = 0, speed = 0, pull = 0, struck = -9 }
	return r.bug
end
-- A dog shakes water off like this; it starts at the head and runs down to the tail
local function shaking(since, i)
	local t = since - (i + 3) * 0.035
	return t > 0 and t < 0.55 and 10 * sin(t * 46) * (1 - t / 0.55) or 0
end
local function thud(r, b, push, dust)
	b.body.v.y -= 9 * push
	b.body.v.bend += 190 * push
	if r.near then puff(r.base.CFrame * Vector3.new(0, -2.2, 0), dust) end
end

-- How far the lowest plate is above the ground (below zero: in it), with the Body lying like this. floor: the ground's height seen from its root
local BACK, FRONT = { "Seg3", "Seg4", "Seg5", "Tail" }, { "Seg2", "Seg1", "Head" }
local function lowest(j, pose, floor)
	local least = math.huge
	local function plate(c, part)
		local s, a, u, f = part.Size, c.RightVector.Y, c.UpVector.Y, c.LookVector.Y
		least = math.min(least, c.Position.Y - abs(a) * s.X * 0.4 - abs(u) * s.Y * 0.5 - abs(f) * s.Z * 0.4 - floor)
	end
	local middle = j.Body.C0 * pose * j.Body.C1:Inverse()
	plate(middle, j.Body.Part1)
	for _, way in { FRONT, BACK } do
		local c = middle
		for _, name in way do
			local joint = j[name]
			if not joint then break end
			c = c * joint.C0 * joint.Transform * joint.C1:Inverse()
			plate(c, joint.Part1)
		end
	end
	return least
end

function M.step(r, dt)
	local j, at = r.joints, r.base.CFrame
	if not j.Body or r.down then return end
	local b = r.bug or new(r)
	local body, t, now = b.body, r.t - r.actAt, r.t
	local rolling = r.busy == "Roll" and not r.down
	local wind = r.mob.Attacks.Roll.Wind
	local pace = (r.flow * LEVEL).Magnitude
	local stunned = not r.down and r.base.Parent and r.base.Parent:GetAttribute("Stun") == true

	---- curling up: it ducks, the head goes under first, then the tail comes over it
	local duck = rolling and smooth(t / 0.13) * (1 - smooth((t - 0.13) / 0.14)) or 0
	if rolling then
		b.front = toward(b.front, t > 0.13 and 1 or 0, dt, 17)
		b.back = toward(b.back, t > 0.19 and 1 or 0, dt, 17)
		if b.front > 0.985 then b.front = 1 end
		if b.back > 0.985 then b.back = 1 end
		if t < wind then
			b.wheel += dt * 24 * smooth((t - 0.3) / (wind - 0.3)) * b.back -- on the spot, quicker and quicker
		else
			b.wheel += dt * pace / BALL
		end
		b.open, b.rolled = false, now
		if r.near and b.back > 0.8 and now > b.dust then
			b.dust = now + (t < wind and 0.07 or 0.06)
			puff(at * Vector3.new(0, -2.2, 2), t < wind and 3 or 5)
		end
	else
		-- it goes on turning until its feet are below it, and only then opens up: the tail first, then the head
		local rest = -b.wheel % (2 * math.pi)
		if rest > 4.6 then rest -= 2 * math.pi end
		b.wheel += rest * (1 - exp(-13 * dt))
		if abs(rest) < 1.1 or b.open then
			b.back = toward(b.back, 0, dt, 13)
			b.front = toward(b.front, 0, dt, b.back < 0.5 and 13 or 5)
		end
		if not b.open and b.back < 0.3 then
			b.open = true
			if not stunned then
				thud(r, b, 1, 9)
				b.shakeAt = now + 0.42
			end
		end
	end
	local ball = (b.front + b.back) / 2
	local flat = 1 - ball

	---- it ran into something: thrown on its back, legs in the air, until it gets itself over
	if stunned and not b.stunned then
		b.stunnedAt, b.side = now, math.random() < 0.5 and -1 or 1
		b.over = b.rolled ~= nil and now - b.rolled < 0.5
		b.landed, b.righted = false, false
	end
	if b.stunned and not stunned and not b.over then b.shakeAt = now end
	b.stunned = stunned
	local turned, hop, kick, dizzy, thrown = 0, 0, 0, 0, 0 -- turned: 0 on its feet, 1 on its back, 2 on its feet again
	local s = b.stunnedAt and now - b.stunnedAt or 99
	local daze = r.mob.Attacks.Roll.Daze
	if b.over and s < daze + 0.3 and not r.down then
		local up = daze - 0.42
		turned = smooth(s / 0.42) + smooth((s - up) / 0.36)
		thrown = 2.4 * smooth(s / 0.35) * (1 - smooth((s - daze + 0.1) / 0.4)) -- it bounces back off the wall
		hop = 2.3 * sin(math.pi * clamp(s / 0.42, 0, 1)) + 1.7 * sin(math.pi * clamp((s - up) / 0.36, 0, 1))
		kick = smooth((s - 0.3) / 0.2) * (1 - smooth((s - up - 0.1) / 0.2))
		if s > 0.42 and not b.landed then b.landed = true thud(r, b, 0.8, 10) end
		if s > up + 0.36 and not b.righted then
			b.righted, b.shakeAt = true, now + 0.12
			thud(r, b, 1, 8)
		end
	elseif not b.over then
		dizzy = r.stun
	end

	---- the bash: it rears up on its tail, hangs there a moment, and throws its whole front down on you
	local up, down, wave = 0, 0, 0
	if r.act == "Bash" and not r.down and r.stun < 0.3 then
		local w = r.mob.Attacks.Bash.Wind
		local fall = clamp((t - w + 0.11) / 0.12, 0, 1)
		if r.busy == "Bash" or t > w then
			up, down = smooth(t / (w * 0.6)) * (1 - fall ^ 1.4), fall ^ 1.7 * (1 - smooth((t - w - 0.2) / 0.5))
			wave = t - w
			if t > w and b.struck < r.actAt then
				b.struck = now
				body.v.bend += 120
				if r.near then puff(at * Vector3.new(0, -2.2, -7.5), 14) end
			end
		end
	end

	---- a hit: the plates clench and it is knocked aside
	if r.hurt > b.hurt + 0.3 and not r.down then
		local to = math.random() < 0.5 and -1 or 1
		body.v.roll += 150 * to * (1 - 0.6 * ball)
		body.v.pitch -= 70
		body.v.y -= 4
		body.v.bend += 230 * flat
	end
	b.hurt = r.hurt

	---- how it stands on the ground: long, it lies along it under its head and its tail
	if r.near and ground and now > b.probe then
		b.probe = now + 0.1
		local function under(z)
			local hit = workspace:Raycast(at * Vector3.new(0, 5, z), Vector3.new(0, -14, 0), ground)
			return hit and hit.Position.Y or at.Position.Y - 2.4
		end
		local a, c = under(-4), under(4)
		b.lies, b.sits = clamp(math.deg(math.atan2(a - c, 8)), -32, 32), clamp((a + c) / 2 - at.Position.Y + 2.4, -1.2, 1.2)
	end
	b.pitch, b.rise = toward(b.pitch, b.lies, dt, 9), toward(b.rise, b.sits, dt, 9)

	---- walking. A foot on the ground stays where it is: the legs swing just as fast as it goes
	local alive = r.down and 0 or 1
	local busy = math.max(up, down, duck, ball)
	b.go = toward(b.go, alive * clamp(pace / 3, 0, 1) * (1 - busy), dt, 10)
	b.walk += dt * math.min(pace, 26) / (HALF * rad(STRIDE)) * (r.flow.Z > 1 and -1 or 1)
	local ahead = -r.flow.Z
	b.pull = toward(b.pull, clamp((ahead - b.speed) / math.max(dt, 1 / 240), -45, 45), dt, 10)
	b.speed = ahead
	b.turn = toward(b.turn, clamp(r.turn, -4, 4), dt, 5)
	local go, calm = b.go, alive * (1 - b.go) * (1 - busy) * (1 - math.max(kick, dizzy))
	-- standing still it looks about: a quick turn of the head, a long look
	if now > b.lookAt then
		b.lookAt, b.lookTo = now + 0.7 + 1.5 * math.random(), (math.random() * 2 - 1) * 15
		if calm > 0.8 and math.random() < 0.16 then b.shakeAt = now end
	end
	b.look = toward(b.look, b.lookTo * calm, dt, 12)
	local shake = now - b.shakeAt
	local breath = sin(now * 2.1 + r.seed)

	---- the weight of it all
	local to = body.to
	to.y = -0.42 * duck + 0.05 * breath * calm - 0.3 * down - 0.12 * clamp(abs(b.turn) / 3, 0, 1) * go - 0.5 * dizzy
	to.z = 0.9 * duck + 1 * up - 1.7 * down + 0.5 * dizzy * sin(now * 2.3)
	to.pitch = (clamp(b.pull * 0.12, -5, 5) + 15 * up - 3 * down - 5 * duck) * flat
	to.roll = (clamp(b.turn * pace * 0.16, -7, 7) + 8 * dizzy * sin(now * 5.3)) * flat + clamp(b.turn * 9, -20, 20) * ball
	to.bend = 0
	spring(body, dt, up > 0.01 and 13 or down > 0.01 and 34 or 15, 0.5)
	local q = body.at
	-- a ball hops over the ground and shivers before it lets go
	local bump = rolling and (t < wind and 0.06 * sin(now * 70) * b.back - 0.12 * smooth((t - 0.3) / 0.4) * b.back or 0.32 * abs(sin(b.wheel * 0.5)) * clamp(pace / 30, 0, 1)) or 0
	local lay = CFrame.new(0, b.rise * flat + hop + math.max(q.y, -0.55) * flat + bump - 0.42 * math.min(1, turned) * (1 - smooth(turned - 1)), q.z * flat + thrown + (rolling and t < wind and 0.5 * b.back or 0))
		* CFrame.fromEulerAnglesYXZ(rad(b.pitch * flat), 0, rad(180 * turned * b.side))
		* CFrame.fromEulerAnglesYXZ(rad(q.pitch), rad(0.6 * shaking(shake, 0)), rad(q.roll + shaking(shake, 0) + 13 * kick * sin(now * 6.1)))
	-- raised at the front, it stands on what is behind its middle
	local pose = CFrame.new(0, 2.75 * ball, 0) * lay * MIDDLE * CFrame.Angles(-b.wheel, 0, 0) * MIDDLE:Inverse()

	---- its back: each plate a little later than the one before
	for k, link in CHAIN do
		local joint, i = j[link[1]], link[2]
		if not joint then continue end
		local head = i < 0
		local curl = head and b.front or b.back
		local loose = 1 - curl
		local far = abs(i)
		local x, y, z = 0, 0, 0
		-- walking: a ripple down its back, and it winds a little from side to side
		x += 2.6 * go * sin(b.walk * 0.5 - i * 0.95) + 1.3 * calm * sin(now * 2.1 + r.seed - far * 0.7)
		y += 3.4 * go * sin(b.walk * 0.25 - i * 0.8) + 2.2 * calm * sin(now * 0.8 - i * 0.7)
		-- in a bend it lies along the curve, head first
		y += (head and 1 or -1) * clamp(b.turn, -3, 3) * (head and 5.5 or 4) * math.max(go, 0.4)
		if i == -3 then y += b.look x += 0.25 * abs(b.look) elseif i == -2 then y += 0.4 * b.look end
		-- the bash. Coming down, the blow runs through it to the tail
		if head then
			x += (far == 1 and 13 or far == 2 and 19 or 8) * up - (far == 1 and 3 or far == 2 and 7 or 4) * down
			x += 1.4 * up * sin(now * 38)
		else
			x += (far == 1 and -17 or far == 2 and 0 or 1) * up - (far == 1 and 1 or 3) * down
		end
		if wave > 0 and wave < 0.7 then
			local u = wave - (i + 3) * 0.035
			if u > 0 then x += (head and 1 or -1) * 9 * sin(u * 24) * exp(-8 * u) end
		end
		x += (head and 9 or 1) * duck
		-- clenched
		x -= (head and 1 or -1) * clamp(q.bend * 0.42, -4, 10)
		-- on its back it folds its ends up, and rocks
		x += (head and -1 or 1) * ((8 + 5 * sin(now * 7.3 + i)) * kick)
		y += 7 * kick * sin(now * 6.1 - i * 0.5) + (head and 5 or 3) * dizzy * sin(now * 3.1 - i * 0.6)
		if head then x -= 5 * dizzy + 2 * dizzy * sin(now * 4.4) end
		z += 0.5 * shaking(shake, i)
		joint.Transform = CFrame.fromEulerAnglesYXZ(rad((head and -45 or 45) * curl + x * loose), rad(y * loose), rad(z * loose))
	end

	---- its legs. One of a pair swings back on the ground while the other comes forward in the air, and that runs along it like a wave
	for k, i in LEGS do
		local joint = j["Legs" .. k]
		if not joint then continue end
		local loose = i < 0 and 1 - b.front or i > 0 and 1 - b.back or flat
		local a = b.walk - i * 1.15
		local lift = math.cos(a)
		local y, z, x, rise = STRIDE * go * sin(a), 6.5 * go * lift, 0, 0.24 * go * abs(lift)
		-- raised up, the front ones grab at the air
		local air = i < 0 and up or 0
		y += 17 * air * sin(now * 21 + i * 1.6)
		x += 18 * air + (i < 0 and -8 or 0) * down
		-- it braces: legs apart
		x += (i < 0 and 12 or -8) * duck
		-- in the air they run for nothing
		y += 25 * kick * sin(now * 23 + i * 1.9)
		x += 17 * kick * sin(now * 17 + i * 2.7)
		y += 4 * calm * math.max(0, sin(now * 1.1 + i * 2.2)) ^ 12 * sin(now * 25) -- a foot shifts
		-- its feet stay down while its body sinks and springs
		rise -= clamp(math.min(q.y, 0), -0.5, 0) * (1 - math.min(1, turned))
		joint.Transform = CFrame.new(0, rise * loose, 0) * CFrame.fromEulerAnglesYXZ(rad(x * loose), rad(y * loose), rad(z * loose))
	end

	-- whatever comes down first carries it: no head or tail in the ground while it curls up, strikes or lies on its back
	local up_ = 0
	if ball > 0.01 and ball < 0.995 or down > 0.01 or up > 0.01 or turned > 0.01 and turned < 1.99 then up_ = math.max(0, -0.15 - lowest(j, pose, -2.4 + b.rise)) end
	j.Body.Transform = CFrame.new(0, up_, 0) * pose

	---- its feelers tap about, whip back when it charges, and hang when it is dizzy
	if j.Feelers then
		local f = 9 * sin(now * 2.3 + r.seed) + 8 * math.max(0, sin(now * 1.3)) * sin(now * 19) - 9 * go + 30 * up - 24 * down + 26 * duck - 28 * dizzy + 12 * kick * sin(now * 15) - 1.5 * q.bend
		j.Feelers.Transform = CFrame.fromEulerAnglesYXZ(rad(-150 * b.front + clamp(f, -45, 42) * (1 - b.front)), rad((7 * sin(now * 1.7) + 0.5 * b.look) * (1 - b.front)), 0)
	end
end
return M
