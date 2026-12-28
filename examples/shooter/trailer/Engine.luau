-- TrailerFloor motion engine: two block R15s on one clock. Units are seconds and studs, y = 0 is the floor.
-- Body parts are keyed on their own tracks and pass THROUGH the keys (cubic, matched speed), so nothing stops
-- on a pose unless a key says so. Feet are locked to the floor, hands follow the rifles, and weight (lag of
-- chest, head and gun behind the hips, recoil, being hit) is simulated on top.
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local rad, deg, sin, cos, pi, clamp = math.rad, math.deg, math.sin, math.cos, math.pi, math.clamp
local ZERO, ID = Vector3.zero, CFrame.identity
local KNEE, SHIN, ANKLE = .8217, .9261, .252 -- block R15 bones; hips stand 2 studs up
local UPPER, FORE, PALM = .7284, .7595, .275
local HANDGRIP = CF(0, -.15, 0) * A(-pi / 2, 0, 0) -- RightGripAttachment
local FPS = 60

local E = {}
local function euler(yaw, pitch, roll) return A(0, rad(yaw or 0), 0) * A(rad(pitch or 0), 0, 0) * A(0, 0, rad(roll or 0)) end
E.euler = euler

---------------------------------------------------------------- tracks
local TRACKS = { "hip", "rot", "chest", "nod", "gaze", "gun", "LH", "LF", "RF" }
local K, gaits, hits = {}, { A = {}, B = {} }, {}
for _, who in { "A", "B" } do K[who] = {} for _, n in TRACKS do K[who][n] = {} end end
E.keys, E.hits = K, hits
-- One pose. flags in a value or in the pose: stop = come to rest here, snap = accelerate into it (a hit),
-- air = free fall from this key to the next one (hip only).
function E.key(who, t, p)
	for name, v in p do
		if type(v) ~= "table" then continue end
		v.t = t
		v.stop, v.snap = v.stop or p.stop, v.snap or p.snap
		table.insert(K[who][name], v)
	end
end
-- limit a slope so that a track never swings past a key
local function slope(d0, d1, h0, h1)
	if d0 * d1 <= 0 then return 0 end
	local m = (h1 * d0 + h0 * d1) / (h0 + h1)
	local lim = 2.6 * math.min(math.abs(d0), math.abs(d1))
	return clamp(m, -lim, lim)
end
local function herm(p, q, m, n, h, u)
	local u2, u3 = u * u, u * u * u
	return p * (2 * u3 - 3 * u2 + 1) + q * (3 * u2 - 2 * u3) + m * (h * (u3 - 2 * u2 + u)) + n * (h * (u3 - u2))
end
local function find(keys, t)
	local lo, hi = 1, #keys
	if t <= keys[1].t then return 0 end
	if t >= keys[hi].t then return hi end
	while hi - lo > 1 do
		local m = (lo + hi) // 2
		if keys[m].t <= t then lo = m else hi = m end
	end
	return lo
end
local GRAVITY = 52
local function prepare(keys, n)
	table.sort(keys, function(a, b) return a.t < b.t end)
	for i, k in keys do
		k.i, k.o = {}, {}
		for c = 1, n do
			k[c] = k[c] or 0
		end
	end
	for i, k in keys do
		local a, b = keys[i - 1], keys[i + 1]
		for c = 1, n do
			local d0 = a and (k[c] - a[c]) / (k.t - a.t) or 0
			local d1 = b and (b[c] - k[c]) / (b.t - k.t) or 0
			local m = if a and b then slope(d0, d1, k.t - a.t, b.t - k.t) else 0
			if k.stop then m = 0 end
			k.i[c], k.o[c] = m, m
			if k.snap then k.i[c], k.o[c] = 2.1 * d0, .25 * d1 end
		end
	end
	for i, k in keys do
		local b = keys[i + 1]
		if k.air and b then
			local h = b.t - k.t
			local d = (b[2] - k[2]) / h
			k.o[2], b.i[2] = d + GRAVITY * h / 2, d - GRAVITY * h / 2
		end
	end
end
local function sample(keys, t, n)
	local r = table.create(n, 0)
	if #keys == 0 then return r end
	local i = find(keys, t)
	if i == 0 or i == #keys then
		local k = keys[math.max(i, 1)]
		for c = 1, n do r[c] = k[c] end
		return r
	end
	local a, b = keys[i], keys[i + 1]
	local h = b.t - a.t
	local u = (t - a.t) / h
	for c = 1, n do r[c] = herm(a[c], b[c], a.o[c], b.i[c], h, u) end
	return r
