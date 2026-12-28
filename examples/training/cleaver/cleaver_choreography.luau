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
local SCENE, CLIP = "SpikedCleaverScene", "CleaverFight"          -- Workspace.<SCENE>, ReplicatedStorage.<SCENE>Clips
local NAME = { A = "Swordsman", B = "Enemy" }
local HOME = { A = -10, B = 5 }                        -- where each rig's root stands on the fight line
local FPS, T = 30, 12.6                                 -- key snapping rate, length in seconds
local CENTER = CFrame.new(20, 0, -60) * CFrame.Angles(0, -math.pi / 2, 0) -- stage origin on the floor; +s runs to world +X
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
-- sword: local +Y = blade, -X = cutting edge, origin = right hand. Studs, at scale 3.6. Spikes along the back, local +X
local TIP, EDGE_OUT = 5.38, 0.8
local SPIKES_AT, SPIKES_SIZE = CFrame.new(0.75, 2.6, 0), V(0.6, 3.8, 0.15)
local FLY = { math.huge, -math.huge } -- the throw: release and catch times, path in the "fly" track {s, y, x, angle}
local BLADE_AT, BLADE_SIZE = CFrame.new(-0.16, 2.95, 0), V(1.24, 4.85, 0.24)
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
		local gap, shoulder = 0.7, chest * V(-1, 0.563, 0) -- slide up the handle when the arm is short
		while gap > 0.4 and (grip - blade.YVector * gap - shoulder).Magnitude > 1.6 do gap -= 0.01 end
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
				if n == "s" then return sword(V(k[2], k[3], -k[4]), V(k[5], k[6], -k[7])) end -- stage axes, whatever way the fighter faces
				if n == "c" or n == "p" or n == "w" then return sword(base:VectorToWorldSpace(V(k[2], k[3], -k[4])), edge) end
				return sword(place(k) - grip, edge)
			end
			local a, b, s = span(f.blade, t, 3)
			blade = aim(a[2]):Lerp(aim(b[2]), s)
			w.Sword = CFrame.new(grip) * blade
			if t > FLY[1] and t < FLY[2] then -- in the air: end over end about its balance point, eased out of and into the hand
				local v = num(f.fly, t, 4)
				local dir = V(0, math.sin(rad(v[4])), -math.cos(rad(v[4])))
				local free = sword(dir, V(0, math.cos(rad(v[4])), math.sin(rad(v[4])))) + V(v[3], v[2], -v[1]) - dir * 2.2
				w.Sword = w.Sword:Lerp(free, math.clamp(math.min(t - FLY[1], FLY[2] - t) / 0.05, 0, 1))
			end
			w.Blade, w.Spikes = w.Sword * BLADE_AT, w.Sword * SPIKES_AT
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
	for _, k in { "body", "side", "turn", "spin", "twist", "chest", "head", "LeftHand", "RightHand", "LeftFoot", "RightFoot", "blade", "fly" } do f[k] = {} end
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
local YOKE = { "c", -1, 0, 0, 0, 1, 0 }                 -- cleaver across the shoulders, behind the neck
local REST = { "c", 0.35, 0.5, -0.8, 0.9, 0, 0.4 }      -- over the right shoulder
local HOLD = { "h" }
local ELBOW = V(0.7, -0.9, 0.1)
local function cut(t, limb, part) table.insert(hits, { t, "A", limb, part or "UpperTorso" }) end
local GUARD_L, GUARD_R = { "c", -0.45, 0.45, 1.0 }, { "c", 0.4, 0.2, 1.4 }
local YL, YR = { "c", -1.6, 1.0, -0.75, pole = V(-0.7, -0.9, 0.1) }, { "c", 1.55, 0.95, -0.85, pole = ELBOW }

-- 0.0 A bored, cleaver across the shoulders. B wound up, hopping on the spot
pose("A", 0, nil, { body = { -10, -0.06, 3, -10 }, chest = { 4 }, head = { 1, -4 }, RH = YR, LH = YL, BL = YOKE, LF = { "g", -9.6, -0.65 }, RF = { "g", -10.4, 0.7 } })
pose("A", 0.45, "s", { body = { -10, -0.02, 4, -12 }, chest = { 6, 3 }, head = { 1, -6, 0, 16 }, RH = YR, LH = YL, BL = YOKE })
pose("A", 0.90, "s", { body = { -10, -0.02, 4, -8 }, chest = { 5, -3 }, head = { 1, -6, 0, -12 }, RH = YR, LH = YL, BL = YOKE })
pose("B", 0, nil, { body = { 5, -0.32, -4, 26 }, chest = { -4, -4 }, head = { 1, 2 }, LH = GUARD_L, RH = GUARD_R, LF = { "g", 4.15, -0.6, out = 30 }, RF = { "g", 5.8, 0.5, out = 5 } })
add("B", "body", { { 0.3, 5, -0.42, -7, 26 }, { 0.6, 4.95, -0.3, -5, 24 } })
-- 0.95 B charges, 1.53 full power right hand into the flat of the blade
pose("B", 1.0, "s", { body = { 5.1, -0.8, -32, -24 }, chest = { -12, -14 }, head = { 1 }, LH = { "c", -0.7, 0.1, 1.1 }, RH = { "c", 1.3, -0.3, -0.3 }, LF = { "g", 4.15, -0.6, out = 20 }, RF = { "g", 5.9, 0.6 } })
dash("B", 1.05, 1.47, 5.1, -4.4)
pose("B", 1.43, "l", { body = { -4.4, -0.3, -34, -30 }, chest = { -6, -26 }, RH = { "c", 1.35, 0.3, -0.3 }, LH = { "c", -0.7, 0.3, 1.1 }, LF = { "p", -0.4, -1.5, 0.8 }, RF = { "p", 0.45, -1.5, -0.5 } })
pose("B", 1.53, "i", { body = { -6.0, -0.5, -24, 30 }, chest = { -6, 24 }, head = { 1 }, RH = { "w", -8.42, 3.15, 0.1 }, LH = { "c", -1.2, -0.2, 0.2 }, LF = { "g", -6.9, -0.7 }, RF = { "g", -4.9, 0.7 } })
table.insert(hits, { 1.53, "B", "RightHand", "Blade" })
pose("B", 1.67, "l", { body = { -6.1, -0.52, -24, 32 }, chest = { -6, 25 }, head = { 1, 8 }, RH = { "w", -8.7, 3.1, 0.1 }, LH = { "c", -1.2, -0.2, 0.2 } })
local WALL = { "w", -0.76, -0.62, 0.12, -0.62, 0.78, 0 }
pose("A", 1.20, "s", { body = { -10, -0.25, 0, -14 }, chest = { 0, -8 }, head = { 1 }, RH = { "c", 1.35, 1.1, 0.35, pole = ELBOW }, BL = { "w", -0.2, 0.97, -0.15, 0.97, 0.2, 0 }, LH = { "c", -1.0, 0.5, 0.9 } })
pose("A", 1.33, "l", { body = { -10.05, -0.35, -4, -12 }, chest = { -2, -6 }, head = { 1 }, RH = { "c", 0.95, 1.1, 1.0 }, BL = { "w", -0.3, 0.94, 0.15, 0.95, 0.3, 0 }, LH = { "c", -0.8, 0.3, 0.9 } })
step("A", "RightFoot", 1.17, 1.37, -10.4, -11.4, 0.75)
pose("A", 1.45, "i", { body = { -10.1, -0.5, -12, -6 }, chest = { -4 }, head = { 1, 4 }, RH = { "c", 0.85, 0.95, 1.05 }, BL = WALL, LH = { "c", -0.75, -0.1, 0.85 }, LF = { "g", -9.2, -0.7 }, RF = { "g", -11.4, 0.75 } })
pose("A", 1.53, "l", { body = { -10.1, -0.52, -12, -6 }, chest = { -4 }, head = { 1, 4 }, RH = { "c", 0.85, 0.95, 1.05 }, BL = WALL, LH = { "c", -0.75, -0.1, 0.85 }, LF = { "g", -9.2, -0.7 }, RF = { "g", -11.4, 0.75 } })
pose("A", 1.67, "o", { body = { -10.4, -0.6, -13, -6 }, chest = { -5 }, head = { 1, 2 }, RH = { "c", 0.85, 1.1, 0.95 }, BL = WALL, LH = { "c", -0.75, -0.1, 0.8 }, LF = { "g", -9.5, -0.7 }, RF = { "g", -11.7, 0.75 } })
-- 1.67 A throws him off the blade
pose("A", 1.77, "i", { body = { -9.7, -0.3, -20, 6 }, chest = { -6, 6 }, head = { 1 }, RH = { "c", 0.85, 1.25, 1.3 }, BL = WALL, LH = { "c", -0.7, 0, 1.3 }, RF = { "g", -11.7, 0.75 } })
step("A", "LeftFoot", 1.67, 1.78, -9.5, -8.4, -0.7)
step("A", "RightFoot", 1.80, 1.97, -11.7, -9.9, 0.75)
pose("B", 1.80, "o", { body = { -4.6, -0.15, 20, -8 }, chest = { 14, -10 }, head = { 0, 12 }, RH = { "c", 1.5, 0.7, 0.7 }, LH = { "c", -1.5, 0.5, 0.6 }, LF = { "p", -0.5, -1.6, 0.6 }, RF = { "g", -4.0, 0.7 } })
pose("B", 2.17, "o", { body = { -1.9, -0.45, 6, 4 }, chest = { 2 }, head = { 0.8, 4 }, RH = { "c", 1.3, -0.1, 0.9 }, LH = { "c", -1.2, 0, 1.0 }, LF = { "g", -2.4, -0.65 }, RF = { "g", -0.7, 0.7 } })

