-- Two-fighter R15 scene, authored pose-to-pose on one shared timeline and baked to KeyframeSequences.
-- Run in Studio's Command Bar or execute_luau, Edit mode only.
-- CHECK_ONLY = true reports contact, overlap, floor and joint problems and changes nothing in the place.
-- Re-running replaces only what this script made (attribute "MovementStudy") and keeps clips edited by hand.
--
-- Stage: s = position along the fight line (A faces +s, B faces -s), y = height, x = the fighter's own right.
-- body  {s, y, pitch, yaw, roll}   y = hip height change, pitch - = lean at the opponent, yaw + = right side forward
-- chest {pitch, yaw, roll} on top of the body      twist {yaw, lunge, roll} whole-body punch power, added to body
-- side {x} off the line    turn {yaw} which way "forward" is    spin {yaw, pitch} full turns and flips
-- head  {look, pitch, yaw, roll}   look 1 = eyes on the opponent
-- hands and feet (LH RH LF RF): a target {space, ...}, optional pole = elbow/knee direction, toe = ankle bend
--   {"c", x, y, f} from the chest   {"p", x, y, f} from the hips   {"g", s, x, y=, out=} planted on the ground
--   {"w", s, y, x} fixed on stage   {"oC" | "oH" | "oP", x, y, f} from the opponent's chest | head | hips
-- ease, arriving at the key: i speeds up into it (hits), o shoots out and settles, s smooth, l even, h hold then switch
-- blade (BL, fighter A): {space, dir x,y,f, edge x,y,f}   w stage axes, c chest, p hips, d {x, f} dragged on the floor,
--   oC | oH | oP: the blade points at an offset from the opponent's chest | head | hips.  LH = {"h"}: left hand on the handle
local CHECK_ONLY = false
local SCENE, CLIP = "CinderfangScene", "Cinderfang"          -- Workspace.<SCENE>, ReplicatedStorage.<SCENE>Clips
local NAME = { A = "Swordsman", B = "Enemy" }
local HOME = { A = -10, B = 5 }                        -- where each rig's root stands on the fight line
local FPS, T = 30, 12                                 -- key snapping rate, length in seconds
local CENTER = CFrame.new(-20, 0, -30) * CFrame.Angles(0, -math.pi / 2, 0) -- stage origin on the floor; +s runs to world +X
local TEMPLATE = workspace.AnimationLineup.Rig_Idle                                 -- R15 rig to clone; nil = first R15 rig found in Workspace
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
-- bone lengths of the standard blocky R15 rig (HipHeight 2); measure again for other proportions
local HIP, KNEE, SHIN, ANKLE = 2.0, 0.8217, 0.9261, 0.252
local SHOULDER_OUT, UPPER, FORE = 0.5, 0.7284, 1.0345 -- FORE runs elbow to knuckles
local SPINE = { A = { face = CFrame.identity, home = HOME.A }, B = { face = CFrame.Angles(0, pi, 0), home = HOME.B } }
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
-- sword: local +Y = blade, -X = cutting edge, origin = right hand. Studs, at scale 3.3
local TIP, EDGE_OUT = 5.4, 1.05
local BLADE_AT, BLADE_SIZE = CFrame.new(-0.157, 3.06, 0), V(1.85, 4.87, 0.28)
local GRIP = CFrame.Angles(-pi/2, 0, 0) -- rest pose of the sword joint in the right hand
local function sword(dir, edge)
	dir = dir.Unit
	local x = -(edge - dir * edge:Dot(dir)).Unit
	return CFrame.fromMatrix(Vector3.zero, x, dir, x:Cross(dir))
end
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
	local grip, blade
	local function placeHand(target)
		if target[1] ~= "h" then return place(target) end
		local gap, shoulder = 0.9, chest * V(-1, 0.563, 0) -- slide up the handle when the arm is short
		while gap > 0.5 and (grip - blade.YVector * gap - shoulder).Magnitude > 1.6 do gap -= 0.01 end
		return grip - blade.YVector * gap
	end
	local FORE = if who == "A" then 0.8845 else FORE -- A's targets are the middle of the fist
	for _, arm in { { 1, "Right" }, { -1, "Left" } } do
		local side, name = arm[1], arm[2]
		local a, b, s = span(f[name .. "Hand"], t, 3)
		local tip = placeHand(a[2]):Lerp(placeHand(b[2]), s)
		local rest = V(side * 0.55, -1, 0.35)
		local pole = chest:VectorToWorldSpace((a[4] or rest):Lerp(b[4] or rest, s))
		local shoulder = chest * V(side, 0.563, 0)
		local up, low, o = limb(shoulder, tip, V(side * SHOULDER_OUT, -UPPER, 0), V(0, -FORE, 0), 1, pole)
		over[who .. name .. "Hand"] = o
		local elbow = shoulder + up * V(side * SHOULDER_OUT, -UPPER, 0)
		w[name .. "UpperArm"] = CFrame.new(shoulder) * up * CFrame.new(side * 0.5, -0.3943, 0)
		w[name .. "LowerArm"] = CFrame.new(elbow) * low * CFrame.new(0, -0.2586, 0)
		w[name .. "Hand"] = CFrame.new(elbow) * low * CFrame.new(0, -0.7595 - 0.125, 0)
		if side == 1 and #f.blade > 0 then
			grip = w.RightHand.Position
			local function aim(k)
				local n = k[1]
				if n == "d" then
					local a = math.asin(math.clamp(grip.Y / math.sqrt(TIP^2 + EDGE_OUT^2), 0, 0.95)) - math.atan(EDGE_OUT / TIP)
					local flat = face:VectorToWorldSpace(V(k[2], 0, -k[3])).Unit
					return sword(flat * math.cos(a) - V(0, math.sin(a), 0), -Vector3.yAxis)
				end
				local base = if n == "c" then chest elseif n == "p" then pivot else face
				local edge = base:VectorToWorldSpace(V(k[5], k[6], -k[7]))
				if n == "c" or n == "p" or n == "w" then return sword(base:VectorToWorldSpace(V(k[2], k[3], -k[4])), edge) end
				return sword(place(k) - grip, edge)
			end
			local a, b, s = span(f.blade, t, 3)
			blade = aim(a[2]):Lerp(aim(b[2]), s)
			w.Sword = CFrame.new(grip) * blade
			w.Blade = w.Sword * BLADE_AT
		end
	end
	for _, leg in { { 1, "Right" }, { -1, "Left" } } do
		local side, name = leg[1], leg[2]
		local a, b, s, rest, pole, up, low, o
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
	for _, k in { "body", "side", "turn", "spin", "twist", "chest", "head", "LeftHand", "RightHand", "LeftFoot", "RightFoot", "blade" } do f[k] = {} end
	f.side[1], f.turn[1], f.spin[1], f.twist[1] = { 0 }, { 0 }, { 0 }, { 0 }
end
local function add(who, part, list) for _, k in list do table.insert(F[who][part], k) end end
local SHORT = { LH = "LeftHand", RH = "RightHand", LF = "LeftFoot", RF = "RightFoot", BL = "blade" }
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
local function fold(who, t, ease, b, c) pose(who, t, ease, { body = b, chest = c or { -46 }, head = { 0, -26 }, LH = { "c", -1.5, 0.3, 1.3 }, RH = { "c", 1.5, 0.35, 1.3 }, LF = { "p", -0.5, -1.3, 1.05 }, RF = { "p", 0.5, -1.1, 1.2 } }) end

