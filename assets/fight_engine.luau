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
local CHECK_ONLY = false
local SCENE, CLIP = "DemoFight", "DemoFight"          -- Workspace.<SCENE>, ReplicatedStorage.<SCENE>Clips
local NAME = { A = "Attacker", B = "Victim" }
local HOME = { A = -9, B = 5 }                        -- where each rig's root stands on the fight line
local FPS, T = 30, 3                                  -- key snapping rate, length in seconds
local CENTER = CFrame.new(0, 0, -40) * CFrame.Angles(0, -math.pi / 2, 0) -- stage origin on the floor; +s runs to world +X
local TEMPLATE = nil                                  -- R15 rig to clone; nil = first R15 rig found in Workspace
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
local function fold(who, t, ease, b, c) pose(who, t, ease, { body = b, chest = c or { -46 }, head = { 0, -26 }, LH = { "c", -1.5, 0.3, 1.3 }, RH = { "c", 1.5, 0.35, 1.3 }, LF = { "p", -0.5, -1.3, 1.05 }, RF = { "p", 0.5, -1.1, 1.2 } }) end

---------------------------------------------------------------- CHOREOGRAPHY: replace from here down to "check"
-- 0.0 A stands relaxed, B is tense and gives ground
pose("A", 0, nil, { body = { -9, -0.1, 2, -14 }, chest = { 0, 4 }, head = { 1, -4 }, LH = LOW_L, RH = LOW_R, LF = { "g", -8.55, -0.6 }, RF = { "g", -9.35, 0.6 } })
pose("A", 0.35, "s", { body = { -9, -0.05, 3, -14 }, chest = { 2, 4 }, head = { 1, -6 }, LH = LOW_L, RH = LOW_R })
pose("B", 0, nil, { body = { 5, -0.32, -4, 26 }, chest = { -4, -4 }, head = { 1, 2 }, LH = { "c", -0.45, 0.35, 0.95 }, RH = { "c", 0.4, 0.1, 1.6 }, LF = { "g", 5.85, -0.6, out = 45 }, RF = { "g", 4.2, 0.45, out = 5 } })
add("B", "body", { { 0.35, 5.05, -0.38, -7, 26 }, { 0.65, 5.25, -0.42, 2, 24 }, { 0.97, 5.3, -0.45, 4, 20 } })
pose("B", 0.97, "s", { chest = { 6, 0 }, head = { 1 }, LH = { "c", -0.55, 0.9, 1.0 }, RH = { "c", 0.5, 0.75, 1.2 }, LF = { "g", 5.85, -0.6, out = 45 }, RF = { "g", 4.2, 0.45, out = 5 } })

-- 0.4 anticipation: deep coil. 0.73 dash. 1.00 gut punch
step("A", "LeftFoot", 0.42, 0.56, -8.55, -8.2, -0.6)
step("A", "RightFoot", 0.50, 0.64, -9.35, -10.0, 0.65)
pose("A", 0.65, "s", { body = { -9.35, -0.76, -42, -14 }, chest = { -14 }, head = { 1 }, LH = { "c", -1.25, -0.8, -0.5 }, RH = { "c", 1.25, -0.8, -0.5 } })
pose("A", 0.73, "s", { body = { -9.45, -0.82, -46, -14 }, chest = { -15 }, LH = { "c", -1.25, -0.8, -0.55 }, RH = { "c", 1.25, -0.8, -0.55 }, LF = { "g", -8.2, -0.6 }, RF = { "g", -10.0, 0.65 } })
dash("A", 0.73, 1.00, -9.45, 1.6)
local GUT = { "oC", 0.05, -0.5, -0.5 }
pose("A", 1.00, "l", { body = { 1.6, -0.6, -30, 40 }, chest = { -4, 24 }, RH = GUT, LH = { "c", -1.2, -0.5, 0 }, LF = { "g", 0.4, -0.6 }, RF = { "g", 2.3, 0.45 } })
table.insert(hits, { 1.03, "A", "RightHand", "UpperTorso" })

-- 1.03-1.20 hit-stop: both nearly frozen, B folded round the fist and lifted
pose("A", 1.20, "o", { body = { 1.95, -0.64, -31, 45 }, chest = { -4, 28 }, RH = GUT, LH = { "c", -1.2, -0.5, 0 }, LF = { "g", 0.7, -0.6 }, RF = { "g", 2.6, 0.45 } })
fold("B", 1.09, "o", { 5.55, 0.95, -8 })
fold("B", 1.20, "l", { 5.7, 1.0, -10 }, { -50, 0, 4 })