-- 2.0 wind up right, 2.27 flat cut across the ribs
pose("A", 1.90, "l", { body = { -9.2, -0.35, -8, -14 }, chest = { 0, -14 }, head = { 1 }, RH = { "c", 1.05, 0.95, 1.0 }, BL = { "w", 0.15, 0.95, 0.15, 0.7, -0.1, 0.7 }, LH = HOLD })
pose("A", 2.07, "o", { body = { -8.6, -0.55, -10, -44 }, chest = { -4, -32 }, head = { 1 }, RH = { "c", 0.95, 0.35, 0.8 }, BL = { "w", 0.9, 0.12, -0.42, 0.42, 0, 0.9 }, LH = HOLD, LF = { "g", -8.4, -0.7 } })
step("A", "LeftFoot", 2.13, 2.25, -8.4, -5.8, -0.75)
step("A", "RightFoot", 2.10, 2.23, -9.9, -8.2, 0.75)
add("A", "blade", { { 2.20, { "w", 0.98, 0.05, 0.1, -0.1, 0, 0.98 }, "l" } })
local C1 = { "oC", 1.5, 0.05, 0, -1, 0, 0.2 }
pose("A", 2.27, "i", { body = { -7.1, -0.55, -16, 28 }, chest = { -4, 20 }, head = { 1 }, RH = { "c", 0.55, -0.1, 1.3 }, BL = C1, LH = HOLD, LF = { "g", -5.8, -0.75 } })
cut(2.27, "Blade")
pose("A", 2.37, "l", { body = { -6.9, -0.58, -17, 34 }, chest = { -4, 24 }, head = { 1 }, RH = { "c", 0.55, -0.1, 1.3 }, BL = C1, LH = HOLD })
pose("B", 2.27, "s", { body = { -1.7, -0.45, 2, 4 }, chest = { 0 }, head = { 1 }, LH = { "c", -1.0, 0.3, 1.0 }, RH = { "c", 1.0, 0.2, 1.1 }, LF = { "g", -2.4, -0.65 }, RF = { "g", -0.7, 0.7 } })
pose("B", 2.33, "o", { body = { -1.4, -0.4, 0, 0, 18 }, chest = { -10, 26, 20 }, head = { 0, -8, 38 }, LH = { "c", -1.4, 0.6, 0.8 }, RH = { "c", 1.5, 0.3, 0.7 } })
pose("B", 2.63, "o", { body = { -0.2, -0.6, -10, 12, 8 }, chest = { -16, 12, 6 }, head = { 0.3, -8, 10 }, LH = { "c", -1.0, -0.6, 0.9 }, RH = { "c", 0.8, -0.7, 0.9 }, LF = { "g", -1.0, -0.65 }, RF = { "g", 0.9, 0.7 } })

