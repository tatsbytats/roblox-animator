-- Two-fighter fight, authored pose-to-pose on one shared timeline. No effects, body movement only.
-- Run in Studio's Command Bar (Edit). It builds Workspace.FightScene with two new rigs, their clips and playback.
-- Re-running replaces only what this script made, and keeps clips you edited and saved yourself.
--
-- Stage: s = position along the fight line (A starts at -5 facing +s, B at +5 facing -s),
--        y = height, x = the fighter's own right.
-- body  {t, s, y, pitch, yaw, roll, ease}  y = hip height change, pitch - = lean at the opponent,
--                                          yaw + = right side forward
-- chest {t, pitch, yaw, roll, ease}        on top of the body
-- twist {t, yaw, lunge, roll, ease}     whole-body punch power, added to body
-- head  {t, look, pitch, yaw, roll, ease}  look 1 = eyes on the opponent
-- limbs {t, target, ease, pole}            target spaces: c chest | p hips | g ground | w stage | o opponent
-- ease (arriving at the key): i speeds up into it (hits), o shoots out and settles, s smooth, l even
local FPS, T = 30, 8.6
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
local SPINE = { A = { face = CFrame.identity, home = -5 }, B = { face = CFrame.Angles(0, pi, 0), home = 5 } }
local F = { A = {}, B = {} } -- filled by the choreography

local function body(who, t)
	local f, face = F[who], SPINE[who].face
	local b = num(f.body, t, 5)
	local w = num(f.twist, t, 3)
	local toward = if who == "A" then w[2] else -w[2]
	local pivot = CFrame.new(0, HIP + b[2], -(b[1] + toward)) * face * lean(b[3], b[4] + w[1], b[5] + w[3])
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
	local f, face = F[who], SPINE[who].face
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
		pole = pivot:VectorToWorldSpace((a[4] or rest):Lerp(b[4] or rest, s))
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
for _, f in F do for _, k in { "body", "twist", "chest", "head", "LeftHand", "RightHand", "LeftFoot", "RightFoot" } do f[k] = {} end f.twist[1] = { 0 } end
local function add(who, part, list) for _, k in list do table.insert(F[who][part], k) end end
local GUARD = {
	A = { LeftHand = { "c", -0.65, 0.45, 1.4 }, RightHand = { "c", 0.75, 0.2, 1.05 } },
	B = { LeftHand = { "c", -0.75, 0.3, 1.05 }, RightHand = { "c", 0.65, 0.45, 1.4 } },
}
local hits = {} -- {time, attacker, limb, victim part}
-- wind up, snap to the target, stick for a moment, return to guard
local function punch(who, side, t, target, o)
	o = o or {}
	local sgn = if side == "Left" then -1 else 1
	local hand = side .. "Hand"
	add(who, hand, {
		{ t - 0.10, { "c", sgn * 1.3, o.low and -0.75 or -0.4, 0.1 }, "o", V(sgn * 0.5, -0.4, 1) },
		{ t, target, "i", o.pole },
		{ t + 0.05, target },
		{ t + 0.16, GUARD[who][hand], "o" },
	})
	add(who, "chest", { { t, o.pitch or -8, sgn * 34, 0, "i" }, { t + 0.05, o.pitch or -8, sgn * 36, 0 } })
	add(who, "twist", { { t - 0.07, sgn * -14, -0.1, 0, "o" }, { t, sgn * 34, 0.45, sgn * -5, "i" }, { t + 0.05, sgn * 36, 0.48, sgn * -5 }, { t + 0.16, 0, 0, 0 } })
	if o.hit then table.insert(hits, { t, who, hand, o.hit }) end
end

---------------------------------------------------------------- 0.0 face-off
local A_STANCE = { LeftHand = { "c", -0.35, 0.25, 1.6 }, RightHand = { "c", 0.95, -0.75, 0.15 } }
local B_STANCE = { LeftHand = { "c", -0.45, 0.35, 0.95 }, RightHand = { "c", 0.4, 0.1, 1.6 } }
local function stance(t, ease)
	local spin = if t > 1 then 360 else 0
	add("A", "body", { { t, -5, -0.42, -6, -30 + spin, 0, ease } }) add("A", "chest", { { t, -6, 6, 0, ease } }) add("A", "head", { { t, 1, 0, 0, 0, ease } })
	add("B", "body", { { t, 5, -0.32, -4 + spin, 26, 0, ease } }) add("B", "chest", { { t, -4, -4, 0, ease } }) add("B", "head", { { t, 1, 2, 0, 0, ease } })
	for _, h in { "LeftHand", "RightHand" } do add("A", h, { { t, A_STANCE[h], ease } }) add("B", h, { { t, B_STANCE[h], ease } }) end
	add("A", "LeftFoot", { { t, { "g", -4.15, -0.45, out = 5 }, ease } }) add("A", "RightFoot", { { t, { "g", -5.95, 0.65, out = 45 }, ease } })
	add("B", "RightFoot", { { t, { "g", 4.2, 0.45, out = 5 }, ease } }) add("B", "LeftFoot", { { t, { "g", 5.85, -0.6, out = 45 }, ease } })
