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
--   {"f", s, side, x, f} planted round a point on the stage   {"w", s, y, x} fixed on stage   {"oC" | "oH" | "oP", x, y, f} from the opponent's chest | head | hips
-- ease, arriving at the key: i speeds up into it (hits), o shoots out and settles, s smooth, l even, h hold then switch
-- blade (BL; A's katana, B's staff, which points along its shaft): {space, dir x,y,f, edge x,y,f}   w stage axes, c chest, p hips, d {x, f} dragged on the floor,
--   q sits in the sheath on the left hip (hand {"q", d}: on the handle, drawn out by d; d below 0 = along the sheath),
--   oC | oH | oP: the blade points at an offset from the opponent's chest | head | hips.  LH = {"h", gap}: left hand on the handle, gap studs behind the right
local CHECK_ONLY = false
local SCENE, CLIP = "MageScene", "MageFight"          -- Workspace.<SCENE>, ReplicatedStorage.<SCENE>Clips
local NAME = { A = "Swordsman", B = "Mage" }
local HOME = { A = -26, B = 26 }                        -- where each rig's root stands on the fight line
local FPS, T = 30, 26                                 -- key snapping rate, length in seconds
local CENTER = CFrame.new(-10, 0, -200) * CFrame.Angles(0, -math.pi / 2, 0) -- stage origin on the floor; +s runs to world +X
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
-- sword: local +Y = blade, -X = cutting edge, origin = right hand. Studs, at scale 2.9
local TIP, EDGE_OUT = 4.7, 0.1
local SHEATHED = {} -- { from, to } times when the sword stays in the sheath whatever the hand does
local BLADE_AT, BLADE_SIZE = CFrame.new(0.2, 2.64, 0), V(0.5, 4.1, 0.14)
local STAFF_AT, STAFF_SIZE = CFrame.new(0, 0.45, 0), V(0.3, 6.2, 0.3) -- the mage's staff, scale 2.5
local FREE = { math.huge } -- from this time the staff flies on its own "fly" track {s, y, x, angle}
local GRIP = CFrame.Angles(-pi/2, 0, 0) -- rest pose of the sword joint in the right hand
local function sword(dir, edge)
	dir = dir.Unit
	local x = -(edge - dir * edge:Dot(dir)).Unit
	return CFrame.fromMatrix(Vector3.zero, x, dir, x:Cross(dir))