end

-- limb and gun tracks: every key lives in its own space, so evaluate the neighbours where they are right now
local function vslope(p0, p1, p2, h0, h1)
	local d0, d1 = (p1 - p0) / h0, (p2 - p1) / h1
	return V(slope(d0.X, d1.X, h0, h1), slope(d0.Y, d1.Y, h0, h1), slope(d0.Z, d1.Z, h0, h1))
end
local function spatial(keys, t, place)
	local i = find(keys, t)
	if i == 0 or i == #keys then
		local k = keys[math.max(i, 1)]
		return place(k), k, k, 0
	end
	local a, b = keys[i], keys[i + 1]
	local h = b.t - a.t
	local u = (t - a.t) / h
	local p, q = place(a), place(b)
	local m, n = ZERO, ZERO
	if keys[i - 1] and not a.stop then
		if a.snap then m = (q - p) / h * .25 else m = vslope(place(keys[i - 1]), p, q, a.t - keys[i - 1].t, h) end
	end
	if b.snap then n = (q - p) / h * 2.1
	elseif keys[i + 2] and not b.stop then n = vslope(p, q, place(keys[i + 2]), h, keys[i + 2].t - b.t) end
	local s = if b.snap then u * u * (1.1 - .1 * u) else u * u * (3 - 2 * u)
	return herm(p, q, m, n, h, u), a, b, s
end
local function log(cf)
	local axis, angle = cf:ToAxisAngle()
	return axis * angle
end
local function exp(v)
	return if v.Magnitude < 1e-6 then ID else CFrame.fromAxisAngle(v.Unit, v.Magnitude)
end
local function spin(keys, t, place) -- same idea for the gun's rotation, in the tangent space of the earlier key
	local i = find(keys, t)
	if i == 0 or i == #keys then return place(keys[math.max(i, 1)]).Rotation end
	local a, b = keys[i], keys[i + 1]
	local h = b.t - a.t
	local base = place(a).Rotation
	local inv = base:Inverse()
	local q = log(inv * place(b).Rotation)
	local m, n = ZERO, ZERO
	if keys[i - 1] and not a.stop then
		if a.snap then m = q / h * .25 else m = vslope(log(inv * place(keys[i - 1]).Rotation), ZERO, q, a.t - keys[i - 1].t, h) end
	end
	if b.snap then n = q / h * 2.1
	elseif keys[i + 2] and not b.stop then n = vslope(ZERO, q, log(inv * place(keys[i + 2]).Rotation), h, keys[i + 2].t - b.t) end
	return base * exp(herm(ZERO, q, m, n, h, (t - a.t) / h))
end

---------------------------------------------------------------- feet
local function hipAt(who, t)
	local h = sample(K[who].hip, t, 3)
	return V(h[1], h[2], h[3])
end
local SIDE = { LF = -1, RF = 1 }
local OTHER = { LF = "RF", RF = "LF", A = "B", B = "A" }
-- planted foot: heel first, flat, then peel off over the toe
local function plant(who, foot, t0, t1, x, z, yaw, heel, toe)
	local d = t1 - t0
	for _, k in { { t0, heel or 8 }, { t0 + math.min(.07, d * .25), 0 }, { t1 - math.min(.12, d * .4), 0 }, { t1, toe or -28 } } do
		table.insert(K[who][foot], { "f", x, z, yaw = yaw, toe = k[2], t = k[1] })
	end
end
-- hand-placed footwork: {t0, t1, x, z, yaw, drag = true}. The swings between the plants are added here.
function E.steps(who, foot, list)
	for i, p in list do
		plant(who, foot, p[1], p[2], p[3], p[4], p[5], p.heel, if p.drag then 0 else p.toe)
		local q = list[i + 1]
		if q and q[1] - p[2] > .04 and not p.free then
			local a, b = V(p[3], 0, p[4]), V(q[3], 0, q[4])
			local lift = if p.drag then .02 else .22 + .1 * (b - a).Magnitude
			local m = a:Lerp(b, .5)
			table.insert(K[who][foot], { "w", m.X, ANKLE + lift, m.Z, yaw = (p[5] + q[5]) / 2, toe = if p.drag then 0 else -14, t = (p[2] + q[1]) / 2 })
		end
	end
