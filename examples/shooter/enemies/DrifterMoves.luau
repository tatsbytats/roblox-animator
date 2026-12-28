-- SALTLINE DrifterMoves: how the Drifter moves on your screen.
-- step(r, dt): free roam's. hunt(r, dt): Lantern Hunt's drone. r is what SaltlineMobs keeps of each mob. Only the joints: its flight, speed, damage and
-- timing are the server's. Shot down it goes limp and crashes (Ragdolls).
local T = require(script.Parent:WaitForChild("MobTools"))
local M = {}
local bend, toward, smooth, point = T.bend, T.toward, T.smooth, T.point
local rad, sin, clamp = math.rad, math.sin, math.clamp
local footing, refresh = nil, function() end -- what its arms feel for, and a call to bring that up to date
function M.setup(lent) footing, refresh = lent.footing, lent.refresh or refresh end
local function weigh(s, goal, dt, pace) T.spring(s, goal, dt, pace, 1.25) end
-- Swings to and fro a while before it hangs still
local function dangle(s, goal, dt, pace) T.spring(s, goal, dt, pace, 0.62) end

-- It flies like the thing it is: a heavy shell under two fans. To go anywhere it has to tip over that way, to stop it rears up, and
-- in a bend it lies on its side. Its four arms hang from it as loose chains do: they trail, swing past and settle.
local FEEL = 11 -- studs an arm notices something beside it
local function feelers(r, dt, stab)
	-- one look at a time, all five of them ten times a second. On its way down it watches the ground all the time
	r.feelAt -= dt
	if footing and r.feelAt < 0 then
		r.feelAt = 0.02
		refresh()
		r.feeler = stab > 0.05 and 5 or r.feeler % 5 + 1
		local k, at = r.feeler, r.base.CFrame
		if k == 5 then
			local hit = workspace:Raycast(at.Position, Vector3.new(0, -13, 0), footing)
			r.below = hit and hit.Distance or 13
		else
			local out = at:VectorToWorldSpace(r.ways["Arm" .. k])
			local hit = workspace:Raycast(at.Position - Vector3.new(0, 1.5, 0), (out + Vector3.new(0, -0.35, 0)).Unit * FEEL, footing)
			r.limbs[k].close = hit and hit.Normal.Y < 0.7 and clamp((FEEL - hit.Distance) / 4.5, 0, 1) or 0
		end
	end
	r.low = toward(r.low, clamp((7.4 - r.below) / 2.6, 0, 1), dt, 12 + 14 * stab)
	local push = Vector3.zero
	for k, l in r.limbs do
		l.near = toward(l.near, l.close, dt, 7)
		push -= r.ways["Arm" .. k] * l.near
	end
	return push