end
-- where the sheathed sword's grip sits, from the hips: handle forward, tip back, cutting edge up
local SHEATH_AT = CFrame.new(-0.78, 0.5, -1.0) * sword(V(-0.48, -0.2, 0.85), V(0, 1, 0))
local function solve(who, t)
	local f, face = F[who], heading(who, t)
	local other = if who == "A" then "B" else "A"
	local pivot, chest, neck = body(who, t)
	local opivot, ochest, oneck = body(other, t)
	local function place(target)
		local k = target[1]
		if k == "c" then return chest * V(target[2], target[3], -target[4]) end
		if k == "p" then return pivot * V(target[2], target[3], -target[4]) end
		if k == "q" then return pivot * SHEATH_AT * V(0, -target[2], 0) end
		if k == "g" then return V(0, target.y or ANKLE, -target[2]) + face * V(target[3], 0, 0) end
		if k == "w" then return V(0, target[3], -target[2]) + face * V(target[4], 0, 0) end
		if k == "f" then return V(target[3], target.y or ANKLE, -target[2]) + face * V(target[4], 0, -target[5]) end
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
		local gap, shoulder = target[2] or 0.7, chest * V(-1, 0.563, 0) -- slide up the handle when the arm is short
		while gap > 0.4 and (grip - blade.YVector * gap - shoulder).Magnitude > 1.6 do gap -= 0.01 end
		return grip - blade.YVector * gap
	end
	local FORE = 0.8845 -- targets are the middle of the fist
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
				if n == "q" then return (pivot * SHEATH_AT).Rotation end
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
			if who == "A" then
				for _, k in SHEATHED do if t >= k[1] and t < k[2] then w.Sword = pivot * SHEATH_AT end end
				w.Blade = w.Sword * BLADE_AT
			else
				if t >= FREE[1] then
					local p = num(f.fly, t, 4)
					w.Sword = CFrame.new(p[3], p[2], -p[1]) * CFrame.Angles(rad(p[4]), 0, 0) * CFrame.Angles(0, pi / 2, 0)
				end
				w.Staff = w.Sword * STAFF_AT
			end
		end
	end
	for _, leg in { { 1, "Right" }, { -1, "Left" } } do
		local side, name = leg[1], leg[2]
		local a, b, s, rest, pole, up, low, o
		-- legs
		a, b, s = span(f[name .. "Foot"], t, 3)
		local ankle = place(a[2]):Lerp(place(b[2]), s)
		rest = V(side * 0.25, 0, -1)
		local function knee(k) return if k[4] or (k[2][1] ~= "g" and k[2][1] ~= "f") then pivot:VectorToWorldSpace(k[4] or rest) else face:VectorToWorldSpace(V(side * 0.3, 0.25, -1)) end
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
			if target[1] == "g" or target[1] == "f" then return face * CFrame.Angles(0, rad(-side * (target.out or 12)), 0) * CFrame.Angles(rad(tiptoe), 0, 0) end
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
	f.fly[1] = { 0 } f.side[1], f.turn[1], f.spin[1], f.twist[1] = { 0 }, { 0 }, { 0 }, { 0 }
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
-- P(who, t, ease, {s, y, x}, {pitch, yaw, roll}, arms, legs, extra)   where on the stage, how the body leans, what the limbs do
--   legs "L" | "R" = wide stance with that foot in front, "N" = standing, or a table. extra = chest, head, or any single limb
-- look(who, t) turns a fighter to the other one, aim(who, t, ds, dx) along a direction on the stage
local function cut(t, part) table.insert(hits, { t, "A", "Blade", part or "UpperTorso" }) end
local function strike(t, part) table.insert(hits, { t, "B", "Staff", part or "UpperTorso" }) end
local function S(x, y, f, space) return { space or "w", x, y, f, 0, -f, y } end -- staff direction, crescent broadside
local HOLD, SAYA, IN = { "h" }, { "q", -0.95 }, { "q" }
local ARM = {
	-- the swordsman
	saya = { RH = { "c", 0.35, -0.55, 1.15 }, LH = SAYA, BL = IN }, iai = { RH = { "q", 0 }, LH = SAYA, BL = IN }, pull = { RH = { "q", 0.35 }, LH = SAYA, BL = IN },
	guard = { RH = { "c", 0.45, 0, 1.2 }, LH = HOLD, BL = { "w", 0.12, 0.85, 0.45, 0, -0.45, 0.85 } },
	trail = { RH = { "c", 1.35, -0.3, 0.1 }, LH = { "c", -1.0, -0.4, 0.8 }, BL = { "w", 0.5, 0.1, -0.86, 0, -1, -0.1 } },
	windR = { RH = { "c", 1.15, 0.45, 0.85 }, LH = { "c", -0.9, 0.2, 1.0 }, BL = { "w", 0.9, 0.35, -0.1, 0, 0, 0.99 } },
	cutR = { RH = { "c", 0.1, 0.1, 1.35 }, LH = HOLD, BL = { "w", -0.08, 0.2, 0.96, -1, 0, 0.15 } },
	endR = { RH = { "c", -0.45, 0.1, 1.15 }, LH = { "c", -1.3, -0.2, 0.3 }, BL = { "w", -0.9, 0.1, -0.35, -0.35, 0, -0.9 } },
	windL = { RH = { "c", -0.35, -0.3, 1.2 }, LH = { "c", -1.1, -0.7, 0.3 }, BL = { "w", -0.92, 0.15, 0.3, 0.3, 0, 0.92 } },
	cutL = { RH = { "c", 0.6, 0.05, 1.35 }, LH = { "c", -1.3, -0.6, -0.1 }, BL = { "w", 0.1, 0.2, 0.97, 1, 0, -0.1 } },
	endL = { RH = { "c", 1.4, 0.1, 0.8 }, LH = { "c", -1.35, -0.3, 0.1 }, BL = { "w", 0.88, 0.05, -0.45, -0.45, 0, -0.88 } },
	up = { RH = { "c", 0.35, 1.5, 0.75 }, LH = HOLD, BL = { "w", 0.05, 0.75, -0.66, 0, 0.66, 0.75 } },
	down = { RH = { "c", 0.15, -0.3, 1.4 }, LH = HOLD, BL = { "w", 0, -0.12, 0.99, 0, -0.99, -0.12 } },
	stop = { RH = { "c", 0.3, 0.42, 1.35 }, LH = HOLD, BL = { "w", 0.02, 0.58, 0.81, 0, -0.81, 0.58 } },
	low = { RH = { "c", 1.1, -0.8, 0.4 }, LH = { "c", -0.9, -0.3, 0.9 }, BL = { "w", 0.5, -0.12, -0.8, 0.1, 0.98, -0.1 } },
	rise = { RH = { "c", 0.35, 0.35, 1.35 }, LH = { "c", -1.3, -0.4, 0 }, BL = { "w", 0.02, 0.5, 0.86, 0, 0.86, -0.5 } },
	high = { RH = { "c", 0.5, 1.5, 0.5 }, LH = { "c", -1.4, -0.4, 0.1 }, BL = { "w", 0.1, 0.96, -0.2, 0, 0.2, 0.96 } },
	limp = { RH = { "c", 1.6, 0.2, 0.5 }, LH = { "c", -1.6, 0.1, 0.6 }, BL = { "c", 0.8, 0.5, 0.2, 0, -0.4, 0.9 } },
	-- the mage
	tall = { RH = { "c", 1.25, -0.35, 0.95 }, LH = { "c", -1.35, -1.0, 0.2 }, BL = S(0, 1, 0) }, ready = { RH = { "c", 1.2, 0.1, 0.9 }, LH = { "c", -1.1, -0.1, 0.9 }, BL = S(0.15, 0.95, 0.25) },
	cock = { RH = { "c", 1.2, 0.5, 0.3 }, LH = { "c", -0.6, 0.35, 1.45 }, BL = S(0.35, 0.85, -0.4) }, cast = { RH = { "c", 0.5, 0.25, 1.4 }, LH = { "c", -1.45, -0.1, 0 }, BL = S(0.02, 0.32, 0.94) },
	sky = { RH = { "c", 0.7, 1.5, 0.35 }, LH = { "c", -1.5, 0.7, 0.2 }, BL = S(0, 0.99, 0.08) }, wide = { RH = { "c", 1.5, 0.5, 0.3 }, LH = { "c", -1.55, 0.5, 0.3 }, BL = S(0.15, 0.98, 0) },
	swing = { RH = { "c", 1.25, 0.55, 0 }, LH = { "c", -0.9, 0.35, 1.0 }, BL = S(0.75, 0.35, -0.55) }, hit = { RH = { "c", 0.4, 0.2, 1.4 }, LH = { "c", -1.4, -0.2, 0 }, BL = S(0.12, 0.25, 0.96) },
	block = { RH = { "c", 0.2, 0.35, 1.4 }, LH = { "h", 1.25 }, BL = S(-0.2, 0.97, 0.05) }, shield = { RH = { "c", 0.95, 0.1, 1.0 }, LH = { "c", -0.4, 0.55, 1.55 }, BL = S(0.1, 0.99, 0.1) },
	raise = { RH = { "c", 0.4, 1.5, 0.7 }, LH = { "h", 1.2 }, BL = S(0, 0.92, -0.38) }, smash = { RH = { "c", 0.25, -0.2, 1.4 }, LH = { "h", 0.9 }, BL = S(0, -0.05, 1) }, plant = { RH = { "c", 0.1, 0.75, 1.2 }, LH = { "h", 1.0 }, BL = S(0, 0.99, 0.12) },
	hurt = { RH = { "c", 1.35, 0.3, 0.6 }, LH = { "c", -1.5, 0.4, 0.5 }, BL = S(0.35, 0.8, 0.45) },
}
local FLAT = { LH = { "c", -2.1, -0.4, 0.05, pole = V(-0.8, -0.6, -0.5) }, RH = { "c", 2.1, -0.5, 0.05, pole = V(0.8, -0.6, -0.5) } }
local LEG = {
	run1 = { LF = { "p", -0.4, -1.4, 0.95 }, RF = { "p", 0.5, -1.35, -0.85 } }, run2 = { LF = { "p", -0.5, -1.35, -0.85 }, RF = { "p", 0.4, -1.4, 0.95 } },
	leap = { LF = { "p", -0.45, -1.9, -0.25 }, RF = { "p", 0.45, -1.15, 0.8 } }, tuck = { LF = { "p", -0.45, -0.95, 0.8 }, RF = { "p", 0.45, -0.85, 0.9 } }, dive = { LF = { "p", -0.4, -1.75, -0.45 }, RF = { "p", 0.45, -1.25, 0.3 } },
	split = { LF = { "p", -0.5, -1.4, -0.7 }, RF = { "p", 0.5, -1.0, 0.75 } }, float = { LF = { "p", -0.3, -1.85, -0.35 }, RF = { "p", 0.4, -1.25, 0.4 } }, brace = { LF = { "p", -0.5, -1.7, 0.45 }, RF = { "p", 0.5, -1.5, -0.6 } },
	limp = { LF = { "p", -0.5, -1.75, 0.3 }, RF = { "p", 0.5, -1.5, 0.6 } }, flat = { LF = { "p", -0.6, -1.95, 0.1 }, RF = { "p", 0.6, -1.85, 0.3 } },
}
local STANCE = { L = { 1.15, -1.25, 0.72 }, R = { -1.25, 1.15, 0.72 }, N = { 0.3, -0.35, 0.5 }, K = { 0.95, -0.7, 0.55 } }
local function P(who, t, ease, at, rot, arms, legs, extra)
	local p = { body = { at[1], at[2], rot[1], rot[2], rot[3] }, chest = { (rot[1] or 0) * 0.4, (rot[2] or 0) * 0.7, (rot[3] or 0) * 0.3 }, head = { 1 } }
	for k, v in if type(arms) == "string" then ARM[arms] else arms or {} do p[k] = v end
	if STANCE[legs] then
		local f = STANCE[legs]
		p.LF, p.RF = { "f", at[1], at[3] or 0, -f[3], f[1] }, { "f", at[1], at[3] or 0, f[3], f[2] }
	else for k, v in if type(legs) == "string" then LEG[legs] else legs or {} do p[k] = v end end
	for k, v in extra or {} do p[k] = v end
	pose(who, t, ease, p)
	add(who, "side", { { t, at[3] or 0, ease or "s" } })
end
local turns = {}
local function look(who, t, ease) table.insert(turns, { t, who, nil, nil, ease }) end
local function aim(who, t, ds, dx, ease) table.insert(turns, { t, who, ds, dx, ease }) end
-- a run along a curve: at(u) gives s, x
local function run(who, t0, t1, arms, at)
	local n = math.round((t1 - t0) / 0.1)
	for i = 0, n do
		local u = i / n
		local s, x = at(u)
		local s2, x2 = at(u + 0.02)
		local g = if i % 2 == 0 then 1 else -1
		aim(who, t0 + i * 0.1, s2 - s, x2 - x, "l")
		P(who, t0 + i * 0.1, "l", { s, -0.55 + 0.1 * g, x }, { -36, 12 * g, 0 }, arms, if g > 0 then "run1" else "run2")
	end
end

-- ACT 1 ------------------------------------------------------------------------------------------
-- 0.0 across the whole field from each other. The mage stands tall, the swordsman sinks onto the sheath
P("A", 0, nil, { -26, -0.5 }, { -10, 20 }, "saya", "R", { head = { 1, 4 } })
P("A", 0.50, "s", { -26, -0.85 }, { -20, 28 }, "iai", "R", { head = { 1, 8 } })
P("A", 0.93, "s", { -26.4, -1.05 }, { -28, 32 }, "iai", "R", { head = { 1, 14 } })
P("B", 0, nil, { 26, -0.05 }, { 2, 14 }, "tall", "N", { head = { 1, 4 } })
P("B", 0.40, "s", { 26, -0.02 }, { 4, 14 }, "tall", "N", { head = { 1, 6 } })
P("B", 0.80, "s", { 26, -0.35 }, { 6, 42 }, "cock", "L")
-- 1.0 seven bolts in a row, sweeping after him
for i = 0, 6 do
	local t, g = 1.00 + i * 0.1667, if i % 2 == 0 then 1 else -1
	P("B", t, "i", { 25.7, -0.5 }, { -12, -14 * g }, "cast", "L", { LH = { "c", -1.45, -0.1, 0.1 - 0.4 * g }, BL = S(-0.12 * g, 0.32, 0.94) })
	P("B", t + 0.0833, "o", { 25.9, -0.4 }, { -3, 12 * g }, "ready", "L", { BL = S(0.35 * g, 0.75, 0.5) })
