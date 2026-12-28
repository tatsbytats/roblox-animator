-- One-sided beatdown: A dashes in and out and takes B apart. Pose-to-pose on one timeline, body movement only.
-- Run in Studio's Command Bar (Edit). It builds Workspace.BeatdownScene with two new rigs, their clips and playback.
-- Re-running replaces only what this script made, and keeps clips you edited and saved yourself.
--
-- Stage: s = position along the fight line (A starts at -9 facing +s, B at +5 facing -s),
--        y = height, x = the fighter's own right.
-- body  {t, s, y, pitch, yaw, roll, ease}  y = hip height change, pitch - = lean at the opponent,
--                                          yaw + = right side forward
-- chest {t, pitch, yaw, roll, ease}        on top of the body
-- side {t, x} sideways off the line | turn {t, yaw} which way "forward" is | spin {t, yaw, pitch} full spins and flips
-- twist {t, yaw, lunge, roll, ease}     whole-body punch power, added to body
-- head  {t, look, pitch, yaw, roll, ease}  look 1 = eyes on the opponent
-- limbs {t, target, ease, pole}            target spaces: c chest | p hips | g ground | w stage | o opponent
-- ease (arriving at the key): i speeds up into it (hits), o shoots out and settles, s smooth, l even, h hold then switch
local FPS, T = 30, 11
local rad, pi = math.rad, math.pi
local V = Vector3.new
local function R(x, y, z) return CFrame.Angles(0, 0, rad(z or 0)) * CFrame.Angles(0, rad(y or 0), 0) * CFrame.Angles(rad(x or 0), 0, 0) end
local function lean(x, y, z) return CFrame.Angles(rad(x), 0, 0) * CFrame.Angles(0, 0, rad(z or 0)) * CFrame.Angles(0, rad(y), 0) end

---------------------------------------------------------------- tracks
local EASE = {
	i = function(s) return s*s end,
	o = function(s) return 1 - (1 - s)^2.6 end,
	s = function(s) return s*s*(3 - 2*s) end,
	l = function(s) return s end,
	h = function() return 0 end,
}
local function finish(keys)
	for _, k in keys do k[1] = math.round(k[1] * FPS) / FPS end
	table.sort(keys, function(a, b) return a[1] < b[1] end)
	return keys
end
-- the two keys around t and the eased blend between them
local function span(keys, t, easeAt)
	local n = #keys
	if t <= keys[1][1] then return keys[1], keys[1], 0 end
	for i = 2, n do
		if t < keys[i][1] then
			local a, b = keys[i-1], keys[i]
			return a, b, EASE[b[easeAt] or "s"]((t - a[1]) / (b[1] - a[1]))
		end
	end
	return keys[n], keys[n], 0
end
local function num(keys, t, count)
	local a, b, s = span(keys, t, count + 2)
	local r = {}
	for i = 1, count do local p, q = a[i+1] or 0, b[i+1] or 0 r[i] = p + (q - p) * s end
	return r
end

---------------------------------------------------------------- body
local HIP, KNEE, SHIN, ANKLE = 2.0, 0.8217, 0.9261, 0.252
local SHOULDER_OUT, UPPER, FORE = 0.5, 0.7284, 1.0345 -- FORE runs elbow to knuckles
local SPINE = { A = { face = CFrame.identity, home = -9 }, B = { face = CFrame.Angles(0, pi, 0), home = 5 } }
local F = { A = {}, B = {} } -- filled by the choreography

local function heading(who, t) return SPINE[who].face * CFrame.Angles(0, rad(num(F[who].turn, t, 1)[1]), 0) end
local function body(who, t)
	local f, face = F[who], heading(who, t)
	local b = num(f.body, t, 5)
	local w = num(f.twist, t, 3)
	local sp = num(f.spin, t, 2)
	local pivot = CFrame.new(V(num(f.side, t, 1)[1], HIP + b[2], -b[1]) + face.LookVector * w[2]) * face * lean(b[3] + sp[2], b[4] + w[1] + sp[1], b[5] + w[3])
	local c = num(f.chest, t - 1/60, 3)
	local chest = pivot * CFrame.new(0, 0.4, 0) * R(c[1], c[2], c[3]) * CFrame.new(0, 0.8, 0)
	return pivot, chest, chest * CFrame.new(0, 0.8, 0)
end

local function twoBone(from, to, a, b, hinge) -- a, b = local bone vectors, hinge = wanted world X axis
	local d = to - from
	local len = d.Magnitude
	local flat = a.Y * a.Y + b.Y * b.Y
	local cosine = (len*len - a.X*a.X - flat) / (2 * a.Y * b.Y)
	local angle = math.acos(math.clamp(cosine, -0.9, 0.9995))
	local reach = math.sqrt(a.X*a.X + flat + 2*a.Y*b.Y*0.9995)
	return d.Unit, angle, len - reach
end
local function frame(y, x)
	x = (x - y * x:Dot(y)).Unit
	return CFrame.fromMatrix(Vector3.zero, x, y, x:Cross(y))
end
local function limb(from, to, a, b, sign, pole)
	local d, angle, over = twoBone(from, to, a, b)
	angle *= sign
	local v = a + CFrame.Angles(angle, 0, 0) * b
	local hinge = if sign > 0 then pole:Cross(d) else d:Cross(pole)
	if hinge.Magnitude < 1e-3 then hinge = V(1, 0, 0) end
	local upper = frame(d, hinge.Unit) * frame(v.Unit, V(1, 0, 0)):Inverse()
	return upper, upper * CFrame.Angles(angle, 0, 0), over
end