end
-- up: it draws back for a swoop. stab: it is on its way down. d: how far it has fallen. n: stunned. All 0 to 1
-- set: it steadies itself to fire. vent: spent after a burst. pull: it tears itself up out of a swoop
local function fly(r, dt, up, stab, d, n, more)
	local set, vent, pull_ = more and more.set or 0, more and more.vent or 0, more and more.pull or 0
	local j, base = r.joints, r.base.CFrame
	if not r.limbs then
		r.hull = { at = { x = 0, z = 0, y = 0, side = 0, up = 0, back = 0 }, v = { x = 0, z = 0, y = 0, side = 0, up = 0, back = 0 } }
		r.pods = { at = { R = 0, L = 0, flap = 0 }, v = { R = 0, L = 0, flap = 0 } }
		r.wind, r.pull, r.yawed, r.looked, r.kicked, r.struck = Vector3.zero, Vector3.zero, 0, base.LookVector, 0, 0
		r.limbs, r.feeler, r.feelAt, r.below, r.low = {}, 0, 0, 13, 0
		for k = 1, 4 do r.limbs[k] = { at = { x = 0, y = 0, tx = 0, ty = 0 }, v = { x = 0, y = 0, tx = 0, ty = 0 }, near = 0, close = 0 } end
	end
	local hull, pods, live = r.hull, r.pods, 1 - math.max(d, n)
	local v = r.flow
	-- how it is being pulled along, and how quickly it turns (left is plus)
	local wind = base:VectorToWorldSpace(v)
	local pull = (wind - r.wind) / math.max(dt, 1 / 240)
	r.wind = wind
	if pull.Magnitude > 70 then pull = pull.Unit * 70 end
	r.pull = r.pull:Lerp(pull, 1 - math.exp(-9 * dt))
	local look = base:VectorToObjectSpace(r.looked)
	r.looked = base.LookVector
	r.yawed = toward(r.yawed, clamp(math.atan2(look.X, -look.Z) / math.max(dt, 1 / 240), -6, 6), dt, 7)
	local a, turn = base:VectorToObjectSpace(r.pull), r.yawed
	local push = feelers(r, dt, stab)

	---- shots and hits knock it about
	if r.kick > r.kicked + 0.08 then
		hull.v.back += 15 * r.kick
		hull.v.x += 230 * r.kick
		hull.v.z += (math.random() - 0.5) * 150 * r.kick
		hull.v.up += 2.5 * r.kick
	end
	if r.hurt > r.struck + 0.3 and live > 0.5 then
		local to = math.random() < 0.5 and -1 or 1
		hull.v.z += 130 * to
		hull.v.y += 90 * to
		hull.v.x += 60
		hull.v.up -= 5
		hull.v.side -= 4 * to
	end
	r.kicked, r.struck = r.kick, r.hurt

	---- the shell
	local t, calm = r.t, 1 - 0.6 * r.aim
	local wobble = live * calm
	local goalX = clamp(0.95 * v.Z + 0.5 * a.Z, -27, 25) * (1 - 0.7 * stab)
	local goalZ = clamp(-0.95 * v.X - 0.5 * a.X + 2.5 * turn * clamp(-v.Z / 10, 0, 1), -29, 29)
	weigh(hull, {
		x = (goalX - 13 * push.Z + 2.4 * sin(t * 1.3 + r.seed) * wobble) * (1 - d) + 31 * up - 27 * stab * (1 - 0.9 * r.low) + 34 * pull_ - 7 * set + 10 * vent + n * (9 * sin(t * 7.3) + 8),
		z = (goalZ + 13 * push.X + 2.8 * sin(t * 0.97 + 2 * r.seed) * wobble) * (1 - d) + n * (17 * sin(t * 5.7) + 14) + up * up * 2.6 * sin(t * 47),
		y = 3.5 * sin(t * 0.6 + r.seed) * wobble + (more and more.look or 0) + 20 * n * sin(t * 3.1),
		side = 1.1 * push.X + 0.22 * sin(t * 0.83 + r.seed) * wobble,
		up = 0.32 * sin(t * 1.55 + r.seed) * live - 0.014 * a.Y + 0.8 * r.low + 1.5 * up - 2.4 * n - 0.5 * set - 0.9 * vent + 0.3 * pull_,
		back = 1.1 * push.Z + 1.9 * up + 0.4 * set,
	}, dt, 7.5 + 3 * stab)
	local q = hull.at
	local tilt = CFrame.fromEulerAnglesYXZ(rad(q.x), rad(q.y), rad(q.z))
	return tilt, q, a, v, turn, live
end
-- Its arms. tilt: how the shell hangs. spread, hook: degrees each arm is held out and its claw bent in, on top of how it swings
local function chains(r, dt, tilt, spread, hook, slack)
	local shell = r.base.CFrame.Rotation * tilt
	-- which way is down for something that hangs from it: weight, less the pull it feels, less the wind
	local down = shell:VectorToObjectSpace(Vector3.new(0, -46, 0) - r.pull * 0.8 - r.wind * 1.05)
	for k, l in r.limbs do
		local arm, tip = r.joints["Arm" .. k], r.joints["Tip" .. k]
		if not arm then continue end
		local s = arm.C0:VectorToObjectSpace(down)
		local out, side = math.deg(math.atan2(s.Y, math.max(-s.Z, 8))), math.deg(math.atan2(-s.X, math.max(-s.Z, 8)))
		local sway = sin(r.t * 1.6 + k * 1.57 + r.seed)
		local low, near = r.low, l.near
		local x = clamp(out * slack + 3 * sway + spread[k] + 34 * low - 14 * near, -17, 78)
		local y = clamp(side * slack * 0.8, -30, 30)
		dangle(l, {
			x = x, y = y,
			-- the claw is heavier: it follows its arm late. Close to the ground it folds, like a leg that is about to touch down
			tx = clamp((out * 1.15 - l.at.x) * slack * 0.7 + 4 * sin(r.t * 1.6 + k * 1.57 + r.seed - 1) + hook[k] - 46 * low - 16 * near, -84, 40),
			ty = clamp((side - l.at.y) * slack * 0.5, -20, 20),
		}, dt, 8.6 + 0.5 * sin(k * 2.3) + 9 * r.fallen + 9 * (r.stab or 0))
		local q = l.at
		-- it stops at the shell: never through the core, never through its own arm
		bend(arm, clamp(q.x, -19, 84), clamp(q.y, -36, 36))
		if tip then bend(tip, clamp(q.tx, -92, clamp(30 - 0.3 * q.x, 0, 40)), clamp(q.ty, -26, 26)) end
	end