end
look("B", 0.9) look("B", 1.4) look("B", 1.8) look("B", 2.2) look("B", 2.6)
-- he runs a wide half circle round the barrage, blade still in the sheath
local function arc(u) local a = math.pi * u return -26 + 31 * u + 3 * math.sin(a), 15 * math.max(0, math.sin(a)) ^ 0.9 + 3 * u end
aim("A", 0.93, 1, 0)
run("A", 1.03, 1.93, "pull", arc)
-- 2.00 draws through the sixth bolt, 2.17 opens the last one
P("A", 2.00, "l", { 7.5, -0.6, 3 }, { -32, -20 }, "cutL", "run1") look("A", 2.00, "s")
P("A", 2.08, "l", { 9.8, -0.5, 2.6 }, { -30, -36 }, "endL", "run2")
P("A", 2.17, "l", { 12.2, -0.5, 2 }, { -28, 14 }, "cutR", "run1") look("A", 2.17)
P("A", 2.25, "l", { 13.8, -0.4, 1.4 }, { -18, 30 }, "endR", "run2")
P("A", 2.33, "l", { 15.0, 0.6, 1 }, { -4, 14 }, { RH = { "c", -0.1, 0.8, 1.2 }, LH = HOLD, BL = { "w", -0.5, 0.85, 0.15, -0.2, -0.3, 0.92 } }, "split")
-- 2.42 up, 2.63 the full overhead against the great seal
P("A", 2.43, "o", { 16.2, 3.4, 0.6 }, { 16, 0 }, "up", "split")
P("A", 2.63, "i", { 18.6, 0.6, 0 }, { -22, 0 }, "stop", "dive") look("A", 2.63)
for i = 0, 4 do local g = if i % 2 == 0 then 1 else -1 P("A", 2.70 + i * 0.05, "l", { 18.6, 0.45 - 0.05 * i, 0 }, { -26, 3 * g, 3 * g }, "stop", "dive") end
P("B", 2.47, "o", { 26, -0.55 }, { -8, -20 }, "shield", "L", { head = { 1, 10 } })
P("B", 2.63, "l", { 26.1, -0.65 }, { -10, -20 }, "shield", "L", { head = { 1, 10 } })
P("B", 2.87, "s", { 26.5, -0.85 }, { -16, -8 }, "shield", "L", { LH = { "c", -0.5, 0.4, 1.1 } })
P("B", 2.97, "i", { 25.9, -0.5 }, { -16, -30 }, "shield", "L", { LH = { "c", -0.2, 0.45, 1.75 }, BL = S(0.3, 0.92, 0.2) })
P("B", 3.30, "s", { 25.9, -0.4 }, { -4, 6 }, "ready", "L")
-- 2.97 the seal goes off: he turns it into a backflip and rides out the slide
P("A", 3.03, "o", { 16.8, 1.2, 0 }, { -24, 0 }, "windR", "tuck", { chest = { -42 }, head = { 0.6, 0 } })
add("A", "spin", { { 3.03, 0 }, { 3.40, 0, 360, "l" }, { 3.43, 0, 0, "h" } })
P("A", 3.23, "l", { 11.0, 4.0, -1 }, { 0, 0 }, "trail", "tuck", { chest = { -26 } })
P("A", 3.43, "l", { 5.4, 0.1, -2 }, { -10, 0 }, "trail", "brace")
P("A", 3.53, "o", { 3.6, -1.1, -2 }, { -32, 10 }, "trail", "L", { head = { 1, 12 } })
P("A", 3.70, "o", { 1.6, -1.05, -2 }, { -28, -34 }, "windR", "R", { head = { 1, 10 } }) look("A", 3.6)

-- 3.77 three flying crescents, thrown without a step between them
P("A", 3.80, "i", { 2.0, -0.9, -2 }, { -24, 24 }, "cutR", "R")
P("A", 3.87, "o", { 2.1, -0.85, -2 }, { -20, 46 }, "windL", "R")
P("A", 3.98, "i", { 2.5, -0.9, -2 }, { -24, -24 }, "cutL", "R")
P("A", 4.05, "o", { 2.6, -0.8, -2 }, { -16, -44 }, "endL", "R")
P("A", 4.15, "s", { 2.7, -0.2, -2 }, { 12, 0 }, "up", "R")
P("A", 4.27, "i", { 3.2, -1.0, -2 }, { -34, 0 }, "down", "R")
P("A", 4.45, "s", { 3.2, -0.95, -2 }, { -30, 0 }, "down", "R")
-- the mage bats the first away, slips the second, and is gone before the third
P("B", 3.93, "s", { 25.8, -0.6 }, { 0, 34 }, "swing", "L") look("B", 3.6)
P("B", 4.07, "i", { 25.4, -0.5 }, { -12, -24 }, "hit", "L")
P("B", 4.15, "o", { 25.5, -0.4 }, { -4, -40 }, { RH = { "c", -0.3, 0.3, 1.2 }, LH = { "c", -1.4, 0, 0.2 }, BL = S(-0.85, 0.3, 0.2) }, "L")
P("B", 4.30, "o", { 24.6, 0.4, -7 }, { -8, 20, 24 }, "ready", "leap") look("B", 4.2)
P("B", 4.47, "l", { 24.0, 0.2, -8 }, { -4, 20, 10 }, "ready", "tuck")
-- 4.50 behind him, high up, both hands on the staff. 4.80 the floor breaks into crystals
P("B", 4.50, "h", { -13, 9.5, 5 }, { 10, 0 }, "raise", "split") look("B", 4.47) look("B", 4.50, "h")
P("B", 4.63, "s", { -13, 9.8, 5 }, { 14, 0 }, "raise", "split")
P("B", 4.80, "i", { -13, -0.95, 5 }, { -22, 0 }, "plant", "R", { head = { 1, 14 } })
P("B", 5.10, "s", { -13, -0.85, 5 }, { -18, 0 }, "plant", "R", { head = { 1, 14 } })
P("A", 4.63, "o", { 3.0, -0.9, -2 }, { -14, 30 }, "windR", "L") look("A", 4.45) look("A", 4.63, "o")
P("A", 4.90, "s", { 2.6, -1.3, -2 }, { -30, 6 }, "trail", "L", { head = { 1, 14 } }) look("A", 4.9)
-- 5.03 off the floor, over the whole row, and down
P("A", 5.03, "l", { 0.4, 2.6, -1.5 }, { -24, 0 }, "windR", "leap")
add("A", "spin", { { 5.03, 0 }, { 5.33, 0, -360, "l" }, { 5.37, 0, 0, "h" } })
P("A", 5.20, "o", { -3.6, 8.2, 0.4 }, { 0, 0 }, "guard", "tuck", { chest = { -26 } })
P("A", 5.37, "l", { -7.0, 7.0, 2 }, { 12, 0 }, "up", "split")
P("A", 5.53, "i", { -9.4, -1.0, 3.2 }, { -34, 0 }, "down", "R") look("A", 5.45)
P("A", 5.67, "s", { -9.4, -1.05, 3.2 }, { -34, 0 }, "down", "R")
P("B", 5.37, "s", { -13, -0.7, 5 }, { 2, 24 }, "ready", "L", { head = { 1, 16 } })
-- 5.43 only the light of a circle left. The mage is already twenty studs off
P("B", 5.43, "h", { 11, 0.8, -8 }, { 6, 40 }, "swing", "brace") look("B", 5.40) look("B", 5.43, "h")
P("B", 5.60, "s", { 11.4, -0.5, -8.4 }, { -2, 40 }, "swing", "L") look("B", 5.6)