---------------------------------------------------------------- CHOREOGRAPHY
-- shorthand: the sword resting flat on the shoulder, and dragged behind
local REST = { "c", 0.35, 0.5, -0.8, 0.9, 0, 0.4 }
local DRAG_R, DRAG_L = { "d", 0.35, -0.94 }, { "d", -0.6, -0.8 }
local HOLD = { "h" }
local function cut(t, stop, on, part) table.insert(hits, { t, "A", "Blade", part or "UpperTorso" }) return t + stop end
local GUARD_L, GUARD_R = { "c", -0.45, 0.45, 1.0 }, { "c", 0.4, 0.2, 1.4 }

-- 0.0 A: stillness, the slab on one shoulder. B: tense, giving ground
pose("A", 0, nil, { body = { -10, -0.08, 2, -12 }, chest = { 0, 6 }, head = { 1, -4 }, RH = { "c", 1.3, 0.3, 1.0 }, BL = REST, LH = LOW_L, LF = { "g", -9.5, -0.6 }, RF = { "g", -10.4, 0.65 } })
pose("A", 0.55, "s", { body = { -10, -0.03, 3, -12 }, chest = { 2, 5 }, head = { 1, -5, 0, 9 }, RH = { "c", 1.3, 0.35, 1.0 }, BL = REST, LH = LOW_L })
pose("A", 0.95, "s", { body = { -10, -0.02, 4, -14 }, chest = { 2, 4 }, head = { 1, -5, 0, 4 }, RH = { "c", 1.3, 0.4, 1.0 }, BL = REST, LH = LOW_L })
pose("B", 0, nil, { body = { 5, -0.32, -4, 26 }, chest = { -4, -4 }, head = { 1, 2 }, LH = GUARD_L, RH = GUARD_R, LF = { "g", 5.85, -0.6, out = 45 }, RF = { "g", 4.2, 0.45, out = 5 } })
add("B", "body", { { 0.5, 5.05, -0.4, -7, 26 }, { 1.0, 5.1, -0.36, -3, 24 }, { 1.45, 5.3, -0.48, 2, 22 } })
pose("B", 1.67, "s", { body = { 5.4, -0.5, 6, 12 }, chest = { 6, 0 }, head = { 1 }, LH = { "c", -0.5, 0.9, 1.0 }, RH = { "c", 0.5, 0.75, 1.2 }, LF = { "g", 5.85, -0.6, out = 45 }, RF = { "g", 4.2, 0.45, out = 5 } })

-- 1.0 the slab drops behind, deep coil. 1.45 dash with the edge tearing the floor. 1.80 rising cut
step("A", "LeftFoot", 1.0, 1.17, -9.5, -9.0, -0.65)
step("A", "RightFoot", 1.12, 1.3, -10.4, -11.4, 0.75)
pose("A", 1.30, "s", { body = { -10.5, -0.76, -38, -28 }, chest = { -12, -8 }, head = { 1 }, RH = { "c", 1.35, -0.75, -0.3 }, BL = DRAG_R, LH = { "c", -0.8, 0, 1.2 } })
pose("A", 1.45, "s", { body = { -10.8, -0.86, -43, -32 }, chest = { -14, -10 }, head = { 1 }, RH = { "c", 1.35, -0.75, -0.35 }, BL = DRAG_R, LH = { "c", -0.8, 0, 1.2 }, LF = { "g", -9.0, -0.65 }, RF = { "g", -11.4, 0.75 } })
pose("A", 1.53, "i", { body = { -9.4, -0.25, -62, -10 }, chest = { -4 }, RH = { "c", 1.35, -0.85, -0.45 }, BL = DRAG_R, LH = { "c", -1.3, -0.9, -0.5 }, LF = { "p", -0.4, -1.7, -0.2 }, RF = { "p", 0.4, -1.55, -0.5 } })
pose("A", 1.70, "l", { body = { -2.4, -0.2, -54, -24 }, chest = { -4, -28 }, RH = { "c", 1.3, -0.7, 0.1 }, BL = { "w", 0.8, -0.1, -0.6, 0.6, 0.1, 0.8 }, LH = { "c", -0.9, -0.5, 0.5 }, LF = { "p", -0.4, -1.5, 0.6 }, RF = { "p", 0.45, -1.4, -0.5 } })
local CUT1 = { "oC", 1.8, -0.35, 0, -1, 0.35, 0.2 }
pose("A", 1.80, "l", { body = { -0.4, -0.55, -20, 28 }, chest = { -4, 20 }, RH = { "c", 0.55, -0.15, 1.3 }, BL = CUT1, LH = HOLD, LF = { "g", 1.2, -0.7 }, RF = { "g", -1.7, 0.7 } })
cut(1.80, 0)
pose("A", 1.93, "l", { body = { -0.2, -0.58, -21, 33 }, chest = { -4, 24 }, RH = { "c", 0.55, -0.1, 1.3 }, BL = CUT1, LH = HOLD })
pose("B", 1.87, "o", { body = { 5.6, 0.1, 10, 4, 14 }, chest = { 10, 24, 14 }, head = { 0, 14, 30 }, LH = { "c", -1.4, 0.7, 0.6 }, RH = { "c", 1.5, 0.3, 0.7 }, LF = { "p", -0.5, -1.7, 0.4 }, RF = { "p", 0.5, -1.6, 0.3 } })
pose("B", 1.93, "l", { body = { 5.7, 0.15, 11, 5, 15 }, chest = { 11, 26, 15 }, head = { 0, 16, 32 }, LH = { "c", -1.4, 0.75, 0.6 }, RH = { "c", 1.5, 0.3, 0.7 } })
pose("B", 2.13, "o", { body = { 7.0, -0.35, 14, 16, 8 }, chest = { 8, 16, 8 }, head = { 0.4, 8, 10 }, LH = { "c", -1.4, 0.1, 0.7 }, RH = { "c", 1.5, -0.2, 0.6 }, LF = { "g", 6.6, -0.65 }, RF = { "g", 8.2, 0.6 } })
pose("B", 2.36, "s", { body = { 7.3, -0.5, 4, 8 }, chest = { 2, 4 }, head = { 1 }, LH = { "c", -1.0, 0.1, 1.0 }, RH = { "c", 0.9, 0.0, 1.1 }, LF = { "g", 6.6, -0.65 }, RF = { "g", 8.2, 0.6 } })