end
-- walking and running: feet land where the hips will be, timed by the cadence, whichever way the body faces
function E.gait(who, t0, t1, o) table.insert(gaits[who], { t0 = t0, t1 = t1, step = o.step, run = o.run or 0, first = o.first or "RF", width = o.width or .42, amp = o.amp or 1 }) end
local function buildGait(who, g)
	local n = math.max(1, math.round((g.t1 - g.t0) / g.step))
	local step = (g.t1 - g.t0) / n
	g.step = step
	local contact = step * (if g.run > .5 then .66 else 1.22)
	local foot, last = g.first, {}
	for i = 0, n do
		local land = g.t0 + i * step
		local lift = land + contact
		local mid = land + contact * .5
		local p = hipAt(who, mid)
		local yaw = sample(K[who].rot, mid, 3)[1]
		local side = SIDE[foot]
		local at = p + A(0, rad(yaw), 0) * V(side * g.width, 0, 0)
		if last[foot] then
			local from = last[foot]
			local d = land - from.t
			if g.run > .5 then
				for _, k in { { .3, 1.12, -.95, -58 }, { .62, 1.12, .5, -30 }, { .87, .62, 1.05, -8 } } do
					table.insert(K[who][foot], { "h", side * .3, k[2], k[3], toe = k[4], t = from.t + d * k[1] })
				end
			else
				local a, b = from.p, V(at.X, 0, at.Z)
				local reach = clamp((b - a).Magnitude * .1, .08, .4)
				for _, k in { { .36, .3, .3 + reach, -32 }, { .74, .76, .16 + reach * .5, 6 } } do
					local m = a:Lerp(b, k[2])
					table.insert(K[who][foot], { "w", m.X, ANKLE + k[3], m.Z, yaw = yaw, toe = k[4], t = from.t + d * k[1] })
				end
			end
		end
		plant(who, foot, land, lift, at.X, at.Z, yaw + side * -7, if g.run > .5 then 4 else 13, if g.run > .5 then -42 else -30)
		last[foot] = { t = lift, p = V(at.X, 0, at.Z) }
		foot = OTHER[foot]
	end
end
-- hips and shoulders answer the legs: down on the landing, up in the push, shoulders against the hips
local function sway(who, t)
	local y, yaw, roll, w = 0, 0, 0, 0
	for _, g in gaits[who] do
		local f = clamp((t - g.t0 + .1) / .22, 0, 1) * clamp((g.t1 + .12 - t) / .22, 0, 1) * g.amp
		if f > 0 then
			local phase = (t - g.t0) / g.step -- whole numbers are landings
			local s = SIDE[g.first]
			y -= f * (.045 + .1 * g.run) * cos(2 * pi * (phase - .28))
			local c = cos(pi * phase) * s -- +1 while the right leg is the front one
			yaw += f * c * (5 + 8 * g.run)
			roll += f * sin(pi * phase) * s * (1.6 + 1.8 * g.run)
			w = math.max(w, f)
		end
	end
	return y, yaw, roll, w
end

---------------------------------------------------------------- bones
local function frame(y, x)
	x = (x - y * x:Dot(y)).Unit
	return CFrame.fromMatrix(ZERO, x, y, x:Cross(y))
end
local function limb(from, to, a, b, sign, pole)
	local d = to - from
	local len = math.max(d.Magnitude, .001)
	local flat = a.Y * a.Y + b.Y * b.Y
	local angle = math.acos(clamp((len * len - a.X * a.X - flat) / (2 * a.Y * b.Y), -.88, .9995))
	local over = len - math.sqrt(a.X * a.X + flat + 2 * a.Y * b.Y * .9995)
	d = d.Unit
	angle *= sign
	local v = a + A(angle, 0, 0) * b
	local hinge = if sign > 0 then pole:Cross(d) else d:Cross(pole)
	if hinge.Magnitude < 1e-3 then hinge = V(1, 0, 0) end
	local upper = frame(d, hinge.Unit) * frame(v.Unit, V(1, 0, 0)):Inverse()
	return upper, upper * A(angle, 0, 0), over
end

---------------------------------------------------------------- weight: damped springs on chest, head and gun
local function spring() return { p = ZERO, v = ZERO } end
local function pull(s, goal, w, z, dt)
	s.v += (w * w * (goal - s.p) - 2 * z * w * s.v) * dt
	s.p += s.v * dt