end
local function engines(r, dt, q, a, v, turn, live, d, n)
	local j = r.joints
	-- they swing where it wants to go, one against the other in a turn, and give under the load
	local go = clamp(0.8 * v.Z + 0.85 * a.Z - 0.35 * q.x, -38, 38)
	weigh(r.pods, {
		R = (go + clamp(9 * turn, -22, 22)) * live - 30 * d + 16 * n * sin(r.t * 9),
		L = (go - clamp(9 * turn, -22, 22)) * live + 12 * d - 16 * n * sin(r.t * 8),
		flap = clamp(0.35 * a.Y - 2 * r.hull.v.up * 0.25, -11, 11) * live - 17 * d - 9 * n,
	}, dt, 12)
	local p = r.pods.at
	bend(j.PodR, p.R, 0, p.flap)
	bend(j.PodL, p.L, 0, -p.flap)
	-- the fans work harder on the side that has to lift. Going down, one of them gives up first
	local work, roll = 1500 + 9 * a.Magnitude + 1900 * (r.effort or 0), 7 * q.z
	r.spin = (r.spin + dt * work) % 360
	local cough = n > 0.2 and (sin(r.t * 11) > 0.2 and 0.1 or 1) or 1 -- stunned, one of them stutters
	r.fanR = ((r.fanR or 0) + dt * math.max(120, work + roll) * cough * (1 - 0.6 * n) * (1 - d) ^ 3) % 360
	r.fanL = ((r.fanL or 0) + dt * math.max(120, work - roll) * (1 - 0.6 * n) * (1 - 0.92 * d)) % 360
	bend(j.FanR, 0, r.fanR)
	bend(j.FanL, 0, -r.fanL)
end
function M.hunt(r, dt) -- Lantern Hunt's drone
	local j = r.joints
	if not j.Body then return end
	local tilt, q, a, v, turn, live = fly(r, dt, 0, 0, 0, 0)
	j.Body.Transform = CFrame.new(q.side, q.up, q.back) * tilt
	engines(r, dt, q, a, v, turn, live, 0, 0)
	bend(j.Gun, -5 * r.aim + 11 * r.kick - 0.6 * q.x)
	local s, h = 20 * r.aim, -26 * r.aim
	chains(r, dt, tilt, { s, s, s, s }, { h, h, h, h }, 1 - 0.4 * r.aim)
end