-- ACT 2 ------------------------------------------------------------------------------------------
-- 5.95 to 7.55 they stop being visible: six collisions all over the field, on the ground and in the air
local CLASH = { { 5.97, 0, -0.4, -4, -20 }, { 6.30, 15, -0.4, 9, 40 }, { 6.63, 27, 5, -5, -60 }, { 6.93, 9, 11, -12, 200 }, { 7.23, -12, 9, 2, 160 }, { 7.60, 0, -0.55, 0, 0 } }
for i, c in CLASH do
	local t, a = c[1], math.rad(c[5])
	local us, ux = math.cos(a), math.sin(a)
	local ground, odd = c[3] < 1, i % 2 == 1
	local GAP = if odd then 5.5 else 5.0
	local function at(k, y) return { c[2] + us * k, c[3] + (y or 0), c[4] + ux * k } end
	-- coming in
	aim("A", t - 0.13, us, ux, "s") aim("B", t - 0.13, -us, -ux, "s")
	P("A", t - 0.13, "s", at(-10, 0.2), { -44, if odd then 30 else -10 }, "windR", if odd then "run1" else "leap")
	P("B", t - 0.13, "s", at(10, 0.3), { -30, 34 }, "swing", if odd then "leap" else "run2")
	aim("A", t, us, ux) aim("B", t, -us, -ux)
	local legs = if ground then "R" else "split"
	if odd then -- steel into the shaft
		P("A", t, "i", at(-GAP / 2), { -18, 20 }, "cutR", legs, { BL = { "oC", 0.1, 0.35, 0, -1, 0, 0.15 } })
		P("B", t, "l", at(GAP / 2), { -4, 6 }, "block", legs)
		cut(t, "Staff")
	else -- the crescent into his guard
		P("B", t, "i", at(GAP / 2), { -16, -22 }, "hit", legs)
		P("A", t, "l", at(-GAP / 2), { -6, 14 }, { RH = { "c", -0.45, 0, 1.3 }, LH = HOLD, BL = { "w", -0.25, 0.95, 0.15, -0.9, -0.25, 0.2 } }, legs)
		strike(t, "Blade")
	end
	if i < #CLASH then
		P("A", t + 0.07, "o", at(-GAP / 2 - 0.9), { 2, 34 }, if odd then "endR" else "windR", if ground then "L" else "split")
		P("B", t + 0.07, "o", at(GAP / 2 + 0.9), { 2, -34 }, "swing", if ground then "L" else "split")
	end
end
-- 7.60 locked together, neither gives
for i = 0, 8 do
	local g, k = if i % 2 == 0 then 1 else -1, if i < 5 then -0.12 * i else -0.48 + 0.3 * (i - 4)
	P("A", 7.67 + i * 0.06, "l", { -2.55 - k, -0.75 - 0.02 * i, 0 }, { -24 - i, 18 + 2 * g, 2 * g }, "cutR", "R", { BL = { "oC", 0.1, 0.35, 0, -1, 0, 0.15 } })
	P("B", 7.67 + i * 0.06, "l", { 2.55 - k, -0.75, 0 }, { -14 - i, 8 - 2 * g, -2 * g }, "block", "R", { RH = { "c", 0.2, 0.75, 1.35 } })
end
-- 8.20 the mage lets him fall past, sweeps, he hops it, and the butt of the staff is waiting. 8.40
add("B", "spin", { { 8.17, 0 }, { 8.33, 360, 0, "l" }, { 8.37, 0, 0, "h" } })
P("B", 8.23, "l", { 3.0, -1.0, 0 }, { -18, 0 }, { RH = { "c", 0.9, -0.5, 1.0 }, LH = { "c", -1.2, 0.1, 0.4 }, BL = S(0.75, -0.25, 0.6, "p") }, { LF = { "f", 3.0, 0, -0.6, 0.6 }, RF = { "p", 0.9, -1.3, -0.3 } }, { head = { 0 } })
P("A", 8.27, "o", { -2.0, 1.2, 0 }, { -14, 0 }, { RH = { "c", 0.8, 0.9, 0.8 }, LH = { "c", -1.3, 0.6, 0.5 }, BL = { "w", 0.4, 0.8, -0.45, 0, 0.5, 0.85 } }, "tuck") look("A", 8.27)
P("B", 8.34, "l", { 2.6, -0.4, 0 }, { -8, 26 }, { RH = { "c", 0.9, -0.05, 0.55 }, LH = { "c", -0.6, 0, 1.3 }, BL = S(0.1, -0.28, -0.96) }, "L") look("B", 8.2)
strike(8.40)
P("B", 8.40, "i", { 2.1, -0.35, 0 }, { -18, -26 }, { RH = { "c", 0.35, 0.25, 1.4 }, LH = { "c", -1.4, -0.2, 0 }, BL = S(0.05, -0.3, -0.95) }, "L")
P("A", 8.40, "l", { -2.2, 0.9, 0 }, { -16, 0 }, nil, "tuck")
fold("A", 8.47, "o", { -3.1, 0.8, -26, 0, 8 }, { -46, 8 })
add("A", "side", { { 8.47, 0 } }) add("A", "blade", { { 8.47, { "c", 0.95, 0.1, 0.1, 0, -1, 0.2 }, "o" } })
fold("A", 8.60, "s", { -3.5, 0.1, -28, 0, 6 }, { -46, 8 })
P("B", 8.57, "s", { 1.2, -0.95, 0 }, { -14, 34 }, { RH = { "c", 1.25, -0.2, 0.5 }, LH = { "c", -0.7, 0, 1.2 }, BL = S(0.6, 0.05, -0.8) }, "L")
add("B", "blade", { { 8.63, S(0.75, -0.2, 0.5), "l" } })
-- 8.67 off the ground
strike(8.67)
P("B", 8.67, "i", { 0.4, -0.3, 0 }, { 4, -14 }, { RH = { "c", 0.45, 0, 1.4 }, LH = { "c", -1.4, 0, 0.2 }, BL = S(0.05, 0.22, 0.97) }, "L") look("B", 8.67)
P("B", 8.77, "o", { 0.7, 0, 0 }, { 12, -26 }, { RH = { "c", 0.2, 1.4, 0.7 }, LH = { "c", -1.5, -0.3, -0.1 }, BL = S(-0.3, 0.9, -0.3) }, "L")
P("A", 8.75, "o", { -4.2, 2.2, 0 }, { 30, 0 }, "limp", "limp", { chest = { 24 }, head = { 0, 40 } }) look("A", 8.6)
P("A", 9.03, "o", { -7.5, 9.5, 0 }, { 40, 0 }, "limp", "limp", { chest = { 18 }, head = { 0, 24 } })
for i, t in { 9.10, 9.23, 9.37 } do
	local g = if i == 2 then -1 else 1
	P("A", t + 0.04, "o", { -7.5 - 0.5 * i, 9.5 + 0.7 * i, 0.5 * g }, { 34 + 6 * g, 0, 26 * g }, "limp", "limp", { chest = { -14 + 16 * g, 34 * g, 20 * g }, head = { 0, 16, -38 * g }, RH = { "c", 1.6, 0.2 - 0.6 * g, 0.7 }, LH = { "c", -1.6, 0.2 + 0.6 * g, 0.7 } })
	P("B", t - 0.07, "i", { 0.6, -0.45, 0 }, { 6, -12 * g }, { RH = { "c", 0.55, 0.85, 1.15 }, LH = { "c", -1.4, 0, 0.3 }, BL = S(-0.1 * g, 0.72, 0.7) }, "L", { chest = { 14, -12 * g } })
	P("B", t, "o", { 0.7, -0.35, 0 }, { 9, 8 * g }, { RH = { "c", 0.8, 0.85, 0.9 }, LH = { "c", -1.2, 0.2, 0.6 }, BL = S(0.25 * g, 0.92, 0.35) }, "L", { chest = { 12, 8 * g } })