local over = {}
local function solve(who, t)
	local f, face = F[who], heading(who, t)
	local other = if who == "A" then "B" else "A"
	local pivot, chest, neck = body(who, t)
	local opivot, ochest, oneck = body(other, t)
	local function place(target)
		local k = target[1]
		if k == "c" then return chest * V(target[2], target[3], -target[4]) end
		if k == "p" then return pivot * V(target[2], target[3], -target[4]) end
		if k == "g" then return V(0, target.y or ANKLE, -target[2]) + face * V(target[3], 0, 0) end
		if k == "w" then return V(0, target[3], -target[2]) + face * V(target[4], 0, 0) end
		local base = if k == "oH" then oneck * V(0, 0.586, 0) elseif k == "oC" then ochest.Position else opivot.Position
		return base + face * V(target[2], target[3], -target[4])
	end
	local w = { LowerTorso = pivot * CFrame.new(0, 0.2, 0), UpperTorso = chest }
	-- head
	local h = num(f.head, t - 1/30, 4)
	local look = (neck:PointToObjectSpace(oneck * V(0, 0.4, 0)) - V(0, 0.5, 0)).Unit
	local yaw = math.clamp(math.deg(math.atan2(-look.X, -look.Z)), -65, 65)
	local pitch = math.clamp(math.deg(math.asin(look.Y)), -40, 55)
	w.Head = neck * R(pitch * h[1] + h[2], yaw * h[1] + h[3], h[4]) * CFrame.new(0, 0.586, 0)
	-- arms
	for side, name in { [-1] = "Left", [1] = "Right" } do
		local a, b, s = span(f[name .. "Hand"], t, 3)
		local tip = place(a[2]):Lerp(place(b[2]), s)
		local rest = V(side * 0.55, -1, 0.35)
		local pole = chest:VectorToWorldSpace((a[4] or rest):Lerp(b[4] or rest, s))
		local shoulder = chest * V(side, 0.563, 0)
		local up, low, o = limb(shoulder, tip, V(side * SHOULDER_OUT, -UPPER, 0), V(0, -FORE, 0), 1, pole)
		over[who .. name .. "Hand"] = o
		local elbow = shoulder + up * V(side * SHOULDER_OUT, -UPPER, 0)
		w[name .. "UpperArm"] = CFrame.new(shoulder) * up * CFrame.new(side * 0.5, -0.3943, 0)
		w[name .. "LowerArm"] = CFrame.new(elbow) * low * CFrame.new(0, -0.2586, 0)
		w[name .. "Hand"] = CFrame.new(elbow) * low * CFrame.new(0, -0.7595 - 0.125, 0)
		-- legs
		a, b, s = span(f[name .. "Foot"], t, 3)
		local ankle = place(a[2]):Lerp(place(b[2]), s)
		rest = V(side * 0.25, 0, -1)
		local function knee(k) return if k[4] or k[2][1] ~= "g" then pivot:VectorToWorldSpace(k[4] or rest) else face:VectorToWorldSpace(V(side * 0.3, 0.25, -1)) end
		pole = knee(a):Lerp(knee(b), s)
		local hip = pivot * V(side * 0.5, 0, 0)
		up, low, o = limb(hip, ankle, V(0, -KNEE, 0), V(0, -SHIN, 0), -1, pole)
		-- keep the square shin out of the floor: roll up onto the toes (or heel) as it tilts
		for _ = 1, 4 do
			local need = 0.05 * math.abs(low.YVector.Y) + 0.5 * (math.abs(low.ZVector.Y) + math.abs(low.XVector.Y))
			if ankle.Y >= need then break end
			ankle = V(ankle.X, need, ankle.Z)
			up, low, o = limb(hip, ankle, V(0, -KNEE, 0), V(0, -SHIN, 0), -1, pole)
		end
		local tiptoe = math.deg(math.asin(math.clamp((ankle.Y - ANKLE) / 0.56, 0, 0.9)))
		if face:VectorToObjectSpace(low.YVector).Z > 0 then tiptoe = math.min(tiptoe, 25) else tiptoe = -tiptoe end
		over[who .. name .. "Foot"] = o
		local knee = hip + up * V(0, -KNEE, 0)
		local function sole(target)
			if target[1] == "g" then return face * CFrame.Angles(0, rad(-side * (target.out or 12)), 0) * CFrame.Angles(rad(tiptoe), 0, 0) end
			return low * CFrame.Angles(rad(target.toe or -45), 0, 0)
		end
		w[name .. "UpperLeg"] = CFrame.new(hip) * up * CFrame.new(0, -0.4208, 0)
		w[name .. "LowerLeg"] = CFrame.new(knee) * low * CFrame.new(0, -0.379, 0)
		w[name .. "Foot"] = CFrame.new(knee + low * V(0, -SHIN, 0)) * sole(a[2]):Lerp(sole(b[2]), s) * CFrame.new(0, -0.1019, 0)
	end
	return w, pivot
end

---------------------------------------------------------------- choreography helpers
for _, f in F do
	for _, k in { "body", "side", "turn", "spin", "twist", "chest", "head", "LeftHand", "RightHand", "LeftFoot", "RightFoot" } do f[k] = {} end
	f.side[1], f.turn[1], f.spin[1], f.twist[1] = { 0 }, { 0 }, { 0 }, { 0 }
end
local function add(who, part, list) for _, k in list do table.insert(F[who][part], k) end end
local SHORT = { LH = "LeftHand", RH = "RightHand", LF = "LeftFoot", RF = "RightFoot" }
local EASE_AT = { body = 7, side = 3, turn = 3, spin = 4, twist = 5, chest = 5, head = 6 }
-- one full or partial pose: every listed part gets a key at t
local function pose(who, t, ease, p)
	for name, v in p do
		local part = SHORT[name] or name
		if SHORT[name] then
			add(who, part, { { t, v, ease, v.pole } })
		else
			local k = { t }
			for i = 1, EASE_AT[part] - 2 do k[i+1] = v[i] or 0 end
			k[EASE_AT[part]] = ease
			add(who, part, { k })
		end
	end
end
local function step(who, foot, t0, t1, from, to, x)
	add(who, foot, { { t0, { "g", from, x } }, { (t0 + t1) / 2, { "g", (from + to) / 2, x, y = 0.55 }, "l" }, { t1, { "g", to, x }, "l" } })
end
-- low flat-out dash: explode off the coil, body laid out, arms swept back, legs trailing
local function dash(who, t0, t1, from, to, x)
	local d = to - from
	pose(who, t0 + 0.07, "i", { body = { from + 0.12*d, -0.22, -66 }, chest = { -4 }, LH = { "c", -1.3, -0.9, -0.55 }, RH = { "c", 1.3, -0.9, -0.55 }, LF = { "p", -0.4, -1.7, -0.2 }, RF = { "p", 0.4, -1.55, -0.5 } })
	pose(who, t1 - 0.07, "l", { body = { from + 0.8*d, -0.08, -60 }, chest = { -2 }, LH = { "c", -1.3, -0.95, -0.6 }, RH = { "c", 1.3, -0.95, -0.6 }, LF = { "p", -0.4, -1.65, -0.4 }, RF = { "p", 0.45, -1.2, 0.35 } })
	if x then add(who, "side", { { t0, 0 }, { (t0 + t1) / 2, x, "s" }, { t1, 0, "s" } }) end
end
local hits = {} -- {time, attacker, limb, victim part}
-- barrage: alternating fists, the victim's head and chest snap with every one
local function barrage(list)
	for i, h in list do
		local t, side, low = h[1], h[2], h[3]
		local sgn = if side == "Left" then -1 else 1
		add("A", side .. "Hand", { { t - 0.075, { "c", sgn * 1.15, 0, 0.5 }, "o", V(sgn * 0.6, -0.7, 0.6) }, { t, if low then { "oC", sgn * 0.2, -0.3, -0.6 } else { "oH", sgn * 0.12, -0.05, -0.7 }, "i" }, { t + 0.035, if low then { "oC", sgn * 0.2, -0.3, -0.6 } else { "oH", sgn * 0.12, -0.05, -0.7 } } })
		add("A", "chest", { { t, -8, sgn * 32, 0, "i" }, { t + 0.035, -8, sgn * 33, 0 } })
		add("A", "twist", { { t, sgn * 28, 0.35, 0, "i" }, { t + 0.035, sgn * 30, 0.36, 0 } })
		if low then
			add("B", "chest", { { t + 0.035, -20, -sgn * 12, 0, "o" } })
			add("B", "head", { { t + 0.035, 0, -24, 0, 0, "o" } })
		else
			add("B", "chest", { { t + 0.035, 8, -sgn * 24, sgn * 10, "o" } })
			add("B", "head", { { t + 0.035, 0, 16, -sgn * 44, 0, "o" } })
		end
		add("B", "LeftHand", { { t + 0.05, { "c", -1.45, -0.4 + 0.25 * sgn, 0.4 - 0.3 * sgn }, "o" } })
		add("B", "RightHand", { { t + 0.05, { "c", 1.45, -0.4 - 0.25 * sgn, 0.4 + 0.3 * sgn }, "o" } })
		table.insert(hits, { t, "A", side .. "Hand", if low then "UpperTorso" else "Head" })
	end