-- 1.20 release: B is thrown back, lands and skids to a stop; A follows through, then settles
fold("B", 1.40, "l", { 9.0, 0.7, -4 }, { -40 })
pose("B", 1.63, "l", { body = { 12.0, -0.5, -14 }, chest = { -20 }, head = { 0.3, -12 }, LH = { "c", -1.5, -0.4, 0.7 }, RH = { "c", 1.5, -0.4, 0.7 }, LF = { "g", 12.4, -0.65 }, RF = { "g", 11.2, 0.55 } })
pose("B", 1.97, "o", { body = { 13.8, -0.75, -24 }, chest = { -24 }, head = { 0.5, -4 }, LH = { "c", -0.5, -0.9, 0.8 }, RH = { "c", 1.2, -1.0, 0.7 }, LF = { "g", 14.3, -0.65 }, RF = { "g", 13.0, 0.55 } })
pose("B", 2.97, "s", { body = { 13.8, -0.55, -16 }, chest = { -18 }, head = { 1, 0 }, LH = { "c", -0.5, -0.8, 0.8 }, RH = { "c", 1.2, -0.9, 0.7 }, LF = { "g", 14.3, -0.65 }, RF = { "g", 13.0, 0.55 } })
pose("A", 1.40, "o", { body = { 2.2, -0.6, -28, 52 }, chest = { -4, 30 }, RH = { "c", 0.7, 0.35, 1.45 }, LH = { "c", -1.2, -0.5, 0 }, LF = { "g", 0.7, -0.6 }, RF = { "g", 2.6, 0.45 } })
pose("A", 2.00, "s", { body = { 1.7, -0.12, 0, 16 }, chest = { 0, 2 }, head = { 1, -4 }, RH = LOW_R, LH = LOW_L })
pose("A", 2.97, "s", { body = { 1.7, -0.08, 2, 14 }, chest = { 1, 3 }, head = { 1, -4 }, RH = LOW_R, LH = LOW_L, LF = { "g", 0.7, -0.6 }, RF = { "g", 2.6, 0.45 } })

---------------------------------------------------------------- check
for _, f in F do for _, keys in f do finish(keys) end end
-- HIT depth: about 0 to 0.5 touches, below 0 misses, above 0.8 sinks in. The rest lists frames to look at.
local SIZE={UpperTorso=V(2,1.6,1),LowerTorso=V(2,.4,1),Head=V(1.2,1.2,1.2)}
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
 local worst,ground,pops,ov,prev={},{}, {},{},nil
 for i=0,math.round(T*FPS) do local t=i/FPS local a,b=solve("A",t),solve("B",t)
  local w,n=0 for pa,ca in a do for pb,cb in b do local d=sat(ca,SIZE[pa],cb,SIZE[pb]) if d>w then w=d n="A."..pa.."/B."..pb end end end
  if w>.5 then table.insert(worst,string.format("%.2f %s %.1f",t,n:gsub("Upper","U"):gsub("Lower","L"),w)) end
  for who,r in {A=a,B=b} do for p,cf in r do local s=SIZE[p]/2 local low=cf.Position.Y-math.abs(cf.XVector.Y)*s.X-math.abs(cf.YVector.Y)*s.Y-math.abs(cf.ZVector.Y)*s.Z if low<-.2 then table.insert(ground,string.format("%.2f %s.%s %.2f",t,who,(p:gsub("Upper","U"):gsub("Lower","L")),low)) end end
   if prev then for p,cf in r do local rel=cf if p:find("Arm") or p:find("Leg") then local _,ang=(prev[who][p].Rotation:Inverse()*cf.Rotation):ToAxisAngle() ang=math.deg(math.abs(ang)) if ang>135 then table.insert(pops,string.format("%.2f:%s.%s %d",t,who,p,ang)) end end end end end
  for k,o in over do if o>.3 then table.insert(ov,string.format("%.2f:%s +%.2f",t,k,o)) end end
  prev={A=a,B=b} end
 table.insert(out,"OVERLAP over 0.5 studs, frames "..#worst.." | "..table.concat(worst," | ")) table.insert(out,"BELOW FLOOR, frames "..#ground.." | "..table.concat(ground," | "))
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
local skin, orange, navy = Color3.fromRGB(234, 184, 146), Color3.fromRGB(232, 106, 28), Color3.fromRGB(28, 48, 120)
local blue, white = Color3.fromRGB(40, 78, 190), Color3.fromRGB(240, 240, 235)
local LOOK = {
	A = { Head = skin, UpperTorso = orange, LowerTorso = navy, UpperArm = skin, LowerArm = skin, Hand = navy, UpperLeg = orange, LowerLeg = orange, Foot = navy },
	B = { Head = skin, UpperTorso = white, LowerTorso = blue, UpperArm = blue, LowerArm = blue, Hand = white, UpperLeg = blue, LowerLeg = blue, Foot = white },
}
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