-- 1.93 cut carries through into a full spin, level cut at 2.40
pose("A", 2.07, "o", { body = { 0.3, -0.35, -8, 40 }, chest = { 0, 26 }, RH = { "c", 0.1, 0.5, 1.25 }, BL = { "p", -0.4, 0.55, 0.75, -0.8, 0, -0.5 }, LH = HOLD, LF = { "g", 1.2, -0.7 }, RF = { "p", 0.5, -1.7, -0.3 } })
add("A", "spin", { { 1.97, 0 }, { 2.40, 360, 0, "l" }, { 2.43, 0, 0, "h" } })
pose("A", 2.23, "l", { body = { 1.2, -0.35, -8, 20 }, chest = { 0, -14 }, RH = { "c", 0.6, -0.05, 1.25 }, BL = { "p", 0.92, 0.05, 0.3, -0.3, 0, 0.92 }, LH = HOLD, LF = { "p", -0.5, -1.65, 0 }, RF = { "p", 0.55, -1.6, 0.2 } })
add("A", "blade", { { 2.33, { "p", 0.98, 0, -0.1, 0.1, 0, 0.98 }, "l" } })
local CUT2 = { "oC", 1.85, 0.0, 0, -1, 0, 0.2 }
pose("A", 2.40, "l", { body = { 2.1, -0.5, -14, 30 }, chest = { -4, 20 }, RH = { "c", 0.55, -0.1, 1.3 }, BL = CUT2, LH = HOLD, LF = { "g", 3.5, -0.75 }, RF = { "g", 1.3, 0.75 } })
cut(2.40, 0)
pose("A", 2.53, "l", { body = { 2.3, -0.54, -16, 36 }, chest = { -4, 24 }, RH = { "c", 0.55, -0.1, 1.3 }, BL = CUT2, LH = HOLD })
pose("B", 2.47, "o", { body = { 7.6, 0.3, -6, 0, 20 }, chest = { -16, 28, 18 }, head = { 0, -10, 36 }, LH = { "c", -1.3, 0.5, 1.0 }, RH = { "c", 1.5, 0.5, 0.8 }, LF = { "p", -0.6, -1.5, 0.7 }, RF = { "p", 0.5, -1.4, 0.9 } })
pose("B", 2.53, "l", { body = { 7.7, 0.35, -6, 0, 22 }, chest = { -18, 30, 20 }, head = { 0, -10, 38 }, LH = { "c", -1.3, 0.5, 1.0 }, RH = { "c", 1.5, 0.5, 0.8 }, LF = { "p", -0.6, -1.5, 0.7 }, RF = { "p", 0.5, -1.4, 0.9 } })
add("B", "spin", { { 2.53, 0 }, { 2.93, 360, 0, "o" }, { 2.97, 0, 0, "h" } })
pose("B", 2.73, "l", { body = { 11.4, 0.9, -10, 0, 12 }, chest = { -20, 10 }, head = { 0, -14 }, LH = { "c", -1.6, 0.3, 0.6 }, RH = { "c", 1.6, 0.3, 0.6 }, LF = { "p", -0.5, -1.4, 0.6 }, RF = { "p", 0.5, -1.2, 0.9 } })
pose("B", 2.97, "l", { body = { 14.9, -0.5, -16 }, chest = { -18 }, head = { 0.4, -8 }, LH = { "c", -1.4, -0.3, 0.8 }, RH = { "c", 1.4, -0.3, 0.8 }, LF = { "g", 15.4, -0.65 }, RF = { "g", 14.0, 0.6 } })
pose("B", 3.20, "o", { body = { 16.0, -0.7, -14 }, chest = { -12 }, head = { 1, 0 }, LH = { "c", -0.9, 0.0, 1.1 }, RH = { "c", 0.9, -0.2, 1.1 }, LF = { "g", 16.6, -0.65 }, RF = { "g", 15.2, 0.6 } })
pose("A", 2.70, "o", { body = { 2.7, -0.5, -14, 50 }, chest = { -2, 28 }, head = { 1 }, RH = { "c", -0.1, 0, 1.2 }, BL = { "w", -0.95, 0.05, -0.2, -0.2, 0, -0.95 }, LH = { "c", -1.45, -0.7, -0.1 }, LF = { "g", 3.5, -0.75 }, RF = { "g", 1.3, 0.75 } })

-- 2.95 chase, one-handed, blade streaming behind on the left. 3.30 backhand
pose("A", 2.93, "s", { body = { 2.4, -0.8, -40, 34 }, chest = { -12, 20 }, RH = { "c", -0.15, -0.25, 1.0 }, BL = DRAG_L, LH = { "c", -1.5, -0.8, -0.2 }, LF = { "g", 3.5, -0.75 }, RF = { "g", 1.3, 0.75 } })
pose("A", 3.03, "i", { body = { 3.8, -0.25, -60, 14 }, chest = { -4, 20 }, RH = { "c", -0.15, -0.3, 1.0 }, BL = DRAG_L, LH = { "c", -1.4, -0.9, -0.5 }, LF = { "p", -0.4, -1.7, -0.2 }, RF = { "p", 0.4, -1.55, -0.5 } })
pose("A", 3.20, "l", { body = { 9.0, -0.2, -50, 26 }, chest = { -4, 34 }, RH = { "c", 0, -0.2, 1.1 }, BL = { "w", -0.85, -0.15, -0.5, -0.5, 0.2, 0.8 }, LH = HOLD, LF = { "p", -0.4, -1.4, -0.4 }, RF = { "p", 0.45, -1.5, 0.6 } })
local CUT3 = { "oC", -1.5, -0.95, 0, 0.75, 0.7, 0.1 }
pose("A", 3.30, "l", { body = { 10.7, -0.5, -18, -14 }, chest = { -4, -10 }, RH = { "c", 0.5, -0.1, 1.35 }, BL = CUT3, LH = { "c", -1.5, -0.35, -0.1 }, LF = { "g", 9.3, -0.75 }, RF = { "g", 12.1, 0.7 } })
cut(3.30, 0)
pose("A", 3.37, "l", { body = { 10.8, -0.52, -18, -18 }, chest = { -4, -14 }, RH = { "c", 0.5, -0.1, 1.35 }, BL = CUT3, LH = { "c", -1.5, -0.35, -0.1 } })
pose("B", 3.37, "o", { body = { 16.2, -0.5, 4, 0, -14 }, chest = { 6, -30, -16 }, head = { 0, 10, -40 }, LH = { "c", -1.5, 0.2, 0.7 }, RH = { "c", 1.4, 0.6, 0.7 } })
-- 3.6 down from the right, 3.87 up from the left, no pause between them
pose("A", 3.48, "o", { body = { 11.1, -0.3, -4, -30 }, chest = { 4, -26 }, RH = { "c", 1.0, 0.75, 0.9 }, BL = { "w", 0.55, 0.8, -0.2, -0.1, 0.3, 0.95 }, LH = HOLD })
step("A", "LeftFoot", 3.37, 3.53, 9.3, 12.9, -0.75)
local CUT4 = { "oC", 1.75, 0.65, 0, -1, -0.45, 0.1 }
pose("A", 3.60, "i", { body = { 11.7, -0.55, -20, 28 }, chest = { -8, 20 }, RH = { "c", 0.5, -0.05, 1.3 }, BL = CUT4, LH = HOLD, RF = { "g", 12.1, 0.7 } })
cut(3.60, 0)
pose("A", 3.67, "l", { body = { 11.8, -0.57, -20, 32 }, chest = { -8, 22 }, RH = { "c", 0.5, -0.05, 1.3 }, BL = CUT4, LH = HOLD })
pose("B", 3.60, "s", { body = { 17.0, -0.45, 2, 0, -4 }, chest = { 2, -10, -4 }, head = { 0.4, 6, -8 }, LH = { "c", -1.3, 0.1, 0.8 }, RH = { "c", 1.4, 0.4, 0.8 }, LF = { "g", 17.6, -0.65 }, RF = { "g", 16.3, 0.6 } })
pose("B", 3.67, "o", { body = { 17.3, -0.65, 0, 0, 16 }, chest = { -8, 30, 20 }, head = { 0, -8, 40 }, LH = { "c", -1.4, 0.7, 0.7 }, RH = { "c", 1.6, 0, 0.6 }, LF = { "g", 17.6, -0.65 }, RF = { "g", 16.3, 0.6 } })
pose("A", 3.77, "o", { body = { 12.2, -0.62, -18, 44 }, chest = { -6, 28 }, RH = { "c", -0.2, -0.4, 1.2 }, BL = { "w", -0.9, -0.1, 0.3, -0.3, 0.2, -0.9 }, LH = HOLD, LF = { "g", 12.9, -0.75 } })
step("A", "RightFoot", 3.70, 3.85, 12.1, 14.4, 0.7)
add("A", "blade", { { 3.82, { "w", -0.9, -0.25, 0.3, 0.3, 0.4, 0.85 }, "l" } })
local CUT5 = { "oC", -1.4, -1.1, 0, 0.7, 0.75, 0.1 }
pose("A", 3.87, "i", { body = { 13.0, -0.5, -16, -16 }, chest = { -4, -12 }, RH = { "c", 0.5, -0.1, 1.35 }, BL = CUT5, LH = { "c", -1.5, -0.35, -0.1 } })
cut(3.87, 0)
pose("A", 3.95, "l", { body = { 13.1, -0.52, -16, -20 }, chest = { -4, -16 }, RH = { "c", 0.5, -0.1, 1.35 }, BL = CUT5, LH = { "c", -1.5, -0.35, -0.1 } })
pose("B", 3.87, "s", { body = { 18.3, -0.5, 2, 0, 4 }, chest = { 2, 8, 4 }, head = { 0.3, 6, 8 }, LH = { "c", -1.3, 0.3, 0.8 }, RH = { "c", 1.5, 0.1, 0.7 }, LF = { "g", 18.9, -0.65 }, RF = { "g", 17.6, 0.6 } })
pose("B", 3.95, "o", { body = { 18.6, -0.35, 8, 0, -14 }, chest = { 12, -30, -16 }, head = { 0, 22, -36 }, LH = { "c", -1.6, 0.5, 0.5 }, RH = { "c", 1.4, 0.9, 0.6 }, LF = { "g", 18.9, -0.65 }, RF = { "g", 17.6, 0.6 } })
pose("B", 4.40, "s", { body = { 19.2, -0.55, -10, 0, 2 }, chest = { -14, 0 }, head = { 0.3, -14 }, LH = { "c", -1.3, -0.7, 0.7 }, RH = { "c", 1.3, -0.7, 0.7 }, LF = { "g", 19.8, -0.65 }, RF = { "g", 18.5, 0.6 } })