end
local LOW_L, LOW_R = { "c", -1.5, -1.1, 0.15 }, { "c", 1.5, -1.1, 0.15 }
-- folded around a hit, limbs trailing toward the attacker
local function fold(t, ease, b, c) pose("B", t, ease, { body = b, chest = c or { -46 }, head = { 0, -26 }, LH = { "c", -1.5, 0.3, 1.3 }, RH = { "c", 1.5, 0.35, 1.3 }, LF = { "p", -0.5, -1.3, 1.05 }, RF = { "p", 0.5, -1.1, 1.2 } }) end

---------------------------------------------------------------- 0.0 A is relaxed, cracks the neck; B is tense and gives ground
pose("A", 0, nil, { body = { -9, -0.1, 2, -14 }, chest = { 0, 4 }, head = { 1, -4 }, LH = LOW_L, RH = LOW_R, LF = { "g", -8.55, -0.6 }, RF = { "g", -9.35, 0.6 } })
add("A", "head", { { 0.30, 0.7, -4, 0, 18 }, { 0.50, 0.7, 0, 0, -16 }, { 0.68, 1, -6 } })
pose("A", 0.68, "s", { body = { -9, -0.05, 3, -14 }, chest = { 2, 4 }, LH = LOW_L, RH = LOW_R })
pose("B", 0, nil, { body = { 5, -0.32, -4, 26 }, chest = { -4, -4 }, head = { 1, 2 }, LH = { "c", -0.45, 0.35, 0.95 }, RH = { "c", 0.4, 0.1, 1.6 }, LF = { "g", 5.85, -0.6, out = 45 }, RF = { "g", 4.2, 0.45, out = 5 } })
add("B", "body", { { 0.35, 5, -0.24, -3, 26 }, { 0.65, 5.05, -0.38, -7, 26 }, { 0.95, 5.25, -0.42, 2, 24 }, { 1.27, 5.3, -0.45, 4, 20 } })
pose("B", 0.95, "s", { chest = { 0, -4 }, head = { 1 }, LH = { "c", -0.45, 0.4, 0.95 }, RH = { "c", 0.4, 0.15, 1.55 } })
pose("B", 1.27, "s", { chest = { 6, 0 }, head = { 1 }, LH = { "c", -0.55, 0.9, 1.0 }, RH = { "c", 0.5, 0.75, 1.2 }, LF = { "g", 5.85, -0.6, out = 45 }, RF = { "g", 4.2, 0.45, out = 5 } })

---------------------------------------------------------------- 0.7 coil, 1.03 DASH 1, 1.30 gut punch lifts B off the floor
step("A", "LeftFoot", 0.72, 0.86, -8.55, -8.2, -0.6)
step("A", "RightFoot", 0.80, 0.94, -9.35, -10.0, 0.65)
pose("A", 0.95, "s", { body = { -9.35, -0.76, -42, -14 }, chest = { -14 }, head = { 1 }, LH = { "c", -1.25, -0.8, -0.5 }, RH = { "c", 1.25, -0.8, -0.5 } })
pose("A", 1.03, "s", { body = { -9.45, -0.82, -46, -14 }, chest = { -15 }, LH = { "c", -1.25, -0.8, -0.55 }, RH = { "c", 1.25, -0.8, -0.55 }, LF = { "g", -8.2, -0.6 }, RF = { "g", -10.0, 0.65 } })
dash("A", 1.03, 1.30, -9.45, 1.6)
local GUT = { "oC", 0.05, -0.5, -0.5 }
pose("A", 1.30, "l", { body = { 1.6, -0.6, -30, 40 }, chest = { -4, 24 }, RH = GUT, LH = { "c", -1.2, -0.5, 0 }, LF = { "g", 0.4, -0.6 }, RF = { "g", 2.3, 0.45 } })
pose("A", 1.48, "o", { body = { 1.95, -0.64, -31, 45 }, chest = { -4, 28 }, RH = GUT, LH = { "c", -1.2, -0.5, 0 }, LF = { "g", 0.7, -0.6 }, RF = { "g", 2.6, 0.45 } })
table.insert(hits, { 1.33, "A", "RightHand", "UpperTorso" })
fold(1.39, "o", { 5.55, 0.95, -8 })
fold(1.48, "l", { 5.7, 1.0, -10 }, { -50, 0, 4 })
pose("B", 1.62, "i", { body = { 6.05, -0.4, -4 }, chest = { -14 }, head = { 0.2, -18 }, LH = { "c", -1.4, -0.6, 0.5 }, RH = { "c", 1.4, -0.5, 0.5 }, LF = { "g", 6.5, -0.6 }, RF = { "g", 5.3, 0.5 } })

---------------------------------------------------------------- 1.62 standing barrage, B driven backward
pose("A", 1.55, "s", { body = { 2.1, -0.45, -8, 20 }, chest = { 0, 6 } })
pose("A", 1.61, "s", { body = { 2.75, -0.36, -14 }, chest = { -8 }, twist = { 0, 0, 0 } })
pose("A", 2.20, "l", { body = { 4.05, -0.36, -16 } })
step("A", "LeftFoot", 1.50, 1.62, 0.7, 2.1, -0.55)
step("A", "RightFoot", 1.68, 1.80, 2.6, 3.4, 0.5)
step("A", "LeftFoot", 1.82, 1.94, 2.1, 3.3, -0.55)
step("A", "RightFoot", 2.04, 2.15, 3.4, 4.5, 0.5)
barrage({ { 1.70, "Left" }, { 1.80, "Right" }, { 1.90, "Left", true }, { 2.00, "Right" }, { 2.09, "Left" }, { 2.17, "Right", true } })
pose("B", 2.22, "l", { body = { 7.25, -0.38, -4 } })
step("B", "RightFoot", 1.66, 1.78, 5.3, 6.1, 0.5)
step("B", "LeftFoot", 1.76, 1.88, 6.5, 7.2, -0.6)
step("B", "RightFoot", 1.98, 2.10, 6.1, 6.9, 0.5)
step("B", "LeftFoot", 2.10, 2.22, 7.2, 7.9, -0.6)

---------------------------------------------------------------- 2.37 rising knee
step("A", "LeftFoot", 2.20, 2.32, 3.3, 5.2, -0.5)
pose("A", 2.27, "s", { body = { 4.6, -0.5, 4, -20 }, chest = { 4 }, twist = { 0 }, LH = { "c", -1.0, 0.5, 1.2 }, RH = { "c", 1.0, 0.5, 1.2 }, RF = { "p", 0.5, -1.45, -0.6 } })
pose("A", 2.37, "i", { body = { 5.95, 0, 14, 24 }, chest = { 6 }, LH = { "c", -1.3, -0.6, 0.2 }, RH = { "c", 1.3, -0.7, -0.4 }, LF = { "g", 5.4, -0.5, y = 0.5 }, RF = { "p", 0.1, -0.5, 0.75 } })
pose("A", 2.49, "o", { body = { 6.15, 0.08, 16, 28 }, chest = { 8 }, LH = { "c", -1.3, -0.6, 0.2 }, RH = { "c", 1.3, -0.7, -0.4 }, LF = { "g", 5.5, -0.5, y = 0.55 }, RF = { "p", 0.1, -0.48, 0.75 } })
table.insert(hits, { 2.40, "A", "RightLowerLeg", "UpperTorso" })
pose("B", 2.36, "s", { body = { 7.5, -0.3, -6 }, chest = { -16 }, head = { 0.2, -10 }, LF = { "g", 7.9, -0.6 }, RF = { "g", 6.9, 0.5 } })
pose("B", 2.44, "o", { body = { 7.85, 0.7, 8 }, chest = { -14 }, head = { 0, 45 }, LH = { "c", -1.6, 0.5, 0.4 }, RH = { "c", 1.6, 0.4, 0.5 }, LF = { "p", -0.5, -1.6, 0.1 }, RF = { "p", 0.5, -1.5, 0.3 } })
pose("B", 2.60, "o", { body = { 8.4, 1.45, 16 }, chest = { 10 }, head = { 0, 36 }, LH = { "c", -1.6, 0.8, 0.3 }, RH = { "c", 1.6, 0.7, 0.4 } })

