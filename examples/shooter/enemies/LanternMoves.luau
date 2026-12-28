-- SALTLINE LanternMoves: how the Lantern moves on your screen.
-- step(r, dt): free roam's boss; r is what SaltlineMobs keeps of each mob. Only the joints: its flight, speed, damage and timing are the server's.
-- Shot down it fights for its height a moment, then the whole bell comes down (Ragdolls).
-- It is a jellyfish of iron. It swims: the arms close, the bell heaves itself up, then it opens and sinks. The six anchors hang from it as
-- chains do and follow everything late. All of it is slow to start and slow to stop.
local T = require(script.Parent:WaitForChild("MobTools"))
local M = {}
local bend, toward, smooth, point = T.bend, T.toward, T.smooth, T.point
local rad, sin, clamp = math.rad, math.sin, math.clamp
local puff = function(_, _) end
function M.setup(lent) puff = lent.puff or puff end
-- One stroke of the bell, 0 open to 1 shut: it closes quickly and opens slowly
local function stroke(p)
	p %= 1
	return p < 0.24 and smooth(p / 0.24) or 1 - smooth((p - 0.24) / 0.76)
end
function M.step(r, dt)
	local j, n = r.joints, r.stun
	if not j.Body or r.down then return end
	local base, now, t = r.base.CFrame, r.t, r.t - r.actAt
	if not r.limbs then
		r.hull = T.zero("x", "z", "y", "side", "up", "back")
		r.wind, r.pull, r.struck, r.beat, r.place = Vector3.zero, Vector3.zero, 0, r.seed / 6, base.Position
		r.speedY, r.guard, r.recoil, r.last_, r.limbs = 0, 0, { R = 0, L = 0 }, r.rounds or 0, {}
		for k = 1, 6 do r.limbs[k] = T.zero("x", "y", "mx", "tx", "ty") end
	end
	local hull, live = r.hull, 1 - n
	local v = r.flow
	local wind = base:VectorToWorldSpace(v)
	local pull = (wind - r.wind) / math.max(dt, 1 / 240)
	r.wind = wind
	if pull.Magnitude > 60 then pull = pull.Unit * 60 end
	r.pull = r.pull:Lerp(pull, 1 - math.exp(-7 * dt))
	local a = base:VectorToObjectSpace(r.pull)
	local fallY = (base.Position.Y - r.place.Y) / math.max(dt, 1 / 240)
	r.place = base.Position
	if math.abs(fallY) < 200 then r.speedY = toward(r.speedY, fallY, dt, 25) end

	---- the slam: all six anchors go up over the bell and hang there shaking, it drops like a stone with the chains streaming above it,
	---- and when the bell stops they come down round it. Then it has to tear them out of the ground again
	local dives, wound = r.busy == "Anchors", r.mob.Attacks.Anchors.Wind
	local late = t >= wound
	if dives and late and r.dropped ~= r.actAt then r.dropped, r.fell, r.landAt = r.actAt, false, nil end
	if dives and late and not r.landAt then
		if r.speedY < -14 then r.fell = true end
		if r.fell and r.speedY > -9 or t > wound + 1.05 then
			r.landAt = now
			hull.v.up -= 26
			hull.v.x -= 40
			for k = 1, 6 do r.limbs[k].v.x -= 520 end
			for k = 1, 6 do
				local way = r.ways["Arm" .. k]
				if way then puff(base * (way * 9 + Vector3.new(0, -10.5, 0)), 7) end
			end
		end
	end
	if r.diving and not dives and late then r.leftAt = now end
	r.diving = dives
	local up = toward(r.up or 0, dives and not late and live or 0, dt, dives and late and 14 or 4.2)
	local fall = toward(r.fall or 0, dives and late and not r.landAt and live or 0, dt, 16)
	local dug = toward(r.dug or 0, dives and r.landAt and live or 0, dt, dives and 22 or 3.2)
	r.up, r.fall, r.dug = up, fall, dug
	local since = now - (r.leftAt or -9)
	local tear = since < 1.6 and smooth(since / 0.25) * (1 - smooth((since - 0.7) / 0.9)) * live or 0

	---- the guns: it sinks behind them, spreads its arms out to brace, and they hammer in turn. Spent, everything drops
	local busy = r.busy
	local guns = busy == "Guns" and live or 0
	if busy == "Guns" then r.gunsAt = now end
	r.brace = toward(r.brace or 0, guns, dt, guns > 0 and 4 or 3)
	local after = now - (r.gunsAt or -9)
	local vent = guns == 0 and after < 1.6 and r.act == "Guns" and smooth(after / 0.25) * (1 - smooth((after - 0.6) / 1)) * live or 0
	local spool = busy == "Guns" and t < r.mob.Attacks.Guns.Wind and smooth(t / r.mob.Attacks.Guns.Wind) or 0
	local fired = (r.rounds or 0) - r.last_
	if fired > 0 then
		r.last_ = r.rounds
		local side = r.rounds % 2 == 0 and "R" or "L"
		r.recoil[side] = 1
		hull.v.back += 1.5
		hull.v.y += side == "R" and -9 or 9
		hull.v.x += 5
	end
	for side in r.recoil do r.recoil[side] *= math.exp(-15 * dt) end

	---- the charges: its arms swing wide open under it, and every one it drops kicks the bell up
	local drops = busy == "Charges" and live or 0
	r.open = toward(r.open or 0, drops, dt, drops > 0 and 4.5 or 2.6)
	if r.shell then
		r.shell = nil
		hull.v.up += 11
		hull.v.x += 26 * (math.random() - 0.5)
		hull.v.z += 40 * (math.random() - 0.5)
		for k = 1, 6 do r.limbs[k].v.x += 90 end
	end

	---- the beam: it rears back and draws its two front arms up before the eye, shaking harder and harder. The shot throws it back
	local charging = r.aiming and r.from == "Muzzle" and live or 0
	if charging > 0 and not r.chargeAt then r.chargeAt = now elseif charging == 0 then r.chargeAt = nil end
	r.charge = toward(r.charge or 0, charging, dt, charging > 0 and 3 or 9)
	local tense = r.chargeAt and clamp((now - r.chargeAt) / 1.8, 0, 1) ^ 2 or 0
	if r.kick > (r.kicked or 0) + 0.3 and r.kick > 0.8 and r.from == "Muzzle" and (r.shotAt or -9) < now - 0.3 then
		r.shotAt = now
		hull.v.back += 24
		hull.v.x += 95
		hull.v.up += 5
		for k = 1, 6 do r.limbs[k].v.x += 260 end
	end
	r.kicked = r.kick

	---- hits: something this heavy only shudders
	if r.hurt > r.struck + 0.3 and now - (r.struckAt or -9) > 0.3 then
		r.struckAt = now
		hull.v.z += 15 * (math.random() < 0.5 and -1 or 1)
		hull.v.x += 9
		hull.v.up -= 1.5
	end
	r.struck = r.hurt
	-- badly hurt it hangs to one side, and now and then its lift fails for a moment
	local model = r.base.Parent
	local health, full = model and model:GetAttribute("Health"), model and model:GetAttribute("MaxHealth")
	r.lame = toward(r.lame or 0, health and full and full > 0 and clamp((0.4 - health / full) / 0.25, 0, 1) or 0, dt, 1.5)
	local lame = r.lame
	if lame > 0.3 and now > (r.failAt or 0) then
		if r.failAt then
			hull.v.up -= 9
			hull.v.z += 22
		end
		r.failAt = now + 2.5 + 3 * math.random()
	end

	---- the bell
	local held = math.max(up, fall, dug, r.charge, 0.75 * r.brace)
	local swims = (1 - held) * (1 - 0.85 * n)
	r.beat += dt * (0.29 + 0.025 * math.min(v.Magnitude, 9)) * (1 + 0.9 * tear)
	local shut = stroke(r.beat)
	local shake = (up ^ 2 * 0.8 + tense * 0.7) * sin(now * 47) + 0.45 * spool * sin(now * 38)
	T.spring(hull, {
		x = clamp(0.8 * v.Z + 0.5 * a.Z, -10, 10) * (1 - fall) - 5 * r.brace + 5 * vent + 8 * up - 6 * dug + 9 * tear * sin(since * 9) + 9 * r.charge + 5 * n * sin(now * 1.9) - 5 * n + 1.3 * sin(now * 0.7 + r.seed) * swims,
		z = clamp(-0.8 * v.X - 0.5 * a.X, -10, 10) + 1.6 * sin(now * 0.53 + r.seed) * swims + 7 * n * sin(now * 1.4) + 6 * lame,
		y = 5 * sin(now * 0.31 + r.seed) * swims * (1 - r.track) + 7 * tear * sin(since * 7),
		side = 0.5 * sin(now * 0.4 + r.seed) * swims,
		up = (1.5 * shut - 0.7) * swims + 1.6 * up - 0.7 * r.brace - 0.7 * vent - 0.9 * dug + 0.8 * r.open - 2.2 * n - 0.6 * lame,
		back = 0.5 * r.brace + 1.1 * r.charge,
	}, dt, 5.2 + 6 * math.max(fall, dug), 1)
	local q = hull.at
	local tilt = CFrame.fromEulerAnglesYXZ(rad(q.x + shake), rad(q.y), rad(q.z + 0.7 * shake))
	j.Body.Transform = CFrame.new(q.side, q.up, q.back) * tilt

	---- the guns look at you on their own
	for _, side in { "R", "L" } do
		local s = side == "R" and 1 or -1
		point(r, "Gun" .. side, dt, r.track * (1 - n) * (1 - 0.8 * vent) * (1 - up), { 70, 20, 78 }, -6 * r.aim - 24 * math.max(n, vent) - 10 * up + 5 * sin(now * 0.8 + s) * (1 - r.track), 9 * sin(now * 0.5 + s) * s * (1 - r.track), 1.15 * r.recoil[side])
	end

	---- the arms. Which way is down for a chain that hangs from it: weight, less the pull it feels, less the wind
	local shell = base.Rotation * tilt
	local down = shell:VectorToObjectSpace(Vector3.new(0, -46, 0) - r.pull * 0.9 - r.wind * (1.9 - 0.7 * fall))
	local free = (1 - up) * (1 - 0.9 * dug) * (1 - 0.55 * r.brace)
	for k, l in r.limbs do
		local arm = j["Arm" .. k]
		if not arm then continue end
		local s = arm.C0:VectorToObjectSpace(down)
		local out = clamp(math.deg(math.atan2(s.Y, math.max(-s.Z, 8))), -60, 80)
		local side = clamp(math.deg(math.atan2(-s.X, math.max(-s.Z, 8))), -40, 40)
		local odd = sin(k * 2.1 + r.seed)
		local own = sin(now * (0.75 + 0.08 * k) + k * 1.05) -- each a little by itself
		-- the stroke runs down the arm: shoulder first, the anchor last
		local s1, s2, s3 = stroke(r.beat - 0.02), stroke(r.beat - 0.12), stroke(r.beat - 0.22)
		local front = (k == 5 or k == 6) and r.charge or 0 -- the two before its eye
		local flail = tear * 26 * math.max(0, sin(since * 8 + k * 1.05)) -- they come out of the ground one after the other
		T.spring(l, {
			x = (out * 0.8 + 3 * own) * free + (17 * (1 - s1) - 9) * swims + (86 + 5 * odd) * up + 64 * fall - 3 * dug + flail + (27 + 5 * odd) * r.brace - 12 * vent + (52 + 6 * odd) * r.open + 58 * front + 12 * (r.charge - front) - 6 * n + 3 * up * sin(now * 41 + k),
			y = side * 0.6 * free + (k == 5 and -12 or k == 6 and 12 or 0) * front,
			mx = (out * 0.45 + 4 * own) * free + (24 * (1 - s2) - 13) * swims + 34 * up + 34 * fall + 4 * dug - 24 * r.brace + 0.6 * flail - 16 * r.open - 34 * front - 7 * n + 9 * n * sin(now * 5 + k * 2),
			tx = (out * 0.35 - 4 * own) * free + (28 * (1 - s3) - 15) * swims + 26 * up + 22 * fall - 4 * dug - 22 * r.brace - 26 * r.open - 30 * front - 14 * vent - 9 * n,
			ty = side * 0.35 * free,
		}, dt, 4.6 + 0.35 * odd + 3 * up + 9 * fall + 12 * dug + 2 * r.open, 0.72)
		local w = l.at
		bend(arm, clamp(w.x, -16, 98), clamp(w.y, -32, 32))
		bend(j["Mid" .. k], clamp(w.mx, -48, 58))
		bend(j["Tip" .. k], clamp(w.tx, -52, 56), clamp(w.ty, -22, 22))
	end
end
return M
