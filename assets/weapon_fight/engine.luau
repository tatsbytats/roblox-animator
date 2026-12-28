-- Two-fighter R15 scene, authored pose-to-pose on one shared timeline and baked to KeyframeSequences.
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
-- weapon (BL): which way it points and where its cutting edge looks: {space, dir x,y,f, edge x,y,f}   w stage axes, c chest, p hips, d {x, f} dragged on the floor,
--   q sits in the sheath on the left hip (hand {"q", d}: on the handle, drawn out by d; d below 0 = along the sheath),
--   oC | oH | oP: the blade points at an offset from the opponent's chest | head | hips.  LH = {"h", gap}: left hand on the handle, gap studs behind the right
-- This file is the engine. scripts/fight.py puts a fight file (SETTINGS + MOVES) into it; there is no need to edit it for a new fight.
local MODE, FROM, TO = "@MODE@", 0, 0 -- check | frames | build. Only build changes the place
local FPS = 30 -- key snapping rate
--@SETTINGS@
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
-- weapon: local +Y = blade or shaft, -X = cutting edge, origin = right hand
local SHEATHED = { A = {}, B = {} } -- lists of { from, to }: the sword stays in the sheath whatever the hand does
local FREE = { A = math.huge, B = math.huge } -- from this time the weapon flies on its own "fly" track {s, y, x, angle}
local GRIP = CFrame.Angles(-pi/2, 0, 0) -- rest pose of the sword joint in the right hand
local function sword(dir, edge)
	dir = dir.Unit
	local x = -(edge - dir * edge:Dot(dir)).Unit
	return CFrame.fromMatrix(Vector3.zero, x, dir, x:Cross(dir))
end
-- where the sheathed sword's grip sits, from the hips: handle forward, tip back, cutting edge up
local SHEATH_AT = CFrame.new(-0.78, 0.5, -1.0) * sword(V(-0.48, -0.2, 0.85), V(0, 1, 0))
local function solve(who, t)
	local f, face, held = F[who], heading(who, t), WEAPON[who]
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
		if not blade then return chest * V(-0.45, 0, -1.2) end -- bare hands: a guard instead of a handle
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
		if side == 1 and held and #f.blade > 0 then
			grip = w.RightHand.Position
			local function aim(k)
				local n = k[1]
				if n == "q" then return (pivot * SHEATH_AT).Rotation end
				if n == "d" then
					local a = math.asin(math.clamp(grip.Y / math.sqrt(held.tip^2 + (held.edge or 0)^2), 0, 0.95)) - math.atan((held.edge or 0) / held.tip)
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
			for _, k in SHEATHED[who] do if t >= k[1] and t < k[2] then w.Sword = pivot * SHEATH_AT end end
			if t >= FREE[who] then
				local p = num(f.fly, t, 4)
				w.Sword = CFrame.new(p[3], p[2], -p[1]) * CFrame.Angles(rad(p[4]), 0, 0) * CFrame.Angles(0, pi / 2, 0)
			end
			w[held.part] = w.Sword * held.at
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

---------------------------------------------------------------- pose library
-- P(who, t, ease, {s, y, x}, {pitch, yaw, roll}, arms, legs, extra)   where on the stage, how the body leans, what the limbs do
--   legs "L" | "R" = wide stance with that foot in front, "N" = standing, or a table. extra = chest, head, or any single limb
-- look(who, t) turns a fighter to the other one, aim(who, t, ds, dx) along a direction on the stage
local function cut(t, part) table.insert(hits, { t, "A", WEAPON.A.part, part or "UpperTorso" }) end
local function strike(t, part) table.insert(hits, { t, "B", WEAPON.B.part, part or "UpperTorso" }) end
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

local MARKS = {} -- { time, name, value }: keyframe markers for the game's own scripts

---------------------------------------------------------------- MOVES
--@MOVES@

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

---------------------------------------------------------------- check
for _, f in F do for _, keys in f do finish(keys) end end
-- HIT depth: about 0 to 0.5 touches, below 0 misses, above 0.8 sinks in. The rest lists frames to look at.
local SIZE={UpperTorso=V(2,1.6,1),LowerTorso=V(2,.4,1),Head=V(1.2,1.2,1.2),Sword=V(.1,.1,.1)}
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
local function sizeOf(who,p) return if WEAPON[who] and WEAPON[who].part==p then WEAPON[who].size else SIZE[p] end
local out={}
if MODE=="frames" then -- every frame relative to fighter A's root, for placing effects
 local function put(v) for _,n in {v.X,v.Y-3,v.Z+HOME.A} do table.insert(out,string.format("%.3f",n)) end end
 local function dir(v) for _,n in {v.X,v.Y,v.Z} do table.insert(out,string.format("%.3f",n)) end end
 for i=FROM,math.min(TO,math.round(T*FPS)) do if i%20==0 then task.wait() end
  for _,who in {"A","B"} do local r=solve(who,i/FPS) local w=r.Sword or r.RightHand*CFrame.Angles(pi,0,0) put(w.Position) dir(w.YVector)
   for _,n in {"LowerTorso","UpperTorso","Head","LeftHand","RightHand","LeftFoot","RightFoot"} do put(r[n].Position) end end end
 return table.concat(out,",")