---------------------------------------------------------------- 2.76 full-turn spinning kick, B is blasted across the stage
add("A", "spin", { { 2.51, 0, 0 }, { 2.76, -360, 0, "l" }, { 2.80, 0, 0, "h" } })
pose("A", 2.62, "l", { body = { 6.1, 0.4, 4, 10 }, chest = { -4 }, LH = { "c", -0.9, 0.2, 0.8 }, RH = { "c", 0.9, 0.2, 0.8 }, LF = { "p", -0.4, -1.5, 0 }, RF = { "p", 0.6, -0.9, 0 } })
local KICK = { "oC", 0.45, 0, -0.75, toe = -60, pole = V(0, 0.4, -1) }
pose("A", 2.76, "i", { body = { 6.3, 1.1, 40, 92 }, chest = { 0, -24 }, LH = { "c", -1.2, 0.2, 0.7 }, RH = { "c", 1.2, -0.9, -0.5 }, LF = { "p", -0.4, -1.45, -0.4 }, RF = KICK })
pose("A", 2.88, "s", { body = { 6.45, 1.1, 42, 98 }, chest = { 0, -26 }, LH = { "c", -1.2, 0.2, 0.7 }, RH = { "c", 1.2, -0.9, -0.5 }, LF = { "p", -0.4, -1.45, -0.4 }, RF = KICK })
table.insert(hits, { 2.79, "A", "RightFoot", "UpperTorso" })
pose("B", 2.75, "s", { body = { 9.0, 1.2, 2 }, chest = { -8 }, head = { 0, 10 }, LH = { "c", -1.5, 0.2, 0.6 }, RH = { "c", 1.5, 0.2, 0.6 }, LF = { "p", -0.5, -1.5, 0.3 }, RF = { "p", 0.5, -1.4, 0.5 } })
fold(2.82, "o", { 9.35, 1.25, -2, 0, -6 }, { -20 })
fold(2.88, "l", { 9.5, 1.25, -4, 0, -8 }, { -24 })
fold(3.14, "l", { 13.6, 1.9, -22, 0, -4 }, { -44 })
pose("B", 3.50, "l", { body = { 17.4, 1.1, 0 }, chest = { -12 }, head = { 0, -10 }, LH = { "c", -1.4, 0.2, 0.9 }, RH = { "c", 1.4, 0.2, 0.9 }, LF = { "p", -0.5, -1.4, 0.7 }, RF = { "p", 0.5, -1.3, 0.9 } })

---------------------------------------------------------------- 3.06 DASH 2: past B and in behind, 3.52 punch in the back
pose("A", 3.00, "s", { body = { 6.5, -0.6, -28 }, chest = { -10 }, LH = { "c", -1.25, -0.8, -0.3 }, RH = { "c", 1.25, -0.8, -0.3 }, LF = { "g", 7.4, -0.6 }, RF = { "g", 5.8, 0.6 } })
pose("A", 3.06, "s", { body = { 6.4, -0.76, -44 }, chest = { -12 }, LF = { "g", 7.4, -0.6 }, RF = { "g", 5.8, 0.6 } })
dash("A", 3.06, 3.38, 6.4, 20.6, 3.3)
add("A", "turn", { { 3.24, 0 }, { 3.38, 180, "s" } })
pose("A", 3.38, "l", { body = { 20.9, -0.6, -24, -20 }, chest = { -8, -14 }, LH = { "c", -0.8, 0.2, 1.2 }, RH = { "c", 1.3, -0.6, -0.3 }, LF = { "g", 20.2, -0.6 }, RF = { "g", 21.8, 0.6 } })
pose("A", 3.45, "o", { body = { 21.2, -0.72, -26, -26 }, chest = { -8, -24 }, LH = { "c", -0.8, 0.2, 1.2 }, RH = { "c", 1.3, -0.6, -0.5 }, LF = { "g", 20.45, -0.6 }, RF = { "g", 22.0, 0.6 } })
local BACK = { "oC", 0.05, -0.1, -0.5 }
pose("A", 3.52, "i", { body = { 20.4, -0.4, -24, 40 }, chest = { -2, 24 }, LH = { "c", -1.2, -0.5, 0 }, RH = BACK, LF = { "g", 21.3, -0.6 }, RF = { "g", 19.7, 0.45 } })
pose("A", 3.65, "o", { body = { 20.1, -0.42, -25, 45 }, chest = { -2, 28 }, LH = { "c", -1.2, -0.5, 0 }, RH = BACK, LF = { "g", 21.3, -0.6 }, RF = { "g", 19.6, 0.45 } })
table.insert(hits, { 3.55, "A", "RightHand", "UpperTorso" })
local function arch(t, ease, b, c) pose("B", t, ease, { body = b, chest = c or { 32 }, head = { 0, 40 }, LH = { "c", -1.45, 0.4, -0.7 }, RH = { "c", 1.45, 0.4, -0.7 }, LF = { "p", -0.5, -1.4, -0.8 }, RF = { "p", 0.5, -1.25, -1.0 } }) end
arch(3.58, "o", { 17.1, 1.25, -8 })
arch(3.65, "l", { 16.9, 1.3, -10 }, { 36 })
arch(3.86, "l", { 13.6, 1.9, -22 }, { 26 })
pose("B", 4.10, "l", { body = { 10.3, 0.75, -8 }, chest = { -6 }, head = { 0, 0 }, LH = { "c", -1.4, 0.2, 0.2 }, RH = { "c", 1.4, 0.1, 0.3 }, LF = { "p", -0.5, -1.55, -0.3 }, RF = { "p", 0.5, -1.5, 0 } })