end
stance(0)
add("A", "body", { { 0.35, -5, -0.36, -5, -30, 0 }, { 0.70, -5, -0.46, -8, -30, 0 } })
add("B", "body", { { 0.40, 5, -0.26, -3, 26, 0 }, { 0.73, 5, -0.36, -6, 26, 0 } })
add("A", "LeftHand", { { 0.66, { "c", -0.35, 0.32, 1.62 } } }) add("A", "RightHand", { { 0.66, { "c", 0.95, -0.68, 0.12 } } })
add("B", "LeftHand", { { 0.68, { "c", -0.45, 0.4, 0.95 } } }) add("B", "RightHand", { { 0.68, { "c", 0.4, 0.17, 1.6 } } })
add("A", "chest", { { 0.68, -7, 6, 0 } }) add("B", "chest", { { 0.7, -5, -4, 0 } })

---------------------------------------------------------------- 0.7 both coil, 1.0 dash, 1.3 clash
add("A", "body", { { 0.93, -5.25, -0.72, -38, -14, 0 }, { 1.00, -5.3, -0.78, -42, -14, 0 }, { 1.13, -4.5, -0.25, -66, -4, 0, "i" }, { 1.22, -3.3, -0.1, -58, 4, 0, "l" }, { 1.30, -2.55, -0.35, -22, 26, 0, "l" }, { 1.37, -2.4, -0.48, -27, 30, 0, "o" } })
add("B", "body", { { 0.93, 5.25, -0.68, -36, 10, 0 }, { 1.00, 5.3, -0.74, -40, 10, 0 }, { 1.13, 4.5, -0.2, -66, 0, 0, "i" }, { 1.22, 3.3, -0.05, -58, 6, 0, "l" }, { 1.30, 2.55, -0.35, -22, 26, 0, "l" }, { 1.37, 2.4, -0.48, -27, 30, 0, "o" } })
for i = 0, 5 do -- straining against each other
	local t, k = 1.43 + i * 0.066, (i % 2) * 2 - 1
	add("A", "body", { { t, -2.35 + 0.035 * k + i * 0.02, -0.49 + 0.02 * k, -29, 30, 0, "l" } })
	add("B", "body", { { t, 2.42 + 0.035 * k + i * 0.02, -0.49 - 0.02 * k, -28, 30, 0, "l" } })
end
for who, sg in { A = -1, B = 1 } do
	add(who, "chest", { { 0.95, -14, 0, 0 }, { 1.15, -4, -20, 0 }, { 1.30, -4, 14, 0, "i" }, { 1.76, -6, 18, 0 } })
	add(who, "head", { { 1.0, 1 }, { 1.30, 1, -6 }, { 1.76, 1, -8 } })
	add(who, "RightHand", { { 0.95, { "c", 1.25, -0.8, -0.5 } }, { 1.18, { "c", 1.3, -0.65, -0.45 }, "l" }, { 1.25, { "c", 1.15, -0.2, 0.9 }, "l" }, { 1.30, { "w", sg * 0.55, 4.55, -0.1 }, "l", V(0.7, -0.8, -0.5) }, { 1.76, { "w", sg * 0.55, 4.5, -0.1 }, "s", V(0.7, -0.8, -0.5) } })
	add(who, "LeftHand", { { 0.95, { "c", -1.25, -0.8, -0.5 } }, { 1.17, { "c", -1.3, -0.95, -0.6 }, "l" }, { 1.33, { "c", -0.95, -0.6, 0.35 }, "o" }, { 1.76, { "c", -0.95, -0.65, 0.3 } } })
	-- push off, trail behind in the dash, then brace
	add(who, "LeftFoot", { { 1.03, F[who].LeftFoot[1][2] }, { 1.13, { "p", -0.4, -1.7, -0.2 }, "o" }, { 1.22, { "p", -0.4, -1.65, -0.35 }, "l" }, { 1.30, { "g", sg * 3.65, -0.6 }, "l" }, { 1.76, { "g", sg * 3.65, -0.6 } } })
	add(who, "RightFoot", { { 1.03, F[who].RightFoot[1][2] }, { 1.13, { "p", 0.4, -1.6, -0.45 }, "o" }, { 1.22, { "p", 0.5, -1.35, 0.3 }, "l" }, { 1.30, { "g", sg * 1.75, 0.45 }, "l" }, { 1.76, { "g", sg * 1.75, 0.45 } } })
end
table.insert(hits, { 1.33, "A", "RightLowerArm", "RightLowerArm" })