-- 4.25 wound right down, 4.50 launcher
pose("A", 4.10, "o", { body = { 13.3, -0.35, -2, -34 }, chest = { 4, -28 }, RH = { "c", 1.15, 0.4, 0.8 }, BL = { "w", 0.9, 0.35, -0.25, 0.2, -0.2, -0.95 }, LH = HOLD, LF = { "g", 12.9, -0.75 }, RF = { "g", 14.4, 0.7 } })
step("A", "RightFoot", 4.05, 4.22, 14.4, 12.7, 0.8)
step("A", "LeftFoot", 4.27, 4.43, 12.9, 15.4, -0.75)
pose("A", 4.33, "s", { body = { 13.2, -0.95, -34, -44 }, chest = { -12, -26 }, RH = { "c", 1.2, -0.6, 0.3 }, BL = { "d", 0.6, -0.8 }, LH = { "c", -0.3, -0.3, 1.2 }, RF = { "g", 12.7, 0.8 } })
pose("A", 4.43, "i", { body = { 13.7, -0.9, -28, -10 }, chest = { -8, -10 }, RH = { "c", 1.0, -0.6, 0.8 }, BL = { "w", 0.95, 0.02, 0.25, -0.2, 0.3, 0.95 }, LH = HOLD })
local CUT6 = { "oC", 1.35, -1.25, 0, -0.6, 0.8, 0.1 }
pose("A", 4.50, "l", { body = { 14.1, -0.65, -14, 24 }, chest = { 0, 18 }, RH = { "c", 0.5, -0.25, 1.3 }, BL = CUT6, LH = HOLD, LF = { "g", 15.4, -0.75 }, RF = { "g", 12.7, 0.8 } })
cut(4.50, 0)
pose("A", 4.63, "l", { body = { 14.3, -0.55, -12, 28 }, chest = { 2, 20 }, RH = { "c", 0.5, -0.1, 1.3 }, BL = CUT6, LH = HOLD })
pose("B", 4.57, "o", { body = { 19.5, 0.4, 14, 0, 12 }, chest = { 16, 16, 10 }, head = { 0, 30, 10 }, LH = { "c", -1.5, -0.4, 0.8 }, RH = { "c", 1.5, -0.4, 0.8 }, LF = { "p", -0.5, -1.8, 0.2 }, RF = { "p", 0.5, -1.7, 0.3 } })
pose("B", 4.63, "l", { body = { 19.6, 0.55, 16, 0, 12 }, chest = { 18, 16, 10 }, head = { 0, 32, 10 }, LH = { "c", -1.5, -0.5, 0.8 }, RH = { "c", 1.5, -0.5, 0.8 }, LF = { "p", -0.5, -1.8, 0.2 }, RF = { "p", 0.5, -1.7, 0.3 } })
pose("B", 4.93, "o", { body = { 20.6, 7.4, 44 }, chest = { 22 }, head = { 0, 28 }, LH = { "c", -1.5, -0.9, 0.7 }, RH = { "c", 1.5, -0.8, 0.8 }, LF = { "p", -0.5, -1.8, 0.2 }, RF = { "p", 0.5, -1.6, 0.5 } })
pose("B", 5.67, "s", { body = { 21.0, 8.4, 74 }, chest = { 14 }, head = { 0, 18 }, LH = { "c", -1.6, 0.3, 0.6 }, RH = { "c", 1.6, 0.4, 0.6 }, LF = { "p", -0.5, -1.6, 0.6 }, RF = { "p", 0.5, -1.3, 0.9 } })
pose("A", 4.80, "o", { body = { 14.7, 0.1, 6, 40 }, chest = { 8, 20 }, head = { 1 }, RH = { "c", 0.1, 1.45, 0.75 }, BL = { "w", -0.3, 0.93, -0.1, -0.2, 0, -0.95 }, LH = HOLD, LF = { "g", 15.4, -0.75 } })
step("A", "RightFoot", 4.60, 4.85, 12.7, 14.4, 0.7)
-- 5.0 coil and leap, forward flip with the slab, 5.80 cleave in the air
pose("A", 5.00, "s", { body = { 14.9, -0.95, -28, 0 }, chest = { -14 }, head = { 1 }, RH = { "c", 0.45, -0.5, 1.3 }, BL = { "w", 0.35, 0.25, 0.9, 0.9, 0, -0.35 }, LH = HOLD, LF = { "g", 15.4, -0.75 }, RF = { "g", 14.4, 0.7 } })
pose("A", 5.10, "i", { body = { 15.2, 1.2, -10 }, chest = { 0 }, RH = { "c", 0.1, 0.9, 1.2 }, BL = { "p", 0.1, 0.95, 0.2, 0, -0.2, 0.95 }, LH = HOLD, LF = { "p", -0.45, -1.8, -0.2 }, RF = { "p", 0.45, -1.7, -0.4 } })
add("A", "spin", { { 5.17, 0 }, { 5.60, 0, -360, "s" }, { 5.63, 0, 0, "h" } })
pose("A", 5.33, "o", { body = { 15.6, 8.6, -16 }, chest = { -14 }, RH = { "c", 0.55, 1.15, 0.8 }, BL = { "p", 0.5, 0.5, -0.7, 0, 0.8, 0.6 }, LH = HOLD, LF = { "p", -0.45, -1.0, 0.75 }, RF = { "p", 0.45, -1.0, 0.75 } })
pose("A", 5.63, "s", { body = { 16.0, 10.4, 16 }, chest = { 14 }, head = { 1 }, RH = { "c", 0.55, 1.3, 0.7 }, BL = { "p", 0.5, 0.45, -0.74, 0, 0.9, 0.45 }, LH = HOLD, LF = { "p", -0.5, -1.5, -0.6 }, RF = { "p", 0.5, -1.2, -0.95 } })
pose("A", 5.70, "s", { body = { 16.0, 10.4, 18 }, chest = { 15 }, RH = { "c", 0.55, 1.3, 0.65 }, BL = { "p", 0.5, 0.4, -0.76, 0, 0.9, 0.42 }, LH = HOLD })
local CUT7 = { "oC", 0, 1.55, 0, 0, -1, 0.1 }
pose("A", 5.80, "i", { body = { 16.4, 9.9, -34 }, chest = { -18 }, RH = { "c", 0.1, 0.35, 1.4 }, BL = CUT7, LH = HOLD, LF = { "p", -0.5, -1.5, -0.5 }, RF = { "p", 0.5, -1.3, 0.5 } })
cut(5.80, 0)
pose("A", 5.93, "l", { body = { 16.5, 9.7, -38 }, chest = { -20 }, RH = { "c", 0.1, 0.3, 1.4 }, BL = CUT7, LH = HOLD })
pose("B", 5.80, "s", { body = { 21.0, 8.4, 76 }, chest = { 14 }, head = { 0, 18 }, LH = { "c", -1.6, 0.4, 0.6 }, RH = { "c", 1.6, 0.5, 0.6 }, LF = { "p", -0.5, -1.5, 0.7 }, RF = { "p", 0.5, -1.2, 1.0 } })
pose("B", 5.87, "o", { body = { 21.1, 7.8, 86 }, chest = { -34 }, head = { 0, -24 }, LH = { "c", -1.4, 0.4, 1.3 }, RH = { "c", 1.4, 0.5, 1.3 }, LF = { "p", -0.5, -1.1, 1.3 }, RF = { "p", 0.5, -0.9, 1.4 } })
pose("B", 5.93, "l", { body = { 21.1, 7.6, 87 }, chest = { -36 }, head = { 0, -24 }, LH = { "c", -1.4, 0.4, 1.3 }, RH = { "c", 1.4, 0.5, 1.3 }, LF = { "p", -0.5, -1.1, 1.3 }, RF = { "p", 0.5, -0.9, 1.4 } })
-- 6.07 B through the floor line, bounce, second landing, skid
local FLAT_LH, FLAT_RH, FLAT_LF, FLAT_RF = { "c", -2.1, -0.4, 0.05, pole = V(-0.8, -0.6, -0.5) }, { "c", 2.1, -0.5, 0.05, pole = V(0.8, -0.6, -0.5) }, { "p", -0.6, -1.95, 0.1 }, { "p", 0.6, -1.85, 0.3 }
pose("B", 6.07, "i", { body = { 22.2, -1.4, 88 }, chest = { 0 }, head = { 0, 0 }, LH = FLAT_LH, RH = FLAT_RH, LF = { "p", -0.6, -1.5, 1.0 }, RF = { "p", 0.6, -1.4, 1.1 } })
pose("B", 6.13, "l", { body = { 22.4, -1.4, 88 }, chest = { 0 }, head = { 0, 0 }, LH = FLAT_LH, RH = FLAT_RH, LF = { "p", -0.6, -1.4, 1.1 }, RF = { "p", 0.6, -1.3, 1.2 } })
pose("B", 6.30, "o", { body = { 24.0, 0.3, 96 }, chest = { 14 }, head = { 0, 12 }, LH = { "c", -1.6, 0.6, 0.4 }, RH = { "c", 1.6, 0.4, 0.5 }, LF = { "p", -0.6, -1.7, 0.6 }, RF = { "p", 0.6, -1.5, 0.8 } })
pose("B", 6.50, "i", { body = { 25.6, -1.45, 89 }, chest = { 0 }, head = { 0, 0 }, LH = FLAT_LH, RH = FLAT_RH, LF = FLAT_LF, RF = FLAT_RF })
pose("B", 6.80, "o", { body = { 26.8, -1.45, 89 }, chest = { 0 }, head = { 0, 0 }, LH = FLAT_LH, RH = FLAT_RH, LF = FLAT_LF, RF = FLAT_RF })
pose("A", 6.10, "o", { body = { 16.5, 5.4, -30 }, chest = { -14 }, head = { 1 }, RH = { "c", 0.1, -0.4, 1.4 }, BL = { "w", 0, -0.45, 0.9, 0, -0.9, -0.45 }, LH = HOLD, LF = { "p", -0.5, -1.6, 0.2 }, RF = { "p", 0.5, -1.6, -0.3 } })
pose("A", 6.27, "l", { body = { 16.6, 0.9, -32 }, LF = { "p", -0.6, -1.65, 0.7 }, RF = { "p", 0.6, -1.65, -0.5 } })
pose("A", 6.33, "l", { body = { 16.7, -0.95, -34 }, chest = { -18 }, head = { 1 }, RH = { "c", 0.05, -0.4, 1.3 }, BL = { "w", 0.1, -0.06, 0.99, 0, -0.99, -0.06 }, LH = HOLD, LF = { "g", 17.7, -0.8 }, RF = { "g", 15.5, 0.8 } })
pose("A", 6.70, "s", { body = { 16.7, -0.85, -28 }, chest = { -16 }, head = { 1 }, RH = { "c", 0.3, -0.45, 1.35 }, BL = { "w", 0.12, -0.05, 0.99, 0, -0.99, -0.05 }, LH = HOLD, LF = { "g", 17.7, -0.8 }, RF = { "g", 15.5, 0.8 } })