---------------------------------------------------------------- 3.72 DASH 3: back around the other side, 4.13 flip kick launches B
pose("A", 3.74, "s", { body = { 20.4, -0.76, -42 }, chest = { -12 }, LH = { "c", -1.25, -0.8, -0.4 }, RH = { "c", 1.25, -0.8, -0.4 }, LF = { "g", 21.3, -0.6 }, RF = { "g", 19.6, 0.5 } })
dash("A", 3.74, 4.00, 20.4, 7.4, -3.3)
add("A", "turn", { { 3.88, 180 }, { 4.00, 360, "s" }, { 4.03, 0, "h" } })
pose("A", 4.00, "l", { body = { 7.2, -0.7, -22 }, chest = { -10 }, LH = { "c", -1.3, -0.6, 0.2 }, RH = { "c", 1.3, -0.6, 0.2 }, LF = { "g", 7.9, -0.6 }, RF = { "g", 6.4, 0.6 } })
pose("A", 4.05, "o", { body = { 7.3, -0.85, -20 }, chest = { -16 }, LH = { "c", -1.3, -0.9, 0.1 }, RH = { "c", 1.3, -0.9, 0.1 }, LF = { "g", 8.0, -0.6 }, RF = { "g", 6.5, 0.6 } })
add("A", "spin", { { 4.05, 0, 0 }, { 4.13, 0, 70, "i" }, { 4.20, 0, 84, "o" }, { 4.42, 0, 360, "l" }, { 4.46, 0, 0, "h" } })
local FLIP = { "oC", 0.1, 0.1, -0.7, toe = -60 }
pose("A", 4.13, "i", { body = { 8.7, 1.15 }, chest = { 14 }, LH = { "c", -1.4, 1.0, 0 }, RH = { "c", 1.4, 1.0, 0 }, LF = { "p", -0.4, -1.4, 0.5 }, RF = FLIP })
pose("A", 4.20, "o", { body = { 8.85, 1.65 }, chest = { 14 }, LH = { "c", -1.4, 1.0, 0 }, RH = { "c", 1.4, 1.0, 0 }, LF = { "p", -0.4, -1.4, 0.5 }, RF = FLIP })
table.insert(hits, { 4.17, "A", "RightFoot", "UpperTorso" })
pose("A", 4.30, "l", { body = { 7.6, 1.7 }, chest = { -14 }, LH = { "c", -1.1, -0.2, 0.8 }, RH = { "c", 1.1, -0.2, 0.8 }, LF = { "p", -0.4, -0.8, 0.7 }, RF = { "p", 0.4, -0.8, 0.7 } })
pose("A", 4.46, "i", { body = { 7.0, -0.6, -16 }, chest = { -10 }, LH = { "c", -1.3, -0.5, 0.3 }, RH = { "c", 1.3, -0.5, 0.3 }, LF = { "g", 7.7, -0.6 }, RF = { "g", 6.3, 0.6 } })
pose("A", 4.54, "o", { body = { 7.0, -0.88, -28 }, chest = { -16 }, LH = { "c", -1.25, -0.9, -0.4 }, RH = { "c", 1.25, -0.9, -0.4 }, LF = { "g", 7.7, -0.6 }, RF = { "g", 6.3, 0.6 } })
pose("B", 4.20, "o", { body = { 10.4, 1.3, 16 }, chest = { 20 }, head = { 0, 45 }, LH = { "c", -1.5, -0.3, 0.4 }, RH = { "c", 1.5, -0.3, 0.4 }, LF = { "p", -0.5, -1.65, 0.1 }, RF = { "p", 0.5, -1.55, 0.3 } })
pose("B", 4.50, "l", { body = { 11.1, 6.8, 34 }, chest = { 26 }, head = { 0, 40 }, LH = { "c", -1.4, -0.8, 0.5 }, RH = { "c", 1.4, -0.8, 0.5 }, LF = { "p", -0.5, -1.7, 0.1 }, RF = { "p", 0.5, -1.6, 0.3 } })
pose("B", 4.82, "o", { body = { 11.6, 8.6, 8 }, chest = { 0 }, head = { 0, 10 }, LH = { "c", -1.5, 0.3, 0.3 }, RH = { "c", 1.5, 0.2, 0.3 }, LF = { "p", -0.5, -1.5, 0.3 }, RF = { "p", 0.5, -1.2, 0.5 } })

---------------------------------------------------------------- 4.55 DASH 4: straight up after B, 4.9 barrage in the air
local UP = { LH = { "c", -1.35, -1.0, -0.4 }, RH = { "c", 1.35, -1.0, -0.4 }, LF = { "p", -0.4, -1.72, -0.15 }, RF = { "p", 0.45, -1.1, 0.5 } }
pose("A", 4.61, "i", { body = { 7.1, 0.5, -14 }, chest = { 6 } }) pose("A", 4.61, "o", UP)
pose("A", 4.76, "l", { body = { 7.9, 7.4, -16 }, chest = { 4 } }) pose("A", 4.76, "l", UP)
pose("A", 4.84, "o", { body = { 8.65, 8.6, -12 }, chest = { -8 }, twist = { 0 }, LF = { "p", -0.5, -0.95, 0.45 }, RF = { "p", 0.55, -1.55, -0.6 } })
pose("A", 5.34, "l", { body = { 9.8, 9.1, -14 }, LF = { "p", -0.5, -1.1, 0.3 }, RF = { "p", 0.55, -1.5, -0.7 } })
barrage({ { 4.92, "Left" }, { 5.01, "Right" }, { 5.09, "Left", true }, { 5.17, "Right" }, { 5.24, "Left" }, { 5.31, "Right", true } })
pose("B", 5.34, "l", { body = { 12.8, 9.0, -6 }, LF = { "p", -0.5, -1.5, 0.5 }, RF = { "p", 0.5, -1.35, 0.3 } })

---------------------------------------------------------------- 5.36 front flip over the top, 5.70 axe kick, B slammed into the ground
add("A", "spin", { { 5.36, 0, 0 }, { 5.64, 0, -360, "s" }, { 5.67, 0, 0, "h" } })
pose("A", 5.48, "o", { body = { 9.9, 12.2 }, chest = { -20 }, twist = { 0 }, LH = { "c", -1.1, -0.3, 0.8 }, RH = { "c", 1.1, -0.3, 0.8 }, LF = { "p", -0.4, -0.8, 0.7 }, RF = { "p", 0.4, -0.8, 0.7 } })
pose("A", 5.62, "s", { body = { 11.0, 12.7, 10 }, chest = { 4 }, LH = { "c", -1.5, 0.6, 0.2 }, RH = { "c", 1.5, 0.6, 0.2 }, LF = { "p", -0.6, -0.8, -0.5 }, RF = { "p", 0.4, 0.6, 1.45, toe = 0 } })
local AXE = { "oC", 0.05, 0.65, -0.15, toe = 0 }
pose("A", 5.70, "i", { body = { 11.55, 11.25, -18 }, chest = { -20 }, LH = { "c", -1.4, -0.3, -0.5 }, RH = { "c", 1.4, -0.3, -0.5 }, LF = { "p", -0.45, -1.2, -0.7 }, RF = AXE })
pose("A", 5.80, "o", { body = { 11.8, 10.75, -22 }, chest = { -24 }, LH = { "c", -1.4, -0.3, -0.5 }, RH = { "c", 1.4, -0.3, -0.5 }, LF = { "p", -0.45, -1.2, -0.7 }, RF = AXE })
pose("A", 5.86, "o", { RF = { "p", 0.45, -1.5, 0.3 }, LF = { "p", -0.45, -1.3, -0.3 } })
table.insert(hits, { 5.73, "A", "RightFoot", "UpperTorso" })
pose("B", 5.45, "o", { body = { 13.4, 8.7, 0 }, chest = { -8 } })
pose("B", 5.68, "s", { body = { 13.3, 8.6, -26 }, chest = { -18 }, head = { 0.3, 0 }, LH = { "c", -1.4, -0.4, 0.6 }, RH = { "c", 1.4, -0.4, 0.6 }, LF = { "p", -0.5, -1.5, 0.3 }, RF = { "p", 0.5, -1.4, 0.1 } })
pose("B", 5.80, "o", { body = { 13.4, 7.9, -52 }, chest = { -26 }, head = { 0, -30 }, LH = { "c", -1.5, 0.4, -0.2 }, RH = { "c", 1.5, 0.4, -0.2 }, LF = { "p", -0.5, -1.4, -0.7 }, RF = { "p", 0.5, -1.2, -0.9 } })
pose("B", 5.96, "i", { body = { 13.7, -1.4, -88 }, chest = { 0 }, head = { 0, 24 }, LH = { "c", -1.4, 0.5, -0.8 }, RH = { "c", 1.4, 0.5, -0.8 }, LF = { "p", -0.5, -1.3, -1.0 }, RF = { "p", 0.5, -1.2, -1.1 } })
local FLAT = { LH = { "c", -2.3, 1.45, 0, pole = V(-0.3, 0, 1) }, RH = { "c", 2.1, 1.7, 0, pole = V(0.3, 0, 1) }, LF = { "p", -0.75, -1.73, -0.08, toe = -80 }, RF = { "p", 0.7, -1.73, -0.1, toe = -80 }, chest = { 2 }, head = { 0, 24 } }
pose("B", 6.01, "o", FLAT) pose("B", 6.01, "l", { body = { 13.8, -1.44, -90 } })
pose("B", 6.13, "o", { body = { 14.3, -0.55, -78 }, chest = { -20 }, head = { 0, -10 }, LH = { "c", -1.5, 0.2, 0.5 }, RH = { "c", 1.5, 0.3, 0.5 }, LF = { "p", -0.5, -1.5, 0.4 }, RF = { "p", 0.5, -1.4, 0.5 } })
pose("B", 6.28, "i", FLAT) pose("B", 6.28, "i", { body = { 14.8, -1.44, -90 } })
pose("B", 6.55, "o", FLAT) pose("B", 6.55, "o", { body = { 15.2, -1.44, -90 } })