end
-- 9.73 the sky comes down on him
P("B", 9.53, "s", { 0.7, 0.05, 0 }, { 12, 0 }, "raise", "N", { chest = { 14 } })
P("B", 9.70, "i", { 0.2, -0.9, 0 }, { -24, 0 }, "smash", "R")
P("B", 9.93, "s", { 0.2, -0.8, 0 }, { -22, 0 }, "smash", "R")
P("A", 9.57, "s", { -9.8, 12, 0 }, { 70, 0 }, "limp", "limp", { chest = { 10 }, head = { 0, 10 } })
local DOWN = { RH = { "c", 2.0, 0.1, 0.35, pole = V(1, 0, 0.6) }, LH = FLAT.LH, BL = { "w", 0.75, 0, -0.65, 0, -1, 0 } }
P("A", 9.73, "i", { -10.4, -1.35, 0 }, { 88, 0 }, DOWN, { LF = { "p", -0.6, -1.4, 1.1 }, RF = { "p", 0.6, -1.3, 1.2 } }, { chest = { 0 }, head = { 0 } })
P("A", 9.90, "o", { -10.8, 0.2, 0 }, { 94, 0 }, DOWN, { LF = { "p", -0.6, -1.7, 0.6 }, RF = { "p", 0.6, -1.5, 0.8 } }, { chest = { 12 }, head = { 0, 12 }, LH = { "c", -1.7, 0.4, 0.4 }, RH = { "c", 1.8, 0.4, 0.4 }, BL = { "w", 0.75, 0.15, -0.65, 0, -1, 0 } })
P("A", 10.07, "i", { -11.0, -1.45, 0 }, { 89, 0 }, DOWN, "flat", { chest = { 0 }, head = { 0 } })
-- 10.1 three seals open round the mage: one lance each. 10.47 they hit bare floor
P("B", 10.17, "s", { 0.6, -0.2, 0 }, { 4, 10 }, "wide", "N")
P("B", 10.33, "s", { 0.6, -0.4, 0 }, { 8, 30 }, "cock", "L")
P("B", 10.43, "i", { 0.2, -0.55, 0 }, { -14, -16 }, "cast", "L", { BL = S(0.02, -0.12, 0.99) })
P("B", 10.67, "s", { 0.3, -0.5, 0 }, { -12, -14 }, "cast", "L", { BL = S(0.02, -0.12, 0.99) }) look("B", 10.4)
P("A", 10.33, "s", { -10.8, -1.2, 0 }, { -30, 10 }, "trail", "L", { chest = { -26 }, head = { 1, 10 } }) look("A", 10.2)
P("A", 10.43, "i", { -9.8, -1.3, 0 }, { -44, -10 }, "windR", "L", { head = { 1, 14 } })
P("A", 10.50, "l", { -5.5, -0.5, 7 }, { -52, -10 }, "windR", "leap") aim("A", 10.45, 1, 1) aim("A", 10.53, 1, 0)
P("A", 10.57, "l", { 2.0, -0.4, 6 }, { -40, -20 }, "windR", "run1")
-- 10.67 behind the mage: four cuts, each one turning them further round
P("A", 10.63, "l", { 5.3, -0.6, 2 }, { -20, -34 }, "windR", "brace") look("A", 10.60)
local THROUGH = { "oC", 0.3, 0, -0.3, 1, 0, 0 }
cut(10.70)
P("A", 10.70, "i", { 5.3, -0.7, 0 }, { -18, 20 }, "cutR", "R", { BL = { "oC", -0.3, 0.1, -0.3, -1, 0, 0 } }) look("A", 10.70)
P("A", 10.77, "o", { 5.0, -0.6, 0 }, { -10, 40 }, "endR", "R")
P("A", 10.83, "l", { 4.6, -0.7, 0 }, { -16, 30 }, "windL", "L")
P("B", 10.70, "l", { 0.3, -0.5, 0 }, { -10, -14 }, "cast", "L")
P("B", 10.77, "o", { -0.4, -0.4, 0 }, { -28, 20, 10 }, "hurt", "R", { chest = { 30, 30, 10 }, head = { 0, 34 } })
aim("B", 10.70, -1, 0) look("B", 10.87, "o")
cut(10.93)
P("A", 10.93, "i", { 4.1, -0.7, 0 }, { -20, -24 }, "cutL", "L", { BL = THROUGH })
P("A", 11.00, "o", { 3.8, -0.6, 0 }, { -10, -44 }, "endL", "L")
P("B", 10.93, "l", { -0.9, -0.4, 0 }, { 6, 20, 4 }, "hurt", "R", { head = { 0, 10 } })
P("B", 11.00, "o", { -1.7, -0.3, 0 }, { 16, -30, -14 }, "hurt", "L", { chest = { 10, -34, -12 }, head = { 0, 10, 40 } })
P("A", 11.08, "s", { 3.2, -1.15, 0 }, { -30, 30 }, "low", "L")
add("A", "blade", { { 11.13, { "w", 0.4, -0.25, 0.85, 0, 0.95, 0.3 }, "l" } })
cut(11.17)
P("A", 11.17, "i", { 2.9, -0.4, 0 }, { -14, -10 }, "rise", "R", { BL = { "oC", 0, -0.2, 0, 0, 0.86, -0.5 } })
P("A", 11.24, "o", { 2.7, 0.1, 0 }, { 8, -22 }, "high", "R")
P("B", 11.17, "l", { -2.0, -0.4, 0 }, { -6, 0 }, "hurt", "L", { head = { 0 } })
P("B", 11.25, "o", { -2.7, 1.3, 0 }, { 30, 0 }, "hurt", "limp", { chest = { 26 }, head = { 0, 40 } })
-- 11.43 one full turn and everything he has: the mage crosses half the field
add("A", "spin", { { 11.27, 0 }, { 11.45, 360, 0, "i" }, { 11.48, 0, 0, "h" } })
P("A", 11.33, "l", { 1.9, 0.9, 0 }, { -10, 30 }, "windL", "tuck")
cut(11.43)
P("A", 11.43, "i", { 0.5, 0.5, 0 }, { -24, -14 }, "cutL", "split", { BL = THROUGH }) look("A", 11.43)
P("A", 11.53, "o", { 0.3, -0.7, 0 }, { -26, -50 }, "endL", "R")
P("B", 11.43, "l", { -3.4, 1.5, 0 }, { 24, 0 }, "hurt", "limp", { head = { 0, 20 } })
P("B", 11.50, "o", { -6.5, 1.8, -0.5 }, { -40, 0, 8 }, { RH = { "c", 1.1, 0.4, 1.4 }, LH = { "c", -1.0, 0.3, 1.5 }, BL = S(0.4, 0.5, 0.75) }, { LF = { "p", -0.5, -1.3, 1.4 }, RF = { "p", 0.5, -1.1, 1.5 } }, { chest = { -40 }, head = { 0, -20 } }) look("B", 11.43)
P("B", 11.77, "l", { -20, 0.6, -2 }, { -34, 0, -8 }, nil, nil, { chest = { -36 }, head = { 0.4, -10 } })
P("B", 11.87, "l", { -23.5, -1.0, -2.4 }, { -22, 20 }, "hurt", "L", { BL = S(0.5, 0.3, 0.8) })
P("B", 12.13, "o", { -29, -1.15, -3 }, { -26, 24 }, { RH = { "c", 0.8, 1.15, 0.9 }, LH = { "c", -0.7, -1.2, 0.9 }, BL = S(0.2, 0.9, 0.35) }, "L", { head = { 0.4, -14 } })
-- 12.2 the only quiet moment. Both of them are breathing hard
for i, y in { -1.05, -1.25, -1.05 } do P("B", 12.13 + 0.23 * i, "s", { -29, y, -3 }, { -24 - 6 * (i % 2), 22 }, { RH = { "c", 0.8, 1.2, 0.9 }, LH = { "c", -0.7, -1.1, 0.9 }, BL = S(0.2, 0.9, 0.35) }, "L", { head = { 0.3 + 0.2 * i, -12 + 4 * i } }) end
P("A", 11.90, "s", { 0.6, -0.75, 0 }, { -22, -20 }, "trail", "R")
for i, y in { -0.55, -0.8, -0.6, -0.75 } do P("A", 11.90 + 0.27 * i, "s", { 0.6 + 0.5 * i, y, 0 }, { -14 - 5 * (i % 2), 10 }, "trail", "R", { chest = { -10 - 6 * (i % 2), 6 } }) end
look("A", 12.0) look("B", 12.0) look("A", 13.0) look("B", 13.0)