-- 6.7 the walk: upright, unhurried, edge scraping behind
pose("A", 7.10, "s", { body = { 17.5, -0.12, 0, -14 }, chest = { 0, -4 }, head = { 1, -4 }, RH = { "c", 1.4, -1.0, 0.1 }, BL = { "d", 0.45, -0.9 }, LH = LOW_L })
pose("A", 8.10, "s", { body = { 21.0, -0.12, 0, -8 }, chest = { 0, 2 }, head = { 1, -6 }, RH = { "c", 1.4, -1.0, 0.1 }, BL = { "d", 0.45, -0.9 }, LH = LOW_L })
step("A", "RightFoot", 6.87, 7.17, 15.5, 18.6, 0.6)
step("A", "LeftFoot", 7.23, 7.57, 17.7, 20.8, -0.6)
step("A", "RightFoot", 7.63, 7.97, 18.6, 21.9, 0.6)
-- B: rolls up, one knee, stands hunched
pose("B", 7.20, "s", { body = { 26.9, -1.4, 82 }, chest = { -10, 10 }, head = { 0.3, -14 }, LH = { "c", -1.4, -0.3, 0.8, pole = V(-1, -0.3, -0.2) }, RH = { "c", 1.7, -0.8, 0.2, pole = V(1, -0.2, -0.4) }, LF = { "p", -0.6, -1.8, 0.4 }, RF = { "p", 0.6, -1.3, 0.9 } })
pose("B", 7.60, "s", { body = { 27.0, -1.15, 24, 14 }, chest = { -24, 10 }, head = { 0.5, -10 }, LH = { "c", -1.2, -0.8, 0.7 }, RH = { "c", 1.4, -1.1, -0.3 }, LF = { "g", 25.6, -0.7 }, RF = { "g", 25.9, 0.6 } })
pose("B", 8.10, "s", { body = { 26.7, -0.95, -24, 8 }, chest = { -26, 6 }, head = { 0.7, -4 }, LH = { "c", -0.5, -0.9, 0.9 }, RH = { "c", 1.0, -1.1, 0.7 }, LF = { "g", 25.8, -0.7 }, RF = { "g", 27.5, 0.6 } })
pose("B", 8.63, "s", { body = { 26.8, -0.5, -14, 6 }, chest = { -18, 4 }, head = { 1 }, LH = { "c", -0.9, -0.4, 0.9 }, RH = { "c", 1.2, -0.8, 0.6 }, LF = { "g", 25.8, -0.7 }, RF = { "g", 27.5, 0.6 } })
pose("B", 9.07, "s", { body = { 26.9, -0.45, 2, 4 }, chest = { 4 }, head = { 1, 6 }, LH = { "c", -0.6, 0.8, 1.0 }, RH = { "c", 0.7, 0.6, 1.1 }, LF = { "g", 25.8, -0.7 }, RF = { "g", 27.5, 0.6 } })