-- 2.37 carries over the top, blade turns: spikes first. 2.80 hooks the shoulder
pose("A", 2.50, "o", { body = { -6.7, -0.45, -10, 46 }, chest = { 0, 28 }, head = { 1 }, RH = { "c", 0.0, 0.1, 1.25 }, BL = { "w", -0.93, 0.2, -0.1, -0.1, 0.3, -0.93 }, LH = HOLD })
pose("A", 2.67, "s", { body = { -6.4, -0.15, 6, -4 }, chest = { 8, -4 }, head = { 1 }, RH = { "c", 0.75, 1.35, 0.6 }, BL = { "w", 0.12, 0.9, -0.4, 0, -0.4, -0.9 }, LH = { "c", -1.2, 0.3, 0.8 } })
add("A", "blade", { { 2.58, { "w", -0.45, 0.8, 0.45, -0.4, 0.2, -0.9 }, "l" } })
add("A", "RightHand", { { 2.58, { "c", 0.45, 1.05, 1.15 }, "l" } })
step("A", "RightFoot", 2.50, 2.75, -8.2, -5.0, 0.75)
local HOOK = { "oC", 0.92, 1.7, 0.6, 0, 1, 0 }
pose("A", 2.80, "i", { body = { -5.9, -0.5, -22, 18 }, chest = { -10, 14 }, head = { 1 }, RH = { "c", 0.65, 0.35, 1.35 }, BL = HOOK, LH = { "c", -1.3, -0.2, 0.3 }, RF = { "g", -5.0, 0.75 }, LF = { "g", -5.8, -0.75 } })
cut(2.80, "Spikes")
pose("B", 2.80, "s", { body = { 0.4, -0.5, -4, 6 }, chest = { -6 }, head = { 0.6 }, LH = { "c", -1.0, 0, 1.0 }, RH = { "c", 0.9, 0, 1.1 } })
pose("B", 2.90, "o", { body = { 0.3, -0.85, -14, 0, 4 }, chest = { -20, -8, 4 }, head = { 0, -24 }, LH = { "c", -1.3, 0.5, 0.7 }, RH = { "c", 1.3, -0.4, 0.9 }, LF = { "g", -0.7, -0.65 }, RF = { "g", 1.3, 0.7 } })
pose("A", 2.92, "l", { body = { -5.9, -0.6, -20, 16 }, chest = { -10, 12 }, head = { 1 }, RH = { "c", 0.7, 0.3, 1.35 }, BL = HOOK, LH = HOLD })
-- 2.92 rips him in, 3.23 headbutt
pose("A", 3.13, "i", { body = { -6.7, -0.55, 16, -30 }, chest = { 10, -18 }, head = { 1, 14 }, RH = { "c", 1.25, 0.1, 0.35 }, BL = { "oC", 0.92, 1.6, 1.2, 0, 1, 0 }, LH = { "c", -1.0, 0.2, 1.0 } })
pose("B", 3.13, "i", { body = { -2.7, -0.1, -34 }, chest = { -10 }, head = { 0.3, 14 }, LH = { "c", -1.2, 0.4, 1.2 }, RH = { "c", 1.2, 0.5, 1.2 }, LF = { "p", -0.5, -1.6, -0.7 }, RF = { "p", 0.5, -1.4, -0.9 } })
pose("A", 3.23, "i", { body = { -5.47, -0.28, -18, -4 }, chest = { -18 }, head = { 0.3, -16 }, RH = { "c", 1.35, -0.5, 0.3 }, BL = { "w", 0.55, 0.1, 0.8, 0, 1, 0 }, LH = { "c", -1.4, -0.7, -0.1 }, LF = { "g", -5.8, -0.75 }, RF = { "g", -6.9, 0.75 } })
step("A", "RightFoot", 2.95, 3.13, -5.0, -6.9, 0.75)
step("A", "RightFoot", 3.43, 3.60, -6.9, -5.9, 0.75)
pose("B", 3.23, "l", { body = { -2.7, -0.3, -10 }, chest = { -6 }, head = { 0.6, 4 }, LH = { "c", -1.2, 0.4, 1.1 }, RH = { "c", 1.2, 0.5, 1.1 }, LF = { "p", -0.5, -1.7, -0.3 }, RF = { "p", 0.5, -1.6, -0.5 } })
table.insert(hits, { 3.23, "A", "Head", "Head" })
pose("A", 3.33, "l", { body = { -5.4, -0.3, -20, -4 }, chest = { -20 }, head = { 0.3, -18 }, RH = { "c", 1.35, -0.5, 0.3 }, BL = { "w", 0.6, 0.08, 0.78, 0, 1, 0 }, LH = { "c", -1.4, -0.7, -0.1 } })
pose("B", 3.30, "o", { body = { -2.3, -0.2, 20 }, chest = { 16 }, head = { 0, 40 }, LH = { "c", -1.6, 0.3, 0.6 }, RH = { "c", 1.6, 0.4, 0.5 }, LF = { "g", -2.4, -0.65 }, RF = { "g", -1.2, 0.7 } })
pose("B", 3.60, "o", { body = { 0.4, -0.5, 8, -6 }, chest = { 6 }, head = { 0.2, 20 }, LH = { "c", -1.4, 0, 0.8 }, RH = { "c", 1.5, 0.1, 0.7 }, LF = { "g", 0.0, -0.65 }, RF = { "g", 1.7, 0.7 } })

-- 3.67 down from the right, 3.93 back up from the left, no pause
step("A", "LeftFoot", 3.40, 3.60, -5.8, -3.4, -0.75)
pose("A", 3.53, "o", { body = { -5.0, -0.3, -4, -32 }, chest = { 4, -26 }, head = { 1 }, RH = { "c", 1.0, 0.75, 0.9 }, BL = { "w", 0.55, 0.8, -0.2, -0.1, 0.3, 0.95 }, LH = HOLD })
local C2 = { "oC", 1.45, 0.75, 0, -1, -0.45, 0.1 }
pose("A", 3.67, "i", { body = { -4.6, -0.55, -20, 28 }, chest = { -8, 20 }, RH = { "c", 0.5, -0.05, 1.3 }, BL = C2, LH = HOLD, RF = { "g", -5.9, 0.75 }, LF = { "g", -3.4, -0.75 } })
cut(3.67, "Blade")
pose("A", 3.73, "l", { body = { -4.5, -0.57, -20, 32 }, chest = { -8, 22 }, RH = { "c", 0.5, -0.05, 1.3 }, BL = C2, LH = HOLD })
pose("B", 3.67, "l", { body = { 0.8, -0.5, 4, -4 }, chest = { 4 }, head = { 0.3, 12 }, LH = { "c", -1.4, 0.1, 0.8 }, RH = { "c", 1.4, 0.2, 0.8 } })
pose("B", 3.75, "o", { body = { 1.0, -0.7, 0, 0, 16 }, chest = { -8, 30, 20 }, head = { 0, -8, 40 }, LH = { "c", -1.4, 0.7, 0.7 }, RH = { "c", 1.6, 0, 0.6 }, LF = { "g", 0.4, -0.65 }, RF = { "g", 2.0, 0.7 } })
pose("A", 3.83, "o", { body = { -4.0, -0.62, -18, 44 }, chest = { -6, 28 }, RH = { "c", -0.2, -0.3, 1.2 }, BL = { "w", -0.9, -0.05, 0.3, -0.3, 0.2, -0.9 }, LH = HOLD })
step("A", "RightFoot", 3.75, 3.92, -5.9, -2.3, 0.75)
add("A", "blade", { { 3.88, { "w", -0.9, -0.2, 0.3, 0.3, 0.4, 0.85 }, "l" } })
local C3 = { "oC", -1.2, -0.95, 0, 0.7, 0.75, 0.1 }
pose("A", 3.93, "i", { body = { -3.3, -0.5, -16, -16 }, chest = { -4, -12 }, RH = { "c", 0.5, -0.1, 1.35 }, BL = C3, LH = { "c", -1.5, -0.35, -0.1 } })
cut(3.93, "Blade")
pose("A", 4.00, "l", { body = { -3.2, -0.52, -16, -20 }, chest = { -4, -16 }, RH = { "c", 0.5, -0.1, 1.35 }, BL = C3, LH = { "c", -1.5, -0.35, -0.1 } })
pose("B", 3.93, "s", { body = { 2.0, -0.5, 2, 0, 4 }, chest = { 2, 8, 4 }, head = { 0.3, 6, 8 }, LH = { "c", -1.3, 0.3, 0.8 }, RH = { "c", 1.5, 0.1, 0.7 }, LF = { "g", 1.5, -0.65 }, RF = { "g", 3.0, 0.7 } })
pose("B", 4.02, "o", { body = { 2.3, -0.35, 8, 0, -14 }, chest = { 12, -30, -16 }, head = { 0, 22, -36 }, LH = { "c", -1.6, 0.5, 0.5 }, RH = { "c", 1.4, 0.9, 0.6 } })
pose("B", 4.37, "s", { body = { 2.6, -0.5, -8 }, chest = { -14 }, head = { 0.3, -14 }, LH = { "c", -1.3, -0.6, 0.7 }, RH = { "c", 1.3, -0.6, 0.7 }, LF = { "g", 2.0, -0.65 }, RF = { "g", 3.6, 0.7 } })