---------------------------------------------------------------- 1.8 break and take off, 2.2 flurry in the air
local HOVER = {
	A = { LeftFoot = { "p", -0.5, -0.95, 0.45 }, RightFoot = { "p", 0.55, -1.55, -0.6 } },
	B = { LeftFoot = { "p", -0.55, -1.55, -0.6 }, RightFoot = { "p", 0.5, -0.95, 0.45 } },
}
add("A", "body", { { 1.83, -2.5, -0.72, -20, 10, 0, "o" }, { 2.14, -2.35, 2.5, -10, 0, 0, "o" }, { 2.60, -1.6, 2.75, -20, 0, 0 }, { 2.75, -1.75, 2.8, -10, 0, 0 }, { 3.12, -2.7, 2.75, 8, 0, 0 }, { 3.30, -2.6, 2.8, -14, 0, 0, "o" }, { 3.64, -2.6, 2.95, -16, 0, 0 } })
add("B", "body", { { 1.83, 2.55, -0.72, -20, 10, 0, "o" }, { 2.14, 2.25, 2.4, -8, 0, 0, "o" }, { 2.60, 2.75, 2.55, 8, 0, 0 }, { 2.75, 2.6, 2.6, -8, 0, 0 }, { 3.12, 1.55, 2.8, -20, 0, 0 }, { 3.30, 2.6, 2.8, -14, 0, 0, "o" }, { 3.64, 2.6, 2.9, -16, 0, 0 } })
for who in F do
	for _, foot in { "LeftFoot", "RightFoot" } do
		local h = HOVER[who][foot]
		local sw = if foot == "LeftFoot" then 0.18 else -0.18
		add(who, foot, { { 1.85, F[who][foot][#F[who][foot]][2] }, { 2.0, { "p", h[2], -1.6, -0.35 }, "l" }, { 2.2, h, "s" }, { 2.64, { "p", h[2], h[3] + 0.1, h[4] + sw } }, { 3.1, { "p", h[2], h[3], h[4] - sw } }, { 3.62, h } })
	end
	add(who, "chest", { { 2.1, -4, 0, 0 } })
	add(who, "head", { { 2.1, 1 }, { 3.62, 1 } })
	add(who, "RightHand", { { 1.83, { "c", 0.9, -0.2, 0.7 }, "o" }, { 2.05, GUARD[who].RightHand } })
	add(who, "LeftHand", { { 1.83, { "c", -0.9, -0.4, 0.6 }, "o" }, { 2.05, GUARD[who].LeftHand } })
end
-- A attacks: jab slipped, straight blocked, hook blocked low, straight ducked
punch("A", "Left", 2.25, { "oC", 0.35, 1.35, -0.45 })
add("B", "chest", { { 2.17, -4, 0, 0 }, { 2.25, -6, 26, 24, "o" }, { 2.31, -6, 24, 22 } })
punch("A", "Right", 2.38, { "oC", 0.35, 0.55, -1.75 }, { hit = "LeftLowerArm" })
add("B", "LeftHand", { { 2.27, GUARD.B.LeftHand }, { 2.36, { "c", -0.25, 1.05, 1.0 }, "o", V(-0.4, -1, -0.3) }, { 2.45, { "c", -0.25, 1.0, 0.9 }, "s", V(-0.4, -1, -0.3) } })
add("B", "chest", { { 2.38, -2, -12, 0, "o" } })
punch("A", "Left", 2.51, { "oC", -1.0, -0.35, -1.45 }, { pole = V(-1, 0, 0.2), hit = "RightLowerArm" })
add("B", "RightHand", { { 2.38, GUARD.B.RightHand }, { 2.50, { "c", 0.85, -0.85, 0.75 }, "o", V(1, 0.2, 0.3) }, { 2.58, { "c", 0.85, -0.85, 0.7 }, "s", V(1, 0.2, 0.3) } })
add("B", "chest", { { 2.51, -8, 16, -6, "o" } })
punch("A", "Right", 2.64, { "oC", 0.25, 1.75, 0.1 })
add("B", "chest", { { 2.64, -42, 0, -10, "o" }, { 2.70, -42, 0, -10 } })
add("B", "LeftHand", { { 2.64, { "c", -0.6, 0.6, 0.9 } } })
-- B answers: uppercut leaned away from, two straights blocked, hook ducked
add("B", "chest", { { 2.72, -30, -20, 0 } })
punch("B", "Right", 2.83, { "oH", 0.1, 0.2, -1.0 }, { low = true, pitch = 4 })
add("A", "chest", { { 2.75, -4, 0, 0 }, { 2.83, 26, 0, 0, "o" }, { 2.89, 24, 0, 0 } })
punch("B", "Left", 2.96, { "oC", -0.3, 0.55, -1.75 }, { hit = "RightLowerArm" })
add("A", "RightHand", { { 2.81, GUARD.A.RightHand }, { 2.94, { "c", 0.25, 1.05, 1.0 }, "o", V(0.4, -1, -0.3) }, { 3.03, { "c", 0.25, 1.0, 0.9 }, "s", V(0.4, -1, -0.3) } })
add("A", "chest", { { 2.96, 0, 12, 0, "o" } })
punch("B", "Right", 3.09, { "oC", 0.3, 0.55, -1.75 }, { hit = "LeftLowerArm" })
add("A", "LeftHand", { { 2.85, GUARD.A.LeftHand }, { 3.07, { "c", -0.25, 1.05, 1.0 }, "o", V(-0.4, -1, -0.3) }, { 3.16, { "c", -0.25, 1.0, 0.9 }, "s", V(-0.4, -1, -0.3) } })
add("A", "RightHand", { { 3.12, GUARD.A.RightHand, "o" } })
add("A", "chest", { { 3.09, 0, -14, 0, "o" }, { 3.19, -6, 0, 0, "o" } })
-- fists crash into fists, faster and faster
for i, t in { 3.32, 3.42, 3.52, 3.62 } do
	local side, mirror = if i % 2 == 1 then "Right" else "Left", if i % 2 == 1 then "Left" else "Right"
	local x = if i % 2 == 1 then 0.55 else -0.55
	local y = ({ 6.2, 6.5, 5.9, 6.3 })[i]
	for who, d in { A = { side, -0.18, x }, B = { mirror, 0.18, -x } } do
		local sgn = if d[1] == "Left" then -1 else 1
		add(who, d[1] .. "Hand", { { t - 0.09, { "c", sgn * 1.3, -0.4, 0.1 }, "o", V(sgn * 0.5, -0.4, 1) }, { t, { "w", d[2], y, d[3] }, "i" }, { t + 0.035, { "w", d[2], y, d[3] } } })
		add(who, "chest", { { t, -8, sgn * 34, 0, "i" }, { t + 0.035, -8, sgn * 35, 0 } })
		add(who, "twist", { { t, sgn * 30, 0.35, 0, "i" }, { t + 0.035, sgn * 32, 0.36, 0 } })
	end
	table.insert(hits, { t, "A", side .. "Hand", mirror .. "Hand" })
end

for who in F do add(who, "twist", { { 3.80, 0, 0, 0 } }) end

---------------------------------------------------------------- 3.7 A's roundhouse, B blocks and is thrown back
add("A", "body", { { 3.80, -2.3, 3.1, -4, -60, 0, "o" }, { 3.97, -1.35, 3.6, 44, 92, 0, "i" }, { 4.05, -1.3, 3.6, 46, 98, 0 }, { 4.32, -1.5, 2.9, 4, 0, 0, "s" } })
add("A", "chest", { { 3.78, -6, -28, 0, "o" }, { 3.96, 0, -22, 0 }, { 4.03, 0, -26, 0 }, { 4.30, -4, 0, 0 } })
add("A", "RightFoot", { { 3.78, { "p", 0.6, -0.9, -0.6 }, "o" }, { 3.88, { "p", 0.9, -0.5, 0.5 }, "l", V(0.8, 0.5, -0.6) }, { 3.96, { "oC", 1.1, 0.3, -1.05, toe = -60 }, "i", V(0, 0.4, -1) }, { 4.03, { "oC", 1.05, 0.3, -1.05, toe = -60 }, "s", V(0, 0.4, -1) }, { 4.18, { "p", 0.8, -0.7, 0.7 }, "o" }, { 4.32, HOVER.A.RightFoot } })
add("A", "LeftFoot", { { 3.80, { "p", -0.4, -1.5, 0.1 } }, { 3.96, { "p", -0.4, -1.45, -0.4 } }, { 4.32, HOVER.A.LeftFoot } })
add("A", "LeftHand", { { 3.71, { "c", -0.9, 0.1, 1.3 }, "l" }, { 3.80, { "c", -1.1, 0.1, 0.95 } }, { 3.96, { "c", -1.2, 0.2, 0.7 } }, { 4.30, { "c", -0.6, 0.9, 1.1 } } })
add("A", "RightHand", { { 3.78, { "c", 0.6, 0.4, 1.0 } }, { 3.96, { "c", 1.2, -0.9, -0.5 }, "i" }, { 4.05, { "c", 1.2, -0.9, -0.5 } }, { 4.30, { "c", 0.6, 0.9, 1.1 } } })
table.insert(hits, { 4.0, "A", "RightFoot", "LeftLowerArm" })
add("B", "body", { { 3.80, 2.2, 2.85, 0, 0, 0 }, { 3.93, 1.75, 2.75, -4, -20, 0, "o" }, { 3.97, 1.75, 2.75, -4, -20, 0 }, { 4.05, 1.9, 2.72, 6, -16, -10, "l" }, { 4.32, 3.4, 2.3, 10, 20, -4, "o" } })
add("B", "chest", { { 3.80, -6, 0, 0 }, { 3.93, -14, 14, -6, "o" }, { 4.03, -18, 18, -14 }, { 4.30, -16, 0, 0 } })
add("B", "LeftHand", { { 3.70, GUARD.B.LeftHand }, { 3.92, { "c", -0.85, 1.05, 0.75 }, "o", V(-0.8, -1, -0.3) }, { 4.15, { "c", -0.75, 0.95, 0.7 }, "s", V(-0.8, -1, -0.3) }, { 4.35, { "c", -0.6, 0.4, 1.1 } } })
add("B", "RightHand", { { 3.72, GUARD.B.RightHand }, { 3.92, { "c", 0.75, 0.2, 0.85 }, "o" }, { 4.15, { "c", 0.8, 0.1, 0.85 } }, { 4.38, { "c", 1.05, -0.5, -0.3 }, "s", V(0.8, -0.3, 1) } })
add("B", "LeftFoot", { { 3.96, { "p", -0.5, -1.2, -0.2 } }, { 4.25, { "p", -0.5, -1.35, 0.55 }, "o" } })
add("B", "RightFoot", { { 3.96, { "p", 0.45, -1.4, 0.4 } }, { 4.25, { "p", 0.45, -1.3, 0.75 }, "o" } })

---------------------------------------------------------------- 4.35 B rushes in: gut punch
add("B", "body", { { 4.42, 3.45, 1.7, -30, -10, 0 }, { 4.62, 1.85, 1.3, -30, 40, 0, "i" }, { 4.83, 1.65, 1.35, -31, 44, 0, "o" } })
add("B", "chest", { { 4.42, -14, -28, 0 }, { 4.62, -4, 24, 0, "i" }, { 4.83, -4, 28, 0 } })
add("B", "RightHand", { { 4.50, { "c", 1.3, -0.7, -0.4 }, "s", V(0.8, -0.3, 1) }, { 4.62, { "oC", 0.05, -0.55, -0.5 }, "i" }, { 4.83, { "oC", 0.05, -0.5, -0.42 } } })
add("B", "LeftHand", { { 4.62, { "c", -0.9, -0.3, 0.2 } }, { 4.83, { "c", -0.9, -0.3, 0.2 } } })
add("B", "LeftFoot", { { 4.45, { "p", -0.45, -1.4, -0.7 } }, { 4.62, { "p", -0.45, -1.35, -0.9 } }, { 4.83, { "p", -0.45, -1.3, -0.6 } } })
add("B", "RightFoot", { { 4.45, { "p", 0.45, -1.3, -0.8 } }, { 4.62, { "p", 0.5, -0.9, 0.6 }, "i" }, { 4.83, { "p", 0.5, -0.95, 0.55 } } })
table.insert(hits, { 4.65, "B", "RightHand", "UpperTorso" })
add("A", "body", { { 4.60, -1.4, 2.75, 4, 0, 0 }, { 4.70, -2.0, 3.05, -10, 0, 0, "o" }, { 4.83, -2.1, 3.08, -12, 0, 0, "l" } })
add("A", "chest", { { 4.60, 2, 0, 0 }, { 4.70, -46, 0, 0, "o" }, { 4.83, -50, 0, 4, "l" } })
add("A", "head", { { 4.62, 1 }, { 4.73, 0, -28, 0, 0, "o" }, { 4.83, 0, -22, 6, 4 }, { 5.2, 0, 10 } })
add("A", "LeftHand", { { 4.60, { "c", -0.5, 1.0, 1.0 } }, { 4.72, { "c", -1.55, 0.5, 1.3 }, "o" }, { 4.83, { "c", -1.55, 0.35, 1.25 } }, { 5.10, { "c", -0.4, -0.7, 0.8 } } })
add("A", "RightHand", { { 4.60, { "c", 0.5, 1.0, 1.0 } }, { 4.72, { "c", 0.95, 0.55, 1.5 }, "o" }, { 4.83, { "c", 0.95, 0.4, 1.45 } }, { 5.10, { "c", 0.4, -0.75, 0.8 } } })
add("A", "LeftFoot", { { 4.62, HOVER.A.LeftFoot }, { 4.73, { "p", -0.5, -1.3, 1.05 }, "o" }, { 4.83, { "p", -0.5, -1.35, 1.0 } }, { 5.15, { "p", -0.5, -1.5, 0.2 } } })
add("A", "RightFoot", { { 4.62, HOVER.A.RightFoot }, { 4.73, { "p", 0.5, -1.1, 1.2 }, "o" }, { 4.83, { "p", 0.5, -1.15, 1.15 } }, { 5.15, { "p", 0.5, -1.4, -0.1 } } })

---------------------------------------------------------------- 4.85 both fists overhead, 5.2 smash down
add("B", "body", { { 5.07, 1.7, 4.5, 16, 0, 0, "o" }, { 5.13, 1.7, 4.6, 20, 0, 0 }, { 5.23, 1.35, 4.2, -36, 0, 0, "i" }, { 5.30, 1.35, 4.1, -40, 0, 0 }, { 5.62, 1.6, 3.6, -6, 0, 0, "s" } })
add("B", "chest", { { 5.07, 20, 0, 0, "o" }, { 5.13, 22, 0, 0 }, { 5.23, -34, 0, 0, "i" }, { 5.30, -36, 0, 0 }, { 5.62, -6, 0, 0 } })
for side, sgn in { Left = -1, Right = 1 } do
	add("B", side .. "Hand", { { 4.92, { "c", sgn * 1.35, -0.1, 0.55 }, "o" }, { 4.99, { "c", sgn * 1.25, 1.3, 0.8 }, "l", V(sgn, 0, 0) }, { 5.07, { "c", sgn * 0.42, 2.15, -0.35 }, "o", V(sgn, 0, -0.3) }, { 5.13, { "c", sgn * 0.42, 2.12, -0.45 }, "s", V(sgn, 0, -0.3) }, { 5.18, { "c", sgn * 0.42, 1.7, 1.1 }, "l", V(sgn, 0, 0) },
		{ 5.23, { "oC", sgn * 0.45, 0.72, 0.1 }, "i", V(sgn, 0, 0.3) }, { 5.30, { "oC", sgn * 0.45, 0.72, 0.1 }, "s", V(sgn, 0, 0.3) }, { 5.42, { "c", sgn * 0.6, -0.9, 0.9 }, "o" }, { 5.62, GUARD.B[side .. "Hand"] } })
end
add("B", "LeftFoot", { { 5.07, { "p", -0.45, -1.0, -0.9 }, "o" }, { 5.23, { "p", -0.45, -1.5, -0.4 }, "i" }, { 5.62, HOVER.B.LeftFoot } })
add("B", "RightFoot", { { 5.07, { "p", 0.45, -1.1, -0.85 }, "o" }, { 5.23, { "p", 0.45, -1.35, -0.6 }, "i" }, { 5.62, HOVER.B.RightFoot } })
table.insert(hits, { 5.25, "B", "RightHand", "UpperTorso" })
add("A", "body", { { 5.20, -2.0, 3.0, -20, 0, 0 }, { 5.30, -2.05, 2.7, -32, 0, 0, "o" }, { 5.47, -2.8, -0.6, -40, 0, 0, "i" }, { 5.53, -3.0, -0.74, -44, 0, 0, "l" }, { 5.95, -4.6, -0.66, -34, -12, 0, "o" } })
add("A", "chest", { { 5.20, -46, 0, 0 }, { 5.30, -58, 0, 0, "o" }, { 5.47, -22, 0, 0 }, { 5.53, -30, 0, 0 }, { 5.95, -14, 0, 0 } })
add("A", "head", { { 5.33, 0, -34, 0, 0, "o" }, { 5.50, 0, -10 }, { 5.75, 1 } })
add("A", "LeftFoot", { { 5.32, { "p", -0.5, -1.3, -0.7 }, "o" }, { 5.47, { "g", -2.5, -0.75, toe = -12, y = 0.33 }, "i" }, { 5.53, { "g", -2.7, -0.75 }, "l" }, { 5.95, { "g", -4.0, -0.7 }, "o" } })
add("A", "RightFoot", { { 5.32, { "p", 0.5, -1.1, -0.9 }, "o" }, { 5.47, { "g", -3.7, 0.7, toe = -40, y = 0.55 }, "i" }, { 5.53, { "g", -3.9, 0.7, toe = -40, y = 0.55 }, "l" }, { 5.95, { "g", -5.5, 0.7, toe = -35, y = 0.5 }, "o" } })
add("A", "LeftHand", { { 5.32, { "c", -1.2, 0.9, 0.3 }, "o" }, { 5.47, { "w", -1.45, 0.45, -0.95 }, "i", V(-1, 0, 0.6) }, { 5.53, { "w", -1.65, 0.4, -0.95 }, "l", V(-1, 0, 0.6) }, { 5.85, { "w", -3.25, 0.45, -0.95 }, "o", V(-1, 0, 0.6) }, { 6.0, { "c", -0.6, 0.6, 1.0 } } })
add("A", "RightHand", { { 5.32, { "c", 1.2, 0.8, 0.2 }, "o" }, { 5.50, { "c", 1.3, 0.1, -0.7 }, "s", V(0.6, 0.6, 1) }, { 5.95, { "c", 1.1, -0.6, -0.4 }, "s", V(0.8, -0.2, 1) } })

---------------------------------------------------------------- 5.7 B dives, A ducks under it, 6.15 rising uppercut
add("B", "body", { { 5.78, 2.0, 3.8, 8, -22, 0 }, { 5.92, 0.6, 2.5, -48, 6, 0, "i" }, { 6.03, -0.75, 1.15, -42, 28, 0, "l" }, { 6.13, -0.95, 1.0, -36, 30, 0, "o" }, { 6.27, -1.3, 1.15, -4, 10, 0, "o" } })
add("B", "chest", { { 5.78, 6, -30, 0 }, { 6.03, -8, 26, 0, "i" }, { 6.13, -8, 28, 0 }, { 6.20, 12, 0, 0, "o" }, { 6.27, 16, 0, 0 } })
add("B", "RightHand", { { 5.78, { "c", 1.05, 0.5, -0.6 }, "s", V(0.8, 0, 1) }, { 6.03, { "c", 0.35, 0.85, 1.7 }, "i" }, { 6.13, { "c", 0.35, 0.85, 1.72 } }, { 6.24, { "c", 1.3, 0.9, 0.7 }, "o" } })
add("B", "LeftHand", { { 5.78, { "c", -0.6, 0.5, 1.2 } }, { 6.03, { "c", -0.95, -0.4, 0 } }, { 6.13, { "c", -0.95, -0.4, 0 } }, { 6.24, { "c", -1.3, 0.8, 0.6 }, "o" } })
add("B", "LeftFoot", { { 5.78, { "p", -0.5, -1.0, -0.7 } }, { 6.03, { "p", -0.45, -1.35, -0.95 } }, { 6.27, { "p", -0.5, -1.55, 0.3 }, "o" } })
add("B", "RightFoot", { { 5.78, { "p", 0.5, -0.9, 0.5 } }, { 6.03, { "p", 0.45, -1.3, -0.6 } }, { 6.27, { "p", 0.5, -1.4, 0.6 }, "o" } })
add("B", "head", { { 5.6, 1 }, { 6.12, 1 }, { 6.17, 0, 38, 0, 0, "o" }, { 6.30, 0, 34 }, { 6.9, 0, -10 }, { 7.2, 1 } })
add("A", "body", { { 6.05, -4.7, -0.74, -40, -34, 0 }, { 6.15, -4.0, -0.25, -8, 32, 0, "i" }, { 6.27, -3.85, 0, -6, 36, 0, "l" } })
add("A", "chest", { { 6.05, -26, -26, 0 }, { 6.15, 4, 18, 0, "i" }, { 6.27, 6, 20, 0 } })
add("A", "RightHand", { { 6.06, { "c", 1.2, -0.8, 0 }, "s", V(0.6, 0, 1) }, { 6.10, { "c", 0.95, -0.1, 1.1 }, "l", V(0.4, -1, 0.4) }, { 6.15, { "oH", 0, -0.62, -0.05 }, "i", V(0.3, -1, 0.2) }, { 6.27, { "oH", 0, -0.62, -0.05 }, "s", V(0.3, -1, 0.2) } })
add("A", "LeftHand", { { 6.06, { "c", -0.7, 0.4, 1.2 } }, { 6.15, { "c", -1.1, -0.5, 0 }, "i" }, { 6.27, { "c", -1.1, -0.5, 0 } } })
add("A", "head", { { 6.1, 1 }, { 7.3, 1 } })
add("A", "LeftFoot", { { 6.05, { "g", -3.6, -0.6 } }, { 6.27, { "g", -3.6, -0.6, toe = -20, y = 0.39 } } })
add("A", "RightFoot", { { 6.05, { "g", -5.3, 0.65, toe = -40, y = 0.55 } }, { 6.18, { "g", -4.75, 0.6, toe = -50, y = 0.6 }, "i" }, { 6.27, { "g", -4.75, 0.6, toe = -55, y = 0.62 } } })
table.insert(hits, { 6.18, "A", "RightHand", "Head" })

---------------------------------------------------------------- 6.27 B is launched into a backflip; A spins up through the punch
add("B", "body", { { 6.50, 0.4, 3.6, 95, 0, 0, "o" }, { 6.80, 2.3, 3.3, 235, 0, 0, "l" }, { 7.07, 3.7, -0.55, 330, 0, 0, "i" }, { 7.13, 3.95, -0.74, 318, 0, 0, "l" }, { 7.55, 5.15, -0.66, 326, 16, 0, "o" }, { 7.75, 5.1, -0.6, 336, 20, 0 } })
add("B", "chest", { { 6.50, 22, 0, 0 }, { 6.75, -34, 0, 0 }, { 7.07, -18, 0, 0 }, { 7.13, -30, 0, 0 }, { 7.75, -14, 0, 0 } })
add("B", "LeftHand", { { 6.50, { "c", -1.4, 1.5, 0.4 }, "o" }, { 6.75, { "c", -0.7, -0.6, 1.0 } }, { 7.07, { "c", -1.4, 0.5, 0.2 } }, { 7.55, { "c", -1.2, -0.2, 0.2 } } })
add("B", "RightHand", { { 6.50, { "c", 1.4, 1.5, 0.4 }, "o" }, { 6.75, { "c", 0.7, -0.6, 1.0 } }, { 7.07, { "w", 2.55, 0.6, 0.9 }, "i", V(1, 0, 0.6) }, { 7.13, { "w", 2.8, 0.42, 0.9 }, "l", V(1, 0, 0.6) }, { 7.50, { "w", 3.95, 0.5, 0.9 }, "o", V(1, 0, 0.6) }, { 7.75, { "c", 0.6, -0.2, 1.3 } } })
add("B", "LeftFoot", { { 6.50, { "p", -0.5, -1.55, 0.2 } }, { 6.75, { "p", -0.45, -0.55, 0.8 } }, { 6.95, { "p", -0.55, -1.2, 0.3 } }, { 7.07, { "g", 4.6, -0.7, toe = -30, y = 0.46 }, "i" }, { 7.13, { "g", 4.85, -0.7, toe = -30, y = 0.46 }, "l" }, { 7.55, { "g", 6.0, -0.65, toe = -20, y = 0.4 }, "o" }, { 7.80, { "g", 5.85, -0.6, out = 45 } } })
add("B", "RightFoot", { { 6.50, { "p", 0.5, -1.45, 0.5 } }, { 6.75, { "p", 0.45, -0.5, 0.85 } }, { 6.95, { "p", 0.55, -1.1, 0.5 } }, { 7.07, { "g", 3.35, 0.65 }, "i" }, { 7.13, { "g", 3.55, 0.65 }, "l" }, { 7.55, { "g", 4.6, 0.55 }, "o" }, { 7.85, { "g", 4.6, 0.55 } }, { 7.95, { "g", 4.4, 0.5, y = 0.5 } }, { 8.05, { "g", 4.2, 0.45, out = 5 } } })
add("A", "body", { { 6.52, -3.5, 2.3, 4, 215, 0, "o" }, { 6.68, -3.45, 2.2, 2, 290, 0, "l" }, { 6.93, -3.5, -0.75, -10, 332, 0, "i" }, { 7.02, -3.5, -0.76, -18, 332, 0, "o" }, { 7.20, -3.55, -0.75, -14, 332, 0 }, { 7.42, -4.4, 0.45, -8, 332, 0, "o" }, { 7.62, -5.0, -0.6, -8, 330, 0, "i" }, { 7.72, -5.02, -0.8, -12, 330, 0, "o" } })
add("A", "chest", { { 6.45, 10, 24, 0 }, { 6.68, 4, 0, 0 }, { 6.93, -8, 0, 0 }, { 7.02, -20, 0, 0 }, { 7.42, -8, 0, 0 }, { 7.72, -14, 0, 0 } })
add("A", "RightHand", { { 6.36, { "c", 0.45, 2.15, 0.45 }, "o", V(1, -0.2, 0) }, { 6.60, { "c", 0.45, 2.15, 0.3 }, "s", V(1, -0.2, 0) }, { 6.95, { "c", 1.2, -0.3, 0.4 } }, { 7.42, { "c", 0.8, 0, 0.9 } }, { 7.75, { "c", 0.9, -0.5, 0.4 } } })
add("A", "LeftHand", { { 6.40, { "c", -1.0, -0.9, -0.2 } }, { 6.65, { "c", -1.1, -0.7, 0 } }, { 6.95, { "c", -1.3, 0, 0.5 } }, { 7.42, { "c", -0.7, 0.4, 1.2 } }, { 7.75, { "c", -0.5, 0.1, 1.4 } } })
add("A", "LeftFoot", { { 6.42, { "p", -0.4, -0.75, 0.75 }, "o" }, { 6.68, { "p", -0.4, -1.0, 0.5 } }, { 6.84, { "p", -0.5, -1.5, 0.3 } }, { 6.93, { "g", -2.7, -0.55 }, "i" }, { 7.20, { "g", -2.7, -0.55 } }, { 7.42, { "p", -0.45, -1.2, 0.55 }, "o" }, { 7.62, { "g", -4.15, -0.45, out = 5 }, "i" } })
add("A", "RightFoot", { { 6.42, { "p", 0.4, -1.6, -0.3 }, "o" }, { 6.68, { "p", 0.4, -1.5, -0.3 } }, { 6.84, { "p", 0.5, -1.4, -0.5 } }, { 6.93, { "g", -4.45, 0.65, out = 40 }, "i" }, { 7.20, { "g", -4.45, 0.65, out = 40, toe = -10, y = 0.32 } }, { 7.42, { "p", 0.5, -1.3, -0.5 }, "o" }, { 7.62, { "g", -5.95, 0.65, out = 45 }, "i" } })
stance(8.15)
stance(T)
for _, f in F do for _, keys in f do finish(keys) end end

---------------------------------------------------------------- bake
-- While airborne the pair circle each other once.
local function orbit(t)
	local s = math.clamp((t - 1.95) / (4.45 - 1.95), 0, 1)
	return CFrame.Angles(0, 2 * pi * s*s*(3 - 2*s), 0)
end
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
	out.LowerTorso = root:Inverse() * orbit(t) * pivot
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
	seq.Name, seq.Loop, seq.Priority, seq.AuthoredHipHeight = "Fight", true, Enum.AnimationPriority.Action, 2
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
local CENTER = CFrame.new(42, 0, 16) * CFrame.Angles(0, -pi / 2, 0) -- fight line runs left to right seen from the spawn
local skin, orange, navy = Color3.fromRGB(234, 184, 146), Color3.fromRGB(232, 106, 28), Color3.fromRGB(28, 48, 120)
local blue, white = Color3.fromRGB(40, 78, 190), Color3.fromRGB(240, 240, 235)
local LOOK = {
	A = { Head = skin, UpperTorso = orange, LowerTorso = navy, UpperArm = skin, LowerArm = skin, Hand = navy, UpperLeg = orange, LowerLeg = orange, Foot = navy },
	B = { Head = skin, UpperTorso = white, LowerTorso = blue, UpperArm = blue, LowerArm = blue, Hand = white, UpperLeg = blue, LowerLeg = blue, Foot = white },
}
local storage, serverStorage = game.ReplicatedStorage, game.ServerStorage
local template = workspace:FindFirstChild("Rig") or workspace.AnimationLineup.Rig_Idle
local old, oldClips = workspace:FindFirstChild("FightScene"), storage:FindFirstChild("FightClips")
assert(not old or old:GetAttribute("MovementStudy"), "Workspace already has another FightScene")
assert(not oldClips or oldClips:GetAttribute("MovementStudy"), "ReplicatedStorage already has another FightClips")
local saves = serverStorage:FindFirstChild("RBX_ANIMSAVES")
if not saves then saves = Instance.new("Model") saves.Name, saves.Parent = "RBX_ANIMSAVES", serverStorage end

local folder, clips = Instance.new("Folder"), Instance.new("Folder")
folder.Name, clips.Name = "FightScene", "FightClips"
folder:SetAttribute("PlaybackSpeed", if old then old:GetAttribute("PlaybackSpeed") else 1)
folder:SetAttribute("MovementStudy", true) clips:SetAttribute("MovementStudy", true)
local report = {}
for _, who in { "A", "B" } do
	local rig = template:Clone()
	rig.Name = "Fighter_" .. who
	for name in rig:GetAttributes() do rig:SetAttribute(name, nil) end
	rig:SetAttribute("Clip", "Fight")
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
	for _, v in saves:GetChildren() do if v:IsA("ObjectValue") and v.Name == rig.Name and v:FindFirstChild("Fight") then slot = v end end
	if not slot then slot = Instance.new("ObjectValue") slot.Name, slot.Parent = rig.Name, saves end
	slot.Value = rig
	local link = Instance.new("ObjectValue") link.Name, link.Value, link.Parent = "AnimSaves", slot, rig
	local mine, clip = slot:FindFirstChild("Fight"), nil
	if mine and mine:GetAttribute("MovementStudy") ~= true then
		clip = mine table.insert(report, rig.Name .. ": kept your edited Fight")
	else
		if mine then mine:Destroy() end
		clip = bake(who) clip.Parent = slot
		table.insert(report, string.format("%s: Fight %.2fs, %d keys", rig.Name, T, #clip:GetKeyframes()))
	end
	local copy = clip:Clone() copy.Name, copy.Parent = rig.Name, clips
end

local player = Instance.new("Script")
player.Name, player.RunContext = "PlayFight", Enum.RunContext.Client
player.Source = [==[
-- Plays both fighters' clips together and keeps them on the same frame.
-- Slow motion: change the PlaybackSpeed attribute on Workspace.FightScene.
local AnimationClipProvider = game:GetService("AnimationClipProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local scene = script.Parent
local clips = ReplicatedStorage:WaitForChild("FightClips")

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

local a, b = load("Fighter_A"), load("Fighter_B")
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
game:GetService("ChangeHistoryService"):SetWaypoint("Build fight scene")
return table.concat(report, "\n")