function M.step(r, dt)
	local j, n = r.joints, r.stun
	if not j.Body or r.down then return end
	local now, t = r.t, r.t - r.actAt

	---- the swoop: it rears far back with all four arms thrown open, its fans screaming, then drops, turns over once on the way, and strikes
	---- with its front claws like a bird of prey. It tears itself up again with its whole belly to the air
	local dives = r.busy == "Swoop"
	local wind = r.mob.Attacks.Swoop.Wind
	local late = t >= wind
	r.up, r.stab = toward(r.up or 0, dives and not late and 1 or 0, dt, dives and late and 16 or 8), toward(r.stab or 0, dives and late and 1 or 0, dt, 14)
	local up, stab = r.up, r.stab
	if r.act == "Swoop" and late and r.rolled ~= r.actAt then
		r.rolled, r.rolledAt, r.rollWay = r.actAt, now, -(r.rollWay or 1)
	end
	if r.diving and not dives and late then r.leftAt = now end
	r.diving = dives
	local since = now - (r.leftAt or -9)
	local pull = since < 1.1 and smooth(since / 0.12) * (1 - smooth((since - 0.3) / 0.7)) * (1 - n) or 0
	local turnOver = r.rolledAt and now - r.rolledAt < 0.42 and 360 * smooth((now - r.rolledAt) / 0.4) * r.rollWay or 0

	---- the burst: it sinks onto its arms, nose down, and every round shoves it back. Then it blows off the heat
	local set, vent = 0, 0
	local a = r.mob.Attacks.Burst
	if r.act == "Burst" and n < 0.3 then
		local lasts = a.Wind + a.Shots * a.Every
		if r.busy == "Burst" then r.firedAt = nil elseif not r.firedAt then r.firedAt = now end
		set = r.busy == "Burst" and smooth(t / (a.Wind * 0.7)) * (1 - smooth((t - lasts) / 0.2)) or 0
		local after = r.firedAt and now - r.firedAt or t - lasts
		vent = t > a.Wind and smooth(after / 0.16) * (1 - smooth((after - 0.35) / 0.6)) or 0
	end
	r.set = toward(r.set or 0, set, dt, 14)
	r.effort = toward(r.effort or 0, math.max(up, 0.7 * pull, 0.35 * r.set), dt, 9)

	---- left alone it looks about: a quick turn, then it hangs there and stares
	local calm = (1 - math.max(r.track, r.aim, up, stab, pull, n)) * clamp(1 - r.flow.Magnitude / 6, 0, 1)
	if now > (r.lookAt or 0) then r.lookAt, r.lookTo = now + 1 + 1.6 * math.random(), (math.random() * 2 - 1) * 30 end
	r.look = toward(r.look or 0, r.lookTo * calm, dt, 7)

	local tilt, q, pulled, v, turn, live = fly(r, dt, up, stab, 0, n, { set = r.set, vent = vent, pull = pull, look = r.look })
	j.Body.Transform = CFrame.new(q.side, q.up + 1.1 * stab * (r.low or 0), q.back) -- its claws rake the ground, not dig into it
		 * tilt * CFrame.Angles(0, 0, rad(turnOver))
	engines(r, dt, q, pulled, v, turn, live, 0, n)

	-- the gun follows you on its own, jumps with each round and hangs down smoking after them
	local jump = r.kick
	point(r, "Gun", dt, r.track * (1 - stab) * (1 - n) * (1 - 0.85 * vent), { 75, 26, 80 }, -6 * r.aim - 30 * math.max(n, 0.9 * vent) + calm * 7 * sin(now * 1.9), 0.9 * r.look, 0.95 * jump)
	if j.Gun and jump > 0.05 then j.Gun.Transform *= CFrame.fromEulerAnglesYXZ(rad(5 * jump), rad(3 * jump * sin(now * 90)), rad(6 * jump * sin(now * 71))) end

	-- its arms: open wide to swoop, claws first to strike, snapped shut as it leaves; planted apart to fire; loose when stunned
	if stab > 0.6 then r.shut = 1 end
	r.shut = toward(r.shut or 0, stab > 0.2 and 1 or 0, dt, 3)
	local grab = r.shut * (1 - stab)
	local brace = 40 * r.set * (1 - up) * (1 - stab)
	local shake = 5 * up * up * sin(now * 43)
	local front, rear = 74 * up + 60 * stab + brace - 12 * grab - 6 * n + shake, 74 * up + 12 * stab + brace - 12 * grab - 6 * n - shake
	local claw, heel = -84 * up + 32 * stab - 40 * r.set * (1 - up) - 52 * grab, -84 * up - 30 * stab - 40 * r.set * (1 - up) - 52 * grab
	-- by itself it flexes a claw now and then
	local flex = {}
	for k = 1, 4 do flex[k] = -34 * calm * math.max(0, sin(now * 0.9 + k * 1.7 + r.seed)) ^ 10 end
	chains(r, dt, tilt, { front, rear, rear, front }, { claw + flex[1], heel + flex[2], heel + flex[3], claw + flex[4] }, (1 - 0.8 * up) * (1 - stab) * (1 - 0.6 * r.set))
end
return M