-- 4.17 low coil, 4.43 spikes scoop him up, over the top, and into the floor behind at 5.07
pose("A", 4.17, "o", { body = { -3.1, -0.45, -6, -36 }, chest = { 0, -28 }, head = { 1 }, RH = { "c", 1.0, 0.2, 0.8 }, BL = { "w", 0.92, 0.3, -0.2, 0.2, -0.2, -0.95 }, LH = HOLD })
step("A", "LeftFoot", 4.05, 4.25, -3.4, -1.4, -0.8)
pose("A", 4.33, "s", { body = { -3.0, -0.95, -28, -44 }, chest = { -10, -24 }, head = { 1 }, RH = { "c", 0.95, -0.35, 0.8 }, BL = { "w", 0.92, 0, -0.35, -0.35, 0.1, -0.92 }, LH = HOLD, LF = { "g", -1.4, -0.8 }, RF = { "g", -3.9, 0.8 } })
step("A", "RightFoot", 4.13, 4.30, -2.3, -3.9, 0.8)
local SCOOP = { "oC", 1.45, -0.85, 0, 0.75, -0.65, 0 }
pose("A", 4.43, "i", { body = { -2.6, -0.75, -16, 22 }, chest = { -6, 16 }, head = { 1 }, RH = { "c", 0.5, -0.35, 1.3 }, BL = SCOOP, LH = HOLD })
cut(4.43, "Spikes")
pose("A", 4.50, "l", { body = { -2.5, -0.72, -15, 24 }, chest = { -6, 17 }, head = { 1 }, RH = { "c", 0.5, -0.3, 1.3 }, BL = SCOOP, LH = HOLD })
pose("B", 4.43, "s", { body = { 2.6, -0.5, -10 }, chest = { -14 }, head = { 0.3, -14 }, LH = { "c", -1.3, -0.6, 0.7 }, RH = { "c", 1.3, -0.6, 0.7 }, LF = { "g", 2.0, -0.65 }, RF = { "g", 3.6, 0.7 } })
fold("B", 4.50, "o", { 2.4, 0.2, -40, 0, 6 }, { -40 })
pose("A", 4.60, "l", { body = { -2.5, -0.35, -2, 4 }, chest = { 4, 2 }, head = { 1, 12 }, RH = { "c", 0.3, 0.7, 1.1 }, BL = { "s", 0, 0.62, 0.78, 0, -0.78, 0.62 }, LH = HOLD })
fold("B", 4.60, "l", { 1.6, 5.2, -125 }, { -30 })
pose("A", 4.73, "l", { body = { -2.5, 0.1, 10 }, chest = { 8 }, head = { 0.4, 26 }, RH = { "c", 0.25, 1.45, 0.5 }, BL = { "s", 0, 0.99, 0.1, 0, -0.1, 0.99 }, LH = HOLD, LF = { "p", -0.6, -1.8, 0.2 }, RF = { "p", 0.6, -1.8, -0.1 } })
fold("B", 4.73, "l", { -3.5, 7.7, -180 }, { -26 })
add("A", "turn", { { 4.70, 0 }, { 4.93, 180, "s" }, { 12.6, 180 } })
pose("A", 4.93, "l", { body = { -2.6, 0.2, 2 }, chest = { 4 }, head = { 1 }, RH = { "c", 0.2, 1.3, 0.9 }, BL = { "s", 0, 0.8, -0.6, 0, 0.6, 0.8 }, LH = HOLD, LF = { "p", -0.6, -1.7, 0.5 }, RF = { "p", 0.6, -1.7, -0.4 } })
fold("B", 4.93, "l", { -7.7, 5.5, -233 }, { -22 })
local PIN = { "s", 0, -0.04, -1, 0, 1, -0.04 }
pose("A", 5.07, "i", { body = { -2.9, -0.85, -26 }, chest = { -14 }, head = { 1 }, RH = { "c", 0.05, 0.1, 1.4 }, BL = PIN, LH = HOLD, LF = { "g", -4.2, -0.85 }, RF = { "g", -1.6, 0.85 } })
pose("A", 5.37, "o", { body = { -2.9, -0.95, -28 }, chest = { -16 }, head = { 1 }, RH = { "c", 0.05, 0.1, 1.38 }, BL = PIN, LH = HOLD, LF = { "g", -4.2, -0.85 }, RF = { "g", -1.6, 0.85 } })
local FLAT_LH, FLAT_RH, FLAT_LF, FLAT_RF = { "c", -2.1, -0.4, 0.05, pole = V(-0.8, -0.6, -0.5) }, { "c", 2.1, -0.5, 0.05, pole = V(0.8, -0.6, -0.5) }, { "p", -0.6, -1.95, 0.1 }, { "p", 0.6, -1.85, 0.3 }
pose("B", 5.07, "i", { body = { -9.4, -1.4, -272 }, chest = { 0 }, head = { 0 }, LH = FLAT_LH, RH = FLAT_RH, LF = { "p", -0.6, -1.5, 1.0 }, RF = { "p", 0.6, -1.4, 1.1 } })
cut(5.07, "Spikes")
pose("B", 5.17, "h", { body = { -9.4, -1.4, 88 } })
pose("B", 5.17, "l", { chest = { 0 }, head = { 0 }, LH = FLAT_LH, RH = FLAT_RH, LF = { "p", -0.6, -1.4, 1.1 }, RF = { "p", 0.6, -1.3, 1.2 } })
-- bounces off the floor, spins flat, skids away
add("B", "turn", { { 5.20, 0 }, { 5.60, 180, "l" }, { 12.6, 180 } })
pose("B", 5.40, "o", { body = { -12.2, 1.4, 94 }, chest = { 12 }, head = { 0, 12 }, LH = { "c", -1.6, 0.6, 0.4 }, RH = { "c", 1.6, 0.4, 0.5 }, LF = { "p", -0.6, -1.7, 0.6 }, RF = { "p", 0.6, -1.5, 0.8 } })
pose("B", 5.63, "i", { body = { -14.2, -1.45, 89 }, chest = { 0 }, head = { 0 }, LH = FLAT_LH, RH = FLAT_RH, LF = FLAT_LF, RF = FLAT_RF })
pose("B", 5.90, "o", { body = { -15.6, -1.45, 89 }, chest = { 0 }, head = { 0 }, LH = FLAT_LH, RH = FLAT_RH, LF = FLAT_LF, RF = FLAT_RF })
pose("B", 6.13, "s", { body = { -15.8, -1.1, 26, 14 }, chest = { -26, 10 }, head = { 0.5, -10 }, LH = { "c", -1.2, -0.8, 0.7 }, RH = { "c", 1.4, -1.1, -0.3 }, LF = { "g", -14.4, -0.7 }, RF = { "g", -14.7, 0.6 } })
pose("B", 6.43, "s", { body = { -16.0, -0.75, -16, 8 }, chest = { -16, 6 }, head = { 1, -4 }, LH = { "c", -0.6, -0.7, 0.9 }, RH = { "c", 1.0, -0.9, 0.7 }, LF = { "g", -15.0, -0.7 }, RF = { "g", -16.8, 0.6 } })
pose("B", 6.60, "s", { body = { -16.1, -0.5, -2, 4 }, chest = { 0 }, head = { 1, 6 }, LH = { "c", -0.6, 0.8, 1.0 }, RH = { "c", 0.7, 0.6, 1.1 }, LF = { "g", -15.0, -0.7 }, RF = { "g", -16.8, 0.6 } })