end
if MODE=="check" then
 for _,h in hits do local t=math.round(h[1]*FPS)/FPS local a,b=solve("A",t),solve("B",t) local me,you=(h[2]=="A" and a or b),(h[2]=="A" and b or a)
  table.insert(out,string.format("HIT %.2f %s.%s -> %s depth %+.2f",t,h[2],h[3],h[4],sat(me[h[3]],sizeOf(h[2],h[3]),you[h[4]],sizeOf(h[2]=="A" and "B" or "A",h[4])))) end
 local worst,ground,pops,ov,prev={},{}, {},{},nil local own,loose={},{}
 for i=0,math.round(T*FPS) do if i%12==0 then task.wait() end local t=i/FPS local a,b=solve("A",t),solve("B",t)
  local w,n=0 for pa,ca in a do for pb,cb in b do if pa=="Sword" or pb=="Sword" then continue end local d=sat(ca,sizeOf("A",pa),cb,sizeOf("B",pb)) if d>w then w=d n="A."..pa.."/B."..pb end end end
  for who,r in {A=a,B=b} do local W=WEAPON[who] if W and r.Sword and t<FREE[who] then
   local inside=false for _,k in SHEATHED[who] do if t>=k[1] and t<k[2] then inside=true end end
   if W.edge and not inside then for _,p in {"Head","UpperTorso","LowerTorso","LeftUpperLeg","RightUpperLeg","LeftLowerLeg","RightLowerLeg"} do local d=sat(r[W.part],W.size,r[p],SIZE[p]) if d>.15 then table.insert(own,string.format("%.2f %s.%s %.1f",t,who,p,d)) end end end
   local g=r.Sword:PointToObjectSpace(r.LeftHand.Position) local ka,kb=span(F[who].LeftHand,t,3)
   if ka[2][1]=="h" and kb[2][1]=="h" and math.sqrt(g.X^2+g.Z^2)>.45 then table.insert(loose,string.format("%.2f %s %.2f",t,who,math.sqrt(g.X^2+g.Z^2))) end end end
  if w>.5 then table.insert(worst,string.format("%.2f %s %.1f",t,n:gsub("Upper","U"):gsub("Lower","L"),w)) end
  for who,r in {A=a,B=b} do for p,cf in r do local s=sizeOf(who,p)/2 local low=cf.Position.Y-math.abs(cf.XVector.Y)*s.X-math.abs(cf.YVector.Y)*s.Y-math.abs(cf.ZVector.Y)*s.Z if low<((WEAPON[who] and p==WEAPON[who].part) and -.6 or -.2) then table.insert(ground,string.format("%.2f %s.%s %.2f",t,who,(p:gsub("Upper","U"):gsub("Lower","L")),low)) end end
   if prev then for p,cf in r do local rel=cf if p:find("Arm") or p:find("Leg") then local _,ang=(prev[who][p].Rotation:Inverse()*cf.Rotation):ToAxisAngle() ang=math.deg(math.abs(ang)) if ang>135 then table.insert(pops,string.format("%.2f:%s.%s %d",t,who,p,ang)) end end end end end
  for k,o in over do if o>.3 then table.insert(ov,string.format("%.2f:%s +%.2f",t,k,o)) end end
  prev={A=a,B=b} end
 table.insert(out,"OVERLAP over 0.5 studs, frames "..#worst.." | "..table.concat(worst," | ")) table.insert(out,"BELOW FLOOR, frames "..#ground.." | "..table.concat(ground," | "))
table.insert(out,"BLADE IN OWN BODY, frames "..#own.." | "..table.concat(own," | ")) table.insert(out,"LEFT HAND OFF HANDLE, frames "..#loose.." | "..table.concat(loose," | "))
 for _,h in hits do local W=WEAPON[h[2]] if W and W.edge and h[3]==W.part then local t=math.round(h[1]*FPS)/FPS local p,q=solve(h[2],t-1/60),solve(h[2],t) local v=q.Sword*V(0,4,0)-p.Sword*V(0,4,0) table.insert(out,string.format("EDGE %.2f %s leads %.2f speed %.0f studs/s",t,h[2],(-q.Sword.XVector):Dot(v.Unit),v.Magnitude*60)) end end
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
local storage, serverStorage = game.ReplicatedStorage, game.ServerStorage
local lineup = workspace:FindFirstChild("AnimationLineup")
local template = TEMPLATE or lineup and lineup:FindFirstChild("Rig_Idle")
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

local function prop(name) return assert(workspace:FindFirstChild(name) or storage:FindFirstChild(name), "No model called " .. name .. " in Workspace or ReplicatedStorage") end
for _, w in WEAPON do prop(w.model) if w.sheath then prop(w.sheath) end end

local folder, clips = Instance.new("Folder"), Instance.new("Folder")
folder.Name, clips.Name = SCENE, SCENE .. "Clips"
folder:SetAttribute("PlaybackSpeed", if old then old:GetAttribute("PlaybackSpeed") else 1)
folder:SetAttribute("RigA", NAME.A) folder:SetAttribute("RigB", NAME.B) folder:SetAttribute("HomeA", HOME.A)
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
	local weapon = WEAPON[who]
	if weapon then -- on an animated joint in the right hand
		local held = Instance.new("Model") held.Name = weapon.model
		local base = Instance.new("Part")
		base.Name, base.Size, base.Transparency, base.Massless, base.CanCollide, base.CanTouch, base.CanQuery = "SwordRoot", V(0.2, 0.2, 0.2), 1, true, false, false, false
		base.CFrame = rig.RightHand.CFrame * GRIP
		local source = prop(weapon.model)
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
	if weapon and weapon.sheath then
		local sheath, shell = Instance.new("Model"), prop(weapon.sheath)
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
	for _, v in saves:GetChildren() do -- never take the slot of a same-named rig in another scene
		if v:IsA("ObjectValue") and v.Name == rig.Name and v:FindFirstChild(CLIP) and (not v.Value or not v.Value:IsDescendantOf(workspace) or (old and v.Value:IsDescendantOf(old))) then slot = v end end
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