-- 8.2 the slab goes up, held. 9.10 step in, cleave at 9.20
pose("A", 8.20, "s", { body = { 21.0, -0.2, -4, -14 }, chest = { -4, -6 }, head = { 1, -4 }, RH = { "c", 1.2, -0.6, 0.6 }, BL = { "w", 0.9, 0.15, -0.35, 0.3, 0.2, 0.9 }, LH = { "c", -0.9, -0.7, 0.8 }, LF = { "g", 20.8, -0.6 }, RF = { "g", 21.9, 0.6 } })
pose("A", 8.47, "o", { body = { 20.6, -0.15, 8, -10 }, chest = { 8 }, head = { 1 }, RH = { "c", 0.4, 1.4, 0.75 }, BL = { "w", 0.25, 0.95, -0.2, 0, 0.2, 0.97 }, LH = HOLD })
step("A", "RightFoot", 8.27, 8.5, 21.9, 19.3, 0.8)
pose("A", 8.80, "s", { body = { 20.3, -0.55, 14, -12 }, chest = { 12 }, head = { 1 }, RH = { "c", 0.55, 1.3, 0.65 }, BL = { "w", 0.5, 0.5, -0.7, 0, 0.86, 0.5 }, LH = HOLD })
pose("A", 9.08, "s", { body = { 20.2, -0.65, 16, -12 }, chest = { 14 }, head = { 1 }, RH = { "c", 0.55, 1.3, 0.6 }, BL = { "w", 0.5, 0.42, -0.75, 0, 0.9, 0.42 }, LH = HOLD, LF = { "g", 20.8, -0.6 }, RF = { "g", 19.3, 0.8 } })
step("A", "LeftFoot", 9.05, 9.18, 20.8, 23.4, -0.75)
local CUT8 = { "oC", 0.95, 1.7, 0, 0, -1, 0.1 }
pose("A", 9.20, "i", { body = { 21.9, -0.6, -24 }, chest = { -16 }, RH = { "c", 0.15, 0.3, 1.4 }, BL = CUT8, LH = HOLD, RF = { "g", 20.3, 0.8 } })
cut(9.20, 0)
pose("A", 9.37, "l", { body = { 22.1, -0.72, -28 }, chest = { -18 }, RH = { "c", 0.15, 0.2, 1.4 }, BL = CUT8, LH = HOLD, RF = { "g", 20.6, 0.8 } })
pose("B", 9.20, "s", { body = { 26.9, -0.5, 2, 4 }, chest = { 2 }, head = { 0.6, 4 }, LH = { "c", -0.7, 0.8, 1.0 }, RH = { "c", 0.8, 0.6, 1.1 }, LF = { "g", 25.8, -0.7 }, RF = { "g", 27.5, 0.6 } })
pose("B", 9.27, "o", { body = { 27.1, -0.95, -6 }, chest = { -20 }, head = { 0, -26 }, LH = { "c", -1.5, 0.2, 0.9 }, RH = { "c", 1.5, 0.2, 0.9 }, LF = { "g", 25.8, -0.8 }, RF = { "g", 27.6, 0.7 } })
pose("B", 9.37, "l", { body = { 27.2, -1.0, -7 }, chest = { -22 }, head = { 0, -28 }, LH = { "c", -1.5, 0.25, 0.9 }, RH = { "c", 1.5, 0.25, 0.9 }, LF = { "g", 25.8, -0.8 }, RF = { "g", 27.6, 0.7 } })
-- 9.37 release: slab into the floor, B blown off the stage
pose("A", 9.43, "i", { body = { 22.6, -0.98, -40 }, chest = { -20 }, RH = { "c", 0.05, -0.4, 1.3 }, BL = { "w", 0.05, -0.08, 0.99, 0, -0.99, -0.08 }, LH = HOLD, LF = { "g", 23.4, -0.75 }, RF = { "g", 21.2, 0.8 } })
pose("A", 10.10, "s", { body = { 22.6, -0.92, -36 }, chest = { -18 }, head = { 1 }, RH = { "c", 0.05, -0.4, 1.3 }, BL = { "w", 0.05, -0.08, 0.99, 0, -0.99, -0.08 }, LH = HOLD, LF = { "g", 23.4, -0.75 }, RF = { "g", 21.2, 0.8 } })
fold("B", 9.47, "l", { 29.4, 0.2, 6 }, { -44 })
add("B", "spin", { { 9.53, 0 }, { 10.13, 0, 720, "o" }, { 10.17, 0, 0, "h" } })
fold("B", 9.67, "l", { 34.6, 2.7, 20 }, { -30 })
pose("B", 9.90, "l", { body = { 39.0, 0.7, 60 }, chest = { -20 }, head = { 0, -10 }, LH = { "c", -1.5, 0.4, 0.8 }, RH = { "c", 1.5, 0.4, 0.8 }, LF = { "p", -0.5, -1.2, 1.0 }, RF = { "p", 0.5, -1.1, 1.1 } })
pose("B", 10.17, "l", { body = { 42.2, -1.4, 88 }, chest = { 0 }, head = { 0 }, LH = FLAT_LH, RH = FLAT_RH, LF = FLAT_LF, RF = FLAT_RF })
pose("B", 10.53, "o", { body = { 43.6, -1.45, 89 }, chest = { 0 }, head = { 0, 0, 14 }, LH = FLAT_LH, RH = FLAT_RH, LF = FLAT_LF, RF = FLAT_RF })
pose("B", 11.97, "l", { body = { 43.6, -1.45, 89 }, chest = { 0 }, head = { 0, 0, 16 }, LH = FLAT_LH, RH = FLAT_RH, LF = FLAT_LF, RF = FLAT_RF })
-- 10.1 rises, rips the slab clear, back on the shoulder
pose("A", 10.47, "o", { body = { 22.2, -0.3, 2, -34 }, chest = { 4, -20 }, head = { 1 }, RH = { "c", 1.35, 0.1, 0.9 }, BL = { "w", 0.95, 0.3, 0.1, -0.1, 0.0, -0.95 }, LH = { "c", -1.3, -0.8, 0.3 }, LF = { "g", 23.4, -0.75 }, RF = { "g", 21.2, 0.8 } })
step("A", "RightFoot", 10.55, 10.85, 21.2, 21.6, 0.65)
pose("A", 10.93, "s", { body = { 22.4, -0.05, 3, -18 }, chest = { 2, 4 }, head = { 1, -5, 0, 6 }, RH = { "c", 1.3, 0.35, 1.0 }, BL = REST, LH = LOW_L })
pose("A", 11.97, "s", { body = { 22.4, -0.02, 3, -18 }, chest = { 2, 5 }, head = { 1, -5, 0, 8 }, RH = { "c", 1.3, 0.35, 1.0 }, BL = REST, LH = LOW_L, LF = { "g", 23.4, -0.75 }, RF = { "g", 21.6, 0.65 } })