-- 5.4 stands, aims with the open hand, 6.33 THROWS it
pose("A", 5.63, "s", { body = { -2.7, -0.25, 2, -26 }, chest = { 2, -14 }, head = { 1 }, RH = { "c", 1.3, 0.2, 0.8 }, BL = { "w", 0.95, 0.2, 0.1, -0.2, 0.97, 0 }, LH = { "c", -0.9, 0.2, 1.0 }, LF = { "g", -3.4, -0.8 }, RF = { "g", -1.6, 0.85 } })
pose("A", 5.93, "s", { body = { -2.2, -0.4, 12, -40 }, chest = { 8, -20 }, head = { 1 }, RH = { "c", 1.2, 1.2, 0.0 }, BL = { "w", 0.35, 0.5, -0.8, 0, 0.85, 0.5 }, LH = { "c", -0.7, 0.6, 1.4 } })
pose("A", 6.17, "s", { body = { -1.9, -0.6, 16, -48 }, chest = { 12, -24 }, head = { 1 }, RH = { "c", 1.25, 1.2, -0.2 }, BL = { "w", 0.35, 0.36, -0.86, 0, 0.92, 0.38 }, LH = { "c", -0.7, 0.65, 1.4 } })
step("A", "LeftFoot", 5.43, 5.60, -4.2, -3.4, -0.8)
step("A", "LeftFoot", 6.17, 6.32, -3.4, -5.6, -0.75)
step("A", "RightFoot", 6.22, 6.33, -1.6, -2.7, 0.85)
add("A", "body", { { 6.25, -2.9, -0.55, 0, -30, 0, "s" } })
pose("A", 6.33, "i", { body = { -4.3, -0.55, -26, 28 }, chest = { -14, 22 }, head = { 1 }, RH = { "c", 0.65, 0.75, 1.4 }, BL = { "w", 0, 0.5, 0.87, 0, -0.87, 0.5 }, LH = { "c", -1.3, -0.5, -0.1 }, LF = { "g", -5.6, -0.75 }, RF = { "g", -2.7, 0.85 } })
pose("A", 6.45, "o", { body = { -5.0, -0.7, -40, 40 }, chest = { -20, 26 }, head = { 1 }, RH = { "c", -0.2, -0.6, 1.1 }, LH = { "c", -1.4, -0.6, -0.4 }, LF = { "g", -5.6, -0.75 }, RF = { "g", -3.6, 0.85 } })
FLY[1], FLY[2] = 6.33, 7.17
add("A", "fly", { { 6.33, -8.6, 4.6, 0.3, 150 }, { 6.63, -14.85, 3.4, 0, 810, "l" }, { 6.73, -14.9, 3.4, 0, 818, "l" }, { 7.17, -15.2, 15.0, 0.2, 80, "o" } })
cut(6.63, "Blade")
-- 6.5 already sprinting after it, jumps, 7.17 takes it out of the air
dash("A", 6.47, 6.87, -5.0, -12.0)
pose("A", 6.90, "l", { body = { -12.5, -0.8, -24 }, chest = { -10 }, head = { 1, 20 }, RH = { "c", 1.2, -0.9, -0.3 }, LH = { "c", -1.2, -0.9, -0.3 }, LF = { "g", -13.0, -0.7 }, RF = { "g", -11.6, 0.7 } })
add("A", "RightHand", { { 6.95, { "c", 1.45, 0.1, 1.0 }, "l" } })
pose("A", 7.00, "l", { body = { -13.2, 2.2, -8 }, chest = { 2 }, head = { 0, 30 }, RH = { "c", 1.0, 1.3, 0.6 }, LH = { "c", -1.2, -0.3, 0.4 }, LF = { "p", -0.45, -1.8, -0.2 }, RF = { "p", 0.45, -1.0, 0.7 } })
pose("A", 7.17, "o", { body = { -14.6, 8.2, 4 }, chest = { 6 }, head = { 0, 30 }, RH = { "c", 0.75, 1.5, 0.55 }, BL = { "w", 0, 0.98, -0.17, 0, 0.17, 0.98 }, LH = { "c", -1.0, 0.8, 0.7 }, LF = { "p", -0.45, -1.7, -0.4 }, RF = { "p", 0.45, -1.0, 0.75 } })
pose("B", 6.63, "l", { body = { -16.1, -0.5, -2, 4 }, chest = { 0 }, head = { 1, 6 }, LH = { "c", -0.6, 0.8, 1.0 }, RH = { "c", 0.7, 0.6, 1.1 }, LF = { "g", -15.0, -0.7 }, RF = { "g", -16.8, 0.6 } })
pose("B", 6.70, "o", { body = { -16.4, -0.2, 14 }, chest = { 16 }, head = { 0, 34 }, LH = { "c", -1.6, 0.5, 0.6 }, RH = { "c", 1.6, 0.4, 0.6 }, LF = { "p", -0.5, -1.7, 0.4 }, RF = { "p", 0.5, -1.6, 0.6 } })
pose("B", 7.00, "o", { body = { -18.0, 5.6, 50 }, chest = { 18 }, head = { 0, 26 }, LH = { "c", -1.6, -0.6, 0.7 }, RH = { "c", 1.6, -0.5, 0.8 }, LF = { "p", -0.5, -1.8, 0.2 }, RF = { "p", 0.5, -1.6, 0.5 } })
pose("B", 7.40, "s", { body = { -19.4, 7.8, 76 }, chest = { 14 }, head = { 0, 18 }, LH = { "c", -1.6, 0.3, 0.6 }, RH = { "c", 1.6, 0.4, 0.6 }, LF = { "p", -0.5, -1.6, 0.6 }, RF = { "p", 0.5, -1.3, 0.9 } })
-- 7.2 full turn in the air, 7.60 cleaves him out of the sky
add("A", "spin", { { 7.20, 0 }, { 7.50, 360, 0, "s" }, { 7.53, 0, 0, "h" } })
pose("A", 7.37, "s", { body = { -15.0, 10.0, 6 }, chest = { 8 }, head = { 1 }, RH = { "c", 0.55, 1.3, 0.75 }, BL = { "p", 0.35, 0.75, -0.55, 0, 0.6, 0.8 }, LH = HOLD, LF = { "p", -0.45, -1.0, 0.75 }, RF = { "p", 0.45, -1.2, 0.3 } })
pose("A", 7.50, "s", { body = { -15.2, 10.3, 18 }, chest = { 15 }, head = { 1 }, RH = { "c", 0.55, 1.3, 0.65 }, BL = { "p", 0.5, 0.4, -0.76, 0, 0.9, 0.42 }, LH = HOLD, LF = { "p", -0.5, -1.5, -0.6 }, RF = { "p", 0.5, -1.2, -0.95 } })
add("A", "blade", { { 7.567, { "w", 0.15, 0.9, 0.4, 0, -0.4, 0.9 }, "l" } })
add("A", "RightHand", { { 7.567, { "c", 0.35, 1.15, 1.15 }, "l" } })
local C5 = { "oC", 0, 1.28, 0, 0, -1, 0.1 }
pose("A", 7.60, "i", { body = { -15.4, 9.4, -34 }, chest = { -18 }, head = { 1 }, RH = { "c", 0.1, 0.35, 1.4 }, BL = C5, LH = HOLD, LF = { "p", -0.5, -1.5, -0.5 }, RF = { "p", 0.5, -1.3, 0.5 } })
cut(7.60, "Blade")
pose("A", 7.70, "l", { body = { -15.5, 9.2, -38 }, chest = { -20 }, head = { 1 }, RH = { "c", 0.1, 0.3, 1.4 }, BL = C5, LH = HOLD })
pose("B", 7.60, "s", { body = { -19.6, 7.7, 78 }, chest = { 12 }, head = { 0, 18 }, LH = { "c", -1.6, 0.4, 0.6 }, RH = { "c", 1.6, 0.5, 0.6 }, LF = { "p", -0.5, -1.5, 0.7 }, RF = { "p", 0.5, -1.2, 1.0 } })
pose("B", 7.67, "o", { body = { -19.7, 7.1, 86 }, chest = { -34 }, head = { 0, -24 }, LH = { "c", -1.4, 0.4, 1.3 }, RH = { "c", 1.4, 0.5, 1.3 }, LF = { "p", -0.5, -1.1, 1.3 }, RF = { "p", 0.5, -0.9, 1.4 } })
pose("B", 7.70, "l", { body = { -19.7, 7.0, 87 }, chest = { -35 } })
pose("B", 7.83, "i", { body = { -20.8, -1.4, 88 }, chest = { 0 }, head = { 0 }, LH = FLAT_LH, RH = FLAT_RH, LF = { "p", -0.6, -1.5, 1.0 }, RF = { "p", 0.6, -1.4, 1.1 } })
pose("B", 7.90, "l", { body = { -21.0, -1.4, 88 }, chest = { 0 }, LH = FLAT_LH, RH = FLAT_RH, LF = { "p", -0.6, -1.4, 1.1 }, RF = { "p", 0.6, -1.3, 1.2 } })
pose("B", 8.07, "o", { body = { -22.4, 0.5, 96 }, chest = { 14 }, head = { 0, 12 }, LH = { "c", -1.6, 0.6, 0.4 }, RH = { "c", 1.6, 0.4, 0.5 }, LF = { "p", -0.6, -1.7, 0.6 }, RF = { "p", 0.6, -1.5, 0.8 } })
pose("B", 8.27, "i", { body = { -23.8, -1.45, 89 }, chest = { 0 }, head = { 0 }, LH = FLAT_LH, RH = FLAT_RH, LF = FLAT_LF, RF = FLAT_RF })
pose("B", 8.57, "o", { body = { -24.8, -1.45, 89 }, chest = { 0 }, head = { 0 }, LH = FLAT_LH, RH = FLAT_RH, LF = FLAT_LF, RF = FLAT_RF })
local DOWN = { "w", 0.1, -0.03, 0.99, 0, -0.99, -0.03 }
pose("A", 7.87, "s", { body = { -15.6, 5.4, -30 }, chest = { -14 }, head = { 1 }, RH = { "c", 0.1, -0.2, 1.4 }, BL = { "w", 0, -0.3, 0.95, 0, -0.95, -0.3 }, LH = HOLD, LF = { "p", -0.5, -1.6, 0.2 }, RF = { "p", 0.5, -1.6, -0.3 } })
pose("A", 8.03, "l", { body = { -15.7, 0.8, -32 }, LF = { "p", -0.6, -1.65, 0.7 }, RF = { "p", 0.6, -1.65, -0.5 } })
pose("A", 8.10, "l", { body = { -15.8, -0.95, -34 }, chest = { -18 }, head = { 1 }, RH = { "c", 0.05, -0.35, 1.3 }, BL = DOWN, LH = HOLD, LF = { "g", -16.8, -0.8 }, RF = { "g", -14.6, 0.8 } })
pose("A", 8.43, "s", { body = { -15.8, -0.85, -28 }, chest = { -16 }, head = { 1 }, RH = { "c", 0.3, -0.35, 1.35 }, BL = DOWN, LH = HOLD, LF = { "g", -16.8, -0.8 }, RF = { "g", -14.6, 0.8 } })