end
local function limit(v, m) return if v.Magnitude > m then v.Unit * m else v end
-- a blow or a kick of the rifle. chest/head = degrees {pitch, yaw, roll}, gun = studs {x, y, back}
function E.hit(who, t, v) table.insert(hits, { who = who, t = t, chest = v.chest, head = v.head, gun = v.gun, tilt = v.tilt }) end

local effort = { A = function() return .5 end, B = function() return .5 end }
E.effort = effort
local AIM = { "oc", 0, .1, 0 }
local HOLD = { "g", -.23, -.02, .89 }
local GAZE = { "oh", 0, 0, 0 }

function E.bake(length)
	for _, who in { "A", "B" } do
		local k = K[who]
		prepare(k.hip, 3) prepare(k.rot, 3) prepare(k.chest, 3)
		if #k.nod == 0 then k.nod[1] = { 0, 0, 0, 1, t = 0 } end
		for _, n in k.nod do n[4] = n[4] or 1 end
		prepare(k.nod, 4)
		for _, g in gaits[who] do buildGait(who, g) end
		if #k.LH == 0 then k.LH[1] = { "g", -.23, -.02, .89, t = 0 } end
		if #k.gaze == 0 then k.gaze[1] = { "oh", 0, 0, 0, t = 0 } end
		for _, n in { "gaze", "gun", "LH", "LF", "RF" } do table.sort(k[n], function(a, b) return a.t < b.t end) end
	end
	table.sort(hits, function(a, b) return a.t < b.t end)
	local soft = {}
	for _, who in { "A", "B" } do soft[who] = { chest = spring(), head = spring(), gun = spring(), tilt = spring(), look = V(0, 0, 0), next = 1 } end
	local frames, report = {}, { over = {} }
	local dt = 1 / FPS
	for f = 0, math.ceil(length * FPS) do
		local t = f / FPS
		local S = {}
		-- bodies
		for _, who in { "A", "B" } do
			local k, s = K[who], soft[who]
			local hip = hipAt(who, t)
			local acc = (hipAt(who, t + .035) - 2 * hip + hipAt(who, t - .035)) / (.035 * .035)
			local r = sample(k.rot, t, 3)
			local bob, syaw, sroll = sway(who, t)
			local push = euler(r[1]):Inverse() * acc
			local lag = limit(V(-push.Z * .05 - math.max(push.Y, 0) * .05, 0, push.X * .05), 11)
			for _ = 1, 2 do
				pull(s.chest, lag, 15, .5, dt / 2)
				pull(s.head, lag * .8, 19, .42, dt / 2)
				pull(s.gun, limit(-push * .0011, .13), 21, .45, dt / 2)
				pull(s.tilt, ZERO, 24, .55, dt / 2)
			end
			for _, h in hits do
				if h.who == who and h.t > t - dt and h.t <= t then
					if h.chest then s.chest.v += h.chest * 15 * 1.7 end
					if h.head then s.head.v += h.head * 19 * 1.6 end
					if h.gun then s.gun.v += h.gun * 21 * 1.6 end
					if h.tilt then s.tilt.v += h.tilt * 24 * 1.8 end
				end
			end
			local pelvis = CF(hip + V(0, bob, 0)) * euler(r[1] + syaw, r[2], r[3] + sroll)
			local c = sample(k.chest, t - .025, 3)
			local e = effort[who](t)
			local breath = sin(t * (3.6 + 3.4 * e)) * (.7 + 1.5 * e)
			local q = s.chest.p
			local chest = pelvis * CF(0, .4, 0) * euler(c[2] - syaw * 1.75 + q.Y, c[1] + breath + q.X, c[3] - sroll * 1.5 + q.Z) * CF(0, .8, 0)
			S[who] = { t = t, yaw = r[1], hip = hip, pelvis = pelvis, chest = chest, neck = chest * CF(0, .8, 0), e = e, breath = breath }
			S[who].head = S[who].neck * CF(0, .586, 0)
		end
		local function space(who, k)
			local me, op, n = S[who], S[OTHER[who]], k[1]
			if n == "c" then return me.chest elseif n == "p" then return me.pelvis
			elseif n == "h" then return CF(me.hip.X, 0, me.hip.Z) * A(0, rad(me.yaw), 0)
			elseif n == "g" then return me.gun or me.chest elseif n == "G" then return op.gun or op.chest
			elseif n == "oc" then return op.chest elseif n == "op" then return op.pelvis elseif n == "oh" then return op.head end
			return ID
		end
		local function point(who, k)
			if k[1] == "w" then return V(k[2], k[3], k[4]) end
			if k[1] == "f" then
				local p = rad(k.toe or 0)
				local edge = V(0, 0, if p < 0 then -.5 else .5)
				return V(k[2], 0, k[3]) + A(0, rad(k.yaw or 0), 0) * (edge + A(p, 0, 0) * (V(0, ANKLE, 0) - edge))
			end
			return space(who, k) * V(k[2], k[3], -k[4])
		end
		-- heads: eyes first, the neck eased behind them
		for _, who in { "A", "B" } do
			local me, s = S[who], soft[who]
			local n = sample(K[who].nod, t, 4)
			local target = spatial(K[who].gaze, t + .05, function(k) return point(who, k) end)
			local d = me.neck:PointToObjectSpace(target) - V(0, .5, 0)
			local yaw = deg(math.atan2(-d.X, -d.Z))
			local pitch = deg(math.atan2(d.Y, math.max(.5, V(d.X, 0, d.Z).Magnitude)))
			local w = n[4] * clamp((165 - math.abs(yaw)) / 50, 0, 1)
			local want = V(clamp(pitch, -42, 48) * w + n[1], clamp(yaw, -68, 68) * w + n[2], n[3])
			s.look = if f == 0 then want else s.look + (want - s.look) * (1 - math.exp(-17 * dt))
			local q = s.look + s.head.p
			me.head = me.neck * euler(q.Y, q.X - me.breath * .5, q.Z) * CF(0, .586, 0)
		end
		-- rifles and the hand that owns them
		for _, who in { "A", "B" } do
			local me, s = S[who], soft[who]
			local function hold(k)
				if k[1] == "a" then
					local from = me.chest * V(k[2], k[3], -k[4])
					local to = point(who, k.at or AIM) - V(0, .5, 0)
					return CFrame.lookAt(from, to) * euler(k[6], k[5], k[7])
				end
				local b = if k[1] == "w" then CF(k[2], k[3], k[4]) else space(who, k) * CF(k[2], k[3], -k[4])
				return b * euler(k[6], k[5], k[7])
			end
			local at = spatial(K[who].gun, t - .015, function(k) return hold(k).Position end)
			local turn = spin(K[who].gun, t - .015, hold)
			local g, q = s.gun.p, s.tilt.p
			local gun = CF(at + me.chest.Rotation * V(g.X, g.Y, 0) - turn.LookVector * g.Z) * turn * euler(q.Y, q.X, q.Z)
			-- a five stud rifle would stab the floor in every low pose: tip the muzzle up just enough
			local look, floorAt = gun.LookVector, (.2 - gun.Y) / 3.95
			if look.Y < floorAt and floorAt < .9 then
				local flat = V(look.X, 0, look.Z)
				if flat.Magnitude > .05 then
					local up = math.asin(clamp(floorAt, -.98, .98)) - math.asin(clamp(look.Y, -1, 1))
					gun = CF(gun.Position) * CFrame.fromAxisAngle(flat.Unit:Cross(V(0, 1, 0)), up) * gun.Rotation
				end
			end
			local hand = gun * HANDGRIP:Inverse()
			local shoulder = me.chest * V(1, .563, 0)
			local up, low, over = limb(shoulder, hand * V(0, .125, 0), V(.5, -UPPER, 0), V(0, -FORE, 0), 1, me.chest:VectorToWorldSpace(V(.8, -1, .3)))
			local elbow = shoulder + up * V(.5, -UPPER, 0)
			local wrist = elbow + low * V(0, -FORE, 0)
			me.RightUpperArm, me.RightLowerArm = CF(shoulder) * up * CF(.5, -.3943, 0), CF(elbow) * low * CF(0, -.2586, 0)
			me.RightHand = CF(wrist) * hand.Rotation * CF(0, -.125, 0)
			me.gun = me.RightHand * HANDGRIP
			if over > .12 then table.insert(report.over, string.format("%.2f %s.gun +%.2f", t, who, over)) end
		end
		-- the free hand and the legs
		for _, who in { "A", "B" } do
			local me, k = S[who], K[who]
			local place = function(key) return point(who, key) end
			local tip, a, b, u = spatial(k.LH, t, place)
			local rest = V(-.6, -1, .25)
			local pole = me.chest:VectorToWorldSpace((a.pole or rest):Lerp(b.pole or rest, u))
			local shoulder = me.chest * V(-1, .563, 0)
			local up, low, over = limb(shoulder, tip, V(-.5, -UPPER, 0), V(0, -FORE - PALM, 0), 1, pole)
			local elbow = shoulder + up * V(-.5, -UPPER, 0)
			me.LeftUpperArm, me.LeftLowerArm = CF(shoulder) * up * CF(-.5, -.3943, 0), CF(elbow) * low * CF(0, -.2586, 0)
			me.LeftHand = CF(elbow) * low * CF(0, -FORE - .125, 0)
			if over > .25 then table.insert(report.over, string.format("%.2f %s.LH +%.2f", t, who, over)) end
			for foot, side in SIDE do
				local ankle, p, q, w = spatial(k[foot], t, place)
				local function knee(key)
					if key.pole then return me.pelvis:VectorToWorldSpace(key.pole) end
					if key[1] == "f" or key[1] == "w" then return A(0, rad((key.yaw or me.yaw) * .5 + me.yaw * .5), 0) * V(side * .16, .3, -1) end
					return me.pelvis:VectorToWorldSpace(V(side * .14, .25, -1))
				end
				local bend = knee(p):Lerp(knee(q), w)
				local hip = me.pelvis * V(side * .5, 0, 0)
				local lift = 0
				local thigh, shin, far = limb(hip, ankle, V(0, -KNEE, 0), V(0, -SHIN, 0), -1, bend)
				for _ = 1, 3 do -- the square shin rolls up on its edge instead of sinking into the floor
					local need = .05 * math.abs(shin.YVector.Y) + .42 * (math.abs(shin.ZVector.Y) + math.abs(shin.XVector.Y))
					if ankle.Y >= need then break end
					lift = need - ankle.Y
					ankle = V(ankle.X, need, ankle.Z)
					thigh, shin, far = limb(hip, ankle, V(0, -KNEE, 0), V(0, -SHIN, 0), -1, bend)
				end
				if far > .15 then table.insert(report.over, string.format("%.2f %s.%s +%.2f", t, who, foot, far)) end
				local kneeAt = hip + thigh * V(0, -KNEE, 0)
				local function sole(key)
					if key[1] == "f" or key[1] == "w" then return A(0, rad(key.yaw or me.yaw), 0) * A(rad((key.toe or 0) - 55 * lift), 0, 0) end
					return shin * A(rad(key.toe or -18), 0, 0)
				end
				local n = if side < 0 then "Left" else "Right"
				me[n .. "UpperLeg"], me[n .. "LowerLeg"] = CF(hip) * thigh * CF(0, -.4208, 0), CF(kneeAt) * shin * CF(0, -.379, 0)
				me[n .. "Foot"] = CF(kneeAt + shin * V(0, -SHIN, 0)) * sole(p):Lerp(sole(q), w) * CF(0, -.1019, 0)
			end
			me.LowerTorso, me.UpperTorso, me.Head = me.pelvis * CF(0, .2, 0), me.chest, me.head
		end
		frames[f] = S
	end
	E.frames, E.report = frames, report
	return frames
end

E.PARENT = {
	UpperTorso = "LowerTorso", Head = "UpperTorso", LeftUpperArm = "UpperTorso", LeftLowerArm = "LeftUpperArm", LeftHand = "LeftLowerArm",
	RightUpperArm = "UpperTorso", RightLowerArm = "RightUpperArm", RightHand = "RightLowerArm", LeftUpperLeg = "LowerTorso", LeftLowerLeg = "LeftUpperLeg",
	LeftFoot = "LeftLowerLeg", RightUpperLeg = "LowerTorso", RightLowerLeg = "RightUpperLeg", RightFoot = "RightLowerLeg",
}
-- root and joint rotations for one fighter at any time, blended between baked frames
function E.pose(who, t)
	local f = clamp(t * FPS, 0, #E.frames - .001)
	local i = math.floor(f)
	local a, b, u = E.frames[i][who], E.frames[i + 1][who], f - i
	local joints = {}
	for part, parent in E.PARENT do
		joints[part] = (a[parent].Rotation:Inverse() * a[part].Rotation):Lerp(b[parent].Rotation:Inverse() * b[part].Rotation, u)
	end
	return a.pelvis:Lerp(b.pelvis, u) * CF(0, 1, 0), joints
end
return E