---------------------------------------------------------------- 5.9 A flips away and lands, stands up slowly while B struggles to rise
add("A", "spin", { { 5.88, 0, 0 }, { 6.36, 0, 360, "l" }, { 6.40, 0, 0, "h" } })
pose("A", 6.00, "o", { body = { 9.2, 11.6 }, chest = { -10 }, LH = { "c", -1.2, 0.1, 0.7 }, RH = { "c", 1.2, 0.1, 0.7 }, LF = { "p", -0.4, -0.9, 0.7 }, RF = { "p", 0.4, -0.9, 0.7 } })
pose("A", 6.24, "l", { body = { 5.4, 7.2 }, chest = { -4 }, LH = { "c", -1.5, 0.4, 0.2 }, RH = { "c", 1.5, 0.4, 0.2 }, LF = { "p", -0.5, -1.4, 0.3 }, RF = { "p", 0.5, -1.3, 0.2 } })
pose("A", 6.36, "s", { LF = { "p", -0.5, -1.6, 0.3 }, RF = { "p", 0.5, -1.55, 0 } })
pose("A", 6.42, "i", { body = { 3.2, -0.6, -16 }, chest = { -10 }, head = { 1 }, LH = { "c", -1.4, -0.4, 0.4 }, RH = { "c", 1.4, -0.4, 0.2 }, LF = { "g", 3.9, -0.65 }, RF = { "g", 2.2, 0.7 } })
pose("A", 6.50, "o", { body = { 3.0, -0.88, -28 }, chest = { -16 }, LH = { "c", -1.2, -0.9, 0.5 }, RH = { "c", 1.3, -0.6, -0.3 }, LF = { "g", 3.8, -0.65 }, RF = { "g", 2.1, 0.7 } })
pose("A", 6.62, "s", { body = { 3.0, -0.84, -26 }, chest = { -14 }, LH = { "c", -1.2, -0.9, 0.5 }, RH = { "c", 1.3, -0.6, -0.3 } })
step("A", "LeftFoot", 6.72, 6.92, 3.8, 3.4, -0.6) step("A", "RightFoot", 6.82, 7.02, 2.1, 2.6, 0.6)
pose("A", 7.05, "s", { body = { 3.0, -0.08, 2, -14 }, chest = { 2, 4 }, head = { 1, -6 }, LH = LOW_L, RH = LOW_R })
pose("A", 7.45, "s", { body = { 3.0, -0.05, 3, -14 }, chest = { 3, 4 }, head = { 1, -8 }, LH = LOW_L, RH = LOW_R })
local HL, HR = { "w", 14.0, 0.5, -1.25, pole = V(-1, 0, 0.6) }, { "w", 14.0, 0.5, 1.25, pole = V(1, 0, 0.6) }
pose("B", 6.80, "s", { body = { 15.2, -1.42, -86 }, chest = { 10 }, head = { 0.4, 0 }, LH = HL, RH = HR, LF = { "p", -0.7, -1.73, -0.08, toe = -80 }, RF = { "p", 0.7, -1.73, -0.1, toe = -80 } })
pose("B", 6.95, "s", { body = { 15.15, -1.05, -72 } })
pose("B", 7.12, "s", { body = { 15.1, -0.95, -56 }, chest = { -6 }, head = { 0.2, -14 }, LH = HL, RH = HR, LF = { "g", 16.3, -0.55, y = 0.55 }, RF = { "g", 16.1, 0.55, y = 0.55 } })
pose("B", 7.45, "s", { body = { 15.0, -0.86, -24 }, chest = { -22 }, head = { 0.6, -8 }, LH = { "c", -1.4, -0.9, 0.4 }, RH = { "p", 0.75, 0.1, 1.1 }, LF = { "g", 16.0, -0.55, y = 0.55 }, RF = { "g", 14.4, 0.5 } })
pose("B", 7.80, "s", { body = { 15.1, -0.36, -12, 10, 5 }, chest = { -18 }, head = { 0.8, -6 }, LH = { "c", -1.4, -0.9, 0.4 }, RH = { "c", 1.3, -0.8, 0.5 }, LF = { "g", 15.85, -0.6 }, RF = { "g", 14.5, 0.5 } })
pose("B", 8.05, "s", { body = { 15.25, -0.42, -6, 10, -5 }, chest = { -16 }, head = { 1, -4 }, LH = { "c", -0.8, -0.2, 1.0 }, RH = { "c", 0.8, -0.1, 1.1 } })
pose("B", 8.35, "s", { body = { 15.3, -0.38, -2, 6, 2 }, chest = { -8 }, head = { 1 }, LH = { "c", -0.8, 0.1, 1.0 }, RH = { "c", 0.8, 0.1, 1.1 }, LF = { "g", 15.95, -0.6 }, RF = { "g", 14.6, 0.5 } })