-- 8.5 cleaver on the shoulder, walks him down
pose("A", 8.80, "s", { body = { -16.4, -0.12, 0, -14 }, chest = { 0, 2 }, head = { 1, -4 }, RH = { "c", 1.3, 0.35, 1.0 }, BL = REST, LH = { "c", -1.45, -1.05, 0.2 } })
step("A", "RightFoot", 8.60, 8.90, -14.6, -17.8, 0.65)
step("A", "LeftFoot", 8.97, 9.27, -16.8, -19.0, -0.75)
pose("A", 9.30, "s", { body = { -18.2, -0.12, 0, -8 }, chest = { 0, -2 }, head = { 1, -6, 0, 8 }, RH = { "c", 1.3, 0.35, 1.0 }, BL = REST, LH = { "c", -1.4, -1.0, 0.35 } })
pose("B", 8.93, "s", { body = { -24.9, -1.4, 82 }, chest = { -10, 10 }, head = { 0.3, -14 }, LH = { "c", -1.4, -0.3, 0.8, pole = V(-1, -0.3, -0.2) }, RH = { "c", 1.7, -0.8, 0.2, pole = V(1, -0.2, -0.4) }, LF = { "p", -0.6, -1.8, 0.4 }, RF = { "p", 0.6, -1.3, 0.9 } })
pose("B", 9.30, "s", { body = { -24.9, -1.15, 24, 14 }, chest = { -24, 10 }, head = { 0.5, -10 }, LH = { "c", -1.2, -0.8, 0.7 }, RH = { "c", 1.4, -1.1, -0.3 }, LF = { "g", -23.5, -0.7 }, RF = { "g", -23.8, 0.6 } })
pose("B", 9.73, "s", { body = { -24.6, -0.95, -24, 8 }, chest = { -26, 6 }, head = { 0.7, -4 }, LH = { "c", -0.5, -0.9, 0.9 }, RH = { "c", 1.0, -1.1, 0.7 }, LF = { "g", -23.7, -0.7 }, RF = { "g", -25.4, 0.6 } })
pose("B", 10.13, "s", { body = { -24.6, -0.5, -12, 6 }, chest = { -16, 4 }, head = { 1 }, LH = { "c", -0.9, -0.4, 0.9 }, RH = { "c", 1.2, -0.8, 0.6 }, LF = { "g", -23.7, -0.7 }, RF = { "g", -25.4, 0.6 } })
pose("B", 10.43, "s", { body = { -24.5, -0.45, 2, 4 }, chest = { 2 }, head = { 1, 6 }, LH = { "c", -0.6, 0.6, 1.0 }, RH = { "c", 0.8, 0.4, 1.1 }, LF = { "g", -23.7, -0.7 }, RF = { "g", -25.4, 0.6 } })