---------------------------------------------------------------- check
for _, f in F do for _, keys in f do finish(keys) end end
-- HIT depth: about 0 to 0.5 touches, below 0 misses, above 0.8 sinks in. The rest lists frames to look at.
local SIZE={UpperTorso=V(2,1.6,1),LowerTorso=V(2,.4,1),Head=V(1.2,1.2,1.2),Blade=BLADE_SIZE,Sword=V(.1,.1,.1)}
for _,s in {"Left","Right"} do SIZE[s.."UpperArm"]=V(1,1.169,1) SIZE[s.."LowerArm"]=V(1,1.052,1) SIZE[s.."Hand"]=V(1,.3,1) SIZE[s.."UpperLeg"]=V(1,1.217,1) SIZE[s.."LowerLeg"]=V(1,1.193,1) SIZE[s.."Foot"]=V(1,.3,1) end
local function sat(a,sa,b,sb)
 local d=b.Position-a.Position local ax={a.XVector,a.YVector,a.ZVector} local bx={b.XVector,b.YVector,b.ZVector}
 local best=math.huge
 local function test(n) if n.Magnitude<1e-4 then return end n=n.Unit
  local ra=(sa.X*math.abs(n:Dot(ax[1]))+sa.Y*math.abs(n:Dot(ax[2]))+sa.Z*math.abs(n:Dot(ax[3])))/2
  local rb=(sb.X*math.abs(n:Dot(bx[1]))+sb.Y*math.abs(n:Dot(bx[2]))+sb.Z*math.abs(n:Dot(bx[3])))/2
  best=math.min(best,ra+rb-math.abs(d:Dot(n))) end
 for i=1,3 do test(ax[i]) test(bx[i]) for j=1,3 do test(ax[i]:Cross(bx[j])) end end
 return best end -- >0 = overlap depth, <0 = gap (approx)