-- ACT 3 ------------------------------------------------------------------------------------------
-- 12.97 MOONFALL. The staff goes up, the whole floor lights, and the mage leaves the ground
P("B", 12.97, "s", { -28, -0.1, -2 }, { 6, 0 }, "sky", "N", { chest = { 12 } })
P("B", 13.17, "s", { -27.6, 1.4, -1 }, { 8, 0 }, "sky", "float", { chest = { 14 } })
P("B", 13.73, "s", { -23, 10, 2 }, { 10, -8 }, "wide", "float", { chest = { 14, -8 } })
P("B", 14.33, "s", { -19.4, 17.4, 4 }, { 12, 10 }, "wide", "float", { chest = { 16, 6 } })
P("B", 14.83, "s", { -18, 20, 4 }, { 14, 0 }, "sky", "float", { chest = { 18 }, head = { 0, 24 } })
P("B", 15.50, "s", { -18, 20.6, 4 }, { 16, 0 }, { RH = { "c", 0.5, 1.55, 0.3 }, LH = { "c", -0.5, 1.5, 0.3 }, BL = S(0, 0.99, -0.08) }, "float", { chest = { 20 }, head = { 0, 26 } })
P("B", 15.80, "s", { -18, 20.9, 4 }, { 18, 20 }, "raise", "float", { chest = { 20, 14 }, head = { 1 } })
-- 15.97 and lets it drop
P("B", 15.97, "i", { -17.6, 20, 4 }, { -20, -16 }, "smash", "brace", { chest = { -16, -14 } })
P("B", 16.40, "s", { -18, 20, 4 }, { -8, -12 }, "smash", "float", { LH = { "c", -1.4, 0.3, 0.2 } })
P("B", 17.23, "s", { -18, 20.3, 4 }, { -6, -10 }, "smash", "float", { LH = { "c", -1.4, 0.4, 0.2 } })
-- the wind of it pushes him back. He looks up, and puts the sword away
P("A", 13.33, "s", { 3.4, -0.7, 0 }, { -8, 16 }, { RH = { "c", 1.2, -0.4, 0.6 }, LH = { "c", -0.2, 0.9, 1.1 }, BL = ARM.trail.BL }, "L", { head = { 0, 26 } })
P("A", 13.90, "o", { 5.4, -0.95, 0 }, { -20, 16 }, { RH = { "c", 1.2, -0.4, 0.6 }, LH = { "c", -0.1, 0.85, 1.1 }, BL = ARM.trail.BL }, "L", { head = { 0, 20 } })
P("A", 14.40, "s", { 6, -0.35, 0 }, { 0, 6 }, { RH = { "c", 1.3, -0.6, 0.7 }, LH = { "c", -1.2, -0.9, 0.3 }, BL = { "w", 0.35, -0.5, 0.75, 0, -0.75, -0.5 } }, "N", { chest = { 6 }, head = { 0, 36 } })
P("A", 14.70, "s", { 6, -0.4, 0 }, { -4, 16 }, { RH = { "c", 0.1, 0.4, 1.3 }, LH = SAYA, BL = { "w", 0.86, 0.5, 0.1, 0.45, -0.88, 0 } }, "N", { head = { 0, 30 } })
P("A", 14.90, "s", { 6, -0.5, 0 }, { -8, 22 }, { RH = { "q", 0.9 }, LH = SAYA, BL = IN }, "N", { head = { 0, 26 } })
P("A", 15.07, "i", { 6, -0.6, 0 }, { -10, 24 }, "iai", "N", { head = { 0, 26 } })
-- 15.2 LAST STING. Lower and lower, until the floor cracks round him
P("A", 15.40, "s", { 6, -0.95, 0 }, { -24, 30 }, "iai", "R", { head = { 0, 34 } })
P("A", 16.30, "s", { 6, -1.15, 0 }, { -30, 36 }, "iai", "R", { head = { 0, 42 } })
for i = 0, 6 do local g = if i % 2 == 0 then 1 else -1 P("A", 16.40 + i * 0.08, "l", { 6 + 0.04 * g, -1.2 - 0.02 * i, 0 }, { -31 - i, 37 + g, g }, "iai", "R", { head = { 0, 44 } }) end
P("A", 17.03, "s", { 6.1, -1.38, 0 }, { -42, 44 }, "iai", "R", { head = { 0, 50 } })
-- 17.10 straight up. 17.27 through the moon
P("A", 17.10, "l", { 5.4, 4, 0 }, { -10, 30 }, "pull", "leap", { chest = { -4, 26 }, head = { 0, 40 } })
P("A", 17.20, "l", { 3.4, 17, 0 }, { -14, 30 }, "windL", "dive", { chest = { -4, 26 }, head = { 0, 40 } })
P("A", 17.27, "l", { 1.7, 28, 0 }, { -6, -10 }, { RH = { "c", 0.7, 0.9, 1.1 }, LH = { "c", -1.3, -0.7, -0.2 }, BL = { "w", 0.2, 0.75, 0.62, 0.95, 0, -0.3 } }, "dive", { chest = { 6, -10 }, head = { 0, 30 } })
P("A", 17.37, "l", { -0.6, 43, 0 }, { 8, -44 }, { RH = { "c", 1.35, 0.8, 0.6 }, LH = { "c", -1.45, -0.3, 0 }, BL = { "w", 0.75, 0.6, -0.25, -0.3, 0, -0.95 } }, "dive", { chest = { 12, -26 }, head = { 0, 10 } })
P("A", 17.50, "o", { -1.2, 46.5, 0 }, { 10, -52 }, { RH = { "c", 1.4, 0.75, 0.5 }, LH = { "c", -1.5, -0.2, 0 }, BL = { "w", 0.75, 0.6, -0.25, -0.3, 0, -0.95 } }, "float", { chest = { 14, -30 }, head = { 0, 0 } })
P("A", 17.97, "s", { -1.0, 47, 0 }, { 8, -48 }, { RH = { "c", 1.4, 0.7, 0.5 }, LH = { "c", -1.5, -0.2, 0 }, BL = { "w", 0.75, 0.6, -0.25, -0.3, 0, -0.95 } }, "float", { chest = { 12, -28 }, head = { 0, -20 } })
-- the mage has not understood yet. 17.97 the moon comes apart
P("B", 17.40, "o", { -18, 20.3, 4 }, { 4, -10 }, "smash", "float", { LH = { "c", -1.4, 0.4, 0.2 }, head = { 1 } })
P("B", 17.97, "s", { -18, 20.3, 4 }, { 6, -6 }, { RH = { "c", 1.2, 0, 0.9 }, LH = { "c", -1.3, -0.2, 0.5 }, BL = S(0.2, 0.8, 0.5) }, "float", { head = { 1, 6 } })
P("B", 18.10, "o", { -18.6, 20, 4 }, { 18, 10 }, "hurt", "float", { chest = { 18, 10 } })
look("B", 17.2) look("B", 17.6, "s") look("B", 18.1) look("A", 17.1) look("A", 18.0)
-- 18.3 seals open all round, lances follow him through the falling rock
P("B", 18.27, "s", { -18.4, 20.4, 4 }, { 8, 34 }, "cock", "float")
local WEAVE = { { 18.43, 10, 42, 9 }, { 18.73, 22, 31, -9 }, { 19.03, 11, 23, 10 } }
for i, w in WEAVE do
	local g = if i % 2 == 1 then 1 else -1
	P("B", w[1] - 0.07, "i", { -18, 20.2, 4 }, { -14, -16 * g }, "cast", "brace") look("B", w[1] - 0.07)
	P("B", w[1] + 0.10, "o", { -18.2, 20.3, 4 }, { -2, 14 * g }, "ready", "float", { BL = S(0.4 * g, 0.7, 0.55) })
	local q = WEAVE[i - 1] or { 0, -1, 47, 0 }
	aim("A", w[1] - 0.17, w[2] - q[2], w[4] - q[4])
	P("A", w[1] - 0.10, "i", { (w[2] + q[2]) / 2, (w[3] + q[3]) / 2, (w[4] + q[4]) / 2 }, { -78, 0, 30 * g }, "trail", "dive", { chest = { -4 }, head = { 1, 10 } })
	P("A", w[1], "l", { w[2], w[3], w[4] }, { -40, 0, 50 * g }, "trail", "tuck")
	P("A", w[1] + 0.07, "o", { w[2] + 0.8, w[3] - 1, w[4] + 0.6 * g }, { -10, 0, 16 * g }, "trail", "split") look("A", w[1] + 0.07)
end
-- 19.3 everything left in one beam. He meets it, and walks the blade up through it
P("B", 19.17, "s", { -18, 20.8, 4 }, { 14, 30 }, "swing", "float", { chest = { 14, 20 } })
P("B", 19.33, "i", { -17.7, 20.4, 4 }, { -14, -18 }, "cast", "brace", { BL = S(0.02, 0.05, 0.99) }) look("B", 19.33)
P("A", 19.23, "s", { 12, 21.6, 4.6 }, { 8, 0 }, "up", "split") look("A", 19.23)
P("A", 19.40, "i", { 12.0, 20.6, 4 }, { -24, 0 }, "stop", "brace") look("A", 19.40)
for i = 0, 11 do
	local g, u = if i % 2 == 0 then 1 else -1, i / 11
	local s = if i < 4 then 12 + 0.5 * i else 13.5 - 23 * ((i - 3) / 8) ^ 1.8
	P("A", 19.47 + i * 0.08, "l", { s, 20.5, 4 }, { -26 - 22 * u, 3 * g, 3 * g }, "stop", if i < 5 then "brace" else "dive", { RH = { "c", 0.3, 0.42 + 0.05 * g, 1.35 } })
	P("B", 19.47 + i * 0.08, "l", { -18 - 1.5 * u, 20.4, 4 }, { -14 + 12 * u, -18 + 2 * g, 2 * g }, "cast", "brace", { BL = S(0.02 * g, 0.05, 0.99) })