---------------------------------------------------------------- 7.5 deep coil, 7.95 ZIGZAG DASH, 8.40 the finisher
step("A", "LeftFoot", 7.48, 7.64, 3.4, 3.9, -0.6) step("A", "RightFoot", 7.58, 7.74, 2.6, 2.0, 0.65)
pose("A", 7.78, "s", { body = { 2.7, -0.8, -44, -16 }, chest = { -14, -10 }, head = { 1 }, LH = { "c", -1.0, -0.7, 0.6 }, RH = { "c", 1.3, -0.7, -0.6 } })
pose("A", 7.95, "s", { body = { 2.55, -0.88, -48, -18 }, chest = { -16, -14 }, LH = { "c", -1.0, -0.75, 0.55 }, RH = { "c", 1.3, -0.7, -0.65 }, LF = { "g", 3.9, -0.6 }, RF = { "g", 2.0, 0.65 } })
add("A", "side", { { 7.95, 0 }, { 8.10, 3.2, "o" }, { 8.25, -3.2, "s" }, { 8.40, 0, "s" } })
local SWEEP_L, SWEEP_R = { "c", -1.3, -0.9, -0.5 }, { "c", 1.3, -0.9, -0.5 }
pose("A", 8.02, "i", { body = { 3.9, -0.3, -64, -40 }, chest = { -4 }, LH = SWEEP_L, RH = SWEEP_R, LF = { "p", -0.4, -1.65, -0.3 }, RF = { "p", 0.45, -1.3, 0.3 } })
pose("A", 8.10, "l", { body = { 6.0, -0.55, -42, 0, 16 }, chest = { -8 }, LH = SWEEP_L, RH = SWEEP_R, LF = { "p", -0.3, -1.3, 0.2 }, RF = { "p", 1.05, -1.05, -0.2 } })
pose("A", 8.17, "l", { body = { 7.6, -0.25, -62, 45 }, chest = { -4 }, LH = SWEEP_L, RH = SWEEP_R, LF = { "p", -0.45, -1.3, 0.3 }, RF = { "p", 0.4, -1.65, -0.3 } })
pose("A", 8.25, "l", { body = { 9.2, -0.55, -42, 0, -16 }, chest = { -8, -20 }, LH = SWEEP_L, RH = SWEEP_R, LF = { "p", -1.05, -1.05, -0.2 }, RF = { "p", 0.3, -1.3, 0.2 } })
pose("A", 8.33, "l", { body = { 10.8, -0.3, -52, -30 }, chest = { -4, -30 }, LH = { "c", -0.9, 0.1, 1.2 }, RH = { "c", 1.35, -0.4, -0.6, pole = V(0.5, -0.4, 1) }, LF = { "p", -0.4, -1.6, -0.3 }, RF = { "p", 0.45, -1.2, 0.3 } })
local FINISH = { "oH", 0.05, -0.1, -0.72 }
pose("A", 8.40, "i", { body = { 12.0, -0.5, -24, 42 }, chest = { -2, 30 }, LH = { "c", -1.3, -0.6, -0.3 }, RH = FINISH, LF = { "g", 10.8, -0.6 }, RF = { "g", 12.7, 0.45 } })
pose("A", 8.64, "o", { body = { 13.1, -0.55, -26, 47 }, chest = { -2, 34 }, LH = { "c", -1.3, -0.6, -0.4 }, RH = FINISH, LF = { "g", 11.9, -0.6 }, RF = { "g", 13.8, 0.45 } })
table.insert(hits, { 8.43, "A", "RightHand", "Head" })
for i = 0, 5 do -- hit-stop shudder
	local k = (i % 2) * 2 - 1
	pose("B", 8.46 + i * 0.034, "l", { body = { 15.5 + i * 0.03 + 0.05 * k, 0.02, 10, -10 }, chest = { 14 + 2 * k, -20 }, head = { 0, 36, -24 }, LH = { "c", -1.5, 0.1, 0.9 }, RH = { "c", 1.5, 0.2, 0.9 }, LF = { "p", -0.5, -1.6, 0.35 }, RF = { "p", 0.5, -1.55, 0.5 } })
end

---------------------------------------------------------------- 8.64 B is blown away, tumbles, bounces and stays down
add("B", "spin", { { 8.72, 0, 0 }, { 9.05, 0, 360, "l" }, { 9.09, 0, 0, "h" } })
pose("B", 8.84, "l", { body = { 20.0, 2.0, 40 }, chest = { -36 }, head = { 0, -10 }, LH = { "c", -1.5, 0.3, 1.2 }, RH = { "c", 1.5, 0.4, 1.2 }, LF = { "p", -0.5, -1.3, 1.0 }, RF = { "p", 0.5, -1.1, 1.1 } })
local DOWN = { chest = { 0 }, head = { 0, -14, 6 }, LH = { "c", -2.35, 1.4, 0.05, pole = V(-0.3, 0, -1) }, RH = { "c", 2.7, -0.1, 0.05, pole = V(0.3, 0, -1) }, LF = { "p", -0.65, -1.7, 0.05, toe = -30 }, RF = { "p", 0.7, -1.35, 0.55, toe = -40 } }
pose("B", 9.05, "l", DOWN) pose("B", 9.05, "l", { body = { 24.3, -1.4, 88 } })
pose("B", 9.19, "o", { body = { 26.0, -0.5, 74 }, chest = { -22 }, head = { 0, -20 }, LH = { "c", -1.5, 0.3, 0.9 }, RH = { "c", 1.5, 0.3, 0.9 }, LF = { "p", -0.5, -1.4, 0.8 }, RF = { "p", 0.5, -1.2, 1.0 } })
pose("B", 9.34, "i", DOWN) pose("B", 9.34, "i", { body = { 27.2, -1.44, 90 } })
pose("B", 9.75, "o", DOWN) pose("B", 9.75, "o", { body = { 28.2, -1.44, 90 } })
pose("B", 9.95, "s", DOWN)
pose("B", 10.30, "s", { chest = { -14 }, head = { 0, -26, 0 }, RH = { "c", 1.2, 0.5, 1.1 } }) -- tries to reach up
pose("B", 10.52, "i", DOWN)
pose("B", T, "s", DOWN) pose("B", T, "s", { body = { 28.2, -1.44, 90 } })

pose("A", 8.76, "o", { body = { 13.6, -0.6, -34, 48 }, chest = { -4, 36 }, LH = { "c", -1.3, -0.6, -0.5 }, RH = { "c", 0.3, 0.55, 1.8 }, LF = { "g", 12.4, -0.6 }, RF = { "g", 14.3, 0.45 } })
pose("A", 9.25, "s", { body = { 13.7, -0.62, -34, 48 }, chest = { -5, 36 }, LH = { "c", -1.3, -0.6, -0.5 }, RH = { "c", 0.3, 0.5, 1.78 }, LF = { "g", 12.4, -0.6 }, RF = { "g", 14.3, 0.45 } })
step("A", "LeftFoot", 9.35, 9.60, 12.4, 14.1, -0.6) step("A", "RightFoot", 9.55, 9.80, 14.3, 13.3, 0.6)
pose("A", 9.90, "s", { body = { 13.7, -0.08, 3, -14 }, chest = { 3, 4 }, head = { 1, -6 }, LH = LOW_L, RH = LOW_R })
pose("A", T, "s", { body = { 13.7, -0.05, 4, -14 }, chest = { 4, 4 }, head = { 1, -8 }, LH = LOW_L, RH = LOW_R, LF = { "g", 14.1, -0.6 }, RF = { "g", 13.3, 0.6 } })
for _, f in F do for _, keys in f do finish(keys) end end

---------------------------------------------------------------- bake
local PARENT = {
	LowerTorso = "HumanoidRootPart", UpperTorso = "LowerTorso", Head = "UpperTorso",
	LeftUpperArm = "UpperTorso", LeftLowerArm = "LeftUpperArm", LeftHand = "LeftLowerArm",
	RightUpperArm = "UpperTorso", RightLowerArm = "RightUpperArm", RightHand = "RightLowerArm",
	LeftUpperLeg = "LowerTorso", LeftLowerLeg = "LeftUpperLeg", LeftFoot = "LeftLowerLeg",
	RightUpperLeg = "LowerTorso", RightLowerLeg = "RightUpperLeg", RightFoot = "RightLowerLeg",
}
local TREE = { "LowerTorso", { "UpperTorso", { "Head" }, { "LeftUpperArm", { "LeftLowerArm", { "LeftHand" } } }, { "RightUpperArm", { "RightLowerArm", { "RightHand" } } } },
	{ "LeftUpperLeg", { "LeftLowerLeg", { "LeftFoot" } } }, { "RightUpperLeg", { "RightLowerLeg", { "RightFoot" } } } }
local function transforms(who, t)
	local w, pivot = solve(who, t)
	local out = {}
	for part, parent in PARENT do
		if parent ~= "HumanoidRootPart" then out[part] = (w[parent].Rotation:Inverse() * w[part].Rotation):Orthonormalize() end
	end
	local spine = SPINE[who]
	local root = CFrame.new(0, HIP, -spine.home) * spine.face
	out.LowerTorso = root:Inverse() * pivot
	return out