-- 9.6 two hands, plants, coils the whole body and holds it. 10.50 swings through him
pose("A", 9.67, "s", { body = { -18.0, -0.35, 0, -30 }, chest = { 0, -18 }, head = { 1 }, RH = { "c", 0.85, 0.45, 1.0 }, BL = { "w", 0.7, 0.6, -0.4, 0.3, 0.25, 0.9 }, LH = HOLD })
pose("A", 9.97, "s", { body = { -17.7, -0.6, 2, -52 }, chest = { 2, -32 }, head = { 1 }, RH = { "c", 0.7, 0.35, 1.0 }, BL = { "w", 0.6, 0.35, -0.72, 0.75, 0, 0.62 }, LH = HOLD, LF = { "g", -19.0, -0.75 }, RF = { "g", -16.8, 0.85 } })
step("A", "RightFoot", 9.47, 9.73, -17.8, -16.8, 0.85)
pose("A", 10.37, "s", { body = { -17.5, -0.75, 4, -60 }, chest = { 2, -38 }, head = { 1 }, RH = { "c", 0.65, 0.35, 0.95 }, BL = { "w", 0.42, 0.35, -0.84, 0.88, 0, 0.44 }, LH = HOLD })
step("A", "RightFoot", 10.40, 10.50, -16.8, -18.0, 0.85)
step("A", "LeftFoot", 10.30, 10.45, -19.0, -20.7, -0.75)
pose("A", 10.45, "l", { body = { -18.7, -0.7, -8, -20 }, chest = { -2, -22 }, head = { 1 }, RH = { "c", 0.7, 0.1, 1.15 }, BL = { "w", 0.99, 0.05, -0.05, 0.05, 0, 0.99 }, LH = HOLD })
local C6 = { "oC", 1.5, 0, 0, -1, 0, 0.2 }
pose("A", 10.50, "l", { body = { -19.3, -0.6, -14, 28 }, chest = { -3, 22 }, head = { 1 }, RH = { "c", 0.55, -0.1, 1.3 }, BL = C6, LH = HOLD, LF = { "g", -20.7, -0.75 }, RF = { "g", -18.0, 0.85 } })
cut(10.50, "Blade")
pose("A", 10.70, "l", { body = { -19.6, -0.66, -17, 38 }, chest = { -4, 28 }, head = { 1 }, RH = { "c", 0.5, -0.1, 1.3 }, BL = C6, LH = HOLD })
pose("A", 10.80, "o", { body = { -19.9, -0.55, -12, 62 }, chest = { 0, 36 }, head = { 1 }, RH = { "c", -0.25, 0.3, 1.15 }, BL = { "w", -0.85, 0.35, -0.35, -0.4, 0, -0.9 }, LH = HOLD, RF = { "g", -18.8, 0.85 } })
pose("A", 11.37, "s", { body = { -19.9, -0.5, -10, 66 }, chest = { 0, 38 }, head = { 1 }, RH = { "c", -0.25, 0.35, 1.15 }, BL = { "w", -0.8, 0.4, -0.42, -0.45, 0, -0.88 }, LH = HOLD, LF = { "g", -20.7, -0.75 }, RF = { "g", -18.8, 0.85 } })
pose("B", 10.50, "l", { body = { -24.5, -0.45, 2, 4 }, chest = { 2 }, head = { 1, 6 }, LH = { "c", -0.6, 0.6, 1.0 }, RH = { "c", 0.8, 0.4, 1.1 }, LF = { "g", -23.7, -0.7 }, RF = { "g", -25.4, 0.6 } })
pose("B", 10.57, "o", { body = { -24.6, -0.1, -4, 0, 24 }, chest = { -18, 30, 22 }, head = { 0, -14, 40 }, LH = { "c", -1.3, 0.5, 1.0 }, RH = { "c", 1.5, 0.5, 0.8 }, LF = { "p", -0.6, -1.15, 0.9 }, RF = { "p", 0.5, -1.4, 0.9 } })
pose("B", 10.70, "l", { body = { -24.9, 0, -6, 0, 28 }, chest = { -20, 32, 24 }, head = { 0, -14, 42 }, LH = { "c", -1.3, 0.5, 1.0 }, RH = { "c", 1.5, 0.5, 0.8 }, LF = { "p", -0.6, -1.15, 0.9 }, RF = { "p", 0.5, -1.4, 0.9 } })
-- blown off the stage: flat spin, bounce, bounce, skid
fold("B", 10.80, "l", { -29.6, 1.2, 40 }, { -40 })
add("B", "spin", { { 10.77, 0 }, { 11.27, 720, 0, "l" }, { 11.30, 0, 0, "h" } })
pose("B", 11.00, "l", { body = { -37.0, 2.6, 78 }, chest = { -10 }, head = { 0, 10 }, LH = { "c", -1.7, 0.6, 0.4 }, RH = { "c", 1.7, 0.6, 0.4 }, LF = { "p", -0.6, -1.7, 0.5 }, RF = { "p", 0.6, -1.5, 0.7 } })
pose("B", 11.27, "l", { body = { -43.6, -1.4, 88 }, chest = { 0 }, head = { 0 }, LH = FLAT_LH, RH = FLAT_RH, LF = FLAT_LF, RF = FLAT_RF })
pose("B", 11.47, "o", { body = { -46.6, 0.3, 96 }, chest = { 14 }, head = { 0, 12 }, LH = { "c", -1.6, 0.6, 0.4 }, RH = { "c", 1.6, 0.4, 0.5 }, LF = { "p", -0.6, -1.7, 0.6 }, RF = { "p", 0.6, -1.5, 0.8 } })
pose("B", 11.67, "i", { body = { -48.6, -1.45, 89 }, chest = { 0 }, head = { 0 }, LH = FLAT_LH, RH = FLAT_RH, LF = FLAT_LF, RF = FLAT_RF })
pose("B", 12.00, "o", { body = { -50.0, -1.45, 89 }, chest = { 0 }, head = { 0, 0, 14 }, LH = FLAT_LH, RH = FLAT_RH, LF = FLAT_LF, RF = FLAT_RF })
-- 11.4 up, over the head, back across the shoulders: same pose he started in
add("A", "blade", { { 11.57, { "w", -0.5, 0.8, 0.4, 0.3, 0.2, -0.9 }, "l" }, { 11.93, { "c", -0.12, 0.98, -0.2, 1, 0.12, 0 }, "s" } })
add("A", "RightHand", { { 11.57, { "c", 0.35, 1.1, 1.15 }, "l" }, { 11.93, { "c", 1.5, 1.15, -0.75, pole = ELBOW }, "s", ELBOW } })
step("A", "RightFoot", 11.43, 11.75, -18.8, -19.2, 0.7)
pose("A", 11.77, "s", { body = { -20.0, -0.1, 4, 6 }, chest = { 6, 4 }, head = { 1, -2 }, RH = { "c", 1.2, 1.35, 0.35, pole = ELBOW }, BL = { "w", -0.2, 0.97, -0.15, 0.97, 0.2, 0 }, LH = { "c", -1.4, 0.3, 0.5 }, LF = { "g", -20.7, -0.75 } })
pose("A", 12.10, "s", { body = { -20.0, -0.04, 3, -8 }, chest = { 4 }, head = { 1, -4, 0, 4 }, RH = YR, LH = YL, BL = YOKE })
pose("A", 12.57, "s", { body = { -20.0, -0.02, 4, -10 }, chest = { 5, 2 }, head = { 1, -5, 0, 12 }, RH = YR, LH = YL, BL = YOKE, LF = { "g", -20.7, -0.75 }, RF = { "g", -19.2, 0.7 } })