end
-- 20.50 nine cuts from nine directions, no time between them
local C = { -19.5, 20.4, 4 }
local STING = { { 1, 0, 0.2 }, { -0.8, 0.5, 0.5 }, { 0.3, -0.8, 0.6 }, { 0.8, 0.3, -0.7 }, { -1, -0.2, -0.2 }, { 0.5, 0.8, 0.4 }, { -0.4, -0.6, 0.8 }, { 1, 0.4, -0.3 }, { -0.9, 0.5, -0.1 } }
P("A", 20.38, "l", { -9.5, 20.6, 4 }, { -40, 24 }, "windL", "dive")
cut(20.43)
P("A", 20.43, "i", { C[1] + 5.4, 20.6, 4 }, { -30, -16 }, "cutL", "dive", { BL = THROUGH }) look("A", 20.43)
P("B", 20.43, "l", { C[1], C[2], C[3] }, { 4, -10 }, "hurt", "limp")
for i, d in STING do
	local t, g = 20.50 + (i - 1) * 0.1, if i % 2 == 0 then 1 else -1
	local n = math.sqrt(d[1] ^ 2 + d[2] ^ 2 + d[3] ^ 2)
	local function at(k) return { C[1] - d[1] / n * k, C[2] - d[2] / n * k, C[3] - d[3] / n * k + 1.6 * g } end
	aim("A", t - 0.0333, d[1], d[3], "h") aim("A", t + 0.0333, d[1], d[3])
	P("A", t - 0.0333, "l", at(8), { -50 - 30 * d[2], 20 * g }, if g > 0 then "windL" else "windR", "leap", { head = { 0 } })
	P("A", t + 0.0333, "l", at(-8), { -40 - 30 * d[2], -40 * g }, if g > 0 then "endL" else "endR", "dive", { head = { 0 } })
	P("B", t, "o", { C[1] + 0.25 * g, C[2] + 0.12 * i, C[3] }, { 10 + 12 * g, 0, 14 * g }, "hurt", "limp", { chest = { 12 - 20 * g, 30 * g, 16 * g }, head = { 0, 16, -30 * g }, RH = { "c", 1.5, 0.5 - 0.4 * g, 0.4 }, LH = { "c", -1.55, 0.5 + 0.4 * g, 0.4 } })
end
-- 21.43 above, both hands. 21.63 all the way down
P("A", 21.43, "s", { -15.6, 29.5, 4 }, { 20, 0 }, "up", "split", { chest = { 18 } }) look("A", 21.43)
P("B", 21.43, "s", { -20, 21.6, 4 }, { 30, 0 }, "hurt", "limp", { chest = { 20 }, head = { 0, 30 } }) look("B", 21.40)
P("A", 21.53, "s", { -15.6, 30, 4 }, { 24, 0 }, "up", "split", { chest = { 20 } })
add("A", "blade", { { 21.60, { "w", 0, 0.9, 0.45, 0, -0.45, 0.9 }, "i" } }) add("A", "RightHand", { { 21.60, { "c", 0.3, 0.8, 1.25 }, "i" } })
cut(21.63)
P("A", 21.63, "i", { -15.9, 22.6, 4 }, { -36, 0 }, "down", "tuck", { BL = { "oC", 0, 0, 0, 0, -0.8, -0.5 } })
P("B", 21.63, "l", { -20, 21, 4 }, { 40, 0 }, "hurt", "limp", { chest = { 0 }, head = { 0, 0 } })
P("A", 21.80, "o", { -14.4, 19, 4 }, { -40, 0 }, "down", "tuck")
P("B", 21.80, "i", { -21.5, -1.4, 4 }, { 88, 0 }, FLAT, { LF = { "p", -0.6, -1.4, 1.1 }, RF = { "p", 0.6, -1.3, 1.2 } }, { chest = { 0 }, head = { 0 } })
P("B", 22.00, "o", { -22, 1.0, 4 }, { 98, 0 }, { LH = { "c", -1.8, 0.3, 0.4 }, RH = { "c", 1.8, 0.2, 0.4 } }, { LF = { "p", -0.6, -1.7, 0.6 }, RF = { "p", 0.6, -1.5, 0.8 } }, { chest = { 12 }, head = { 0, 12 } })
P("B", 22.20, "i", { -22.4, -1.45, 4 }, { 89, 0 }, FLAT, "flat", { chest = { 0 }, head = { 0 } })
-- 22.27 he touches down with his back to it
P("A", 22.03, "s", { -9, 10, 4 }, { -6, 0 }, "endL", "float", { chest = { -4, -10 }, head = { 0 } }) aim("A", 21.83, -1, 0) aim("A", 22.10, 1, 0, "s")
P("A", 22.30, "i", { -4, -1.15, 4 }, { -30, -50 }, "endL", "L", { chest = { -8, -30 }, head = { 0 } })
P("A", 22.50, "o", { -2, -1.2, 4 }, { -31, -52 }, "endL", "L", { chest = { -8, -30 }, head = { 0 } })
P("A", 23.00, "s", { -1.8, -1.1, 4 }, { -28, -50 }, "endL", "L", { chest = { -8, -28 }, head = { 0 } })
-- 23.2 straightens up, one flick of the blade, and slides it home. 24.13 click
P("A", 23.23, "s", { -1.8, -0.2, 4 }, { 2, -14 }, { RH = { "c", 1.35, 0.3, 0.8 }, LH = { "c", -1.35, -0.95, 0.1 }, BL = { "w", 0.6, 0.6, 0.45, 0.5, -0.8, 0 } }, "N", { head = { 0, -4 } })
P("A", 23.37, "i", { -1.8, -0.25, 4 }, { 0, -22 }, { RH = { "c", 1.45, -0.6, 0.5 }, LH = { "c", -1.35, -0.95, 0.1 }, BL = { "w", 0.75, -0.5, 0.3, -0.4, -0.7, 0 } }, "N", { head = { 0, -4 } })
P("A", 23.70, "s", { -1.8, -0.2, 4 }, { 0, 14 }, { RH = { "c", 0.1, 0.4, 1.3 }, LH = SAYA, BL = { "w", 0.86, 0.5, 0.1, 0.45, -0.88, 0 } }, "N", { head = { 0, -10, 10 } })
P("A", 23.90, "s", { -1.8, -0.22, 4 }, { -2, 18 }, { RH = { "q", 0.9 }, LH = SAYA, BL = IN }, "N", { head = { 0, -12, 14 } })
P("A", 24.07, "s", { -1.8, -0.22, 4 }, { -2, 18 }, { RH = { "q", 0.3 }, LH = SAYA, BL = IN }, "N", { head = { 0, -12, 14 } })
P("A", 24.13, "i", { -1.8, -0.24, 4 }, { -3, 19 }, "iai", "N", { head = { 0, -12, 14 } })
P("A", 24.60, "s", { -1.8, -0.1, 4 }, { 2, 10 }, { RH = { "c", 1.35, -1.0, 0.15 }, LH = SAYA, BL = IN }, "N", { head = { 0, 2, 0 } })
P("A", 25.90, "s", { -1.8, -0.05, 4 }, { 3, 8 }, { RH = { "c", 1.35, -1.05, 0.1 }, LH = SAYA, BL = IN }, "N", { head = { 0, 8, 0 } })
-- the mage reaches for the staff once more, and the click lets go of every cut at the same time
P("B", 23.10, "s", { -22.4, -1.45, 4 }, { 89, 0 }, FLAT, "flat", { chest = { 0 }, head = { 0, 0, 0 } })
add("B", "RightHand", { { 23.40, { "c", 1.9, 0.4, 0.9 }, "s" } })
P("B", 23.75, "s", { -22.4, -1.42, 4 }, { 87, 0 }, { LH = FLAT.LH, RH = { "c", 1.0, 1.1, 1.1 } }, "flat", { chest = { -10 }, head = { 0, -20, 0 } })
P("B", 24.13, "s", { -22.4, -1.42, 4 }, { 87, 0 }, { LH = FLAT.LH, RH = { "c", 0.9, 1.2, 1.1 } }, "flat", { chest = { -12 }, head = { 0, -24, 0 } })
P("B", 24.23, "o", { -22.4, -0.6, 4 }, { 92, 0 }, { LH = { "c", -1.8, 0.2, 0.4 }, RH = { "c", 1.7, 0.4, 0.4 } }, "flat", { chest = { 14 }, head = { 0, 10, 0 } })
P("B", 24.47, "i", { -22.4, -1.45, 4 }, { 89, 0 }, FLAT, "flat", { chest = { 0 }, head = { 0, 0, 18 } })
-- the staff was thrown clear. it turns over slowly and stands by itself. 22.93
FREE[1] = 21.63
add("B", "fly", { { 21.63, -19, 23, 5.2, 40 }, { 22.10, -15.5, 27, 6, 500, "o" }, { 22.93, -12.5, 2.35, 7.5, 1452, "i" }, { 22.98, -12.5, 2.35, 7.5, 1446, "o" }, { 23.05, -12.5, 2.35, 7.5, 1454, "s" }, { 23.13, -12.5, 2.35, 7.5, 1451, "s" } })
SHEATHED[1], SHEATHED[2], SHEATHED[3] = { -1, 1.95 }, { 14.92, 17.18 }, { 23.95, 99 }