local out={}
if CHECK_ONLY then
 for _,h in hits do local t=math.round(h[1]*FPS)/FPS local a,b=solve("A",t),solve("B",t) local me,you=(h[2]=="A" and a or b),(h[2]=="A" and b or a)
  table.insert(out,string.format("HIT %.2f %s.%s -> %s depth %+.2f",t,h[2],h[3],h[4],sat(me[h[3]],SIZE[h[3]],you[h[4]],SIZE[h[4]]))) end
 local worst,ground,pops,ov,prev={},{}, {},{},nil local own,loose={},{}
 for i=0,math.round(T*FPS) do local t=i/FPS local a,b=solve("A",t),solve("B",t)
  local w,n=0 for pa,ca in a do for pb,cb in b do if pa=="Sword" then continue end local d=sat(ca,SIZE[pa],cb,SIZE[pb]) if d>w then w=d n="A."..pa.."/B."..pb end end end
  for _,p in {"Head","UpperTorso","LowerTorso","LeftUpperLeg","RightUpperLeg","LeftLowerLeg","RightLowerLeg"} do local d=sat(a.Blade,SIZE.Blade,a[p],SIZE[p]) if d>.15 then table.insert(own,string.format("%.2f %s %.1f",t,p,d)) end end
  local g=(a.LeftHand.Position-a.Sword*V(0,-.7,0)).Magnitude local ka,kb=span(F.A.LeftHand,t,3) if ka[2][1]=="h" and kb[2][1]=="h" and g>.45 then table.insert(loose,string.format("%.2f %.2f",t,g)) end
  if w>.5 then table.insert(worst,string.format("%.2f %s %.1f",t,n:gsub("Upper","U"):gsub("Lower","L"),w)) end
  for who,r in {A=a,B=b} do for p,cf in r do local s=SIZE[p]/2 local low=cf.Position.Y-math.abs(cf.XVector.Y)*s.X-math.abs(cf.YVector.Y)*s.Y-math.abs(cf.ZVector.Y)*s.Z if low<(p=="Blade" and -.6 or -.2) then table.insert(ground,string.format("%.2f %s.%s %.2f",t,who,(p:gsub("Upper","U"):gsub("Lower","L")),low)) end end
   if prev then for p,cf in r do local rel=cf if p:find("Arm") or p:find("Leg") then local _,ang=(prev[who][p].Rotation:Inverse()*cf.Rotation):ToAxisAngle() ang=math.deg(math.abs(ang)) if ang>135 then table.insert(pops,string.format("%.2f:%s.%s %d",t,who,p,ang)) end end end end end
  for k,o in over do if o>.3 then table.insert(ov,string.format("%.2f:%s +%.2f",t,k,o)) end end
  prev={A=a,B=b} end
 table.insert(out,"OVERLAP over 0.5 studs, frames "..#worst.." | "..table.concat(worst," | ")) table.insert(out,"BELOW FLOOR, frames "..#ground.." | "..table.concat(ground," | "))
table.insert(out,"BLADE IN OWN BODY "..#own.." | "..table.concat(own," | ")) table.insert(out,"LEFT HAND OFF HANDLE "..#loose.." | "..table.concat(loose," | "))
 for _,h in hits do if h[3]=="Blade" then local t=math.round(h[1]*FPS)/FPS local p,q=solve("A",t-1/60),solve("A",t) local v=q.Sword*V(0,4,0)-p.Sword*V(0,4,0) table.insert(out,string.format("EDGE %.2f leads %.2f speed %.0f studs/s",t,(-q.Sword.XVector):Dot(v.Unit),v.Magnitude*60)) end end
 table.insert(out,"FAST FLIPS over 135 deg "..#pops.." | "..table.concat(pops," | ")) table.insert(out,"OVERREACH over 0.3 studs "..#ov.." | "..table.concat(ov," | "))
 local m = 0 for _, who in { "A", "B" } do local p, q = solve(who, 0), solve(who, T) for n in p do m = math.max(m, (p[n].Position - q[n].Position).Magnitude) end end
 table.insert(out, string.format("LOOP SEAM %.3f studs (0 = seamless loop, large = hard cut)", m))
 return table.concat(out, "\n")
end

---------------------------------------------------------------- bake
local PARENT = {
	LowerTorso = "HumanoidRootPart", UpperTorso = "LowerTorso", Head = "UpperTorso",
	LeftUpperArm = "UpperTorso", LeftLowerArm = "LeftUpperArm", LeftHand = "LeftLowerArm",
	RightUpperArm = "UpperTorso", RightLowerArm = "RightUpperArm", RightHand = "RightLowerArm",
	LeftUpperLeg = "LowerTorso", LeftLowerLeg = "LeftUpperLeg", LeftFoot = "LeftLowerLeg",
	RightUpperLeg = "LowerTorso", RightLowerLeg = "RightUpperLeg", RightFoot = "RightLowerLeg",
}
local TREE = { "LowerTorso", { "UpperTorso", { "Head" }, { "LeftUpperArm", { "LeftLowerArm", { "LeftHand" } } }, { "RightUpperArm", { "RightLowerArm", { "RightHand", { "SwordRoot" } } } } },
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
	if w.Sword then out.SwordRoot = GRIP:Inverse() * (w.RightHand.Rotation:Inverse() * w.Sword.Rotation):Orthonormalize() end
	return out
end
local function addPose(node, pose, parent)
	local p = Instance.new("Pose")
	p.Name, p.CFrame, p.Weight, p.EasingStyle = node[1], pose[node[1]], 1, Enum.PoseEasingStyle.Linear
	for i = 2, #node do if pose[node[i][1]] then addPose(node[i], pose, p) end end
	p.Parent = parent
end
local function bake(who)
	local seq = Instance.new("KeyframeSequence")
	seq.Name, seq.Loop, seq.Priority, seq.AuthoredHipHeight = CLIP, true, Enum.AnimationPriority.Action, 2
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
local GRAY, LIGHT_BLUE = Color3.fromRGB(166, 163, 158), Color3.fromRGB(150, 210, 255)
local LOOK = { A = GRAY, B = LIGHT_BLUE }
local storage, serverStorage = game.ReplicatedStorage, game.ServerStorage
local template = TEMPLATE
if not template then
	for _, m in workspace:GetDescendants() do
		if m:IsA("Humanoid") and m.RigType == Enum.HumanoidRigType.R15 and m.Parent:FindFirstChild("UpperTorso") then template = m.Parent break end
	end
end
assert(template, "No R15 rig in Workspace: insert one with Avatar > Character > R15, or set TEMPLATE")
local old, oldClips = workspace:FindFirstChild(SCENE), storage:FindFirstChild(SCENE .. "Clips")
assert(not old or old:GetAttribute("MovementStudy"), "Workspace already has another " .. SCENE)
assert(not oldClips or oldClips:GetAttribute("MovementStudy"), "ReplicatedStorage already has another " .. SCENE .. "Clips")
local saves = serverStorage:FindFirstChild("RBX_ANIMSAVES")
if not saves then saves = Instance.new("Model") saves.Name, saves.Parent = "RBX_ANIMSAVES", serverStorage end

local folder, clips = Instance.new("Folder"), Instance.new("Folder")
folder.Name, clips.Name = SCENE, SCENE .. "Clips"
folder:SetAttribute("PlaybackSpeed", if old then old:GetAttribute("PlaybackSpeed") else 1)
folder:SetAttribute("RigA", NAME.A) folder:SetAttribute("RigB", NAME.B)
folder:SetAttribute("MovementStudy", true) clips:SetAttribute("MovementStudy", true)
local report = {}
for _, who in { "A", "B" } do
	local rig = template:Clone()
	rig.Name = NAME[who]
	for name in rig:GetAttributes() do rig:SetAttribute(name, nil) end
	rig:SetAttribute("Clip", CLIP)
	rig.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	for _, d in rig:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("BillboardGui") or d:IsA("BodyColors") or d.Name == "AnimSaves" then d:Destroy() end
	end
	for _, part in rig:GetChildren() do
		if part:IsA("BasePart") then
			part.Color = LOOK[who]
			part.CanCollide = false
		end
	end
	rig.HumanoidRootPart.Anchored = true
	rig.Humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	local spine = SPINE[who]
	rig:PivotTo(CENTER * CFrame.new(0, HIP + 1, -spine.home) * spine.face * rig.HumanoidRootPart.CFrame:ToObjectSpace(rig:GetPivot()))
	rig.Parent = folder
	if who == "A" then -- the sword, on an animated joint in the right hand
		local held = Instance.new("Model") held.Name = "Cinderfang"
		local base = Instance.new("Part")
		base.Name, base.Size, base.Transparency, base.Massless, base.CanCollide, base.CanTouch, base.CanQuery = "SwordRoot", V(0.2, 0.2, 0.2), 1, true, false, false, false
		base.CFrame = rig.RightHand.CFrame * GRIP
		local source = workspace.Cinderfang
		for _, mesh in source:GetDescendants() do
			if mesh:IsA("MeshPart") then
				local copy = mesh:Clone()
				copy.CFrame = base.CFrame * source:GetPivot():ToObjectSpace(mesh.CFrame)
				copy.Anchored, copy.Massless, copy.CanCollide, copy.CanTouch, copy.CanQuery = false, true, false, false, false
				local weld = Instance.new("Weld")
				weld.Part0, weld.Part1, weld.C0, weld.Parent = base, copy, base.CFrame:ToObjectSpace(copy.CFrame), copy
				copy.Parent = held
			end
		end
		base.Parent = held
		held.PrimaryPart = base
		local joint = Instance.new("Motor6D")
		joint.Name, joint.Part0, joint.Part1, joint.C0, joint.Parent = "SwordGrip", rig.RightHand, base, GRIP, base
		held.Parent = rig
	end

	local slot
	for _, v in saves:GetChildren() do if v:IsA("ObjectValue") and v.Name == rig.Name and v:FindFirstChild(CLIP) then slot = v end end
	if not slot then slot = Instance.new("ObjectValue") slot.Name, slot.Parent = rig.Name, saves end
	slot.Value = rig
	local link = Instance.new("ObjectValue") link.Name, link.Value, link.Parent = "AnimSaves", slot, rig
	local mine, clip = slot:FindFirstChild(CLIP), nil
	if mine and mine:GetAttribute("MovementStudy") ~= true then
		clip = mine table.insert(report, rig.Name .. ": kept your edited " .. CLIP)
	else
		if mine then mine:Destroy() end
		clip = bake(who) clip.Parent = slot
		table.insert(report, string.format("%s: %s %.2fs, %d keys", rig.Name, CLIP, T, #clip:GetKeyframes()))
	end
	local copy = clip:Clone() copy.Name, copy.Parent = rig.Name, clips
end

local player = Instance.new("Script")
player.Name, player.RunContext = "PlayFight", Enum.RunContext.Client
player.Source = [==[
-- Plays both fighters' clips together and keeps them on the same frame.
-- Slow motion: change the PlaybackSpeed attribute on this folder.
local AnimationClipProvider = game:GetService("AnimationClipProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local scene = script.Parent
local clips = ReplicatedStorage:WaitForChild(scene.Name .. "Clips")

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

local a, b = load(scene:GetAttribute("RigA")), load(scene:GetAttribute("RigB"))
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
game:GetService("ChangeHistoryService"):SetWaypoint("Build " .. SCENE)
return table.concat(report, "\n")