-- named moments, written into the clip as KeyframeMarkers for sounds, effects or camera
local MARKS = {
	{ 1.07, "Dash", "Enemy" }, { 1.53, "Block", "" }, { 1.77, "Shove", "" }, { 2.27, "Hit", "Cut" }, { 2.80, "Hit", "Hook" }, { 2.93, "Yank", "" }, { 3.23, "Hit", "Headbutt" },
	{ 3.67, "Hit", "Cut" }, { 3.93, "Hit", "Cut" }, { 4.43, "Hit", "Scoop" }, { 5.07, "Slam", "OverTheTop" }, { 6.33, "Throw", "" }, { 6.50, "Dash", "Swordsman" }, { 6.63, "Hit", "ThrownCleaver" },
	{ 6.93, "Jump", "" }, { 7.17, "Catch", "" }, { 7.60, "Hit", "AirCleave" }, { 7.83, "Slam", "Crater" }, { 8.10, "Land", "" }, { 9.97, "Charge", "" }, { 10.50, "Finisher", "" }, { 11.27, "Bounce", "" },
}

---------------------------------------------------------------- check
for _, f in F do for _, keys in f do finish(keys) end end
-- HIT depth: about 0 to 0.5 touches, below 0 misses, above 0.8 sinks in. The rest lists frames to look at.
local SIZE={UpperTorso=V(2,1.6,1),LowerTorso=V(2,.4,1),Head=V(1.2,1.2,1.2),Blade=BLADE_SIZE,Spikes=SPIKES_SIZE,Sword=V(.1,.1,.1)}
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
  local w,n=0 for pa,ca in a do for pb,cb in b do if pa=="Sword" or pa=="Spikes" then continue end local d=sat(ca,SIZE[pa],cb,SIZE[pb]) if d>w then w=d n="A."..pa.."/B."..pb end end end
  for _,p in {"Head","UpperTorso","LowerTorso","LeftUpperLeg","RightUpperLeg","LeftLowerLeg","RightLowerLeg"} do local d=sat(a.Blade,SIZE.Blade,a[p],SIZE[p]) if d>.15 then table.insert(own,string.format("%.2f %s %.1f",t,p,d)) end end
  local g=(a.LeftHand.Position-a.Sword*V(0,-.55,0)).Magnitude local ka,kb=span(F.A.LeftHand,t,3) if ka[2][1]=="h" and kb[2][1]=="h" and g>.45 then table.insert(loose,string.format("%.2f %.2f",t,g)) end
  if w>.5 then table.insert(worst,string.format("%.2f %s %.1f",t,n:gsub("Upper","U"):gsub("Lower","L"),w)) end
  for who,r in {A=a,B=b} do for p,cf in r do local s=SIZE[p]/2 local low=cf.Position.Y-math.abs(cf.XVector.Y)*s.X-math.abs(cf.YVector.Y)*s.Y-math.abs(cf.ZVector.Y)*s.Z if low<((p=="Blade" or p=="Spikes") and -.6 or -.2) then table.insert(ground,string.format("%.2f %s.%s %.2f",t,who,(p:gsub("Upper","U"):gsub("Lower","L")),low)) end end
   if prev then for p,cf in r do local rel=cf if p:find("Arm") or p:find("Leg") then local _,ang=(prev[who][p].Rotation:Inverse()*cf.Rotation):ToAxisAngle() ang=math.deg(math.abs(ang)) if ang>135 then table.insert(pops,string.format("%.2f:%s.%s %d",t,who,p,ang)) end end end end end
  for k,o in over do if o>.3 then table.insert(ov,string.format("%.2f:%s +%.2f",t,k,o)) end end
  prev={A=a,B=b} end
 table.insert(out,"OVERLAP over 0.5 studs, frames "..#worst.." | "..table.concat(worst," | ")) table.insert(out,"BELOW FLOOR, frames "..#ground.." | "..table.concat(ground," | "))
table.insert(out,"BLADE IN OWN BODY "..#own.." | "..table.concat(own," | ")) table.insert(out,"LEFT HAND OFF HANDLE "..#loose.." | "..table.concat(loose," | "))
 for _,h in hits do if h[3]=="Blade" or h[3]=="Spikes" then local t=math.round(h[1]*FPS)/FPS local p,q=solve("A",t-1/60),solve("A",t) local v=q.Sword*V(0,4,0)-p.Sword*V(0,4,0) table.insert(out,string.format("EDGE %.2f leads %.2f speed %.0f studs/s",t,((h[3]=="Blade" and -1 or 1)*q.Sword.XVector):Dot(v.Unit),v.Magnitude*60)) end end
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
	if w.Sword then out.SwordRoot = GRIP:Inverse() * (w.RightHand:Inverse() * w.Sword):Orthonormalize() end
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
			for _, m in MARKS do
				if who == "A" and math.round(m[1] * 30) * 2 == i then
					local marker = Instance.new("KeyframeMarker") marker.Name, marker.Value = m[2], m[3]
					kf.Name = m[2] kf:AddMarker(marker)
				end
			end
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
		local held = Instance.new("Model") held.Name = "SpikedCleaver"
		local base = Instance.new("Part")
		base.Name, base.Size, base.Transparency, base.Massless, base.CanCollide, base.CanTouch, base.CanQuery = "SwordRoot", V(0.2, 0.2, 0.2), 1, true, false, false, false
		base.CFrame = rig.RightHand.CFrame * GRIP
		local source = workspace.SpikedCleaver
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