-- turn every look and aim into a heading, always the short way round
table.sort(turns, function(a, b) return a[1] < b[1] end)
local function where(who, t) local b, x = num(F[who].body, t, 5), num(F[who].side, t, 1) return b[1], x[1] end
for _, who in { "A", "B" } do for _, part in { "body", "side" } do finish(F[who][part]) end end
local last = { A = 0, B = 0 }
F.A.turn, F.B.turn = { { 0, 0 } }, { { 0, 0 } }
for _, k in turns do
	local who, ds, dx = k[2], k[3], k[4]
	if not ds then
		local s, x = where(who, k[1])
		local s2, x2 = where(if who == "A" then "B" else "A", k[1])
		ds, dx = s2 - s, x2 - x
	end
	local a = math.deg(math.atan2(-dx, ds)) - (if who == "B" then 180 else 0)
	a = last[who] + (a - last[who] + 180) % 360 - 180
	last[who] = a
	table.insert(F[who].turn, { k[1], a, k[5] or "s" })
end

local MARKS = {
	{ 1.00, "Cast", "Barrage" }, { 2.00, "Hit", "CutBolt" }, { 2.17, "Hit", "CutBolt" }, { 2.63, "Block", "Shield" }, { 2.97, "Cast", "ShieldBurst" }, { 3.80, "Cast", "Crescent" }, { 3.98, "Cast", "Crescent" }, { 4.27, "Cast", "GreatCrescent" },
	{ 4.50, "Blink", "" }, { 4.80, "Cast", "Crystals" }, { 5.43, "Blink", "" }, { 5.53, "Slam", "Overhead" }, { 5.97, "Block", "Clash" }, { 6.30, "Block", "Clash" }, { 6.63, "Block", "Clash" }, { 6.93, "Block", "Clash" }, { 7.23, "Block", "Clash" }, { 7.60, "Block", "Lock" },
	{ 8.40, "Hit", "Thrust" }, { 8.67, "Hit", "Launcher" }, { 9.73, "Slam", "SkyBeam" }, { 10.43, "Cast", "Lances" }, { 10.70, "Hit", "Cut" }, { 10.93, "Hit", "Cut" }, { 11.17, "Hit", "Cut" }, { 11.43, "Hit", "Launch" },
	{ 12.97, "Ultimate", "Moonfall" }, { 15.20, "Ultimate", "LastSting" }, { 17.27, "Hit", "CutMoon" }, { 17.97, "Hit", "MoonSplit" }, { 19.33, "Cast", "Beam" }, { 20.50, "Finisher", "" }, { 21.63, "Hit", "Last" }, { 21.80, "Slam", "Crater" }, { 24.13, "Hit", "Click" },
}
---------------------------------------------------------------- check
for _, f in F do for _, keys in f do finish(keys) end end
-- HIT depth: about 0 to 0.5 touches, below 0 misses, above 0.8 sinks in. The rest lists frames to look at.
local SIZE={UpperTorso=V(2,1.6,1),LowerTorso=V(2,.4,1),Head=V(1.2,1.2,1.2),Blade=BLADE_SIZE,Staff=STAFF_SIZE,Sword=V(.1,.1,.1)}
for _,s in {"Left","Right"} do SIZE[s.."UpperArm"]=V(1,1.169,1) SIZE[s.."LowerArm"]=V(1,1.052,1) SIZE[s.."Hand"]=V(1,.3,1) SIZE[s.."UpperLeg"]=V(1,1.217,1) SIZE[s.."LowerLeg"]=V(1,1.193,1) SIZE[s.."Foot"]=V(1,.3,1) end
local function sat(a,sa,b,sb)
 local d=b.Position-a.Position if d.Magnitude>(sa.Magnitude+sb.Magnitude)/2 then return (sa.Magnitude+sb.Magnitude)/2-d.Magnitude end local ax={a.XVector,a.YVector,a.ZVector} local bx={b.XVector,b.YVector,b.ZVector}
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
  local w,n=0 for pa,ca in a do for pb,cb in b do if pa=="Sword" or pb=="Sword" then continue end local d=sat(ca,SIZE[pa],cb,SIZE[pb]) if d>w then w=d n="A."..pa.."/B."..pb end end end
  local inside=false for _,k in SHEATHED do if t>=k[1] and t<k[2] then inside=true end end if not inside then for _,p in {"Head","UpperTorso","LowerTorso","LeftUpperLeg","RightUpperLeg","LeftLowerLeg","RightLowerLeg"} do local d=sat(a.Blade,SIZE.Blade,a[p],SIZE[p]) if d>.15 then table.insert(own,string.format("%.2f %s %.1f",t,p,d)) end end end
  local g=(a.LeftHand.Position-a.Sword*V(0,-.55,0)).Magnitude local ka,kb=span(F.A.LeftHand,t,3) if ka[2][1]=="h" and kb[2][1]=="h" and g>.45 then table.insert(loose,string.format("%.2f %.2f",t,g)) end
  if w>.5 then table.insert(worst,string.format("%.2f %s %.1f",t,n:gsub("Upper","U"):gsub("Lower","L"),w)) end
  for who,r in {A=a,B=b} do for p,cf in r do local s=SIZE[p]/2 local low=cf.Position.Y-math.abs(cf.XVector.Y)*s.X-math.abs(cf.YVector.Y)*s.Y-math.abs(cf.ZVector.Y)*s.Z if low<((p=="Blade" or p=="Staff") and -.6 or -.2) then table.insert(ground,string.format("%.2f %s.%s %.2f",t,who,(p:gsub("Upper","U"):gsub("Lower","L")),low)) end end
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
	-- a key only where a straight blend from the last one would show: 1 degree or 0.03 studs off, at most 6 frames apart
	local wanted, from = { [0] = true, [frames] = true }, 0
	for _, m in MARKS do wanted[math.round(m[1] * 30) * 2] = true end
	local function straight(a, b)
		for i = a + 1, b - 1 do for part, cf in samples[i] do
			local blend = samples[a][part]:Lerp(samples[b][part], (i - a) / (b - a))
			local _, angle = blend.Rotation:ToObjectSpace(cf.Rotation):ToAxisAngle()
			if math.abs(angle) > rad(1) or (blend.Position - cf.Position).Magnitude > 0.03 then return false end
		end end
		return true
	end
	for i = 1, frames do
		if wanted[i] then from = i continue end
		if i + 1 - from > 6 or not straight(from, i + 1) then wanted[i] = true from = i end
	end
	for i = 0, frames do
		local keep = wanted[i]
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
	do -- the weapon, on an animated joint in the right hand
		local held = Instance.new("Model") held.Name = if who == "A" then "Hornetsong" else "Tidemoon"
		local base = Instance.new("Part")
		base.Name, base.Size, base.Transparency, base.Massless, base.CanCollide, base.CanTouch, base.CanQuery = "SwordRoot", V(0.2, 0.2, 0.2), 1, true, false, false, false
		base.CFrame = rig.RightHand.CFrame * GRIP
		local source = workspace[held.Name]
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
	if who == "A" then
		local sheath, shell = Instance.new("Model"), workspace.HornetsongSheath
		sheath.Name = "Sheath"
		local seat = rig.LowerTorso.CFrame * CFrame.new(0, -0.2, 0) * SHEATH_AT
		for _, mesh in shell:GetDescendants() do
			if mesh:IsA("MeshPart") then
				local copy = mesh:Clone()
				copy.CFrame = seat * shell:GetPivot():ToObjectSpace(mesh.CFrame)
				copy.Anchored, copy.Massless, copy.CanCollide, copy.CanTouch, copy.CanQuery = false, true, false, false, false
				local weld = Instance.new("Weld")
				weld.Part0, weld.Part1, weld.C0, weld.Parent = rig.LowerTorso, copy, rig.LowerTorso.CFrame:ToObjectSpace(copy.CFrame), copy
				copy.Parent = sheath
			end
		end
		sheath.Parent = rig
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