end
local function addPose(node, pose, parent)
	local p = Instance.new("Pose")
	p.Name, p.CFrame, p.Weight, p.EasingStyle = node[1], pose[node[1]], 1, Enum.PoseEasingStyle.Linear
	for i = 2, #node do addPose(node[i], pose, p) end
	p.Parent = parent
end
local function bake(who)
	local seq = Instance.new("KeyframeSequence")
	seq.Name, seq.Loop, seq.Priority, seq.AuthoredHipHeight = "Beatdown", true, Enum.AnimationPriority.Action, 2
	local frames, samples = math.round(T * 60), {}
	for i = 0, frames do samples[i] = transforms(who, i / 60) end
	for i = 0, frames do
		-- 30 keys a second, plus the in-between where a strike is too fast for a straight blend
		local keep = i % 2 == 0
		if not keep then
			for part, cf in samples[i] do
				local blend = samples[i-1][part]:Lerp(samples[i+1][part], 0.5)
				local _, angle = blend.Rotation:ToObjectSpace(cf.Rotation):ToAxisAngle()
				if math.abs(angle) > rad(3) or (blend.Position - cf.Position).Magnitude > 0.04 then keep = true break end
			end
		end
		if keep then
			local kf = Instance.new("Keyframe")
			kf.Time = i / 60
			for _, h in hits do if math.round(h[1] * 30) * 2 == i then kf.Name = "Hit" end end
			local root = Instance.new("Pose") root.Name, root.Weight, root.Parent = "HumanoidRootPart", 0, kf
			addPose(TREE, samples[i], root)
			kf.Parent = seq
		end
	end
	seq:SetAttribute("MovementStudy", true)
	return seq
end

---------------------------------------------------------------- scene
local NAME = { A = "Attacker", B = "Victim" }
local CENTER = CFrame.new(-62, 0, 4) * CFrame.Angles(0, -pi / 2, 0) -- fight line runs left to right seen from the spawn
local skin, orange, navy = Color3.fromRGB(234, 184, 146), Color3.fromRGB(232, 106, 28), Color3.fromRGB(28, 48, 120)
local blue, white = Color3.fromRGB(40, 78, 190), Color3.fromRGB(240, 240, 235)
local LOOK = {
	A = { Head = skin, UpperTorso = orange, LowerTorso = navy, UpperArm = skin, LowerArm = skin, Hand = navy, UpperLeg = orange, LowerLeg = orange, Foot = navy },
	B = { Head = skin, UpperTorso = white, LowerTorso = blue, UpperArm = blue, LowerArm = blue, Hand = white, UpperLeg = blue, LowerLeg = blue, Foot = white },
}
local storage, serverStorage = game.ReplicatedStorage, game.ServerStorage
local template = workspace:FindFirstChild("Rig") or workspace.AnimationLineup.Rig_Idle
local old, oldClips = workspace:FindFirstChild("BeatdownScene"), storage:FindFirstChild("BeatdownClips")
assert(not old or old:GetAttribute("MovementStudy"), "Workspace already has another BeatdownScene")
assert(not oldClips or oldClips:GetAttribute("MovementStudy"), "ReplicatedStorage already has another BeatdownClips")
local saves = serverStorage:FindFirstChild("RBX_ANIMSAVES")
if not saves then saves = Instance.new("Model") saves.Name, saves.Parent = "RBX_ANIMSAVES", serverStorage end

local folder, clips = Instance.new("Folder"), Instance.new("Folder")
folder.Name, clips.Name = "BeatdownScene", "BeatdownClips"
folder:SetAttribute("PlaybackSpeed", if old then old:GetAttribute("PlaybackSpeed") else 1)
folder:SetAttribute("MovementStudy", true) clips:SetAttribute("MovementStudy", true)
local report = {}
for _, who in { "A", "B" } do
	local rig = template:Clone()
	rig.Name = NAME[who]
	for name in rig:GetAttributes() do rig:SetAttribute(name, nil) end
	rig:SetAttribute("Clip", "Beatdown")
	rig.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	for _, d in rig:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("BillboardGui") or d:IsA("BodyColors") or d.Name == "AnimSaves" then d:Destroy() end
	end
	for _, part in rig:GetChildren() do
		if part:IsA("BasePart") then
			part.Color = LOOK[who][(part.Name:gsub("Left", ""):gsub("Right", ""))] or part.Color
			part.CanCollide = false
		end
	end
	rig.HumanoidRootPart.Anchored = true
	rig.Humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	local spine = SPINE[who]
	rig:PivotTo(CENTER * CFrame.new(0, HIP + 1, -spine.home) * spine.face * rig.HumanoidRootPart.CFrame:ToObjectSpace(rig:GetPivot()))
	rig.Parent = folder

	local slot
	for _, v in saves:GetChildren() do if v:IsA("ObjectValue") and v.Name == rig.Name and v:FindFirstChild("Beatdown") then slot = v end end
	if not slot then slot = Instance.new("ObjectValue") slot.Name, slot.Parent = rig.Name, saves end
	slot.Value = rig
	local link = Instance.new("ObjectValue") link.Name, link.Value, link.Parent = "AnimSaves", slot, rig
	local mine, clip = slot:FindFirstChild("Beatdown"), nil
	if mine and mine:GetAttribute("MovementStudy") ~= true then
		clip = mine table.insert(report, rig.Name .. ": kept your edited Beatdown")
	else
		if mine then mine:Destroy() end
		clip = bake(who) clip.Parent = slot
		table.insert(report, string.format("%s: Beatdown %.2fs, %d keys", rig.Name, T, #clip:GetKeyframes()))
	end
	local copy = clip:Clone() copy.Name, copy.Parent = rig.Name, clips
end

local player = Instance.new("Script")
player.Name, player.RunContext = "PlayBeatdown", Enum.RunContext.Client
player.Source = [==[
-- Plays both fighters' clips together and keeps them on the same frame.
-- Slow motion: change the PlaybackSpeed attribute on Workspace.BeatdownScene.
local AnimationClipProvider = game:GetService("AnimationClipProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local scene = script.Parent
local clips = ReplicatedStorage:WaitForChild("BeatdownClips")

local function load(name)
	local clip = clips:WaitForChild(name)
	local id = clip:GetAttribute("AssetId")
	if not id then
		if not RunService:IsStudio() then return nil end -- temporary ids only work in Studio
		id = AnimationClipProvider:RegisterAnimationClip(clip)
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	return scene:WaitForChild(name):WaitForChild("Humanoid"):WaitForChild("Animator"):LoadAnimation(animation)
end

local a, b = load("Attacker"), load("Victim")
if not a or not b then return end
while a.Length == 0 or b.Length == 0 do task.wait() end
local function speed() return math.clamp(scene:GetAttribute("PlaybackSpeed") or 1, 0, 5) end
a:Play(0, 1, speed())
b:Play(0, 1, speed())
scene:GetAttributeChangedSignal("PlaybackSpeed"):Connect(function()
	a:AdjustSpeed(speed())
	b:AdjustSpeed(speed())
end)
RunService.PreAnimation:Connect(function()
	if math.abs(a.TimePosition - b.TimePosition) > 0.004 then b.TimePosition = a.TimePosition end
end)
]==]
player.Parent = folder
if old then old:Destroy() end
if oldClips then oldClips:Destroy() end
clips.Parent = storage
folder.Parent = workspace
game:GetService("ChangeHistoryService"):SetWaypoint("Build beatdown scene")
return table.concat(report, "\n")
