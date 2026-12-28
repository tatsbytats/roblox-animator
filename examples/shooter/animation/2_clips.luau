-- Idle, Run, Slide, Dash, DiveRoll, gun poses and gun movement for R15, posed in code and baked to KeyframeSequences.
-- Each clip is saved on its own rig in Workspace.AnimationRoom (opens in the Clip Editor) and copied to
-- ReplicatedStorage.MovementClips. Re-running replaces only clips this script made (attribute "MovementStudy").
--
-- Units: studs, seconds, degrees. f = forward, y = height above ground.
-- Signs: hip +X forward | knee -X bends | elbow +X bends | spine -X leans forward
local FLOOR_ONLY = false      -- true: renew only the clips saved on the figures, not the game's
local ONLY = nil                           -- e.g. { Run = true } rebuilds just that clip
local EVEN_OPEN = nil                      -- e.g. { Run = true } also replaces that rig's saved clip while the Clip Editor has it open
local FPS, LIVE = 30, "MovementClips"      -- 30 fps = one key per Clip Editor frame
local ROOM = assert(workspace:FindFirstChild("MeleeFloor") or workspace:FindFirstChild("AnimationRoom"), "run 7_melee_floor.luau first")
local MODEL = ROOM:FindFirstChild("Rig_Idle") or game.ServerStorage:FindFirstChild("MeleeTemplateRig") or assert(ROOM:FindFirstChildWhichIsA("Humanoid", true), "no rig on the floor").Parent   -- any rig: only its joints are read
local rad, cos, sin, pi = math.rad, math.cos, math.sin, math.pi
local THIGH, SHIN, ANKLE, HALF_FOOT, HIP_Y, HIP_X = 0.82, 0.93, 0.25, 0.5, 2.0, 0.5

---------------------------------------------------------------- curves
-- Smooth spline through {t, value} keys. Extremes get flat tangents = slow in / slow out.
local function curve(keys, period)
	local n = #keys
	local function key(i)
		if period then
			local w = (i - 1) // n
			local k = keys[(i - 1) % n + 1]
			return k[1] + w * period, k[2]
		end
		local k = keys[math.clamp(i, 1, n)]
		return k[1], k[2]
	end
	local function tangent(i)
		local t0, v0 = key(i - 1) local t1, v1 = key(i) local t2, v2 = key(i + 1)
		if t1 == t0 or t2 == t1 then return 0 end
		local a, b = (v1 - v0) / (t1 - t0), (v2 - v1) / (t2 - t1)
		if a * b <= 0 then return 0 end
		return 2 * a * b / (a + b)
	end
	return function(t)
		if period then t = (t - keys[1][1]) % period + keys[1][1]
		else t = math.clamp(t, keys[1][1], keys[n][1]) end
		local i = 1
		while i < (period and n or n - 1) and t >= (key(i + 1)) do i += 1 end
		local t0, v0 = key(i) local t1, v1 = key(i + 1)
		local h = t1 - t0
		if h <= 0 then return v0 end
		local s = (t - t0) / h
		local m0, m1 = tangent(i) * h, tangent(i + 1) * h
		return (2*s^3 - 3*s^2 + 1)*v0 + (s^3 - 2*s^2 + s)*m0 + (3*s^2 - 2*s^3)*v1 + (s^3 - s^2)*m1
	end
end
local function R(x, y, z) return CFrame.Angles(0, 0, rad(z or 0)) * CFrame.Angles(0, rad(y or 0), 0) * CFrame.Angles(rad(x or 0), 0, 0) end

---------------------------------------------------------------- leg IK
local stats = { overreach = 0 }
-- foot = {x, f, y, pitch, yaw}: ankle position + sole angle, in ground space
local function solveLeg(pelvis, side, foot)
	local hip = (pelvis * CFrame.new(side * HIP_X, 0, 0))
	local target = Vector3.new(foot.x, foot.y, -foot.f)
	local d = target - hip.Position
	local D = d.Magnitude
	stats.overreach = math.max(stats.overreach, D - (THIGH + SHIN))
	D = math.min(D, THIGH + SHIN - 0.002)
	local up = -d.Unit
	local fwd = (CFrame.Angles(0, rad(foot.yaw or 0), 0)).LookVector
	local right = fwd:Cross(up).Unit
	local base = CFrame.fromMatrix(Vector3.zero, right, up, right:Cross(up))
	local a = math.acos(math.clamp((THIGH^2 + D^2 - SHIN^2) / (2*THIGH*D), -1, 1))
	local k = math.acos(math.clamp((THIGH^2 + SHIN^2 - D^2) / (2*THIGH*SHIN), -1, 1))
	local thigh = base * CFrame.Angles(a, 0, 0)
	local knee = CFrame.Angles(-(pi - k), 0, 0)
	local sole = CFrame.Angles(0, rad(foot.yaw or 0), 0) * CFrame.Angles(rad(foot.pitch or 0), 0, 0)
	return hip.Rotation:Inverse() * thigh, knee, (thigh * knee):Inverse() * sole
end
-- Ankle position while the sole rolls heel -> flat -> toe over a point fixed on the ground.
local function planted(f, pitch)
	local s = pitch >= 0 and -1 or 1
	local th = rad(pitch)
	return f + s*HALF_FOOT + (-s*HALF_FOOT*cos(th) - ANKLE*sin(th)), (-s*HALF_FOOT*sin(th) + ANKLE*cos(th))
end

-- b = {dy, dx, df, pelvis={x,y,z}, chest={..}, chestY, head={..}, LA/RA={x,y,z}, LE/RE, LW/RW, L=foot, R=foot}
local function pose(b)
	local root = CFrame.new(b.dx or 0, b.dy or 0, -(b.df or 0)) * R(unpack(b.pelvis))
	local pelvis = CFrame.new(0, HIP_Y, 0) * root
	local out = {
		LowerTorso = root,
		UpperTorso = CFrame.new(0, b.chestY or 0, 0) * R(unpack(b.chest)),
		Head = R(unpack(b.head)),
		LeftUpperArm = R(unpack(b.LA)), RightUpperArm = R(unpack(b.RA)),
		LeftLowerArm = R(b.LE), RightLowerArm = R(b.RE),
		LeftHand = R(b.LW or 0), RightHand = R(b.RW or 0),
	}
	out.LeftUpperLeg, out.LeftLowerLeg, out.LeftFoot = solveLeg(pelvis, -1, b.L)
	out.RightUpperLeg, out.RightLowerLeg, out.RightFoot = solveLeg(pelvis, 1, b.R)
	return out
end

---------------------------------------------------------------- gait (walk + run)
local function gait(g)
	local T, d, v = g.T, g.duty, g.speed
	local rollPitch = curve(g.stancePitch)
	local function stance(p)
		local pitch = rollPitch(p)
		local f, y = planted(g.f0 - v*T*p, pitch)
		return f, y, pitch
	end
	-- Swing: Hermite through keys, leaving and re-entering the stance at matching velocity.
	local keys = { { d, stance(d) } }
	for _, k in g.swing do table.insert(keys, k) end
	table.insert(keys, { 1, stance(0) })
	local e = 1e-3
	local tan = {}
	for c = 2, 4 do
		tan[c] = {}
		local a, b2 = { stance(d - e) }, { stance(d) }
		tan[c][1] = (b2[c-1] - a[c-1]) / e
		a, b2 = { stance(0) }, { stance(e) }
		tan[c][#keys] = (b2[c-1] - a[c-1]) / e
		for i = 2, #keys - 1 do tan[c][i] = (keys[i+1][c] - keys[i-1][c]) / (keys[i+1][1] - keys[i-1][1]) end
	end
	local function foot(p, side)
		p %= 1
		local f, y, pitch
		if p <= d then f, y, pitch = stance(p) else
			local i = 1
			while i < #keys - 1 and p >= keys[i+1][1] do i += 1 end
			local h = keys[i+1][1] - keys[i][1]
			local s = (p - keys[i][1]) / h
			local r = {}
			for c = 2, 4 do
				r[c] = (2*s^3-3*s^2+1)*keys[i][c] + (s^3-2*s^2+s)*h*tan[c][i] + (3*s^2-2*s^3)*keys[i+1][c] + (s^3-s^2)*h*tan[c][i+1]
			end
			f, y, pitch = r[2], r[3], r[4]
		end
		return { x = side*g.width, f = f, y = y, pitch = pitch, yaw = -side*(g.toeOut or 0) }
	end
	local dy = curve(g.bob, 0.5)
	local armX, elbow = g.arm and curve(g.arm, 1), g.elbow and curve(g.elbow, 1)
	local function c1(p, lag) return cos(2*pi*(p - lag)) end
	return function(t)
		local p = t / T
		local beat = p + (g.lead or 0)                                  -- moves arms and twist onto the legs' beat
		local yaw = -g.hipYaw * c1(beat, 0.02)
		local chestYaw = (g.hipYaw + g.chestYaw) * c1(beat, 0.06)          -- chest trails the hips
		local roll = -g.hipRoll * sin(2*pi*(p + 0.02))
		local bounce = dy(p - 0.05)                                     -- head reacts late
		-- weight: the chest is thrown forward by each landing and the head after it, the shoulder over the planted foot
		-- drops, and the left step lands heavier than the right
		local function hit(lag) return math.max(0, cos(4*pi*(p - lag)))^2 end
		local jolt, nod = (g.jolt or 0) * (hit(0.10) - 0.4), (g.jolt or 0) * (hit(0.15) - 0.4)
		local dip = (g.dip or 0) * cos(2*pi*(p - 0.10))
		local limp = -(g.uneven or 0) * cos(2*pi*(p - 0.10))
		local function arm(q, side)                                     -- shoulder, elbow, wrist: each later
			local x = armX(q)
			if g.armBias then x *= 1 + side*g.armBias end                 -- the right arm works harder
			return { x, side * math.max(x, 0) * g.armIn, side*g.armOut }, elbow(q - 0.05), (g.wrist or 12)*sin(2*pi*(q - 0.12))
		end
		if g.arms then arm = g.arms end
		local LA, LE, LW = arm(beat + 0.5 - 0.03, -1)
		local RA, RE, RW = arm(beat - 0.03, 1)
		return (g.hold or pose)({
			dy = dy(p) + limp, dx = -g.sway * sin(2*pi*(p + 0.02)), df = g.df or 0,
			pelvis = { g.lean[1] + g.pitchBob * cos(4*pi*(p - 0.1)), yaw, roll },
			chest = { g.lean[2] - g.pitchBob * cos(4*pi*(p - 0.16)) - jolt, chestYaw, -roll*1.3 + dip }, chestY = (dy(p) - g.bobMid) * 0.12,
			head = { g.lean[3] - (bounce - g.bobMid)*14 + jolt - 0.6*nod, -(yaw + chestYaw)*0.9, roll*0.3 - 0.7*dip },
			LA = LA, LE = LE, LW = LW, RA = RA, RE = RE, RW = RW,
			L = foot(p, -1), R = foot(p + 0.5, 1),
		}, p)
	end
end

-- War run: a loaded sprint under fire. Slower, longer strides than a light run; the body is hunched and thrown forward, every
-- landing sinks the hips and jolts the chest, the shoulders dip over the planted foot and the fists rip from chin to behind the hip.
local run = { T = 13/30, duty = 0.225, speed = 22, lead = 0.21, f0 = 0.67, width = 0.54, toeOut = 5,
	stancePitch = { {0, 7}, {0.035, 0}, {0.105, -6}, {0.225, -62} },
	swing = { {0.29, -1.56, 1.08, -78}, {0.37, -1.62, 1.36, -90}, {0.46, -1.20, 1.36, -98}, {0.54, -0.68, 1.10, -84}, {0.62, -0.16, 0.82, -54}, {0.70, 0.30, 0.70, -26}, {0.79, 0.66, 0.66, -6}, {0.89, 0.76, 0.46, 5} },
	bob = { {0.0, -0.36}, {0.085, -0.60}, {0.22, -0.14}, {0.36, 0.14} }, bobMid = -0.25,
	arm = { {0.00, 92}, {0.09, 82}, {0.28, 0}, {0.48, -58}, {0.57, -53}, {0.78, 16} },
	elbow = { {0.02, 108}, {0.13, 114}, {0.33, 82}, {0.52, 58}, {0.66, 72}, {0.84, 98} }, wrist = 4,
	armIn = 0.42, armOut = 13, armBias = 0.06, hipYaw = 13, chestYaw = 27, hipRoll = 3, sway = 0.03, df = -0.05, lean = { -24, -20, 32 }, pitchBob = 6,
	jolt = 11, dip = 8, uneven = 0.045 }

local IDLE_L, IDLE_R = { x = -0.56, f = 0.20, yaw = 12 }, { x = 0.60, f = -0.14, yaw = -18 }
local function flat(ft) return { x = ft.x, f = ft.f, y = ANKLE, pitch = 0, yaw = ft.yaw } end
local IDLE_T = 4
local function idle(t)
	local w = 2*pi*t/IDLE_T
	local function wave(lag) return sin(2*w - lag) end   -- two breaths ...
	local shift = sin(w)                                 -- ... per one weight shift
	return pose {
		dy = -0.10 + 0.018*wave(0.2) - 0.02*shift^2, dx = 0.10 + 0.05*shift, df = 0.02,
		pelvis = { -1, 6 + 1.5*shift, 2.5 + 1.2*shift },
		chest = { -2 + 2.6*wave(0), -4 - 2*sin(w - 0.4), -3.5 - 1.5*sin(w - 0.3) }, chestY = 0.025*wave(0),
		head = { 2 - 1.8*wave(0.7), 4*sin(w - 0.9), 1.5 + sin(w - 0.8) },
		LA = { -6 + 2*wave(0.6), -8, -8 - 1.8*wave(0.4) }, LE = 20 + 3*wave(1.0), LW = 4*wave(1.5),
		RA = { -2 + 2*wave(0.6), 8, 9 + 1.8*wave(0.4) }, RE = 26 + 3*wave(1.0), RW = 4*wave(1.5),
		L = flat(IDLE_L), R = flat(IDLE_R),
	}
end


---------------------------------------------------------------- actions (slide, dash, rolls)
-- Forward kinematics on the real rig, used to keep a tumbling body on the floor and to measure the result.
local JOINT, SIZE, ORDER = {}, {}, { "LowerTorso", "UpperTorso", "Head" }
for _, s in { "Left", "Right" } do for _, n in { "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot" } do table.insert(ORDER, s .. n) end end
do
	local rig = MODEL
	for _, j in rig:GetDescendants() do
		if j:IsA("AnimationConstraint") and j.Attachment1 then JOINT[j.Attachment1.Parent.Name] = { j.Attachment0.Parent.Name, j.Attachment0.CFrame, j.Attachment1.CFrame:Inverse() }
		elseif j:IsA("Motor6D") then JOINT[j.Part1.Name] = { j.Part0.Name, j.C0, j.C1:Inverse() } end
	end
	for _, n in ORDER do SIZE[n] = rig[n].Size / 2 end
end
local function world(p)
	local W = { HumanoidRootPart = CFrame.new(0, 3, 0) }
	for _, n in ORDER do local j = JOINT[n] W[n] = W[j[1]] * j[2] * (p[n] or CFrame.identity) * j[3] end
	return W
end
local function lowest(p, skip)
	local low, who = math.huge, ""
	for n, cf in world(p) do
		local h = SIZE[n]
		if not h or (skip and n:find(skip)) then continue end
		-- limbs and head are rounded meshes, so their box corners count a little less
		local y = cf.Y - (math.abs(cf.RightVector.Y)*h.X + math.abs(cf.UpVector.Y)*h.Y + math.abs(cf.LookVector.Y)*h.Z)
		if y < low then low, who = y, n end
	end
	return low, who
end

-- Channels: body as in pose(); feet are pinned in WORLD space (Lf minus how far the body has travelled).
-- Lk: 0 = foot target (IK), 1 = free leg from hip/knee/ankle angles. fit: 1 = body height set by floor contact.
local DEFAULT = {
	dy = -0.10, px = -1, py = 6, pz = 2.5, cx = -2, cy = -4, cz = -3.5, hx = 2, hz = 1.5,
	LAx = -6, LAy = -8, LAz = -8, LE = 20, RAx = -2, RAy = 8, RAz = 9, RE = 26,
	Lx = IDLE_L.x, Ly = 0.25, Lyaw = IDLE_L.yaw, Rx = IDLE_R.x, Ry = 0.25, Ryaw = IDLE_R.yaw,
}
local function action(a)
	local c = {}
	for name, keys in a.ch do c[name] = curve(keys) end
	local trav = curve(a.travel)
	local rest = a.rest or idle(0)
	return function(t)
		local function g(n) return if c[n] then c[n](t) else DEFAULT[n] or 0 end
		local x = trav(t)
		local function foot(s) return { x = g(s.."x"), f = g(s.."f") - x, y = g(s.."y"), pitch = g(s.."p"), yaw = g(s.."yaw") } end
		local function build(dy, ref)   -- ref: legs that are half planted keep the bend of the intended height
			local p = (a.hold or pose)({
				dy = dy, dx = g"dx", df = g"df", pelvis = { g"px", g"py", g"pz" }, chest = { g"cx", g"cy", g"cz" }, chestY = g"chestY",
				head = { g"hx", g"hy", g"hz" }, LA = { g"LAx", g"LAy", g"LAz" }, RA = { g"RAx", g"RAy", g"RAz" },
				LE = g"LE", RE = g"RE", LW = g"LW", RW = g"RW", L = foot"L", R = foot"R",
			}, t)
			for s, long in { L = "Left", R = "Right" } do
				local k = math.clamp(g(s.."k"), 0, 1)
				if k > 0 then
					p[long.."UpperLeg"] = (ref or p)[long.."UpperLeg"]:Lerp(R(g(s.."hip"), 0, g(s.."hz")) * CFrame.Angles(0, rad(g(s.."tw")), 0), k)
					p[long.."LowerLeg"] = (ref or p)[long.."LowerLeg"]:Lerp(R(g(s.."knee")), k)
					p[long.."Foot"] = (ref or p)[long.."Foot"]:Lerp(R(g(s.."ank")), k)
				end
			end
			return p
		end
		local dy, fit = g"dy", math.clamp(g"fit", 0, 1)
		local ref = pose { dy = dy, dx = g"dx", df = g"df", pelvis = { g"px", g"py", g"pz" }, chest = { 0, 0, 0 }, head = { 0, 0, 0 },
			LA = { 0, 0, 0 }, RA = { 0, 0, 0 }, LE = 0, RE = 0, L = foot"L", R = foot"R" }
		local p = build(dy, ref)
		for _ = 1, 3 do   -- fit pulls the body down onto the floor; nothing is ever allowed to sink into it
			local gap = lowest(p) + 0.06
			dy -= if gap < 0 then gap else gap * fit
			p = build(dy, ref)
		end
		-- leave and return to Idle's first pose, so every action joins the idle without a pop
		local k = math.max(1 - math.clamp(t / a.easeIn, 0, 1), math.clamp((t - (a.T - a.easeOut)) / a.easeOut, 0, 1))
		k = k*k*(3 - 2*k)
		if k > 0 then for n, cf in p do p[n] = cf:Lerp(rest[n], k) end end
		return p
	end
end

-- SLIDE: throw the hips under, ride on one hip with the lead leg out and a hand on the floor, pop back up.
local slide = { T = 36/30, easeIn = 0.07, easeOut = 0.22, travel = { {0,0}, {0.12,2.8}, {0.30,7.2}, {0.55,12.2}, {0.80,15.6}, {1.0,17.2}, {1.2,17.6} } }
do local D = 17.6 slide.ch = {
	dy = { {0,-0.3}, {0.10,-0.75}, {0.22,-1.4}, {0.80,-1.25}, {0.87,-0.85}, {0.91,-0.52}, {0.96,-0.48}, {1.2,-0.1} }, fit = { {0.12,0}, {0.22,1}, {0.78,1}, {0.88,0} },
	px = { {0,-14}, {0.08,-8}, {0.22,46}, {0.34,42}, {0.55,45}, {0.76,36}, {0.94,-24}, {1.08,-10}, {1.2,-1} },
	py = { {0,0}, {0.24,-16}, {0.76,-14}, {0.98,4} }, pz = { {0,0}, {0.24,9}, {0.76,8}, {0.98,2} },
	cx = { {0,-10}, {0.10,-16}, {0.26,-8}, {0.55,-4}, {0.78,-16}, {0.98,-14}, {1.2,-2} }, cy = { {0,0}, {0.26,20}, {0.76,18}, {1.0,-4} },
	hx = { {0,12}, {0.26,-28}, {0.55,-32}, {0.80,-4}, {0.98,24}, {1.2,2} }, hy = { {0,0}, {0.26,-6}, {0.8,-4}, {1.0,0} },
	LAx = { {0,-40}, {0.10,-10}, {0.24,-62}, {0.55,-66}, {0.80,-60}, {0.96,30}, {1.2,-6} }, LAz = { {0,-8}, {0.24,-28}, {0.78,-26}, {1.0,-10} }, LE = { {0,70}, {0.24,16}, {0.78,22}, {0.96,70}, {1.2,20} },
	RAx = { {0,50}, {0.12,70}, {0.28,34}, {0.55,40}, {0.80,46}, {0.98,-34}, {1.2,-2} }, RAz = { {0,8}, {0.28,22}, {0.78,18}, {1.0,9} }, RE = { {0,90}, {0.28,72}, {0.55,78}, {0.80,96}, {0.98,60}, {1.2,26} },
	Rk = { {0,0.6}, {0.08,1}, {0.80,1}, {0.94,0} }, Rhip = { {0,30}, {0.10,66}, {0.24,38}, {0.55,41}, {0.74,48}, {0.84,88}, {0.94,84} }, Rknee = { {0,-50}, {0.10,-40}, {0.24,-7}, {0.55,-10}, {0.74,-18}, {0.84,-112}, {0.94,-100} }, Rank = { {0,0}, {0.24,12}, {0.76,10}, {0.92,0} },
	Lk = { {0,0}, {0.05,0}, {0.13,1}, {0.80,1}, {0.92,0} }, Lhip = { {0.05,30}, {0.14,50}, {0.24,42}, {0.76,46}, {0.86,74} }, Lhz = { {0.1,0}, {0.24,-16}, {0.76,-14} }, Ltw = { {0.05,0}, {0.16,70}, {0.24,86}, {0.76,80}, {0.90,20} }, Lknee = { {0.05,-80}, {0.13,-138}, {0.24,-112}, {0.74,-110}, {0.84,-140} }, Lank = { {0.1,0}, {0.24,-55}, {0.76,-45} },
	Lf = { {0,0.6}, {0.12,1.6}, {0.76,15.9}, {0.90,D+0.2} }, Lp = { {0,0}, {0.12,-40}, {0.76,-20}, {0.92,0} }, Ly = { {0,0.25}, {0.12,0.4}, {0.76,0.4}, {0.90,0.25} },
	Rf = { {0,1.0}, {0.80,16.4}, {1.02,D-0.14} }, Ry = { {0,0.3}, {0.84,0.5}, {0.93,0.55}, {1.04,0.25} }, Rp = { {0,10}, {0.84,-10}, {0.95,-30}, {1.05,0} },
} end

-- DASH: a tenth of a second of coil, 0.17 s of flight (Config.DashTime), then a long braking skid.
local dash = { T = 24/30, easeIn = 0.06, easeOut = 0.22, travel = { {0,0}, {0.10,-0.25}, {0.13,1.6}, {0.27,12.9}, {0.32,14.2}, {0.44,14.9}, {0.56,15.1}, {0.8,15.1} } }
do local D = 15.1 dash.ch = {
	dy = { {0,-0.1}, {0.09,-0.95}, {0.16,-0.42}, {0.25,-0.40}, {0.36,-1.0}, {0.44,-0.95}, {0.64,-0.2}, {0.8,-0.1} },
	px = { {0,-4}, {0.09,-34}, {0.16,-46}, {0.25,-40}, {0.35,8}, {0.44,2}, {0.62,-6}, {0.8,-1} }, py = { {0,6}, {0.09,16}, {0.18,-8}, {0.36,14}, {0.7,6} },
	cx = { {0,-4}, {0.10,-24}, {0.18,-14}, {0.27,-12}, {0.38,-18}, {0.46,-16}, {0.8,-2} }, cy = { {0,-4}, {0.10,-26}, {0.19,18}, {0.27,16}, {0.40,-16}, {0.7,-4} },
	hx = { {0,2}, {0.10,40}, {0.18,46}, {0.27,42}, {0.38,8}, {0.48,14}, {0.8,2} }, hy = { {0,0}, {0.10,10}, {0.19,-10}, {0.4,4}, {0.7,0} },
	RAx = { {0,-2}, {0.09,-66}, {0.17,122}, {0.26,116}, {0.37,34}, {0.48,26}, {0.8,-2} }, RAz = { {0,9}, {0.17,8}, {0.37,46}, {0.48,40}, {0.7,9} }, RE = { {0,26}, {0.09,96}, {0.18,58}, {0.27,64}, {0.38,34}, {0.5,46}, {0.8,26} },
	LAx = { {0,-6}, {0.09,46}, {0.17,-26}, {0.26,-30}, {0.37,48}, {0.48,38}, {0.8,-6} }, LAz = { {0,-8}, {0.17,-12}, {0.37,-40}, {0.48,-34}, {0.7,-8} }, LE = { {0,20}, {0.09,106}, {0.18,66}, {0.27,60}, {0.38,40}, {0.5,48}, {0.8,20} },
	Lk = { {0,0}, {0.09,0}, {0.13,1}, {0.26,1}, {0.33,0} }, Lhip = { {0.09,70}, {0.17,106}, {0.25,98}, {0.33,60} }, Lknee = { {0.09,-80}, {0.17,-92}, {0.25,-62}, {0.33,-20} }, Lank = { {0.09,0}, {0.17,-16}, {0.27,8} },
	Rk = { {0,0}, {0.06,0}, {0.12,1}, {0.27,1}, {0.36,0} }, Rhip = { {0.07,0}, {0.17,-20}, {0.27,-12} }, Rknee = { {0.07,-60}, {0.17,-8}, {0.27,-30} }, Rank = { {0.11,-40}, {0.17,-58}, {0.27,-50} },
	Lf = { {0,0.2}, {0.09,0.35}, {0.33,D+0.95}, {0.40,D+0.98}, {0.52,D+0.95}, {0.64,D+0.2} }, Ly = { {0,0.25}, {0.33,0.30}, {0.36,0.25}, {0.52,0.25}, {0.58,0.42}, {0.65,0.25} }, Lp = { {0,0}, {0.32,18}, {0.37,0}, {0.52,0}, {0.58,-14}, {0.65,0} },
	Rf = { {0,-0.14}, {0.05,-0.7}, {0.12,-0.8}, {0.34,D-1.5}, {0.48,D-0.95}, {0.66,D-0.14} }, Ry = { {0,0.25}, {0.03,0.4}, {0.07,0.5}, {0.34,0.5}, {0.52,0.5}, {0.67,0.25} }, Rp = { {0,0}, {0.07,-34}, {0.34,-60}, {0.50,-46}, {0.67,0} },
} end

-- Shared tumble: tuck angles while the body goes over.
-- ROLL: drop, hands down, over the shoulders in a tight ball, out onto the feet.
-- DIVE + ROLL: deep coil, leave the ground stretched flat, hands meet the floor first, roll out and up.
local dive = { T = 40/30, easeIn = 0.07, easeOut = 0.22, travel = { {0,0}, {0.13,0.1}, {0.20,1.3}, {0.34,5.4}, {0.52,10.4}, {0.66,13.4}, {0.86,16.9}, {0.98,18.2}, {1.12,18.7}, {40/30,18.8} } }
do local D, T = 18.8, 40/30 dive.ch = {
	dy = { {0,-0.1}, {0.12,-1.05}, {0.22,0.05}, {0.35,0.75}, {0.47,0.62}, {0.56,-0.05}, {0.66,-1.0}, {0.95,-1.2}, {1.02,-1.1}, {1.16,-0.35}, {T,-0.1} }, fit = { {0.55,0}, {0.66,1}, {0.90,1}, {1.01,0} },
	px = { {0,-4}, {0.12,-38}, {0.22,-58}, {0.35,-90}, {0.47,-108}, {0.57,-138}, {0.68,-198}, {0.82,-276}, {0.97,-338}, {1.12,-366}, {T,-361} }, py = { {0,6}, {0.2,0}, {0.6,-8}, {0.9,-4}, {1.1,6} }, pz = { {0,2}, {0.3,0}, {0.64,10}, {0.9,4}, {1.1,2.5} },
	cx = { {0,-4}, {0.12,-30}, {0.23,8}, {0.36,14}, {0.47,-10}, {0.60,-68}, {0.78,-64}, {1.0,-32}, {1.14,-8}, {T,-2} }, cy = { {0,-4}, {0.3,0}, {0.62,12}, {0.86,8}, {1.1,-4} },
	hx = { {0,4}, {0.12,36}, {0.26,44}, {0.40,34}, {0.48,6}, {0.58,-56}, {0.78,-52}, {1.0,20}, {1.16,8}, {T,2} },
	LAx = { {0,-6}, {0.10,-50}, {0.29,146}, {0.44,160}, {0.51,126}, {0.60,70}, {0.72,72}, {0.90,70}, {1.03,44}, {T,-6} }, LAz = { {0,-8}, {0.23,-12}, {0.5,-8}, {0.7,-4}, {1.03,-22}, {T,-8} }, LE = { {0,20}, {0.12,46}, {0.24,14}, {0.44,16}, {0.52,74}, {0.61,112}, {0.90,92}, {1.03,52}, {T,20} },
	RAx = { {0,-2}, {0.10,-42}, {0.30,138}, {0.45,154}, {0.52,120}, {0.61,66}, {0.73,68}, {0.91,66}, {1.05,-20}, {T,-2} }, RAz = { {0,9}, {0.24,14}, {0.5,8}, {0.7,4}, {1.05,18}, {T,9} }, RE = { {0,26}, {0.12,54}, {0.25,18}, {0.45,20}, {0.53,80}, {0.62,116}, {0.91,96}, {1.05,58}, {T,26} },
	Lk = { {0,0}, {0.13,0}, {0.22,1}, {0.89,1}, {1.0,0} }, Lhip = { {0.13,30}, {0.24,24}, {0.36,-14}, {0.50,-8}, {0.60,40}, {0.72,112}, {0.86,118}, {1.0,104} }, Lknee = { {0.13,-60}, {0.24,-60}, {0.36,-26}, {0.50,-18}, {0.60,-50}, {0.72,-118}, {0.86,-124}, {1.0,-96} }, Lank = { {0.13,-20}, {0.3,-54}, {0.55,-50}, {0.75,-28}, {1.0,0} },
	Rk = { {0,0}, {0.17,0}, {0.25,1}, {0.91,1}, {1.04,0} }, Rhip = { {0.17,-20}, {0.27,-18}, {0.38,-6}, {0.52,-14}, {0.63,30}, {0.75,106}, {0.88,114}, {1.02,92} }, Rknee = { {0.17,-8}, {0.27,-6}, {0.38,-10}, {0.52,-28}, {0.63,-60}, {0.75,-110}, {0.88,-128}, {1.02,-110} }, Rank = { {0.17,-50}, {0.3,-60}, {0.55,-52}, {0.75,-34}, {1.02,-14} },
	Lf = { {0,0.2}, {0.18,0.2}, {0.94,D+0.2} }, Ly = { {0,0.25}, {0.14,0.25}, {0.20,0.45}, {0.88,0.4}, {0.99,0.25} }, Lp = { {0,0}, {0.13,0}, {0.20,-40}, {0.88,0} },
	Rf = { {0,-0.14}, {0.06,-0.5}, {0.22,-0.5}, {1.0,D-0.6}, {1.18,D-0.14} }, Ry = { {0,0.25}, {0.03,0.35}, {0.07,0.35}, {0.21,0.6}, {1.0,0.45}, {1.09,0.42}, {1.19,0.25} }, Rp = { {0,0}, {0.07,-22}, {0.21,-62}, {1.0,-40}, {1.19,0} },
} end

---------------------------------------------------------------- gun poses
-- The hands are solved onto the gun. All three guns share this layout: grip at the origin, barrel along -Z,
-- magazine about one stud ahead of the grip (that is where the left hand holds).
local GRIP = MODEL.RightHand.RightGripAttachment.CFrame
local WRIST_R = MODEL.RightHand.RightWristRigAttachment.CFrame
local MAG_HOLD = Vector3.new(-0.24, -0.02, -0.88)
local UPPER, FORE = Vector3.new(0.5, -0.728, 0), 0.76      -- shoulder to elbow (right side), elbow to wrist
local reach, gap = 0, 0      -- gap: how far the left palm ends up from where it should hold
-- Bends the elbow for the distance, points the arm at the target, then swings the elbow toward `pole`.
local function solveArm(chest, side, target, pole)
	local shoulder = chest * Vector3.new(side * 1.0, 3.763 - 2.4, 0)
	local u0, d = Vector3.new(side * UPPER.X, UPPER.Y, 0), target - shoulder
	local c = (d.Magnitude^2 - u0.Magnitude^2 - FORE^2) / (2 * -UPPER.Y * FORE)
	reach = math.max(reach, c)
	local bend = math.acos(math.clamp(c, -0.85, 1))
	local v = u0 + Vector3.new(0, -FORE*cos(bend), -FORE*sin(bend))
	local dir = d.Unit
	local base = CFrame.identity
	local axis = v.Unit:Cross(dir)
	if axis.Magnitude > 1e-4 then base = CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(v.Unit:Dot(dir), -1, 1))) end
	local e = base * u0 e -= dir * e:Dot(dir)
	local q = pole - dir * pole:Dot(dir)
	local swing = math.atan2(e:Cross(q):Dot(dir), e:Dot(q))
	local upper = CFrame.fromAxisAngle(dir, swing) * base
	return chest.Rotation:Inverse() * upper, R(math.deg(bend)), upper * R(math.deg(bend))
end
-- gun = where the grip goes, relative to the hips' rest frame, or a function that gets the chest and returns it
local function gunPose(b, gun, reachFor)   -- reachFor(gun): where the left hand goes, if not on the magazine
	b.LA, b.RA, b.LE, b.RE = { 0, 0, 0 }, { 0, 0, 0 }, 0, 0
	local p = pose(b)
	local chest = CFrame.new(0, HIP_Y, 0) * p.LowerTorso * CFrame.new(0, 0.4, 0) * p.UpperTorso
	if type(gun) == "function" then gun = gun(chest) end
	local hand = gun * GRIP:Inverse()
	local fore
	p.RightUpperArm, p.RightLowerArm, fore = solveArm(chest, 1, (hand * WRIST_R).Position, if b.elbow then b.elbow(chest, gun) else Vector3.new(0.75, -1, 0.15))      -- elbow: which way the right one points
	p.RightHand = fore:Inverse() * hand.Rotation
	local hold, pole = gun * MAG_HOLD, nil
	if reachFor then hold, pole = reachFor(gun, chest) end      -- pole: which way the left elbow points
	local wrist = hold
	for _ = 1, 5 do
		p.LeftUpperArm, p.LeftLowerArm, fore = solveArm(chest, -1, wrist, pole or Vector3.new(-0.6, -1, 0))
		wrist = hold - fore.UpVector * -0.28          -- the hand carries straight on from the forearm
	end
	local W = world(p)
	gap = math.max(gap, ((W.LeftHand * CFrame.new(0, -0.15, 0)).Position - hold).Magnitude)
	return p
end
local GUN_T = 4
local function sway(t, lag, n) return sin(2*pi*(n or 2)*t/GUN_T - (lag or 0)) end
-- Relaxed: rifle low across the body, weight on one leg, slow breathing the gun follows late.
local function gunIdle(t)
	local gun = CFrame.new(0.72 + 0.01*sway(t, 1, 1), 2.92 + 0.035*sway(t, 0.7), -0.98) * CFrame.Angles(0, rad(66 + 1.2*sway(t, 1.2, 1)), 0) * CFrame.Angles(rad(-20 + 1.2*sway(t, 1)), 0, 0)
	return gunPose({
		dy = -0.12 + 0.015*sway(t, 0.2), dx = 0.06 + 0.03*sway(t, 0, 1), pelvis = { -3, 0, 1.5 }, chest = { -5 + 2*sway(t), -14 - 1.5*sway(t, 0.4, 1), -1.5 }, chestY = 0.02*sway(t),
		head = { 5 - 1.5*sway(t, 0.7), 13 + 4*sway(t, 0.9, 1), 0 },
		L = { x = -0.58, f = 0.22, y = ANKLE, pitch = 0, yaw = 12 }, R = { x = 0.62, f = -0.16, y = ANKLE, pitch = 0, yaw = -20 },
	}, gun)
end
-- Shouldered: knees bent, left side forward, cheek to the stock. `look` tilts the whole upper body up or down.
local function gunAim(look)
	return function(t)
		local a = look + 0.35*sway(t, 0.6)
		local pivot = CFrame.new(0.5, 3.55, 0) * CFrame.Angles(rad(a), 0, 0)
		local gun = pivot * CFrame.new(0.22, 0.10 + 0.012*sway(t, 0.5), -0.80 + 0.22*math.max(look, 0)/50)
		return gunPose({
			dy = -0.26 + 0.01*sway(t), pelvis = { -3, 0, 0 }, chest = { -8 + look*(look > 0 and 0.16 or 0.4) + 0.8*sway(t), -38, 0 }, chestY = 0.012*sway(t),
			head = { 6 + look*(look > 0 and 0.6 or 0.5), 36, -7 },
			L = { x = -0.55, f = 0.55, y = ANKLE, pitch = 0, yaw = 6 }, R = { x = 0.66, f = -0.50, y = ANKLE, pitch = 0, yaw = -28 },
		}, gun)
	end
end

---------------------------------------------------------------- moving with a gun: legs and hips only
-- One cycle per direction, all with the same length and foot order, so the player script can mix them for diagonals.
-- speed: the walking speed the game plays it for. feet: how fast the planted foot really goes back. Legs this short cannot keep
-- up with 17 studs/s without leaving the floor, which is what made it bounce; so the foot slips a little instead.
local MOVE = { T = 14/30, duty = 0.34, sideDuty = 0.30, speed = 16.5, feet = 12.5, ease = 0.35, lift = 0.65, level = 0.35 }
local CROUCH = { T = 16/30, duty = 0.50, sideDuty = 0.46, speed = 8, down = -0.36, lift = 0.62, stand = 0.05, lean = -1 }
local function moveBody(dx, df, MOVE)
	local side = dx ~= 0
	local d = side and (MOVE.sideDuty or 0.33) or MOVE.duty
	local S, v = (MOVE.feet or MOVE.speed) * MOVE.T * d, (MOVE.feet or MOVE.speed) * MOVE.T
	local bob = curve({ {0,-0.40}, {0.10,-0.46}, {0.26,-0.36}, {0.40,-0.32} }, 0.5)
	local lift = curve({ {d,0}, {d + 0.20, side and 0.42 or 0.62}, {math.min(d + 0.42, 0.92), side and 0.30 or 0.40}, {1,0} })
	local toe = side and curve({ {0,0}, {d,0}, {d + 0.15,-14}, {0.85,0}, {1,0} }) or df > 0 and curve({ {0,10}, {0.06,0}, {d - 0.14,0}, {d,-34}, {d + 0.18,-52}, {0.82,-4}, {1,10} })
		or curve({ {0,-26}, {0.10,0}, {d,8}, {d + 0.2,-18}, {1,-26} })
	local function foot(p, s)
		p %= 1
		local along
		if p <= d then along = S/2 - v*p else
			local h = 1 - d local u = (p - d)/h      -- leaves and meets the floor at floor speed
			local k = h * -v * (MOVE.ease or 1)      -- ease: less overshoot at the ends of a long swing
			along = (2*u^3 - 3*u^2 + 1)*-S/2 + (u^3 - 2*u^2 + u)*k + (3*u^2 - 2*u^3)*S/2 + (u^3 - u^2)*k
		end
		local pitch, f, y = toe(p), df*along, ANKLE
		if not side then f, y = planted(f, pitch) end
		return { x = s*(0.54 + (MOVE.stand or 0)) + dx*along, f = f + (side and -s*0.24 or 0), y = y + (p > d and lift(p)*(MOVE.lift or 1) or 0), pitch = pitch, yaw = -s*5 }
	end
	return function(t)
		local p = t / MOVE.T
		return { dy = if MOVE.level then -0.33 + (bob(p) + 0.39)*MOVE.level else bob(p)*0.6 + MOVE.down - 0.16, dx = -0.03*sin(2*pi*p), pelvis = { -4*math.max(df, 0) - 2, -5*cos(2*pi*p)*df, -2*sin(2*pi*p) }, chest = { 0, 0, 0 }, head = { 0, 0, 0 },
			LA = { 0, 0, 0 }, RA = { 0, 0, 0 }, LE = 0, RE = 0, L = foot(p, -1), R = foot(p + 0.5, 1) }
	end
end
-- Walking ahead: upright and level. Heel down, the body passes over a nearly straight leg, off the toes; the next foot swings
-- through low. The hips move a few hundredths of a stud and are highest over the standing leg, arms hang loose against the legs.
local WALK = gait { T = MOVE.T, duty = 0.40, speed = MOVE.feet, lead = 0.07, f0 = 0.82, width = 0.46, toeOut = 7,
	stancePitch = { {0,16}, {0.07,0}, {0.22,-5}, {0.40,-46} },
	swing = { {0.49,-1.30,0.64,-52}, {0.58,-0.88,0.60,-42}, {0.68,-0.24,0.47,-20}, {0.79,0.42,0.37,0}, {0.90,0.86,0.36,13} },
	bob = { {0,-0.36}, {0.08,-0.36}, {0.24,-0.29}, {0.40,-0.33} }, bobMid = -0.33,
	arm = { {0,25}, {0.10,22}, {0.28,2}, {0.50,-21}, {0.60,-18}, {0.78,3} }, elbow = { {0.02,28}, {0.13,28}, {0.33,20}, {0.52,12}, {0.66,14}, {0.84,22} }, wrist = 4,
	armIn = 0.20, armOut = 6, hipYaw = 5, chestYaw = 7, hipRoll = 2, sway = 0.04, df = 0, lean = { -2, -3, 4 }, pitchBob = 0.4, jolt = 0, dip = 1, uneven = 0,
	hold = function(b) return b end }
local function gunMove(dx, df, MOVE)
	local body = if df > 0 and not MOVE.down then WALK else moveBody(dx, df, MOVE)
	return function(t) return pose(body(t)) end
end
-- With a weapon: the same strides, the hands taken by hold(b, p, heave, beat). cx, cy: how far the chest leans and turns, cy
-- counted from straight ahead. heave: the weapon's weight, -1 just after a landing, 1 off the toes. beat: 1 on the left step, -1 on the right.
local function walk(cx, cy, hold)
	return function(t)
		local p = t / MOVE.T
		local b = WALK(t)
		local heave, beat = -0.4*cos(4*pi*(p - 0.15)), cos(2*pi*(p - 0.04))
		b.chest = { cx + b.chest[1] + 3, cy - b.pelvis[2] + 4*beat, b.chest[3] }
		b.head = { -(b.chest[1] + b.pelvis[1])*0.85 - 0.8*heave, -(b.chest[2] + b.pelvis[2])*0.96, -b.chest[3]*0.7 }
		return hold(b, p, heave, beat)
	end
end
local function plainWalk(t) return pose(WALK(t)) end
-- Rifle low across the body in both hands: sinks with each landing, muzzle dipping after it
local gunWalk = walk(-8, -14, function(b, p, heave, beat)
	local late = -cos(4*pi*(p - 0.20))
	local gun = CFrame.new(0.72 + 0.05*beat, 3.02 + b.dy + 0.05*heave, -0.98) * CFrame.Angles(0, rad(62 + 5*beat), 0) * CFrame.Angles(rad(-19 + 1.2*late), 0, rad(1.5*beat))
	return gunPose(b, gun)
end)

-- Legs in the air: one knee up, one trailing, drifting a little.
local AIR_T = 24/30
local function gunAir(t)
	local w = sin(2*pi*t/AIR_T)
	return pose { dy = 0, pelvis = { -5, 0, 0 }, chest = { 0, 0, 0 }, head = { 0, 0, 0 }, LA = { 0, 0, 0 }, RA = { 0, 0, 0 }, LE = 0, RE = 0,
		L = { x = -0.54, f = 0.52 + 0.05*w, y = 0.98 + 0.04*w, pitch = -16, yaw = 4 }, R = { x = 0.56, f = -0.46 - 0.05*w, y = 0.62 - 0.03*w, pitch = -46, yaw = -6 } }
end

---------------------------------------------------------------- reload
-- Upper body only, so it plays over standing, walking and running. Starts and ends in GunIdle's pose. Made 1.5 s long; the
-- player script speeds it up or slows it down to the gun's own reload time.
-- Gun up and rolled over, strip the magazine, new one from the left hip, slam it in, rack the bolt, back down.
local RELOAD_T, BELT = 45/30, Vector3.new(-0.86, 2.02, -0.42)
local rl = {}
for name, keys in {
	x = { {0,0.72}, {0.18,0.50}, {1.22,0.50}, {1.5,0.72} }, y = { {0,2.92}, {0.18,2.88}, {0.30,2.92}, {0.37,2.78}, {0.60,2.84}, {0.97,2.84}, {1.0667,3.02}, {1.15,2.88}, {1.2667,2.92}, {1.32,2.84}, {1.5,2.92} },
	z = { {0,-0.98}, {0.18,-1.02}, {1.22,-1.02}, {1.2667,-0.92}, {1.5,-0.98} },
	yaw = { {0,66}, {0.18,24}, {0.60,28}, {1.10,22}, {1.30,18}, {1.5,66} }, pitch = { {0,-20}, {0.18,24}, {0.30,28}, {0.37,20}, {0.60,24}, {0.97,22}, {1.0667,32}, {1.16,22}, {1.2667,16}, {1.33,22}, {1.5,-20} },
	roll = { {0,0}, {0.18,-26}, {0.97,-30}, {1.10,-18}, {1.20,14}, {1.32,12}, {1.5,0} },
	hx = { {0,-0.24}, {0.24,-0.20}, {0.97,-0.16}, {1.0667,-0.16}, {1.20,-0.34}, {1.34,-0.34}, {1.5,-0.24} },
	hy = { {0,-0.02}, {0.10,-0.10}, {0.24,-0.34}, {0.30,-0.40}, {0.40,-1.15}, {0.93,-1.15}, {1.0667,-0.40}, {1.11,-0.40}, {1.21,0.92}, {1.34,0.92}, {1.5,-0.02} },
	hz = { {0,-0.88}, {0.30,-1.16}, {0.40,-1.05}, {0.93,-1.05}, {1.0667,-1.16}, {1.11,-1.16}, {1.21,-0.36}, {1.30,0.12}, {1.36,0.12}, {1.5,-0.88} },
	belt = { {0.38,0}, {0.56,1}, {0.70,1}, {0.92,0} },
	cx = { {0,-5}, {0.18,-7}, {0.60,-12}, {0.97,-9}, {1.0667,-3}, {1.2667,-6}, {1.5,-5} }, cy = { {0,-14}, {0.18,-10}, {0.60,4}, {0.97,-10}, {1.2667,-14}, {1.5,-14} },
	headx = { {0,5}, {0.22,-12}, {0.62,-18}, {1.05,-12}, {1.30,4}, {1.5,5} }, heady = { {0,13}, {0.22,16}, {0.60,12}, {1.0,14}, {1.5,13} },
} do rl[name] = curve(keys) end
local function reload(t)
	local v = {} for name, f in rl do v[name] = f(t) end
	local gun = CFrame.new(v.x, v.y, v.z) * CFrame.Angles(0, rad(v.yaw), 0) * CFrame.Angles(rad(v.pitch), 0, 0) * CFrame.Angles(0, 0, rad(v.roll))
	return gunPose({
		dy = -0.12, dx = 0.06, pelvis = { -3, 0, 1.5 }, chest = { v.cx, v.cy, -1.5 }, head = { v.headx, v.heady, 0 },
		L = { x = -0.58, f = 0.22, y = ANKLE, pitch = 0, yaw = 12 }, R = { x = 0.62, f = -0.16, y = ANKLE, pitch = 0, yaw = -20 },
	}, gun, function(g) return (g * Vector3.new(v.hx, v.hy, v.hz)):Lerp(BELT, math.clamp(v.belt, 0, 1)) end)
end

---------------------------------------------------------------- throwing a charge
-- Upper body only. The right hand keeps the weapon low, the left hand throws. ThrowAim holds the wind-up for as long as the
-- key is held; Throw starts from it, lets go at 0.1333 s and ends in GunIdle's pose. l* = left hand, seen from the chest.
local THROW_T, th = 17/30, {}
for name, keys in {
	cx = { {0,5}, {0.0333,9}, {0.10,-6}, {0.1333,-16}, {0.20,-32}, {0.30,-28}, {0.5667,-5} }, cy = { {0,34}, {0.0333,42}, {0.10,2}, {0.1333,-20}, {0.20,-42}, {0.30,-38}, {0.5667,-14} }, cz = { {0,6}, {0.0333,8}, {0.1333,-6}, {0.20,-8}, {0.5667,-1.5} },
	lx = { {0,-1.45}, {0.0333,-1.35}, {0.10,-1.05}, {0.1333,-0.98}, {0.20,-0.35}, {0.2667,0.15}, {0.36,0.10}, {0.5667,-0.35} }, ly = { {0,2.10}, {0.0333,2.15}, {0.10,2.72}, {0.1333,2.28}, {0.20,1.35}, {0.2667,0.65}, {0.36,0.60}, {0.5667,0.55} },
	lz = { {0,0.72}, {0.0333,0.95}, {0.10,0.0}, {0.1333,-1.25}, {0.20,-1.35}, {0.2667,-1.05}, {0.36,-0.95}, {0.5667,-1.1} },
	gx = { {0,1.15}, {0.1333,1.35}, {0.20,1.40}, {0.34,1.30}, {0.5667,0.72} }, gy = { {0,0.30}, {0.1333,0.30}, {0.20,0.25}, {0.34,0.25}, {0.5667,0.45} }, gz = { {0,-0.85}, {0.1333,-0.35}, {0.20,-0.15}, {0.34,-0.25}, {0.5667,-0.98} },
	yaw = { {0,-6}, {0.20,-14}, {0.34,-6}, {0.5667,66} }, pitch = { {0,-28}, {0.20,-40}, {0.34,-36}, {0.5667,-20} },
	elbow = { {0,1}, {0.0667,1}, {0.1333,0}, {0.20,0} },
} do th[name] = curve(keys) end
local function throwPose(t, breath)
	local v = {} for name, f in th do v[name] = f(t) end
	return gunPose({
		dy = -0.12, pelvis = { -3, 0, 1.5 }, chest = { v.cx + 1.2*breath, v.cy, v.cz }, chestY = 0.015*breath, head = { -v.cx*0.6 - breath, -v.cy*0.92, -v.cz*0.6 },
		L = { x = -0.58, f = 0.22, y = ANKLE, pitch = 0, yaw = 12 }, R = { x = 0.62, f = -0.16, y = ANKLE, pitch = 0, yaw = -20 },
	}, function(chest)
		return CFrame.new(chest * Vector3.new(v.gx, v.gy, v.gz)) * CFrame.Angles(0, rad(v.yaw), 0) * CFrame.Angles(rad(v.pitch), 0, 0)
	end, function(_, chest)
		local out = math.clamp(v.elbow, 0, 1)
		return chest * Vector3.new(v.lx, v.ly + 0.02*breath, v.lz), Vector3.new(-1, -1 + 1.1*out, 0.25*out)
	end)
end
local function throwAim(t) return throwPose(0, sway(t)) end
local function throw(t) return throwPose(t, 0) end

---------------------------------------------------------------- running with a weapon
-- Same stride, length and speed as Run, so the player script can swap them mid-step.
local function with(base, changes) local c = table.clone(base) for k, v in changes do c[k] = v end return c end
local function noArms() return { 0, 0, 0 }, 0, 0 end
-- Rifle and shotgun: one hand. The gun is up beside the right shoulder and dips on each step, the left arm pumps like in Run.
local gunRun = with(run, { hipYaw = 8, chestYaw = 11, lean = { -18, -13, 21 }, pitchBob = 4, jolt = 5, dip = 3,
	hold = function(b, p)
		local free = pose(b)
		local out = gunPose(b, function(chest)
			local step, side = cos(4*pi*(p - 0.16)), cos(2*pi*(p - 0.10))
			return CFrame.new(chest * Vector3.new(1.12, 0.78 + 0.07*step, -0.78 + 0.10*side)) * CFrame.Angles(0, rad(-6 + 3*side), 0) * CFrame.Angles(rad(58 + 5*step), 0, 0)
		end)
		for _, n in { "LeftUpperArm", "LeftLowerArm", "LeftHand" } do out[n] = free[n] end
		return out
	end })
-- Long guns: carried across the chest, muzzle high on the left, clear of the knees.
local gunRunHeavy = with(run, { arms = noArms, hipYaw = 7, chestYaw = 5, lean = { -18, -13, 21 }, pitchBob = 3.5, jolt = 5, dip = 3.5,
	hold = function(b, p)
		return gunPose(b, function(chest)
			local step, side = cos(4*pi*(p - 0.16)), cos(2*pi*(p - 0.10))
			return CFrame.new(chest * Vector3.new(0.72 + 0.03*side, 0.62 + 0.06*step, -1.05)) * CFrame.Angles(0, rad(62 + 2*side), 0) * CFrame.Angles(rad(24 + 2*step), 0, 0)
		end)
	end })

-- DASH with a gun: the same body as Dash, left shoulder kept forward, both hands on the gun from start to finish.
local function gunDash(hold)
	local ch = table.clone(dash.ch)
	ch.cy = { {0,-14}, {0.10,-30}, {0.19,-14}, {0.27,-14}, {0.40,-28}, {0.7,-14} }
	ch.hy = { {0,13}, {0.10,20}, {0.19,18}, {0.27,18}, {0.4,18}, {0.7,13} }
	return with(dash, { ch = ch, rest = gunIdle(0), hold = hold })
end
-- Rifle and shotgun: tucked to the chest along the body, so the barrel spears into the dash and comes up in the brake.
local gunDashLight = gunDash(function(b)
	return gunPose(b, function(chest)
		return chest * CFrame.new(0.60, 0.74, -1.08) * CFrame.Angles(rad(80), 0, 0) * CFrame.Angles(0, 0, rad(-34))
	end, function(gun) return gun * Vector3.new(-0.20, -0.06, -0.62) end)
end)
-- Long guns: across the chest, muzzle high on the left, clear of the driving knee.
local gunDashHeavy = gunDash(function(b)
	return gunPose(b, function(chest)
		return CFrame.new(chest * Vector3.new(0.72, 0.72, -1.05)) * CFrame.Angles(0, rad(52), 0) * CFrame.Angles(rad(16), 0, 0)   -- level with the floor however far the body leans
	end)
end)

---------------------------------------------------------------- sword
local BLADE, TIP = Vector3.new(0, 0.766, -0.643), 5.6      -- Breakwater: blade direction from its handle, and length to the tip
local sword = { tip = math.huge, wrist = 0, miss = 0 }
-- The arm is posed by angles; the wrist then turns as little as it can to point the blade along `dir`.
local function swordPose(b, dir)
	local p = pose(b)
	local chest = CFrame.new(0, HIP_Y, 0) * p.LowerTorso * CFrame.new(0, 0.4, 0) * p.UpperTorso
	local fore = chest.Rotation * p.RightUpperArm * p.RightLowerArm
	local now, want = (fore * GRIP.Rotation) * BLADE.Unit, dir.Unit
	local bend = math.acos(math.clamp(now:Dot(want), -1, 1))
	local turn = CFrame.fromAxisAngle(now:Cross(want).Unit, bend)
	p.RightHand = fore:Inverse() * turn * fore
	local grip = world(p).RightHand * GRIP
	sword.tip = math.min(sword.tip, (grip * (BLADE * TIP)).Y)
	sword.wrist = math.max(sword.wrist, math.deg(bend))
	return p
end
-- Ready: side-on, knees soft, blade low and out to the right, free hand loose in front.
local function swordIdle(t)
	return swordPose({
		dy = -0.30 + 0.018*sway(t, 0.2), dx = 0.03*sway(t, 0, 1), pelvis = { -5, -14, 1 }, chest = { -7 + 2.2*sway(t), -16 - 1.5*sway(t, 0.4, 1), -2 }, chestY = 0.02*sway(t),
		head = { 9 - 1.6*sway(t, 0.7), 28 + 2*sway(t, 0.9, 1), 0 },
		LA = { 26 + 2.5*sway(t, 0.6), 0, -16 - 1.5*sway(t, 0.4) }, LE = 62 + 4*sway(t, 1), LW = 6 + 3*sway(t, 1.5),
		RA = { -10 + 2*sway(t, 0.6), -34, 24 + 1.5*sway(t, 0.4) }, RE = 24 + 3*sway(t, 1),
		L = { x = -0.56, f = 0.56, y = ANKLE, pitch = 0, yaw = 6 }, R = { x = 0.68, f = -0.52, y = ANKLE, pitch = 0, yaw = -34 },
	}, Vector3.new(0.62 + 0.03*sway(t, 1, 1), -0.24 + 0.012*sway(t, 1.3), -0.72))
end
-- Walk: the ready pose carried forward, blade low and outside the right leg, free arm swinging a little
local swordWalk = walk(-9, -20, function(b, p, heave, beat)
	local late = cos(2*pi*(p - 0.14))
	b.LA, b.LE, b.LW = { 14 - 24*beat, 0, -13 }, 42 - 14*late, 6
	b.RA, b.RE = { -8 + 9*beat, -34, 24 + 2*heave }, 26 - 4*heave
	return swordPose(b, Vector3.new(0.60 + 0.06*late, -0.22 + 0.025*cos(4*pi*(p - 0.45)), -0.74))
end)
-- Run: thrown far forward with the chest twisted open. Sword shoulder high and back, blade trailing back and out to the
-- side, free arm hanging low in front, eyes ahead.
local swordRun = with(run, { hipYaw = 9, chestYaw = 7, lean = { -26, -17, 34 }, pitchBob = 3, jolt = 4, dip = 2.5,
	arms = function(q, side)
		local w, late = cos(2*pi*(q - 0.03)), cos(2*pi*(q - 0.12))
		if side < 0 then return { 52 + 15*w, 10, -8 - 2*late }, 30 + 9*late, 5*late end
		return { -32 + 5*w, 0, 42 + 3*late }, 8, 0
	end,
	hold = function(b, p)
		b.chest[2] -= 24 b.chest[3] += 7 b.head[2] += 24 b.head[3] -= 6
		return swordPose(b, Vector3.new(0.50 + 0.05*cos(2*pi*(p - 0.2)), -0.36 + 0.02*cos(4*pi*(p - 0.25)), 0.82))
	end })

---------------------------------------------------------------- crouch
-- Legs only, like the gun movement: the hold, aiming and reloading keep their own arms on top.
local function crouchIdle(t)
	local back, up = planted(-0.62, -46)
	return pose { dy = -0.96 + 0.012*sway(t, 0.2), dx = 0.02*sway(t, 0, 1), pelvis = { -3, 0, 0 }, chest = { 0, 0, 0 }, head = { 0, 0, 0 }, LA = { 0, 0, 0 }, RA = { 0, 0, 0 }, LE = 0, RE = 0,
		L = { x = -0.60, f = 0.62, y = ANKLE, pitch = 0, yaw = 10 }, R = { x = 0.62, f = back, y = up, pitch = -46, yaw = -8 } }
end
-- How a gun is held while crouched: stock in the shoulder, muzzle ahead and a little low, left arm over the front knee.
local function gunCrouch(t)
	local down = -0.96 + 0.012*sway(t, 0.2)
	local gun = CFrame.new(0.60, 3.02 + down + 0.02*sway(t, 0.6), -0.92) * CFrame.Angles(0, rad(7 + 0.8*sway(t, 1.1, 1)), 0) * CFrame.Angles(rad(-9 + 0.8*sway(t, 0.9)), 0, 0)
	return gunPose({
		dy = down, dx = 0.02*sway(t, 0, 1), pelvis = { -3, 0, 0 }, chest = { -13 + 1.6*sway(t), -34, 0 }, chestY = 0.015*sway(t), head = { 11 - 1.2*sway(t, 0.7), 32 + 3*sway(t, 0.9, 1), -3 },
		L = { x = -0.60, f = 0.62, y = ANKLE, pitch = 0, yaw = 10 }, R = { x = 0.62, f = -0.6, y = 0.6, pitch = -46, yaw = -8 },
	}, gun)
end
-- The clip saved on a crouch rig gets this hold on top of its legs, so the Clip Editor shows the whole pose.
local function holding(legs)
	return function(t)
		local p, top = legs(t), gunCrouch(0)
		for n, cf in top do if not (n:find("Leg") or n:find("Foot") or n == "LowerTorso") then p[n] = cf end end
		return p
	end
end
-- Sword while crouched: the ready pose with the blade held level, clear of the floor.
local function swordCrouch(t)
	return swordPose({
		dy = -0.96, pelvis = { -3, 0, 0 }, chest = { -9 + 2.2*sway(t), -30 - 1.5*sway(t, 0.4, 1), -2 }, chestY = 0.02*sway(t), head = { 11 - 1.6*sway(t, 0.7), 28 + 2*sway(t, 0.9, 1), 0 },
		LA = { 32 + 2.5*sway(t, 0.6), 0, -14 - 1.5*sway(t, 0.4) }, LE = 70 + 4*sway(t, 1), LW = 6, RA = { -14 + 2*sway(t, 0.6), -34, 30 + 1.5*sway(t, 0.4) }, RE = 40 + 3*sway(t, 1),
		L = { x = -0.60, f = 0.62, y = ANKLE, pitch = 0, yaw = 10 }, R = { x = 0.62, f = -0.6, y = 0.6, pitch = -46, yaw = -8 },
	}, Vector3.new(0.66 + 0.03*sway(t, 1, 1), -0.05 + 0.012*sway(t, 1.3), -0.72))
end

---------------------------------------------------------------- prone
-- On the belly, propped on the elbows, body angled a little behind the gun so the left shoulder is forward.
-- o: up = aim angle, legL/legR = 0 straight .. 1 knee drawn up to the side, roll/turn/slide = crawling, arms(chest, p) places the hands.
local function chestOf(p) return CFrame.new(0, HIP_Y, 0) * p.LowerTorso * CFrame.new(0, 0.4, 0) * p.UpperTorso end
local FLAT = { x = 0, f = 0, y = 1, pitch = 0, yaw = 0 }
local function pronePose(o)
	local up = o.up or 0
	local p = pose { dy = -1.40 + (o.dy or 0), dx = -0.30, df = -0.95 + (o.slide or 0), pelvis = { -86, -14 + (o.turn or 0), o.roll or 0 }, chest = { 20 + 0.36*up + (o.breath or 0), 0, 0 }, head = { 0, 0, 0 },
		LA = { 0, 0, 0 }, RA = { 0, 0, 0 }, LE = 0, RE = 0, L = FLAT, R = FLAT }
	for side, long in { [-1] = "Left", [1] = "Right" } do
		local k = side < 0 and o.legL or side > 0 and o.legR or 0
		p[long.."UpperLeg"] = CFrame.Angles(0, 0, rad(side*(9 + 58*k))) * CFrame.Angles(0, rad(-side*90*math.clamp(k*1.6, 0, 1)), 0) * CFrame.Angles(rad(-3), 0, 0)
		p[long.."LowerLeg"] = R(-4 - 96*k)
		p[long.."Foot"] = R(-58 + 30*k)
	end
	p.Head = chestOf(p).Rotation:Inverse() * (R(o.look or up*0.7, o.face or 0, 0))
	return o.arms(p, chestOf(p))
end
-- Both hands on the gun
local function proneGun(gun, reachFor, poleR, poleL)      -- poleR, poleL: which way the elbows point
	return function(p, chest)
		if type(gun) == "function" then gun = gun(chest) end
		local hand, fore = gun * GRIP:Inverse(), nil
		p.RightUpperArm, p.RightLowerArm, fore = solveArm(chest, 1, (hand * WRIST_R).Position, poleR or Vector3.new(0.8, -1, 0.1))
		p.RightHand = fore:Inverse() * hand.Rotation
		local hold = reachFor(gun) local wrist = hold
		for _ = 1, 6 do
			p.LeftUpperArm, p.LeftLowerArm, fore = solveArm(chest, -1, wrist, poleL or Vector3.new(-0.7, -1, 0))
			wrist = hold - fore.UpVector * -0.28
		end
		gap = math.max(gap, ((world(p).LeftHand * CFrame.new(0, -0.15, 0)).Position - hold).Magnitude)
		return p
	end
end
local function underGun(gun) return gun * Vector3.new(-0.22, 0.08, -0.50) end
local function prone(up)
	return function(t)
		local a = up + 0.4*sway(t, 0.6)
		local gun = CFrame.new(0.42, 1.34, -0.95) * CFrame.Angles(rad(a), 0, 0) * CFrame.new(0, -0.34 + 0.01*sway(t, 0.5), -0.72)
		return pronePose { up = up, breath = 0.8*sway(t), look = up*0.8 - 1 + 0.6*sway(t, 0.8), legL = 0.05, legR = 0.16, arms = proneGun(gun, underGun) }
	end
end
-- Low crawl: one knee drawn up to the side while the other leg pushes; elbows walk with the gun cradled across the front.
local CRAWL_T, CRAWL_SPEED = 28/30, 4
local function crawlBody(t, arms)
	local p = t / CRAWL_T
	local w = 2*pi*p
	local function knee(q) return 0.08 + 0.80 * (0.5 - 0.5*cos(2*pi*(q % 1)))^1.4 end
	return pronePose { legL = knee(p), legR = knee(p + 0.5), turn = 14 + 7*sin(w), roll = 5*sin(w + 0.6), slide = 0.07*sin(2*w), dy = 0.05 + 0.03*sin(2*w), look = 3, face = -3*sin(w), arms = arms(w) }
end
local function proneCrawl(t)
	return crawlBody(t, function(w)
		return proneGun(function(chest)
			return CFrame.new(0.62 + 0.05*sin(w), 1.02 + 0.05*cos(2*w), -1.62 - 0.22*sin(w)) * CFrame.Angles(0, rad(58 + 12*sin(w)), 0) * CFrame.Angles(rad(9 + 3*cos(w)), 0, 0)
		end, function(gun) return gun * Vector3.new(-0.10, 0.10, -0.95) + Vector3.new(0, 0, -0.04) end)
	end)
end
-- Sword: hilt in the right fist, blade flat along the floor ahead.
local function proneSword(right, left, dir)
	return function(p, chest)
		local fore
		p.LeftUpperArm, p.LeftLowerArm, fore = solveArm(chest, -1, left, Vector3.new(-0.8, -1, 0.1))
		p.RightUpperArm, p.RightLowerArm, fore = solveArm(chest, 1, right, Vector3.new(0.8, -1, 0.1))
		local now, want = (fore * GRIP.Rotation) * BLADE.Unit, dir.Unit
		local bend = math.acos(math.clamp(now:Dot(want), -1, 1))
		p.RightHand = fore:Inverse() * CFrame.fromAxisAngle(now:Cross(want).Unit, bend) * fore
		sword.tip = math.min(sword.tip, (world(p).RightHand * GRIP * (BLADE * TIP)).Y)
		sword.wrist = math.max(sword.wrist, math.deg(bend))
		return p
	end
end
local function swordProne(t)
	return pronePose { breath = 0.8*sway(t), look = -1 + 0.6*sway(t, 0.8), legL = 0.05, legR = 0.16, arms = proneSword(Vector3.new(0.95, 0.52, -1.75), Vector3.new(-0.55, 0.36, -1.70), Vector3.new(0.10, 0.03, -1)) }
end
local function swordCrawl(t)
	return crawlBody(t, function(w)
		return proneSword(Vector3.new(0.98, 0.54 + 0.10*math.max(cos(w), 0), -1.65 - 0.26*sin(w)), Vector3.new(-0.75, 0.36 + 0.14*math.max(-cos(w), 0), -1.65 + 0.26*sin(w)), Vector3.new(0.10 + 0.08*sin(w), 0.05, -1))
	end)
end
-- Reload lying down: the same moves as Reload, brought down to the shoulders, magazine from beside the ribs.
local function proneReload(t)
	local v = {} for name, f in rl do v[name] = f(t) end
	local k = math.clamp(math.min(t/0.18, (RELOAD_T - t)/0.18), 0, 1) k = k*k*(3 - 2*k)
	local rest = CFrame.new(0.42, 1.0, -1.67)
	local gun = CFrame.new(0.50, 1.22 + (v.y - 2.86)*0.6, -1.60) * CFrame.Angles(0, rad(v.yaw*0.6), 0) * CFrame.Angles(rad(v.pitch*0.8), 0, 0) * CFrame.Angles(0, 0, rad(v.roll))
	gun = rest:Lerp(gun, k)
	return pronePose { look = -10*k, face = 6*k, legL = 0.05, legR = 0.16, arms = proneGun(gun, function(g)
		return underGun(g):Lerp((g * Vector3.new(v.hx, math.max(v.hy, -0.75), v.hz + 0.25)):Lerp(Vector3.new(-1.15, 0.45, -1.35), math.clamp(v.belt, 0, 1)), k)
	end) }
end

---------------------------------------------------------------- sword moves
-- Here the hand is placed instead of the joints: G = grip seen from the chest, D = where the blade points (body frame, -Z ahead).
local function lerpPose(a, b, k) local out = {} for n, cf in a do out[n] = cf:Lerp(b[n], k) end return out end
local function ease(k) k = math.clamp(k, 0, 1) return k*k*(3 - 2*k) end
local softRoll = nil      -- a roll of the forearm to stay close to when the blade is almost in line with it, so the hand does not spin around (butterfly knife)
local function bladePose(b, at, dir, left)   -- left(grip, dir): where the free hand holds, or nil to pose it by angles
	b.LA, b.LE, b.RA, b.RE = b.LA or { 0, 0, 0 }, b.LE or 0, { 0, 0, 0 }, 0
	local p = pose(b)
	local chest = chestOf(p)
	local SHOULDER = Vector3.new(1, 1.363, 0)
	local arm = at - SHOULDER      -- never folded tight or stretched past its length
	at = SHOULDER + arm.Unit * math.clamp(arm.Magnitude, 1.0, 1.66)
	local want, goal, fore = dir.Unit, chest * at, nil
	local wrist = goal
	for _ = 1, 8 do
		p.RightUpperArm, p.RightLowerArm, fore = solveArm(chest, 1, wrist, chest.Rotation * Vector3.new(0.9, -1, 0.35))
		-- first roll the forearm toward the blade's side, then bend the wrist for the rest
		local now, axis = (fore * GRIP.Rotation) * BLADE.Unit, -fore.UpVector
		local a, c = now - axis * now:Dot(axis), want - axis * want:Dot(axis)
		local angle = math.atan2(a:Cross(c):Dot(axis), a:Dot(c))
		if softRoll then angle = softRoll + ((angle - softRoll + pi) % (2*pi) - pi) * math.clamp(c.Magnitude / 0.7, 0, 1)^2 end
		local roll = CFrame.fromAxisAngle(axis, angle)
		now = roll * now
		local side = now:Cross(want)
		local bend = if side.Magnitude > 1e-4 then CFrame.fromAxisAngle(side.Unit, math.acos(math.clamp(now:Dot(want), -1, 1))) else CFrame.identity
		p.RightHand = fore:Inverse() * bend * roll * fore
		local off = goal - (world(p).RightHand * GRIP).Position
		sword.miss = math.max(if off.Magnitude < 0.03 then 0 else off.Magnitude, 0)
		wrist += off
	end
	if left then
		local hold, pole = left(goal, want)
		wrist = hold
		for _ = 1, 5 do
			p.LeftUpperArm, p.LeftLowerArm, fore = solveArm(chest, -1, wrist, chest.Rotation * (pole or Vector3.new(-0.8, -1, 0.2)))
			wrist = hold - fore.UpVector * -0.28
		end
		p.LeftHand = CFrame.identity
	end
	return p
end
local function channels(keys) local c = {} for name, k in keys do c[name] = curve(k) end return c end
-- { t, Vector3 } keys to one function
local function path(keys)
	local x, y, z = {}, {}, {}
	for i, k in keys do x[i], y[i], z[i] = { k[1], k[2].X }, { k[1], k[2].Y }, { k[1], k[2].Z } end
	x, y, z = curve(x), curve(y), curve(z)
	return function(t) return Vector3.new(x(t), y(t), z(t)) end
end
local V, READY_G, READY_D = Vector3.new, Vector3.new(1.25, 0.45, -0.55), Vector3.new(0.62, -0.24, -0.72)

-- The same bodies as Slide, Dash, Roll and DiveRoll, with the blade given its own path.
local function swordAction(base, ch, G, D)
	local all = table.clone(base.ch) for k, v in ch do all[k] = v end
	G, D = path(G), path(D)
	return with(base, { ch = all, rest = swordIdle(0), hold = function(b, t)
		return bladePose(b, G(t), D(t))
	end })
end
-- Slide: the plain slide's body with the left hand down on the floor. The weapon hand is tucked in at the chest, just in front of the
-- ribs, blade pointing ahead over the legs (the pose the user set by hand). Every melee weapon uses CHEST; G is seen from the chest.
local CHEST, AHEAD = V(1.30, 0.62, -1.0), V(-0.62, 0.70, -0.62)
local SLIDE_G = { {0, V(1.28,0.60,-0.80)}, {0.12, V(1.32,0.62,-0.90)}, {0.24, CHEST}, {0.76, CHEST}, {0.90, V(1.28,0.62,-1.0)} }
local SLIDE_D = { {0, V(0.10,0.55,-0.80)}, {0.12, V(-0.10,0.60,-0.78)}, {0.24, AHEAD}, {0.76, AHEAD}, {0.90, V(0.05,0.60,-0.80)} }
local function ending(keys, a, b) local out = table.clone(keys) table.insert(out, { 1.02, a }) table.insert(out, { 1.2, b }) return out end
local swordSlide = swordAction(slide, {}, ending(SLIDE_G, V(1.28,0.50,-0.75), READY_G), ending(SLIDE_D, READY_D, READY_D))
-- Dash: free hand reaching ahead, blade trailing behind the whole body, swung round to the front by the brake.
local swordDash = swordAction(dash, {
	cy = { {0,-16}, {0.10,-30}, {0.19,-24}, {0.27,-22}, {0.40,-8}, {0.5,-16}, {0.8,-16} }, hy = { {0,28}, {0.10,26}, {0.19,26}, {0.27,24}, {0.4,6}, {0.7,28} },
	LAx = { {0,26}, {0.09,40}, {0.17,124}, {0.26,118}, {0.37,40}, {0.48,30}, {0.8,26} }, LAz = { {0,-16}, {0.17,-6}, {0.37,-46}, {0.48,-38}, {0.7,-16} }, LE = { {0,62}, {0.09,90}, {0.18,30}, {0.27,34}, {0.38,36}, {0.5,50}, {0.8,62} },
},	{ {0, V(1.2,0.4,-0.3)}, {0.09, V(1.35,0.2,0.35)}, {0.17, V(1.35,0.15,0.60)}, {0.26, V(1.35,0.15,0.55)}, {0.36, V(1.65,0.95,-0.1)}, {0.46, V(1.35,0.55,-0.75)}, {0.8, READY_G} },
	{ {0, READY_D}, {0.06, V(0.95,-0.1,0.1)}, {0.11, V(0.55,-0.05,0.85)}, {0.26, V(0.40,0.12,0.90)}, {0.34, V(1,0.05,0.2)}, {0.42, V(0.75,-0.12,-0.65)}, {0.52, READY_D}, {0.8, READY_D} })
-- Roll and dive: the blade lies out to the side along the axis the body turns around, so it never meets the floor.
-- Dive: the free hand reaches out and meets the floor first; the sword arm stays back along the body with the blade
-- trailing, then swings out to the side, clear of the shoulders, before the body goes over.
local swordDive = swordAction(dive, {
	cy = { {0,-14}, {0.12,-18}, {0.30,-20}, {0.46,-6}, {0.62,10}, {0.86,8}, {1.1,-10} }, hy = { {0,20}, {0.12,16}, {0.30,16}, {0.46,4}, {0.62,0}, {1.0,0}, {1.2,24} },
	LE = { {0,20}, {0.12,46}, {0.24,14}, {0.38,20}, {0.45,62}, {0.52,96}, {0.61,112}, {0.90,92}, {1.03,52}, {40/30,20} },
},	{ {0, V(1.25,0.4,-0.4)}, {0.12, V(1.40,0.35,0.55)}, {0.22, V(1.35,0.0,0.45)}, {0.36, V(1.30,-0.10,0.25)}, {0.47, V(1.50,0.05,0.05)}, {0.58, V(1.75,0.55,-0.55)}, {0.68, V(1.50,0.85,-0.80)}, {0.94, V(1.45,0.85,-0.75)}, {1.06, V(1.3,0.6,-0.6)}, {40/30, READY_G} },
	{ {0, READY_D}, {0.08, V(0.90,-0.15,0.30)}, {0.14, V(0.45,-0.10,0.88)}, {0.24, V(0.26,-0.02,0.96)}, {0.36, V(0.22,0.10,0.97)}, {0.47, V(0.55,0.14,0.82)}, {0.57, V(0.98,0.10,0.18)}, {0.66, V(1,0.05,0)}, {0.94, V(1,0.05,0)}, {1.04, V(0.9,-0.05,-0.45)}, {1.15, READY_D}, {40/30, READY_D} })

-- Dive with a long weapon (sword, katana, axe, blunt): tucked at the left hip like a katana in its sheath, handle ahead and the rest trailing
-- back along the body. For the roll it swings out to the side, so it never meets the floor, and it is drawn again on the way up.
-- G is seen from the chest, D from the hips: both turn over with the body.
local SHEATH = { hip = V(-0.30, 0.90, -0.80), roll = V(0.10, 1.35, -1.20), back = V(-0.77, 0, 0.64), over = V(-0.80, 0, 0.60), down = V(-0.97, -0.10, 0.20), up = V(-0.97, 0.10, 0.10) }
local sheathCh = table.clone(swordDive.ch)
sheathCh.cy = { {0,-10}, {0.10,30}, {0.46,34}, {0.62,30}, {0.88,26}, {1.02,6}, {1.14,-10} }
sheathCh.hy = { {0,16}, {0.10,-24}, {0.46,-26}, {0.88,-18}, {1.02,0}, {1.2,20} }
-- the free arm still reaches for the ground, but wide of the blade
sheathCh.LAx = { {0,-6}, {0.07,95}, {0.13,140}, {0.29,146}, {0.44,160}, {0.51,140}, {0.60,120}, {0.72,115}, {0.88,115}, {0.98,150}, {1.10,60}, {dive.T,-6} }
sheathCh.LAz = { {0,-8}, {0.10,-40}, {0.23,-30}, {0.5,-30}, {0.7,-35}, {0.88,-45}, {0.98,-45}, {1.10,-25}, {dive.T,-8} }
sheathCh.LE = { {0,20}, {0.12,20}, {0.24,14}, {0.44,16}, {0.52,40}, {0.61,50}, {0.90,50}, {1.03,40}, {dive.T,20} }
local function sheathPath(G, D)
	return path { {0, G:Lerp(SHEATH.hip, 0.3)}, {0.10, SHEATH.hip}, {0.46, SHEATH.hip}, {0.62, SHEATH.roll}, {0.92, SHEATH.roll}, {1.00, V(0.45,0.80,-1.30)}, {1.10, G}, {40/30, G} },
		path { {0, V(-0.5,0.4,-0.6)}, {0.05, V(-0.90,0.15,0.10)}, {0.12, SHEATH.back}, {0.44, SHEATH.back}, {0.54, SHEATH.over}, {0.66, SHEATH.over}, {0.78, SHEATH.down}, {0.90, SHEATH.up}, {0.97, V(-0.75,0.25,-0.55)}, {1.08, D}, {40/30, D} }
end
-- The arm leaves the roll as it is and goes straight home from there: solved again on the way up, the edge would flip over.
local DRAWN = { 0.90, 1.18 }
local function drawAgain(fn, home)
	return function(t)
		local p = fn(t)
		if t > DRAWN[1] then
			local k = math.clamp((t - DRAWN[1]) / (DRAWN[2] - DRAWN[1]), 0, 1) k = k*k*(3 - 2*k)
			local from = fn(DRAWN[1])
			for _, n in { "RightUpperArm", "RightLowerArm", "RightHand" } do p[n] = from[n]:Lerp(home[n], k) end
		end
		return p
	end
end
local sheathDive do
	local G, D = sheathPath(READY_G, READY_D)
	sheathDive = drawAgain(action(with(dive, { ch = sheathCh, rest = swordIdle(0), hold = function(b, t) return bladePose(b, G(t), pose(b).LowerTorso.Rotation * D(t)) end })), swordIdle(0))
end

-- Jump. SwordRise and SwordFall are mixed by the player's vertical speed; SwordLand plays when standing still after a fall.
local function swordRise(t)
	local w = sin(2*pi*t/AIR_T)
	return bladePose({ dy = 0, pelvis = { -12, -12, 0 }, chest = { -8 + w, -16, -3 }, head = { 16, 26, 0 }, LA = { 104 + 3*w, 0, -20 }, LE = 34, LW = 8,
		L = { x = -0.54, f = 0.56, y = 1.36 + 0.03*w, pitch = -14, yaw = 4 }, R = { x = 0.58, f = -0.72, y = 0.46, pitch = -66, yaw = -8 } }, V(1.45, 0.12, 0.42), V(0.42, -0.46 + 0.02*w, 0.78))
end
local function swordFall(t)
	local w = sin(2*pi*t/AIR_T)
	return bladePose({ dy = 0, pelvis = { 4, -18, 0 }, chest = { 8 + w, -26, -4 }, head = { -14, 40, 0 }, LA = { 58 + 3*w, 0, -44 - 3*w }, LE = 30, LW = 10,
		L = { x = -0.58, f = 0.62, y = 0.72 + 0.04*w, pitch = 8, yaw = 6 }, R = { x = 0.62, f = -0.34, y = 1.02 - 0.04*w, pitch = -44, yaw = -14 } }, V(1.25, 2.10, 0.12), V(0.22, 0.62 + 0.02*w, 0.75))
end
local LAND_T, ld = 16/30, channels {
	dy = { {0,-0.18}, {0.10,-1.12}, {0.20,-1.05}, {0.5333,-0.30} }, px = { {0,0}, {0.10,-18}, {0.20,-16}, {0.5333,-5} }, cx = { {0,2}, {0.10,-26}, {0.20,-24}, {0.5333,-7} }, cy = { {0,-24}, {0.12,8}, {0.22,4}, {0.5333,-16} },
	hx = { {0,-4}, {0.12,32}, {0.22,28}, {0.5333,9} }, hy = { {0,36}, {0.12,4}, {0.5333,28} }, LAx = { {0,50}, {0.12,-30}, {0.24,-20}, {0.5333,26} }, LAz = { {0,-44}, {0.12,-46}, {0.5333,-16} }, LE = { {0,30}, {0.12,24}, {0.5333,62} } }
local landG = path { {0, V(1.25,1.95,-0.1)}, {0.05, V(1.35,1.6,-0.95)}, {0.11, V(1.45,0.72,-1.22)}, {0.24, V(1.45,0.72,-1.15)}, {0.5333, READY_G} }
local landD = path { {0, V(0.22,0.7,0.6)}, {0.05, V(0.15,0.75,-0.65)}, {0.11, V(0.14,0.06,-0.99)}, {0.24, V(0.14,0.08,-0.99)}, {0.5333, READY_D} }      -- chopped straight down, then the point stays on the enemy
local function swordLand(t)
	local v = {} for n, f in ld do v[n] = f(t) end
	local p = bladePose({ dy = v.dy, pelvis = { v.px, -14, 0 }, chest = { v.cx, v.cy, -2 }, head = { v.hx, v.hy, 0 }, LA = { v.LAx, 0, v.LAz }, LE = v.LE,
		L = { x = -0.56, f = 0.56, y = ANKLE, pitch = 0, yaw = 6 }, R = { x = 0.68, f = -0.52, y = ANKLE, pitch = 0, yaw = -34 } }, landG(t), landD(t))
	return lerpPose(p, swordIdle(0), ease((t - 0.26) / (LAND_T - 0.26)))
end
-- The whole jump in one clip, for the animation room and the Clip Editor
local COIL, FLY, HOP = 0.1333, 0.60, 4.2
local JUMP_T = COIL + FLY + LAND_T
local function swordJump(t)
	local t1 = t - COIL
	if t1 >= FLY - 1e-6 then return swordLand(t1 - FLY) end
	local coil = bladePose({ dy = -1.0, pelvis = { -20, -14, 0 }, chest = { -22, -22, -2 }, head = { 30, 30, 0 }, LA = { -34, 0, -14 }, LE = 40,
		L = { x = -0.56, f = 0.56, y = ANKLE, pitch = 0, yaw = 6 }, R = { x = 0.68, f = -0.52, y = ANKLE, pitch = 0, yaw = -34 } }, V(1.4, 0.3, 0.2), V(0.70, -0.12, 0.60))
	if t1 <= 0 then return lerpPose(swordIdle(0), coil, ease(t / COIL)) end
	local u = t1 / FLY
	local p = lerpPose(lerpPose(coil, swordRise(t1), ease(u / 0.22)), swordFall(t1), ease((u - 0.28) / 0.44))
	p = lerpPose(p, swordLand(0), ease((u - 0.84) / 0.16))
	p.LowerTorso += V(0, HOP * 4*u*(1 - u), 0)
	return p
end

-- Slashes. The game lands the hit when the key goes down, so the blade is through the target 0.13 s in; swings come every
-- 0.45 s, so each one holds its end pose until then and the next one starts from there.
local function slash(T, keys, G, D, two)
	local c = channels(keys) G, D = path(G), path(D)
	return function(t)
		local v = {} for n, f in c do v[n] = f(t) end
		local p = bladePose({ dy = v.dy, df = v.df or 0, pelvis = { v.px, v.py, 0 }, chest = { v.cx, v.cy, v.cz }, head = { -(v.px + v.cx)*0.75, -(v.py + v.cy)*0.85, 0 },
			LA = { v.LAx, 0, v.LAz }, LE = v.LE, L = { x = -0.56, f = v.Lf, y = v.Ly, pitch = 0, yaw = 6 }, R = { x = 0.68, f = -0.52, y = ANKLE + 0.18*v.Rh, pitch = -30*v.Rh, yaw = -34 + 14*v.Rh } },
			G(t), D(t), two and function(grip, dir) return grip - dir*0.42 end)
		return lerpPose(p, swordIdle(0), ease((t - 0.44) / (T - 0.44)))
	end
end
local SLASH_T, SLASH3_T = 19/30, 22/30
local STEP = { Lf = { {0,0.56}, {0.0333,0.62}, {0.12,0.98}, {0.46,0.98}, {0.60,0.56} }, Ly = { {0,0.25}, {0.05,0.42}, {0.12,0.25}, {0.46,0.25}, {0.53,0.36}, {0.60,0.25} } }
local HELD = { Lf = { {0,0.98}, {0.46,0.98}, {0.60,0.56} }, Ly = { {0,0.25}, {0.46,0.25}, {0.53,0.36}, {0.60,0.25} } }
-- 1: down across the body, right shoulder to left hip
local slash1 = slash(SLASH_T, { Lf = STEP.Lf, Ly = STEP.Ly, dy = { {0,-0.30}, {0.0667,-0.32}, {0.1667,-0.66}, {0.40,-0.62}, {0.6,-0.3} }, df = { {0,0}, {0.0667,-0.08}, {0.1667,0.26}, {0.42,0.22}, {0.6,0} }, Rh = { {0,0}, {0.08,0}, {0.18,1}, {0.44,1}, {0.58,0} },
	px = { {0,-4}, {0.0667,-2}, {0.1667,-12}, {0.40,-11} }, py = { {0,-20}, {0.0667,-28}, {0.1333,6}, {0.20,16}, {0.40,15} },
	cx = { {0,-2}, {0.0667,2}, {0.1333,-16}, {0.20,-24}, {0.40,-21} }, cy = { {0,-34}, {0.0667,-46}, {0.10,-8}, {0.1333,22}, {0.20,42}, {0.40,40} }, cz = { {0,-4}, {0.0667,-8}, {0.1333,4}, {0.20,8}, {0.40,7} },
	LAx = { {0,62}, {0.0667,74}, {0.1333,10}, {0.20,-44}, {0.40,-40} }, LAz = { {0,-20}, {0.0667,-16}, {0.20,-34}, {0.40,-32} }, LE = { {0,40}, {0.0667,30}, {0.20,62}, {0.40,58} } },
	{ {0, V(1.35,1.95,0.05)}, {0.0667, V(1.40,2.15,0.25)}, {0.10, V(1.05,1.80,-0.85)}, {0.1333, V(0.55,1.20,-1.25)}, {0.20, V(-0.15,0.58,-1.25)}, {0.40, V(-0.17,0.54,-1.22)}, {0.6333, V(0.4,0.45,-1.1)} },
	{ {0, V(0.40,0.75,0.50)}, {0.0667, V(0.30,0.70,0.65)}, {0.10, V(0.45,0.70,-0.60)}, {0.1333, V(-0.05,0.05,-1)}, {0.20, V(-0.86,-0.20,-0.32)}, {0.40, V(-0.90,-0.18,-0.18)}, {0.6333, V(-0.3,-0.08,-0.9)} })
-- 2: straight back across, left to right, opening the chest
local slash2 = slash(SLASH_T, { Lf = HELD.Lf, Ly = HELD.Ly, dy = { {0,-0.62}, {0.0667,-0.66}, {0.1667,-0.52}, {0.40,-0.50}, {0.6,-0.3} }, df = { {0,0.22}, {0.0667,0.12}, {0.1667,0.24}, {0.42,0.20}, {0.6,0} }, Rh = { {0,1}, {0.10,0.4}, {0.18,0}, {0.6,0} },
	px = { {0,-11}, {0.0667,-9}, {0.1667,-7}, {0.40,-6} }, py = { {0,15}, {0.0667,20}, {0.1333,-4}, {0.20,-24}, {0.40,-22} },
	cx = { {0,-19}, {0.0667,-17}, {0.1333,-11}, {0.20,-3}, {0.40,-4} }, cy = { {0,42}, {0.0667,50}, {0.10,26}, {0.1333,-6}, {0.20,-40}, {0.40,-37} }, cz = { {0,7}, {0.0667,8}, {0.20,-7}, {0.40,-6} },
	LAx = { {0,-30}, {0.0667,10}, {0.1333,44}, {0.20,26}, {0.40,24} }, LAz = { {0,-30}, {0.0667,-10}, {0.20,-52}, {0.40,-48} }, LE = { {0,60}, {0.0667,84}, {0.20,38}, {0.40,42} } },
	{ {0, V(-0.15,0.58,-1.22)}, {0.0667, V(-0.22,0.84,-1.15)}, {0.10, V(0.10,1.0,-1.35)}, {0.1333, V(0.75,1.15,-1.30)}, {0.20, V(1.65,1.30,-0.50)}, {0.40, V(1.68,1.28,-0.35)}, {0.6333, V(1.4,0.8,-0.5)} },
	{ {0, V(-0.90,-0.20,-0.20)}, {0.0667, V(-0.92,-0.05,0.25)}, {0.10, V(-0.75,0.05,-0.70)}, {0.1333, V(0.10,0.10,-1)}, {0.20, V(0.92,0.28,0.10)}, {0.40, V(0.86,0.30,0.38)}, {0.6333, V(0.85,0,-0.4)} })
-- 3: both hands, from over the head straight down, the whole body behind it
local slash3 = slash(SLASH3_T, { Lf = { {0,0.98}, {0.06,0.90}, {0.1667,1.12}, {0.50,1.12}, {0.68,0.56} }, Ly = { {0,0.25}, {0.09,0.46}, {0.1667,0.25}, {0.50,0.25}, {0.59,0.40}, {0.68,0.25} },
	dy = { {0,-0.42}, {0.0833,-0.16}, {0.20,-0.92}, {0.44,-0.86}, {0.7,-0.3} }, df = { {0,0.15}, {0.0833,-0.04}, {0.20,0.34}, {0.46,0.30}, {0.7,0} }, Rh = { {0,0}, {0.08,0.3}, {0.20,1}, {0.48,1}, {0.66,0} },
	px = { {0,-4}, {0.0833,4}, {0.20,-20}, {0.44,-18} }, py = { {0,-16}, {0.0833,-12}, {0.20,2}, {0.44,2} },
	cx = { {0,4}, {0.0833,14}, {0.1333,-4}, {0.20,-38}, {0.44,-34} }, cy = { {0,-20}, {0.0833,-10}, {0.20,8}, {0.44,7} }, cz = { {0,-3}, {0.20,0}, {0.44,0} }, LAx = { {0,0}, {0.1,0} }, LAz = { {0,0}, {0.1,0} }, LE = { {0,0}, {0.1,0} } },
	{ {0, V(0.70,2.10,-0.40)}, {0.0833, V(0.45,2.40,-0.25)}, {0.1333, V(0.30,2.05,-1.10)}, {0.20, V(0.16,0.95,-1.32)}, {0.44, V(0.16,0.90,-1.28)}, {0.7333, V(0.5,0.6,-1.0)} },
	{ {0, V(0.25,0.90,0.15)}, {0.0833, V(0.05,0.40,0.92)}, {0.1333, V(0,0.95,-0.45)}, {0.20, V(0,-0.12,-0.98)}, {0.44, V(0,-0.13,-0.97)}, {0.7333, V(0.3,-0.24,-0.9)} }, true)

-- Guard (Breakwater only): the blade spins in the hand without stopping, a round shield leaned back a little so the long blade clears the
-- ground. The fist stays where it is and rolls with it; Handle is the sword turning in the fingers, always around the same line in the hand.
-- lean: how far the circle leans back, cone: how far the blade points ahead of it, from: where on the circle the hand holds it without a turn.
-- It is the block too: hits do not interrupt it.
local SPIN = { lean = 29, cone = 32, from = 0, G = V(1.11, 1.95, -1.62), cy = -6, turn = 0.4 }      -- turn = seconds once around
local guardPose
function guardPose(t)
	local b, a, lean, cone = sway(t), 2*pi*t/SPIN.turn, rad(SPIN.lean), rad(SPIN.cone)
	local axis, from = V(0, math.sin(lean), -math.cos(lean)), rad(SPIN.from)
	local up = V(0, math.cos(lean), math.sin(lean))
	local dir = axis*math.sin(cone) + (V(1, 0, 0)*math.cos(from) + up*math.sin(from))*math.cos(cone)
	dir += (V(1, 0, 0)*math.cos(a) + up*math.sin(a))*0.10
	local p = bladePose({ dy = -0.44 + 0.012*sway(t, 0.2), pelvis = { -6, 0, 0 }, chest = { -8 + 1.4*b, SPIN.cy, 0 }, chestY = 0.012*b, head = { 11 - b, -SPIN.cy*0.9, 0 },
		LA = { -34 + 2*b, 0, -34 }, LE = 62 + 2*b, L = { x = -0.62, f = 0.70, y = ANKLE, pitch = 0, yaw = 6 }, R = { x = 0.72, f = -0.66, y = ANKLE, pitch = 0, yaw = -34 } },
		SPIN.G + V(0.05*math.cos(a), 0.01*b + 0.05*math.sin(a), 0), dir)
	if not SPIN.axis then      -- the line it turns around, seen from the grip
		SPIN.axis = V(0, 0, -1)
		SPIN.axis = (world(guardPose(0)).RightHand * GRIP):VectorToObjectSpace(V(0, math.sin(rad(SPIN.lean)), -math.cos(rad(SPIN.lean))))
	end
	p.Handle = CFrame.fromAxisAngle(SPIN.axis, a)
	return p
end
local BLOCK_T, kicked = 11/30, curve { {0,0}, {0.0333,1}, {0.10,0.75}, {0.2333,-0.12}, {11/30,0} }
local swordGuard = guardPose

---------------------------------------------------------------- Breakwater: knocking bullets out of the air
-- The user's reference: a swordsman who gives every bullet its own cut, one flowing into the next. No spin.
-- BreakwaterGuard is the ready stance. Each cut ends where the next one begins, so automatic fire becomes one long figure of eight:
-- 1 high left -> low right, 2 low right -> low left, 3 low left -> high right, 4 high right -> high left, and round again.
-- The blade is in the bullet's path at CROSS and through at CUT; the next cut can take over from then on. Alone, it goes back to the guard.
local CROSS, CUT, PARRY_T = 2/30, 4/30, 17/30
local function deflectReady(t)
	local b = sway(t)
	return bladePose({ dy = -0.44 + 0.016*sway(t, 0.2), dx = 0.02*sway(t, 0, 1), pelvis = { -5, -14, 0 }, chest = { -10 + 1.8*b, -12 - 1.2*sway(t, 0.4, 1), 0 }, chestY = 0.014*b,
		head = { 11 - 1.2*sway(t, 0.7), 23 + 1.5*sway(t, 0.9, 1), 0 }, LA = { -26 + 2.5*sway(t, 0.6), 0, -40 - 1.5*sway(t, 0.4) }, LE = 58 + 3*sway(t, 1), LW = 8,
		L = { x = -0.62, f = 0.72, y = ANKLE, pitch = 0, yaw = 6 }, R = { x = 0.72, f = -0.66, y = ANKLE, pitch = 0, yaw = -34 } },
		V(0.72, 0.78 + 0.02*b, -1.20), V(-0.46 + 0.02*sway(t, 1.1, 1), 0.72, -0.52 + 0.02*sway(t, 1.3)))
end
-- What the bullet does to him: one frame after the hit, the arm and chest are shoved back, then he pushes through
local shoved = curve { {0,0}, {CROSS,0}, {CROSS + 1/30,1}, {0.1667,0.35}, {0.26,0} }
-- o.hit: the point the blade is on at CROSS (body frame: x right, y up from the ground, z ahead is negative)
local function parry(o)
	local c, G, D = channels(o.keys), path(o.G), table.clone(o.D)
	local two = o.two and function(grip, dir) return grip - dir*0.42 end
	local function get(name, t, rest) return if c[name] then c[name](t) else rest end
	local function body(t)
		local k, h = shoved(t) * (o.force or 1), get("Rh", t, 0)
		local px, py, cx, cy = get("px", t, -5), get("py", t, 0), get("cx", t, -10) + 6*k, get("cy", t, 0)
		return { dy = get("dy", t, -0.44) - 0.03*k, df = get("df", t, 0) - 0.09*k, pelvis = { px, py, get("pz", t, 0) }, chest = { cx, cy, get("cz", t, 0) },
			head = { -(px + cx)*0.7 + 5*k + get("hx", t, 0), -(py + cy)*0.86, get("hz", t, 0) }, LA = { get("LAx", t, -26), 0, get("LAz", t, -40) }, LE = get("LE", t, 58), LW = 8,
			L = { x = -0.62, f = get("Lf", t, 0.72), y = get("Ly", t, ANKLE), pitch = 0, yaw = 6 },
			R = { x = 0.72, f = get("Rf", t, -0.66), y = get("Ry", t, ANKLE) + 0.18*h, pitch = -30*h, yaw = -34 + 16*h } }
	end
	for _, k in D do if not k[2] then k[2] = (o.hit - (world(bladePose(body(k[1]), G(k[1]), V(0, 0, -1))).RightHand * GRIP).Position).Unit end end
	D = path(D)
	local rest = (o.rest or deflectReady)(0)
	return function(t)
		local p = bladePose(body(t), G(t) + V(0, 0, 0.13*shoved(t)*(o.force or 1)), D(t), two)
		return lerpPose(p, rest, ease((t - o.hold) / (o.T - o.hold)))
	end
end
local LR, LL, HR, HL = { V(1.82,0.62,-0.62), V(0.90,-0.24,-0.05) }, { V(0.08,0.72,-1.16), V(-0.93,-0.14,-0.20) }, { V(1.68,2.18,-0.52), V(0.66,0.74,0.08) }, { V(-0.02,1.60,-1.14), V(-0.80,0.56,-0.12) }
-- 1: backhand, from over the left shoulder down to the right
local cut1 = parry { T = PARRY_T, hold = 0.24, hit = V(0, 3.05, -3.5), G = { {0,HL[1]}, {CROSS,V(0.55,1.15,-1.46)}, {0.10,V(1.34,0.82,-1.16)}, {CUT,LR[1]}, {0.24,LR[1]} }, D = { {0,HL[2]}, {CROSS}, {0.10,V(0.62,-0.10,-0.76)}, {CUT,LR[2]}, {0.1667,V(0.90,-0.27,0.08)}, {0.24,V(0.90,-0.25,0.04)} },
	keys = { dy = { {0,-0.40}, {CROSS,-0.50}, {CUT,-0.64}, {0.24,-0.62} }, py = { {0,8}, {CROSS,-2}, {CUT,-16}, {0.24,-17} }, cx = { {0,-3}, {CROSS,-10}, {CUT,-19}, {0.24,-18} }, cy = { {0,28}, {CROSS,2}, {0.10,-18}, {CUT,-32}, {0.24,-33} }, cz = { {0,5}, {CUT,-7}, {0.24,-6} },
		LAx = { {0,18}, {CROSS,-10}, {CUT,-48}, {0.24,-44} }, LAz = { {0,-26}, {CUT,-46}, {0.24,-44} }, LE = { {0,78}, {CUT,40}, {0.24,46} } } }
-- 2: flat and low, right to left, for shots at the legs
local cut2 = parry { T = PARRY_T, hold = 0.24, hit = V(0, 2.25, -3.5), G = { {0,LR[1]}, {CROSS,V(0.70,0.55,-1.42)}, {0.10,V(0.12,0.52,-1.30)}, {CUT,LL[1]}, {0.24,LL[1]} }, D = { {0,LR[2]}, {CROSS}, {0.10,V(-0.72,-0.06,-0.68)}, {CUT,LL[2]}, {0.1667,V(-0.95,-0.12,-0.10)}, {0.24,V(-0.94,-0.13,-0.14)} },
	keys = { dy = { {0,-0.64}, {CROSS,-0.80}, {CUT,-0.78}, {0.24,-0.74} }, py = { {0,-16}, {CROSS,-4}, {CUT,14}, {0.24,14} }, cx = { {0,-18}, {CROSS,-18}, {CUT,-16}, {0.24,-15} }, cy = { {0,-32}, {CROSS,-6}, {0.10,16}, {CUT,30}, {0.24,31} }, cz = { {0,-6}, {CUT,6}, {0.24,5} },
		LAx = { {0,-46}, {CROSS,-30}, {CUT,-34}, {0.24,-32} }, LAz = { {0,-46}, {CUT,-62}, {0.24,-58} }, LE = { {0,42}, {CUT,40}, {0.24,46} }, Rh = { {0,0}, {CROSS,0.4}, {CUT,1}, {0.24,1}, {0.46,0} } } }
-- 3: backhand again, rising from the left hip to over the right shoulder, and he comes up with it
local cut3 = parry { T = PARRY_T, hold = 0.24, hit = V(0, 3.15, -3.5), G = { {0,LL[1]}, {CROSS,V(0.52,1.08,-1.46)}, {0.10,V(1.28,1.72,-1.16)}, {CUT,HR[1]}, {0.24,HR[1]} }, D = { {0,LL[2]}, {CROSS}, {0.10,V(0.52,0.60,-0.60)}, {CUT,HR[2]}, {0.1667,V(0.62,0.72,0.26)}, {0.24,V(0.63,0.73,0.20)} },
	keys = { dy = { {0,-0.76}, {CROSS,-0.56}, {CUT,-0.30}, {0.24,-0.33} }, py = { {0,14}, {CROSS,2}, {CUT,-14}, {0.24,-14} }, cx = { {0,-16}, {CROSS,-8}, {CUT,3}, {0.24,1} }, cy = { {0,30}, {CROSS,4}, {0.10,-18}, {CUT,-34}, {0.24,-34} }, cz = { {0,6}, {CUT,6}, {0.24,5} },
		LAx = { {0,-30}, {CROSS,-28}, {CUT,-36}, {0.24,-34} }, LAz = { {0,-58}, {CUT,-40}, {0.24,-40} }, LE = { {0,44}, {CUT,30}, {0.24,36} }, Rh = { {0,1}, {CROSS,0.3}, {CUT,0}, {0.24,0} } } }
-- 4: flat and high, right to left in front of the face
local cut4 = parry { T = PARRY_T, hold = 0.24, hit = V(0, 4.05, -3.4), G = { {0,HR[1]}, {CROSS,V(0.72,1.72,-1.40)}, {0.10,V(0.10,1.68,-1.26)}, {CUT,HL[1]}, {0.24,HL[1]} }, D = { {0,HR[2]}, {CROSS}, {0.10,V(-0.68,0.34,-0.65)}, {CUT,HL[2]}, {0.1667,V(-0.80,0.57,0.0)}, {0.24,V(-0.80,0.57,-0.05)} },
	keys = { dy = { {0,-0.32}, {CROSS,-0.42}, {CUT,-0.46}, {0.24,-0.45} }, py = { {0,-14}, {CROSS,-4}, {CUT,10}, {0.24,10} }, cx = { {0,2}, {CROSS,-8}, {CUT,-9}, {0.24,-8} }, cy = { {0,-34}, {CROSS,-6}, {0.10,14}, {CUT,28}, {0.24,28} }, cz = { {0,5}, {CUT,-3}, {0.24,-2} },
		LAx = { {0,-36}, {CROSS,-16}, {CUT,14}, {0.24,12} }, LAz = { {0,-40}, {CUT,-34}, {0.24,-34} }, LE = { {0,34}, {CUT,70}, {0.24,68} }, Rh = { {0,0}, {CUT,0.6}, {0.24,0.6}, {0.42,0} } } }
-- A sniper round: both hands, the blade straight up in its way. It grinds there and pushes him back, then he throws it off to the right.
local HEAVY_T, THROW = 27/30, 7/30
local cutHeavy = parry { T = HEAVY_T, hold = 0.46, two = true, force = 1.6, hit = V(0, 3.75, -2.35),
	G = { {0,V(0.62,1.10,-1.10)}, {CROSS,V(0.36,0.98,-1.40)}, {0.10,V(0.30,1.02,-1.06)}, {THROW - 1/30,V(0.24,1.00,-1.00)}, {THROW + 1/30,V(0.95,1.55,-1.36)}, {0.34,V(1.30,1.72,-1.02)}, {0.50,V(1.26,1.66,-1.02)} },
	D = { {0,V(-0.55,0.78,-0.30)}, {CROSS}, {0.10,V(-0.14,0.98,0.02)}, {THROW - 1/30,V(-0.20,0.97,0.10)}, {THROW + 1/30,V(0.36,0.62,-0.70)}, {0.34,V(0.82,0.52,-0.24)}, {0.50,V(0.80,0.50,-0.30)} },
	keys = { dy = { {0,-0.46}, {CROSS,-0.52}, {0.1333,-0.74}, {THROW - 1/30,-0.80}, {0.34,-0.46}, {0.50,-0.46} }, df = { {0,0.04}, {CROSS,0.10}, {0.1333,-0.22}, {THROW - 1/30,-0.30}, {0.34,-0.02}, {0.50,-0.04}, {0.9,0} },
		py = { {0,-4}, {CROSS,-2}, {THROW - 1/30,6}, {0.34,-14}, {0.50,-14} }, cx = { {0,-10}, {CROSS,-14}, {0.1333,4}, {THROW - 1/30,8}, {0.34,-12}, {0.50,-11} }, cy = { {0,0}, {CROSS,4}, {0.1333,10}, {THROW - 1/30,14}, {0.34,-28}, {0.50,-27} }, hx = { {0,0}, {CROSS,0}, {0.1333,6}, {THROW,4}, {0.34,0} },
		Lf = { {0,0.72}, {CROSS,0.72}, {0.20,0.50}, {0.52,0.50}, {0.70,0.72} }, Ly = { {0,ANKLE}, {0.52,ANKLE}, {0.61,ANKLE + 0.14}, {0.70,ANKLE} }, Rf = { {0,-0.66}, {CROSS,-0.66}, {0.20,-0.90}, {0.60,-0.90}, {0.80,-0.66} }, Rh = { {0,0}, {0.10,0.5}, {0.20,0.9}, {0.34,0.6}, {0.62,0.8}, {0.80,0} } } }
-- The guard breaks: the sword is torn out to the side, he staggers back a step, sags, and comes up in his ordinary ready pose
local BREAK_T = 34/30
local cutBreak = parry { T = BREAK_T, hold = 0.66, rest = swordIdle, force = 2, hit = V(0, 3.3, -3.0),
	G = { {0,V(0.66,0.95,-1.20)}, {CROSS,V(0.60,1.05,-1.42)}, {0.10,V(1.20,1.60,-1.00)}, {0.1667,V(1.95,2.05,-0.10)}, {0.28,V(2.02,1.90,0.12)}, {0.46,V(1.80,0.62,-0.40)}, {0.66,V(1.55,0.45,-0.60)}, {BREAK_T,V(1.3,0.45,-0.6)} },
	D = { {0,V(-0.46,0.74,-0.48)}, {CROSS}, {0.10,V(0.45,0.72,-0.40)}, {0.1667,V(0.80,0.52,0.30)}, {0.28,V(0.80,0.36,0.46)}, {0.46,V(0.86,-0.20,-0.10)}, {0.66,V(0.74,-0.24,-0.50)}, {BREAK_T,V(0.62,-0.24,-0.72)} },
	keys = { dy = { {0,-0.44}, {CROSS,-0.46}, {0.1667,-0.34}, {0.30,-0.52}, {0.46,-0.88}, {0.66,-0.80}, {BREAK_T,-0.30} }, df = { {0,0}, {CROSS,0.02}, {0.1667,-0.34}, {0.32,-0.52}, {0.50,-0.40}, {0.66,-0.36}, {1.0,0} },
		px = { {0,-5}, {0.1667,6}, {0.46,-12}, {0.70,-10} }, py = { {0,0}, {CROSS,0}, {0.1667,-18}, {0.30,-20}, {0.60,-14} }, cx = { {0,-10}, {CROSS,-8}, {0.1667,16}, {0.28,14}, {0.46,-24}, {0.66,-22}, {BREAK_T,-8} }, cy = { {0,-6}, {CROSS,0}, {0.1667,-38}, {0.28,-40}, {0.50,-14}, {0.70,-14} }, cz = { {0,0}, {0.1667,-8}, {0.46,4}, {0.70,0} },
		hx = { {0,0}, {0.1333,12}, {0.28,8}, {0.46,-12}, {0.70,0} }, hz = { {0,0}, {0.1667,8}, {0.46,-6}, {0.70,0} }, LAx = { {0,-24}, {0.1667,62}, {0.28,56}, {0.50,10}, {0.70,16} }, LAz = { {0,-40}, {0.1667,-58}, {0.30,-60}, {0.50,-30} }, LE = { {0,58}, {0.1667,28}, {0.50,50} },
		Lf = { {0,0.72}, {0.30,0.72}, {0.44,0.34}, {0.78,0.34}, {0.98,0.56} }, Ly = { {0,ANKLE}, {0.30,ANKLE}, {0.37,ANKLE + 0.18}, {0.44,ANKLE}, {0.78,ANKLE}, {0.88,ANKLE + 0.12}, {0.98,ANKLE} }, Rf = { {0,-0.66}, {0.10,-0.66}, {0.24,-1.12}, {0.90,-1.12}, {1.08,-0.52} }, Ry = { {0,ANKLE}, {0.10,ANKLE}, {0.17,ANKLE + 0.22}, {0.24,ANKLE}, {0.90,ANKLE}, {0.99,ANKLE + 0.12}, {1.08,ANKLE} } } }

---------------------------------------------------------------- karambit
-- Reverse grip. The wrist stays straight: G = fist seen from the chest, A = where the blade leaves the fist (rolls the forearm).
-- Handle is the knife itself, turned around the finger in its ring: spin in degrees, whole turns end where they began.
local KNIFE_TIP = Vector3.new(0, -0.875, -0.348)
local knife = { tip = math.huge }
local function knifePose(b, at, axis, o)
	o = o or {}
	b.LA, b.LE = b.LA or { 0, 0, 0 }, b.LE or 0
	local free = not at
	b.RA, b.RE = if free then b.RA else { 0, 0, 0 }, if free then b.RE else 0
	local p = pose(b)
	p.Handle = CFrame.Angles(rad(o.spin or 0), 0, 0)
	if free then return p end      -- arms posed by angles
	local chest, fore = chestOf(p), nil
	local SHOULDER = V(1, 1.363, 0)
	local arm = at - SHOULDER
	local goal = chest * (SHOULDER + arm.Unit * math.clamp(arm.Magnitude, 0.85, 1.72))
	local wrist = goal
	for _ = 1, 8 do
		p.RightUpperArm, p.RightLowerArm, fore = solveArm(chest, 1, wrist, chest.Rotation * (o.pole or V(0.8, -1, 0.3)))
		local along = -fore.UpVector
		local now, want = (fore * GRIP.Rotation) * V(0, -1, 0), axis - along * axis:Dot(along)
		p.RightHand = fore:Inverse() * CFrame.fromAxisAngle(along, math.atan2(now:Cross(want):Dot(along), now:Dot(want))) * fore * R(o.bend or 0)
		wrist += goal - (world(p).RightHand * GRIP).Position
	end
	if o.left then
		local hold = o.left(goal, chest)
		wrist = hold
		for _ = 1, 5 do
			p.LeftUpperArm, p.LeftLowerArm, fore = solveArm(chest, -1, wrist, chest.Rotation * V(-0.8, -1, 0.2))
			wrist = hold - fore.UpVector * -0.28
		end
	end
	return p
end
local KG, KA = V(0.62, 1.02, -1.12), V(0.15, -1, 0.05)
local KL, KR = { x = -0.56, f = 0.52, y = ANKLE, pitch = 0, yaw = 4 }, { x = 0.66, f = -0.50, y = ANKLE, pitch = 0, yaw = -32 }

-- Ready: a fighter's guard, knees loose, knife hand by the chin, free hand out in front.
local function karIdle(t)
	local b, late = sway(t), sway(t, 0.8)
	return knifePose({
		dy = -0.36 + 0.022*sway(t, 0.2), dx = 0.04*sway(t, 0, 1), pelvis = { -6, -20, 0 }, chest = { -12 + 2*b, -12 - 1.5*sway(t, 0.4, 1), 0 }, chestY = 0.02*b,
		head = { 13 - 1.5*late, 30 + 2*sway(t, 0.9, 1), 0 }, LA = { 52 + 2.5*sway(t, 0.5), 0, 4 }, LE = 82 + 4*late, LW = 8, L = KL, R = KR,
	}, KG + V(0.02*sway(t, 1, 1), 0.035*late, 0), KA)
end
local function karCrouch(t)
	local b, late = sway(t), sway(t, 0.8)
	return knifePose({ dy = -0.96, pelvis = { -3, 0, 0 }, chest = { -16 + 2*b, -26 - 1.5*sway(t, 0.4, 1), 0 }, chestY = 0.02*b, head = { 14 - 1.5*late, 24 + 2*sway(t, 0.9, 1), 0 },
		LA = { 48 + 2.5*sway(t, 0.5), 0, 2 }, LE = 74 + 4*late, LW = 8, L = { x = -0.60, f = 0.62, y = ANKLE, pitch = 0, yaw = 10 }, R = { x = 0.62, f = -0.6, y = 0.6, pitch = -46, yaw = -8 },
	}, KG + V(0.05, 0.035*late - 0.1, 0.05), KA)
end
-- Walk: the guard stays up, knife hand by the chin
local karWalk = walk(-12, -26, function(b, p, heave, beat)
	b.LA, b.LE, b.LW = { 46 - 10*beat, 0, 4 }, 82 - 6*heave, 8
	return knifePose(b, KG + V(0.05*beat, 0.07*heave, 0.04*beat), KA)
end)
-- Run: Run's own pumping arms, bent lower, with the claw hanging from the fist.
local karRun = with(run, { lean = { -22, -18, 28 }, hipYaw = 10, chestYaw = 16, jolt = 5,
	hold = function(b, p)
		b.RA[3] += 6
		return knifePose(b)
	end })

-- Cuts: short and quick. The body snaps, the hand travels little and comes straight back to the guard.
local function karCut(T, back, keys, G, A, spin, pole)
	local c = channels(keys) G, A = path(G), path(A)
	local turn = spin and curve(spin)
	return function(t)
		local v = {} for n, f in c do v[n] = f(t) end
		local p = knifePose({ dy = v.dy, df = v.df, pelvis = { v.px, v.py, 0 }, chest = { v.cx, v.cy, v.cz }, head = { -(v.px + v.cx)*0.72, -(v.py + v.cy)*0.88, 0 }, LA = { v.LAx, 0, v.LAz }, LE = v.LE, LW = 8,
			L = { x = -0.56, f = v.Lf, y = v.Ly, pitch = 0, yaw = 4 }, R = { x = 0.66, f = -0.50, y = ANKLE + 0.16*v.Rh, pitch = -28*v.Rh, yaw = -32 + 14*v.Rh } }, G(t), A(t), { spin = turn and turn(t), pole = pole })
		local rest = karIdle(0)
		if turn then rest.Handle = p.Handle end
		return lerpPose(p, rest, ease((t - back) / (T - back)))
	end
end
local CUT_T = 14/30
local IN = { Lf = { {0,0.52}, {0.0333,0.58}, {0.10,0.84}, {0.30,0.84}, {0.42,0.52} }, Ly = { {0,0.25}, {0.05,0.38}, {0.10,0.25}, {0.30,0.25}, {0.36,0.33}, {0.42,0.25} } }
local ON = { Lf = { {0,0.84}, {0.30,0.84}, {0.42,0.52} }, Ly = { {0,0.25}, {0.30,0.25}, {0.36,0.33}, {0.42,0.25} } }
-- 1: a hook from outside, across the throat
local karSlash1 = karCut(CUT_T, 0.28, { Lf = IN.Lf, Ly = IN.Ly, dy = { {0,-0.38}, {0.05,-0.40}, {0.1333,-0.56}, {0.28,-0.54} }, df = { {0,0}, {0.05,-0.05}, {0.1333,0.20}, {0.28,0.17}, {CUT_T,0} }, Rh = { {0,0}, {0.06,0}, {0.1333,1}, {0.28,0.9}, {0.42,0} },
	px = { {0,-6}, {0.1333,-10}, {0.28,-9} }, py = { {0,-24}, {0.05,-34}, {0.10,-4}, {0.1667,16}, {0.28,14} }, cx = { {0,-8}, {0.05,-5}, {0.1333,-16}, {0.28,-15} }, cy = { {0,-24}, {0.05,-40}, {0.10,8}, {0.1667,40}, {0.28,37} }, cz = { {0,0}, {0.05,-6}, {0.1667,7}, {0.28,6} },
	LAx = { {0,56}, {0.05,68}, {0.1333,30}, {0.28,28} }, LAz = { {0,4}, {0.1333,-20}, {0.28,-18} }, LE = { {0,80}, {0.05,64}, {0.1333,112}, {0.28,110} } },
	{ {0, V(1.45,1.45,-0.80)}, {0.05, V(1.95,1.55,-0.55)}, {0.0833, V(1.65,1.55,-1.15)}, {0.1167, V(0.75,1.45,-1.55)}, {0.1667, V(-0.35,1.15,-1.05)}, {0.28, V(-0.40,1.08,-0.98)}, {CUT_T, KG} },
	{ {0, V(0.5,-0.85,0.1)}, {0.05, V(0.6,-0.8,0.1)}, {0.1167, V(0.2,-0.95,-0.2)}, {0.1667, V(-0.25,-0.95,-0.1)}, {0.28, V(-0.2,-0.95,0)}, {CUT_T, KA} })
-- 2: straight back the other way, elbow leading, claw outward
local karSlash2 = karCut(CUT_T, 0.28, { Lf = ON.Lf, Ly = ON.Ly, dy = { {0,-0.54}, {0.05,-0.58}, {0.1333,-0.48}, {0.28,-0.46} }, df = { {0,0.17}, {0.1333,0.20}, {0.28,0.17}, {CUT_T,0} }, Rh = { {0,0.9}, {0.08,0.4}, {0.1333,0}, {0.42,0} },
	px = { {0,-9}, {0.1333,-7}, {0.28,-7} }, py = { {0,14}, {0.05,19}, {0.10,-2}, {0.1667,-26}, {0.28,-24} }, cx = { {0,-15}, {0.05,-17}, {0.1333,-8}, {0.28,-9} }, cy = { {0,37}, {0.05,46}, {0.10,6}, {0.1667,-36}, {0.28,-33} }, cz = { {0,6}, {0.05,8}, {0.1667,-6}, {0.28,-5} },
	LAx = { {0,28}, {0.05,22}, {0.1333,58}, {0.28,56} }, LAz = { {0,-18}, {0.1333,-10}, {0.28,-8} }, LE = { {0,110}, {0.1333,70}, {0.28,74} } },
	{ {0, V(-0.40,1.10,-0.98)}, {0.05, V(-0.50,1.25,-0.80)}, {0.0833, V(0.20,1.35,-1.50)}, {0.1167, V(1.20,1.45,-1.65)}, {0.1667, V(2.35,1.50,-0.80)}, {0.28, V(2.30,1.45,-0.72)}, {CUT_T, KG} },
	{ {0, V(-0.2,-0.95,0)}, {0.05, V(0.3,-0.9,0)}, {0.10, V(0.95,-0.3,0)}, {0.1667, V(0.6,-0.6,0.6)}, {0.28, V(0.5,-0.7,0.5)}, {CUT_T, KA} })
-- 3: ripped upward from the hip, the knife spinning once around the finger on the way back
local RIP_T = 19/30
local karSlash3 = karCut(RIP_T, 0.36, { Lf = { {0,0.84}, {0.10,0.84}, {0.40,0.84}, {0.56,0.52} }, Ly = { {0,0.25}, {0.40,0.25}, {0.48,0.35}, {0.56,0.25} }, dy = { {0,-0.58}, {0.06,-0.74}, {0.1667,-0.10}, {0.34,-0.14}, {RIP_T,-0.36} }, df = { {0,0.1}, {0.06,0}, {0.1667,0.24}, {0.34,0.20}, {RIP_T,0} }, Rh = { {0,0}, {0.08,0.2}, {0.1667,1}, {0.36,0.9}, {0.54,0} },
	px = { {0,-12}, {0.06,-18}, {0.1667,4}, {0.34,3} }, py = { {0,-6}, {0.06,-14}, {0.1667,14}, {0.34,12} }, cx = { {0,-20}, {0.06,-32}, {0.1667,14}, {0.34,11} }, cy = { {0,-6}, {0.06,-22}, {0.1667,18}, {0.34,14} }, cz = { {0,-4}, {0.06,-10}, {0.1667,8}, {0.34,6} },
	LAx = { {0,50}, {0.06,64}, {0.1667,-26}, {0.34,-20} }, LAz = { {0,-6}, {0.1667,-24}, {0.34,-22} }, LE = { {0,80}, {0.1667,64}, {0.34,68} } },
	{ {0, V(1.15,0.70,-0.80)}, {0.06, V(1.30,0.22,-0.30)}, {0.10, V(0.90,0.55,-1.45)}, {0.1333, V(0.75,1.60,-1.65)}, {0.1833, V(0.85,2.70,-0.85)}, {0.34, V(0.90,2.62,-0.85)}, {RIP_T, KG} },
	{ {0, V(0.5,-0.6,0.6)}, {0.06, V(0.5,-0.1,0.85)}, {0.1333, V(0.1,-0.6,-0.8)}, {0.1833, V(0.1,0.1,-1)}, {0.34, V(0.1,0.1,-1)}, {RIP_T, KA} }, { {0,0}, {0.18,0}, {0.50,-360}, {RIP_T,-360} })
-- Stab: over the head and straight down, the blow this grip is made for
local STAB_T = 21/30
local karStab = karCut(STAB_T, 0.42, { Lf = { {0,0.52}, {0.06,0.50}, {0.1667,1.08}, {0.46,1.08}, {0.62,0.52} }, Ly = { {0,0.25}, {0.09,0.48}, {0.1667,0.25}, {0.46,0.25}, {0.54,0.38}, {0.62,0.25} }, dy = { {0,-0.30}, {0.0833,-0.14}, {0.20,-0.66}, {0.42,-0.63}, {STAB_T,-0.36} }, df = { {0,0}, {0.0833,-0.08}, {0.20,0.36}, {0.42,0.32}, {STAB_T,0} }, Rh = { {0,0}, {0.08,0.3}, {0.20,1}, {0.44,1}, {0.62,0} },
	px = { {0,-4}, {0.0833,4}, {0.20,-14}, {0.42,-13} }, py = { {0,-22}, {0.0833,-30}, {0.20,10}, {0.42,9} }, cx = { {0,0}, {0.0833,14}, {0.20,-26}, {0.42,-24} }, cy = { {0,-22}, {0.0833,-32}, {0.20,24}, {0.42,22} }, cz = { {0,-2}, {0.0833,-8}, {0.20,8}, {0.42,7} },
	LAx = { {0,70}, {0.0833,92}, {0.20,-30}, {0.42,-26} }, LAz = { {0,0}, {0.0833,-4}, {0.20,-30}, {0.42,-28} }, LE = { {0,60}, {0.0833,30}, {0.20,70}, {0.42,72} } },
	{ {0, V(1.15,2.10,-0.75)}, {0.0833, V(1.25,2.85,0.10)}, {0.1333, V(0.95,2.40,-1.25)}, {0.1667, V(0.75,1.85,-1.70)}, {0.20, V(0.50,1.42,-1.72)}, {0.42, V(0.50,1.38,-1.68)}, {STAB_T, KG} },
	{ {0, V(0.1,-0.4,-0.9)}, {0.0833, V(0,0.3,-1)}, {0.1333, V(0,-0.4,-0.9)}, {0.20, V(0.1,-1,-0.1)}, {0.42, V(0.1,-1,-0.1)}, {STAB_T, KA} })

-- Draw: from the back of the belt, one turn around the finger, caught in the guard
local DRAW_T = 15/30
local drawG, drawA = path { {0, V(1.38,-0.08,0.48)}, {0.05, V(1.45,-0.08,0.42)}, {0.10, V(1.72,0.22,-0.35)}, {0.16, V(1.55,0.72,-0.98)}, {0.27, V(0.80,1.14,-1.32)}, {DRAW_T, KG} }, path { {0, V(0.45,-0.85,-0.2)}, {0.05, V(0.45,-0.85,-0.2)}, {0.18, V(0.45,-0.88,0)}, {DRAW_T, KA} }
local drawSpin, drawIn = curve { {0,0}, {0.07,0}, {0.31,-360}, {DRAW_T,-360} }, channels { cx = { {0,-13}, {0.05,-17}, {0.18,-3}, {0.32,-16}, {DRAW_T,-12} }, cy = { {0,-38}, {0.05,-42}, {0.20,-2}, {DRAW_T,-12} }, hx = { {0,6}, {0.18,-4}, {DRAW_T,13} }, hy = { {0,40}, {0.05,42}, {0.22,12}, {DRAW_T,22} }, dy = { {0,-0.52}, {0.05,-0.62}, {0.18,-0.28}, {0.32,-0.54}, {DRAW_T,-0.40} } }
local function karOut(t)
	local v = {} for n, f in drawIn do v[n] = f(t) end
	return knifePose({ dy = v.dy, pelvis = { -6, -20, 0 }, chest = { v.cx, v.cy, 0 }, head = { v.hx, v.hy, 0 }, LA = { 52, 0, 4 }, LE = 82, LW = 8, L = KL, R = KR }, drawG(t), drawA(t), { spin = drawSpin(t) })
end
local function karDraw(t)
	local p = karOut(t)
	if t > 0.05 and t < 0.20 then      -- solved, the wrist flips over on the way
		local low, high, k = karOut(0.05), karOut(0.20), (t - 0.05) / 0.15
		for _, n in { "RightUpperArm", "RightLowerArm", "RightHand" } do p[n] = low[n]:Lerp(high[n], k*k*(3 - 2*k)) end
	end
	local rest = karIdle(0) rest.Handle = p.Handle
	return lerpPose(p, rest, ease((t - 0.34) / (DRAW_T - 0.34)))
end
-- Spin: held up to look at, two quick turns forward, a beat, one turn back, caught
local SPIN_T = 60/30
local flourish, spinIn = curve { {0,0}, {0.30,0}, {0.86,-720}, {1.06,-720}, {1.42,-360}, {SPIN_T,-360} }, channels {
	k = { {0,0}, {0.28,1}, {1.50,1}, {SPIN_T,0} }, y = { {0,0}, {0.30,0.05}, {0.45,-0.03}, {0.60,0.03}, {0.75,-0.03}, {0.92,0.10}, {1.08,0}, {1.24,0.06}, {1.46,-0.10}, {1.60,0}, {SPIN_T,0} }, roll = { {0,0}, {0.92,0}, {1.10,1}, {1.36,1}, {1.6,0} } }
local function karSpin(t)
	local k, y, r = spinIn.k(t), spinIn.y(t), spinIn.roll(t)
	local p = knifePose({ dy = -0.24, dx = 0.05, pelvis = { -3, -12, 1.5 }, chest = { -4 - 10*y, -6, -2 }, head = { -8 - 20*y, 4 - 6*r, -6 }, LA = { -4, 0, -10 }, LE = 26, LW = 4, L = KL, R = KR },
		V(0.92 + 0.12*r, 1.05 + y, -1.28), V(0.55 - 0.5*r, -0.85, 0), { spin = flourish(t), pole = V(0.5, -1, 0.2) })
	local rest = karIdle(0) rest.Handle = p.Handle
	return lerpPose(rest, p, ease(k))
end
-- Guard: forearm upright in front of the face, claw outward, free hand behind the wrist
local function karGuard(t)
	local b = sway(t)
	return knifePose({ dy = -0.48 + 0.012*sway(t, 0.2), pelvis = { -5, -8, 0 }, chest = { -13 + 1.4*b, -2, 0 }, chestY = 0.012*b, head = { 14 - b, 8, 0 }, L = { x = -0.58, f = 0.62, y = ANKLE, pitch = 0, yaw = 6 }, R = { x = 0.68, f = -0.56, y = ANKLE, pitch = 0, yaw = -32 } },
		V(0.30, 1.75 + 0.01*b, -1.32), V(0.15, -0.1, -1), { pole = V(0.5, -1, -0.5), left = function(_, chest) return chest * V(-0.05, 1.22, -1.05) end })
end

-- Moving: the bodies of Slide, Dash, Roll and DiveRoll with the knife hand on its own path
local function karAction(base, ch, G, A, spin)
	local all = table.clone(base.ch) for k, v in ch do all[k] = v end
	G, A = path(G), path(A)
	local turn = spin and curve(spin)
	return with(base, { ch = all, rest = karIdle(0), hold = function(b, t) return knifePose(b, G(t), A(t), { spin = turn and turn(t) }) end })
end
-- Slide: one hand on the floor, fist tucked in at the chest, claw ahead
local karSlide = karAction(slide, {}, { {0, V(1.1,0.65,-0.9)}, {0.24, CHEST}, {0.76, CHEST}, {0.92, V(1.05,0.8,-1.05)}, {1.2, KG} }, { {0, KA}, {0.24, V(0.7,-0.7,-0.1)}, {0.76, V(0.7,-0.7,-0.1)}, {1.0, KA}, {1.2, KA} })
-- Dash: low, knife arm swept back, free arm across the chest, then a cut through the brake
local karDash = karAction(dash, { cy = { {0,-12}, {0.10,-30}, {0.19,-22}, {0.27,-22}, {0.38,20}, {0.5,14}, {0.8,-12} }, hy = { {0,30}, {0.10,26}, {0.19,24}, {0.27,24}, {0.4,-14}, {0.7,30} },
	LAx = { {0,52}, {0.09,60}, {0.17,74}, {0.26,72}, {0.37,20}, {0.48,26}, {0.8,52} }, LAz = { {0,4}, {0.17,10}, {0.37,-34}, {0.48,-28}, {0.8,4} }, LE = { {0,82}, {0.09,96}, {0.18,104}, {0.27,100}, {0.38,60}, {0.5,66}, {0.8,82} } },
	{ {0, V(0.9,0.8,-0.9)}, {0.09, V(1.45,0.05,0.35)}, {0.17, V(1.40,-0.05,0.55)}, {0.26, V(1.45,0.0,0.50)}, {0.31, V(2.2,1.0,-0.6)}, {0.35, V(1.2,1.1,-1.5)}, {0.41, V(-0.1,0.8,-1.2)}, {0.50, V(-0.1,0.8,-1.15)}, {0.8, KG} },
	{ {0, KA}, {0.09, V(0.2,-1,0)}, {0.26, V(0.2,-1,0)}, {0.31, V(0.7,-0.7,0)}, {0.41, V(-0.2,-0.95,0)}, {0.8, KA} })
-- Dive: the knife fist tucked beside the ribs, claw turned outward, away from the body
local karDive = karAction(dive, { cy = { {0,-14}, {0.12,-18}, {0.30,-20}, {0.46,-6}, {0.62,10}, {0.86,8}, {1.1,-8} }, hy = { {0,28}, {0.12,18}, {0.30,16}, {0.46,4}, {0.62,0}, {1.0,0}, {1.2,28} },
	LE = { {0,60}, {0.12,46}, {0.24,14}, {0.38,20}, {0.45,62}, {0.52,96}, {0.61,112}, {0.90,92}, {1.03,62}, {40/30,82} } },
	{ {0, V(0.9,0.8,-0.9)}, {0.05, V(1.5,0.5,-0.6)}, {0.12, V(1.4,0.10,0.45)}, {0.24, V(1.4,-0.05,0.45)}, {0.38, V(1.4,-0.05,0.30)}, {0.48, V(1.70,0.25,-0.20)}, {0.58, V(1.75,0.65,-0.75)}, {0.68, V(1.35,0.75,-0.85)}, {0.94, V(1.35,0.75,-0.85)}, {1.08, V(1.1,0.8,-1.0)}, {40/30, KG} },
	{ {0, KA}, {0.12, V(0.6,-0.8,0)}, {0.24, V(0.95,-0.3,0)}, {0.40, V(0.95,-0.3,0)}, {0.60, V(0.95,0,0)}, {0.94, V(0.95,-0.1,0)}, {1.12, KA}, {40/30, KA} })

-- Jump: knife drawn back on the way up, raised to strike on the way down, landing low on one hand
local KLAND_T = 18/30
local function karRise(t)
	local w = sin(2*pi*t/AIR_T)
	return knifePose({ dy = 0, pelvis = { -14, -14, 0 }, chest = { -10 + w, -20, 0 }, head = { 20, 30, 0 }, LA = { 92 + 3*w, 0, -8 }, LE = 50, LW = 8,
		L = { x = -0.54, f = 0.56, y = 1.40 + 0.03*w, pitch = -14, yaw = 4 }, R = { x = 0.58, f = -0.70, y = 0.50, pitch = -66, yaw = -8 } }, V(1.55, 0.15, 0.55), V(0.2, -1, 0.2))
end
local function karFall(t)
	local w = sin(2*pi*t/AIR_T)
	return knifePose({ dy = 0, pelvis = { 2, -20, 0 }, chest = { 8 + w, -28, -4 }, head = { -14, 42, 0 }, LA = { 72 + 3*w, 0, -14 - 3*w }, LE = 36, LW = 10,
		L = { x = -0.58, f = 0.56, y = 0.86 + 0.04*w, pitch = 4, yaw = 6 }, R = { x = 0.62, f = -0.40, y = 1.12 - 0.04*w, pitch = -48, yaw = -14 } }, V(1.35, 2.75, -0.05), V(0, 0.1, -1))
end
local kl = channels { dy = { {0,-0.2}, {0.10,-1.20}, {0.24,-1.16}, {KLAND_T,-0.36} }, px = { {0,0}, {0.10,-30}, {0.24,-28}, {KLAND_T,-6} }, cx = { {0,4}, {0.10,-34}, {0.24,-31}, {KLAND_T,-12} }, cy = { {0,-26}, {0.10,-30}, {0.24,-28}, {KLAND_T,-12} },
	hx = { {0,-6}, {0.10,48}, {0.24,46}, {KLAND_T,13} }, hy = { {0,40}, {0.10,26}, {KLAND_T,30} }, LAx = { {0,70}, {0.10,62}, {0.24,58}, {KLAND_T,52} }, LAz = { {0,-14}, {0.10,-6}, {KLAND_T,4} }, LE = { {0,36}, {0.10,6}, {0.24,10}, {KLAND_T,82} } }
local klG, klA = path { {0, V(1.40,2.5,-0.6)}, {0.05, V(1.95,1.6,-0.6)}, {0.11, V(2.05,0.7,0.75)}, {0.24, V(2.05,0.75,0.72)}, {0.42, V(1.4,0.8,-0.8)}, {KLAND_T, KG} }, path { {0, V(0,0,-1)}, {0.06, V(0.5,-0.8,0)}, {0.11, V(0.2,-0.9,0.4)}, {0.24, V(0.2,-0.9,0.4)}, {KLAND_T, KA} }
local function karLand(t)
	local v = {} for n, f in kl do v[n] = f(t) end
	local p = knifePose({ dy = v.dy, pelvis = { v.px, -16, 0 }, chest = { v.cx, v.cy, 0 }, head = { v.hx, v.hy, 0 }, LA = { v.LAx, 0, v.LAz }, LE = v.LE, L = { x = -0.58, f = 0.70, y = ANKLE, pitch = 0, yaw = 8 }, R = { x = 0.72, f = -0.50, y = ANKLE, pitch = 0, yaw = -32 } }, klG(t), klA(t))
	return lerpPose(p, karIdle(0), ease((t - 0.28) / (KLAND_T - 0.28)))
end
local KJUMP_T = COIL + FLY + KLAND_T
local function karJump(t, from, axis)
	local t1 = t - COIL
	if t1 >= FLY - 1e-6 then return karLand(t1 - FLY) end
	local coil = knifePose({ dy = -1.0, pelvis = { -20, -16, 0 }, chest = { -24, -22, 0 }, head = { 32, 32, 0 }, LA = { -30, 0, -14 }, LE = 50, L = KL, R = KR }, from or V(1.75, 0.2, -0.15), axis or V(0.4, -1, 0.1))
	if t1 <= 0 then return lerpPose(karIdle(0), coil, ease(t / COIL)) end
	local u = t1 / FLY
	local p = lerpPose(lerpPose(coil, karRise(t1), ease(u / 0.22)), karFall(t1), ease((u - 0.28) / 0.44))
	p = lerpPose(p, karLand(0), ease((u - 0.84) / 0.16))
	p.LowerTorso += V(0, HOP * 4*u*(1 - u), 0)
	return p
end

---------------------------------------------------------------- katana, axe, blunt
-- One kit for the heavier weapons. G = right fist seen from the chest, D = where the weapon points, E = where its edge faces
-- (both in the body's frame, -Z ahead). hold = how far down the handle the left hand sits (negative = up the blade).
local HEFT, heft = {}, { miss = 0, left = 0 }
do
	local EDGE, WRIST = V(0, -0.643, -0.766), rad(72)
	local function frame(d, e) return CFrame.fromMatrix(Vector3.zero, d:Cross(-e), d, -e) end
	local HAND = (GRIP.Rotation * frame(BLADE.Unit, EDGE)):Inverse()
	local function heftPose(b, at, d, e, hold, give)   -- give: how far the wrist may bend, degrees
		b.LA, b.LE, b.RA, b.RE = b.LA or { 0, 0, 0 }, b.LE or 0, { 0, 0, 0 }, 0
		local p = if b.on then table.clone(b.on) else pose(b)      -- on: a body that is already posed
		local chest, SHOULDER, fore = chestOf(p), V(1, 1.363, 0), nil
		local arm = at - SHOULDER
		local goal = chest * (SHOULDER + arm.Unit * math.clamp(arm.Magnitude, 1.0, 1.66))
		local wrist = goal
		d = d.Unit
		for _ = 1, 8 do
			p.RightUpperArm, p.RightLowerArm, fore = solveArm(chest, 1, wrist, chest.Rotation * V(0.9, -1, 0.35))
			-- the edge goes where it is asked to, as far as the wrist can follow
			local f = -fore.UpVector
			local own = f - d * f:Dot(d)
			if own.Magnitude < 1e-3 then own = fore.LookVector - d * fore.LookVector:Dot(d) end
			own = own.Unit
			local a = 0
			if e then a = math.atan2(own:Cross(e):Dot(d), own:Dot(e)) end
			local b1, b2 = math.acos(math.clamp(f:Dot(d), -1, 1)), math.acos(0.643)
			local s = sin(b1) * sin(b2)
			local most = if s < 1e-3 then pi else math.acos(math.clamp((cos(if give then rad(give) else WRIST) - cos(b1)*cos(b2)) / s, -1, 1))
			own = CFrame.fromAxisAngle(d, math.clamp(a, -most, most)) * own
			p.RightHand = fore:Inverse() * (frame(d, own) * HAND)
			local off = goal - (world(p).RightHand * GRIP).Position
			heft.miss = if off.Magnitude < 0.03 then heft.miss else off.Magnitude
			wrist += off
		end
		if hold then
			local palm = goal - d*hold
			local to = palm
			for _ = 1, 5 do
				p.LeftUpperArm, p.LeftLowerArm, fore = solveArm(chest, -1, to, chest.Rotation * V(-0.8, -1, 0.2))
				to = palm - fore.UpVector * -0.28
			end
			p.LeftHand = CFrame.identity
			heft.left = math.max(heft.left, (to - chest * V(-1, 1.363, 0)).Magnitude - 1.62)
		end
		return p
	end
	-- Edge keys for a swing: between hit[1] and hit[2] the edge faces the way the weapon turns; before and after it keeps that side.
	local function edges(D, hit, last)
		local out, first, final = {}, nil, nil
		local function turnTo(i, j) return D[j][2].Unit - D[i][2].Unit end
		for i, k in D do
			if math.abs(k[1] - hit[1]) < 1e-4 then first = turnTo(i, i + 1) end
			if math.abs(k[1] - hit[2]) < 1e-4 then final = turnTo(i - 1, i) end
		end
		assert(first and final, "hit window is not on the keys")
		for i, k in D do
			local e = if k[1] < hit[1] - 1e-4 then first elseif k[1] > hit[2] - 1e-4 then final else turnTo(i, i + 1)
			local d = k[2].Unit
			e -= d * e:Dot(d)
			out[i] = { k[1], if i == #D then last else e.Unit }
		end
		return out
	end
	local function always(keys, v) if #keys == 0 then return function() return v end end return path(keys) end

	local BASE = { dy = -0.4, dx = 0, df = 0, px = -6, py = 0, pz = 0, cx = -8, cy = 0, cz = 0, LAx = 30, LAz = -20, LE = 60, F = 0.56, Fy = ANKLE, Bh = 0 }
	-- s = which foot leads: -1 left, 1 right
	local function feet(b, s, F, Fy, Bh)
		local lead = { x = s*0.56, f = F or 0.56, y = Fy or ANKLE, pitch = 0, yaw = -s*6 }
		local back = { x = -s*0.68, f = -0.52, y = ANKLE + 0.18*(Bh or 0), pitch = -30*(Bh or 0), yaw = s*(34 - 14*(Bh or 0)) }
		b.L, b.R = if s < 0 then lead else back, if s < 0 then back else lead
		return b
	end
	local function onHandle(p, hold, count)      -- the left hand back on the handle, wherever the right one has taken it
		local chest, g, fore = chestOf(p), world(p).RightHand * GRIP, nil
		local palm = g.Position - g.Rotation * BLADE.Unit * hold
		local to = palm
		for _ = 1, 5 do
			p.LeftUpperArm, p.LeftLowerArm, fore = solveArm(chest, -1, to, chest.Rotation * V(-0.8, -1, 0.2))
			to = palm - fore.UpVector * -0.28
		end
		p.LeftHand = CFrame.identity
		if count then heft.left = math.max(heft.left, (to - chest * V(-1, 1.363, 0)).Magnitude - 1.62) end
		return p
	end
	local function strike(w, T, back, keys, G, D, hit, o)
		o = o or {}
		local c = channels(keys)
		local E = if o.free then function() return nil end else path(o.E or edges(D, hit, w.E))      -- free: the wrist decides where the edge goes
		G, D = path(G), path(D)
		local spin = o.turn and curve(o.turn)
		local grab = o.grab and curve(o.grab)      -- 0..1: the left hand comes onto the handle, or lets go of it
		local regrip = o.regrip and curve(o.regrip)      -- the left hand sliding along the shaft: its hold over time
		local twirl, about = o.twirl and curve(o.twirl.deg), nil      -- the weapon turned in the fingers around one line
		local function at(t)
			local v = table.clone(BASE) for n, f in c do v[n] = f(t) end
			local p = heftPose(feet({ dy = v.dy, dx = v.dx, df = v.df, pelvis = { v.px, v.py, v.pz }, chest = { v.cx, v.cy, v.cz }, head = { -(v.px + v.cx)*0.72, -(v.py + v.cy)*0.85, 0 },
				LA = { v.LAx, 0, v.LAz }, LE = v.LE, LW = 6 }, w.s, v.F, v.Fy, v.Bh), G(t), D(t), E(t), if grab then nil elseif regrip then regrip(t) else o.hold, o.give)
			local k = if grab then grab(t) else 0
			if k > 0.001 then
				local on = onHandle(table.clone(p), if regrip then regrip(t) else o.hold, k > 0.98)
				for _, n in { "LeftUpperArm", "LeftLowerArm", "LeftHand" } do p[n] = p[n]:Lerp(on[n], k) end
			end
			return p
		end
		return function(t)
			local p = at(t)
			if o.keep and t > back then      -- the sword arm stays as the cut left it, and only the blend brings it home: the edge would flip over on the way
				local held = at(back) p.RightUpperArm, p.RightLowerArm, p.RightHand = held.RightUpperArm, held.RightLowerArm, held.RightHand
			end
			p = lerpPose(p, w.idle(0), ease((t - back) / (T - back)))
			if o.keep and o.hold and t > back and w.hold then p = onHandle(p, o.hold) end
			if regrip and t > back then
				local k, on = if grab then grab(t) else 1, nil
				on = onHandle(table.clone(p), regrip(t), k > 0.98) p = table.clone(p)
				for _, n in { "LeftUpperArm", "LeftLowerArm", "LeftHand" } do p[n] = p[n]:Lerp(on[n], k) end
			end
			if w.settle and t > T - w.settle then      -- the end of a move is the stance itself
				local home, k = w.idle(0), ease((t - T + w.settle) / w.settle)
				p = table.clone(p) for n, q in home do if typeof(q) == "CFrame" and typeof(p[n]) == "CFrame" then p[n] = p[n]:Lerp(q, k) end end
			end
			if twirl then
				if not about then about = (world(at(o.twirl.at)).RightHand * GRIP):VectorToObjectSpace(o.twirl.axis.Unit) end
				p.Handle = CFrame.fromAxisAngle(about, rad(twirl(t)))
			end
			if spin then p.LowerTorso = CFrame.Angles(0, rad(spin(t)), 0) * p.LowerTorso end      -- the whole figure pivots, feet too
			return p
		end
	end
	local function act(w, base, ch, G, D, o)
		o = o or {}
		local all = table.clone(base.ch) for k, v in ch do all[k] = v end
		local E = o.hit and path(edges(D, o.hit, w.E))
		G, D = path(G), path(D)
		return action(with(base, { ch = all, rest = w.idle(0), hold = function(b, t)
			return heftPose(b, G(t), D(t), E and E(t))
		end }))
	end

	-- Slide and dive with the right hand at the middle of a long shaft: the weapon runs through the fist on the way in and back on the way
	-- out. mid: how far up the shaft; h: { G, D, E } for as long as he is down; into, from, to: when the hand is there and when it goes home.
	local function midway(w, base, ch, h, into, from, to)
		local all = table.clone(base.ch) for k, v in ch do all[k] = v end
		local fn = action(with(base, { ch = all, rest = w.idle(0), hold = function(b) return heftPose(b, h[1], h[2], h[3]) end }))
		return function(t)
			local p, home = fn(t), w.idle(0)
			local k = math.clamp(if t < from then t/into else (to - t)/(to - from), 0, 1) k = k*k*(3 - 2*k)
			for _, n in { "RightUpperArm", "RightLowerArm", "RightHand" } do p[n] = home[n]:Lerp(p[n], k) end
			p.Handle = CFrame.new(-BLADE.Unit * w.mid * k)
			return p
		end
	end
	local function lifted(keys, up)
		if not up then return keys end
		local out = {} for i, k in keys do out[i] = { k[1], if i == #keys then k[2] else k[2] + up } end return out
	end
	local function kit(w)
		local s, n = w.s, w.name
		local y0 = if s < 0 then -18 else 10
		w.idle = w.stand or function(t)
			local b, late = sway(t), sway(t, 0.8)
			return heftPose(feet({ dy = w.dy + 0.02*sway(t, 0.2), dx = 0.03*sway(t, 0, 1), pelvis = { -5, y0, 0 }, chest = { w.cx + 2*b, w.cy - 1.2*sway(t, 0.4, 1), 0 }, chestY = 0.02*b,
				head = { -(w.cx - 5)*0.75 - 1.5*late, -(y0 + w.cy)*0.95 + 2*sway(t, 0.9, 1), 0 }, LA = { w.LA[1] + 2.5*sway(t, 0.5), 0, w.LA[2] }, LE = w.LA[3] + 4*late, LW = 8 }, s),
				w.G + V(0, 0.03*late, 0), w.D + V(0.012*sway(t, 1, 1), 0.02*sway(t, 1.2), 0), w.E, w.hold)
		end
		-- Walk: the standing hold, chest a little squarer, the weapon's weight a beat behind the steps
		local walkFn = w.walk or walk(w.cx, (y0 + w.cy)*0.8, function(b, p, heave, beat)
			b.LA, b.LE, b.LW = { w.LA[1], 0, w.LA[2] }, w.LA[3], 8
			local late = -cos(4*pi*(p - 0.21))      -- the head of the weapon follows the hands
			return heftPose(b, w.G + V(0.04*beat, 0.07*heave, 0), w.D + V(0.04*cos(2*pi*(p - 0.12)), 0.03*late, 0.012*late), w.E, w.hold)
		end)
		local function crouch(t)
			local b, late = sway(t), sway(t, 0.8)
			local cy = if s < 0 then -26 else 4
			return heftPose({ dy = -0.96, pelvis = { -3, 0, 0 }, chest = { -14 + 2*b, cy - 1.2*sway(t, 0.4, 1), 0 }, chestY = 0.02*b, head = { 13 - 1.5*late, -cy*0.92 + 2*sway(t, 0.9, 1), 0 },
				LA = { w.LA[1] + 2.5*sway(t, 0.5), 0, w.LA[2] }, LE = w.LA[3] + 4*late, LW = 8,
				L = { x = -0.60, f = 0.62, y = ANKLE, pitch = 0, yaw = 10 }, R = { x = 0.62, f = -0.6, y = 0.6, pitch = -46, yaw = -8 } }, w.G + V(0, 0.03*late, 0), w.low or w.D, w.E, w.hold)      -- low: where a long weapon points when he crouches
		end
		local function guard(t, kick)
			local g, b = w.guard, sway(t)
			return heftPose(feet({ dy = -0.48 + 0.012*sway(t, 0.2) - 0.14*kick, df = -0.12*kick, pelvis = { -5 + 3*kick, y0*0.5, 0 }, chest = { -10 + 1.4*b + 12*kick, g.cy - 5*kick, 0 }, chestY = 0.012*b, head = { 12 - b - 9*kick, -(y0*0.5 + g.cy)*0.95, 0 } }, s, 0.64),
				g.G + V(0, 0.01*b, 0.30*kick), g.D + V(0, 0.08*kick, 0.10*kick), g.E, g.hold)
		end
		-- Jump: gathered on the way up, raised on the way down, settling low in front
		local j, LT = w.jump, 17/30
		local function rise(t)
			local q = sin(2*pi*t/AIR_T)
			return heftPose({ dy = 0, pelvis = { -12, -10, 0 }, chest = { -8 + q, -10, 0 }, head = { 16, 18, 0 }, LA = { 100 + 3*q, 0, -16 }, LE = 34, LW = 8,
				L = { x = -0.54, f = 0.56, y = 1.38 + 0.03*q, pitch = -14, yaw = 4 }, R = { x = 0.58, f = -0.72, y = 0.46, pitch = -66, yaw = -8 } }, j.rise[1], j.rise[2], j.rise[3], w.hold)
		end
		local function fall(t)
			local q = sin(2*pi*t/AIR_T)
			return heftPose({ dy = 0, pelvis = { 4, -10, 0 }, chest = { 10 + q, -14, 0 }, head = { -16, 22, 0 }, LA = { 60 + 3*q, 0, -42 - 3*q }, LE = 30, LW = 10,
				L = { x = -0.58, f = 0.60, y = 0.76 + 0.04*q, pitch = 6, yaw = 6 }, R = { x = 0.62, f = -0.36, y = 1.04 - 0.04*q, pitch = -44, yaw = -14 } }, j.fall[1], j.fall[2], j.fall[3], w.hold)
		end
		local lc = channels { dy = { {0,-0.18}, {0.10,-1.12}, {0.22,-1.06}, {LT,-0.36} }, px = { {0,0}, {0.10,-18}, {0.22,-16}, {LT,-5} }, cx = { {0,4}, {0.10,-28}, {0.22,-25}, {LT,-8} }, cy = { {0,-14}, {0.12,4}, {LT,-4} }, LAx = { {0,50}, {0.12,-24}, {LT,30} }, LAz = { {0,-42}, {0.12,-48}, {LT,-16} }, LE = { {0,30}, {0.12,26}, {LT,60} } }
		local lG, lD, lE = path { {0, j.fall[1]}, {0.05, j.fall[1]:Lerp(j.land[1], 0.4) + V(0, 0.1, -0.35)}, {0.11, j.land[1]}, {0.24, j.land[1]}, {LT, w.G} }, path { {0, j.fall[2]}, {0.05, V(0.1, 0.75, -0.6)}, {0.11, j.land[2]}, {0.24, j.land[2]}, {LT, w.D} }, path { {0, j.fall[3]}, {0.05, V(0, -0.5, -0.8)}, {0.11, j.land[3]}, {LT, w.E} }
		local function land(t)
			local v = {} for k, f in lc do v[k] = f(t) end
			local p = heftPose(feet({ dy = v.dy, pelvis = { v.px, y0*0.5, 0 }, chest = { v.cx, v.cy, 0 }, head = { -(v.px + v.cx)*0.72, -(v.cy + y0*0.5)*0.9, 0 }, LA = { v.LAx, 0, v.LAz }, LE = v.LE }, s), lG(t), lD(t), lE(t), w.hold)
			return lerpPose(p, w.idle(0), ease((t - 0.26) / (LT - 0.26)))
		end
		local coil = heftPose(feet({ dy = -1.0, pelvis = { -20, y0*0.6, 0 }, chest = { -22, w.cy, 0 }, head = { 30, -(y0*0.6 + w.cy)*0.9, 0 }, LA = { -34, 0, -14 }, LE = 40 }, s), w.G + V(0, -0.2, 0.05), w.low or w.D, w.E, w.hold)
		local function jump(t)
			local t1 = t - COIL
			if t1 >= FLY - 1e-6 then return land(t1 - FLY) end
			if t1 <= 0 then return lerpPose(w.idle(0), coil, ease(t / COIL)) end
			local u = t1 / FLY
			local p = lerpPose(lerpPose(coil, rise(t1), ease(u / 0.22)), fall(t1), ease((u - 0.28) / 0.44))
			p = lerpPose(p, land(0), ease((u - 0.84) / 0.16))
			p.LowerTorso += V(0, HOP * 4*u*(1 - u), 0)
			return p
		end
		-- Slide and dive: the sword's bodies, one hand on the weapon and the other for the floor
		-- up: where a long shaft points while he stands up again, so its end stays off the leg
		local function rising(keys, up) if up then keys = table.clone(keys) keys[5], keys[6] = { 0.90, up[1] }, { 1.02, up[2] } end return keys end
		local G, D = w.G, w.D
		local slideFn = act(w, slide, {}, lifted(ending(SLIDE_G, G:Lerp(CHEST, 0.4), G), w.ride), rising(ending(SLIDE_D, V(0.3,0.5,-0.8), D), w.up))
		local gD, dD = sheathPath(G, D)
		local diveFn = drawAgain(action(with(dive, { ch = sheathCh, rest = w.idle(0), hold = function(b, t) return heftPose(b, gD(t), pose(b).LowerTorso.Rotation * dD(t)) end })), w.idle(0))
		if w.tuck then      -- a weapon held far from the hip: the arm goes straight from the stance to the tuck, solving the way there flips it
			local dived, at = diveFn, w.tuck
			diveFn = function(t)
				local p = dived(t)
				if t < at then
					local k, a, b = t/at, w.idle(0), dived(at) k = k*k*(3 - 2*k)
					for _, n in { "RightUpperArm", "RightLowerArm", "RightHand" } do p[n] = a[n]:Lerp(b[n], k) end
				end
				return p
			end
		end
		if w.mid then
			slideFn = midway(w, slide, {}, w.midSlide, 0.24, 0.80, 1.14)
			diveFn = midway(w, dive, swordDive.ch, w.midDive, 0.20, 0.92, 1.24)
		end
		local dashFn = w.dash and act(w, dash, w.dash.ch, w.dash.G, w.dash.D, { hit = w.dash.hit })
		local function add(name, T, fn, prio, more) local c = with({ name = n .. name, T = T, fn = fn, prio = prio, pts = w.pts }, more or {}) table.insert(HEFT, c) end
		local A, A2, A3, A4 = Enum.AnimationPriority.Action, Enum.AnimationPriority.Action2, Enum.AnimationPriority.Action3, Enum.AnimationPriority.Action4
		add("Idle", GUN_T, w.idle, A, { loop = true })
		add("Run", run.T, gait(w.run), A3, { loop = true, speed = run.speed, marks = { { 0, "Footstep", "L" }, { run.T/2, "Footstep", "R" } } })
		add("Walk", MOVE.T, walkFn, A, { loop = true, speed = MOVE.speed, marks = { { 0, "Footstep", "L" }, { MOVE.T/2, "Footstep", "R" } } })
		add("Crouch", GUN_T, crouch, A, { loop = true })
		if w.guard then
			add("Guard", GUN_T, function(t) return guard(t, 0) end, A, { loop = true })
			add("Block", BLOCK_T, function(t) return guard(0, kicked(t)) end, A4)
		end
		add("Jump", COIL + FLY + LT, jump, A2)      -- room only; the game mixes the next three
		add("Rise", AIR_T, rise, A2, { loop = true })
		add("Fall", AIR_T, fall, A2, { loop = true })
		add("Land", LT, land, A2)
		add("Slide", slide.T, slideFn, A4, { travel = slide.travel })
		if dashFn then add("Dash", dash.T, dashFn, A4, { travel = dash.travel, marks = { { w.dash.cut, "Cut" } } }) end
		add("Dive", dive.T, diveFn, A4, { travel = dive.travel })
		for _, m in w.moves do
			local T, back, cut = m[2], m[3], m[4]
			local fn = if m.fn then w[m.fn](w) else strike(w, T, back, m[5], m[6], m[7], m[8], m[9])
			add(m[1], T, fn, A4, { marks = cut and { { cut, "Cut" } } })
			if m[1] ~= "Spin" and m[1] ~= "Draw" then add(m[1] .. "Up", T, fn, A4, { upper = true, marks = { { cut, "Cut" } } }) end      -- arms and chest over moving legs; the spin needs the hips
		end
	end

	-- KATANA: both hands, right foot ahead, point at the enemy's throat. Quick cuts that stop dead.
	local K = { name = "Katana", s = 1, hold = 0.62, G = V(0.02, 0.72, -1.18), D = V(-0.08, 0.52, -0.85), E = V(0, -0.85, -0.52), dy = -0.40, cx = -8, cy = -6, LA = { 30, -16, 60 }, lift = 0,
		pts = { V(0, 5.0, 0.17), V(0, 2.5, -0.15), V(0, -0.8, 0) } }
	K.guard = { G = V(0.02, 0.85, -1.22), D = V(0.80, 0.55, -0.22), E = V(0.1, 0.3, -1), hold = 0.62, cy = 4 }
	K.jump = { rise = { V(0.55, 1.45, -0.85), V(0.40, 0.85, 0.30), V(0, 0.2, -1) }, fall = { V(0.22, 2.35, -0.40), V(0.05, 0.60, 0.80), V(0, 0.8, -0.6) }, land = { V(0.05, 0.75, -1.22), V(0, 0.18, -0.98), V(0, -1, -0.15) } }
	-- both hands on the handle at the right shoulder, blade swept out to the side and back; the shoulders turn into it
	K.run = with(run, { arms = noArms, hipYaw = 9, chestYaw = 6, lean = { -24, -14, 28 }, pitchBob = 3, jolt = 4, dip = 2.5, hold = function(b, p)
		b.chest[2] -= 25 b.head[2] += 25
		local step, side = cos(4*pi*(p - 0.16)), cos(2*pi*(p - 0.2))
		return heftPose(b, V(0.62 + 0.03*side, 1.45 + 0.05*step, -0.85), V(0.70, 0.65 + 0.04*step, 0.30 + 0.04*side), V(0.3, -0.2, -1), 0.62, 60)
	end })
	K.dash = { cut = 0.3333, hit = { 0.27, 0.44 }, ch = { cy = { {0,0}, {0.10,24}, {0.27,28}, {0.38,-22}, {0.5,-20}, {0.8,-6} }, hy = { {0,0}, {0.10,-22}, {0.27,-24}, {0.40,18}, {0.5,16}, {0.8,-4} },
			LAx = { {0,24}, {0.10,-6}, {0.27,-10}, {0.38,-34}, {0.5,-30}, {0.8,30} }, LAz = { {0,-10}, {0.27,-6}, {0.38,-34}, {0.5,-30}, {0.8,-16} }, LE = { {0,62}, {0.10,66}, {0.27,62}, {0.38,40}, {0.5,44}, {0.8,60} } },
		G = { {0, V(0.1,0.7,-1.1)}, {0.10, V(-0.10,0.45,-0.95)}, {0.27, V(-0.15,0.42,-0.92)}, {0.31, V(0.2,0.8,-1.4)}, {0.34, V(0.7,1.1,-1.5)}, {0.38, V(1.3,1.3,-1.1)}, {0.44, V(1.75,1.35,-0.4)}, {0.56, V(1.75,1.30,-0.4)}, {0.8, K.G} },
		D = { {0, V(-0.5,0.2,-0.85)}, {0.06, V(-0.95,0.05,0.1)}, {0.11, V(-0.42,-0.05,0.9)}, {0.27, V(-0.40,-0.02,0.92)}, {0.31, V(-0.95,0.05,0.1)}, {0.34, V(-0.4,0.1,-0.9)}, {0.38, V(0.6,0.15,-0.75)}, {0.44, V(0.95,0.2,0.1)}, {0.56, V(0.95,0.2,0.1)}, {0.8, K.D} } }
	local both = { hold = 0.62 }
	-- Draw: one hand on the handle, the other on the sheath at the left hip, exactly where the game hangs it. The blade leaves it in one
	-- flat arc and the sword arm stops stretched out straight to the side, like a T, with the point a little ahead. The left hand stays on
	-- the sheath until he goes into the stance.
	K.draw = function(w)
		local T, BACK = 28/30, 0.62
		local D = { {0, V(-0.08,-0.33,0.94)}, {0.10, V(-0.08,-0.33,0.94)}, {0.145, V(-0.16,-0.30,0.94)}, {0.18, V(-0.70,-0.12,0.70)}, {0.215, V(-1,-0.02,0.0)}, {0.25, V(-0.71,0.05,-0.71)}, {0.29, V(0.09,0.07,-1)}, {0.33, V(0.71,0.05,-0.71)}, {0.37, V(0.93,0.04,-0.36)}, {0.44, V(0.89,0.04,-0.45)}, {BACK, V(0.89,0.05,-0.45)}, {T, w.D} }
		local E = edges(D, { 0.10, 0.37 }, w.E)
		local out = strike(w, T, BACK, { dy = { {0,-0.60}, {0.10,-0.63}, {0.32,-0.34}, {0.42,-0.38}, {BACK,-0.36} }, df = { {0,0}, {0.10,-0.06}, {0.33,0.10}, {BACK,0.08}, {0.9,0} }, px = { {0,0}, {0.10,-3}, {0.33,-1}, {BACK,-1} }, py = { {0,-5}, {0.10,-3}, {0.33,-2} },
			cx = { {0,-32}, {0.10,-37}, {0.22,-14}, {0.34,3}, {BACK,2} }, cy = { {0,39}, {0.10,43}, {0.18,24}, {0.27,-4}, {0.35,-17}, {0.44,-12}, {BACK,-11} }, cz = { {0,15}, {0.10,17}, {0.32,-3}, {BACK,-2} }, LAx = { {0,0} }, LAz = { {0,-20} }, LE = { {0,40} } },
			{ {0, V(-0.29,1.24,-1.10)}, {0.10, V(-0.32,1.20,-1.06)}, {0.145, V(-0.05,1.30,-1.62)}, {0.21, V(0.75,1.36,-1.66)}, {0.26, V(1.80,1.40,-1.40)}, {0.31, V(2.45,1.42,-0.75)}, {0.36, V(2.66,1.44,-0.10)}, {0.44, V(2.66,1.40,-0.16)}, {BACK, V(2.66,1.40,-0.16)}, {T, w.G} }, D, nil, { keep = true, E = E })
		local DV, EV = path(D), path(E)
		return function(t)
			local p = table.clone(out(t))
			local W, chest = world(p), chestOf(p)
			-- the sword arm: straight out from the shoulder, the wrist alone turns the point ahead
			local s = math.clamp((t - 0.25) / 0.11, 0, 1) * (1 - ease((t - BACK) / (T - BACK))) s = s*s*(3 - 2*s)
			if s > 0 then
				local arm = {}
				local up, low, far = solveArm(chest, 1, chest * V(1, 1.363, 0) + chest.Rotation * V(6, -1.75, 0), chest.Rotation * V(0.2, -1, 0.35))
				local d = DV(t).Unit
				local own = EV(t) own = (own - d*own:Dot(d)).Unit
				arm.RightUpperArm, arm.RightLowerArm, arm.RightHand = up, low, far:Inverse() * (frame(d, own) * HAND)
				for n, q in arm do p[n] = p[n]:Lerp(q, s) end
				W = world(p)
			end
			local palm, fore = W.LowerTorso * V(-1.31, 0.02, -0.16), nil      -- the mouth of the sheath
			local to, on = palm, table.clone(p)
			for _ = 1, 6 do
				on.LeftUpperArm, on.LeftLowerArm, fore = solveArm(chest, -1, to, chest.Rotation * V(-0.7, -0.4, 0.9))
				to = palm - fore.UpVector * -0.28
			end
			on.LeftHand = CFrame.identity
			local k = ease((t - 0.60) / (T - 0.60))
			for _, n in { "LeftUpperArm", "LeftLowerArm", "LeftHand" } do p[n] = on[n]:Lerp(p[n], k) end
			return p
		end
	end
	K.moves = {
		-- 1: from the right shoulder down to the left hip, stepping in
		{ "Slash1", 18/30, 0.40, 0.1333, { dy = { {0,-0.40}, {0.0667,-0.30}, {0.1667,-0.74}, {0.40,-0.68} }, df = { {0,0}, {0.0667,-0.08}, {0.1667,0.28}, {0.42,0.22}, {0.6,0} }, F = { {0,0.56}, {0.04,0.62}, {0.13,1.05}, {0.42,1.0}, {0.56,0.56} }, Fy = { {0,0.25}, {0.07,0.42}, {0.13,0.25}, {0.42,0.25}, {0.49,0.36}, {0.56,0.25} }, Bh = { {0,0}, {0.08,0}, {0.18,1}, {0.42,0.9}, {0.56,0} },
			px = { {0,-5}, {0.0667,0}, {0.1667,-14}, {0.40,-12} }, py = { {0,8}, {0.0667,-8}, {0.1333,10}, {0.20,20}, {0.40,18} }, cx = { {0,-8}, {0.0667,6}, {0.1333,-16}, {0.20,-28}, {0.40,-24} }, cy = { {0,-6}, {0.0667,-28}, {0.10,-8}, {0.1333,10}, {0.20,30}, {0.40,27} }, cz = { {0,0}, {0.0667,-6}, {0.20,7}, {0.40,6} } },
			{ {0, V(0.25,1.6,-0.95)}, {0.0667, V(0.55,2.15,-0.30)}, {0.10, V(0.40,1.90,-1.0)}, {0.1333, V(0.15,1.3,-1.35)}, {0.20, V(-0.20,0.55,-1.05)}, {0.40, V(-0.22,0.52,-1.0)}, {0.6, K.G} },
			{ {0, V(0.15,0.9,-0.3)}, {0.0667, V(0.35,0.60,0.72)}, {0.10, V(0.40,0.88,-0.25)}, {0.1333, V(0.05,0.22,-1)}, {0.20, V(-0.74,-0.27,-0.62)}, {0.40, V(-0.78,-0.27,-0.54)}, {0.6, K.D} }, { 0.0667, 0.20 }, both },
		-- 2: rising, from low at the left hip up past the right shoulder (a flat cut that way folds the wrist back on itself)
		{ "Slash2", 18/30, 0.40, 0.1333, { dy = { {0,-0.70}, {0.0667,-0.86}, {0.1667,-0.42}, {0.40,-0.40} }, df = { {0,0.22}, {0.0667,0.12}, {0.1667,0.32}, {0.42,0.26}, {0.6,0} }, F = { {0,1.0}, {0.42,1.0}, {0.56,0.56} }, Fy = { {0,0.25}, {0.42,0.25}, {0.49,0.36}, {0.56,0.25} }, Bh = { {0,0.9}, {0.10,0.4}, {0.20,1}, {0.42,0.9}, {0.56,0} },
			px = { {0,-12}, {0.0667,-14}, {0.1667,-3}, {0.40,-3} }, py = { {0,18}, {0.0667,24}, {0.1333,4}, {0.20,-16}, {0.40,-14} }, cx = { {0,-22}, {0.0667,-28}, {0.1333,-10}, {0.20,8}, {0.40,6} }, cy = { {0,27}, {0.0667,36}, {0.1333,6}, {0.20,-26}, {0.40,-24} }, cz = { {0,6}, {0.0667,8}, {0.20,-8}, {0.40,-7} } },
			{ {0, V(0.26,1.99,-1.62)}, {0.0667, V(0.26,1.95,-1.59)}, {0.1333, V(0.64,1.83,-1.37)}, {0.20, V(0.59,1.62,-0.80)}, {0.40, V(0.61,1.65,-0.77)}, {0.6, K.G} },
			{ {0, V(-0.71,-0.23,-0.34)}, {0.0667, V(-1.02,-0.35,-0.09)}, {0.1333, V(-0.13,-0.01,-0.81)}, {0.20, V(0.37,0.99,-0.21)}, {0.40, V(0.37,1.01,-0.15)}, {0.6, K.D} }, { 0.0667, 0.20 },
			{ hold = 0.62, give = 72, keep = true, E = { {0, V(0.34,-0.11,-0.33)}, {0.0667, V(0.34,-0.11,-0.33)}, {0.1333, V(1.57,0.95,1.01)}, {0.20, V(-0.12,1.29,0.40)}, {0.6, V(-0.12,1.29,0.40)} } } },
		-- 3: straight down from over the head
		{ "Slash3", 22/30, 0.46, 0.1667, { dy = { {0,-0.46}, {0.0833,-0.20}, {0.20,-0.92}, {0.46,-0.86} }, df = { {0,0.15}, {0.0833,-0.04}, {0.20,0.36}, {0.46,0.30}, {0.7,0} }, F = { {0,1.0}, {0.06,0.92}, {0.1667,1.18}, {0.50,1.15}, {0.68,0.56} }, Fy = { {0,0.25}, {0.09,0.48}, {0.1667,0.25}, {0.50,0.25}, {0.59,0.40}, {0.68,0.25} }, Bh = { {0,0.3}, {0.08,0.3}, {0.20,1}, {0.48,1}, {0.66,0} },
			px = { {0,-4}, {0.0833,3}, {0.20,-19}, {0.46,-17} }, py = { {0,-10}, {0.0833,4}, {0.20,4} }, cx = { {0,2}, {0.0833,14}, {0.1333,-4}, {0.20,-34}, {0.46,-31} }, cy = { {0,-16}, {0.0833,-4}, {0.20,0} } },
			{ {0, V(0.45,1.7,-0.8)}, {0.0833, V(0.16,2.45,-0.20)}, {0.1333, V(0.14,2.10,-1.0)}, {0.20, V(0.05,0.98,-1.35)}, {0.46, V(0.05,0.94,-1.30)}, {22/30, K.G} },
			{ {0, V(0.35,0.90,0.1)}, {0.0833, V(0.05,0.40,0.92)}, {0.1333, V(0,0.95,-0.45)}, {0.20, V(0,-0.12,-0.98)}, {0.46, V(0,-0.13,-0.97)}, {22/30, K.D} }, { 0.0833, 0.20 }, both },
		-- Stab: pulled back to the hip, then the whole body behind the point
		{ "Stab", 20/30, 0.40, 0.1667, { dy = { {0,-0.40}, {0.10,-0.60}, {0.1667,-0.78}, {0.38,-0.74} }, df = { {0,0}, {0.10,-0.20}, {0.1667,0.46}, {0.40,0.42}, {0.64,0} }, F = { {0,0.56}, {0.09,0.62}, {0.1667,1.30}, {0.42,1.28}, {0.60,0.56} }, Fy = { {0,0.25}, {0.12,0.42}, {0.1667,0.25}, {0.42,0.25}, {0.51,0.38}, {0.60,0.25} }, Bh = { {0,0}, {0.10,0}, {0.1667,1}, {0.40,1}, {0.60,0} },
			px = { {0,-5}, {0.10,-3}, {0.1667,-13}, {0.38,-12} }, py = { {0,10}, {0.10,-10}, {0.1667,16}, {0.38,15} }, cx = { {0,-8}, {0.10,-10}, {0.1667,-13}, {0.38,-12} }, cy = { {0,-6}, {0.10,-30}, {0.1667,16}, {0.38,15} } },
			{ {0, K.G}, {0.10, V(0.38,0.62,-0.72)}, {0.1667, V(0.05,1.18,-1.40)}, {0.38, V(0.05,1.15,-1.38)}, {20/30, K.G} },
			{ {0, K.D}, {0.08, V(-0.14,0.06,-1)}, {0.1667, V(-0.03,0.02,-1)}, {0.38, V(-0.03,0.02,-1)}, {20/30, K.D} }, nil, { hold = 0.62, E = { {0, K.E}, {0.10, V(0.3,-1,0)}, {0.38, V(0,-1,0)}, {20/30, K.E} } } },
		{ "Draw", 28/30, 0.62, nil, fn = "draw" },
	}
	kit(K)

	-- AXE: both hands wide on the shaft, carried across the body. Long wind-ups, and the head drags the body after it.
	local X = { name = "Axe", s = -1, hold = 0.95, G = V(0.70, 0.98, -1.15), D = V(0.60, 0.72, -0.32), E = V(0.25, 0.15, -1), dy = -0.38, cx = -8, cy = -8, LA = { 30, -16, 60 }, lift = 0.02,
		pts = { V(0, 3.84, -1.03), V(0, 3.0, -1.03), V(0, 4.2, 0.9), V(0, -1.14, 0) } }
	X.guard = { G = V(0.48, 1.10, -1.38), D = V(0.95, 0.24, -0.10), E = V(0, 0.4, -1), hold = 0.95, cy = 2 }
	X.jump = { rise = { V(0.65, 1.35, -1.0), V(0.45, 0.85, 0.20), V(0.1, 0.2, -1) }, fall = { V(0.35, 2.35, -0.40), V(0.10, 0.60, 0.80), V(0, 0.8, -0.6) }, land = { V(0.20, 0.75, -1.25), V(0.05, 0.10, -0.98), V(0, -1, -0.1) } }
	X.run = with(run, { arms = noArms, hipYaw = 7, chestYaw = 6, lean = { -19, -13, 22 }, pitchBob = 4, jolt = 5, dip = 3.5, hold = function(b, p)
		local step, side = cos(4*pi*(p - 0.16)), cos(2*pi*(p - 0.10))
		return heftPose(b, V(0.70 + 0.04*side, 0.90 + 0.07*step, -1.12), V(0.62, 0.70 + 0.04*step, -0.28), X.E, 0.95)
	end })
	local heavyTwist = { cy = { {0,-14}, {0.10,-32}, {0.19,-26}, {0.27,-26}, {0.38,24}, {0.5,20}, {0.8,-8} }, hy = { {0,28}, {0.10,28}, {0.27,24}, {0.40,-16}, {0.5,-12}, {0.8,24} },
		LAx = swordDash.ch.LAx, LAz = swordDash.ch.LAz, LE = swordDash.ch.LE }
	-- dash: dragged behind, ripped up through the brake
	X.dash = { cut = 0.3333, hit = { 0.26, 0.41 }, ch = with(heavyTwist, { cy = { {0,-14}, {0.10,-30}, {0.27,-24}, {0.38,14}, {0.5,12}, {0.8,-8} }, hy = { {0,28}, {0.10,26}, {0.27,22}, {0.40,-8}, {0.5,-6}, {0.8,24} } }),
		G = { {0, V(1.1,0.6,-0.6)}, {0.09, V(1.35,0.2,0.35)}, {0.17, V(1.35,0.15,0.60)}, {0.26, V(1.35,0.12,0.52)}, {0.31, V(1.40,0.12,-0.50)}, {0.35, V(1.05,0.85,-1.40)}, {0.41, V(0.75,2.15,-1.10)}, {0.54, V(0.75,2.10,-1.08)}, {0.8, X.G} },
		D = { {0, V(0.8,0.3,-0.4)}, {0.06, V(0.95,-0.05,0.2)}, {0.11, V(0.50,-0.08,0.88)}, {0.26, V(0.35,-0.08,0.92)}, {0.31, V(0.88,-0.32,0.25)}, {0.35, V(0.25,-0.08,-0.95)}, {0.41, V(-0.15,0.90,-0.42)}, {0.54, V(-0.15,0.92,-0.36)}, {0.8, X.D} } }
	local wide = { hold = 0.95 }
	X.moves = {
		-- 1: heaved off the right shoulder, down across the body
		{ "Chop1", 30/30, 0.66, 0.30, { dy = { {0,-0.38}, {0.18,-0.24}, {0.30,-0.70}, {0.40,-0.88}, {0.66,-0.82} }, df = { {0,0}, {0.20,-0.15}, {0.32,0.32}, {0.66,0.26}, {1,0} }, F = { {0,0.56}, {0.18,0.50}, {0.28,1.05}, {0.70,1.05}, {0.92,0.56} }, Fy = { {0,0.25}, {0.14,0.32}, {0.23,0.52}, {0.28,0.25}, {0.70,0.25}, {0.81,0.38}, {0.92,0.25} }, Bh = { {0,0}, {0.20,0}, {0.34,1}, {0.68,0.9}, {0.90,0} },
			px = { {0,-5}, {0.20,3}, {0.32,-14}, {0.66,-12} }, py = { {0,-18}, {0.20,-32}, {0.30,4}, {0.40,18}, {0.66,16} }, cx = { {0,-8}, {0.20,10}, {0.30,-16}, {0.40,-30}, {0.66,-27} }, cy = { {0,-8}, {0.20,-34}, {0.30,4}, {0.40,30}, {0.66,27} }, cz = { {0,0}, {0.20,-8}, {0.40,8}, {0.66,7} } },
			{ {0, X.G}, {0.20, V(0.85,2.05,-0.05)}, {0.25, V(0.65,1.95,-0.85)}, {0.30, V(0.25,1.20,-1.40)}, {0.40, V(-0.15,0.50,-1.10)}, {0.66, V(-0.17,0.48,-1.05)}, {1, X.G} },
			{ {0, X.D}, {0.20, V(0.35,0.55,0.75)}, {0.25, V(0.40,0.85,-0.30)}, {0.30, V(0,0.10,-1)}, {0.40, V(-0.77,-0.21,-0.58)}, {0.66, V(-0.80,-0.21,-0.51)}, {1, X.D} }, { 0.20, 0.40 }, wide },
		-- 2: hauled back flat, left to right
		{ "Chop2", 30/30, 0.66, 0.30, { dy = { {0,-0.82}, {0.18,-0.76}, {0.30,-0.68}, {0.66,-0.60} }, df = { {0,0.26}, {0.18,0.10}, {0.32,0.30}, {0.66,0.24}, {1,0} }, F = { {0,1.05}, {0.70,1.05}, {0.92,0.56} }, Fy = { {0,0.25}, {0.70,0.25}, {0.81,0.38}, {0.92,0.25} }, Bh = { {0,0.9}, {0.18,0.2}, {0.34,0.1}, {0.90,0} },
			px = { {0,-12}, {0.18,-9}, {0.32,-8}, {0.66,-7} }, py = { {0,16}, {0.18,26}, {0.30,-2}, {0.40,-22}, {0.66,-20} }, cx = { {0,-27}, {0.18,-15}, {0.30,-11}, {0.40,-5}, {0.66,-6} }, cy = { {0,27}, {0.18,42}, {0.30,4}, {0.40,-32}, {0.66,-29} }, cz = { {0,7}, {0.18,8}, {0.40,-7}, {0.66,-6} } },
			{ {0, V(-0.15,0.50,-1.08)}, {0.18, V(-0.25,0.85,-0.98)}, {0.24, V(0.05,0.95,-1.35)}, {0.30, V(0.40,1.02,-1.38)}, {0.40, V(1.0,1.10,-1.05)}, {0.66, V(1.02,1.08,-1.0)}, {1, X.G} },
			{ {0, V(-0.79,-0.16,-0.51)}, {0.18, V(-0.95,0.02,0.25)}, {0.24, V(-0.75,0.02,-0.65)}, {0.30, V(0.10,0.05,-1)}, {0.40, V(0.95,0.14,-0.15)}, {0.66, V(0.97,0.16,0.05)}, {1, X.D} }, { 0.18, 0.40 }, { hold = 0.95, give = 125 } },
		-- 3: up on the toes, then everything into the ground
		{ "Chop3", 38/30, 0.86, 0.3667, { dy = { {0,-0.46}, {0.13,-0.78}, {0.26,-0.14}, {0.40,-1.16}, {0.50,-1.10}, {0.86,-1.06} }, df = { {0,0.1}, {0.13,-0.10}, {0.26,0}, {0.40,0.40}, {0.86,0.34}, {1.26,0} }, F = { {0,0.56}, {0.18,0.50}, {0.36,1.20}, {0.90,1.18}, {1.14,0.56} }, Fy = { {0,0.25}, {0.16,0.25}, {0.27,0.72}, {0.36,0.25}, {0.90,0.25}, {1.02,0.40}, {1.14,0.25} }, Bh = { {0,0}, {0.16,0}, {0.27,0.9}, {0.40,1}, {0.88,1}, {1.12,0} },
			px = { {0,-5}, {0.13,-10}, {0.26,5}, {0.40,-24}, {0.86,-22} }, py = { {0,-14}, {0.26,-6}, {0.40,2} }, cx = { {0,-8}, {0.13,-14}, {0.26,18}, {0.33,-8}, {0.40,-40}, {0.86,-37} }, cy = { {0,-10}, {0.26,-6}, {0.40,2} } },
			{ {0, X.G}, {0.13, V(0.65,0.95,-1.10)}, {0.26, V(0.35,2.45,-0.15)}, {0.33, V(0.30,2.20,-0.98)}, {0.40, V(0.18,1.15,-1.42)}, {0.86, V(0.18,1.13,-1.38)}, {38/30, X.G} },
			{ {0, X.D}, {0.13, V(0.60,0.60,-0.45)}, {0.26, V(0.05,0.25,0.95)}, {0.33, V(0.03,1,-0.20)}, {0.40, V(0,0.13,-0.99)}, {0.86, V(0,0.12,-0.99)}, {38/30, X.D} }, { 0.26, 0.40 }, wide },
		-- Spin: one full turn on the lead foot with the axe flung out at arm's length
		{ "Spin", 38/30, 0.80, 0.40, { dy = { {0,-0.38}, {0.20,-0.74}, {0.42,-0.66}, {0.64,-0.80}, {0.80,-0.74} }, F = { {0,0.56}, {0.24,0.50}, {0.42,0.34}, {0.64,0.80}, {0.84,0.80}, {1.06,0.56} }, Fy = { {0,0.25}, {0.28,0.25}, {0.44,0.62}, {0.62,0.25}, {0.84,0.25}, {0.95,0.38}, {1.06,0.25} }, Bh = { {0,0}, {0.22,0.4}, {0.40,1}, {0.62,0.6}, {1.0,0} },
			px = { {0,-5}, {0.20,-10}, {0.42,-3}, {0.64,-12}, {0.80,-11} }, py = { {0,-18}, {0.20,-32}, {0.40,-10}, {0.64,16}, {0.80,14} }, pz = { {0,0}, {0.42,7}, {0.64,0} }, cx = { {0,-8}, {0.20,-14}, {0.42,-6}, {0.64,-18}, {0.80,-16} }, cy = { {0,-8}, {0.20,-32}, {0.40,-14}, {0.64,28}, {0.80,25} } },
			{ {0, X.G}, {0.20, V(1.05,0.85,-0.95)}, {0.32, V(0.90,1.00,-1.25)}, {0.52, V(0.70,1.02,-1.35)}, {0.64, V(-0.10,0.85,-1.20)}, {0.80, V(-0.12,0.82,-1.15)}, {38/30, X.G} },
			{ {0, X.D}, {0.20, V(0.92,0.02,0.25)}, {0.32, V(0.92,-0.02,-0.35)}, {0.52, V(0.70,0,-0.72)}, {0.64, V(-0.85,-0.12,-0.45)}, {0.80, V(-0.88,-0.12,-0.38)}, {38/30, X.D} }, { 0.20, 0.64 }, { hold = 0.95, turn = { {0,0}, {0.20,-12}, {0.30,42}, {0.54,318}, {0.66,366}, {0.80,362}, {38/30,360} } } },
	}
	-- X itself is no longer a set: the fire axe below and others take its moves

	-- BLUNT: bat, sledgehammer and crowbar alike. Both hands, cocked beside the right shoulder; swings go through the target.
	local B = { name = "Blunt", s = -1, hold = 0.45, G = V(0.46, 0.98, -1.10), D = V(0.34, 0.90, 0.12), E = V(-0.1, 0.1, -1), dy = -0.38, cx = -8, cy = -14, LA = { 30, -16, 60 }, lift = 0.05,
		pts = { V(0, 4.47, 0), V(0, 4.1, -0.52), V(0, 4.1, 0.52), V(0, -1.26, 0) } }
	B.guard = { G = V(0.92, 0.95, -1.28), D = V(-0.88, 0.40, -0.12), E = V(0, 0.4, -1), hold = -1.45, cy = -6 }
	B.jump = { rise = { V(0.55, 1.35, -1.0), V(0.40, 0.88, 0.22), V(0.1, 0.2, -1) }, fall = { V(0.35, 2.35, -0.40), V(0.10, 0.60, 0.80), V(0, 0.8, -0.6) }, land = { V(0.20, 0.85, -1.25), V(0.10, 0.22, -0.97), V(0, -1, -0.1) } }
	B.run = with(run, { hipYaw = 9, chestYaw = 12, lean = { -20, -14, 24 }, pitchBob = 4, jolt = 5, dip = 3.5, hold = function(b, p)
		local step, side = cos(4*pi*(p - 0.16)), cos(2*pi*(p - 0.10))
		return heftPose(b, V(1.36, 0.92 + 0.08*step, -0.90 + 0.12*side), V(0.22, 0.80, 0.55 + 0.05*step), V(0, 0.5, -0.85))
	end })
	B.dash = { cut = 0.3333, hit = { 0.26, 0.42 }, ch = heavyTwist,
		G = { {0, B.G}, {0.10, V(1.70,1.35,0.42)}, {0.26, V(1.70,1.38,0.45)}, {0.31, V(1.65,1.45,-0.85)}, {0.35, V(0.90,1.30,-1.50)}, {0.42, V(-0.15,0.95,-1.20)}, {0.54, V(-0.16,0.92,-1.15)}, {0.8, B.G} },
		D = { {0, B.D}, {0.10, V(0.45,0.35,0.82)}, {0.26, V(0.45,0.32,0.84)}, {0.31, V(0.88,0.25,-0.40)}, {0.35, V(0.10,0.08,-1)}, {0.42, V(-0.92,-0.08,-0.38)}, {0.54, V(-0.94,-0.08,-0.30)}, {0.8, B.D} } }
	B.moves = {
		-- 1: from outside, across the head
		{ "Swing1", 24/30, 0.50, 0.2333, { dy = { {0,-0.38}, {0.1333,-0.44}, {0.25,-0.62}, {0.50,-0.58} }, df = { {0,0}, {0.1333,-0.12}, {0.25,0.28}, {0.52,0.22}, {0.78,0} }, F = { {0,0.56}, {0.12,0.54}, {0.21,1.0}, {0.54,1.0}, {0.74,0.56} }, Fy = { {0,0.25}, {0.10,0.28}, {0.165,0.44}, {0.21,0.25}, {0.54,0.25}, {0.64,0.38}, {0.74,0.25} }, Bh = { {0,0}, {0.14,0}, {0.26,1}, {0.52,0.9}, {0.72,0} },
			px = { {0,-5}, {0.1333,-2}, {0.25,-11}, {0.50,-10} }, py = { {0,-18}, {0.1333,-34}, {0.2333,6}, {0.30,20}, {0.50,18} }, cx = { {0,-8}, {0.1333,0}, {0.2333,-12}, {0.30,-17}, {0.50,-15} }, cy = { {0,-14}, {0.1333,-44}, {0.20,-16}, {0.2333,6}, {0.30,40}, {0.50,37} }, cz = { {0,0}, {0.1333,-8}, {0.30,8}, {0.50,7} },
			LAx = { {0,50}, {0.1333,70}, {0.2333,0}, {0.30,-40}, {0.50,-36} }, LAz = { {0,0}, {0.1333,-10}, {0.30,-34}, {0.50,-32} }, LE = { {0,78}, {0.1333,40}, {0.30,60}, {0.50,58} } },
			{ {0, B.G}, {0.1333, V(0.72,1.45,-0.70)}, {0.20, V(0.62,1.32,-1.25)}, {0.2333, V(0.32,1.22,-1.45)}, {0.30, V(-0.18,1.02,-1.20)}, {0.50, V(-0.20,1.0,-1.15)}, {24/30, B.G} },
			{ {0, B.D}, {0.1333, V(0.50,0.45,0.72)}, {0.20, V(0.82,0.25,-0.50)}, {0.2333, V(0.10,0.12,-1)}, {0.30, V(-0.92,-0.08,-0.38)}, {0.50, V(-0.94,-0.10,-0.28)}, {24/30, B.D} }, { 0.1333, 0.30 }, { hold = 0.45 } },
		-- 2: backhand, the same road home
		{ "Swing2", 24/30, 0.50, 0.2333, { dy = { {0,-0.58}, {0.1333,-0.64}, {0.25,-0.54}, {0.50,-0.50} }, df = { {0,0.22}, {0.1333,0.08}, {0.25,0.28}, {0.52,0.22}, {0.78,0} }, F = { {0,1.0}, {0.54,1.0}, {0.74,0.56} }, Fy = { {0,0.25}, {0.54,0.25}, {0.64,0.38}, {0.74,0.25} }, Bh = { {0,0.9}, {0.14,0.3}, {0.26,0}, {0.72,0} },
			px = { {0,-10}, {0.25,-7}, {0.50,-6} }, py = { {0,18}, {0.1333,28}, {0.2333,-4}, {0.30,-24}, {0.50,-22} }, cx = { {0,-15}, {0.1333,-14}, {0.2333,-8}, {0.30,-3}, {0.50,-4} }, cy = { {0,37}, {0.1333,50}, {0.2333,-2}, {0.30,-40}, {0.50,-37} }, cz = { {0,7}, {0.1333,8}, {0.30,-7}, {0.50,-6} },
			LAx = { {0,-36}, {0.1333,16}, {0.2333,46}, {0.30,30}, {0.50,28} }, LAz = { {0,-32}, {0.1333,-10}, {0.30,-50}, {0.50,-46} }, LE = { {0,58}, {0.1333,80}, {0.30,38}, {0.50,42} } },
			{ {0, V(-0.20,1.0,-1.15)}, {0.1333, V(-0.28,1.10,-0.98)}, {0.20, V(0.10,1.12,-1.35)}, {0.2333, V(0.42,1.14,-1.42)}, {0.30, V(1.02,1.18,-1.05)}, {0.50, V(1.05,1.15,-1.0)}, {24/30, B.G} },
			{ {0, V(-0.94,-0.10,-0.28)}, {0.1333, V(-0.75,0.35,0.50)}, {0.20, V(-0.80,0.15,-0.58)}, {0.2333, V(0.05,0.08,-1)}, {0.30, V(0.92,0.10,0.05)}, {0.50, V(0.90,0.12,0.30)}, {24/30, B.D} }, { 0.1333, 0.30 }, { hold = 0.45, give = 125 } },
		-- 3: both hands, over the head and down
		{ "Swing3", 29/30, 0.62, 0.2667, { dy = { {0,-0.46}, {0.08,-0.62}, {0.18,-0.16}, {0.30,-1.02}, {0.62,-0.96} }, df = { {0,0.1}, {0.18,-0.05}, {0.30,0.38}, {0.62,0.32}, {0.94,0} }, F = { {0,0.56}, {0.12,0.52}, {0.26,1.15}, {0.66,1.12}, {0.88,0.56} }, Fy = { {0,0.25}, {0.10,0.25}, {0.19,0.60}, {0.26,0.25}, {0.66,0.25}, {0.77,0.40}, {0.88,0.25} }, Bh = { {0,0}, {0.10,0}, {0.19,0.7}, {0.30,1}, {0.64,1}, {0.86,0} },
			px = { {0,-5}, {0.18,4}, {0.30,-22}, {0.62,-20} }, py = { {0,-14}, {0.18,-8}, {0.30,4} }, cx = { {0,-6}, {0.18,16}, {0.24,-6}, {0.30,-38}, {0.62,-35} }, cy = { {0,-16}, {0.18,-10}, {0.30,4} } },
			{ {0, V(0.85,1.6,-0.9)}, {0.18, V(0.38,2.45,-0.15)}, {0.24, V(0.32,2.15,-1.0)}, {0.30, V(0.22,1.05,-1.42)}, {0.62, V(0.22,1.02,-1.38)}, {29/30, V(0.55,0.95,-1.2)} },
			{ {0, V(0.30,0.90,0.1)}, {0.18, V(0.05,0.30,0.95)}, {0.24, V(0.03,1,-0.30)}, {0.30, V(0,-0.04,-1)}, {0.62, V(0,-0.05,-1)}, {29/30, V(0.1,0.5,-0.8)} }, { 0.18, 0.30 }, { hold = 0.46 } },
		-- Heavy: wound up behind the hip, then swung up from the floor to send them flying
		{ "Heavy", 36/30, 0.80, 0.40, { dy = { {0,-0.38}, {0.28,-0.92}, {0.40,-0.46}, {0.48,-0.16}, {0.80,-0.20} }, df = { {0,0}, {0.28,-0.16}, {0.42,0.28}, {0.80,0.24}, {1.16,0} }, F = { {0,0.56}, {0.26,0.52}, {0.37,0.98}, {0.84,0.96}, {1.06,0.56} }, Fy = { {0,0.25}, {0.26,0.25}, {0.32,0.42}, {0.37,0.25}, {0.84,0.25}, {0.95,0.38}, {1.06,0.25} }, Bh = { {0,0}, {0.28,0}, {0.46,1}, {0.82,1}, {1.04,0} },
			px = { {0,-5}, {0.28,-15}, {0.40,-6}, {0.50,5}, {0.80,4} }, py = { {0,-18}, {0.28,-36}, {0.40,0}, {0.50,16}, {0.80,14} }, cx = { {0,-8}, {0.28,-28}, {0.40,-8}, {0.50,13}, {0.80,11} }, cy = { {0,-14}, {0.28,-44}, {0.40,2}, {0.50,28}, {0.80,25} }, cz = { {0,0}, {0.28,-12}, {0.50,8}, {0.80,7} },
			LAx = { {0,50}, {0.28,66}, {0.42,-10}, {0.52,-34}, {0.80,-30} }, LAz = { {0,0}, {0.28,-8}, {0.52,-36}, {0.80,-34} }, LE = { {0,78}, {0.28,46}, {0.52,40}, {0.80,44} } },
			{ {0, B.G}, {0.16, V(0.75,0.80,-0.80)}, {0.28, V(0.85,0.55,-0.55)}, {0.34, V(0.85,0.50,-0.95)}, {0.40, V(0.45,0.95,-1.42)}, {0.48, V(0.25,2.15,-1.10)}, {0.80, V(0.24,2.12,-1.06)}, {36/30, B.G} },
			{ {0, B.D}, {0.16, V(0.60,0.45,0.65)}, {0.28, V(0.62,0.10,0.78)}, {0.34, V(0.97,-0.22,-0.05)}, {0.40, V(0.20,-0.05,-1)}, {0.48, V(-0.35,0.88,-0.30)}, {0.80, V(-0.38,0.90,-0.15)}, {36/30, B.D} }, nil, { hold = 0.45, give = 100, E = { {0, B.E}, {0.10, V(0.5,0.5,-0.8)}, {0.18, V(0.9,0.1,-0.4)}, {0.28, V(0.8,-0.6,-0.3)}, {0.34, V(0.4,-0.3,-0.9)}, {0.40, V(0.1,-1,-0.1)}, {0.48, V(0,-0.4,-0.9)}, {0.80, V(0,-0.3,-0.95)}, {36/30, B.E} } } },
	}
	-- the same goes for B: see the sledgehammer

	---------------------------------------------------------------- five weapons that used to borrow a set
	-- A move of another weapon with this one's timing and its own path: k = how much slower, the rest replaces what it is given.
	local function remake(m, name, k, G, D, hit, o, keys)
		local T = math.round(m[2]*k*30)/30 k = T/m[2]
		local function slow(list) local out = {} for i, q in list do out[i] = table.clone(q) out[i][1] = q[1]*k end return out end
		local all = {} for n, q in with(m[5], keys or {}) do all[n] = slow(q) end
		o = table.clone(o or m[9] or {}) if o.E then o.E = slow(o.E) end
		if o.regrip then o.regrip = slow(o.regrip) end
		if o.grab then o.grab = slow(o.grab) end
		hit = hit or m[8]
		return { name, T, m[3]*k, m[4]*k, all, slow(G or m[6]), slow(D or m[7]), hit and { hit[1]*k, hit[2]*k }, o }
	end
	local function named(list, n) for _, m in list do if m[1] == n then return m end end end
	local SW1, SW2, SW3, HEAVY = named(B.moves, "Swing1"), named(B.moves, "Swing2"), named(B.moves, "Swing3"), named(B.moves, "Heavy")
	-- sunk on the back leg, then the whole body behind the point
	local THRUST = { "Thrust", 20/30, 0.40, 0.1667, { F = { {0,0.56}, {0.08,0.60}, {0.1667,1.32}, {0.42,1.30}, {0.60,0.56} }, Fy = { {0,0.25}, {0.10,0.46}, {0.1667,0.25}, {0.42,0.25}, {0.51,0.40}, {0.60,0.25} }, Bh = { {0,0}, {0.09,0}, {0.1667,1}, {0.42,1}, {0.60,0} },
		dy = { {0,-0.66}, {0.09,-1.00}, {0.1667,-0.80}, {0.40,-0.76} }, df = { {0,0}, {0.09,-0.24}, {0.1667,0.50}, {0.40,0.46}, {0.6667,0} },
		px = { {0,-10}, {0.09,-14}, {0.1667,-13}, {0.40,-12} }, py = { {0,-26}, {0.09,-40}, {0.1667,18}, {0.40,17} }, cx = { {0,-18}, {0.09,-22}, {0.1667,-10}, {0.40,-10} }, cy = { {0,-18}, {0.09,-36}, {0.1667,32}, {0.40,30} }, cz = { {0,-2}, {0.09,-7}, {0.1667,6}, {0.40,6} },
		LAx = { {0,62}, {0.09,88}, {0.1667,-34}, {0.40,-30} }, LAz = { {0,2}, {0.1667,-26}, {0.40,-24} }, LE = { {0,78}, {0.09,40}, {0.1667,64}, {0.40,66} } } }
	local OVER_G = { {0, V(0.95,1.6,-0.9)}, {0.18, V(0.85,2.40,-0.25)}, {0.24, V(0.66,2.12,-1.05)}, {0.30, V(0.24,1.22,-1.42)}, {0.62, V(0.24,1.19,-1.38)}, {29/30, V(0.55,0.95,-1.2)} }
	local OVERARM = { LAx = { {0,70}, {0.18,126}, {0.30,-34}, {0.62,-30} }, LAz = { {0,-4}, {0.18,-10}, {0.30,-32}, {0.62,-30} }, LE = { {0,60}, {0.18,24}, {0.30,50}, {0.62,54} } }      -- the free arm of an overhead blow
	local function line(from, to, wide)      -- a straight weapon as points for the checks
		local out = {} for i = 0, 5 do table.insert(out, V(0, from + (to - from)*i/5, 0)) end
		for _, q in wide or {} do table.insert(out, q) end return out
	end
	local AIR = function(fallD) return { rise = { V(1.60, 0.35, -0.25), V(0.40, 0.20, -0.90) }, fall = { V(1.35, 2.35, -0.30), fallD, V(0, 0.8, -0.6) }, land = { V(1.00, 0.85, -1.42), V(-0.05, 0.12, -0.99), V(0, -1, -0.1) } } end
	-- one-hand paths
	local function across(w, high)      -- outside in, at the head
		return { {0, w.G}, {0.06, V(1.45,1.35,-0.60)}, {0.1333, V(1.50,1.70,0)}, {0.20, V(1.30,1.55 + high,-1.0)}, {0.2333, V(0.75,1.40 + high,-1.5)}, {0.30, V(-0.05,1.15 + high,-1.40)}, {0.50, V(-0.08,1.10 + high,-1.38)}, {0.80, w.G} },
			{ {0, w.D}, {0.06, V(0.25,0.95,0)}, {0.1333, V(0.55,0.45,0.70)}, {0.20, V(0.85,0.30,-0.45)}, {0.2333, V(0.10,0.12,-1)}, {0.30, V(-0.85,-0.05,-0.50)}, {0.50, V(-0.88,-0.05,-0.42)}, {0.80, w.D} }
	end
	local function backhand(w)
		return { {0, V(-0.05,1.15,-1.40)}, {0.1333, V(-0.18,1.10,-1.32)}, {0.20, V(0.15,1.25,-1.50)}, {0.2333, V(0.70,1.35,-1.50)}, {0.30, V(1.60,1.45,-0.85)}, {0.50, V(1.60,1.45,-0.80)}, {0.80, w.G} },
			{ {0, V(-0.85,-0.05,-0.50)}, {0.1333, V(-0.95,0.05,-0.25)}, {0.20, V(-0.60,0.10,-0.80)}, {0.2333, V(0.10,0.12,-1)}, {0.30, V(0.76,0.50,-0.42)}, {0.50, V(0.70,0.62,-0.36)}, {0.80, w.D} }
	end
	local function overhead(w)
		return { {0, V(1.30,1.70,-0.70)}, {0.18, V(1.15,2.45,-0.30)}, {0.24, V(0.95,2.15,-1.10)}, {0.30, V(0.60,0.80,-1.45)}, {0.62, V(0.60,0.77,-1.42)}, {29/30, w.G} },
			{ {0, V(0.30,0.88,0.15)}, {0.18, V(0.10,0.50,0.85)}, {0.24, V(0.05,0.95,-0.35)}, {0.30, V(-0.05,-0.12,-0.98)}, {0.62, V(-0.05,-0.12,-0.98)}, {29/30, w.D} }
	end
	local GUARD_ARM = { 46, 2, 86 }

	-- POLICE BATON: held out in front, tip at the enemy's face. The quickest of the five, a strike every 0.34 s.
	local N = { name = "Baton", s = -1, G = V(1.05, 0.45, -1.05), D = V(-0.12, 0.50, -0.86), E = V(0, -0.8, -0.5), dy = -0.46, cx = -10, cy = -12, LA = GUARD_ARM, lift = 0, pts = line(-0.6, 2.9) }
	N.jump = AIR(V(0.15, 0.70, 0.60))
	N.run = with(run, { hold = function(b) b.RA[3] += 8 b.LW, b.RW = 0, 0 return pose(b) end })      -- the war run's own fists
	do
		local g1, d1 = across(N, 0.10) local g2, d2 = backhand(N) local g3, d3 = overhead(N)
		-- Strike 2 is wound up behind the left shoulder (the user's own edit) and whipped around the front from there
		N.moves = {
			remake(SW1, "Strike1", 2/3, g1, d1, nil, {}),
			remake(SW2, "Strike2", 2/3, g2, { {0, V(-0.71,-0.08,0.70)}, {0.05, V(-0.65,-0.08,0.76)}, {0.10, V(-0.53,-0.08,0.84)}, {0.15, V(-0.86,-0.06,0.50)}, {0.20, V(-0.98,-0.05,-0.18)}, {0.25, V(-0.52,-0.08,-0.85)}, {0.30, V(0.30,0.20,-0.93)}, {0.35, V(0.76,0.48,-0.44)}, {0.50, V(0.70,0.62,-0.36)}, {0.80, N.D} }, nil, { give = 125, E = { {0, V(0.44,-0.82,0.36)}, {0.10, V(0.67,-0.65,0.36)}, {0.15, V(0.25,-0.91,0.32)}, {0.20, V(0.06,-1,-0.06)}, {0.25, V(0.24,-0.97,-0.05)}, {0.30, V(0.38,-0.92,-0.08)}, {0.35, V(0.35,-0.87,-0.35)}, {0.50, V(0.34,-0.73,-0.59)}, {0.80, V(0,-0.8,-0.5)} } }),
			remake(SW3, "Strike3", 2/3, g3, d3, nil, {}, OVERARM),
			remake(THRUST, "Jab", 0.8, { {0, V(1.30,0.10,-0.55)}, {0.09, V(1.80,0.75,-0.45)}, {0.13, V(1.61,1.15,-1.35)}, {0.1667, V(2.10,1.48,-1.25)}, {0.40, V(2.08,1.46,-1.25)}, {20/30, N.G} },
				{ {0, V(0.08,0.05,-1)}, {0.09, V(0.40,0.50,-1)}, {0.13, V(0.20,0.30,-1)}, {0.1667, V(0,0.12,-1)}, {0.40, V(0,0.13,-1)}, {20/30, N.D} }, nil, { free = true }),
			-- Draw: off the belt and whipped open with one flick down beside him, then up into the guard
			{ "Draw", 16/30, 0.32, nil, { dy = { {0,-0.70}, {0.07,-0.82}, {0.15,-0.40}, {0.23,-0.78}, {0.32,-0.74} }, df = { {0,-0.05}, {0.08,-0.08}, {0.23,0.16}, {0.32,0.14}, {0.5,0} }, Bh = { {0,0}, {0.14,0.2}, {0.23,0.8}, {0.34,0.6}, {0.48,0} },
				px = { {0,-10}, {0.07,-13}, {0.15,-2}, {0.23,-12}, {0.32,-11} }, py = { {0,-26}, {0.07,-30}, {0.15,-22}, {0.23,0} }, cx = { {0,-20}, {0.07,-24}, {0.15,2}, {0.23,-23}, {0.32,-21} }, cy = { {0,-26}, {0.07,-31}, {0.15,-24}, {0.23,8}, {0.32,8} }, cz = { {0,0}, {0.15,-5}, {0.23,5} },
				LAx = { {0,56}, {0.08,64}, {0.15,46}, {0.23,-8}, {0.32,-4} }, LAz = { {0,2}, {0.15,-18}, {0.23,-32} }, LE = { {0,80}, {0.15,64}, {0.23,54} } },
				{ {0, V(1.49,-0.08,0.67)}, {0.06, V(1.75,-0.02,0.11)}, {0.10, V(1.60,0.60,-0.66)}, {0.15, V(1.42,1.62,-1.05)}, {0.19, V(1.50,1.35,-1.30)}, {0.23, V(1.60,0.62,-1.15)}, {0.32, V(1.60,0.62,-1.13)}, {16/30, N.G} },
				{ {0, V(0.03,0.20,1.40)}, {0.06, V(0.08,-0.36,0.81)}, {0.10, V(0.52,-0.30,0.30)}, {0.15, V(0.40,0.88,-0.10)}, {0.19, V(0.35,0.55,-0.76)}, {0.23, V(0.34,-0.34,-0.88)}, {0.32, V(0.34,-0.34,-0.88)}, {16/30, N.D} }, nil, { free = true } },
		}
	end
	kit(N)

	-- TOMAHAWK: upright in front of the chest, blade to the enemy. Slow and brutal: the body goes with every chop.
	local M = { name = "Tomahawk", s = -1, G = V(1.0, 0.72, -1.15), D = V(-0.10, 0.90, -0.42), E = V(0, -0.4, -0.9), dy = -0.50, cx = -13, cy = -12, LA = GUARD_ARM, lift = 0, pts = line(-0.6, 2.0, { V(0,1.6,-0.66), V(0,2.1,-0.5), V(0,1.75,0.66) }) }
	M.jump, M.run = AIR(V(0.12, 0.60, 0.72)), N.run
	do
		local g1, d1 = across(M, 0) local g2, d2 = backhand(M) local g3, d3 = overhead(M)
		-- 1 comes down steeper than the baton: shoulder to knee
		g1[6], g1[7], d1[6], d1[7] = { 0.30, V(-0.05,0.95,-1.42) }, { 0.50, V(-0.08,0.92,-1.40) }, { 0.30, V(-0.72,-0.20,-0.66) }, { 0.50, V(-0.76,-0.20,-0.60) }
		g2[1], d2[1] = { 0, V(-0.08,0.95,-1.40) }, { 0, V(-0.80,-0.15,-0.58) }
		g3[4], g3[5], d3[4], d3[5] = { 0.30, V(0.60,1.10,-1.42) }, { 0.62, V(0.60,1.07,-1.40) }, { 0.30, V(-0.05,0.04,-1) }, { 0.62, V(-0.05,0.04,-1) }
		M.moves = {
			remake(SW1, "Chop1", 13/12, g1, d1),
			remake(SW2, "Chop2", 13/12, g2, d2, nil, { give = 125 }),
			remake(SW3, "Chop3", 13/12, g3, d3, nil, {}, OVERARM),
			-- Hook: dropped behind the hip, ripped up under the chin
			remake(HEAVY, "Hook", 0.85, { {0, M.G}, {0.16, V(1.60,0.70,-0.50)}, {0.28, V(1.66,0.80,-0.10)}, {0.34, V(1.62,0.82,-0.80)}, {0.40, V(1.05,0.90,-1.45)}, {0.48, V(0.65,2.10,-1.15)}, {0.80, V(0.63,2.08,-1.12)}, {36/30, M.G} },
				{ {0, M.D}, {0.10, V(0.35,0.90,0.10)}, {0.16, V(0.50,0.50,0.70)}, {0.28, V(0.35,-0.35,0.87)}, {0.34, V(0.40,-0.85,-0.20)}, {0.40, V(0.10,-0.10,-1)}, {0.48, V(-0.30,0.88,-0.35)}, {0.80, V(-0.32,0.92,-0.20)}, {36/30, M.D} }, { 0.28, 0.48 }, { free = true }),
			-- Draw: off the belt, tossed once round in the fingers in front of him, caught as he sinks into the guard
			{ "Draw", 18/30, 0.40, nil, { dy = { {0,-0.72}, {0.07,-0.86}, {0.20,-0.36}, {0.32,-0.40}, {0.42,-0.70}, {0.50,-0.62} }, df = { {0,-0.05}, {0.08,-0.10}, {0.22,0.10}, {0.42,0.06}, {0.58,0} },
				px = { {0,-10}, {0.07,-14}, {0.20,-2}, {0.32,-3}, {0.42,-9} }, py = { {0,-26}, {0.07,-32}, {0.20,-8}, {0.42,-16} }, cx = { {0,-20}, {0.07,-26}, {0.20,-2}, {0.32,-4}, {0.42,-19} }, cy = { {0,-26}, {0.07,-32}, {0.20,2}, {0.32,0}, {0.42,-12} },
				LAx = { {0,56}, {0.08,64}, {0.20,30}, {0.42,54} }, LAz = { {0,2}, {0.20,-22}, {0.42,0} }, LE = { {0,84}, {0.20,70}, {0.42,86} } },
				{ {0, V(1.49,-0.08,0.67)}, {0.06, V(1.75,-0.02,0.11)}, {0.10, V(1.60,0.47,-0.66)}, {0.17, V(1.25,1.25,-1.38)}, {0.32, V(1.20,1.38,-1.38)}, {0.42, V(1.02,0.62,-1.20)}, {18/30, M.G} },
				{ {0, V(0.03,0.20,1.40)}, {0.06, V(0.08,-0.36,0.81)}, {0.10, V(0.52,-0.30,0.30)}, {0.17, V(0.35,0.88,-0.30)}, {0.32, V(0.35,0.88,-0.30)}, {0.42, V(-0.08,0.88,-0.46)}, {18/30, M.D} }, nil,
				{ free = true, twirl = { at = 0.25, axis = V(0, 0.15, -1), deg = { {0,0}, {0.13,0}, {0.17,40}, {0.33,335}, {0.38,360}, {1,360} } } } },
		}
	end
	kit(M)

	-- CROWBAR: both hands at the right shoulder, hook forward. A blow every 0.44 s.
	local C = { name = "Crowbar", s = -1, hold = 0.50, G = B.G, D = B.D, E = B.E, dy = -0.42, cx = -10, cy = -14, LA = B.LA, lift = 0.05, jump = B.jump, ride = V(0, 0.22, -0.15), pts = line(-0.94, 2.6, { V(0,2.6,-0.6) }) }
	-- Run: the bar carried upright beside the shoulder (the user's own edit), its head swaying with the steps. The bat runs the same way.
	C.run = with(B.run, { hold = function(b, p)
		local step, side = cos(4*pi*(p - 0.16)), cos(2*pi*(p - 0.10))
		return heftPose(b, V(1.36, 0.92 + 0.08*step, -0.90 + 0.12*side), V(0.13 + 0.13*cos(2*pi*(p - 0.42)), 0.97, -0.17 - 0.04*step), V(-0.12, -0.16, -0.97))
	end })
	C.moves = {
		remake(named(X.moves, "Chop1"), "Swing1", 0.7, { {0, C.G}, {0.20, V(1.05,1.95,-0.15)}, {0.25, V(0.80,1.88,-0.95)}, {0.30, V(0.32,1.25,-1.45)}, {0.40, V(-0.10,0.82,-1.38)}, {0.66, V(-0.12,0.80,-1.35)}, {1, C.G} },
			{ {0, C.D}, {0.20, V(0.35,0.55,0.75)}, {0.25, V(0.40,0.85,-0.30)}, {0.30, V(0,0.10,-1)}, {0.40, V(-0.88,-0.18,-0.42)}, {0.66, V(-0.92,-0.18,-0.32)}, {1, C.D} }, nil, { hold = 0.50 }),
		remake(named(X.moves, "Chop2"), "Swing2", 0.7, { {0, V(-0.12,0.82,-1.36)}, {0.18, V(-0.14,0.95,-1.32)}, {0.24, V(0.10,1.02,-1.45)}, {0.30, V(0.42,1.08,-1.46)}, {0.40, V(1.02,1.18,-1.20)}, {0.66, V(1.04,1.16,-1.15)}, {1, C.G} },
			{ {0, V(-0.93,-0.14,-0.30)}, {0.18, V(-0.98,0.04,0.05)}, {0.24, V(-0.75,0.05,-0.65)}, {0.30, V(0.10,0.05,-1)}, {0.40, V(0.95,0.14,-0.25)}, {0.66, V(0.90,0.34,-0.14)}, {0.82, V(0.72,0.68,0)}, {1, C.D} }, nil, { hold = 0.50, give = 125 }),
		remake(SW3, "Swing3", 0.83, OVER_G, nil, nil, { hold = 0.50 }),
		remake(HEAVY, "Hook", 0.75, nil, nil, nil, with(HEAVY[9], { hold = 0.50 })),
		-- Draw: ripped off the belt one-handed, up in one short arc and smacked into the left palm
		{ "Draw", 18/30, 0.38, nil, { dy = { {0,-0.68}, {0.07,-0.82}, {0.18,-0.28}, {0.27,-0.70}, {0.38,-0.58} }, df = { {0,-0.05}, {0.08,-0.10}, {0.19,0.10}, {0.27,0.10}, {0.55,0} },
			px = { {0,-10}, {0.07,-14}, {0.18,1}, {0.27,-10}, {0.38,-8} }, py = { {0,-26}, {0.07,-32}, {0.18,-10}, {0.27,-20} }, cx = { {0,-20}, {0.07,-26}, {0.18,5}, {0.27,-18}, {0.38,-14} }, cy = { {0,-26}, {0.07,-32}, {0.18,-6}, {0.27,-18}, {0.38,-16} },
			LAx = { {0,54}, {0.08,64}, {0.18,40} }, LAz = { {0,2}, {0.18,-10} }, LE = { {0,84}, {0.18,70} } },
			{ {0, V(1.72,-0.04,0.45)}, {0.06, V(1.85,0.02,0.09)}, {0.11, V(1.85,0.70,-0.60)}, {0.15, V(1.35,1.35,-1.15)}, {0.20, V(0.90,1.45,-1.20)}, {0.27, V(0.47,0.82,-1.06)}, {0.38, V(0.46,0.96,-1.08)}, {18/30, C.G} },
			{ {0, V(-0.10,0.55,0.95)}, {0.06, V(0.30,0.20,0.90)}, {0.11, V(0.90,0.02,0.10)}, {0.15, V(0.62,0.40,-0.65)}, {0.20, V(0.45,0.85,-0.25)}, {0.27, V(0.34,0.88,0.20)}, {0.38, C.D}, {18/30, C.D} }, nil,
			{ free = true, hold = 0.50, grab = { {0,0}, {0.17,0}, {0.27,1}, {1,1} } } },
	}
	kit(C)

	-- FOLDING SHOVEL: carried at the shoulder like an axe, both hands far apart. Swung flat, chopped, and thrust like a spear.
	local F = { name = "Shovel", s = -1, settle = 0.30, hold = 0.72, G = V(0.50, 0.98, -1.10), D = V(0.38, 0.88, 0.16), E = V(0.1, 0.1, -1), dy = -0.44, cx = -10, cy = -12, LA = B.LA, lift = 0.03, ride = V(0, 0.35, -0.20), jump = { rise = X.jump.rise, fall = X.jump.fall, land = { V(0.20,1.05,-1.38), V(0.05,0.20,-0.98), V(0,-1,-0.1) } }, pts = line(-1.18, 2.5, { V(-0.1,2,0.45), V(-0.1,2,-0.45) }) }
	F.run = with(X.run, { hold = function(b, p)
		local step, side = cos(4*pi*(p - 0.16)), cos(2*pi*(p - 0.10))
		return heftPose(b, V(0.55 + 0.04*side, 0.85 + 0.07*step, -1.15), V(0.66, 0.68 + 0.04*step, -0.22), F.E, 0.72)
	end })
	F.moves = {
		remake(SW1, "Swing1", 1, { {0, F.G}, {0.1333, V(0.95,1.45,-0.85)}, {0.20, V(0.70,1.32,-1.30)}, {0.2333, V(0.34,1.22,-1.50)}, {0.30, V(-0.10,1.08,-1.45)}, {0.50, V(-0.12,1.06,-1.42)}, {0.80, F.G} },
			{ {0, F.D}, {0.1333, V(0.50,0.45,0.72)}, {0.20, V(0.82,0.25,-0.50)}, {0.2333, V(0.10,0.12,-1)}, {0.30, V(-0.97,-0.05,0.05)}, {0.50, V(-0.97,-0.06,0.22)}, {0.80, F.D} }, nil, { hold = 0.72 }),
		remake(SW2, "Swing2", 1, { {0, V(-0.12,1.06,-1.42)}, {0.1333, V(-0.10,1.12,-1.36)}, {0.20, V(0.15,1.14,-1.46)}, {0.2333, V(0.46,1.16,-1.48)}, {0.30, V(1.06,1.22,-1.22)}, {0.50, V(1.08,1.20,-1.18)}, {0.80, F.G} },
			{ {0, V(-0.97,-0.06,0.22)}, {0.1333, V(-0.93,0.20,0.28)}, {0.20, V(-0.80,0.15,-0.58)}, {0.2333, V(0.05,0.08,-1)}, {0.30, V(0.96,0.15,-0.22)}, {0.50, V(0.96,0.20,-0.10)}, {0.80, F.D} }, nil, { hold = 0.72, give = 125 }),
		remake(named(X.moves, "Chop3"), "Chop", 0.79, { {0, F.G}, {0.13, V(0.70,1.00,-1.10)}, {0.26, V(0.90,2.35,-0.30)}, {0.33, V(0.62,2.12,-1.05)}, {0.40, V(0.20,1.20,-1.42)}, {0.86, V(0.20,1.18,-1.38)}, {38/30, F.G} },
			{ {0, F.D}, {0.13, V(0.45,0.80,-0.10)}, {0.26, V(0.12,0.45,0.88)}, {0.33, V(0.03,1,-0.20)}, {0.40, V(0,0.13,-0.99)}, {0.86, V(0,0.12,-0.99)}, {38/30, F.D} }, nil, { hold = 0.72 }),
		remake(THRUST, "Thrust", 1.2, { {0, V(0.30,0.75,-1.12)}, {0.09, V(0.05,0.95,-1.10)}, {0.13, V(0.18,0.98,-1.34)}, {0.1667, V(0.32,1.02,-1.55)}, {0.40, V(0.32,1.00,-1.53)}, {20/30, F.G} },
			{ {0, V(0.21,0.60,-0.80)}, {0.09, V(0.80,0.42,-0.76)}, {0.13, V(0.46,0.25,-0.90)}, {0.1667, V(0.10,0.08,-1)}, {0.40, V(0.10,0.10,-1)}, {20/30, F.D} }, nil, { free = true, hold = 0.72 }),
		-- Draw: off the belt, both hands on it and one short thrust straight ahead, then back to the shoulder
		{ "Draw", 20/30, 0.38, nil, { dy = { {0,-0.70}, {0.08,-0.86}, {0.22,-0.74}, {0.36,-0.70} }, df = { {0,-0.06}, {0.10,-0.16}, {0.22,0.32}, {0.36,0.28}, {0.62,0} }, F = { {0,0.56}, {0.10,0.56}, {0.21,1.06}, {0.40,1.04}, {0.58,0.56} }, Fy = { {0,0.25}, {0.10,0.25}, {0.155,0.38}, {0.21,0.25}, {0.40,0.25}, {0.49,0.36}, {0.58,0.25} }, Bh = { {0,0}, {0.12,0.1}, {0.22,1}, {0.38,0.8}, {0.58,0} },
			px = { {0,-10}, {0.08,-14}, {0.22,-12}, {0.36,-11} }, py = { {0,-26}, {0.10,-36}, {0.22,14}, {0.36,12} }, cx = { {0,-20}, {0.08,-25}, {0.22,-11}, {0.36,-9} }, cy = { {0,-26}, {0.10,-34}, {0.22,24}, {0.36,21} }, cz = { {0,0}, {0.10,-5}, {0.22,4} },
			LAx = { {0,52}, {0.08,60}, {0.16,40} }, LAz = { {0,2}, {0.16,0} }, LE = { {0,84}, {0.16,70} } },
			{ {0, V(1.72,-0.04,0.45)}, {0.06, V(1.80,-0.02,0.11)}, {0.12, V(1.60,0.42,-0.60)}, {0.18, V(1.05,0.72,-0.95)}, {0.25, V(0.55,1.10,-1.60)}, {0.38, V(0.55,1.07,-1.57)}, {20/30, F.G} },
			{ {0, V(-0.10,0.55,0.95)}, {0.06, V(0.30,0.20,0.90)}, {0.12, V(0.92,0.05,0.05)}, {0.18, V(0.45,0.28,-0.85)}, {0.25, V(0,0.22,-0.97)}, {0.38, V(0,0.24,-0.97)}, {20/30, F.D} }, nil,
			{ free = true, hold = 0.72, grab = { {0,0}, {0.10,0}, {0.24,1}, {1,1} } } },
	}
	kit(F)

	-- BASEBALL BAT: lying on the right shoulder in one hand, the other on the hip, chin up. Everything about him says "come on then".
	-- Both hands go on for the swings.
	local T = { name = "Bat", s = -1, G = V(1.38, 1.50, -0.98), D = V(0.21, 0.56, 0.80), E = V(0, 0.8, -0.5), dy = -0.20, cx = 0, cy = -8, LA = { -6, -12, 22 }, lift = 0, jump = B.jump, pts = line(-0.63, 4.4, { V(0,4.2,0.2), V(0,4.2,-0.2) }) }
	local function atHip(p)      -- the back of the hand against the hip, elbow out
		local to, fore = world(p).LowerTorso * V(-1.02, 0.28, -0.18), nil
		local chest, wrist = chestOf(p), to
		for _ = 1, 4 do
			p.LeftUpperArm, p.LeftLowerArm, fore = solveArm(chest, -1, wrist, chest.Rotation * V(-1, -0.15, 0.55))
			wrist = to - fore.UpVector * -0.20
		end
		p.LeftHand = CFrame.identity
		return p
	end
	-- two taps of the bat on the shoulder, a slow roll of the neck, the weight going from one leg to the other
	local tap = curve { {0,0}, {0.70,0}, {0.86,1}, {1.0,0}, {1.10,0.12}, {1.20,0}, {1.36,0.8}, {1.50,0}, {1.60,0.08}, {1.70,0}, {4,0} }
	local neck = curve { {0,8}, {1.9,8}, {2.35,-11}, {2.75,-9}, {3.3,9}, {4,8} }
	T.stand = function(t)
		local b, w1, k = sway(t), sway(t, 0, 1), tap(t)
		return atHip(heftPose({ dy = T.dy + 0.02*b, dx = 0.07*w1, pelvis = { 1, -18, 5 + 2*w1 }, chest = { 5 + 1.6*b - 3*k, -8 - 1.5*sway(t, 0.4, 1), -7 - 2*w1 }, chestY = 0.02*b, head = { 3 - 1.5*b + 4*k, 25 + 3*sway(t, 0.9, 1), neck(t) },
			L = { x = -0.66, f = 0.44, y = ANKLE, pitch = 0, yaw = 16 }, R = { x = 0.72, f = -0.30, y = ANKLE, pitch = 0, yaw = -38 } },
			T.G + V(0, 0.10*k, -0.10*k), T.D + V(0, 0.34*k, -0.10*k)))
	end
	T.E = (world(T.stand(0)).RightHand * GRIP).Rotation * EDGE      -- the way the wrist holds it by itself
	-- Walk: a swagger. The shoulders roll with the steps, the bat rides on one of them, the free arm swings loose
	T.walk = walk(-2, -8, function(b, p, heave, beat)
		b.chest[3] += 5*beat b.head[3] = (b.head[3] or 0) - 3*beat
		b.pelvis[3] += 2.5*beat
		b.LA, b.LE, b.LW = { 8 - 30*beat, 0, -13 }, 26 - 8*beat, 6
		return heftPose(b, T.G + V(0, 0.05*heave, 0), T.D + V(0, 0.05*heave, 0))
	end)
	T.run = C.run
	T.moves = {
		remake(SW1, "Swing1", 13/12, nil, nil, nil, { hold = 0.45 }),
		remake(SW2, "Swing2", 13/12, nil, nil, nil, { hold = 0.45, give = 125 }),
		remake(SW3, "Swing3", 13/12, OVER_G, nil, nil, { hold = 0.46 }),
		remake(HEAVY, "Heavy", 13/12),
		-- Draw: dragged up from behind him, one lazy arc through the front and dropped on the shoulder, where it bounces once
		{ "Draw", 20/30, 0.52, nil, { dy = { {0,-0.62}, {0.08,-0.78}, {0.24,-0.10}, {0.36,-0.36}, {0.46,-0.20} }, df = { {0,-0.06}, {0.09,-0.10}, {0.24,0.10}, {0.40,0} },
			px = { {0,-10}, {0.08,-14}, {0.24,3}, {0.36,-5}, {0.48,0} }, py = { {0,-26}, {0.08,-34}, {0.22,-8}, {0.36,-18} }, cx = { {0,-18}, {0.08,-25}, {0.24,8}, {0.36,-6}, {0.46,3} }, cy = { {0,-26}, {0.08,-34}, {0.22,2}, {0.36,-10} }, cz = { {0,0}, {0.10,-6}, {0.24,4}, {0.36,-4} },
			LAx = { {0,46}, {0.08,58}, {0.24,-6}, {0.40,-10} }, LAz = { {0,-4}, {0.24,-36}, {0.40,-16} }, LE = { {0,60}, {0.24,34}, {0.40,24} } },
			{ {0, V(1.72,0.05,0.30)}, {0.08, V(1.80,0.10,0.15)}, {0.14, V(1.95,0.45,-0.35)}, {0.20, V(1.70,1.00,-1.15)}, {0.27, V(1.42,1.75,-1.10)}, {0.36, T.G - V(0,0.06,0)}, {0.44, T.G + V(0,0.06,0)}, {0.52, T.G}, {20/30, T.G} },
			{ {0, V(0.28,-0.30,0.90)}, {0.08, V(0.42,-0.26,0.86)}, {0.14, V(0.97,-0.10,0.05)}, {0.20, V(0.55,0.25,-0.80)}, {0.27, V(0.20,0.95,-0.20)}, {0.36, T.D}, {0.44, T.D + V(0,0.16,0)}, {0.52, T.D}, {20/30, T.D} }, nil, { free = true } },
		-- Spin: three turns over the head like a helicopter, then the called shot: the bat levelled at you, held, and back on the shoulder
		{ "Spin", 90/30, 2.62, nil, { dy = { {0,-0.20}, {0.30,-0.10}, {1.10,-0.10}, {1.40,-0.56}, {2.00,-0.50}, {2.44,-0.32}, {2.62,-0.20} }, df = { {0,0}, {1.15,0}, {1.40,0.16}, {2.05,0.14}, {2.5,0} }, F = { {0,0.46}, {1.18,0.46}, {1.38,0.84}, {2.10,0.82}, {2.40,0.46} }, Fy = { {0,0.25}, {1.18,0.25}, {1.28,0.50}, {1.38,0.25}, {2.10,0.25}, {2.25,0.40}, {2.40,0.25} }, Bh = { {0,0}, {1.38,0.6}, {2.05,0.5}, {2.40,0} },
			px = { {0,1}, {0.35,3}, {1.10,3}, {1.40,-7}, {2.05,-6}, {2.62,1} }, py = { {0,-18}, {0.35,-8}, {1.10,-8}, {1.40,-4}, {2.05,-4}, {2.62,-18} }, cx = { {0,5}, {0.35,8}, {1.10,8}, {1.40,-8}, {2.05,-6}, {2.62,5} }, cy = { {0,-8}, {0.35,-4}, {1.10,-6}, {1.40,22}, {2.05,20}, {2.62,-8} }, cz = { {0,-7}, {0.35,-9}, {1.10,-9}, {1.40,2}, {2.05,2}, {2.62,-7} },
			LAx = { {0,-10}, {0.40,-16}, {1.10,-16}, {1.42,-26}, {2.62,-16} }, LAz = { {0,-20}, {0.40,-44}, {1.10,-44}, {1.42,-34}, {2.62,-30} }, LE = { {0,60}, {0.40,34}, {1.42,40}, {2.62,64} } },
			{ {0, T.G}, {0.34, V(1.30,2.90,-0.45)}, {1.12, V(1.30,2.90,-0.45)}, {1.40, V(1.05,1.45,-1.60)}, {1.70, V(1.05,1.52,-1.62)}, {2.02, V(1.05,1.46,-1.60)}, {2.26, V(1.30,2.00,-1.00)}, {2.44, T.G - V(0,0.05,0)}, {2.52, T.G + V(0,0.07,0)}, {2.62, T.G}, {3.0, T.G} },
			{ {0, T.D}, {0.18, V(0.40,0.90,0.30)}, {0.34, V(0.86,0.30,-0.40)}, {1.12, V(0.86,0.30,-0.40)}, {1.40, V(0.0,0.10,-1)}, {1.70, V(-0.02,0.16,-1)}, {2.02, V(0.0,0.12,-1)}, {2.26, V(0.15,1,-0.05)}, {2.44, T.D}, {2.52, T.D + V(0,0.14,0)}, {2.62, T.D}, {3.0, T.D} }, nil,
			{ free = true, twirl = { at = 0.7, axis = V(0, 1, 0), deg = { {0,0}, {0.28,0}, {0.40,70}, {1.06,1010}, {1.18,1080}, {3.0,1080} } } } },
	}
	kit(T)

	-- final hand and weapon paths, tuned so the long shafts stay out of the body and both hands reach them
	local function tune(w, name, G, D) local m = named(w.moves, name) m[6], m[7] = G, D end

	-- FIRE AXE: across the chest, right hand at the end of the shaft, left hand up near the head. The left hand slides down for every
	-- blow and back up after it. The first blow comes off the left shoulder, where the head already is.
	local A1 = { name = "Axe", s = -1, mid = 1.50, midSlide = { V(0.80, 0.58, -1.00), V(-0.67, 0.73, -0.13), V(-0.69, 0.08, -0.72) }, midDive = { V(0.83, 0.84, -1.40), V(0.94, 0.30, 0.14), V(-0.09, 0.86, -0.50) }, hold = -1.25, G = V(0.57, 0.52, -0.97), D = V(-0.60, 0.72, -0.29), E = V(-0.25, -0.27, -0.58), dy = -0.48, cx = -12, cy = -12, LA = X.LA, lift = 0.02, ride = V(0, 0.15, -0.20), up = { V(-0.72, 0.55, -0.45), V(-0.70, 0.62, -0.35) }, low = V(-0.60, 0.72, -0.29),
		pts = line(-1.1, 3.9, { V(0,3.84,-1.0), V(0,3.0,-0.9), V(0,4.1,0.9) }) }
	A1.jump = { rise = X.jump.rise, fall = X.jump.fall, land = { V(0.57, 0.42, -1.08), V(-0.60, 0.70, -0.34), A1.E } }
	A1.run = with(X.run, { hold = function(b, p)
		local step, side = cos(4*pi*(p - 0.16)), cos(2*pi*(p - 0.10))
		return heftPose(b, V(0.57 + 0.04*side, 0.54 + 0.07*step, -0.99), V(-0.60, 0.73 + 0.04*step, -0.30), A1.E, -1.25)
	end })
	do
		local UP, LOW, home = -1.25, -0.42, function(t0, t1, T) return { {0,-1.25}, {t0,-0.42}, {t1,-0.42}, {T,-1.25} } end
		A1.moves = {
			-- 1: off the left shoulder, down to the right hip
			remake(named(X.moves, "Chop2"), "Chop1", 1, { {0, A1.G}, {0.18, V(0.05,1.45,-1.10)}, {0.24, V(0.28,1.45,-1.36)}, {0.30, V(0.60,1.12,-1.44)}, {0.40, V(1.12,0.62,-1.10)}, {0.66, V(1.14,0.60,-1.05)}, {1, A1.G} },
				{ {0, A1.D}, {0.18, V(-0.72,0.55,0.42)}, {0.24, V(-0.62,0.75,-0.35)}, {0.30, V(0.05,0.12,-1)}, {0.40, V(0.80,-0.20,-0.30)}, {0.66, V(0.82,-0.20,-0.18)}, {1, A1.D} }, nil, { give = 125, regrip = home(0.16, 0.66, 1), grab = { {0,1}, {0.25,1}, {0.37,0}, {0.72,0}, {0.90,1}, {1,1} } },
				{ LAx = { {0,20}, {0.30,-10}, {0.45,-30}, {0.80,-10}, {1,10} }, LAz = { {0,-30}, {0.40,-40}, {1,-24} }, LE = { {0,60}, {0.40,44}, {1,64} }, F = { {0,0.56}, {0.16,0.54}, {0.27,1.05}, {0.70,1.05}, {0.92,0.56} }, Fy = { {0,0.25}, {0.14,0.32}, {0.21,0.50}, {0.27,0.25}, {0.70,0.25}, {0.81,0.38}, {0.92,0.25} }, dy = { {0,-0.48}, {0.18,-0.36}, {0.32,-0.84}, {0.66,-0.78} }, cx = { {0,-12}, {0.18,2}, {0.30,-16}, {0.40,-26}, {0.66,-24} }, cy = { {0,-12}, {0.18,34}, {0.30,2}, {0.40,-32}, {0.66,-29} }, py = { {0,-18}, {0.18,10}, {0.30,-6}, {0.40,-24}, {0.66,-22} } }),
			-- 2: hauled back flat, right to left
			remake(named(X.moves, "Chop1"), "Chop2", 1, { {0, V(1.12,0.62,-1.08)}, {0.20, V(1.10,1.35,-0.70)}, {0.25, V(0.88,1.38,-1.15)}, {0.30, V(0.42,1.22,-1.44)}, {0.40, V(-0.08,1.00,-1.28)}, {0.66, V(-0.10,0.98,-1.24)}, {1, A1.G} },
				{ {0, V(0.80,-0.20,-0.20)}, {0.20, V(0.62,0.30,0.72)}, {0.25, V(0.92,0.22,-0.20)}, {0.30, V(0.05,0.10,-1)}, {0.40, V(-0.95,0,-0.10)}, {0.66, V(-0.96,0,0.05)}, {1, A1.D} }, nil, { give = 125, regrip = { {0,-0.42}, {0.66,-0.42}, {1,-1.25} }, grab = { {0,0}, {0.19,0}, {0.32,1}, {1,1} } },
				{ LAx = { {0,-20}, {0.18,60}, {0.32,40} }, LAz = { {0,-36}, {0.18,-24} }, LE = { {0,50}, {0.18,40} }, cy = { {0,-30}, {0.20,-38}, {0.30,4}, {0.40,30}, {0.66,27} }, py = { {0,-22}, {0.20,-32}, {0.30,4}, {0.40,18}, {0.66,16} }, F = { {0,1.05}, {0.70,1.05}, {0.92,0.56} }, Fy = { {0,0.25}, {0.70,0.25}, {0.81,0.38}, {0.92,0.25} }, dy = { {0,-0.78}, {0.18,-0.60}, {0.32,-0.78}, {0.66,-0.72} } }),
			-- 3: over the head and through whatever stands there
			remake(named(X.moves, "Chop3"), "Chop3", 1, { {0, A1.G}, {0.13, V(0.60,0.75,-1.10)}, {0.26, V(0.18,2.42,-0.82)}, {0.33, V(0.20,2.16,-1.10)}, {0.40, V(0.22,1.42,-1.42)}, {0.86, V(0.22,1.39,-1.38)}, {38/30, A1.G} },
				{ {0, A1.D}, {0.13, V(-0.30,0.85,-0.40)}, {0.26, V(0.02,0.50,0.86)}, {0.33, V(0.03,1,-0.20)}, {0.40, V(0,0.10,-1)}, {0.86, V(0,0.10,-1)}, {38/30, A1.D} }, nil, { regrip = home(0.18, 0.86, 38/30) }),
			-- Spin: a full turn on the lead foot
			remake(named(X.moves, "Spin"), "Spin", 1, { {0, A1.G}, {0.20, V(1.05,1.05,-1.05)}, {0.32, V(0.92,1.08,-1.28)}, {0.52, V(0.70,1.06,-1.35)}, {0.64, V(-0.05,1.00,-1.28)}, {0.80, V(-0.07,0.98,-1.24)}, {38/30, A1.G} },
				{ {0, A1.D}, {0.08, V(-0.10,0.85,-0.60)}, {0.14, V(0.65,0.50,-0.10)}, {0.20, V(0.60,0.12,0.78)}, {0.32, V(0.85,0.02,0.30)}, {0.52, V(0.75,0,-0.66)}, {0.64, V(-0.97,-0.02,-0.05)}, {0.80, V(-0.98,-0.02,0.10)}, {38/30, A1.D} }, nil, { regrip = home(0.18, 0.80, 38/30), grab = { {0,1}, {0.05,1}, {0.16,0}, {0.48,0}, {0.62,1}, {38/30,1} }, turn = named(X.moves, "Spin")[9].turn }),
			-- Draw: reached for over the shoulder, torn off the back in one arc and slapped into the left hand
			{ "Draw", 22/30, 0.44, nil, { dy = { {0,-0.62}, {0.08,-0.74}, {0.20,-0.16}, {0.33,-0.86}, {0.44,-0.68} }, df = { {0,-0.05}, {0.09,-0.10}, {0.20,0}, {0.33,0.14}, {0.44,0.10}, {0.7,0} },
				px = { {0,-8}, {0.08,-12}, {0.20,4}, {0.33,-12}, {0.44,-9} }, py = { {0,-26}, {0.08,-30}, {0.20,-16}, {0.33,-16} }, cx = { {0,-12}, {0.08,-18}, {0.20,12}, {0.33,-26}, {0.44,-20} }, cy = { {0,-24}, {0.08,-30}, {0.20,-14}, {0.33,-8}, {0.44,-10} }, cz = { {0,4}, {0.08,8}, {0.20,-5}, {0.33,0} },
				LAx = { {0,60}, {0.08,72}, {0.20,70} }, LAz = { {0,-2}, {0.20,-8} }, LE = { {0,74}, {0.20,56} } },
				{ {0, V(1.30,1.95,0.45)}, {0.07, V(1.34,1.98,0.46)}, {0.13, V(1.45,2.35,0.10)}, {0.18, V(1.30,2.45,-0.35)}, {0.24, V(1.05,1.85,-1.15)}, {0.33, V(0.60,0.36,-1.04)}, {0.44, V(0.57,0.54,-0.98)}, {22/30, A1.G} },
				{ {0, V(-0.80,-0.52,0.30)}, {0.07, V(-0.78,-0.55,0.30)}, {0.13, V(-0.25,-0.45,0.86)}, {0.18, V(0.05,0.35,0.93)}, {0.24, V(-0.05,0.98,0.10)}, {0.33, V(-0.60,0.68,-0.38)}, {0.44, A1.D}, {22/30, A1.D} }, nil,
				{ free = true, hold = -1.25, grab = { {0,0}, {0.13,0}, {0.38,1}, {1,1} } } },
		}
	end
	tune(A1, "Chop1", { {0, A1.G}, {0.18, V(0.13,1.64,-1.70)}, {0.24, V(-0.10,1.52,-1.31)}, {0.3, V(0.90,0.52,-1.29)}, {0.4, V(1.41,0.81,-1.34)}, {0.66, V(1.35,0.61,-0.96)}, {1, A1.G} },
		{ {0, A1.D}, {0.18, V(-0.72,0.45,0.52)}, {0.24, V(-0.77,0.49,0.41)}, {0.3, V(-0.19,0.08,-0.98)}, {0.4, V(0.82,-0.23,-0.53)}, {0.66, V(0.29,-0.02,-0.96)}, {1, A1.D} })
	tune(A1, "Chop2", { {0, V(0.92,0.74,-1.26)}, {0.2, V(0.95,1.15,-0.49)}, {0.25, V(1.13,1.08,-1.20)}, {0.3, V(0.19,1.41,-1.56)}, {0.4, V(-0.22,1.11,-1.44)}, {0.66, V(0.05,0.86,-1.38)}, {1, A1.G} },
		{ {0, V(0.91,0.20,0.35)}, {0.2, V(0.13,0.69,0.71)}, {0.25, V(0.81,0.55,0.19)}, {0.3, V(-0.09,0.23,-0.97)}, {0.4, V(-0.99,0.01,-0.10)}, {0.66, V(-0.86,0.44,-0.25)}, {1, A1.D} })
	tune(A1, "Chop3", { {0, A1.G}, {0.13, V(0.44,0.89,-1.26)}, {0.26, V(-0.01,2.38,-1.03)}, {0.33, V(0.33,1.99,-1.13)}, {0.4, V(0.07,1.23,-1.45)}, {0.86, V(0.22,1.25,-1.18)}, {1.26667, A1.G} },
		{ {0, A1.D}, {0.13, V(-0.30,0.85,-0.40)}, {0.26, V(0.26,0.68,0.68)}, {0.33, V(-0.35,0.90,-0.24)}, {0.4, V(0.00,0.10,-1.00)}, {0.86, V(0.00,0.10,-1.00)}, {1.26667, A1.D} })
	tune(A1, "Spin", { {0, A1.G}, {0.2, V(1.53,0.71,-1.54)}, {0.32, V(0.40,1.05,-1.33)}, {0.52, V(1.04,0.81,-1.53)}, {0.64, V(0.42,0.54,-1.40)}, {0.8, V(0.09,0.58,-1.12)}, {1.26667, A1.G} },
		{ {0, A1.D}, {0.08, V(-0.41,0.75,-0.52)}, {0.14, V(0.61,0.79,0.04)}, {0.2, V(0.72,0.34,0.60)}, {0.32, V(1.00,-0.07,-0.00)}, {0.52, V(0.27,0.39,-0.88)}, {0.64, V(-0.87,0.34,0.35)}, {0.8, V(-0.76,0.03,0.65)}, {1.26667, A1.D} })
	kit(A1)

	-- SLEDGEHAMMER: the head hangs low in front, too heavy to hold up. Every blow heaves it off the floor first.
	local S1 = { name = "Blunt", s = -1, mid = 1.45, midSlide = { V(1.07, 0.90, -1.20), V(-0.91, 0.40, 0.02), V(-0.37, -0.60, -0.71) }, midDive = { V(0.67, 0.90, -1.13), V(0.89, 0.42, 0.19), V(0.39, 0.79, -0.47) }, hold = 0.66, G = V(0.21, 0.05, -0.90), D = V(0.49, -0.27, -0.89), E = V(-0.78, -0.56, 0.16), dy = -0.54, cx = -18, cy = -16, LA = B.LA, lift = 0.02, low = V(0.49, 0.20, -0.86), ride = V(0, 0.15, -0.20), up = { V(-0.65, 0.60, -0.50), V(-0.20, 0.45, -0.88) },
		pts = line(-1.2, 4.1, { V(0,3.75,-0.5), V(0,3.75,0.5) }) }
	S1.jump = { rise = B.jump.rise, fall = B.jump.fall, land = { V(0.30, 0.55, -1.20), V(0.42, 0.20, -0.90), S1.E } }
	-- Walk: the bat's swagger with both hands on the handle, the head riding behind the right shoulder
	S1.walk = walk(-2, -8, function(b, p, heave, beat)
		b.chest[3] += 5*beat b.head[3] = (b.head[3] or 0) - 3*beat
		b.pelvis[3] += 2.5*beat
		return heftPose(b, V(0.53, 1.45, -0.60) + V(0, 0.05*heave, 0), V(0.39, 0.58, 0.71) + V(0, 0.05*heave, 0), V(-0.71, 0.65, -0.26), 0.66)
	end)
	-- Run: the hammer hauled along at the right side, its head behind him
	S1.run = with(X.run, { hold = function(b, p)
		local step, side = cos(4*pi*(p - 0.16)), cos(2*pi*(p - 0.10))
		return heftPose(b, V(0.56 + 0.04*side, 0.36 + 0.06*step, -1.18), V(0.78, -0.10 + 0.04*step, 0.21), V(-0.12, -0.29, -0.08), 0.62)
	end })
	do
		local grip = { { 0, 0.66 }, { 5, 0.66 } }
		S1.moves = {
			-- 1: hauled around from the right hip, flat through the ribs
			remake(SW1, "Swing1", 1.25, { {0, S1.G}, {0.1333, V(0.98,0.80,-0.75)}, {0.20, V(0.88,1.02,-1.15)}, {0.2333, V(0.48,1.12,-1.44)}, {0.30, V(-0.05,1.06,-1.32)}, {0.50, V(-0.08,1.04,-1.28)}, {0.80, S1.G} },
				{ {0, S1.D}, {0.07, V(0.82,-0.10,0.10)}, {0.1333, V(0.42,0.08,0.90)}, {0.20, V(0.95,0.10,-0.15)}, {0.2333, V(0.10,0.10,-1)}, {0.30, V(-0.90,0.04,0.25)}, {0.50, V(-0.84,0.05,0.50)}, {0.80, S1.D} }, nil, { regrip = grip }),
			-- 2: and all the way back
			remake(SW2, "Swing2", 1.25, { {0, V(-0.08,1.04,-1.28)}, {0.1333, V(-0.08,1.12,-1.25)}, {0.20, V(0.15,1.14,-1.44)}, {0.2333, V(0.46,1.16,-1.46)}, {0.30, V(1.04,1.22,-1.20)}, {0.50, V(1.06,1.20,-1.16)}, {0.80, S1.G} },
				{ {0, V(-0.84,0.05,0.50)}, {0.1333, V(-0.72,0.18,0.66)}, {0.20, V(-0.85,0.15,-0.45)}, {0.2333, V(0.05,0.08,-1)}, {0.30, V(0.92,0.15,0.20)}, {0.50, V(0.86,0.20,0.44)}, {0.80, S1.D} }, nil, { give = 125, regrip = grip }),
			-- 3: over the head and into the floor
			remake(SW3, "Swing3", 1.28, { {0, S1.G}, {0.08, V(0.95,1.05,-1.10)}, {0.18, V(0.22,2.42,-0.78)}, {0.24, V(0.24,2.15,-1.08)}, {0.30, V(0.24,1.12,-1.42)}, {0.62, V(0.24,1.10,-1.38)}, {29/30, S1.G} },
				{ {0, S1.D}, {0.05, V(0.80,0.10,-0.40)}, {0.10, V(0.66,0.62,0.42)}, {0.18, V(0.04,0.45,0.90)}, {0.24, V(0.03,1,-0.30)}, {0.30, V(0,-0.10,-1)}, {0.62, V(0,-0.10,-1)}, {29/30, S1.D} }, nil, { regrip = grip }),
			-- Heavy: swung up from the floor to send them flying
			remake(HEAVY, "Heavy", 1.12, { {0, S1.G}, {0.16, V(0.98,0.60,-0.72)}, {0.28, V(1.00,0.62,-0.62)}, {0.34, V(0.92,0.66,-1.00)}, {0.40, V(0.50,0.95,-1.44)}, {0.48, V(0.26,2.05,-1.15)}, {0.80, V(0.25,2.02,-1.12)}, {36/30, S1.G} },
				{ {0, S1.D}, {0.08, V(0.82,-0.12,0.10)}, {0.16, V(0.45,0,0.90)}, {0.28, V(0.38,0.05,0.93)}, {0.34, V(0.95,-0.10,0.20)}, {0.40, V(0.20,-0.10,-1)}, {0.48, V(-0.35,0.88,-0.30)}, {0.80, V(-0.38,0.90,-0.15)}, {36/30, S1.D} }, nil, with(HEAVY[9], { regrip = grip, E = { {0, S1.E}, {0.10, V(0.2,-1,0)}, {0.28, V(0.3,-0.95,0)}, {0.34, V(0.1,-0.9,-0.4)}, {0.40, V(0.1,-1,-0.1)}, {0.48, V(0,-0.4,-0.9)}, {0.80, V(0,-0.3,-0.95)}, {36/30, S1.E} } })),
			-- Draw: dragged round from behind him with his whole back and let fall in front, the head thudding down into the hold
			{ "Draw", 26/30, 0.52, nil, { dy = { {0,-0.74}, {0.12,-0.90}, {0.28,-0.40}, {0.42,-0.76}, {0.54,-0.60} }, df = { {0,-0.08}, {0.12,-0.16}, {0.30,0.10}, {0.42,0.18}, {0.56,0.10}, {0.8,0} }, F = { {0,0.56}, {0.20,0.56}, {0.36,0.70}, {0.60,0.69}, {0.80,0.56} }, Fy = { {0,0.25}, {0.20,0.25}, {0.28,0.42}, {0.36,0.25}, {0.60,0.25}, {0.70,0.36}, {0.80,0.25} }, Bh = { {0,0}, {0.22,0.2}, {0.38,0.8}, {0.56,0.5}, {0.78,0} },
				px = { {0,-14}, {0.12,-18}, {0.28,-2}, {0.42,-16}, {0.54,-12} }, py = { {0,-30}, {0.12,-42}, {0.28,-14}, {0.42,2} }, cx = { {0,-24}, {0.12,-30}, {0.28,-2}, {0.42,-30}, {0.54,-22} }, cy = { {0,-28}, {0.12,-38}, {0.28,-12}, {0.42,12}, {0.54,6} }, cz = { {0,-4}, {0.12,-7}, {0.28,2}, {0.42,3} },
				LAx = { {0,52}, {0.12,58}, {0.26,40} }, LAz = { {0,2}, {0.26,0} }, LE = { {0,80}, {0.26,60} } },
				{ {0, V(1.33,0.04,0.50)}, {0.12, V(1.60,0.04,0.10)}, {0.20, V(1.60,0.42,-0.55)}, {0.28, V(1.22,0.98,-1.16)}, {0.35, V(0.70,0.80,-1.36)}, {0.42, V(0.48,0.60,-1.22)}, {0.54, V(0.34,0.36,-1.08)}, {26/30, S1.G} },
				{ {0, V(0.60,-0.16,0.78)}, {0.12, V(0.62,-0.10,0.78)}, {0.20, V(0.96,0.10,0.10)}, {0.28, V(0.75,0.45,-0.50)}, {0.35, V(0.54,0.16,-0.83)}, {0.42, V(0.50,-0.20,-0.84)}, {0.54, V(0.49,-0.23,-0.86)}, {26/30, S1.D} }, nil,
				{ free = true, hold = 0.66, grab = { {0,0}, {0.16,0}, {0.32,1}, {1,1} } } },
		}
	end
	tune(S1, "Swing1", { {0, S1.G}, {0.16662, V(1.02,0.61,-1.01)}, {0.25, V(0.95,1.26,-1.45)}, {0.29163, V(0.56,1.38,-1.53)}, {0.375, V(-0.27,1.24,-1.47)}, {0.625, V(-0.06,1.07,-1.29)}, {1, S1.G} },
		{ {0, S1.D}, {0.0875, V(0.75,0.45,0.50)}, {0.16662, V(0.35,-0.05,0.94)}, {0.25, V(0.87,-0.43,-0.24)}, {0.29163, V(0.23,0.24,-0.94)}, {0.375, V(-0.88,0.35,-0.33)}, {0.625, V(-0.93,0.34,0.14)}, {1, S1.D} })
	tune(S1, "Swing2", { {0, V(-0.12,1.01,-1.59)}, {0.16662, V(0.22,1.19,-1.48)}, {0.25, V(-0.10,0.85,-1.23)}, {0.29163, V(0.55,1.52,-1.57)}, {0.375, V(0.94,1.26,-1.61)}, {0.625, V(0.70,0.87,-1.52)}, {1, S1.G} },
		{ {0, V(-0.92,0.38,0.10)}, {0.16662, V(-0.85,0.52,0.12)}, {0.25, V(-0.87,0.39,-0.31)}, {0.29163, V(0.32,0.30,-0.90)}, {0.375, V(0.97,-0.22,-0.10)}, {0.625, V(0.94,0.35,-0.00)}, {1, S1.D} })
	tune(S1, "Swing3", { {0, S1.G}, {0.10207, V(0.73,0.93,-1.17)}, {0.22966, V(0.45,2.53,-0.72)}, {0.30621, V(0.02,2.24,-1.23)}, {0.38276, V(0.21,1.15,-1.25)}, {0.79103, V(0.78,1.70,-1.93)}, {1.23333, S1.G} },
		{ {0, S1.D}, {0.06379, V(0.88,0.44,-0.21)}, {0.12759, V(0.71,0.64,0.28)}, {0.22966, V(-0.08,0.88,0.47)}, {0.30621, V(-0.40,0.91,-0.10)}, {0.38276, V(-0.02,-0.03,-1.00)}, {0.79103, V(0.33,-0.15,-0.93)}, {1.23333, S1.D} })
	tune(S1, "Heavy", { {0, S1.G}, {0.17778, V(0.92,0.55,-0.83)}, {0.31111, V(1.09,0.92,-0.78)}, {0.37778, V(0.92,0.73,-1.30)}, {0.44444, V(0.55,0.73,-1.58)}, {0.53333, V(0.33,2.07,-1.37)}, {0.88889, V(0.53,1.93,-1.34)}, {1.33333, S1.G} },
		{ {0, S1.D}, {0.08889, V(0.86,0.11,0.50)}, {0.17778, V(0.28,-0.30,0.91)}, {0.31111, V(-0.09,0.01,1.00)}, {0.37778, V(0.86,0.23,0.45)}, {0.44444, V(0.42,-0.07,-0.90)}, {0.53333, V(-0.09,0.74,-0.67)}, {0.88889, V(0.24,0.95,0.19)}, {1.33333, S1.D} })
	kit(S1)

	-- MACHETE: across the chest, blade in front of him, edge out. Short hacking cuts, a hack every 0.4 s. The blade lies on the left,
	-- so the first cut is the backhand.
	local H = { name = "Machete", s = -1, G = V(0.95, 0.80, -1.20), D = V(-0.72, 0.62, -0.32), E = V(-0.2, 0.2, -1), dy = -0.50, cx = -14, cy = -14, LA = { 60, -14, 60 }, lift = 0, pts = line(-0.45, 2.85, { V(0,2.3,-0.26), V(0,1.6,-0.26) }) }
	H.jump = AIR(V(0.12, 0.70, 0.60)) H.jump.land = { V(1.0, 0.62, -1.25), V(-0.66, 0.60, -0.45), H.E }
	-- Run: the blade stays across him, only the free arm pumps
	H.run = with(run, { hold = function(b, p)
		local step, side = cos(4*pi*(p - 0.16)), cos(2*pi*(p - 0.10))
		b.LW = 0
		return heftPose(b, V(0.98 + 0.05*side, 0.74 + 0.07*step, -1.24), V(-0.72, 0.56 + 0.04*step, -0.44), H.E)
	end })
	do
		local g1, d1 = backhand(H) local g2, d2 = across(H, 0) local g3, d3 = overhead(H)
		g1[1], d1[1], g1[2], d1[2] = { 0, H.G }, { 0, H.D }, { 0.1333, V(-0.10,1.25,-1.28) }, { 0.1333, V(-0.90,0.35,0.15) }
		g2[1], d2[1] = { 0, V(1.60,1.45,-0.80) }, { 0, V(0.70,0.62,-0.36) }
		g2[6], g2[7], d2[6], d2[7] = { 0.30, V(-0.05,0.95,-1.42) }, { 0.50, V(-0.08,0.92,-1.40) }, { 0.30, V(-0.75,-0.15,-0.62) }, { 0.50, V(-0.80,-0.15,-0.55) }
		g3[4], g3[5] = { 0.30, V(0.60,0.98,-1.44) }, { 0.62, V(0.60,0.95,-1.42) }
		H.moves = {
			remake(SW2, "Slash1", 19/24, g1, d1, nil, { give = 125 }, { F = SW1[5].F, Fy = SW1[5].Fy, df = SW1[5].df, dy = { {0,-0.50}, {0.1333,-0.58}, {0.25,-0.62}, {0.50,-0.56} }, py = { {0,-18}, {0.1333,14}, {0.2333,-4}, {0.30,-24}, {0.50,-22} }, cy = { {0,-14}, {0.1333,38}, {0.2333,-2}, {0.30,-40}, {0.50,-37} } }),
			remake(SW1, "Slash2", 19/24, g2, d2, nil, {}),
			remake(SW3, "Slash3", 0.80, g3, d3, nil, {}, OVERARM),
			-- Sweep: dropped low, a flat cut at the legs
			remake(HEAVY, "Sweep", 0.78, { {0, H.G}, {0.16, V(1.50,0.95,-0.60)}, {0.28, V(1.62,0.75,-0.20)}, {0.34, V(1.55,0.70,-0.85)}, {0.40, V(0.88,0.66,-1.46)}, {0.48, V(0,0.72,-1.36)}, {0.80, V(-0.02,0.72,-1.34)}, {36/30, H.G} },
				{ {0, H.D}, {0.08, V(0,0.95,-0.30)}, {0.16, V(0.60,0.60,0.35)}, {0.28, V(0.75,0.02,0.66)}, {0.34, V(0.94,-0.15,-0.25)}, {0.40, V(0.10,-0.15,-1)}, {0.48, V(-0.88,-0.08,-0.42)}, {0.80, V(-0.90,-0.06,-0.36)}, {36/30, H.D} }, { 0.28, 0.48 }, { give = 110, keep = true },
				{ dy = { {0,-0.50}, {0.28,-1.02}, {0.40,-1.10}, {0.48,-1.06}, {0.80,-1.00} }, px = { {0,-6}, {0.28,-15}, {0.40,-18}, {0.80,-16} }, cx = { {0,-14}, {0.28,-26}, {0.40,-26}, {0.80,-23} }, F = { {0,0.56}, {0.26,0.56}, {0.37,1.10}, {0.84,1.08}, {1.06,0.56} } }),
			-- Draw: ripped off the belt, one hack across in front of him that ends where the guard begins
			{ "Draw", 18/30, 0.34, nil, { dy = { {0,-0.74}, {0.07,-0.90}, {0.15,-0.46}, {0.24,-0.84}, {0.34,-0.78} }, df = { {0,-0.06}, {0.08,-0.12}, {0.24,0.22}, {0.34,0.18}, {0.56,0} }, F = { {0,0.56}, {0.12,0.56}, {0.22,0.92}, {0.38,0.90}, {0.54,0.56} }, Fy = { {0,0.25}, {0.12,0.25}, {0.17,0.36}, {0.22,0.25}, {0.38,0.25}, {0.46,0.34}, {0.54,0.25} }, Bh = { {0,0}, {0.12,0.1}, {0.24,0.9}, {0.36,0.7}, {0.54,0} },
				px = { {0,-10}, {0.07,-16}, {0.15,-4}, {0.24,-12}, {0.34,-11} }, py = { {0,-28}, {0.07,-34}, {0.15,-24}, {0.25,14}, {0.34,13} }, cx = { {0,-22}, {0.07,-28}, {0.15,-2}, {0.24,-23}, {0.34,-20} }, cy = { {0,-28}, {0.07,-34}, {0.15,-30}, {0.25,28}, {0.34,26} }, cz = { {0,0}, {0.15,-6}, {0.24,7} },
				LAx = { {0,60}, {0.08,70}, {0.16,40}, {0.25,-10}, {0.34,-4} }, LAz = { {0,2}, {0.16,-26}, {0.25,-32} }, LE = { {0,80}, {0.16,64}, {0.25,72} } },
				{ {0, V(1.49,-0.08,0.67)}, {0.06, V(1.75,-0.02,0.11)}, {0.10, V(1.62,0.60,-0.60)}, {0.15, V(1.66,1.38,-0.90)}, {0.19, V(1.05,1.22,-1.48)}, {0.24, V(0.30,1.00,-1.48)}, {0.34, V(0.28,0.98,-1.45)}, {18/30, H.G} },
				{ {0, V(0.03,0.20,1.40)}, {0.06, V(0.08,-0.36,0.81)}, {0.10, V(0.60,-0.20,0.30)}, {0.15, V(0.80,0.42,-0.05)}, {0.19, V(0.35,0.10,-0.92)}, {0.24, V(-0.76,0.02,-0.62)}, {0.34, V(-0.82,0.10,-0.52)}, {18/30, H.D} }, nil, { free = true } },
		}
	end
	kit(H)
end

---------------------------------------------------------------- combat knife
-- Reverse grip like the karambit, but carried low: the arm hangs in front of the right thigh, back of the hand forward, and the
-- blade leaves the bottom of the fist pointing down and outward. The free hand is the guard. No wrist bend, no spinning.
do
	local LEN = 1.785                                                  -- from the middle of the grip to the point
	local G0, A0, POLE = V(1.10, -0.06, -0.80), V(0.70, -0.72, -0.05), V(1, 0.1, 0.35)
	local FL, FR = { x = -0.58, f = 0.60, y = ANKLE, pitch = 0, yaw = 5 }, { x = 0.68, f = -0.54, y = ANKLE, pitch = 0, yaw = -34 }
	local function idleN(t)
		local b, late = sway(t), sway(t, 0.8)
		return knifePose({ dy = -0.44 + 0.022*sway(t, 0.2), dx = 0.04*sway(t, 0, 1), pelvis = { -8, -20, 0 }, chest = { -14 + 2*b, -12 - 1.5*sway(t, 0.4, 1), -2 }, chestY = 0.02*b,
			head = { 17 - 1.5*late, 30 + 2*sway(t, 0.9, 1), 0 }, LA = { 46 + 2.5*sway(t, 0.5), 0, 2 }, LE = 86 + 4*late, LW = 8, L = FL, R = FR },
			G0 + V(0.02*sway(t, 1, 1), 0.03*late, 0), A0, { pole = POLE })
	end
	local function crouchN(t)
		local b, late = sway(t), sway(t, 0.8)
		return knifePose({ dy = -0.96, pelvis = { -4, 0, 0 }, chest = { -18 + 2*b, -28 - 1.5*sway(t, 0.4, 1), 0 }, chestY = 0.02*b, head = { 17 - 1.5*late, 26 + 2*sway(t, 0.9, 1), 0 },
			LA = { 46 + 2.5*sway(t, 0.5), 0, 2 }, LE = 84 + 4*late, LW = 8, L = { x = -0.60, f = 0.62, y = ANKLE, pitch = 0, yaw = 10 }, R = { x = 0.62, f = -0.6, y = 0.6, pitch = -46, yaw = -8 } },
			V(1.05, 0.22 + 0.03*late, -0.80), V(0.92, -0.38, 0), { pole = POLE })
	end
	local walkN = walk(-14, -24, function(b, p, heave, beat)
		b.LA, b.LE, b.LW = { 42 - 9*beat, 0, 2 }, 84 - 6*heave, 8
		return knifePose(b, G0 + V(0.03*beat, 0.06*heave, 0.14*beat), A0 + V(0, 0.03*heave, 0), { pole = POLE })
	end)
	local runN = with(run, { hold = function(b) b.RA[1] *= if b.RA[1] < 0 then 0.5 else 1 b.RA[3] += 8 b.RE += 30 b.LW, b.RW = 0, 0 return knifePose(b) end })      -- the war run's own fists

	-- { 0, .. .0667 } is the wind-up, 0.10 the cut, and the arm holds until the next one can come at 0.28 s
	local STEP_IN = { Lf = { {0,0.60}, {0.0333,0.70}, {0.10,1.08}, {0.30,1.06}, {0.44,0.60} }, Ly = { {0,0.25}, {0.05,0.40}, {0.10,0.25}, {0.30,0.25}, {0.37,0.35}, {0.44,0.25} } }
	local STAY_IN = { Lf = { {0,1.08}, {0.30,1.06}, {0.44,0.60} }, Ly = { {0,0.25}, {0.30,0.25}, {0.37,0.35}, {0.44,0.25} } }
	local T1 = 15/30
	-- 1: out of the low carry, ripped up and across from the right hip to the left shoulder
	local cut1 = karCut(T1, 0.28, with(STEP_IN, { dy = { {0,-0.60}, {0.0667,-0.84}, {0.1333,-0.52}, {0.28,-0.50} }, df = { {0,0}, {0.0667,-0.06}, {0.1333,0.32}, {0.28,0.28}, {T1,0} }, Rh = { {0,0}, {0.0667,0}, {0.1333,1}, {0.28,0.9}, {0.44,0} },
		px = { {0,-10}, {0.0667,-14}, {0.1333,-6}, {0.28,-6} }, py = { {0,-24}, {0.0667,-34}, {0.10,-6}, {0.1667,18}, {0.28,16} }, cx = { {0,-18}, {0.0667,-26}, {0.10,-14}, {0.1667,-4}, {0.28,-5} }, cy = { {0,-24}, {0.0667,-42}, {0.10,0}, {0.1667,40}, {0.28,37} }, cz = { {0,-4}, {0.0667,-10}, {0.1667,8}, {0.28,7} },
		LAx = { {0,52}, {0.0667,68}, {0.1333,24}, {0.28,22} }, LAz = { {0,2}, {0.0667,0}, {0.1333,-24}, {0.28,-22} }, LE = { {0,86}, {0.0667,60}, {0.1333,108}, {0.28,106} } }),
		{ {0, V(1.30,0.10,-0.50)}, {0.0667, V(1.70,0.05,0.25)}, {0.10, V(1.20,0.85,-1.50)}, {0.1333, V(0.25,1.45,-1.55)}, {0.1667, V(-0.40,1.70,-1.05)}, {0.28, V(-0.42,1.66,-1.0)}, {T1, G0} },
		{ {0, V(0.80,-0.55,0)}, {0.0667, V(0.70,-0.55,0.45)}, {0.10, V(0.80,-0.55,-0.30)}, {0.1333, V(0.55,-0.70,-0.55)}, {0.1667, V(0.05,-0.85,-0.55)}, {0.28, V(0.05,-0.85,-0.50)}, {T1, A0} }, nil, POLE)
	-- 2: straight back across the throat, elbow leading, the chest thrown open and the blade flung out to the side
	local cut2 = karCut(T1, 0.28, with(STAY_IN, { dy = { {0,-0.52}, {0.0667,-0.66}, {0.1333,-0.56}, {0.28,-0.54} }, df = { {0,0.28}, {0.0667,0.20}, {0.1333,0.32}, {0.28,0.28}, {T1,0} }, Rh = { {0,0.9}, {0.0667,0.5}, {0.1333,0.1}, {0.44,0} },
		px = { {0,-6}, {0.0667,-10}, {0.1333,-8}, {0.28,-8} }, py = { {0,18}, {0.0667,24}, {0.10,2}, {0.1667,-28}, {0.28,-26} }, cx = { {0,-6}, {0.0667,-18}, {0.1333,-10}, {0.28,-10} }, cy = { {0,40}, {0.0667,50}, {0.10,8}, {0.1667,-42}, {0.28,-39} }, cz = { {0,7}, {0.0667,8}, {0.1667,-7}, {0.28,-6} },
		LAx = { {0,24}, {0.0667,34}, {0.1333,30}, {0.28,30} }, LAz = { {0,-22}, {0.0667,-6}, {0.1667,-40}, {0.28,-38} }, LE = { {0,108}, {0.0667,104}, {0.1667,86}, {0.28,88} } }),
		{ {0, V(-0.40,1.60,-1.05)}, {0.0667, V(-0.48,1.40,-0.80)}, {0.10, V(0.70,1.42,-1.62)}, {0.1333, V(1.90,1.48,-1.25)}, {0.1667, V(2.45,1.45,-0.70)}, {0.28, V(2.42,1.40,-0.66)}, {T1, G0} },
		{ {0, V(0.05,-0.85,-0.50)}, {0.0667, V(0.05,-0.80,-0.55)}, {0.10, V(0.75,-0.20,-0.65)}, {0.1333, V(0.95,-0.10,-0.10)}, {0.1667, V(0.70,-0.15,0.70)}, {0.28, V(0.65,-0.25,0.70)}, {T1, A0} })
	-- 3: a hook from high outside, driven down and across to the left hip
	local T3 = 17/30
	local cut3 = karCut(T3, 0.31, with(STAY_IN, { dy = { {0,-0.50}, {0.0667,-0.38}, {0.1333,-0.84}, {0.31,-0.80} }, df = { {0,0.18}, {0.0667,0.10}, {0.1333,0.36}, {0.31,0.32}, {T3,0} }, Rh = { {0,0.2}, {0.0667,0.2}, {0.1333,1}, {0.31,0.9}, {0.48,0} },
		px = { {0,-6}, {0.0667,-2}, {0.1333,-14}, {0.31,-13} }, py = { {0,-26}, {0.0667,-34}, {0.10,-4}, {0.1667,20}, {0.31,18} }, cx = { {0,-4}, {0.0667,6}, {0.10,-12}, {0.1667,-30}, {0.31,-27} }, cy = { {0,-34}, {0.0667,-46}, {0.10,2}, {0.1667,42}, {0.31,39} }, cz = { {0,-4}, {0.0667,-8}, {0.1667,9}, {0.31,8} },
		LAx = { {0,64}, {0.0667,86}, {0.1333,-10}, {0.1667,-26}, {0.31,-22} }, LAz = { {0,0}, {0.0667,-4}, {0.1667,-30}, {0.31,-28} }, LE = { {0,70}, {0.0667,46}, {0.1667,72}, {0.31,74} } }),
		{ {0, V(1.90,1.70,-0.55)}, {0.0667, V(1.80,2.35,0.05)}, {0.10, V(1.20,1.95,-1.35)}, {0.1333, V(0.40,1.15,-1.60)}, {0.1667, V(-0.30,0.60,-1.10)}, {0.31, V(-0.32,0.58,-1.05)}, {T3, G0} },
		{ {0, V(0.80,-0.30,-0.30)}, {0.0667, V(0.70,0.30,-0.50)}, {0.10, V(0.50,-0.10,-0.85)}, {0.1333, V(0.10,-0.60,-0.80)}, {0.1667, V(-0.45,-0.75,-0.45)}, {0.31, V(-0.45,-0.75,-0.40)}, {T3, A0} })
	-- Stab: raised over the head, then the whole body dropped behind the point. The heaviest blow this grip has.
	local TS = 21/30
	local stab = karCut(TS, 0.42, { Lf = { {0,0.60}, {0.0667,0.56}, {0.1667,1.34}, {0.46,1.32}, {0.62,0.60} }, Ly = { {0,0.25}, {0.0667,0.40}, {0.10,0.50}, {0.1667,0.25}, {0.46,0.25}, {0.54,0.40}, {0.62,0.25} }, dy = { {0,-0.40}, {0.0667,-0.14}, {0.1667,-0.80}, {0.42,-0.76} }, df = { {0,0}, {0.0667,-0.10}, {0.1667,0.50}, {0.42,0.46}, {TS,0} }, Rh = { {0,0}, {0.0667,0.3}, {0.1667,1}, {0.44,1}, {0.62,0} },
		px = { {0,-4}, {0.0667,5}, {0.1667,-18}, {0.42,-17} }, py = { {0,-22}, {0.0667,-30}, {0.1667,14}, {0.42,13} }, cx = { {0,-2}, {0.0667,16}, {0.1333,-14}, {0.1667,-32}, {0.42,-30} }, cy = { {0,-22}, {0.0667,-34}, {0.1667,28}, {0.42,26} }, cz = { {0,-2}, {0.0667,-8}, {0.1667,8}, {0.42,7} },
		LAx = { {0,70}, {0.0667,100}, {0.1667,-30}, {0.42,-26} }, LAz = { {0,0}, {0.0667,-4}, {0.1667,-32}, {0.42,-30} }, LE = { {0,60}, {0.0667,24}, {0.1667,66}, {0.42,68} } },
		{ {0, V(1.25,2.10,-0.70)}, {0.0667, V(1.25,2.95,0.05)}, {0.10, V(1.05,2.60,-1.10)}, {0.1333, V(0.80,1.95,-1.68)}, {0.1667, V(0.55,1.62,-1.68)}, {0.42, V(0.55,1.58,-1.65)}, {TS, G0} },
		{ {0, V(0.1,-0.4,-0.9)}, {0.0667, V(0,0.35,-0.95)}, {0.10, V(0,-0.1,-1)}, {0.1333, V(0,-0.55,-0.85)}, {0.1667, V(0.05,-0.72,-0.70)}, {0.42, V(0.05,-0.74,-0.68)}, {TS, A0} })

	-- Draw: reached across for on the left thigh, where the game wears it, torn out and up across the body and tossed with a flick of the
	-- wrist. The knife spins in the air just right of the head while the empty hand waits under it, then it is snatched out of the air in
	-- the reverse grip and ripped down into the low carry.
	local TD, OFF, ON, HIGH = 28/30, 6/30, 20/30, 1.95                 -- the hand lets go, the hand catches, how high it flies
	local MIDDLE, RING_AT = V(0, -0.45, 0), CFrame.new(0, 0.6, 0)      -- what it turns around in the air; "Handle" poses turn around the ring, like the karambit's
	local dG, dA = path { {0, V(-0.78,0.90,-0.62)}, {0.05, V(-0.76,0.94,-0.66)}, {0.12, V(0.45,0.62,-1.50)}, {OFF, V(1.62,1.18,-1.42)}, {0.25, V(1.66,1.42,-1.34)}, {0.40, V(1.66,0.62,-1.05)}, {0.52, V(1.68,0.86,-1.10)}, {ON, V(1.60,1.55,-1.30)}, {0.73, V(1.34,0.30,-1.10)}, {0.80, V(1.16,-0.16,-0.84)}, {TD, G0} },
		path { {0, V(0.05,-1,0.1)}, {0.05, V(-0.05,-1,0.1)}, {0.10, V(-0.38,-0.92,0.1)}, {0.15, V(-0.78,-0.62,0)}, {OFF, V(-0.97,-0.22,-0.05)}, {0.29, V(-0.90,-0.40,0)}, {0.46, V(-0.25,-0.95,0)}, {0.58, V(0.45,-0.88,0)}, {ON, V(0.55,-0.82,0)}, {0.73, V(0.85,-0.50,-0.05)}, {0.80, V(0.80,-0.60,0)}, {TD, A0} }
	local dB = channels { dy = { {0,-0.52}, {0.05,-0.60}, {OFF,-0.26}, {0.42,-0.46}, {0.60,-0.30}, {0.74,-0.64}, {TD,-0.44} }, px = { {0,-3}, {OFF,-8}, {TD,-8} }, py = { {0,8}, {0.05,9}, {OFF,-14}, {TD,-20} },
		cx = { {0,-32}, {0.05,-34}, {OFF,0}, {0.42,2}, {ON,-1}, {0.75,-21}, {TD,-14} }, cy = { {0,42}, {0.05,44}, {OFF,4}, {0.42,-4}, {ON,6}, {0.76,-15}, {TD,-12} }, cz = { {0,14}, {0.05,15}, {OFF,-4}, {TD,-2} },
		hx = { {0,8}, {0.05,8}, {OFF,12}, {0.42,28}, {0.60,16}, {0.75,20}, {TD,17} }, hy = { {0,-28}, {0.05,-30}, {OFF,-6}, {0.42,-4}, {ON,-4}, {0.78,32}, {TD,30} }, LA = { {0,-6}, {0.05,-8}, {OFF,38}, {TD,46} }, LZ = { {0,-20}, {0.05,-22}, {OFF,-8}, {TD,2} }, LE = { {0,58}, {0.05,56}, {OFF,92}, {0.42,78}, {0.74,94}, {TD,86} } }
	local function reachN(t)
		local v = {} for n, f in dB do v[n] = f(t) end
		return knifePose({ dy = v.dy, pelvis = { v.px, v.py, 0 }, chest = { v.cx, v.cy, v.cz }, head = { v.hx, v.hy, 0 }, LA = { v.LA, 0, v.LZ }, LE = v.LE, LW = 8, L = FL, R = FR }, dG(t), dA(t), { pole = POLE })
	end
	local thigh, high = reachN(0.05).RightHand, reachN(OFF).RightHand
	local function tossN(t)      -- the wrist turns over evenly on the way up from the thigh
		local p, k = reachN(t), (t - 0.05) / (OFF - 0.05)
		if k > 0 and k < 1 then p.RightHand = thigh:Lerp(high, k*k*(3 - 2*k)) end
		return p
	end
	-- One throw and one steady spin that begin in the opening hand and end in the closing one
	local from, to = world(tossN(OFF)).RightHand * GRIP, world(tossN(ON)).RightHand * GRIP
	local axis, angle, roll do
		local a, b = from:VectorToWorldSpace(V(0,-1,0)), to:VectorToWorldSpace(V(0,-1,0))
		axis, angle = a:Cross(b).Unit, math.acos(math.clamp(a:Dot(b), -1, 1))
		if axis.Z > 0 then axis, angle = -axis, 2*math.pi - angle end      -- up on the left, over, and down on the right, the way the wrist flicks it
		angle += 2*math.pi
		local left = ((CFrame.fromAxisAngle(axis, angle) * from.Rotation):Inverse() * to.Rotation).XVector
		roll = math.atan2(-left.Z, left.X)
	end
	local function drawN(t)
		local p = tossN(t)
		if t > OFF and t < ON then
			local k = (t - OFF) / (ON - OFF)
			local at = (from * MIDDLE):Lerp(to * MIDDLE, k) + V(0, HIGH*4*k*(1 - k), 0)
			local knife = CFrame.new(at) * CFrame.fromAxisAngle(axis, angle*k) * from.Rotation * CFrame.Angles(0, roll*k, 0) * CFrame.new(-MIDDLE)
			p.Handle = RING_AT:Inverse() * (world(p).RightHand * GRIP):Inverse() * knife * RING_AT
		end
		return lerpPose(p, idleN(0), ease((t - 0.77) / (TD - 0.77)))
	end
	-- The air, slide and dive poses are the karambit's (same grip), joined to this weapon's own stance
	local function landN(t) return lerpPose(karLand(t), idleN(0), ease((t - 0.20) / (KLAND_T - 0.20))) end
	local function jumpN(t)
		local k = math.max(1 - ease(t / COIL), ease((t - COIL - FLY - 0.20) / (KLAND_T - 0.20)))
		local p, r = karJump(t, V(1.5, 0.2, 0.45), V(0.2, -1, 0.1)), idleN(0)
		return lerpPose(p, r, k)
	end
	-- the Combat Knife keeps the dive and jump it was approved with
	local knifeDive = karAction(dive, { cy = { {0,-14}, {0.12,-18}, {0.30,-20}, {0.46,-6}, {0.62,10}, {0.86,8}, {1.1,-8} }, hy = { {0,28}, {0.12,18}, {0.30,16}, {0.46,4}, {0.62,0}, {1.0,0}, {1.2,28} },
		LE = { {0,60}, {0.12,46}, {0.24,14}, {0.38,20}, {0.45,62}, {0.52,96}, {0.61,112}, {0.90,92}, {1.03,62}, {40/30,82} } },
		{ {0, V(0.9,0.8,-0.9)}, {0.12, V(1.45,0.25,0.50)}, {0.24, V(1.40,0.0,0.40)}, {0.38, V(1.40,-0.05,0.22)}, {0.48, V(1.70,0.25,-0.20)}, {0.58, V(1.75,0.65,-0.75)}, {0.68, V(1.35,0.75,-0.85)}, {0.94, V(1.35,0.75,-0.85)}, {1.08, V(1.1,0.8,-1.0)}, {40/30, KG} },
		{ {0, KA}, {0.12, V(0.6,-0.8,0)}, {0.24, V(0.9,0.2,0)}, {0.40, V(0.95,0.2,0)}, {0.94, V(0.95,-0.1,0)}, {1.12, KA}, {40/30, KA} })
	local slideN, diveN = action(with(karSlide, { rest = idleN(0) })), action(with(knifeDive, { rest = idleN(0) }))

	local A = Enum.AnimationPriority
	local function add(name, T, fn, prio, more)      -- no "Handle" pose but in the draw: only there the knife leaves the hand
		table.insert(HEFT, with({ name = "Knife" .. name, T = T, prio = prio, claw = LEN, fn = function(t) local p = fn(t) if name ~= "Draw" then p.Handle = nil end return p end }, more or {}))
	end
	local function steps(T) return { { 0, "Footstep", "L" }, { T/2, "Footstep", "R" } } end
	add("Idle", GUN_T, idleN, A.Action, { loop = true })
	add("Crouch", GUN_T, crouchN, A.Action, { loop = true })
	add("Walk", MOVE.T, walkN, A.Action, { loop = true, speed = MOVE.speed, marks = steps(MOVE.T) })
	add("Run", run.T, gait(runN), A.Action3, { loop = true, speed = run.speed, marks = steps(run.T) })
	add("Rise", AIR_T, karRise, A.Action2, { loop = true })
	add("Fall", AIR_T, karFall, A.Action2, { loop = true })
	add("Land", KLAND_T, landN, A.Action2)
	add("Jump", KJUMP_T, jumpN, A.Action2)      -- floor only; the game mixes the three above
	add("Slide", slide.T, slideN, A.Action4, { travel = slide.travel, marks = { { 0.2333, "SlideStart" }, { 0.7667, "SlideEnd" } } })
	add("Dive", dive.T, diveN, A.Action4, { travel = dive.travel, marks = { { 0.20, "Launch" }, { 0.5667, "HandsDown" }, { 0.9667, "FeetDown" } } })
	add("Draw", TD, drawN, A.Action4)
	for _, m in { { "Slash1", T1, cut1, 0.10 }, { "Slash2", T1, cut2, 0.10 }, { "Slash3", T3, cut3, 0.10 }, { "Stab", TS, stab, 0.1333 } } do
		add(m[1], m[2], m[3], A.Action4, { marks = { { m[4], "Cut" } } })
		add(m[1] .. "Up", m[2], m[3], A.Action4, { upper = true, marks = { { m[4], "Cut" } } })
	end
end

---------------------------------------------------------------- butterfly knife
-- Forward grip: hand at the waist, point at the enemy, free hand up as a guard. The fastest set in the game (a swing every 0.2 s).
-- Handle A stays in the fingers; the blade turns around A's hinge and handle B around its own. flip(a, b): how far each is folded, in
-- degrees, 0 = open and 180 = closed. The clip keeps it as the poses Handle, HandleA and HandleB; the player script turns the real parts.
do
	local hard, ROLL = bladePose, rad(80)
	local function bladePose(b, at, dir) softRoll = ROLL local p = hard(b, at, dir) softRoll = nil return p end
	local LEN, HINGE = 1.334, V(0, 0.484, -0.062)
	local G0, D0 = V(0.95, 0.45, -1.15), V(-0.12, 0.38, -0.92)
	local FL, FR = { x = -0.58, f = 0.60, y = ANKLE, pitch = 0, yaw = 5 }, { x = 0.68, f = -0.54, y = ANKLE, pitch = 0, yaw = -34 }
	local function flip(p, a, b)
		p.Handle = CFrame.new(HINGE) * CFrame.Angles(rad(-a), 0, 0) * CFrame.new(-HINGE)
		p.HandleA, p.HandleB = CFrame.Angles(rad(a), 0, 0), CFrame.Angles(rad(-b), 0, 0)
		return p
	end

	local function idleB(t)
		local b, late = sway(t), sway(t, 0.8)
		return bladePose({ dy = -0.42 + 0.022*sway(t, 0.2), dx = 0.05*sway(t, 0, 1), pelvis = { -7, -20, 0 }, chest = { -13 + 2*b, -12 - 1.5*sway(t, 0.4, 1), -2 }, chestY = 0.02*b,
			head = { 16 - 1.5*late, 30 + 2*sway(t, 0.9, 1), 0 }, LA = { 46 + 2.5*sway(t, 0.5), 0, 2 }, LE = 86 + 4*late, LW = 8, L = FL, R = FR },
			G0 + V(0.03*sway(t, 1, 1), 0.03*late, 0), D0 + V(0.03*sway(t, 1.2, 1), 0.02*late, 0))
	end
	local function crouchB(t)
		local b, late = sway(t), sway(t, 0.8)
		return bladePose({ dy = -0.96, pelvis = { -4, 0, 0 }, chest = { -17 + 2*b, -28 - 1.5*sway(t, 0.4, 1), 0 }, chestY = 0.02*b, head = { 16 - 1.5*late, 26 + 2*sway(t, 0.9, 1), 0 },
			LA = { 46 + 2.5*sway(t, 0.5), 0, 2 }, LE = 84 + 4*late, LW = 8, L = { x = -0.60, f = 0.62, y = ANKLE, pitch = 0, yaw = 10 }, R = { x = 0.62, f = -0.6, y = 0.6, pitch = -46, yaw = -8 } },
			G0 + V(0.05, 0.12 + 0.03*late, 0.05), D0)
	end
	local walkB = walk(-13, -24, function(b, p, heave, beat)
		b.LA, b.LE, b.LW = { 42 - 9*beat, 0, 2 }, 84 - 6*heave, 8
		return bladePose(b, G0 + V(0.03*beat, 0.06*heave, 0.07*beat), D0 + V(0.03*beat, 0.03*heave, 0))
	end)
	local runB = with(run, { hold = function(b) b.RA[3] += 6 b.LW, b.RW = 0, 0 return pose(b) end })      -- the war run's own fists

	-- like karCut, for a blade that points forward
	local function cut(T, back, keys, G, D)
		local c = channels(keys) G, D = path(G), path(D)
		return function(t)
			local v = {} for n, f in c do v[n] = f(t) end
			local p = bladePose({ dy = v.dy, df = v.df, pelvis = { v.px, v.py, 0 }, chest = { v.cx, v.cy, v.cz }, head = { -(v.px + v.cx)*0.72, -(v.py + v.cy)*0.88, 0 }, LA = { v.LAx, 0, v.LAz }, LE = v.LE, LW = 8,
				L = { x = -0.58, f = v.Lf, y = v.Ly, pitch = 0, yaw = 5 }, R = { x = 0.68, f = -0.54, y = ANKLE + 0.18*v.Rh, pitch = -30*v.Rh, yaw = -34 + 14*v.Rh } }, G(t), D(t))
			return lerpPose(p, idleB(0), ease((t - back) / (T - back)))
		end
	end
	-- wound up at 0.033, through the target at 0.067, held until the next one can come at 0.2 s
	local T1 = 13/30
	local STEP_IN = { Lf = { {0,0.60}, {0.0333,0.72}, {0.0667,0.98}, {0.24,0.96}, {0.38,0.60} }, Ly = { {0,0.25}, {0.0333,0.38}, {0.0667,0.25}, {0.24,0.25}, {0.31,0.34}, {0.38,0.25} } }
	local STAY_IN = { Lf = { {0,0.98}, {0.24,0.96}, {0.38,0.60} }, Ly = { {0,0.25}, {0.24,0.25}, {0.31,0.34}, {0.38,0.25} } }
	-- 1: a flick down across the face
	local cut1 = cut(T1, 0.21, with(STEP_IN, { dy = { {0,-0.44}, {0.0333,-0.46}, {0.10,-0.64}, {0.20,-0.62} }, df = { {0,0}, {0.0333,-0.03}, {0.10,0.26}, {0.20,0.24}, {T1,0} }, Rh = { {0,0}, {0.0333,0.1}, {0.10,1}, {0.22,0.9}, {0.38,0} },
		px = { {0,-6}, {0.0333,-4}, {0.10,-12}, {0.20,-11} }, py = { {0,-22}, {0.0333,-32}, {0.0667,-4}, {0.1333,14}, {0.20,13} }, cx = { {0,-10}, {0.0333,-6}, {0.0667,-14}, {0.1333,-22}, {0.20,-21} }, cy = { {0,-22}, {0.0333,-38}, {0.0667,0}, {0.1333,34}, {0.20,32} }, cz = { {0,-2}, {0.0333,-7}, {0.1333,7}, {0.20,6} },
		LAx = { {0,52}, {0.0333,66}, {0.10,34}, {0.20,32} }, LAz = { {0,2}, {0.10,-20}, {0.20,-18} }, LE = { {0,84}, {0.0333,66}, {0.10,110}, {0.20,108} } }),
		{ {0, V(1.30,1.35,-0.75)}, {0.0333, V(1.45,1.70,-0.45)}, {0.0667, V(0.75,1.32,-1.50)}, {0.10, V(0.10,0.92,-1.35)}, {0.1333, V(-0.30,0.70,-1.00)}, {0.20, V(-0.32,0.68,-0.98)}, {T1, G0} },
		{ {0, V(0.25,0.80,-0.40)}, {0.0333, V(0.40,0.85,0.10)}, {0.0667, V(0.10,0.30,-0.95)}, {0.10, V(-0.60,-0.05,-0.80)}, {0.1333, V(-0.90,-0.22,-0.32)}, {0.20, V(-0.90,-0.22,-0.28)}, {T1, D0} })
	-- 2: flicked straight back across the throat
	local cut2 = cut(T1, 0.21, with(STAY_IN, { dy = { {0,-0.62}, {0.0333,-0.66}, {0.10,-0.54}, {0.20,-0.52} }, df = { {0,0.24}, {0.0333,0.20}, {0.10,0.28}, {0.20,0.25}, {T1,0} }, Rh = { {0,0.9}, {0.0333,0.6}, {0.10,0.2}, {0.38,0} },
		px = { {0,-11}, {0.10,-8}, {0.20,-8} }, py = { {0,14}, {0.0333,20}, {0.0667,2}, {0.1333,-24}, {0.20,-23} }, cx = { {0,-21}, {0.0333,-19}, {0.0667,-13}, {0.1333,-7}, {0.20,-8} }, cy = { {0,34}, {0.0333,44}, {0.0667,10}, {0.1333,-34}, {0.20,-32} }, cz = { {0,6}, {0.0333,7}, {0.1333,-6}, {0.20,-5} },
		LAx = { {0,32}, {0.0333,38}, {0.10,30}, {0.20,30} }, LAz = { {0,-18}, {0.0333,-6}, {0.1333,-36}, {0.20,-34} }, LE = { {0,108}, {0.0333,102}, {0.1333,86}, {0.20,88} } }),
		{ {0, V(-0.32,0.85,-0.98)}, {0.0333, V(-0.40,1.05,-0.86)}, {0.0667, V(0.60,1.28,-1.58)}, {0.10, V(1.50,1.35,-1.38)}, {0.1333, V(2.05,1.35,-0.95)}, {0.20, V(2.04,1.32,-0.92)}, {T1, G0} },
		{ {0, V(-0.90,-0.10,-0.10)}, {0.0333, V(-0.92,0.10,0.15)}, {0.0667, V(-0.20,0.10,-0.97)}, {0.10, V(0.60,0.12,-0.75)}, {0.1333, V(0.94,0.15,-0.20)}, {0.20, V(0.95,0.18,-0.12)}, {T1, D0} })
	-- 3: a jab, straight out from the ribs
	local cut3 = cut(T1, 0.21, with(STAY_IN, { dy = { {0,-0.54}, {0.0333,-0.60}, {0.0667,-0.66}, {0.20,-0.64} }, df = { {0,0.10}, {0.0333,0.02}, {0.0667,0.32}, {0.10,0.38}, {0.20,0.35}, {T1,0} }, Rh = { {0,0.2}, {0.0333,0.2}, {0.0667,0.9}, {0.22,0.9}, {0.38,0} },
		px = { {0,-8}, {0.0333,-7}, {0.0667,-13}, {0.20,-12} }, py = { {0,-24}, {0.0333,-32}, {0.0667,6}, {0.10,16}, {0.20,15} }, cx = { {0,-12}, {0.0667,-13}, {0.20,-12} }, cy = { {0,-20}, {0.0333,-28}, {0.0667,14}, {0.10,30}, {0.20,28} }, cz = { {0,0}, {0.10,4}, {0.20,3} },
		LAx = { {0,58}, {0.0333,72}, {0.10,30}, {0.20,30} }, LAz = { {0,2}, {0.10,-14}, {0.20,-12} }, LE = { {0,84}, {0.0333,60}, {0.10,112}, {0.20,110} } }),
		{ {0, V(0.80,0.50,-0.95)}, {0.0333, V(0.62,0.55,-0.72)}, {0.0667, V(1.55,1.15,-1.50)}, {0.10, V(2.18,1.42,-1.22)}, {0.20, V(2.14,1.40,-1.22)}, {T1, G0} },
		{ {0, V(-0.05,0.10,-1)}, {0.0333, V(-0.05,0.05,-1)}, {0.0667, V(0,0.05,-1)}, {0.20, V(0,0.05,-1)}, {T1, D0} })
	-- Stab: low at the hip, then up under the ribs with the whole body behind it
	local TS = 18/30
	local stabB = cut(TS, 0.34, { Lf = { {0,0.60}, {0.0667,0.64}, {0.1333,1.36}, {0.36,1.34}, {0.54,0.60} }, Ly = { {0,0.25}, {0.0667,0.40}, {0.10,0.42}, {0.1333,0.25}, {0.36,0.25}, {0.45,0.38}, {0.54,0.25} }, dy = { {0,-0.62}, {0.0667,-1.00}, {0.1333,-0.72}, {0.32,-0.70} }, df = { {0,0}, {0.0667,-0.18}, {0.1333,0.52}, {0.32,0.48}, {TS,0} }, Rh = { {0,0}, {0.0667,0}, {0.1333,1}, {0.34,1}, {0.54,0} },
		px = { {0,-9}, {0.0667,-14}, {0.1333,-10}, {0.32,-10} }, py = { {0,-26}, {0.0667,-38}, {0.1333,20}, {0.32,18} }, cx = { {0,-18}, {0.0667,-26}, {0.1333,-4}, {0.32,-5} }, cy = { {0,-26}, {0.0667,-42}, {0.1333,36}, {0.32,34} }, cz = { {0,-3}, {0.0667,-8}, {0.1333,7}, {0.32,6} },
		LAx = { {0,66}, {0.0667,84}, {0.1333,-32}, {0.32,-28} }, LAz = { {0,2}, {0.1333,-24}, {0.32,-22} }, LE = { {0,74}, {0.0667,40}, {0.1333,70}, {0.32,72} } },
		{ {0, V(1.30,0.40,-0.45)}, {0.0667, V(1.45,0.20,0.25)}, {0.10, V(1.25,0.60,-1.25)}, {0.1333, V(2.28,1.62,-1.08)}, {0.32, V(2.24,1.60,-1.10)}, {TS, G0} },
		{ {0, V(-0.05,0.05,-1)}, {0.0667, V(-0.05,-0.12,-1)}, {0.10, V(0,0.10,-1)}, {0.1333, V(0,0.42,-0.91)}, {0.32, V(0,0.44,-0.90)}, {TS, D0} })

	-- Draw: snatched closed from the left thigh, where the game wears it, and thrown up with a flick. In the air it fans open while it
	-- spins, handle A lands in the hand and handle B snaps shut against it.
	local TD, drawB = 27/30, nil do
	local OFF, ON, HIGH = 6/30, 18/30, 1.45                 -- the hand lets go, the hand catches, how high it flies
	local dG, dD = path { {0, V(-0.78,0.90,-0.62)}, {0.05, V(-0.76,0.94,-0.66)}, {0.12, V(0.45,0.62,-1.50)}, {OFF, V(1.52,1.12,-1.36)}, {0.25, V(1.56,1.36,-1.26)}, {0.38, V(1.58,0.66,-1.10)}, {0.49, V(1.58,0.90,-1.14)}, {ON, V(1.50,1.40,-1.24)}, {0.67, V(1.16,0.40,-1.24)}, {0.75, V(0.98,0.34,-1.14)}, {TD, G0} },
		path { {0, V(0.05,-1,-0.1)}, {0.05, V(0,-1,-0.15)}, {0.10, V(-0.50,-0.80,-0.40)}, {0.15, V(-0.55,-0.20,-0.80)}, {OFF, V(-0.10,0.45,-0.90)}, {0.28, V(-0.10,0.70,-0.70)}, {0.45, V(-0.10,0.45,-0.90)}, {ON, V(-0.10,0.72,-0.68)}, {0.67, V(-0.12,0.20,-0.97)}, {0.75, V(-0.12,0.42,-0.90)}, {TD, D0} }
	local dA, dBb = curve { {0,180}, {0.13,180}, {OFF,158}, {0.40,8}, {0.44,0}, {0.48,10}, {0.53,0}, {TD,0} }, curve { {0,180}, {0.17,180}, {0.24,172}, {0.46,58}, {ON,52}, {0.68,0}, {0.71,9}, {0.75,0}, {TD,0} }
	local dC = channels { dy = { {0,-0.52}, {0.05,-0.60}, {OFF,-0.26}, {0.39,-0.44}, {0.54,-0.28}, {0.68,-0.60}, {TD,-0.42} }, px = { {0,-3}, {OFF,-7}, {TD,-7} }, py = { {0,8}, {0.05,9}, {OFF,-14}, {TD,-20} },
		cx = { {0,-32}, {0.05,-34}, {OFF,1}, {0.39,2}, {ON,0}, {0.69,-19}, {TD,-13} }, cy = { {0,42}, {0.05,44}, {OFF,2}, {0.39,-6}, {ON,4}, {0.70,-14}, {TD,-12} }, cz = { {0,14}, {0.05,15}, {OFF,-4}, {TD,-2} },
		hx = { {0,8}, {0.05,8}, {OFF,12}, {0.39,26}, {0.54,14}, {0.69,20}, {TD,16} }, hy = { {0,-28}, {0.05,-30}, {OFF,-4}, {0.39,-2}, {ON,2}, {0.72,30}, {TD,30} }, LA = { {0,-6}, {0.05,-8}, {OFF,38}, {TD,46} }, LZ = { {0,-20}, {0.05,-22}, {OFF,-8}, {TD,2} }, LE = { {0,58}, {0.05,56}, {OFF,92}, {0.39,78}, {0.68,94}, {TD,86} } }
	local function reachB(t)
		local v = {} for n, f in dC do v[n] = f(t) end
		return bladePose({ dy = v.dy, pelvis = { v.px, v.py, 0 }, chest = { v.cx, v.cy, v.cz }, head = { v.hx, v.hy, 0 }, LA = { v.LA, 0, v.LZ }, LE = v.LE, LW = 8, L = FL, R = FR }, dG(t), dD(t))
	end
	local HOLD = CFrame.Angles(rad(50) - pi/2, 0, 0)      -- how the knife lies in the fist
	local function middle(a, b)      -- where the knife balances, as its blade sees it: folded near the blade, open near the hinges
		return V(0,0.87,0)*0.3 + (HINGE + CFrame.Angles(rad(a), 0, 0) * V(0,-0.5,0))*0.35 + (V(0, HINGE.Y, -HINGE.Z) + CFrame.Angles(rad(-b), 0, 0) * V(0,-0.5,0))*0.35
	end
	local low, up = reachB(0.05), reachB(OFF)
	local function tossB(t)      -- the arm swings evenly up from the thigh, the elbow does not flip
		local p, k = reachB(t), (t - 0.05) / (OFF - 0.05)
		if k > 0 and k < 1 then for _, n in { "RightUpperArm", "RightLowerArm", "RightHand" } do p[n] = low[n]:Lerp(up[n], k*k*(3 - 2*k)) end end
		return flip(p, dA(t), dBb(t))
	end
	local function inHand(p) return world(p).RightHand * GRIP * HOLD * p.Handle end
	local from, to = inHand(tossB(OFF)), inHand(tossB(ON))
	local axis, angle = (to.Rotation * from.Rotation:Inverse()):ToAxisAngle()
	if axis.X < 0 then axis, angle = -axis, 2*pi - angle end      -- backward, the way the wrist flicks it
	angle += 2*pi
	local start, stop = from * middle(dA(OFF), dBb(OFF)), to * middle(dA(ON), dBb(ON))
	drawB = function(t)
		local p = tossB(t)
		if t > OFF and t < ON then
			local k = (t - OFF) / (ON - OFF)
			local at = start:Lerp(stop, k) + V(0, HIGH*4*k*(1 - k), 0)
			local turn = CFrame.Angles(0, rad(-64)*sin(pi*k), 0) * CFrame.fromAxisAngle(axis, angle*k) * from.Rotation      -- the wheel leans toward whoever stands behind him
			p.Handle = (world(p).RightHand * GRIP * HOLD):Inverse() * (CFrame.new(at) * turn * CFrame.new(-middle(dA(t), dBb(t))))
		end
		local rest = flip(idleB(0), dA(t), dBb(t))
		if p.Handle and t >= 0.70 then p = lerpPose(p, rest, ease((t - 0.73) / (TD - 0.73))) end
		return p
	end
	end
	-- Trick, after standing still for a while: the full twirl (youtube Viu8ozTyU9w, 0:15). Everything keeps circling the same way: the
	-- blade and handle B swing shut and open again off handle A, then the hand goes up and the whole knife rolls round the finger twice,
	-- comes down, one more swing, caught open. tR: turn of the whole knife round the finger. tA, tB: how far each is folded, never going back.
	local TT = 75/30
	local tR = curve { {0,0}, {0.72,0}, {0.95,-110}, {1.60,-640}, {1.80,-720}, {TT,-720} }
	local tA = curve { {0,0}, {0.22,0}, {0.48,180}, {0.80,360}, {1.20,540}, {1.62,720}, {1.72,740}, {1.92,900}, {2.16,1080}, {TT,1080} }
	local tB = curve { {0,0}, {0.25,0}, {0.53,180}, {0.85,360}, {1.25,540}, {1.67,720}, {1.78,740}, {1.98,900}, {2.22,1080}, {TT,1080} }
	local tC = channels { k = { {0,0}, {0.24,1}, {2.12,1}, {TT,0} }, cx = { {0,-8}, {0.5,-13}, {1.0,-4}, {1.5,-3}, {1.9,-14}, {TT,-10} }, hx = { {0,8}, {0.5,14}, {1.05,-10}, {1.5,-12}, {1.9,14}, {TT,14} }, out = { {0,0}, {0.72,0}, {0.95,1}, {1.60,1}, {1.82,0} },
		dy = { {0,-0.36}, {0.45,-0.42}, {1.05,-0.24}, {1.5,-0.24}, {1.9,-0.46}, {TT,-0.42} } }
	local tG = path { {0, G0}, {0.24, V(0.95,0.62,-1.42)}, {0.48, V(0.95,0.48,-1.42)}, {0.80, V(0.95,0.80,-1.42)}, {1.10, V(1.02,1.50,-1.22)}, {1.50, V(1.02,1.52,-1.22)}, {1.86, V(0.95,0.50,-1.42)}, {2.10, V(0.95,0.60,-1.38)}, {TT, G0} }
	local tD = path { {0, D0}, {0.24, V(-0.12,0.45,-0.88)}, {0.48, V(-0.12,0.30,-0.95)}, {0.80, V(-0.12,0.60,-0.80)}, {1.10, V(-0.15,0.92,-0.36)}, {1.50, V(-0.15,0.92,-0.36)}, {1.86, V(-0.12,0.32,-0.94)}, {2.10, V(-0.12,0.42,-0.90)}, {TT, D0} }
	local FINGER = V(0, 0.30, -0.061)
	local OUT = (GRIP.Rotation * CFrame.Angles(rad(50) - pi/2, 0, 0)):Inverse() * V(0, -0.28, 0)      -- past the fingertips while it rolls
	local function trick(t)
		local p = bladePose({ dy = tC.dy(t), dx = 0.03, pelvis = { -4, -14, 1 }, chest = { tC.cx(t), -8, -2 }, head = { tC.hx(t), 12, -4 }, LA = { 6, 0, -8 }, LE = 34, LW = 4, L = FL, R = FR }, tG(t), tD(t))
		p = flip(lerpPose(idleB(0), p, ease(tC.k(t))), tA(t), tB(t))
		p.Handle = CFrame.new(OUT * tC.out(t)) * CFrame.new(FINGER) * CFrame.Angles(rad(tR(t)), 0, 0) * CFrame.new(-FINGER) * p.Handle
		return p
	end

	-- In the air: point first on the way up, raised to come down on somebody on the way back
	local LT = 17/30
	local function riseB(t)
		local w = sin(2*pi*t/AIR_T)
		return bladePose({ dy = 0, pelvis = { -14, -14, 0 }, chest = { -10 + w, -20, 0 }, head = { 20, 30, 0 }, LA = { 92 + 3*w, 0, -8 }, LE = 50, LW = 8,
			L = { x = -0.54, f = 0.56, y = 1.40 + 0.03*w, pitch = -14, yaw = 4 }, R = { x = 0.58, f = -0.70, y = 0.50, pitch = -66, yaw = -8 } }, V(1.45, 0.40, -0.35), V(0.10, 0.05 + 0.02*w, -1))
	end
	local function fallB(t)
		local w = sin(2*pi*t/AIR_T)
		return bladePose({ dy = 0, pelvis = { 2, -20, 0 }, chest = { 8 + w, -28, -4 }, head = { -14, 42, 0 }, LA = { 72 + 3*w, 0, -14 - 3*w }, LE = 36, LW = 10,
			L = { x = -0.58, f = 0.56, y = 0.86 + 0.04*w, pitch = 4, yaw = 6 }, R = { x = 0.62, f = -0.40, y = 1.12 - 0.04*w, pitch = -48, yaw = -14 } }, V(1.35, 2.45, -0.55), V(0, 0.30 + 0.02*w, -0.95))
	end
	local lc = channels { dy = { {0,-0.2}, {0.10,-1.14}, {0.22,-1.08}, {LT,-0.42} }, px = { {0,0}, {0.10,-20}, {0.22,-18}, {LT,-7} }, cx = { {0,4}, {0.10,-30}, {0.22,-27}, {LT,-13} }, cy = { {0,-28}, {0.12,-14}, {LT,-12} }, LAx = { {0,70}, {0.12,-22}, {0.24,-14}, {LT,46} }, LAz = { {0,-14}, {0.12,-44}, {LT,2} }, LE = { {0,36}, {0.12,24}, {LT,86} } }
	local lG, lD = path { {0, V(1.35,2.25,-0.75)}, {0.05, V(1.20,1.60,-1.30)}, {0.11, V(0.95,0.75,-1.40)}, {0.24, V(0.95,0.75,-1.38)}, {LT, G0} }, path { {0, V(0,0.30,-0.95)}, {0.05, V(0,0.20,-1)}, {0.11, V(-0.05,0.22,-0.97)}, {0.24, V(-0.05,0.24,-0.96)}, {LT, D0} }
	local function landB(t)
		local v = {} for n, f in lc do v[n] = f(t) end
		local p = bladePose({ dy = v.dy, pelvis = { v.px, -16, 0 }, chest = { v.cx, v.cy, 0 }, head = { -(v.px + v.cx)*0.72, -(v.cy - 16)*0.9, 0 }, LA = { v.LAx, 0, v.LAz }, LE = v.LE, L = { x = -0.58, f = 0.68, y = ANKLE, pitch = 0, yaw = 6 }, R = { x = 0.70, f = -0.52, y = ANKLE, pitch = 0, yaw = -34 } }, lG(t), lD(t))
		return lerpPose(p, idleB(0), ease((t - 0.26) / (LT - 0.26)))
	end
	local coil = bladePose({ dy = -1.0, pelvis = { -20, -16, 0 }, chest = { -24, -22, 0 }, head = { 32, 32, 0 }, LA = { -30, 0, -14 }, LE = 50, L = FL, R = FR }, V(1.40, 0.30, -0.25), V(0.10, 0, -1))
	local function jumpB(t)
		local t1 = t - COIL
		if t1 >= FLY - 1e-6 then return landB(t1 - FLY) end
		if t1 <= 0 then return lerpPose(idleB(0), coil, ease(t / COIL)) end
		local u = t1 / FLY
		local p = lerpPose(lerpPose(coil, riseB(t1), ease(u / 0.22)), fallB(t1), ease((u - 0.28) / 0.44))
		p = lerpPose(p, landB(0), ease((u - 0.84) / 0.16))
		p.LowerTorso += V(0, HOP * 4*u*(1 - u), 0)
		return p
	end
	-- Dive: the sword's body and paths, joined to this stance
	local diveB = action(with(swordDive, { rest = idleB(0) }))
	-- the slide is the Combat Knife's: the same fist at the chest, only the blade points forward
	local slideB = action(with(karSlide, { rest = idleB(0), hold = function(b, t) local p = karSlide.hold(b, t) p.Handle = nil return p end }))

	local A = Enum.AnimationPriority
	local function add(name, T, fn, prio, more) table.insert(HEFT, with({ name = "Butterfly" .. name, T = T, prio = prio, point = LEN, fn = fn }, more or {})) end
	local function steps(T) return { { 0, "Footstep", "L" }, { T/2, "Footstep", "R" } } end
	add("Idle", GUN_T, idleB, A.Action, { loop = true })
	add("Crouch", GUN_T, crouchB, A.Action, { loop = true })
	add("Walk", MOVE.T, walkB, A.Action, { loop = true, speed = MOVE.speed, marks = steps(MOVE.T) })
	add("Run", run.T, gait(runB), A.Action3, { loop = true, speed = run.speed, marks = steps(run.T) })
	add("Rise", AIR_T, riseB, A.Action2, { loop = true })
	add("Fall", AIR_T, fallB, A.Action2, { loop = true })
	add("Land", LT, landB, A.Action2)
	add("Jump", COIL + FLY + LT, jumpB, A.Action2)      -- floor only; the game mixes the three above
	add("Slide", slide.T, slideB, A.Action4, { travel = slide.travel, marks = { { 0.2333, "SlideStart" }, { 0.7667, "SlideEnd" } } })
	add("Dive", dive.T, diveB, A.Action4, { travel = dive.travel, marks = { { 0.20, "Launch" }, { 0.5667, "HandsDown" }, { 0.9667, "FeetDown" } } })
	add("Draw", TD, drawB, A.Action4)
	add("Spin", TT, trick, A.Action4)
	for _, m in { { "Slash1", T1, cut1, 0.0667 }, { "Slash2", T1, cut2, 0.0667 }, { "Slash3", T1, cut3, 0.0667 }, { "Stab", TS, stabB, 0.1333 } } do
		add(m[1], m[2], m[3], A.Action4, { marks = { { m[4], "Cut" } } })
		add(m[1] .. "Up", m[2], m[3], A.Action4, { upper = true, marks = { { m[4], "Cut" } } })
	end
end

---------------------------------------------------------------- kukri
-- Low and crouched, chopping blade pointed at the enemy, free hand up as a guard. Heavy for its size: every blow is thrown with the
-- whole body and a long step. A swing every 0.42 s.
do
	local LEN = 2.2
	local G0, D0 = V(1.0, 0.30, -1.10), V(-0.10, 0.22, -0.97)
	local FL, FR = { x = -0.60, f = 0.62, y = ANKLE, pitch = 0, yaw = 5 }, { x = 0.70, f = -0.56, y = ANKLE, pitch = 0, yaw = -34 }
	local function idleC(t)
		local b, late = sway(t), sway(t, 0.8)
		return bladePose({ dy = -0.62 + 0.025*sway(t, 0.2), dx = 0.05*sway(t, 0, 1), pelvis = { -8, -20, 0 }, chest = { -20 + 2*b, -12 - 1.5*sway(t, 0.4, 1), -2 }, chestY = 0.02*b,
			head = { 24 - 1.5*late, 30 + 2*sway(t, 0.9, 1), 0 }, LA = { 52 + 2.5*sway(t, 0.5), 0, 4 }, LE = 88 + 4*late, LW = 8, L = FL, R = FR },
			G0 + V(0.03*sway(t, 1, 1), 0.03*late, 0), D0 + V(0.04*sway(t, 1.2, 1), 0.03*late, 0))
	end
	local function crouchC(t)
		local b, late = sway(t), sway(t, 0.8)
		return bladePose({ dy = -1.0, pelvis = { -5, 0, 0 }, chest = { -20 + 2*b, -28 - 1.5*sway(t, 0.4, 1), 0 }, chestY = 0.02*b, head = { 20 - 1.5*late, 26 + 2*sway(t, 0.9, 1), 0 },
			LA = { 48 + 2.5*sway(t, 0.5), 0, 4 }, LE = 86 + 4*late, LW = 8, L = { x = -0.60, f = 0.62, y = ANKLE, pitch = 0, yaw = 10 }, R = { x = 0.62, f = -0.6, y = 0.6, pitch = -46, yaw = -8 } },
			G0 + V(0.05, 0.22 + 0.03*late, 0), D0)
	end
	local walkC = walk(-17, -24, function(b, p, heave, beat)
		b.LA, b.LE, b.LW = { 46 - 9*beat, 0, 4 }, 86 - 6*heave, 8
		return bladePose(b, G0 + V(0.04*beat, 0.08 + 0.06*heave, 0.07*beat), D0 + V(0.04*beat, 0.04*heave, 0))
	end)
	local runC = with(run, { hold = function(b) b.RA[3] += 8 b.LW, b.RW = 0, 0 return pose(b) end })      -- the war run's own fists

	local function blow(T, back, keys, G, D)
		local c = channels(keys) G, D = path(G), path(D)
		return function(t)
			local v = { Rh = 0, LAx = 52, LAz = 4, LE = 88, df = 0, cz = 0, Lf = 0.62, Ly = ANKLE } for n, f in c do v[n] = f(t) end
			local p = bladePose({ dy = v.dy, df = v.df, pelvis = { v.px, v.py, 0 }, chest = { v.cx, v.cy, v.cz }, head = { -(v.px + v.cx)*0.72, -(v.py + v.cy)*0.88, 0 }, LA = { v.LAx, 0, v.LAz }, LE = v.LE, LW = 8,
				L = { x = -0.60, f = v.Lf, y = v.Ly, pitch = 0, yaw = 5 }, R = { x = 0.70, f = -0.56, y = ANKLE + 0.18*v.Rh, pitch = -30*v.Rh, yaw = -34 + 14*v.Rh } }, G(t), D(t))
			return lerpPose(p, idleC(0), ease((t - back) / (T - back)))
		end
	end
	-- wound up at 0.067, through the target at 0.133, held until the next one can come at 0.42 s
	local T1, T3 = 19/30, 22/30
	-- 1: hacked down from behind the shoulder to the left knee
	local chop1 = blow(T1, 0.42, { Lf = { {0,0.62}, {0.0667,0.70}, {0.1333,1.14}, {0.44,1.12}, {0.60,0.62} }, Ly = { {0,0.25}, {0.08,0.46}, {0.1333,0.25}, {0.44,0.25}, {0.52,0.38}, {0.60,0.25} }, Rh = { {0,0}, {0.08,0.2}, {0.17,1}, {0.44,0.9}, {0.60,0} },
		dy = { {0,-0.50}, {0.0667,-0.34}, {0.1667,-0.92}, {0.40,-0.88} }, df = { {0,0}, {0.0667,-0.12}, {0.1667,0.34}, {0.42,0.30}, {T1,0} },
		px = { {0,-6}, {0.0667,0}, {0.1667,-16}, {0.40,-15} }, py = { {0,-24}, {0.0667,-36}, {0.1333,2}, {0.20,18}, {0.40,17} }, cx = { {0,-10}, {0.0667,6}, {0.1333,-18}, {0.20,-32}, {0.40,-30} }, cy = { {0,-26}, {0.0667,-44}, {0.1333,10}, {0.20,38}, {0.40,36} }, cz = { {0,-2}, {0.0667,-9}, {0.20,9}, {0.40,8} },
		LAx = { {0,60}, {0.0667,84}, {0.1667,-10}, {0.40,-6} }, LAz = { {0,2}, {0.1667,-30}, {0.40,-28} }, LE = { {0,80}, {0.0667,44}, {0.1667,80}, {0.40,82} } },
		{ {0, V(1.35,1.60,-0.55)}, {0.0667, V(1.55,2.15,0.05)}, {0.10, V(1.20,1.95,-1.05)}, {0.1333, V(0.60,1.25,-1.50)}, {0.20, V(-0.05,1.15,-1.45)}, {0.40, V(-0.08,1.13,-1.43)}, {T1, G0} },
		{ {0, V(0.25,0.85,0.20)}, {0.0667, V(0.25,0.55,0.75)}, {0.10, V(0.25,0.90,-0.35)}, {0.1333, V(0,0.10,-1)}, {0.20, V(-0.72,-0.10,-0.70)}, {0.40, V(-0.76,-0.10,-0.64)}, {T1, D0} })
	-- 2: ripped back up from the knee, past the right shoulder
	local chop2 = blow(T1, 0.42, { Lf = { {0,1.12}, {0.44,1.12}, {0.60,0.62} }, Ly = { {0,0.25}, {0.44,0.25}, {0.52,0.38}, {0.60,0.25} }, Rh = { {0,0.9}, {0.10,0.5}, {0.20,1}, {0.44,0.9}, {0.60,0} },
		dy = { {0,-0.88}, {0.0667,-0.98}, {0.1667,-0.44}, {0.40,-0.46} }, df = { {0,0.30}, {0.0667,0.20}, {0.1667,0.38}, {0.42,0.32}, {T1,0} },
		px = { {0,-15}, {0.0667,-17}, {0.1667,-3}, {0.40,-4} }, py = { {0,17}, {0.0667,24}, {0.1333,0}, {0.20,-22}, {0.40,-20} }, cx = { {0,-30}, {0.0667,-34}, {0.1333,-10}, {0.20,8}, {0.40,6} }, cy = { {0,36}, {0.0667,46}, {0.1333,4}, {0.20,-36}, {0.40,-34} }, cz = { {0,8}, {0.0667,9}, {0.20,-9}, {0.40,-8} },
		LAx = { {0,-6}, {0.0667,20}, {0.1667,34}, {0.40,32} }, LAz = { {0,-28}, {0.0667,-8}, {0.1667,-46}, {0.40,-44} }, LE = { {0,82}, {0.0667,96}, {0.1667,46}, {0.40,50} } },
		{ {0, V(-0.05,1.13,-1.43)}, {0.0667, V(-0.18,1.05,-1.36)}, {0.10, V(0.15,0.70,-1.45)}, {0.1333, V(0.85,1.20,-1.52)}, {0.20, V(1.75,1.95,-0.70)}, {0.40, V(1.74,1.95,-0.64)}, {T1, G0} },
		{ {0, V(-0.76,-0.10,-0.64)}, {0.0667, V(-0.92,-0.08,-0.38)}, {0.10, V(-0.60,-0.20,-0.75)}, {0.1333, V(0.10,0.15,-0.98)}, {0.20, V(0.72,0.68,-0.12)}, {0.40, V(0.70,0.70,0.05)}, {T1, D0} })
	-- 3: up on the toes, then split straight down like firewood
	local chop3 = blow(T3, 0.48, { Lf = { {0,1.0}, {0.08,0.72}, {0.1667,1.22}, {0.50,1.20}, {0.68,0.62} }, Ly = { {0,0.25}, {0.09,0.56}, {0.1667,0.25}, {0.50,0.25}, {0.59,0.42}, {0.68,0.25} }, Rh = { {0,0.3}, {0.08,1}, {0.20,1}, {0.50,0.9}, {0.68,0} },
		dy = { {0,-0.44}, {0.0833,-0.10}, {0.20,-1.02}, {0.46,-0.98} }, df = { {0,0.2}, {0.0833,-0.04}, {0.20,0.40}, {0.48,0.36}, {T3,0} },
		px = { {0,-2}, {0.0833,6}, {0.20,-22}, {0.46,-20} }, py = { {0,-16}, {0.0833,-18}, {0.20,6}, {0.46,5} }, cx = { {0,4}, {0.0833,16}, {0.1333,-6}, {0.20,-38}, {0.46,-35} }, cy = { {0,-20}, {0.0833,-22}, {0.20,14}, {0.46,12} }, cz = { {0,-4}, {0.20,3}, {0.46,3} },
		LAx = { {0,70}, {0.0833,128}, {0.20,-34}, {0.46,-30} }, LAz = { {0,-4}, {0.0833,-10}, {0.20,-32}, {0.46,-30} }, LE = { {0,60}, {0.0833,24}, {0.20,50}, {0.46,54} } },
		{ {0, V(1.45,1.95,-0.60)}, {0.0833, V(1.15,2.50,-0.30)}, {0.1333, V(0.95,2.15,-1.10)}, {0.20, V(0.60,0.70,-1.45)}, {0.46, V(0.60,0.66,-1.42)}, {T3, G0} },
		{ {0, V(0.40,0.88,0.10)}, {0.0833, V(0.10,0.55,0.82)}, {0.1333, V(0.05,0.92,-0.42)}, {0.20, V(-0.05,-0.22,-0.97)}, {0.46, V(-0.05,-0.22,-0.97)}, {T3, D0} })
	-- Stab: down on the back leg, then the whole body behind the point
	local TS = 20/30
	local stabC = blow(TS, 0.40, { Lf = { {0,0.62}, {0.08,0.66}, {0.1667,1.40}, {0.42,1.38}, {0.60,0.62} }, Ly = { {0,0.25}, {0.10,0.46}, {0.1667,0.25}, {0.42,0.25}, {0.51,0.40}, {0.60,0.25} }, Rh = { {0,0}, {0.09,0}, {0.1667,1}, {0.42,1}, {0.60,0} },
		dy = { {0,-0.72}, {0.09,-1.06}, {0.1667,-0.86}, {0.40,-0.82} }, df = { {0,0}, {0.09,-0.24}, {0.1667,0.54}, {0.40,0.50}, {TS,0} },
		px = { {0,-10}, {0.09,-14}, {0.1667,-13}, {0.40,-12} }, py = { {0,-26}, {0.09,-40}, {0.1667,18}, {0.40,17} }, cx = { {0,-20}, {0.09,-24}, {0.1667,-10}, {0.40,-10} }, cy = { {0,-22}, {0.09,-40}, {0.1667,34}, {0.40,32} }, cz = { {0,-2}, {0.09,-7}, {0.1667,6}, {0.40,6} },
		LAx = { {0,62}, {0.09,88}, {0.1667,-34}, {0.40,-30} }, LAz = { {0,2}, {0.1667,-26}, {0.40,-24} }, LE = { {0,78}, {0.09,40}, {0.1667,64}, {0.40,66} } },
		{ {0, V(1.30,0.10,-0.55)}, {0.09, V(1.80,0.75,-0.45)}, {0.13, V(1.61,1.15,-1.35)}, {0.1667, V(2.10,1.48,-1.25)}, {0.40, V(2.08,1.46,-1.25)}, {TS, G0} },
		{ {0, V(0.08,0.05,-1)}, {0.09, V(0.45,0.62,-1)}, {0.13, V(0.32,0.52,-1)}, {0.1667, V(0,0.12,-1)}, {0.40, V(0,0.13,-1)}, {TS, D0} })

	-- Draw: ripped out from behind the belt, up over the shoulder and one short chop that stops dead at the belly
	local TD = 18/30
	local drawC = blow(TD, 0.36, { Lf = { {0,0.62}, {0.16,0.62}, {0.27,0.96}, {0.38,0.94}, {0.54,0.62} }, Ly = { {0,0.25}, {0.16,0.25}, {0.215,0.38}, {0.27,0.25}, {0.38,0.25}, {0.46,0.34}, {0.54,0.25} }, Rh = { {0,0}, {0.16,0.2}, {0.28,0.9}, {0.38,0.7}, {0.54,0} },
		dy = { {0,-0.78}, {0.07,-0.92}, {0.18,-0.30}, {0.28,-0.90}, {0.36,-0.86} }, df = { {0,-0.05}, {0.08,-0.10}, {0.18,0}, {0.28,0.24}, {0.36,0.20}, {TD,0} },
		px = { {0,-12}, {0.07,-17}, {0.18,3}, {0.28,-16}, {0.36,-15} }, py = { {0,-28}, {0.07,-34}, {0.18,-28}, {0.28,2} }, cx = { {0,-24}, {0.07,-29}, {0.18,8}, {0.28,-31}, {0.36,-29} }, cy = { {0,-28}, {0.07,-34}, {0.18,-32}, {0.28,12}, {0.36,11} }, cz = { {0,0}, {0.18,-6}, {0.28,4} },
		LAx = { {0,60}, {0.08,72}, {0.18,84}, {0.28,-20}, {0.36,-16} }, LAz = { {0,4}, {0.18,-10}, {0.28,-30} }, LE = { {0,84}, {0.18,44}, {0.28,60} } },
		{ {0, V(1.49,-0.08,0.67)}, {0.06, V(1.75,-0.02,0.11)}, {0.10, V(1.66,0.70,-0.60)}, {0.18, V(1.42,2.10,-0.62)}, {0.23, V(1.10,1.85,-1.20)}, {0.28, V(0.80,0.78,-1.45)}, {0.36, V(0.80,0.74,-1.42)}, {TD, G0} },
		{ {0, V(0.03,0.20,1.40)}, {0.06, V(0.08,-0.36,0.81)}, {0.10, V(0.62,-0.10,0.35)}, {0.18, V(0.35,0.86,0.30)}, {0.23, V(0.10,0.88,-0.46)}, {0.28, V(-0.05,-0.18,-0.98)}, {0.36, V(-0.05,-0.18,-0.98)}, {TD, D0} })

	-- In the air: low by the hip on the way up, raised to chop on the way back
	local LT = 18/30
	local function riseC(t)
		local w = sin(2*pi*t/AIR_T)
		return bladePose({ dy = 0, pelvis = { -14, -14, 0 }, chest = { -10 + w, -20, 0 }, head = { 20, 30, 0 }, LA = { 92 + 3*w, 0, -8 }, LE = 50, LW = 8,
			L = { x = -0.54, f = 0.56, y = 1.40 + 0.03*w, pitch = -14, yaw = 4 }, R = { x = 0.58, f = -0.70, y = 0.50, pitch = -66, yaw = -8 } }, V(1.60, 0.30, -0.20), V(0.35, -0.15 + 0.02*w, -0.92))
	end
	local function fallC(t)
		local w = sin(2*pi*t/AIR_T)
		return bladePose({ dy = 0, pelvis = { 2, -20, 0 }, chest = { 10 + w, -30, -4 }, head = { -14, 44, 0 }, LA = { 78 + 3*w, 0, -14 - 3*w }, LE = 34, LW = 10,
			L = { x = -0.58, f = 0.56, y = 0.86 + 0.04*w, pitch = 4, yaw = 6 }, R = { x = 0.62, f = -0.40, y = 1.12 - 0.04*w, pitch = -48, yaw = -14 } }, V(1.35, 2.40, -0.25), V(0.15, 0.72 + 0.02*w, 0.62))
	end
	local lc = channels { dy = { {0,-0.2}, {0.10,-1.20}, {0.24,-1.14}, {LT,-0.62} }, px = { {0,0}, {0.10,-20}, {0.24,-18}, {LT,-8} }, cx = { {0,4}, {0.10,-32}, {0.24,-29}, {LT,-20} }, cy = { {0,-30}, {0.12,-10}, {LT,-12} }, LAx = { {0,74}, {0.12,-24}, {0.24,-16}, {LT,52} }, LAz = { {0,-14}, {0.12,-44}, {LT,4} }, LE = { {0,34}, {0.12,24}, {LT,88} } }
	local lG, lD = path { {0, V(1.35,2.35,-0.35)}, {0.05, V(1.20,1.90,-1.20)}, {0.11, V(0.95,0.75,-1.42)}, {0.24, V(0.95,0.75,-1.40)}, {LT, G0} }, path { {0, V(0.15,0.72,0.55)}, {0.05, V(0.10,0.80,-0.60)}, {0.11, V(-0.05,0.10,-1)}, {0.24, V(-0.05,0.12,-0.99)}, {LT, D0} }
	local function landC(t)
		local v = {} for n, f in lc do v[n] = f(t) end
		local p = bladePose({ dy = v.dy, pelvis = { v.px, -16, 0 }, chest = { v.cx, v.cy, 0 }, head = { -(v.px + v.cx)*0.72, -(v.cy - 16)*0.9, 0 }, LA = { v.LAx, 0, v.LAz }, LE = v.LE, L = { x = -0.60, f = 0.68, y = ANKLE, pitch = 0, yaw = 6 }, R = { x = 0.70, f = -0.52, y = ANKLE, pitch = 0, yaw = -34 } }, lG(t), lD(t))
		return lerpPose(p, idleC(0), ease((t - 0.26) / (LT - 0.26)))
	end
	local coil = bladePose({ dy = -1.05, pelvis = { -20, -16, 0 }, chest = { -24, -22, 0 }, head = { 32, 32, 0 }, LA = { -30, 0, -14 }, LE = 50, L = FL, R = FR }, V(1.55, 0.30, -0.35), V(0.25, 0, -1))
	local function jumpC(t)
		local t1 = t - COIL
		if t1 >= FLY - 1e-6 then return landC(t1 - FLY) end
		if t1 <= 0 then return lerpPose(idleC(0), coil, ease(t / COIL)) end
		local u = t1 / FLY
		local p = lerpPose(lerpPose(coil, riseC(t1), ease(u / 0.22)), fallC(t1), ease((u - 0.28) / 0.44))
		p = lerpPose(p, landC(0), ease((u - 0.84) / 0.16))
		p.LowerTorso += V(0, HOP * 4*u*(1 - u), 0)
		return p
	end
	local slideC = action(with(swordSlide, { rest = idleC(0) }))      -- fist tucked in at the chest, like every melee slide
	local diveC = action(with(swordDive, { rest = idleC(0) }))

	local A = Enum.AnimationPriority
	local function add(name, T, fn, prio, more) table.insert(HEFT, with({ name = "Kukri" .. name, T = T, prio = prio, point = LEN, fn = fn }, more or {})) end
	local function steps(T) return { { 0, "Footstep", "L" }, { T/2, "Footstep", "R" } } end
	add("Idle", GUN_T, idleC, A.Action, { loop = true })
	add("Crouch", GUN_T, crouchC, A.Action, { loop = true })
	add("Walk", MOVE.T, walkC, A.Action, { loop = true, speed = MOVE.speed, marks = steps(MOVE.T) })
	add("Run", run.T, gait(runC), A.Action3, { loop = true, speed = run.speed, marks = steps(run.T) })
	add("Rise", AIR_T, riseC, A.Action2, { loop = true })
	add("Fall", AIR_T, fallC, A.Action2, { loop = true })
	add("Land", LT, landC, A.Action2)
	add("Jump", COIL + FLY + LT, jumpC, A.Action2)      -- floor only; the game mixes the three above
	add("Slide", slide.T, slideC, A.Action4, { travel = slide.travel, marks = { { 0.2333, "SlideStart" }, { 0.7667, "SlideEnd" } } })
	add("Dive", dive.T, diveC, A.Action4, { travel = dive.travel, marks = { { 0.20, "Launch" }, { 0.5667, "HandsDown" }, { 0.9667, "FeetDown" } } })
	add("Draw", TD, drawC, A.Action4)
	for _, m in { { "Slash1", T1, chop1, 0.1333 }, { "Slash2", T1, chop2, 0.1333 }, { "Slash3", T3, chop3, 0.1667 }, { "Stab", TS, stabC, 0.1667 } } do
		add(m[1], m[2], m[3], A.Action4, { marks = { { m[4], "Cut" } } })
		add(m[1] .. "Up", m[2], m[3], A.Action4, { upper = true, marks = { { m[4], "Cut" } } })
	end

	-- BREAKWATER's draw (the rest of its moves are the sword's): low with the blade trailing, one rising cut through the front that stops
	-- high, and down to the side it is carried on
	local TB = 21/30
	local body = blow(99, 98, { Lf = { {0,0.56}, {0.09,0.56}, {0.20,0.98}, {0.40,0.96}, {0.60,0.56} }, Ly = { {0,0.25}, {0.09,0.25}, {0.145,0.38}, {0.20,0.25}, {0.40,0.25}, {0.50,0.36}, {0.60,0.25} }, Rh = { {0,0}, {0.10,0.2}, {0.22,1}, {0.38,0.8}, {0.60,0} },
		dy = { {0,-0.84}, {0.08,-0.98}, {0.23,-0.20}, {0.36,-0.26}, {0.6,-0.30} }, df = { {0,-0.08}, {0.09,-0.16}, {0.22,0.26}, {0.36,0.20}, {0.6,0} },
		px = { {0,-14}, {0.08,-18}, {0.23,2}, {0.36,0} }, py = { {0,-32}, {0.08,-38}, {0.19,0}, {0.27,12}, {0.36,10} }, cx = { {0,-26}, {0.08,-31}, {0.18,-8}, {0.25,10}, {0.36,7} }, cy = { {0,-36}, {0.08,-44}, {0.18,0}, {0.26,24}, {0.36,21} }, cz = { {0,-3}, {0.08,-6}, {0.25,7} },
		LAx = { {0,60}, {0.09,70}, {0.23,-14}, {0.36,-8} }, LAz = { {0,-8}, {0.23,-48}, {0.36,-42} }, LE = { {0,54}, {0.23,34} } },
		{ {0, V(1.90,0.28,-0.22)}, {0.08, V(1.95,0.25,-0.20)}, {0.12, V(1.65,0.55,-0.85)}, {0.17, V(1.00,1.20,-1.50)}, {0.24, V(0.55,2.15,-1.05)}, {0.36, V(0.55,2.15,-1.00)}, {0.48, V(1.00,1.30,-1.30)}, {0.60, V(1.25,0.60,-0.90)}, {9, V(1.25,0.60,-0.90)} },
		{ {0, V(0.55,0.03,0.82)}, {0.08, V(0.55,0.05,0.82)}, {0.12, V(0.45,-0.12,-0.85)}, {0.17, V(0.05,0.12,-1)}, {0.24, V(-0.38,0.92,-0.10)}, {0.36, V(-0.42,0.90,0)}, {0.48, V(0.10,0.45,-0.88)}, {0.60, V(0.58,-0.12,-0.80)}, {9, V(0.60,-0.15,-0.78)} })
	local low, high = body(0.11), body(0.25)      -- solved, the wrist flips over in the middle of the cut: the arm goes straight from one to the other
	table.insert(HEFT, { name = "BreakwaterDraw", T = TB, prio = A.Action4, point = TIP, fn = function(t)
		local p = body(t)
		if t > 0.11 and t < 0.25 then local k = (t - 0.11) / 0.14 for _, n in { "RightUpperArm", "RightLowerArm", "RightHand" } do p[n] = low[n]:Lerp(high[n], k*k*(3 - 2*k)) end end
		return lerpPose(p, swordIdle(0), ease((t - 0.44) / (TB - 0.44)))      -- home through the front, not through the legs
	end })

end

-- SLIDE WITH A GUN: the body of Slide, side-on as this gun is aimed, both hands on it from the drop to standing up. The muzzle stays level on the
-- way he slides while he leans back, so a shot can follow at once. at: from the right shoulder to the grip
local function gunSlide(pose2, rest, reachFor, o)
	local ch = table.clone(slide.ch)
	local r = rest(0)
	local held = (CFrame.new(0, HIP_Y, 0) * r.LowerTorso * CFrame.new(0, 0.4, 0) * r.UpperTorso):Inverse() * world(r).RightHand * GRIP
	ch.cy = { {0,o.cy*0.8}, {0.12,o.cy*0.7}, {0.26,o.cy}, {0.76,o.cy}, {1.0,o.cy*0.8}, {slide.T,o.cy*0.8} }
	ch.hy = { {0,-o.cy*0.8}, {0.12,-o.cy*0.7}, {0.26,-o.cy*0.8 + 14}, {0.76,-o.cy*0.8 + 12}, {1.0,-o.cy*0.8}, {slide.T,-o.cy*0.8} }
	ch.hx = { {0,8}, {0.26,-22}, {0.55,-26}, {0.80,-4}, {0.98,18}, {1.2,2} }
	local own = curve { {0,0}, {0.16,1}, {0.90,1}, {1.08,0}, {slide.T,0} }
	local pitch, drop = curve { {0,-6}, {0.16,16}, {0.28,4}, {0.36,7}, {0.55,4}, {0.76,5}, {0.96,8}, {1.08,0}, {slide.T,-6} }, curve { {0,0}, {0.20,0.10}, {0.28,-0.10}, {0.38,0.02}, {0.76,0}, {0.92,0.12}, {slide.T,0} }
	return action(with(slide, { easeOut = 0.13, ch = ch, rest = r, hold = function(b, t)
		if o.brace then b.elbow = function() return Vector3.new(0.75, -1, 0.15):Lerp(Vector3.new(0.5, -0.45, 1), math.clamp(own(t), 0, 1)) end end      -- the elbow pulled back beside the stock
		return pose2(b, function(chest)
			local g = CFrame.new(chest * Vector3.new(1, 1.36, 0) + o.at + Vector3.new(0, drop(t), 0)) * CFrame.Angles(0, rad(o.yaw or 2), 0) * CFrame.Angles(rad(pitch(t)), 0, 0)
			return (chest * held):Lerp(g, math.clamp(own(t), 0, 1))
		end, reachFor)
	end }))
end

---------------------------------------------------------------- handguns
-- One set for all four (Glock 17, M1911, Desert Eagle, Colt Python): both fists together on the grip, where the rifle hold reaches for
-- a magazine far ahead of it. The clips of a shot are made for the heaviest kick, the
-- game plays them weaker for the lighter guns (GunParts.KICK).
;(function()
	local A, V = Enum.AnimationPriority, Vector3.new
	local HOLD = V(-0.20, -0.16, -0.16)      -- the left palm, wrapped around the right fist
	local ELBOW = V(-0.75, -1, 0.1)
	local STAND = { L = { x = -0.60, f = 0.40, y = ANKLE, pitch = 0, yaw = 10 }, R = { x = 0.68, f = -0.36, y = ANKLE, pitch = 0, yaw = -26 } }
	local EASY = { L = { x = -0.56, f = 0.26, y = ANKLE, pitch = 0, yaw = 12 }, R = { x = 0.60, f = -0.18, y = ANKLE, pitch = 0, yaw = -24 } }
	-- Reaching up or ahead the elbows hang; with the gun low before the hip the arms hang and the elbows point back
	local function elbow(chest, g, side)
		return V(side*0.45, -0.1, 1):Lerp(V(side*0.75, -1, 0.12), math.clamp((chest:PointToObjectSpace(g.Position).Y - 0.10)/0.85, 0, 1))
	end
	local function right(chest, g) return elbow(chest, g, 1) end
	local gunPose = function(b, gun, reachFor) b.elbow = right return gunPose(b, gun, reachFor) end
	local function both(g, chest) return g * HOLD, if chest then elbow(chest, g, -1) else ELBOW end
	local function at(x, y, z, yaw, pitch, roll) return CFrame.new(x, y, z) * CFrame.Angles(0, rad(yaw), 0) * CFrame.Angles(rad(pitch), 0, 0) * CFrame.Angles(0, 0, rad(roll or 0)) end
	local function add(name, T, fn, prio, more) table.insert(HEFT, with({ name = "Pistol" .. name, T = T, prio = prio, fn = fn }, more or {})) end

	-- At ease but ready (after a picture of Sam Fisher): upright, both arms reaching down, the gun low before the right hip with its muzzle
	-- at the floor, head bowed, eyes ahead from under the brow
	local I = { x = 0.32, y = 2.46, z = -0.86, yaw = -6, pitch = -54, cx = -7, cy = -22, headx = 1, heady = 21, dy = -0.12 }
	local function idleP(t)
		return gunPose({
			dy = I.dy + 0.012*sway(t, 0.2), dx = 0.03 + 0.025*sway(t, 0, 1), pelvis = { -3, 0, 1 }, chest = { I.cx + 1.8*sway(t), I.cy - 1.5*sway(t, 0.4, 1), -1 }, chestY = 0.02*sway(t),
			head = { I.headx - 1.4*sway(t, 0.7), I.heady + 5*sway(t, 0.9, 1), 0 }, L = EASY.L, R = EASY.R,
		}, at(I.x + 0.01*sway(t, 1, 1), I.y + 0.03*sway(t, 0.7), I.z, I.yaw + 1.2*sway(t, 1.2, 1), I.pitch + 1.4*sway(t, 1)), both)
	end
	local walkP = walk(-9, -22, function(b, p, heave, beat)
		local late = -cos(4*pi*(p - 0.20))
		b.head[1] -= 5
		return gunPose(b, at(0.29 + 0.04*beat, 2.62 + b.dy + 0.04*heave, -0.86, -4 + 4*beat, -50 + 2*late, 1.5*beat), both)
	end)
	-- The war run with both fists kept on the gun, low before the right hip: it swings with the shoulders and sinks on every landing
	local runP = gait(with(run, { arms = noArms, hipYaw = 7, chestYaw = 7, lean = { -18, -13, 21 }, pitchBob = 3.5, jolt = 5, dip = 3.5,
		hold = function(b, p)
			b.chest[2] -= 12 b.head[2] += 12
			return gunPose(b, function(chest)
				local step, side = cos(4*pi*(p - 0.16)), cos(2*pi*(p - 0.10))
				return CFrame.new(chest * V(0.24 + 0.05*side, 0.44 + 0.06*step, -0.88 + 0.05*side)) * CFrame.Angles(0, rad(4 + 6*side), 0) * CFrame.Angles(rad(-40 + 4*step), 0, rad(3*side))
			end, both)
		end }))
	local function crouchP(t)
		local down = -0.96 + 0.012*sway(t, 0.2)
		return gunPose({
			dy = down, dx = 0.02*sway(t, 0, 1), pelvis = { -3, 0, 0 }, chest = { -14 + 1.6*sway(t), -12, 0 }, chestY = 0.015*sway(t), head = { 12 - 1.2*sway(t, 0.7), 11 + 3*sway(t, 0.9, 1), 0 },
			L = { x = -0.60, f = 0.62, y = ANKLE, pitch = 0, yaw = 10 }, R = { x = 0.62, f = -0.6, y = 0.6, pitch = -46, yaw = -8 },
		}, at(0.24, 3.14 + down + 0.02*sway(t, 0.6), -1.36, 4 + 0.8*sway(t, 1.1, 1), -18 + 0.8*sway(t, 0.9)), both)
	end

	-- A shot: k = how much of the kick is in the pose. Fists back and up, elbows give, shoulders rock back, the eyes stay on the target
	local FIRE_T = 12/30
	local kick = curve { {0,0.5}, {0.0333,1}, {0.0667,0.9}, {0.1333,0.42}, {0.20,0.10}, {0.2667,-0.10}, {0.3333,-0.02}, {0.40,0} }
	local JOLT = { back = 0.34, rise = 0.10, pitch = 27, roll = -4, lean = 8, turn = -4 }
	local function jolted(gun, k) return gun * CFrame.new(0, 0, JOLT.back*k) * CFrame.Angles(rad(JOLT.pitch*k), 0, rad(JOLT.roll*k)) + V(0, JOLT.rise*k, 0) end
	local function aimP(look, shot)
		return function(t)
			local k, w = if shot then kick(t) else 0, if shot then 0 else t
			local a = look + 0.35*sway(w, 0.6)
			local gun = CFrame.new(0.26, 3.52, 0) * CFrame.Angles(rad(a), 0, 0) * CFrame.new(0, 0.02 + 0.012*sway(w, 0.5), -1.52 + 0.12*math.abs(look)/50)
			return gunPose({
				dy = -0.28 + 0.01*sway(w), pelvis = { -4, 0, 0 }, chest = { -11 + look*(look > 0 and 0.18 or 0.42) + 0.8*sway(w) + JOLT.lean*k, -14 + JOLT.turn*k, 0 }, chestY = 0.012*sway(w) + 0.03*k,
				head = { 9 + look*(look > 0 and 0.6 or 0.5) - JOLT.lean*0.7*k, 13 - JOLT.turn*k, -5 }, L = STAND.L, R = STAND.R,
			}, jolted(gun, k), both)
		end
	end

	-- Lying down
	local function proneP(up, shot)
		return function(t)
			local k, w = if shot then kick(t) else 0, if shot then 0 else t
			local a = up + 0.4*sway(w, 0.6)
			local gun = CFrame.new(0.22, 1.34, -0.95) * CFrame.Angles(rad(a), 0, 0) * CFrame.new(0, -0.30 + 0.01*sway(w, 0.5), -0.92)
			return pronePose { up = up, breath = 0.8*sway(w) + 3*k, look = up*0.8 - 1 + 0.6*sway(w, 0.8) - 2*k, legL = 0.05, legR = 0.16, arms = proneGun(jolted(gun, k*0.8), both) }
		end
	end
	local function crawlP(t)      -- the free hand pulls, the gun stays clear of the floor in the other
		return crawlBody(t, function(w)
			return proneGun(function() return at(0.72 + 0.05*sin(w), 0.98 + 0.06*math.max(cos(w), 0), -1.62 - 0.24*sin(w), 16 + 8*sin(w), 6) end,
				function() return V(-0.75, 0.36 + 0.14*math.max(-cos(w), 0), -1.65 + 0.26*sin(w)) end)
		end)
	end

	-- Reload: up beside the face, the magazine stripped out of the grip, a new one from the belt slammed home, the slide ripped back over the top
	local c = channels {
		x = { {0,I.x}, {0.18,0.34}, {0.97,0.34}, {1.18,0.28}, {1.32,0.28}, {1.5,I.x} }, y = { {0,I.y}, {0.18,3.22}, {0.30,3.26}, {0.38,3.12}, {0.60,3.20}, {0.97,3.18}, {1.0667,3.36}, {1.16,3.18}, {1.2667,3.20}, {1.31,3.12}, {1.5,I.y} },
		z = { {0,I.z}, {0.18,-1.08}, {1.18,-1.08}, {1.2667,-1.20}, {1.34,-1.26}, {1.5,I.z} }, yaw = { {0,I.yaw}, {0.18,18}, {0.97,20}, {1.18,10}, {1.5,I.yaw} },
		pitch = { {0,I.pitch}, {0.18,20}, {0.30,26}, {0.37,16}, {0.60,22}, {0.97,20}, {1.0667,31}, {1.16,14}, {1.2667,2}, {1.34,6}, {1.5,I.pitch} }, roll = { {0,0}, {0.18,-24}, {0.97,-28}, {1.10,-14}, {1.20,16}, {1.32,12}, {1.5,0} },
		hx = { {0,HOLD.X}, {0.20,-0.06}, {1.10,-0.04}, {1.20,-0.03}, {1.36,-0.03}, {1.5,HOLD.X} },
		hy = { {0,HOLD.Y}, {0.10,-0.30}, {0.22,-0.52}, {0.30,-0.54}, {0.40,-1.20}, {0.93,-1.20}, {1.0667,-0.52}, {1.10,-0.52}, {1.15,-0.10}, {1.21,0.62}, {1.30,0.62}, {1.5,HOLD.Y} },
		hz = { {0,HOLD.Z}, {0.22,0.10}, {0.30,0.10}, {0.40,0.34}, {0.93,0.34}, {1.0667,0.10}, {1.21,-0.06}, {1.2667,0.24}, {1.31,0.28}, {1.5,HOLD.Z} }, belt = { {0.38,0}, {0.56,1}, {0.70,1}, {0.92,0} },
		cx = { {0,I.cx}, {0.18,-6}, {0.60,-13}, {0.97,-9}, {1.0667,-3}, {1.2667,-8}, {1.5,I.cx} }, cy = { {0,I.cy}, {0.18,-8}, {0.60,6}, {0.97,-6}, {1.2667,-14}, {1.5,I.cy} },
		headx = { {0,I.headx}, {0.22,-10}, {0.62,-18}, {1.05,-10}, {1.30,4}, {1.5,I.headx} }, heady = { {0,I.heady}, {0.22,14}, {0.60,10}, {1.0,12}, {1.5,I.heady} },
	}
	local function gunOf(v, dy) return at(v.x, v.y + (dy or 0), v.z, v.yaw, v.pitch, v.roll) end
	local function read(ch, t) local v = {} for n, f in ch do v[n] = f(t) end return v end
	local function body(v, dy) return { dy = dy or I.dy, pelvis = { -3, 0, 0 }, chest = { v.cx, v.cy, v.cz or 0 }, head = { v.headx, v.heady, v.headz or 0 }, L = EASY.L, R = EASY.R } end
	local function reloadP(t)
		local v = read(c, t)
		return gunPose(body(v), gunOf(v), function(g, chest) return (g * V(v.hx, v.hy, v.hz)):Lerp(BELT, math.clamp(v.belt, 0, 1)), elbow(chest, g, -1) end)
	end
	local function proneReloadP(t)
		local v = read(c, t)
		local k = ease(math.min(t/0.18, (RELOAD_T - t)/0.18))
		local gun = CFrame.new(0.22, 1.04, -1.87):Lerp(CFrame.new(0.34, 1.30 + (v.y - 3.20)*0.6, -1.60) * CFrame.Angles(0, rad(v.yaw*0.6), 0) * CFrame.Angles(rad(v.pitch*0.8), 0, 0) * CFrame.Angles(0, 0, rad(v.roll)), k)
		return pronePose { look = -10*k, face = 6*k, legL = 0.05, legR = 0.16, arms = proneGun(gun, function(g)
			return (g * HOLD):Lerp((g * V(v.hx, math.max(v.hy, -0.75), v.hz)):Lerp(V(-1.15, 0.45, -1.35), math.clamp(v.belt, 0, 1)), k)
		end) }
	end

	-- Draw, from the holster on the right thigh: the fist locks on the grip, rips it straight up, the muzzle snaps level at the ribs, both
	-- fists meet and punch out onto the target; back in close, tipped over to check the chamber, and down to the ready.
	local DRAW_T = 36/30
	local home = pose(with(body { cx = -14, cy = -24, headx = 10, heady = 22 }, { LA = { 0, 0, 0 }, RA = { 0, 0, 0 }, LE = 0, RE = 0 }))
	local leg = world(home).RightUpperLeg      -- as SaltlineGear hangs it there, muzzle down, the grip leaning 17 degrees forward
	local H = (leg * CFrame.new(MODEL.RightUpperLeg.Size.X/2 + 0.27, MODEL.RightUpperLeg.Size.Y*0.28, -0.13) * CFrame.Angles(rad(-107), 0, 0) * CFrame.new(0, -0.35, 0.2)).Position
	local d = channels {
		x = { {0,H.X}, {0.10,H.X}, {0.20,1.24}, {0.30,1.02}, {0.38,0.62}, {0.4667,0.26}, {0.62,0.26}, {0.76,0.34}, {0.94,0.32}, {1.2,I.x} },
		y = { {0,H.Y}, {0.10,H.Y - 0.04}, {0.20,2.62}, {0.30,3.12}, {0.38,3.34}, {0.4667,3.54}, {0.62,3.52}, {0.76,3.24}, {0.94,3.22}, {1.2,I.y} },
		z = { {0,H.Z}, {0.10,H.Z}, {0.20,0.12}, {0.30,-0.42}, {0.38,-1.05}, {0.4667,-1.56}, {0.62,-1.52}, {0.76,-1.06}, {0.94,-1.08}, {1.2,I.z} },
		pitch = { {0,-107}, {0.10,-107}, {0.20,-92}, {0.30,-18}, {0.38,4}, {0.4667,-2}, {0.54,1}, {0.62,0}, {0.76,14}, {0.94,12}, {1.2,I.pitch} },
		yaw = { {0,0}, {0.30,6}, {0.4667,0}, {0.62,0}, {0.76,24}, {0.94,22}, {1.2,I.yaw} }, roll = { {0,0}, {0.62,0}, {0.76,36}, {0.94,34}, {1.2,0} },
		on = { {0,0}, {0.24,0}, {0.4333,1} }, top = { {0.64,0}, {0.76,1}, {0.94,1}, {1.10,0} }, tug = { {0.78,0}, {0.84,1}, {0.90,1}, {0.94,0} },
		cx = { {0,-14}, {0.10,-18}, {0.26,-10}, {0.4667,-15}, {0.62,-12}, {0.80,-7}, {1.2,I.cx} }, cy = { {0,-22}, {0.10,-28}, {0.28,-24}, {0.4667,-14}, {0.80,-2}, {1.2,I.cy} }, cz = { {0,-6}, {0.10,-9}, {0.28,-3}, {0.4667,0}, {1.2,0} },
		headx = { {0,8}, {0.10,12}, {0.4667,11}, {0.62,9}, {0.80,-14}, {0.92,-14}, {1.2,I.headx} }, heady = { {0,20}, {0.10,26}, {0.28,23}, {0.4667,13}, {0.80,2}, {1.2,I.heady} }, headz = { {0,3}, {0.4667,-5}, {0.80,-6}, {1.2,0} },
	}
	local function drawP(t)
		local v = read(d, t)
		return gunPose(body(v), gunOf(v), function(g, chest)
			local free = chest * V(-0.20, 0.78, -0.86)      -- flat in front of the chest, out of the way of the muzzle
			local on = free:Lerp(g * HOLD, math.clamp(v.on, 0, 1))
			return on:Lerp(g * V(-0.03, 0.62, -0.06 + 0.16*v.tug), math.clamp(v.top, 0, 1)), V(-1, -0.5, 0.1):Lerp(elbow(chest, g, -1), math.clamp(v.on, 0, 1))
		end)
	end

	add("Idle", GUN_T, idleP, A.Action, { loop = true })
	add("Walk", MOVE.T, walkP, A.Action, { loop = true, speed = MOVE.speed, marks = { { 0, "Footstep", "L" }, { MOVE.T/2, "Footstep", "R" } } })
	add("Run", run.T, runP, A.Action3, { loop = true, speed = run.speed, marks = { { 0, "Footstep", "L" }, { run.T/2, "Footstep", "R" } } })
	add("Slide", slide.T, gunSlide(gunPose, idleP, both, { cy = -10, at = Vector3.new(-0.85, -0.10, -1.42), yaw = 0 }), A.Action4, { travel = slide.travel, marks = { { 0.2333, "SlideStart" }, { 0.7667, "SlideEnd" } } })
	add("Crouch", GUN_T, crouchP, A.Action, { loop = true })
	add("Aim", GUN_T, aimP(0), A.Action, { loop = true })
	add("AimUp", GUN_T, aimP(50), A.Action, { loop = true })
	add("AimDown", GUN_T, aimP(-50), A.Action, { loop = true })
	for name, look in { Fire = 0, FireUp = 50, FireDown = -50 } do add(name, FIRE_T, aimP(look, true), A.Action4, { upper = true, marks = { { 0, "Shot" } } }) end
	add("Draw", DRAW_T, drawP, A.Action4, { upper = true, marks = { { 0.8333, "Check" } } })
	local marks = { { 0.30, "MagOut" }, { 1.0667, "MagIn" }, { 1.2667, "Bolt" } }
	add("Reload", RELOAD_T, reloadP, A.Action4, { upper = true, marks = marks })
	add("Prone", GUN_T, proneP(0), A.Action, { loop = true })
	add("ProneUp", GUN_T, proneP(30), A.Action, { loop = true })
	add("Crawl", CRAWL_T, crawlP, A.Action, { loop = true, speed = CRAWL_SPEED })
	add("ProneFire", FIRE_T, proneP(0, true), A.Action4, { upper = true, marks = { { 0, "Shot" } } })
	add("ProneFireUp", FIRE_T, proneP(30, true), A.Action4, { upper = true, marks = { { 0, "Shot" } } })
	add("ProneReload", RELOAD_T, proneReloadP, A.Action4, { upper = true, marks = marks })

	-- The Colt Python: the left hand pushes the cylinder out, muzzle up and a slap on the rod drops the shells, muzzle down for six new
	-- rounds pushed in two at a time, and a flick of the wrist with the palm behind it slams it shut. On the beats of SaltlineSounds.
	-- GunParts moves the cylinder, the shells and the rounds by the same clock.
	local REV_T = 63/30
	local q = channels {
		x = { {0,I.x}, {0.17,0.30}, {0.42,0.34}, {0.66,0.26}, {0.84,0.24}, {1.40,0.24}, {1.70,0.30}, {1.8333,0.20}, {2.1,I.x} },
		y = { {0,I.y}, {0.17,3.06}, {0.34,3.14}, {0.42,3.26}, {0.52,3.14}, {0.66,3.00}, {0.84,2.94}, {0.90,3.00}, {1.09,2.94}, {1.15,3.00}, {1.34,2.94}, {1.50,3.02}, {1.70,3.08}, {1.8333,3.00}, {2.1,I.y} },
		z = { {0,I.z}, {0.17,-1.04}, {0.42,-0.98}, {0.66,-1.04}, {1.40,-1.04}, {1.8333,-1.10}, {2.1,I.z} },
		yaw = { {0,I.yaw}, {0.17,16}, {0.42,12}, {0.66,22}, {1.40,22}, {1.70,30}, {1.8333,8}, {1.92,12}, {2.1,I.yaw} },
		pitch = { {0,I.pitch}, {0.17,8}, {0.32,50}, {0.42,64}, {0.50,58}, {0.66,-26}, {0.84,-34}, {1.40,-32}, {1.70,2}, {1.8333,8}, {1.92,2}, {2.1,I.pitch} },
		roll = { {0,0}, {0.17,-18}, {0.42,-10}, {0.66,-14}, {1.40,-14}, {1.70,-34}, {1.8333,16}, {1.92,8}, {2.1,0} },
		hx = { {0,HOLD.X}, {0.10,-0.26}, {0.17,-0.30}, {0.22,-0.46}, {0.32,-0.26}, {0.50,-0.26}, {0.80,-0.34}, {1.40,-0.32}, {1.52,-0.60}, {1.70,-0.66}, {1.8333,-0.26}, {1.90,-0.26}, {2.1,HOLD.X} },
		hy = { {0,HOLD.Y}, {0.10,0.20}, {0.17,0.28}, {0.22,0.26}, {0.32,0.24}, {0.46,0.24}, {0.80,0.60}, {0.84,0.52}, {0.94,0.64}, {1.05,0.62}, {1.09,0.52}, {1.19,0.64}, {1.30,0.62}, {1.34,0.52}, {1.42,0.60}, {1.55,0.34}, {1.90,0.30}, {2.1,HOLD.Y} },
		hz = { {0,HOLD.Z}, {0.10,-0.60}, {0.22,-0.70}, {0.33,-1.36}, {0.42,-1.08}, {0.60,-0.60}, {0.79,-0.04}, {0.8333,-0.24}, {0.94,-0.04}, {1.05,-0.06}, {1.09,-0.24}, {1.19,-0.04}, {1.30,-0.06}, {1.34,-0.24}, {1.42,-0.20}, {1.55,-0.68}, {1.90,-0.66}, {2.1,HOLD.Z} },
		belt = { {0.44,0}, {0.64,1}, {0.68,1}, {0.8333,0} },
		cx = { {0,I.cx}, {0.17,-7}, {0.42,-3}, {0.50,-6}, {0.66,-14}, {1.34,-13}, {1.70,-6}, {1.8333,-11}, {2.1,I.cx} }, cy = { {0,I.cy}, {0.17,-12}, {0.42,-10}, {0.66,4}, {0.84,-8}, {1.34,-10}, {1.70,-2}, {1.8333,-22}, {2.1,I.cy} },
		headx = { {0,I.headx}, {0.20,-8}, {0.42,-4}, {0.66,-18}, {1.34,-18}, {1.70,-6}, {1.90,3}, {2.1,I.headx} }, heady = { {0,I.heady}, {0.20,14}, {0.66,8}, {1.34,12}, {1.70,10}, {1.8333,18}, {2.1,I.heady} },
	}
	local function revolverP(t)
		local v = read(q, t)
		return gunPose(body(v), gunOf(v), function(g, chest) return (g * V(v.hx, v.hy, v.hz)):Lerp(BELT, math.clamp(v.belt, 0, 1)), elbow(chest, g, -1) end)
	end
	local function proneRevolverP(t)
		local v = read(q, t)
		local k = ease(math.min(t/0.18, (REV_T - t)/0.18))
		local gun = CFrame.new(0.22, 1.04, -1.87):Lerp(CFrame.new(0.30, 1.36 + (v.y - 3.0)*0.6, -1.62) * CFrame.Angles(0, rad(v.yaw*0.6), 0) * CFrame.Angles(rad(math.clamp(v.pitch, -12, 34)*0.7), 0, 0) * CFrame.Angles(0, 0, rad(v.roll)), k)
		return pronePose { look = -8*k, face = 6*k, legL = 0.05, legR = 0.16, arms = proneGun(gun, function(g)
			return (g * HOLD):Lerp((g * V(v.hx, v.hy, math.max(v.hz, -0.85))):Lerp(V(-0.85, 0.62, -1.95), math.clamp(v.belt, 0, 1)) + V(0, 0.12*math.sin(pi*math.clamp(v.belt, 0, 1)), 0), k)
		end) }
	end
	local beats = { { 0.1667, "Open" }, { 0.4333, "Shells" }, { 0.8333, "Rounds" }, { 1.8333, "Shut" } }
	table.insert(HEFT, { name = "PythonReload", T = REV_T, prio = A.Action4, fn = revolverP, upper = true, marks = beats })
	table.insert(HEFT, { name = "PythonProneReload", T = REV_T, prio = A.Action4, fn = proneRevolverP, upper = true, marks = beats })
end)()

-- DIVE WITH A LONG GUN: the body of DiveRoll, both hands on the gun all the way. Gathered to the chest in the coil, punched out ahead in the
-- flight, clutched across the chest over the roll, and up into the ready. The path is seen from the chest, so it turns over with the body.
-- Every kind of long gun has its own (<Kind>Dive), because the left hand holds each at another place.
local function gunDive(pose2, rest, hold, o)
	o = o or {}
	local ch = table.clone(dive.ch)
	ch.cy = { {0,-14}, {0.12,-24}, {0.26,-8}, {0.47,-6}, {0.62,14}, {0.86,10}, {1.1,-14}, {dive.T,-24} }
	local way = {
		x = curve { {0,0.62}, {0.12,0.60}, {0.24,0.24}, {0.34,0.34}, {0.46,0.54}, {0.56,0.56}, {0.90,0.56}, {1.06,0.62}, {dive.T,0.64} },
		y = curve { {0,0.40}, {0.12,0.50}, {0.24,0.78}, {0.34,0.84}, {0.46,0.78}, {0.56,0.60}, {0.90,0.46}, {1.06,0.40}, {dive.T,0.40} },
		z = curve { {0,-0.90}, {0.12,-0.92}, {0.26,-1.04}, {0.44,-1.06}, {0.56,-0.98}, {0.90,-0.98}, {1.06,-0.98}, {dive.T,-0.92} },
		-- the muzzle looks where he flies, then the gun swings flat across the chest before the hands land: along that line it never meets the floor
		yaw = curve { {0,34}, {0.12,30}, {0.22,12}, {0.27,18}, {0.42,95}, {0.50,107}, {0.62,90}, {0.92,74}, {1.08,36}, {dive.T,30} },
		pitch = curve { {0,20}, {0.12,66}, {0.22,78}, {0.27,76}, {0.42,16}, {0.52,10}, {0.62,6}, {0.92,12}, {1.08,4}, {dive.T,-4} },
	}
	-- it begins and ends as this kind of gun is held standing, so neither palm slips while he gets up
	local r = rest(0)
	local held = (CFrame.new(0, HIP_Y, 0) * r.LowerTorso * CFrame.new(0, 0.4, 0) * r.UpperTorso):Inverse() * world(r).RightHand * GRIP
	local own = curve { {0,0}, {0.10,1}, {0.90,1}, {1.08,0}, {dive.T,0} }
	return action(with(dive, { ch = ch, rest = rest(0), hold = function(b, t)
		b.elbow = function(chest) return chest.Rotation * Vector3.new(0.9, -0.75, 0.25) end
		return pose2(b, function(chest)
			local g = CFrame.new(way.x(t), way.y(t) + (o.y or 0), way.z(t) + (o.z or 0)) * CFrame.Angles(0, rad(way.yaw(t)), 0) * CFrame.Angles(rad(way.pitch(t)), 0, 0)
			return chest * held:Lerp(g, math.clamp(own(t), 0, 1))
		end, function(g, chest) return g * hold, chest.Rotation * Vector3.new(-0.8, -0.8, 0) end)
	end }))
end

---------------------------------------------------------------- shotguns
-- One hold for both (Remington 870, Double Barrel): the left hand far out on the fore-end, where the rifle clips hold a magazine these
-- guns do not have. "Pump" and "Break" are what each does its own way: firing, reloading, and the end of the draw.
-- GunParts moves the pump, the barrels and the shells by the same clocks.
local FLATLOAD = {}      -- what their reloads lying at a wall take from here (LYING FLAT)
;(function()
	local A, V = Enum.AnimationPriority, Vector3.new
	local HOLD, SLIDE = V(-0.14, 0.14, -1.45), 0.50      -- the left palm on the fore-end, and how far the pump comes back
	local HINGE, DROP = V(0, 0.183, -1.106), 62            -- where the barrels fold, and how many degrees
	local STAND = { L = { x = -0.62, f = 0.62, y = ANKLE, pitch = 0, yaw = 8 }, R = { x = 0.70, f = -0.56, y = ANKLE, pitch = 0, yaw = -28 } }
	local EASY = { L = { x = -0.62, f = 0.30, y = ANKLE, pitch = 0, yaw = 12 }, R = { x = 0.66, f = -0.24, y = ANKLE, pitch = 0, yaw = -24 } }
	local function at(x, y, z, yaw, pitch, roll) return CFrame.new(x, y, z) * CFrame.Angles(0, rad(yaw), 0) * CFrame.Angles(rad(pitch), 0, 0) * CFrame.Angles(0, 0, rad(roll or 0)) end
	local function ramp(t, a, b) return ease((t - a)/(b - a)) end
	local function onPump(k) return HOLD + V(0, 0, SLIDE*k) end
	local function onBarrels(k) return CFrame.new(HINGE) * CFrame.Angles(rad(-DROP*k), 0, 0) * (HOLD - HINGE) end
	local function fore(g) return g * HOLD end
	local function read(ch, t) local v = {} for n, f in ch do v[n] = f(t) end return v end
	local function add(name, T, fn, prio, more) table.insert(HEFT, with({ name = name, T = T, prio = prio, fn = fn }, more or {})) end
	local STEPS = { { 0, "Footstep", "L" }, { MOVE.T/2, "Footstep", "R" } }

	-- Ready: low across the body, muzzle at the floor on the left, knees soft
	local I = { x = 0.66, y = 2.98, z = -0.72, yaw = 56, pitch = -25, cx = -8, cy = -18, headx = 6, heady = 17, dy = -0.18 }
	local function idle(t)
		return gunPose({
			dy = I.dy + 0.014*sway(t, 0.2), dx = 0.04 + 0.03*sway(t, 0, 1), pelvis = { -4, 0, 1 }, chest = { I.cx + 2*sway(t), I.cy - 1.5*sway(t, 0.4, 1), -1 }, chestY = 0.02*sway(t),
			head = { I.headx - 1.5*sway(t, 0.7), I.heady + 5*sway(t, 0.9, 1), 0 }, L = EASY.L, R = EASY.R,
		}, at(I.x + 0.01*sway(t, 1, 1), I.y + 0.035*sway(t, 0.7), I.z, I.yaw + 1.2*sway(t, 1.2, 1), I.pitch + 1.2*sway(t, 1)), fore)
	end
	local walkS = walk(-11, -18, function(b, p, heave, beat)
		local late = -cos(4*pi*(p - 0.20))
		return gunPose(b, at(0.66 + 0.05*beat, 3.12 + b.dy + 0.06*heave, -0.74, 54 + 5*beat, -22 + 1.6*late, 1.5*beat), fore)
	end)
	-- The war run with the gun clutched across the chest, muzzle high on the left; it thumps down on every landing
	local runS = gait(with(run, { arms = noArms, hipYaw = 7, chestYaw = 6, lean = { -18, -13, 21 }, pitchBob = 3.5, jolt = 5, dip = 3.5,
		hold = function(b, p)
			return gunPose(b, function(chest)
				local step, side = cos(4*pi*(p - 0.16)), cos(2*pi*(p - 0.10))
				return CFrame.new(chest * V(0.70 + 0.04*side, 0.56 + 0.08*step, -0.90)) * CFrame.Angles(0, rad(58 + 3*side), 0) * CFrame.Angles(rad(24 + 3*step), 0, 0)
			end, fore)
		end }))
	local function crouch(t)
		local down = -0.96 + 0.012*sway(t, 0.2)
		return gunPose({
			dy = down, dx = 0.02*sway(t, 0, 1), pelvis = { -3, 0, 0 }, chest = { -14 + 1.6*sway(t), -50, 0 }, chestY = 0.015*sway(t), head = { 13 - 1.2*sway(t, 0.7), 47 + 3*sway(t, 0.9, 1), 0 },
			L = { x = -0.60, f = 0.62, y = ANKLE, pitch = 0, yaw = 10 }, R = { x = 0.62, f = -0.6, y = 0.6, pitch = -46, yaw = -8 },
		}, at(1.18, 2.78 + down + 0.02*sway(t, 0.6), -0.36, 6 + 0.8*sway(t, 1.1, 1), -7 + 0.8*sway(t, 0.9)), fore)
	end

	-- Aimed and fired from the hip: the gun beside the waist, the stock under the elbow and past the body. In the shoulder a stock this
	-- long comes out of the back. A shot: the gun is thrown back along the hip, the muzzle climbs, the whole upper body is thrown back and catches itself. Then the
	-- pump gun is ripped back and rammed forward; heard 0.28 s after the shot (Sounds.AFTER)
	local JOLT = { back = 0.30, rise = 0.12, pitch = 21, roll = -5, lean = 13, turn = -9, sit = 0.08 }
	local PUMP_T, BREAK_T = 22/30, 15/30
	local kick = curve { {0,0.5}, {0.0333,1}, {0.0667,0.94}, {0.1333,0.55}, {0.20,0.18}, {0.2667,-0.08}, {0.3333,-0.06}, {0.42,0}, {1,0} }
	local function racked(t) return ramp(t, 0.21, 0.32) * (1 - ramp(t, 0.36, 0.47)) end
	local function jolted(gun, k, s, climb) return gun * CFrame.new(0.02*s, -0.05*s, JOLT.back*k + 0.07*s) * CFrame.Angles(rad(JOLT.pitch*(climb or 1)*k + 6*s), 0, rad(JOLT.roll*k + 9*s)) + V(0, JOLT.rise*k, 0) end
	local function aim(look, pump)      -- pump: nil = aiming, true or false = the shot of that gun
		return function(t)
			local shot = pump ~= nil
			local k, w, s = if shot then kick(t) else 0, if shot then 0 else t, if pump then racked(t) else 0
			local a = look + 0.35*sway(w, 0.6)
			local high, low = math.max(look, 0)/50, math.max(-look, 0)/50
			local gun = at(1.20 + 0.12*low, 2.64 + 0.45*low + 0.10*high + 0.012*sway(w, 0.5), -0.50 + 0.05*high, 3, a)
			return gunPose({
				dy = -0.36 + 0.01*sway(w) - JOLT.sit*k, pelvis = { -5, 0, 0 }, chest = { -11 + 10*high - 16*low + 0.8*sway(w) + JOLT.lean*k - 3*s, -50 + JOLT.turn*k + 5*s, 0 }, chestY = 0.012*sway(w) + 0.03*k,
				head = { 11 + 24*high - 16*low - JOLT.lean*0.7*k + 2*s, 48 - JOLT.turn*k - 5*s, 0 }, L = STAND.L, R = STAND.R,
			}, jolted(gun, k, s, 1 - 0.5*high), function(g) return g * onPump(s) end)
		end
	end

	-- Lying down
	local function proneGunAt(a, w) return CFrame.new(0.28, 1.36, -0.95) * CFrame.Angles(rad(a), 0, 0) * CFrame.new(0, -0.36 + 0.01*sway(w, 0.5), -0.12 + 0.10*a/30) end
	local function proneS(up, pump)
		return function(t)
			local shot = pump ~= nil
			local k, w, s = if shot then kick(t) else 0, if shot then 0 else t, if pump then racked(t) else 0
			return pronePose { up = up, breath = 0.8*sway(w) + 4*k, look = up*0.8 - 1 + 0.6*sway(w, 0.8) - 3*k, legL = 0.05, legR = 0.16,
				arms = proneGun(jolted(proneGunAt(up + 0.4*sway(w, 0.6), w), k*0.6, s*0.4, 1 - 0.5*up/30), function(g) return g * onPump(s) end) }
		end
	end
	local function crawl(t)
		return crawlBody(t, function(w)
			return proneGun(function() return at(0.72 + 0.05*sin(w), 1.04 + 0.05*cos(2*w), -1.42 - 0.20*sin(w), 62 + 10*sin(w), 8 + 3*cos(w)) end, fore)
		end)
	end

	---------------- reloads, 2 s long as in Config; the beats are SaltlineSounds'
	local LOAD_T, LAY = 60/30, 85
	local LOW = V(-0.55, 2.30, -0.72)      -- where new shells hang, on the front of the belt
	local function posed(v) return { dy = I.dy + (v.dy or 0), pelvis = { -4, 0, 0 }, chest = { v.cx, v.cy, 0 }, head = { v.headx, v.heady, 0 }, L = EASY.L, R = EASY.R } end
	local function gunOf(v) return at(v.x, v.y, v.z, v.yaw, v.pitch, v.roll) end
	-- lying down: the same moves, smaller, at the shoulders
	local function lying(v, t, hold)
		local k = ease(math.min(t/0.18, (LOAD_T - t)/0.18))
		local gun = proneGunAt(0, 0):Lerp(CFrame.new(0.30, 1.36 + (v.y - 3.0)*0.5, -1.22) * CFrame.Angles(0, rad(v.yaw*0.6), 0) * CFrame.Angles(rad(math.clamp(v.pitch, -8, 34)*0.7), 0, 0) * CFrame.Angles(0, 0, rad(v.roll*0.8)), k)
		return pronePose { look = -8*k, face = 6*k, legL = 0.05, legR = 0.16, arms = proneGun(gun, function(g) return hold(g, V(-0.80, 0.62, -1.85)) end) }
	end

	-- Pump: rolled over to show the loading port, five shells thumbed up into it one after another, then racked hard
	local PUSHES = { 0.20, 0.50, 0.80, 1.10, 1.40 }
	local keys = { hx = { {0,HOLD.X}, {0.08,-0.20} }, hy = { {0,HOLD.Y}, {0.08,-0.26} }, hz = { {0,HOLD.Z}, {0.08,-1.28} }, push = { {0,0} } }
	for i, p in PUSHES do
		table.insert(keys.hx, { p, -0.06 }) table.insert(keys.hy, { p, 0.02 }) table.insert(keys.hz, { p, -1.08 }) table.insert(keys.push, { p - 0.05, 0 }) table.insert(keys.push, { p + 0.02, 1 })
		if i < #PUSHES then
			table.insert(keys.hx, { p + 0.15, -0.20 }) table.insert(keys.hy, { p + 0.15, -0.50 }) table.insert(keys.hz, { p + 0.15, -0.86 }) table.insert(keys.push, { p + 0.12, 0 })
		end
	end
	for n, v in { hx = HOLD.X, hy = HOLD.Y, hz = HOLD.Z } do table.insert(keys[n], { 1.58, v }) table.insert(keys[n], { 2, v }) end
	table.insert(keys.push, { 1.52, 0 }) table.insert(keys.push, { 2, 0 })
	local u = channels(with(keys, {
		x = { {0,I.x}, {0.17,0.58}, {1.42,0.58}, {1.62,0.56}, {1.76,0.50}, {2,I.x} }, y = { {0,I.y}, {0.17,3.04}, {1.42,3.06}, {1.60,3.22}, {1.70,3.30}, {1.80,3.18}, {2,I.y} },
		z = { {0,I.z}, {0.17,-0.82}, {1.42,-0.82}, {1.60,-0.80}, {1.70,-0.70}, {1.81,-0.90}, {2,I.z} },
		yaw = { {0,I.yaw}, {0.17,28}, {0.80,24}, {1.42,26}, {1.62,14}, {1.80,16}, {2,I.yaw} }, pitch = { {0,I.pitch}, {0.17,10}, {0.80,14}, {1.42,12}, {1.60,22}, {1.70,34}, {1.80,16}, {2,I.pitch} },
		roll = { {0,0}, {0.17,-40}, {1.42,-42}, {1.62,-4}, {1.70,8}, {1.80,-4}, {2,0} },
		cx = { {0,I.cx}, {0.20,-12}, {1.40,-13}, {1.62,-8}, {1.71,-1}, {1.81,-12}, {2,I.cx} }, cy = { {0,I.cy}, {0.20,-16}, {0.80,-12}, {1.40,-16}, {1.62,-28}, {1.71,-20}, {1.81,-30}, {2,I.cy} },
		headx = { {0,I.headx}, {0.20,-14}, {1.36,-14}, {1.62,4}, {2,I.headx} }, heady = { {0,I.heady}, {0.20,14}, {1.36,14}, {1.62,26}, {1.81,27}, {2,I.heady} },
	}))
	local function rack(t) return ramp(t, 1.63, 1.72) * (1 - ramp(t, 1.75, 1.84)) end
	local function pumped(t) local v = read(u, t) v.y += 0.05*v.push v.pitch += 3*v.push v.cx += 1.5*v.push return v end
	local function feed(v, t) return function(g) return g * V(v.hx, v.hy, v.hz + SLIDE*rack(t)) end end
	local function pumpLoad(t) local v = pumped(t) return gunPose(posed(v), gunOf(v), feed(v, t)) end
	local function pumpLoadLow(t) local v = pumped(t) return lying(v, t, feed(v, t)) end

	-- Double barrel: the left hand breaks the barrels down until they hang off the front, breech to the sky; both hulls fly out over the
	-- shoulder, two new shells are pushed down into it, and the barrels are swung up shut with a flick of the whole body
	local q = channels {
		x = { {0,I.x}, {0.13,0.52}, {0.40,0.46}, {0.90,0.46}, {1.34,0.48}, {1.58,0.80}, {1.72,0.46}, {2,I.x} }, y = { {0,I.y}, {0.13,3.00}, {0.28,2.94}, {0.40,3.20}, {0.52,3.10}, {0.86,2.92}, {0.90,2.86}, {1.00,2.92}, {1.24,2.86}, {1.34,2.92}, {1.58,2.82}, {1.72,3.18}, {1.82,3.12}, {2,I.y} },
		z = { {0,I.z}, {0.13,-0.84}, {0.40,-0.72}, {0.60,-0.84}, {1.34,-0.86}, {1.58,-0.84}, {1.72,-0.92}, {2,I.z} },
		yaw = { {0,I.yaw}, {0.13,38}, {0.40,24}, {0.80,30}, {1.34,30}, {1.58,36}, {1.72,12}, {1.82,16}, {2,I.yaw} },
		pitch = { {0,I.pitch}, {0.13,16}, {0.26,14}, {0.40,40}, {0.50,37}, {0.80,18}, {1.34,17}, {1.58,14}, {1.72,20}, {1.80,10}, {2,I.pitch} }, roll = { {0,0}, {0.13,10}, {0.40,-8}, {0.80,-14}, {1.34,-14}, {1.58,-22}, {1.72,8}, {1.82,4}, {2,0} },
		open = { {0.06,0}, {0.20,1}, {1.56,1}, {1.72,0} }, off = { {0.44,0}, {0.62,1}, {1.36,1}, {1.54,0} }, belt = { {0.46,0}, {0.64,1}, {0.70,1}, {0.86,0} },
		hx = { {0,-0.12}, {0.84,-0.12}, {0.90,-0.08}, {1.02,-0.10}, {1.24,-0.02}, {1.36,-0.14}, {2,-0.14} }, hy = { {0,0.98}, {0.84,1.00}, {0.90,0.80}, {1.02,1.00}, {1.16,1.00}, {1.24,0.80}, {1.36,0.88}, {2,0.88} }, hz = { {0,-0.78}, {0.84,-0.78}, {0.90,-0.90}, {1.02,-0.78}, {1.16,-0.78}, {1.24,-0.90}, {1.36,-0.90}, {2,-0.90} },
		dy = { {0,0}, {0.28,-0.05}, {0.40,0.05}, {0.60,0}, {1.58,-0.10}, {1.72,0.05}, {2,0} },
		cx = { {0,I.cx}, {0.28,-13}, {0.40,1}, {0.60,-10}, {0.90,-15}, {1.34,-15}, {1.58,-17}, {1.72,-3}, {1.84,-9}, {2,I.cx} }, cy = { {0,I.cy}, {0.28,-22}, {0.40,-26}, {0.66,-4}, {0.90,-14}, {1.34,-14}, {1.58,-4}, {1.72,-32}, {1.84,-28}, {2,I.cy} },
		headx = { {0,I.headx}, {0.20,-10}, {0.40,-2}, {0.66,-18}, {1.34,-18}, {1.58,-10}, {1.74,2}, {2,I.headx} }, heady = { {0,I.heady}, {0.20,16}, {0.66,10}, {1.34,14}, {1.72,30}, {2,I.heady} },
	}
	local function clamp01(x) return math.clamp(x, 0, 1) end
	local function serve(v)
		return function(g, belt) return (g * onBarrels(clamp01(v.open))):Lerp((g * V(v.hx, v.hy, v.hz)):Lerp(if typeof(belt) == "Vector3" then belt else LOW, clamp01(v.belt)), clamp01(v.off)) end
	end
	local function breakLoad(t) local v = read(q, t) return gunPose(posed(v), gunOf(v), serve(v)) end
	-- lying down there is no room under the gun: it is tipped on its side and the barrels fold out over the ground
	local function breakLoadLow(t) local v = read(q, t) v.roll += LAY*clamp01(v.open) return lying(v, t, serve(v)) end
	FLATLOAD.Pump = function(t) local v = pumped(t) return v, feed(v, t), rack(t) end
	FLATLOAD.Break = function(t) local v = read(q, t) return v, serve(v), clamp01(v.open) end

	---------------- draw, from the sling across the back: the fist closes on the grip behind the right hip, rips the gun out around the
	-- side, muzzle at the sky, chops it down into the left hand, ready at the hip; then the pump is racked, or the barrels are broken for a
	-- look and flicked shut, and it sinks to the ready
	local DRAW_T = 39/30
	local s38, c38 = math.sin(rad(38)), math.cos(rad(38))
	local d = channels {
		cx = { {0,-12}, {0.12,-17}, {0.30,-3}, {0.50,-17}, {0.62,-12}, {0.86,-6}, {1.0,-12}, {1.3,I.cx} }, cy = { {0,-34}, {0.12,-42}, {0.30,-30}, {0.50,-46}, {0.66,-42}, {0.86,-24}, {1.0,-32}, {1.3,I.cy} },
		headx = { {0,8}, {0.50,14}, {0.66,9}, {0.80,-10}, {0.94,-10}, {1.08,4}, {1.3,I.headx} }, heady = { {0,30}, {0.12,38}, {0.30,28}, {0.50,44}, {0.66,40}, {0.84,18}, {1.3,I.heady} },
		dy = { {0,-0.06}, {0.12,-0.16}, {0.30,0.04}, {0.50,-0.20}, {0.66,-0.12}, {1.3,0} }, on = { {0,0}, {0.36,0}, {0.54,1} },
	}
	local function drawS(pump)
		local first = chestOf(pose(with(posed { cx = -12, cy = -34, headx = 8, heady = 30 }, { LA = { 0, 0, 0 }, RA = { 0, 0, 0 }, LE = 0, RE = 0 })))
		local slung = first * CFrame.fromMatrix(V(0.56, -0.05, 0.85), V(0, 0, -1), V(c38, s38, 0))      -- as SaltlineGear hangs it there
		local way = { { 0, slung }, { 0.10, slung + V(0.05, -0.10, 0.06) }, { 0.27, at(1.50, 2.62, 0.40, 20, 104) }, { 0.36, at(1.38, 3.05, -0.25, 6, 72) }, { 0.45, at(1.24, 2.96, -0.46, 4, 24) }, { 0.54, at(1.20, 2.62, -0.58, 3, -5) }, { 0.66, at(1.20, 2.64, -0.50, 3, 0) },
			{ 0.78, at(0.46, 3.30, -0.80, 22, 14, -14) }, { 0.88, at(0.46, 3.36, -0.72, 20, if pump then 24 else 12, if pump then 4 else -18) }, { 1.00, at(0.44, 3.28, -0.86, 18, 9, 0) }, { 1.08, at(0.46, 3.24, -0.82, 22, 6) }, { DRAW_T, at(I.x, I.y, I.z, I.yaw, I.pitch) } }
		return function(t)
			local v, i = read(d, t), 1
			while i < #way - 1 and t > way[i + 1][1] do i += 1 end
			local gun = way[i][2]:Lerp(way[i + 1][2], ease((t - way[i][1])/(way[i + 1][1] - way[i][1])))
			local worked = ramp(t, 0.80, 0.88) * (1 - ramp(t, 0.93, 1.01))
			return gunPose(posed(v), gun, function(g, chest)
				return (chest * V(-0.30, 0.74, -0.95)):Lerp(g * (if pump then onPump(worked) else onBarrels(worked*25.2/DROP)), clamp01(v.on)), V(-1, -0.5, 0.1):Lerp(V(-0.6, -1, 0), clamp01(v.on))
			end)
		end
	end

	add("ShotgunIdle", GUN_T, idle, A.Action, { loop = true })
	add("ShotgunWalk", MOVE.T, walkS, A.Action, { loop = true, speed = MOVE.speed, marks = STEPS })
	add("ShotgunRun", run.T, runS, A.Action3, { loop = true, speed = run.speed, marks = { { 0, "Footstep", "L" }, { run.T/2, "Footstep", "R" } } })
	add("ShotgunCrouch", GUN_T, crouch, A.Action, { loop = true })
	add("ShotgunSlide", slide.T, gunSlide(gunPose, idle, fore, { brace = true, cy = -56, yaw = 16, at = Vector3.new(0.16, -0.56, -0.95) }), A.Action4, { travel = slide.travel, marks = { { 0.2333, "SlideStart" }, { 0.7667, "SlideEnd" } } })
	add("ShotgunDive", dive.T, gunDive(gunPose, idle, HOLD), A.Action4, { travel = dive.travel, marks = { { 0.20, "Launch" }, { 0.5667, "HandsDown" }, { 0.9667, "FeetDown" } } })
	add("ShotgunAim", GUN_T, aim(0), A.Action, { loop = true })
	add("ShotgunAimUp", GUN_T, aim(50), A.Action, { loop = true })
	add("ShotgunAimDown", GUN_T, aim(-50), A.Action, { loop = true })
	add("ShotgunProne", GUN_T, proneS(0), A.Action, { loop = true })
	add("ShotgunProneUp", GUN_T, proneS(30), A.Action, { loop = true })
	add("ShotgunCrawl", CRAWL_T, crawl, A.Action, { loop = true, speed = CRAWL_SPEED })
	for name, pump in { Pump = true, Break = false } do
		local T, shot = if pump then PUMP_T else BREAK_T, if pump then { { 0, "Shot" }, { 0.30, "Pump" } } else { { 0, "Shot" } }
		for way, look in { Fire = 0, FireUp = 50, FireDown = -50 } do add(name .. way, T, aim(look, pump), A.Action4, { upper = true, marks = shot }) end
		for way, look in { ProneFire = 0, ProneFireUp = 30 } do add(name .. way, T, proneS(look, pump), A.Action4, { upper = true, marks = shot }) end
		local beats = if pump then { { 0.20, "Shell" }, { 0.50, "Shell" }, { 0.80, "Shell" }, { 1.10, "Shell" }, { 1.40, "Shell" }, { 1.70, "Pump" } } else { { 0.1333, "Open" }, { 0.40, "Hulls" }, { 0.90, "Shell" }, { 1.2333, "Shell" }, { 1.7333, "Shut" } }
		add(name .. "Reload", LOAD_T, if pump then pumpLoad else breakLoad, A.Action4, { upper = true, marks = beats })
		add(name .. "ProneReload", LOAD_T, if pump then pumpLoadLow else breakLoadLow, A.Action4, { upper = true, marks = beats })
		add(name .. "Draw", DRAW_T, drawS(pump), A.Action4, { upper = true })
	end
end)()

---------------------------------------------------------------- snipers
-- One hold for the AWM, the SVD and the Barrett M82: the left hand far out behind the magazine, the stock in the shoulder of a body that
-- stands side-on, so that a stock this long goes past the chest and never out of the back. "AWM", "SVD" and "Barrett" are what each does its
-- own way: firing and reloading. The right hand lets go of the grip to work the bolt; the clip keeps how the rifle then sits in that hand as the
-- pose Handle, and GunParts turns the real one by it. GunParts moves the bolts by the same clocks.
;(function()
	local A, V = Enum.AnimationPriority, Vector3.new
	-- The rifles sit a little higher in the palm than the other guns, so that the hand closes around the pistol grip, and the SVD and the Barrett
	-- further back, for their grips are further forward (Arsenal: OWN). Every position below is that of the rifle, not of the palm.
	local PALM = CFrame.new(0, -0.12, 0)
	local gunPoseAt, proneGunHeld = gunPose, proneGun
	local function lower(gun) return if type(gun) == "function" then function(chest) return gun(chest) * PALM end else gun * PALM end
	local function gunPose(b, gun, reach) return gunPoseAt(b, lower(gun), function(g, chest) return reach(g * PALM:Inverse(), chest) end) end
	local function proneGun(gun, reach) return proneGunHeld(lower(gun), function(g) return reach(g * PALM:Inverse()) end) end
	local HOLD, NEAR = V(-0.10, 0.20, -1.72), V(-0.17, 0.10, -0.98)      -- the left palm; NEAR: lying down it holds the magazine, the arm is on the ground
	-- knob: where the palm meets the handle. lift: degrees it is turned up before it comes back. back: how far. out, over: the size of a shot
	local GUNS = {
		AWM = { shot = 30/30, load = 69/30, mag = V(0, -0.22, -0.82), knob = V(0.36, 0.44, -0.12), lift = 55, back = 0.48, kick = { back = 0.20, rise = 0.10, pitch = 15, roll = -4, lean = 14, turn = -7, sit = 0.10, slow = 1.15 }, heavy = 1 },
		SVD = { shot = 12/30, load = 66/30, mag = V(0, -0.36, -1.29), knob = V(0.32, 0.46, -0.72), lift = 0, back = 0.495, kick = { back = 0.14, rise = 0.05, pitch = 8, roll = -3, lean = 8, turn = -5, sit = 0.05, slow = 0.85 }, heavy = 0.8 },
		Barrett = { shot = 27/30, load = 102/30, mag = V(0, -0.40, -1.09), knob = V(0.34, 0.65, -0.72), lift = 0, back = 0.504, kick = { back = 0.30, rise = 0.16, pitch = 23, roll = -7, lean = 22, turn = -13, sit = 0.18, slow = 1.7 }, heavy = 1.6 },
	}
	for name, z in { SVD = 0.15, Barrett = 0.11 } do local g = GUNS[name] g.mag += V(0, 0, z) g.knob += V(0, 0, z) end
	local STAND = { L = { x = -0.60, f = 0.74, y = ANKLE, pitch = 0, yaw = 4 }, R = { x = 0.66, f = -0.66, y = ANKLE, pitch = 0, yaw = -44 } }
	local EASY = { L = { x = -0.62, f = 0.30, y = ANKLE, pitch = 0, yaw = 12 }, R = { x = 0.66, f = -0.24, y = ANKLE, pitch = 0, yaw = -24 } }
	local function at(x, y, z, yaw, pitch, roll) return CFrame.new(x, y, z) * CFrame.Angles(0, rad(yaw), 0) * CFrame.Angles(rad(pitch), 0, 0) * CFrame.Angles(0, 0, rad(roll or 0)) end
	local function ramp(t, a, b) return ease((t - a)/(b - a)) end
	local function fore(g) return g * HOLD end
	local function near(g) return g * NEAR end
	local function read(ch, t) local v = {} for n, f in ch do v[n] = f(t) end return v end
	local function add(name, T, fn, prio, more) table.insert(HEFT, with({ name = name, T = T, prio = prio, fn = fn }, more or {})) end

	-- The right hand on its way from the grip (k = 0) to the bolt (k = 1); the rifle stays where it is
	local function onBolt(p, gun, g, k, lifted, back)
		local a = rad(g.lift*lifted)
		local x, y = g.knob.X, g.knob.Y - 0.54
		local knob = gun * (if g.lift > 0 then V(x*cos(a) - y*sin(a), 0.54 + x*sin(a) + y*cos(a), g.knob.Z + g.back*back) else g.knob + V(0, 0, g.back*back))
		if k > 0.001 then
			local chest, fore = chestOf(p), nil
			local wrist, upper, lower = knob, nil, nil
			for _ = 1, 6 do
				upper, lower, fore = solveArm(chest, 1, wrist, V(1, 0, 0.4))
				wrist = knob - fore.UpVector * -0.28
			end
			local grip = gun * PALM * GRIP:Inverse()
			local there = fore.Rotation + (wrist - (fore.Rotation * WRIST_R.Position))
			local hand = grip:Lerp(there, k) + gun.RightVector * (0.10*sin(math.pi*k))      -- a little out, around the stock
			p.RightUpperArm, p.RightLowerArm, fore = solveArm(chest, 1, (hand * WRIST_R).Position, V(0.75, -1, 0.15):Lerp(V(1, 0, 0.4), k))
			p.RightHand = fore:Inverse() * hand.Rotation
			p.Handle = (hand * GRIP):Inverse() * gun * PALM
		else
			p.Handle = CFrame.identity
		end
		return p
	end

	-- Ready: across the body, muzzle high on the left, the stock down by the right hip, knees soft
	local I = { x = 0.74, y = 2.62, z = -0.66, yaw = 40, pitch = 27, roll = 0, cx = -7, cy = -20, headx = 5, heady = 18, dy = -0.18 }
	local function idle(t)
		return gunPose({
			dy = I.dy + 0.014*sway(t, 0.2), dx = 0.04 + 0.03*sway(t, 0, 1), pelvis = { -4, 0, 1 }, chest = { I.cx + 2*sway(t), I.cy - 1.5*sway(t, 0.4, 1), -1 }, chestY = 0.02*sway(t),
			head = { I.headx - 1.5*sway(t, 0.7), I.heady + 6*sway(t, 0.9, 1), 0 }, L = EASY.L, R = EASY.R,
		}, at(I.x + 0.01*sway(t, 1, 1), I.y + 0.035*sway(t, 0.7), I.z, I.yaw + 1.2*sway(t, 1.2, 1), I.pitch + 1.2*sway(t, 1)), fore)
	end
	local walkS = walk(-11, -20, function(b, p, heave, beat)
		local late = -cos(4*pi*(p - 0.20))
		return gunPose(b, at(0.74 + 0.05*beat, 2.76 + b.dy + 0.06*heave, -0.68, 42 + 4*beat, 20 + 1.6*late, 1.5*beat), fore)
	end)
	-- The war run, the rifle clutched across the chest
	local runS = gait(with(run, { arms = noArms, hipYaw = 7, chestYaw = 6, lean = { -18, -13, 21 }, pitchBob = 3.5, jolt = 5, dip = 3.5,
		hold = function(b, p)
			return gunPose(b, function(chest)
				local step, side = cos(4*pi*(p - 0.16)), cos(2*pi*(p - 0.10))
				return CFrame.new(chest * V(0.76 + 0.04*side, 0.34 + 0.08*step, -0.84)) * CFrame.Angles(0, rad(50 + 3*side), 0) * CFrame.Angles(rad(30 + 3*step), 0, 0)
			end, fore)
		end }))

	-- Aimed: side-on, cheek on the stock, the eye behind the scope. It turns up and down around the shoulder.
	local SHOULDER, CY = V(0.80, 3.36, 0.02), -66
	local function shoulderGun(a, w) return CFrame.new(SHOULDER) * CFrame.Angles(rad(a), 0, 0) * CFrame.new(0, -0.18 + 0.010*sway(w, 0.5), -1.02) end
	local kick = curve { {0,0.5}, {0.0333,1}, {0.0667,0.94}, {0.1333,0.55}, {0.20,0.18}, {0.2667,-0.08}, {0.3333,-0.06}, {0.42,0}, {3,0} }
	local function jolted(gun, K, k, climb) return gun * CFrame.new(0, 0, K.back*k) * CFrame.Angles(rad(K.pitch*(climb or 1)*k), 0, rad(K.roll*k)) + V(0, K.rise*k*(2*(climb or 1) - 1), 0) end
	-- AWM after a shot: seconds. The hand is there, handle up, back, forward, down, hand on the grip again (GunParts and Sounds.AFTER use the same)
	local function cycled(t) return ramp(t, 0.22, 0.34) * (1 - ramp(t, 0.73, 0.88)), ramp(t, 0.34, 0.42) * (1 - ramp(t, 0.66, 0.73)), ramp(t, 0.42, 0.53) * (1 - ramp(t, 0.56, 0.66)) end
	local function aim(look, g)
		return function(t)
			local w = if g then 0 else t
			local K, k = g and g.kick, if g then kick(t/g.kick.slow) else 0
			local hand, up, back = 0, 0, 0
			if g and g.lift > 0 then hand, up, back = cycled(t) end
			local high, low = math.max(look, 0)/50, math.max(-look, 0)/50
			local gun = shoulderGun(look + 0.3*sway(w, 0.6), w) * CFrame.new(0, 0, 0.42*high) + V(0.10*low, -0.02*low, 0.10*low)
			if g then gun = jolted(gun, K, k, 1 - 0.5*high) * CFrame.new(0, -0.03*hand, 0.05*back) * CFrame.Angles(rad(-2*hand + 3*back), 0, rad(-7*hand)) end
			K = K or { lean = 0, turn = 0, sit = 0 }
			local p = gunPose({
				dy = -0.40 + 0.01*sway(w) - K.sit*k, pelvis = { -6, -14, 0 }, chest = { -10 + 26*high - 14*low + 0.8*sway(w) + K.lean*k + 3*back, CY + 14 + K.turn*k + 3*back, 0 }, chestY = 0.012*sway(w) + 0.03*k,
				head = { 9 + 14*high - 20*low - K.lean*0.7*k - 2*back, -CY - 2 - K.turn*k - 3*back, -9 }, L = STAND.L, R = STAND.R,
			}, gun, function(at) return at * HOLD:Lerp(V(-0.16, 0.12, -1.20), high) end)
			return if g then onBolt(p, gun, g, hand, up, back) else p
		end
	end
	-- Crouched: one knee nearly down, the rifle up and ready just under the eye
	local function crouch(t)
		local down = -0.96 + 0.012*sway(t, 0.2)
		return gunPose({
			dy = down, dx = 0.02*sway(t, 0, 1), pelvis = { -3, -8, 0 }, chest = { -12 + 1.6*sway(t), -50, 0 }, chestY = 0.015*sway(t), head = { 11 - 1.2*sway(t, 0.7), 54 + 3*sway(t, 0.9, 1), -4 },
			L = { x = -0.60, f = 0.62, y = ANKLE, pitch = 0, yaw = 10 }, R = { x = 0.62, f = -0.6, y = 0.6, pitch = -46, yaw = -8 },
		}, CFrame.new(0, down + 0.40 - 0.24 + 0.02*sway(t, 0.6), 0.06) * shoulderGun(5 + 0.8*sway(t, 0.9), 0), fore)
	end

	-- Lying down, the way it is meant to be fired
	local function proneGunAt(a, w) return CFrame.new(0.66, 1.22, -0.95) * CFrame.Angles(rad(a), 0, 0) * CFrame.new(0, -0.42 + 0.01*sway(w, 0.5), -0.46 + 0.12*a/30) end
	local function proneS(up, g)
		return function(t)
			local w = if g then 0 else t
			local K, k = g and g.kick, if g then kick(t/g.kick.slow) else 0
			local hand, lifted, back = 0, 0, 0
			if g and g.lift > 0 then hand, lifted, back = cycled(t) end
			local gun = proneGunAt(up + 0.3*sway(w, 0.6), w)
			if g then gun = jolted(gun, K, k*0.55, 1 - 0.5*up/30) * CFrame.Angles(rad(2*back), 0, rad(-6*hand)) end
			local p = pronePose { up = up, breath = 0.8*sway(w) + (if K then K.lean*0.3*k else 0), look = up*0.8 - 1 + 0.6*sway(w, 0.8) - 3*k, legL = 0.05, legR = 0.16, arms = proneGun(gun, near) }
			return if g then onBolt(p, gun, g, hand, lifted, back) else p
		end
	end
	local function crawl(t)
		return crawlBody(t, function(w)
			return proneGun(function() return at(0.74 + 0.05*sin(w), 1.04 + 0.05*cos(2*w), -1.42 - 0.20*sin(w), 58 + 10*sin(w), 10 + 3*cos(w)) end, fore)
		end)
	end

	---------------- reloads: magazine out at 0.20 of it, in at 0.71, the bolt at 0.85 (SaltlineSounds); written in shares of the length
	local LOW = V(-0.62, 2.20, -0.62)      -- the pouch on the belt
	local r = channels {
		x = { {0,I.x}, {0.10,0.80}, {0.74,0.78}, {0.84,0.74}, {1,I.x} }, y = { {0,I.y}, {0.10,2.94}, {0.19,2.98}, {0.24,3.06}, {0.42,2.92}, {0.66,2.96}, {0.71,3.12}, {0.76,3.00}, {0.84,3.04}, {0.88,3.08}, {0.93,3.02}, {1,I.y} },
		z = { {0,I.z}, {0.10,-0.74}, {0.71,-0.76}, {0.84,-0.86}, {0.885,-0.76}, {0.93,-0.92}, {1,I.z} },
		yaw = { {0,I.yaw}, {0.10,30}, {0.42,34}, {0.71,28}, {0.84,20}, {0.93,18}, {1,I.yaw} }, pitch = { {0,I.pitch}, {0.10,17}, {0.19,15}, {0.24,24}, {0.42,20}, {0.66,20}, {0.71,28}, {0.76,18}, {0.84,10}, {0.885,15}, {0.93,7}, {1,I.pitch} },
		roll = { {0,0}, {0.10,15}, {0.24,20}, {0.66,17}, {0.71,10}, {0.84,-12}, {0.93,-10}, {1,0} },
		dy = { {0,0}, {0.10,-0.04}, {0.24,0.02}, {0.45,-0.10}, {0.66,-0.08}, {0.71,0.06}, {0.78,-0.03}, {0.885,-0.06}, {1,0} },
		cx = { {0,I.cx}, {0.12,-13}, {0.24,-7}, {0.45,-17}, {0.66,-13}, {0.71,-3}, {0.78,-10}, {0.885,-5}, {0.93,-13}, {1,I.cx} }, cy = { {0,I.cy}, {0.12,-24}, {0.24,-12}, {0.45,2}, {0.66,-18}, {0.71,-28}, {0.84,-40}, {0.885,-48}, {0.93,-36}, {1,I.cy} },
		headx = { {0,I.headx}, {0.12,-9}, {0.45,-15}, {0.66,-13}, {0.78,-6}, {0.88,-6}, {1,I.headx} }, heady = { {0,I.heady}, {0.12,20}, {0.45,-6}, {0.66,14}, {0.84,34}, {1,I.heady} },
		mag = { {0.03,0}, {0.15,1}, {0.735,1}, {0.83,0} }, drop = { {0.20,0}, {0.245,0.7}, {0.30,1}, {0.62,1}, {0.68,0.45}, {0.71,0}, {0.735,0} }, belt = { {0.25,0}, {0.41,1}, {0.46,1}, {0.62,0} },
	}
	local function clamp01(x) return math.clamp(x, 0, 1) end
	-- the hand on the bolt: there, handle up, back
	local function charged(s) return ramp(s, 0.765, 0.84) * (1 - ramp(s, 0.935, 1)), ramp(s, 0.84, 0.86) * (1 - ramp(s, 0.92, 0.94)), ramp(s, 0.86, 0.885) * (1 - ramp(s, 0.90, 0.925)) end
	local function left(g, v, low, hold)
		return function(gun)
			local held = gun * (g.mag + V(0, -0.62*clamp01(v.drop), 0.10*clamp01(v.drop)))
			return (gun * (hold or HOLD)):Lerp(held:Lerp(low or LOW, clamp01(v.belt)), clamp01(v.mag))
		end
	end
	local function load(g)
		return function(t)
			local s = t/g.load
			local v, h = read(r, s), g.heavy
			local hand, up, back = charged(s)
			local out = clamp01(v.mag)      -- a heavy magazine drags the rifle and the shoulders down
			local gun = at(v.x, v.y - 0.05*(h - 1)*out, v.z + 0.15*(-0.82 - g.mag.Z)*out, v.yaw, v.pitch - 5*(h - 1)*clamp01(v.drop), v.roll)
			local p = gunPose({ dy = I.dy + v.dy*h, pelvis = { -4, 0, 0 }, chest = { I.cx + (v.cx - I.cx)*(0.6 + 0.4*h), v.cy, 0 }, head = { v.headx, v.heady, 0 }, L = EASY.L, R = EASY.R }, gun, left(g, v))
			return onBolt(p, gun, g, hand, up, back)
		end
	end
	local function loadLow(g)
		return function(t)
			local s = t/g.load
			local v = read(r, s)
			local hand, up, back = charged(s)
			local k = ease(math.min(s/0.09, (1 - s)/0.06))
			local gun = proneGunAt(0, 0):Lerp(CFrame.new(0.84, 0.98 + (v.y - 2.9)*0.4, -1.46 + 0.6*(-0.82 - g.mag.Z)) * CFrame.Angles(0, rad(v.yaw*0.35), 0) * CFrame.Angles(rad(v.pitch*0.55), 0, 0) * CFrame.Angles(0, 0, rad(v.roll*1.6)), k)
			local p = pronePose { look = -7*k, face = 6*k, legL = 0.05, legR = 0.16, arms = proneGun(gun, left(g, with(v, { drop = v.drop*0.55 }), V(-0.86, 0.60, -1.80), NEAR)) }
			return onBolt(p, gun, g, hand, up, back)
		end
	end

	---------------- draw, from the sling: torn off the back by the grip, the long barrel swung up over the head and brought down into the left hand,
	-- the stock slammed into the shoulder for one look through the scope, and down to the ready
	local DRAW_T = 45/30
	local s38, c38 = math.sin(rad(38)), math.cos(rad(38))
	local d = channels {
		cx = { {0,-12}, {0.13,-18}, {0.34,0}, {0.56,-18}, {0.70,-10}, {1.02,-10}, {1.5,I.cx} }, cy = { {0,-34}, {0.13,-44}, {0.34,-26}, {0.56,-52}, {0.72,-62}, {1.02,-62}, {1.26,-30}, {1.5,I.cy} },
		headx = { {0,8}, {0.34,-4}, {0.56,14}, {0.72,9}, {1.02,9}, {1.5,I.headx} }, heady = { {0,30}, {0.13,40}, {0.34,24}, {0.56,48}, {0.72,60}, {1.02,60}, {1.26,28}, {1.5,I.heady} }, headz = { {0,0}, {0.56,0}, {0.72,-8}, {1.02,-8}, {1.2,0}, {1.5,0} },
		dy = { {0,-0.06}, {0.13,-0.18}, {0.34,0.06}, {0.56,-0.26}, {0.72,-0.18}, {1.02,-0.20}, {1.5,0} }, on = { {0,0}, {0.40,0}, {0.58,1} },
	}
	local first = chestOf(pose { dy = I.dy, pelvis = { -4, 0, 0 }, chest = { -12, -34, 0 }, head = { 8, 30, 0 }, L = EASY.L, R = EASY.R, LA = { 0, 0, 0 }, RA = { 0, 0, 0 }, LE = 0, RE = 0 })
	local slung = first * CFrame.fromMatrix(V(0.56, -0.05, 0.85), V(0, 0, -1), V(c38, s38, 0))      -- as SaltlineGear hangs it there
	local up = CFrame.new(0, 0.10, 0) * shoulderGun(0, 0)
	local way = { { 0, slung }, { 0.11, slung + V(0.05, -0.10, 0.06) }, { 0.29, at(1.46, 2.72, 0.36, 14, 106) }, { 0.40, at(1.30, 3.20, -0.20, 4, 78) }, { 0.50, at(1.10, 3.16, -0.56, 10, 30) }, { 0.60, at(0.92, 2.86, -0.88, 12, -6) },
		{ 0.74, up }, { 0.80, up * CFrame.new(0, 0, 0.05) }, { 1.02, up }, { 1.20, at(0.72, 2.80, -0.84, 22, 6, 4) }, { DRAW_T, at(I.x, I.y, I.z, I.yaw, I.pitch) } }
	local function draw(t)
		local v, i = read(d, t), 1
		while i < #way - 1 and t > way[i + 1][1] do i += 1 end
		local gun = way[i][2]:Lerp(way[i + 1][2], ease((t - way[i][1])/(way[i + 1][1] - way[i][1])))
		return gunPose({ dy = I.dy + v.dy, pelvis = { -4, 0, 0 }, chest = { v.cx, v.cy, 0 }, head = { v.headx, v.heady, v.headz }, L = EASY.L, R = EASY.R }, gun, function(g, chest)
			return (chest * V(-0.30, 0.74, -0.95)):Lerp(g * HOLD, clamp01(v.on)), V(-1, -0.5, 0.1):Lerp(V(-0.6, -1, 0), clamp01(v.on))
		end)
	end

	add("SniperIdle", GUN_T, idle, A.Action, { loop = true })
	add("SniperWalk", MOVE.T, walkS, A.Action, { loop = true, speed = MOVE.speed, marks = { { 0, "Footstep", "L" }, { MOVE.T/2, "Footstep", "R" } } })
	add("SniperRun", run.T, runS, A.Action3, { loop = true, speed = run.speed, marks = { { 0, "Footstep", "L" }, { run.T/2, "Footstep", "R" } } })
	add("SniperCrouch", GUN_T, crouch, A.Action, { loop = true })
	add("SniperSlide", slide.T, gunSlide(gunPose, idle, fore, { brace = true, cy = -56, yaw = 34, at = Vector3.new(0.0, -0.5, -1.4) }), A.Action4, { travel = slide.travel, marks = { { 0.2333, "SlideStart" }, { 0.7667, "SlideEnd" } } })
	add("SniperDive", dive.T, gunDive(gunPose, idle, HOLD), A.Action4, { travel = dive.travel, marks = { { 0.20, "Launch" }, { 0.5667, "HandsDown" }, { 0.9667, "FeetDown" } } })
	add("SniperAim", GUN_T, aim(0), A.Action, { loop = true })
	add("SniperAimUp", GUN_T, aim(50), A.Action, { loop = true })
	add("SniperAimDown", GUN_T, aim(-50), A.Action, { loop = true })
	add("SniperProne", GUN_T, proneS(0), A.Action, { loop = true })
	add("SniperProneUp", GUN_T, proneS(30), A.Action, { loop = true })
	add("SniperCrawl", CRAWL_T, crawl, A.Action, { loop = true, speed = CRAWL_SPEED })
	add("SniperDraw", DRAW_T, draw, A.Action4, { upper = true })
	for name, g in GUNS do
		local shot = if g.lift > 0 then { { 0, "Shot" }, { 0.35, "Bolt" } } else { { 0, "Shot" } }
		add(name .. "Fire", g.shot, aim(0, g), A.Action4, { upper = true, marks = shot })
		add(name .. "FireUp", g.shot, aim(50, g), A.Action4, { upper = true, marks = shot })
		add(name .. "FireDown", g.shot, aim(-50, g), A.Action4, { upper = true, marks = shot })
		add(name .. "ProneFire", g.shot, proneS(0, g), A.Action4, { upper = true, marks = shot })
		add(name .. "ProneFireUp", g.shot, proneS(30, g), A.Action4, { upper = true, marks = shot })
		local beats = { { 0.20*g.load, "MagOut" }, { 0.71*g.load, "MagIn" }, { 0.85*g.load, "Bolt" } }
		add(name .. "Reload", g.load, load(g), A.Action4, { upper = true, marks = beats })
		add(name .. "ProneReload", g.load, loadLow(g), A.Action4, { upper = true, marks = beats })
	end
end)()
---------------------------------------------------------------- rifles
-- One hold for the M4A1, the AK-47, the SCAR-L and the AUG: at the low ready, the stock already in the shoulder and the muzzle down, so that aiming
-- is only a lift. Built like the snipers (above), quicker. "M4", "AK", "SCAR" and "AUG" are what each does its own way: firing and reloading.
-- The AK's bolt is pulled by the right hand (the pose Handle, see the snipers), the handles of the SCAR and the AUG by the left, and on the M4 the
-- left palm slaps the bolt release. The left hand of the AUG is on its foregrip; in the shared clips GunParts puts it there.
;(function()
	local A, V = Enum.AnimationPriority, Vector3.new
	-- As the snipers: a little higher in the palm, and further back by dz, so that the hand closes around the pistol grip
	local PALM = CFrame.new(0, -0.12, 0)
	local gunPoseAt, proneGunHeld = gunPose, proneGun
	local function lower(gun) return if type(gun) == "function" then function(chest) return gun(chest) * PALM end else gun * PALM end
	local function gunPose(b, gun, reach) return gunPoseAt(b, lower(gun), function(g, chest) return reach(g * PALM:Inverse(), chest) end) end
	local function proneGun(gun, reach) return proneGunHeld(lower(gun), function(g) return reach(g * PALM:Inverse()) end) end
	local HOLD, NEAR = V(-0.08, 0.31, -1.58), V(-0.17, 0.12, -0.98)      -- the left palm; NEAR: lying down it holds the magazine, the arm is on the ground
	-- knob: where the right palm meets the bolt; pull: where the left one does; back: how far it comes; hold: a left hand of its own; dz: Arsenal (OWN)
	local GUNS = {
		M4 = { shot = 8/30, load = 45/30, dz = 0.15, mag = V(0, -0.30, -0.96), knob = V(0.3, 0.5, -0.6), pull = V(-0.30, 0.40, -0.62), lift = 0, back = 0, kick = { back = 0.08, rise = 0.02, pitch = 2.4, roll = -1.2, lean = 3.5, turn = -2.5, sit = 0.03, slow = 1 }, heavy = 0.85 },
		AK = { shot = 9/30, load = 54/30, dz = 0.10, mag = V(0, -0.34, -1.20), knob = V(0.32, 0.60, -0.78), lift = 0, back = 0.57, kick = { back = 0.12, rise = 0.04, pitch = 4.6, roll = -3, lean = 5.5, turn = -4.5, sit = 0.05, slow = 1.12 }, heavy = 1 },
		SCAR = { shot = 8/30, load = 48/30, dz = 0.09, mag = V(0, -0.28, -0.80), knob = V(0.3, 0.5, -0.6), pull = V(-0.30, 0.47, -0.86), lift = 0, back = 0.48, kick = { back = 0.10, rise = 0.03, pitch = 3.2, roll = -1.8, lean = 4.5, turn = -3, sit = 0.04, slow = 1 }, heavy = 0.92 },
		AUG = { shot = 8/30, load = 53/30, dz = 0.15, mag = V(0, -0.30, 0.62), knob = V(0.3, 0.5, -0.6), pull = V(-0.26, 0.57, -1.06), hold = V(-0.08, 0.05, -1.23), lift = 0, back = 0.45, bullpup = true, kick = { back = 0.07, rise = 0.02, pitch = 2, roll = -1, lean = 3, turn = -2, sit = 0.03, slow = 0.95 }, heavy = 0.9 },
	}
	for _, g in GUNS do for _, n in { "mag", "knob", "pull", "hold" } do if g[n] then g[n] += V(0, 0, g.dz) end end end
	local STAND = { L = { x = -0.60, f = 0.74, y = ANKLE, pitch = 0, yaw = 4 }, R = { x = 0.66, f = -0.66, y = ANKLE, pitch = 0, yaw = -44 } }
	local EASY = { L = { x = -0.62, f = 0.30, y = ANKLE, pitch = 0, yaw = 10 }, R = { x = 0.68, f = -0.34, y = ANKLE, pitch = 0, yaw = -24 } }
	local function at(x, y, z, yaw, pitch, roll) return CFrame.new(x, y, z) * CFrame.Angles(0, rad(yaw), 0) * CFrame.Angles(rad(pitch), 0, 0) * CFrame.Angles(0, 0, rad(roll or 0)) end
	local function ramp(t, a, b) return ease((t - a)/(b - a)) end
	local function fore(g) return g * HOLD end
	local function near(g) return g * NEAR end
	local function read(ch, t) local v = {} for n, f in ch do v[n] = f(t) end return v end
	local function add(name, T, fn, prio, more) table.insert(HEFT, with({ name = name, T = T, prio = prio, fn = fn }, more or {})) end

	-- The right hand on its way from the grip (k = 0) to the bolt (k = 1); the rifle stays where it is
	local function onBolt(p, gun, g, k, lifted, back)
		local a = rad(g.lift*lifted)
		local x, y = g.knob.X, g.knob.Y - 0.54
		local knob = gun * (if g.lift > 0 then V(x*cos(a) - y*sin(a), 0.54 + x*sin(a) + y*cos(a), g.knob.Z + g.back*back) else g.knob + V(0, 0, g.back*back))
		if k > 0.001 then
			local chest, fore = chestOf(p), nil
			local wrist, upper, lower = knob, nil, nil
			for _ = 1, 6 do
				upper, lower, fore = solveArm(chest, 1, wrist, V(1, 0, 0.4))
				wrist = knob - fore.UpVector * -0.28
			end
			local grip = gun * PALM * GRIP:Inverse()
			local there = fore.Rotation + (wrist - (fore.Rotation * WRIST_R.Position))
			local hand = grip:Lerp(there, k) + gun.RightVector * (0.10*sin(math.pi*k))      -- a little out, around the stock
			p.RightUpperArm, p.RightLowerArm, fore = solveArm(chest, 1, (hand * WRIST_R).Position, V(0.75, -1, 0.15):Lerp(V(1, 0, 0.4), k))
			p.RightHand = fore:Inverse() * hand.Rotation
			p.Handle = (hand * GRIP):Inverse() * gun * PALM
		else
			p.Handle = CFrame.identity
		end
		return p
	end

	-- Low ready: side-on, the stock in the shoulder, the muzzle at the ground ahead, the eyes up
	local I = { x = 0.65, y = 2.67, z = -0.82, yaw = 10, pitch = -24, roll = 0, cx = -9, cy = -44, headx = 6, heady = 44, dy = -0.20 }
	local function idle(t)
		return gunPose({
			dy = I.dy + 0.014*sway(t, 0.2), dx = 0.04 + 0.03*sway(t, 0, 1), pelvis = { -4, 0, 1 }, chest = { I.cx + 2*sway(t), I.cy - 1.5*sway(t, 0.4, 1), -1 }, chestY = 0.02*sway(t),
			head = { I.headx - 1.5*sway(t, 0.7), I.heady + 6*sway(t, 0.9, 1), 0 }, L = EASY.L, R = EASY.R,
		}, at(I.x + 0.01*sway(t, 1, 1), I.y + 0.035*sway(t, 0.7), I.z, I.yaw + 1.2*sway(t, 1.2, 1), I.pitch + 1.2*sway(t, 1)), fore)
	end
	local walkS = walk(-12, -46, function(b, p, heave, beat)
		local late = -cos(4*pi*(p - 0.20))
		return gunPose(b, at(0.66 + 0.04*beat, 2.72 + b.dy + 0.05*heave, -0.82, 12 + 3*beat, -18 + 1.6*late, 1.5*beat), fore)
	end)
	-- The war run, the rifle clutched across the chest
	local runS = gait(with(run, { arms = noArms, hipYaw = 7, chestYaw = 6, lean = { -18, -13, 21 }, pitchBob = 3.5, jolt = 5, dip = 3.5,
		hold = function(b, p)
			return gunPose(b, function(chest)
				local step, side = cos(4*pi*(p - 0.16)), cos(2*pi*(p - 0.10))
				return CFrame.new(chest * V(0.74 + 0.05*side, 0.30 + 0.10*step, -0.86)) * CFrame.Angles(0, rad(54 + 4*side), 0) * CFrame.Angles(rad(24 + 4*step), 0, 0)
			end, fore)
		end }))

	-- Aimed: side-on, cheek on the stock, the eye behind the scope. It turns up and down around the shoulder.
	local SHOULDER, CY = V(0.80, 3.34, 0.02), -64
	local function shoulderGun(a, w) return CFrame.new(SHOULDER) * CFrame.Angles(rad(a), 0, 0) * CFrame.new(0, -0.18 + 0.010*sway(w, 0.5), -1.02) end
	local kick = curve { {0,0.55}, {0.0333,1}, {0.0667,0.78}, {0.1333,0.28}, {0.20,-0.06}, {0.2667,0}, {3,0} }      -- over before the next shot of a burst
	local function jolted(gun, K, k, climb) return gun * CFrame.new(0, 0, K.back*k) * CFrame.Angles(rad(K.pitch*(climb or 1)*k), 0, rad(K.roll*k)) + V(0, K.rise*k*(2*(climb or 1) - 1), 0) end
	local function aim(look, g)
		return function(t)
			local w = if g then 0 else t
			local K, k = g and g.kick, if g then kick(t/g.kick.slow) else 0
			local hand, up, back = 0, 0, 0
			local high, low = math.max(look, 0)/50, math.max(-look, 0)/50
			local gun = shoulderGun(look + 0.3*sway(w, 0.6), w) * CFrame.new(0, 0, 0.42*high) + V(0.10*low, -0.02*low, 0.10*low)
			if g then gun = jolted(gun, K, k, 1 - 0.5*high) * CFrame.new(0, -0.03*hand, 0.05*back) * CFrame.Angles(rad(-2*hand + 3*back), 0, rad(-7*hand)) end
			K = K or { lean = 0, turn = 0, sit = 0 }
			local p = gunPose({
				dy = -0.40 + 0.01*sway(w) - K.sit*k, pelvis = { -6, -14, 0 }, chest = { -10 + 26*high - 14*low + 0.8*sway(w) + K.lean*k + 3*back, CY + 14 + K.turn*k + 3*back, 0 }, chestY = 0.012*sway(w) + 0.03*k,
				head = { 9 + 14*high - 20*low - K.lean*0.7*k - 2*back, -CY - 2 - K.turn*k - 3*back, -9 }, L = STAND.L, R = STAND.R,
			}, gun, function(at) return at * (if g and g.hold then g.hold else HOLD:Lerp(V(-0.16, 0.16, -1.15), high)) end)
			return p
		end
	end
	-- Crouched: one knee nearly down, the rifle up and ready just under the eye
	local function crouch(t)
		local down = -0.96 + 0.012*sway(t, 0.2)
		return gunPose({
			dy = down, dx = 0.02*sway(t, 0, 1), pelvis = { -3, -8, 0 }, chest = { -12 + 1.6*sway(t), -50, 0 }, chestY = 0.015*sway(t), head = { 11 - 1.2*sway(t, 0.7), 54 + 3*sway(t, 0.9, 1), -4 },
			L = { x = -0.60, f = 0.62, y = ANKLE, pitch = 0, yaw = 10 }, R = { x = 0.62, f = -0.6, y = 0.6, pitch = -46, yaw = -8 },
		}, CFrame.new(0, down + 0.40 - 0.24 + 0.02*sway(t, 0.6), 0.06) * shoulderGun(5 + 0.8*sway(t, 0.9), 0), fore)
	end

	-- Lying down, the way it is meant to be fired
	local function proneGunAt(a, w) return CFrame.new(0.70, 1.23, -0.95) * CFrame.Angles(rad(a), 0, 0) * CFrame.new(0, -0.42 + 0.01*sway(w, 0.5), -0.46 + 0.12*a/30) end
	local function proneS(up, g)
		return function(t)
			local w = if g then 0 else t
			local K, k = g and g.kick, if g then kick(t/g.kick.slow) else 0
			local hand, lifted, back = 0, 0, 0
			local gun = proneGunAt(up + 0.3*sway(w, 0.6), w)
			if g then gun = jolted(gun, K, k*0.55, 1 - 0.5*up/30) * CFrame.Angles(rad(2*back), 0, rad(-6*hand)) end
			local p = pronePose { up = up, breath = 0.8*sway(w) + (if K then K.lean*0.3*k else 0), look = up*0.8 - 1 + 0.6*sway(w, 0.8) - 3*k, legL = 0.05, legR = 0.16, arms = proneGun(gun, if g and g.hold then function(at) return at * g.hold end else near) }
			return p
		end
	end
	local function crawl(t)
		return crawlBody(t, function(w)
			return proneGun(function() return at(0.74 + 0.05*sin(w), 1.04 + 0.05*cos(2*w), -1.42 - 0.20*sin(w), 58 + 10*sin(w), 10 + 3*cos(w)) end, fore)
		end)
	end

	---------------- reloads: magazine out at 0.20 of it, in at 0.71, the bolt at 0.85 (SaltlineSounds); written in shares of the length
	local LOW = V(-0.62, 2.20, -0.62)      -- the pouch on the belt
	local r = channels {
		x = { {0,I.x}, {0.10,0.80}, {0.74,0.78}, {0.84,0.74}, {1,I.x} }, y = { {0,I.y}, {0.10,2.94}, {0.19,2.98}, {0.24,3.06}, {0.42,2.92}, {0.66,2.96}, {0.71,3.12}, {0.76,3.00}, {0.84,3.04}, {0.88,3.08}, {0.93,3.02}, {1,I.y} },
		z = { {0,I.z}, {0.10,-0.74}, {0.71,-0.76}, {0.84,-0.86}, {0.885,-0.76}, {0.93,-0.92}, {1,I.z} },
		yaw = { {0,I.yaw}, {0.10,30}, {0.42,34}, {0.71,28}, {0.84,20}, {0.93,18}, {1,I.yaw} }, pitch = { {0,I.pitch}, {0.10,17}, {0.19,15}, {0.24,24}, {0.42,20}, {0.66,20}, {0.71,28}, {0.76,18}, {0.84,10}, {0.885,15}, {0.93,7}, {1,I.pitch} },
		roll = { {0,0}, {0.10,15}, {0.24,20}, {0.66,17}, {0.71,10}, {0.84,-12}, {0.93,-10}, {1,0} },
		dy = { {0,0}, {0.10,-0.04}, {0.24,0.02}, {0.45,-0.10}, {0.66,-0.08}, {0.71,0.06}, {0.78,-0.03}, {0.885,-0.06}, {1,0} },
		cx = { {0,I.cx}, {0.12,-13}, {0.24,-7}, {0.45,-17}, {0.66,-13}, {0.71,-3}, {0.78,-10}, {0.885,-5}, {0.93,-13}, {1,I.cx} }, cy = { {0,I.cy}, {0.12,-24}, {0.24,-12}, {0.45,2}, {0.66,-18}, {0.71,-28}, {0.84,-40}, {0.885,-48}, {0.93,-36}, {1,I.cy} },
		headx = { {0,I.headx}, {0.12,-9}, {0.45,-15}, {0.66,-13}, {0.78,-6}, {0.88,-6}, {1,I.headx} }, heady = { {0,I.heady}, {0.12,20}, {0.45,-6}, {0.66,14}, {0.84,34}, {1,I.heady} },
		mag = { {0.03,0}, {0.15,1}, {0.735,1}, {0.83,0} }, drop = { {0.20,0}, {0.245,0.7}, {0.30,1}, {0.62,1}, {0.68,0.45}, {0.71,0}, {0.735,0} }, belt = { {0.25,0}, {0.41,1}, {0.46,1}, {0.62,0} },
	}
	local function clamp01(x) return math.clamp(x, 0, 1) end
	-- the hand on the bolt: there, handle up, back
	local function charged(s) return ramp(s, 0.765, 0.84) * (1 - ramp(s, 0.935, 1)), ramp(s, 0.84, 0.86) * (1 - ramp(s, 0.92, 0.94)), ramp(s, 0.86, 0.885) * (1 - ramp(s, 0.90, 0.925)) end
	local function left(g, v, low, hold)
		return function(gun)
			local held = gun * (g.mag + V(0, -0.62*clamp01(v.drop), 0.10*clamp01(v.drop)))
			return (gun * (g.hold or hold or HOLD)):Lerp(held:Lerp(low or LOW, clamp01(v.belt)), clamp01(v.mag)):Lerp(gun * ((g.pull or HOLD) + V(0, 0, g.back*v.back)), v.hand)
		end
	end
	-- whose hand works the bolt: right, left
	local function worked(g, s, v)
		local hand, up, back = charged(s)
		v.back, v.hand = back, 0
		if g.pull then hand, v.hand = 0, ramp(s, 0.755, 0.84) * (1 - ramp(s, 0.90, 0.975)) v.roll = math.abs(v.roll) end
		if s > 0.90 then v.back = 1 end      -- it flies home by itself
		return hand, up, back
	end
	local function load(g)
		return function(t)
			local s = t/g.load
			local v, h = read(r, s), g.heavy
			local hand, up, back = worked(g, s, v)
			local out = clamp01(v.mag)      -- a heavy magazine drags the rifle and the shoulders down
			local gun = at(v.x, v.y - 0.05*(h - 1)*out, v.z + (if g.bullpup then -0.42 else 0.15*(-0.82 - g.mag.Z))*out, v.yaw, v.pitch - 5*(h - 1)*clamp01(v.drop), v.roll)
			if g.bullpup then gun = (gun + V(-0.20, 0.10, 0)*out) * CFrame.Angles(rad(24*out), 0, 0) end      -- the magazine is behind the grip: hold it out and up
			local p = gunPose({ dy = I.dy + v.dy*h, pelvis = { -4, 0, 0 }, chest = { I.cx + (v.cx - I.cx)*(0.6 + 0.4*h), v.cy, 0 }, head = { v.headx, v.heady, 0 }, L = EASY.L, R = EASY.R }, gun, left(g, v))
			return if g.pull then p else onBolt(p, gun, g, hand, up, back)
		end
	end
	local function loadLow(g)
		return function(t)
			local s = t/g.load
			local v = read(r, s)
			local hand, up, back = worked(g, s, v)
			local k = ease(math.min(s/0.09, (1 - s)/0.06))
			local gun = proneGunAt(0, 0):Lerp(CFrame.new(0.84, 0.93 + (v.y - 2.9)*0.4, -1.46 + math.max(0.6*(-0.82 - g.mag.Z), -0.35)) * CFrame.Angles(0, rad(v.yaw*0.35), 0) * CFrame.Angles(rad(v.pitch*0.55), 0, 0) * CFrame.Angles(0, 0, rad(v.roll*1.6)), k)
			local p = pronePose { look = -7*k, face = 6*k, legL = 0.05, legR = 0.16, arms = proneGun(gun, left(g, with(v, { drop = v.drop*0.55 }), V(-0.86, 0.60, -1.80), NEAR)) }
			return if g.pull then p else onBolt(p, gun, g, hand, up, back)
		end
	end

	---------------- draw, from the sling: torn off the back by the grip, the long barrel swung up over the head and brought down into the left hand,
	-- the stock slammed into the shoulder for one look through the scope, and down to the ready
	local DRAW_T = 36/30
	local s38, c38 = math.sin(rad(38)), math.cos(rad(38))
	local d = channels {
		cx = { {0,-12}, {0.13,-18}, {0.34,0}, {0.56,-18}, {0.70,-10}, {1.02,-10}, {1.5,I.cx} }, cy = { {0,-34}, {0.13,-44}, {0.34,-26}, {0.56,-52}, {0.72,-62}, {1.02,-62}, {1.26,-52}, {1.5,I.cy} },
		headx = { {0,8}, {0.34,-4}, {0.56,14}, {0.72,9}, {1.02,9}, {1.5,I.headx} }, heady = { {0,30}, {0.13,40}, {0.34,24}, {0.56,48}, {0.72,60}, {1.02,60}, {1.26,52}, {1.5,I.heady} }, headz = { {0,0}, {0.56,0}, {0.72,-8}, {1.02,-8}, {1.2,0}, {1.5,0} },
		dy = { {0,-0.06}, {0.13,-0.18}, {0.34,0.06}, {0.56,-0.26}, {0.72,-0.18}, {1.02,-0.20}, {1.5,0} }, on = { {0,0}, {0.40,0}, {0.58,1} },
	}
	local first = chestOf(pose { dy = I.dy, pelvis = { -4, 0, 0 }, chest = { -12, -34, 0 }, head = { 8, 30, 0 }, L = EASY.L, R = EASY.R, LA = { 0, 0, 0 }, RA = { 0, 0, 0 }, LE = 0, RE = 0 })
	local slung = first * CFrame.fromMatrix(V(0.56, -0.05, 0.85), V(0, 0, -1), V(c38, s38, 0))      -- as SaltlineGear hangs it there
	local up = CFrame.new(0, 0.10, 0) * shoulderGun(0, 0)
	local way = { { 0, slung }, { 0.11, slung + V(0.05, -0.10, 0.06) }, { 0.29, at(1.46, 2.72, 0.36, 14, 106) }, { 0.40, at(1.30, 3.20, -0.20, 4, 78) }, { 0.50, at(1.10, 3.16, -0.56, 10, 30) }, { 0.60, at(0.92, 2.86, -0.88, 12, -6) },
		{ 0.74, up }, { 0.80, up * CFrame.new(0, 0, 0.05) }, { 1.02, up }, { 1.20, at(0.68, 2.86, -0.88, 8, -8, 3) }, { 1.5, at(I.x, I.y, I.z, I.yaw, I.pitch) } }
	local function draw(t)
		t *= 1.25
		local v, i = read(d, t), 1
		while i < #way - 1 and t > way[i + 1][1] do i += 1 end
		local gun = way[i][2]:Lerp(way[i + 1][2], ease((t - way[i][1])/(way[i + 1][1] - way[i][1])))
		return gunPose({ dy = I.dy + v.dy, pelvis = { -4, 0, 0 }, chest = { v.cx, v.cy, 0 }, head = { v.headx, v.heady, v.headz }, L = EASY.L, R = EASY.R }, gun, function(g, chest)
			return (chest * V(-0.30, 0.74, -0.95)):Lerp(g * HOLD, clamp01(v.on)), V(-1, -0.5, 0.1):Lerp(V(-0.6, -1, 0), clamp01(v.on))
		end)
	end

	add("RifleIdle", GUN_T, idle, A.Action, { loop = true })
	add("RifleWalk", MOVE.T, walkS, A.Action, { loop = true, speed = MOVE.speed, marks = { { 0, "Footstep", "L" }, { MOVE.T/2, "Footstep", "R" } } })
	add("RifleRun", run.T, runS, A.Action3, { loop = true, speed = run.speed, marks = { { 0, "Footstep", "L" }, { run.T/2, "Footstep", "R" } } })
	add("RifleCrouch", GUN_T, crouch, A.Action, { loop = true })
	add("RifleSlide", slide.T, gunSlide(gunPose, idle, fore, { brace = true, cy = -52, yaw = 34, at = Vector3.new(0.0, -0.42, -1.42) }), A.Action4, { travel = slide.travel, marks = { { 0.2333, "SlideStart" }, { 0.7667, "SlideEnd" } } })
	add("RifleDive", dive.T, gunDive(gunPose, idle, HOLD), A.Action4, { travel = dive.travel, marks = { { 0.20, "Launch" }, { 0.5667, "HandsDown" }, { 0.9667, "FeetDown" } } })
	add("RifleAim", GUN_T, aim(0), A.Action, { loop = true })
	add("RifleAimUp", GUN_T, aim(50), A.Action, { loop = true })
	add("RifleAimDown", GUN_T, aim(-50), A.Action, { loop = true })
	add("RifleProne", GUN_T, proneS(0), A.Action, { loop = true })
	add("RifleProneUp", GUN_T, proneS(30), A.Action, { loop = true })
	add("RifleCrawl", CRAWL_T, crawl, A.Action, { loop = true, speed = CRAWL_SPEED })
	add("RifleDraw", DRAW_T, draw, A.Action4, { upper = true })
	for name, g in GUNS do
		local shot = { { 0, "Shot" } }
		add(name .. "Fire", g.shot, aim(0, g), A.Action4, { upper = true, marks = shot })
		add(name .. "FireUp", g.shot, aim(50, g), A.Action4, { upper = true, marks = shot })
		add(name .. "FireDown", g.shot, aim(-50, g), A.Action4, { upper = true, marks = shot })
		add(name .. "ProneFire", g.shot, proneS(0, g), A.Action4, { upper = true, marks = shot })
		add(name .. "ProneFireUp", g.shot, proneS(30, g), A.Action4, { upper = true, marks = shot })
		local beats = { { 0.20*g.load, "MagOut" }, { 0.71*g.load, "MagIn" }, { 0.85*g.load, "Bolt" } }
		add(name .. "Reload", g.load, load(g), A.Action4, { upper = true, marks = beats })
		add(name .. "ProneReload", g.load, loadLow(g), A.Action4, { upper = true, marks = beats })
	end
end)()
---------------------------------------------------------------- submachine guns
-- One hold for the MP5, the P90, the Vector and the Uzi, built like the rifles (above) but tighter and quicker: the gun close to the chest, run with
-- the muzzle up. The left hand of each is somewhere else (hold); in the shared clips, made for the MP5, GunParts puts it there. Lying down they are
-- canted, or the long magazine of the Vector would stand in the ground. The P90 is loaded from above, the Uzi through its grip.
;(function()
	local A, V = Enum.AnimationPriority, Vector3.new
	-- As the snipers: a little higher in the palm, and further back by dz, so that the hand closes around the pistol grip
	local PALM = CFrame.new(0, -0.12, 0)
	local gunPoseAt, proneGunHeld = gunPose, proneGun
	local function lower(gun) return if type(gun) == "function" then function(chest) return gun(chest) * PALM end else gun * PALM end
	local function gunPose(b, gun, reach) return gunPoseAt(b, lower(gun), function(g, chest) return reach(g * PALM:Inverse(), chest) end) end
	local function proneGun(gun, reach) return proneGunHeld(lower(gun), function(g) return reach(g * PALM:Inverse()) end) end
	local HOLD, NEAR = V(-0.08, 0.44, -1.45), V(-0.17, 0.08, -0.80)      -- the left palm; NEAR: lying down it holds the magazine, the arm is on the ground
	-- knob: where the right palm meets the bolt; pull: where the left one does; back: how far it comes; hold: a left hand of its own; dz: Arsenal (OWN)
	local GUNS = {
		MP5 = { far = 0.34, shot = 7/30, load = 39/30, dz = 0.11, mag = V(0, -0.30, -1.06), knob = V(0.3, 0.5, -0.6), pull = V(-0.26, 0.80, -1.54), lift = 0, back = 0.29, kick = { back = 0.06, rise = 0.015, pitch = 1.8, roll = -1, lean = 2.8, turn = -2, sit = 0.03, slow = 0.9 }, heavy = 0.8 },
		P90 = { far = 0.26, shot = 6/30, load = 57/30, dz = 0.05, mag = V(-0.08, 0.58, 0.30), knob = V(0.3, 0.5, -0.6), pull = V(-0.24, 0.24, -0.62), hold = V(-0.08, -0.12, -0.60), lift = 0, back = 0.37, top = true, kick = { back = 0.05, rise = 0.015, pitch = 1.6, roll = 0.8, lean = 2.4, turn = -1.6, sit = 0.02, slow = 0.8 }, heavy = 0.85 },
		Vector = { far = 0.24, shot = 6/30, load = 39/30, dz = 0.09, mag = V(0, -0.78, -0.86), knob = V(0.3, 0.5, -0.6), pull = V(-0.24, 0.38, -1.60), hold = V(-0.08, 0.06, -1.56), lift = 0, back = 0.35, kick = { back = 0.05, rise = 0.01, pitch = 1.3, roll = -0.8, lean = 2, turn = -1.4, sit = 0.02, slow = 0.75 }, heavy = 0.8 },
		Uzi = { far = 0.50, shot = 7/30, load = 39/30, dz = 0.15, mag = V(0, -0.52, -0.05), knob = V(0.3, 0.5, -0.6), pull = V(-0.12, 0.78, -0.64), hold = V(-0.08, 0.28, -0.98), lift = 0, back = 0.39, kick = { back = 0.08, rise = 0.025, pitch = 2.8, roll = -2.2, lean = 3.6, turn = -3, sit = 0.03, slow = 0.95 }, heavy = 0.8 },
	}
	for _, g in GUNS do for _, n in { "mag", "knob", "pull", "hold" } do if g[n] then g[n] += V(0, 0, g.dz) end end
		g.low = if g.hold and g.hold.Z > -1.3 then g.hold else nil end      -- a short gun is held the same way lying down
	local STAND = { L = { x = -0.60, f = 0.74, y = ANKLE, pitch = 0, yaw = 4 }, R = { x = 0.66, f = -0.66, y = ANKLE, pitch = 0, yaw = -44 } }
	local EASY = { L = { x = -0.62, f = 0.30, y = ANKLE, pitch = 0, yaw = 10 }, R = { x = 0.68, f = -0.34, y = ANKLE, pitch = 0, yaw = -24 } }
	local function at(x, y, z, yaw, pitch, roll) return CFrame.new(x, y, z) * CFrame.Angles(0, rad(yaw), 0) * CFrame.Angles(rad(pitch), 0, 0) * CFrame.Angles(0, 0, rad(roll or 0)) end
	local function ramp(t, a, b) return ease((t - a)/(b - a)) end
	local function fore(g) return g * HOLD end
	local function near(g) return g * NEAR end
	local function read(ch, t) local v = {} for n, f in ch do v[n] = f(t) end return v end
	local function add(name, T, fn, prio, more) table.insert(HEFT, with({ name = name, T = T, prio = prio, fn = fn }, more or {})) end

	-- The right hand on its way from the grip (k = 0) to the bolt (k = 1); the rifle stays where it is
	local function onBolt(p, gun, g, k, lifted, back)
		local a = rad(g.lift*lifted)
		local x, y = g.knob.X, g.knob.Y - 0.54
		local knob = gun * (if g.lift > 0 then V(x*cos(a) - y*sin(a), 0.54 + x*sin(a) + y*cos(a), g.knob.Z + g.back*back) else g.knob + V(0, 0, g.back*back))
		if k > 0.001 then
			local chest, fore = chestOf(p), nil
			local wrist, upper, lower = knob, nil, nil
			for _ = 1, 6 do
				upper, lower, fore = solveArm(chest, 1, wrist, V(1, 0, 0.4))
				wrist = knob - fore.UpVector * -0.28
			end
			local grip = gun * PALM * GRIP:Inverse()
			local there = fore.Rotation + (wrist - (fore.Rotation * WRIST_R.Position))
			local hand = grip:Lerp(there, k) + gun.RightVector * (0.10*sin(math.pi*k))      -- a little out, around the stock
			p.RightUpperArm, p.RightLowerArm, fore = solveArm(chest, 1, (hand * WRIST_R).Position, V(0.75, -1, 0.15):Lerp(V(1, 0, 0.4), k))
			p.RightHand = fore:Inverse() * hand.Rotation
			p.Handle = (hand * GRIP):Inverse() * gun * PALM
		else
			p.Handle = CFrame.identity
		end
		return p
	end

	-- Ready: side-on, the stock in the shoulder, the muzzle just under the eyes and a little to the left, light on the feet
	local I = { x = 0.64, y = 2.80, z = -1.08, yaw = 20, pitch = -13, roll = 0, cx = -11, cy = -42, headx = 8, heady = 42, dy = -0.26 }
	local function idle(t)
		return gunPose({
			dy = I.dy + 0.014*sway(t, 0.2), dx = 0.04 + 0.03*sway(t, 0, 1), pelvis = { -4, 0, 1 }, chest = { I.cx + 2*sway(t), I.cy - 1.5*sway(t, 0.4, 1), -1 }, chestY = 0.02*sway(t),
			head = { I.headx - 1.5*sway(t, 0.7), I.heady + 6*sway(t, 0.9, 1), 0 }, L = EASY.L, R = EASY.R,
		}, at(I.x + 0.01*sway(t, 1, 1), I.y + 0.035*sway(t, 0.7), I.z, I.yaw + 1.2*sway(t, 1.2, 1), I.pitch + 1.2*sway(t, 1)), fore)
	end
	local walkS = walk(-12, -46, function(b, p, heave, beat)
		local late = -cos(4*pi*(p - 0.20))
		return gunPose(b, at(0.64 + 0.04*beat, 2.82 + b.dy + 0.05*heave, -1.06, 20 + 3*beat, -10 + 1.8*late, 2*beat), fore)
	end)
	-- The war run, the rifle clutched across the chest
	local runS = gait(with(run, { arms = noArms, hipYaw = 7, chestYaw = 6, lean = { -18, -13, 21 }, pitchBob = 3.5, jolt = 5, dip = 3.5,
		hold = function(b, p)
			return gunPose(b, function(chest)
				local step, side = cos(4*pi*(p - 0.16)), cos(2*pi*(p - 0.10))
				return CFrame.new(chest * V(0.76 + 0.06*side, 0.36 + 0.11*step, -0.92)) * CFrame.Angles(0, rad(38 + 5*side), 0) * CFrame.Angles(rad(48 + 5*step), 0, 0)
			end, fore)
		end }))

	-- Aimed: side-on, cheek on the stock, the eye behind the scope. It turns up and down around the shoulder.
	local SHOULDER, CY = V(0.80, 3.34, 0.02), -64
	local function shoulderGun(a, w) return CFrame.new(SHOULDER) * CFrame.Angles(rad(a), 0, 0) * CFrame.new(0, -0.18 + 0.010*sway(w, 0.5), -1.18) end
	local kick = curve { {0,0.55}, {0.0333,1}, {0.0667,0.66}, {0.1333,0.14}, {0.1667,-0.04}, {0.20,0}, {3,0} }      -- over before the next shot of a burst
	local function jolted(gun, K, k, climb) return gun * CFrame.new(0, 0, K.back*k) * CFrame.Angles(rad(K.pitch*(climb or 1)*k), 0, rad(K.roll*k)) + V(0, K.rise*k*(2*(climb or 1) - 1), 0) end
	local function aim(look, g)
		return function(t)
			local w = if g then 0 else t
			local K, k = g and g.kick, if g then kick(t/g.kick.slow) else 0
			local hand, up, back = 0, 0, 0
			local high, low = math.max(look, 0)/50, math.max(-look, 0)/50
			local gun = shoulderGun(look + 0.3*sway(w, 0.6), w) * CFrame.new(0, 0, 0.42*high) + V(0.26*low, -0.03*low, 0)
			if g then gun = jolted(gun, K, k, 1 - 0.5*high) * CFrame.new(0, -0.03*hand, 0.05*back) * CFrame.Angles(rad(-2*hand + 3*back), 0, rad(-7*hand)) end
			K = K or { lean = 0, turn = 0, sit = 0 }
			local p = gunPose({
				dy = -0.40 + 0.01*sway(w) - K.sit*k, pelvis = { -6, -14, 0 }, chest = { -10 + 26*high - 14*low + 0.8*sway(w) + K.lean*k + 3*back, CY + 14 + K.turn*k + 3*back, 0 }, chestY = 0.012*sway(w) + 0.03*k,
				head = { 9 + 14*high - 20*low - K.lean*0.7*k - 2*back, -CY - 2 - K.turn*k - 3*back, -9 }, L = STAND.L, R = STAND.R,
			}, gun, function(at) return at * (if g and g.low then g.low else (g and g.hold or HOLD):Lerp(V(-0.16, 0.16, -1.15), high)) end)
			return p
		end
	end
	-- Crouched: one knee nearly down, the rifle up and ready just under the eye
	local function crouch(t)
		local down = -0.96 + 0.012*sway(t, 0.2)
		return gunPose({
			dy = down, dx = 0.02*sway(t, 0, 1), pelvis = { -3, -8, 0 }, chest = { -12 + 1.6*sway(t), -50, 0 }, chestY = 0.015*sway(t), head = { 11 - 1.2*sway(t, 0.7), 54 + 3*sway(t, 0.9, 1), -4 },
			L = { x = -0.60, f = 0.62, y = ANKLE, pitch = 0, yaw = 10 }, R = { x = 0.62, f = -0.6, y = 0.6, pitch = -46, yaw = -8 },
		}, CFrame.new(0, down + 0.40 - 0.24 + 0.02*sway(t, 0.6), 0.06) * shoulderGun(5 + 0.8*sway(t, 0.9), 0), fore)
	end

	-- Lying down, the way it is meant to be fired
	local LAY = 40
	local function proneGunAt(a, w) return CFrame.new(0.60, 1.38, -1.10) * CFrame.Angles(rad(a), 0, 0) * CFrame.new(0, -0.42 + 0.01*sway(w, 0.5), -0.46 + 0.12*a/30) * CFrame.Angles(0, 0, rad(-LAY)) end
	local function proneS(up, g)
		return function(t)
			local w = if g then 0 else t
			local K, k = g and g.kick, if g then kick(t/g.kick.slow) else 0
			local hand, lifted, back = 0, 0, 0
			local gun = proneGunAt(up + 0.3*sway(w, 0.6), w)
			if g then gun = jolted(gun, K, k*0.55, 1 - 0.5*up/30) * CFrame.Angles(rad(2*back), 0, rad(-6*hand)) end
			local p = pronePose { up = up, breath = 0.8*sway(w) + (if K then K.lean*0.3*k else 0), look = up*0.8 - 1 + 0.6*sway(w, 0.8) - 3*k, legL = 0.05, legR = 0.16, arms = proneGun(gun, if g and g.low then function(at) return at * g.low end else near) }
			return p
		end
	end
	local function crawl(t)
		return crawlBody(t, function(w)
			return proneGun(function() return at(0.74 + 0.05*sin(w), 1.04 + 0.05*cos(2*w), -1.42 - 0.20*sin(w), 58 + 10*sin(w), 10 + 3*cos(w), -LAY) end, fore)
		end)
	end

	---------------- reloads: magazine out at 0.20 of it, in at 0.71, the bolt at 0.85 (SaltlineSounds); written in shares of the length
	local LOW = V(-0.62, 2.20, -0.62)      -- the pouch on the belt
	local r = channels {
		x = { {0,I.x}, {0.10,0.80}, {0.74,0.78}, {0.84,0.74}, {1,I.x} }, y = { {0,I.y}, {0.10,2.94}, {0.19,2.98}, {0.24,3.06}, {0.42,2.92}, {0.66,2.96}, {0.71,3.12}, {0.76,3.00}, {0.84,3.04}, {0.88,3.08}, {0.93,3.02}, {1,I.y} },
		z = { {0,I.z}, {0.10,-0.74}, {0.71,-0.76}, {0.84,-0.86}, {0.885,-0.76}, {0.93,-0.92}, {1,I.z} },
		yaw = { {0,I.yaw}, {0.10,30}, {0.42,34}, {0.71,28}, {0.84,20}, {0.93,18}, {1,I.yaw} }, pitch = { {0,I.pitch}, {0.10,17}, {0.19,15}, {0.24,24}, {0.42,20}, {0.66,20}, {0.71,28}, {0.76,18}, {0.84,10}, {0.885,15}, {0.93,7}, {1,I.pitch} },
		roll = { {0,0}, {0.10,15}, {0.24,20}, {0.66,17}, {0.71,10}, {0.84,-12}, {0.93,-10}, {1,0} },
		dy = { {0,0}, {0.10,-0.04}, {0.24,0.02}, {0.45,-0.10}, {0.66,-0.08}, {0.71,0.06}, {0.78,-0.03}, {0.885,-0.06}, {1,0} },
		cx = { {0,I.cx}, {0.12,-13}, {0.24,-7}, {0.45,-17}, {0.66,-13}, {0.71,-3}, {0.78,-10}, {0.885,-5}, {0.93,-13}, {1,I.cx} }, cy = { {0,I.cy}, {0.12,-24}, {0.24,-26}, {0.45,-20}, {0.66,-26}, {0.71,-28}, {0.84,-40}, {0.885,-48}, {0.93,-36}, {1,I.cy} },
		headx = { {0,I.headx}, {0.12,-9}, {0.45,-15}, {0.66,-13}, {0.78,-6}, {0.88,-6}, {1,I.headx} }, heady = { {0,I.heady}, {0.12,20}, {0.45,-6}, {0.66,14}, {0.84,34}, {1,I.heady} },
		mag = { {0.03,0}, {0.15,1}, {0.735,1}, {0.83,0} }, drop = { {0.20,0}, {0.245,0.7}, {0.30,1}, {0.62,1}, {0.68,0.45}, {0.71,0}, {0.735,0} }, belt = { {0.25,0}, {0.41,1}, {0.46,1}, {0.62,0} },
	}
	local function clamp01(x) return math.clamp(x, 0, 1) end
	-- the hand on the bolt: there, handle up, back
	local function charged(s) return ramp(s, 0.765, 0.84) * (1 - ramp(s, 0.935, 1)), ramp(s, 0.84, 0.86) * (1 - ramp(s, 0.92, 0.94)), ramp(s, 0.86, 0.885) * (1 - ramp(s, 0.90, 0.925)) end
	local function left(g, v, low, hold)
		return function(gun)
			local held = gun * (g.mag + (if g.top then V(-0.15, 0.50, 0.35) else V(0, -0.62, 0.10))*clamp01(v.drop))
			return (gun * (hold or g.hold or HOLD)):Lerp(held:Lerp(low or LOW, clamp01(v.belt)), clamp01(v.mag)):Lerp(gun * ((g.pull or HOLD) + V(0, 0, g.back*v.back)), v.hand)
		end
	end
	-- whose hand works the bolt: right, left
	local function worked(g, s, v)
		local hand, up, back = charged(s)
		v.back, v.hand = back, 0
		if g.pull then hand, v.hand = 0, ramp(s, 0.755, 0.84) * (1 - ramp(s, 0.90, 0.975)) v.roll = math.abs(v.roll) end
		if s > 0.90 then v.back = 1 end      -- it flies home by itself
		return hand, up, back
	end
	local function load(g)
		return function(t)
			local s = t/g.load
			local v, h = read(r, s), g.heavy
			local hand, up, back = worked(g, s, v)
			local out = clamp01(v.mag)      -- a heavy magazine drags the rifle and the shoulders down
			local gun = at(v.x, v.y - 0.05*(h - 1)*out, v.z + 0.10*(-0.82 - g.mag.Z)*out - g.far*ramp(s, 0.02, 0.12)*(1 - ramp(s, 0.80, 1)), v.yaw, v.pitch - 5*(h - 1)*clamp01(v.drop), v.roll)
			if g.bullpup then gun = (gun + V(-0.20, 0.10, 0)*out) * CFrame.Angles(rad(24*out), 0, 0) end      -- the magazine is behind the grip: hold it out and up
			local p = gunPose({ dy = I.dy + v.dy*h, pelvis = { -4, 0, 0 }, chest = { I.cx + (v.cx - I.cx)*(0.6 + 0.4*h), v.cy, 0 }, head = { v.headx, v.heady, 0 }, L = EASY.L, R = EASY.R }, gun, left(g, v))
			return if g.pull then p else onBolt(p, gun, g, hand, up, back)
		end
	end
	local function loadLow(g)
		return function(t)
			local s = t/g.load
			local v = read(r, s)
			local hand, up, back = worked(g, s, v)
			local k = ease(math.min(s/0.09, (1 - s)/0.06))
			local gun = proneGunAt(0, 0):Lerp(CFrame.new((if g.top then 0.92 else 0.66), 1.16 + (v.y - 2.9)*0.4 + 0.10*v.hand, (if g.top then -1.46 else -1.26 - 0.4*g.far) + math.max(0.6*(-0.82 - g.mag.Z), -0.35)) * CFrame.Angles(0, rad(v.yaw*0.35 + 42*v.hand), 0) * CFrame.Angles(rad(v.pitch*0.55), 0, 0) * CFrame.Angles(0, 0, rad(if g.top then v.roll*1.6 else -LAY - v.roll*0.8)), k)
			local p = pronePose { look = -7*k, face = 6*k, legL = 0.05, legR = 0.16, arms = proneGun(gun, left(g, with(v, { drop = v.drop*0.55 }), V(-0.86, 0.60, -1.80), g.low or NEAR)) }
			return if g.pull then p else onBolt(p, gun, g, hand, up, back)
		end
	end

	---------------- draw, from the sling: torn off the back by the grip, the long barrel swung up over the head and brought down into the left hand,
	-- the stock slammed into the shoulder for one look through the scope, and down to the ready
	local DRAW_T = 30/30
	local s38, c38 = math.sin(rad(38)), math.cos(rad(38))
	local d = channels {
		cx = { {0,-12}, {0.13,-18}, {0.34,0}, {0.56,-18}, {0.70,-10}, {1.02,-10}, {1.5,I.cx} }, cy = { {0,-34}, {0.13,-44}, {0.34,-26}, {0.56,-52}, {0.72,-62}, {1.02,-62}, {1.26,-52}, {1.5,I.cy} },
		headx = { {0,8}, {0.34,-4}, {0.56,14}, {0.72,9}, {1.02,9}, {1.5,I.headx} }, heady = { {0,30}, {0.13,40}, {0.34,24}, {0.56,48}, {0.72,60}, {1.02,60}, {1.26,52}, {1.5,I.heady} }, headz = { {0,0}, {0.56,0}, {0.72,-8}, {1.02,-8}, {1.2,0}, {1.5,0} },
		dy = { {0,-0.06}, {0.13,-0.18}, {0.34,0.06}, {0.56,-0.26}, {0.72,-0.18}, {1.02,-0.20}, {1.5,0} }, on = { {0,0}, {0.40,0}, {0.58,1} },
	}
	local first = chestOf(pose { dy = I.dy, pelvis = { -4, 0, 0 }, chest = { -12, -34, 0 }, head = { 8, 30, 0 }, L = EASY.L, R = EASY.R, LA = { 0, 0, 0 }, RA = { 0, 0, 0 }, LE = 0, RE = 0 })
	local slung = first * CFrame.fromMatrix(V(0.56, -0.05, 0.85), V(0, 0, -1), V(c38, s38, 0))      -- as SaltlineGear hangs it there
	local up = CFrame.new(0, 0.10, 0) * shoulderGun(0, 0)
	local way = { { 0, slung }, { 0.11, slung + V(0.05, -0.10, 0.06) }, { 0.29, at(1.46, 2.72, 0.36, 14, 106) }, { 0.40, at(1.30, 3.20, -0.20, 4, 78) }, { 0.50, at(1.10, 3.16, -0.56, 10, 30) }, { 0.60, at(0.92, 2.86, -0.88, 12, -6) },
		{ 0.74, up }, { 0.80, up * CFrame.new(0, 0, 0.05) }, { 1.02, up }, { 1.20, at(0.68, 2.86, -0.88, 8, -8, 3) }, { 1.5, at(I.x, I.y, I.z, I.yaw, I.pitch) } }
	local function draw(t)
		t *= 1.5
		local v, i = read(d, t), 1
		while i < #way - 1 and t > way[i + 1][1] do i += 1 end
		local gun = way[i][2]:Lerp(way[i + 1][2], ease((t - way[i][1])/(way[i + 1][1] - way[i][1])))
		return gunPose({ dy = I.dy + v.dy, pelvis = { -4, 0, 0 }, chest = { v.cx, v.cy, 0 }, head = { v.headx, v.heady, v.headz }, L = EASY.L, R = EASY.R }, gun, function(g, chest)
			return (chest * V(-0.30, 0.74, -0.95)):Lerp(g * HOLD, clamp01(v.on)), V(-1, -0.5, 0.1):Lerp(V(-0.6, -1, 0), clamp01(v.on))
		end)
	end

	add("SmgIdle", GUN_T, idle, A.Action, { loop = true })
	add("SmgWalk", MOVE.T, walkS, A.Action, { loop = true, speed = MOVE.speed, marks = { { 0, "Footstep", "L" }, { MOVE.T/2, "Footstep", "R" } } })
	add("SmgRun", run.T, runS, A.Action3, { loop = true, speed = run.speed, marks = { { 0, "Footstep", "L" }, { run.T/2, "Footstep", "R" } } })
	add("SmgCrouch", GUN_T, crouch, A.Action, { loop = true })
	add("SmgSlide", slide.T, gunSlide(gunPose, idle, fore, { brace = true, cy = -50, yaw = 32, at = Vector3.new(-0.02, -0.34, -1.52) }), A.Action4, { travel = slide.travel, marks = { { 0.2333, "SlideStart" }, { 0.7667, "SlideEnd" } } })
	add("SmgDive", dive.T, gunDive(gunPose, idle, HOLD), A.Action4, { travel = dive.travel, marks = { { 0.20, "Launch" }, { 0.5667, "HandsDown" }, { 0.9667, "FeetDown" } } })
	add("SmgAim", GUN_T, aim(0), A.Action, { loop = true })
	add("SmgAimUp", GUN_T, aim(50), A.Action, { loop = true })
	add("SmgAimDown", GUN_T, aim(-50), A.Action, { loop = true })
	add("SmgProne", GUN_T, proneS(0), A.Action, { loop = true })
	add("SmgProneUp", GUN_T, proneS(30), A.Action, { loop = true })
	add("SmgCrawl", CRAWL_T, crawl, A.Action, { loop = true, speed = CRAWL_SPEED })
	add("SmgDraw", DRAW_T, draw, A.Action4, { upper = true })
	for name, g in GUNS do
		local shot = { { 0, "Shot" } }
		add(name .. "Fire", g.shot, aim(0, g), A.Action4, { upper = true, marks = shot })
		add(name .. "FireUp", g.shot, aim(50, g), A.Action4, { upper = true, marks = shot })
		add(name .. "FireDown", g.shot, aim(-50, g), A.Action4, { upper = true, marks = shot })
		add(name .. "ProneFire", g.shot, proneS(0, g), A.Action4, { upper = true, marks = shot })
		add(name .. "ProneFireUp", g.shot, proneS(30, g), A.Action4, { upper = true, marks = shot })
		local beats = { { 0.20*g.load, "MagOut" }, { 0.71*g.load, "MagIn" }, { 0.85*g.load, "Bolt" } }
		add(name .. "Reload", g.load, load(g), A.Action4, { upper = true, marks = beats })
		add(name .. "ProneReload", g.load, loadLow(g), A.Action4, { upper = true, marks = beats })
	end
end)()
---------------------------------------------------------------- machine gun
-- The M249, built like the rifles (above) but heavy: carried low, the body leaning against the weight, fired from the hip, and from the bipod when lying down with the
-- left hand on the stock. Reload: the left hand opens the cover, changes the box and slams the cover; the right hand pulls the handle.
;(function()
	local A, V = Enum.AnimationPriority, Vector3.new
	-- As the snipers: a little higher in the palm, and further back by dz, so that the hand closes around the pistol grip
	local PALM = CFrame.new(0, -0.12, 0)
	local gunPoseAt, proneGunHeld = gunPose, proneGun
	local function lower(gun) return if type(gun) == "function" then function(chest) return gun(chest) * PALM end else gun * PALM end
	local function gunPose(b, gun, reach) return gunPoseAt(b, lower(gun), function(g, chest) return reach(g * PALM:Inverse(), chest) end) end
	local function proneGun(gun, reach) return proneGunHeld(lower(gun), function(g) return reach(g * PALM:Inverse()) end) end
	local HOLD, NEAR = V(-0.08, 0.27, -1.46), V(-0.20, 0.30, 0.95)      -- the left palm; NEAR: lying down it holds the magazine, the arm is on the ground
	-- knob: where the right palm meets the bolt; pull: where the left one does; back: how far it comes; hold: a left hand of its own; dz: Arsenal (OWN)
	local GUNS = {
		M249 = { shot = 7/30, load = 126/30, dz = 0.18, mag = V(-0.14, -0.36, -0.86), knob = V(0.32, 0.66, -0.46), lift = 0, back = 0.72, cover = true, kick = { back = 0.08, rise = 0.015, pitch = 1.5, roll = 1.4, lean = 3.4, turn = -2.4, sit = 0.04, slow = 0.95 }, heavy = 1.3 },
	}
	for _, g in GUNS do for _, n in { "mag", "knob", "pull", "hold" } do if g[n] then g[n] += V(0, 0, g.dz) end end end
	local STAND = { L = { x = -0.60, f = 0.74, y = ANKLE, pitch = 0, yaw = 4 }, R = { x = 0.66, f = -0.66, y = ANKLE, pitch = 0, yaw = -44 } }
	local EASY = { L = { x = -0.62, f = 0.30, y = ANKLE, pitch = 0, yaw = 10 }, R = { x = 0.68, f = -0.34, y = ANKLE, pitch = 0, yaw = -24 } }
	local function at(x, y, z, yaw, pitch, roll) return CFrame.new(x, y, z) * CFrame.Angles(0, rad(yaw), 0) * CFrame.Angles(rad(pitch), 0, 0) * CFrame.Angles(0, 0, rad(roll or 0)) end
	local function ramp(t, a, b) return ease((t - a)/(b - a)) end
	local function fore(g) return g * HOLD end
	local function near(g) return g * NEAR end
	local function read(ch, t) local v = {} for n, f in ch do v[n] = f(t) end return v end
	local function add(name, T, fn, prio, more) table.insert(HEFT, with({ name = name, T = T, prio = prio, fn = fn }, more or {})) end

	-- The right hand on its way from the grip (k = 0) to the bolt (k = 1); the rifle stays where it is
	local function onBolt(p, gun, g, k, lifted, back)
		local a = rad(g.lift*lifted)
		local x, y = g.knob.X, g.knob.Y - 0.54
		local knob = gun * (if g.lift > 0 then V(x*cos(a) - y*sin(a), 0.54 + x*sin(a) + y*cos(a), g.knob.Z + g.back*back) else g.knob + V(0, 0, g.back*back))
		if k > 0.001 then
			local chest, fore = chestOf(p), nil
			local wrist, upper, lower = knob, nil, nil
			for _ = 1, 6 do
				upper, lower, fore = solveArm(chest, 1, wrist, V(1, 0, 0.4))
				wrist = knob - fore.UpVector * -0.28
			end
			local grip = gun * PALM * GRIP:Inverse()
			local there = fore.Rotation + (wrist - (fore.Rotation * WRIST_R.Position))
			local hand = grip:Lerp(there, k) + gun.RightVector * (0.10*sin(math.pi*k))      -- a little out, around the stock
			p.RightUpperArm, p.RightLowerArm, fore = solveArm(chest, 1, (hand * WRIST_R).Position, V(0.75, -1, 0.15):Lerp(V(1, 0, 0.4), k))
			p.RightHand = fore:Inverse() * hand.Rotation
			p.Handle = (hand * GRIP):Inverse() * gun * PALM
		else
			p.Handle = CFrame.identity
		end
		return p
	end

	-- Low ready: side-on, the stock in the shoulder, the muzzle at the ground ahead, the eyes up
	local I = { x = 0.54, y = 2.66, z = -0.84, yaw = 14, pitch = -15, roll = 0, cx = -4, cy = -44, headx = 2, heady = 44, dy = -0.28 }
	local function idle(t)
		return gunPose({
			dy = I.dy + 0.014*sway(t, 0.2), dx = 0.04 + 0.03*sway(t, 0, 1), pelvis = { -4, 0, 1 }, chest = { I.cx + 2*sway(t), I.cy - 1.5*sway(t, 0.4, 1), -1 }, chestY = 0.02*sway(t),
			head = { I.headx - 1.5*sway(t, 0.7), I.heady + 6*sway(t, 0.9, 1), 0 }, L = EASY.L, R = EASY.R,
		}, at(I.x + 0.01*sway(t, 1, 1), I.y + 0.035*sway(t, 0.7), I.z, I.yaw + 1.2*sway(t, 1.2, 1), I.pitch + 1.2*sway(t, 1)), fore)
	end
	local walkS = walk(-12, -46, function(b, p, heave, beat)
		local late = -cos(4*pi*(p - 0.20))
		return gunPose(b, at(0.66 + 0.05*beat, 2.60 + b.dy + 0.07*heave, -0.96, 14 + 3*beat, -13 + 2*late, 2*beat), fore)
	end)
	-- The war run, the rifle clutched across the chest
	local runS = gait(with(run, { arms = noArms, hipYaw = 7, chestYaw = 6, lean = { -18, -13, 21 }, pitchBob = 3.5, jolt = 5, dip = 3.5,
		hold = function(b, p)
			return gunPose(b, function(chest)
				local step, side = cos(4*pi*(p - 0.16)), cos(2*pi*(p - 0.10))
				return CFrame.new(chest * V(0.74 + 0.06*side, 0.04 + 0.12*step, -0.98)) * CFrame.Angles(0, rad(50 + 4*side), 0) * CFrame.Angles(rad(14 + 4*step), 0, 0)
			end, fore)
		end }))

	-- Aimed and fired from the hip, as the shotguns: the gun beside the waist, the stock under the elbow, the body leaning into the weight
	local HIP = { back = 0.12, rise = 0.03, pitch = 2.6, roll = -2.2, lean = 4.5, turn = -3.5, sit = 0.05 }
	local function hipGun(a, high, low, w) return at(1.16 + 0.20*low - 0.08*high, 1.98 + 0.98*low + 0.36*high + 0.012*sway(w, 0.5), -0.66 + 0.10*high, 3, a) end
	local function hipHold(g) return g * HOLD, V(-0.45, -1, 0.75) end      -- the left elbow hangs down and back, clear of the point where it would flip
	local kick = curve { {0,0.55}, {0.0333,1}, {0.0667,0.78}, {0.1333,0.28}, {0.20,-0.06}, {0.2667,0}, {3,0} }      -- over before the next shot of a burst
	local function jolted(gun, K, k, climb) return gun * CFrame.new(0, 0, K.back*k) * CFrame.Angles(rad(K.pitch*(climb or 1)*k), 0, rad(K.roll*k)) + V(0, K.rise*k*(2*(climb or 1) - 1), 0) end
	local function aim(look, g)
		return function(t)
			local w, k = if g then 0 else t, if g then kick(t/g.kick.slow) else 0
			local high, low = math.max(look, 0)/50, math.max(-look, 0)/50
			return gunPose({
				dy = -0.44 + 0.01*sway(w) - HIP.sit*k, pelvis = { -6, 0, 0 }, chest = { -15 + 14*high - 11*low + 0.8*sway(w) + HIP.lean*k, -50 + HIP.turn*k, 0 }, chestY = 0.012*sway(w) + 0.03*k,
				head = { 14 + 22*high - HIP.lean*0.7*k, 48 - HIP.turn*k, 0 }, L = STAND.L, R = STAND.R, elbow = function() return V(0.75, -1, 0.15):Lerp(V(1.1, -0.35, 0.9), high) end,
			}, jolted(hipGun(look + 0.35*sway(w, 0.6), high, low, w), HIP, k, 1 - 0.5*high), hipHold)
		end
	end
	-- Crouched: one knee nearly down, the gun ready at the hip
	local function crouch(t)
		local down = -0.96 + 0.012*sway(t, 0.2)
		return gunPose({
			dy = down, dx = 0.02*sway(t, 0, 1), pelvis = { -3, -8, 0 }, chest = { -12 + 1.6*sway(t), -50, 0 }, chestY = 0.015*sway(t), head = { 11 - 1.2*sway(t, 0.7), 54 + 3*sway(t, 0.9, 1), -4 },
			L = { x = -0.60, f = 0.62, y = ANKLE, pitch = 0, yaw = 10 }, R = { x = 0.62, f = -0.6, y = 0.6, pitch = -46, yaw = -8 },
		}, at(1.16, 2.24 + down + 0.02*sway(t, 0.6), -0.44, 5 + 0.8*sway(t, 1.1, 1), -5 + 0.8*sway(t, 0.9)), hipHold)
	end

	-- Lying down, the way it is meant to be fired
	local function proneGunAt(a, w) return CFrame.new(0.70, 1.23, -0.95) * CFrame.Angles(rad(a), 0, 0) * CFrame.new(0, -0.42 + 0.01*sway(w, 0.5), -0.46 + 0.12*a/30) end
	local function proneS(up, g)
		return function(t)
			local w = if g then 0 else t
			local K, k = g and g.kick, if g then kick(t/g.kick.slow) else 0
			local hand, lifted, back = 0, 0, 0
			local gun = proneGunAt(up + 0.3*sway(w, 0.6), w)
			if g then gun = jolted(gun, K, k*0.55, 1 - 0.5*up/30) * CFrame.Angles(rad(2*back), 0, rad(-6*hand)) end
			local p = pronePose { up = up, breath = 0.8*sway(w) + (if K then K.lean*0.3*k else 0), look = up*0.8 - 1 + 0.6*sway(w, 0.8) - 3*k, legL = 0.05, legR = 0.16, arms = proneGun(gun, if g and g.hold then function(at) return at * g.hold end else near) }
			return p
		end
	end
	local function crawl(t)
		return crawlBody(t, function(w)
			return proneGun(function() return at(0.74 + 0.05*sin(w), 1.04 + 0.05*cos(2*w), -1.42 - 0.20*sin(w), 58 + 10*sin(w), 10 + 3*cos(w)) end, fore)
		end)
	end

	---------------- reloads: magazine out at 0.20 of it, in at 0.71, the bolt at 0.85 (SaltlineSounds); written in shares of the length
	local LOW = V(-0.62, 2.20, -0.62)      -- the pouch on the belt
	local r = channels {
		x = { {0,I.x}, {0.10,0.80}, {0.74,0.78}, {0.84,0.74}, {1,I.x} }, y = { {0,I.y}, {0.10,2.94}, {0.19,2.98}, {0.24,3.06}, {0.42,2.92}, {0.66,2.96}, {0.71,3.12}, {0.76,3.00}, {0.84,3.04}, {0.88,3.08}, {0.93,3.02}, {1,I.y} },
		z = { {0,I.z}, {0.10,-0.74}, {0.71,-0.76}, {0.84,-0.86}, {0.885,-0.76}, {0.93,-0.92}, {1,I.z} },
		yaw = { {0,I.yaw}, {0.10,30}, {0.42,34}, {0.71,28}, {0.84,20}, {0.93,18}, {1,I.yaw} }, pitch = { {0,I.pitch}, {0.10,17}, {0.19,15}, {0.24,24}, {0.42,20}, {0.66,20}, {0.71,28}, {0.76,18}, {0.84,10}, {0.885,15}, {0.93,7}, {1,I.pitch} },
		roll = { {0,0}, {0.10,15}, {0.24,20}, {0.66,17}, {0.71,10}, {0.84,-12}, {0.93,-10}, {1,0} },
		dy = { {0,0}, {0.10,-0.04}, {0.24,0.02}, {0.45,-0.10}, {0.66,-0.08}, {0.71,0.06}, {0.78,-0.03}, {0.885,-0.06}, {1,0} },
		cx = { {0,I.cx}, {0.12,-13}, {0.24,-7}, {0.45,-17}, {0.66,-13}, {0.71,-3}, {0.78,-10}, {0.885,-5}, {0.93,-13}, {1,I.cx} }, cy = { {0,I.cy}, {0.12,-24}, {0.24,-26}, {0.45,-20}, {0.66,-26}, {0.71,-28}, {0.84,-40}, {0.885,-48}, {0.93,-36}, {1,I.cy} },
		headx = { {0,I.headx}, {0.12,-9}, {0.45,-15}, {0.66,-13}, {0.78,-6}, {0.88,-6}, {1,I.headx} }, heady = { {0,I.heady}, {0.12,20}, {0.45,-6}, {0.66,14}, {0.84,34}, {1,I.heady} },
		mag = { {0.13,0}, {0.185,1}, {0.722,1}, {0.752,0} }, drop = { {0.20,0}, {0.245,0.7}, {0.30,1}, {0.62,1}, {0.68,0.45}, {0.71,0}, {0.735,0} }, belt = { {0.25,0}, {0.41,1}, {0.46,1}, {0.62,0} },
	}
	local function clamp01(x) return math.clamp(x, 0, 1) end
	-- the hand on the bolt: there, handle up, back
	local function charged(s) return ramp(s, 0.765, 0.84) * (1 - ramp(s, 0.935, 1)), ramp(s, 0.84, 0.86) * (1 - ramp(s, 0.92, 0.94)), ramp(s, 0.86, 0.885) * (1 - ramp(s, 0.90, 0.925)) end
	local function open(s) return ramp(s, 0.085, 0.135)*(1 - ramp(s, 0.762, 0.785)) end      -- as GunParts moves it
	local function onCover(s) return ramp(s, 0.03, 0.08)*(1 - ramp(s, 0.137, 0.17)) + ramp(s, 0.725, 0.758)*(1 - ramp(s, 0.788, 0.83)) end
	local function coverAt(g, s) local a = rad(math.min(65*open(s), 34)) return V(-0.16, 0.912 + 0.22*cos(a) + 1.25*sin(a), -1.152 + g.dz + 1.25*cos(a) - 0.22*sin(a)) end
	local function left(g, v, low, hold)
		return function(gun)
			local held = gun * (g.mag + V(0, -0.62*clamp01(v.drop), 0.10*clamp01(v.drop)))
			return (gun * (g.hold or hold or HOLD)):Lerp(held:Lerp(low or LOW, clamp01(v.belt)), clamp01(v.mag)):Lerp(gun * ((g.pull or HOLD) + V(0, 0, g.back*v.back)), v.hand):Lerp(gun * coverAt(g, v.s), onCover(v.s))
		end
	end
	-- whose hand works the bolt: right, left
	local function worked(g, s, v)
		local hand, up, back = charged(s)
		v.back, v.hand = back, 0
		if g.pull then hand, v.hand = 0, ramp(s, 0.755, 0.84) * (1 - ramp(s, 0.90, 0.975)) v.roll = math.abs(v.roll) end
		if s > 0.90 then v.back = 1 end      -- it flies home by itself
		return hand, up, back
	end
	local function load(g)
		return function(t)
			local s = t/g.load
			local v, h = read(r, s), g.heavy
			v.s = s
			local hand, up, back = worked(g, s, v)
			local out = clamp01(v.mag)      -- a heavy magazine drags the rifle and the shoulders down
			local gun = at(v.x + 0.11*ramp(s, 0.02, 0.10)*(1 - ramp(s, 0.88, 1)), v.y - 0.40*ramp(s, 0.02, 0.12)*(1 - ramp(s, 0.88, 1)) - 0.05*(h - 1)*out, v.z + -0.34*ramp(s, 0.02, 0.10)*(1 - ramp(s, 0.88, 1)), v.yaw, v.pitch - 5*(h - 1)*clamp01(v.drop), -0.7*math.abs(v.roll))
			if g.bullpup then gun = (gun + V(-0.20, 0.10, 0)*out) * CFrame.Angles(rad(24*out), 0, 0) end      -- the magazine is behind the grip: hold it out and up
			local p = gunPose({ dy = I.dy + v.dy*h, pelvis = { -4, 0, 0 }, chest = { I.cx + (v.cx - I.cx)*(0.6 + 0.4*h), v.cy, 0 }, head = { v.headx, v.heady, 0 }, L = EASY.L, R = EASY.R }, gun, left(g, v))
			return if g.pull then p else onBolt(p, gun, g, hand, up, back)
		end
	end
	local function loadLow(g)
		return function(t)
			local s = t/g.load
			local v = read(r, s)
			v.s = s
			local hand, up, back = worked(g, s, v)
			local k = ease(math.min(s/0.09, (1 - s)/0.06))
			local gun = proneGunAt(0, 0):Lerp(CFrame.new(0.62, 1.02 + (v.y - 2.9)*0.4, -1.22 + math.max(0.6*(-0.82 - g.mag.Z), -0.35)) * CFrame.Angles(0, rad(v.yaw*0.35), 0) * CFrame.Angles(rad(v.pitch*0.55), 0, 0) * CFrame.Angles(0, 0, rad(-math.abs(v.roll)*1.1)), k)
			local p = pronePose { look = -7*k, face = 6*k, legL = 0.05, legR = 0.16, arms = proneGun(gun, left(g, with(v, { drop = v.drop*0.55 }), V(-0.86, 0.60, -1.80), NEAR)) }
			return if g.pull then p else onBolt(p, gun, g, hand, up, back)
		end
	end

	---------------- draw, from the sling: torn off the back by the grip, the long barrel swung up over the head and brought down into the left hand,
	-- slammed to the hip, ready to fire, and down to the ready
	local DRAW_T = 42/30
	local s38, c38 = math.sin(rad(38)), math.cos(rad(38))
	local d = channels {
		cx = { {0,-12}, {0.13,-18}, {0.34,0}, {0.56,-18}, {0.70,-10}, {1.02,-10}, {1.5,I.cx} }, cy = { {0,-34}, {0.13,-44}, {0.34,-26}, {0.56,-48}, {0.72,-52}, {1.02,-52}, {1.26,-48}, {1.5,I.cy} },
		headx = { {0,8}, {0.34,-4}, {0.56,14}, {0.72,9}, {1.02,9}, {1.5,I.headx} }, heady = { {0,30}, {0.13,40}, {0.34,24}, {0.56,46}, {0.72,50}, {1.02,50}, {1.26,47}, {1.5,I.heady} }, headz = { {0,0}, {1.5,0} },
		dy = { {0,-0.06}, {0.13,-0.18}, {0.34,0.06}, {0.56,-0.26}, {0.72,-0.18}, {1.02,-0.20}, {1.5,0} }, on = { {0,0}, {0.40,0}, {0.58,1} },
	}
	local first = chestOf(pose { dy = I.dy, pelvis = { -4, 0, 0 }, chest = { -12, -34, 0 }, head = { 8, 30, 0 }, L = EASY.L, R = EASY.R, LA = { 0, 0, 0 }, RA = { 0, 0, 0 }, LE = 0, RE = 0 })
	local slung = first * CFrame.fromMatrix(V(0.56, -0.05, 0.85), V(0, 0, -1), V(c38, s38, 0))      -- as SaltlineGear hangs it there
	local up = hipGun(2, 0, 0, 0)
	local way = { { 0, slung }, { 0.11, slung + V(0.05, -0.10, 0.06) }, { 0.29, at(1.46, 2.72, 0.36, 14, 106) }, { 0.40, at(1.30, 3.20, -0.20, 4, 78) }, { 0.50, at(1.10, 3.16, -0.56, 10, 30) }, { 0.60, at(0.92, 2.86, -0.88, 12, -6) },
		{ 0.74, up }, { 0.80, up * CFrame.new(0, 0, 0.05) }, { 1.02, up }, { 1.20, at(0.68, 2.86, -0.88, 8, -8, 3) }, { 1.5, at(I.x, I.y, I.z, I.yaw, I.pitch) } }
	local function draw(t)
		t *= 1.5/1.4
		local v, i = read(d, t), 1
		while i < #way - 1 and t > way[i + 1][1] do i += 1 end
		local gun = way[i][2]:Lerp(way[i + 1][2], ease((t - way[i][1])/(way[i + 1][1] - way[i][1])))
		return gunPose({ dy = I.dy + v.dy, pelvis = { -4, 0, 0 }, chest = { v.cx, v.cy, 0 }, head = { v.headx, v.heady, v.headz }, L = EASY.L, R = EASY.R }, gun, function(g, chest)
			return (chest * V(-0.30, 0.74, -0.95)):Lerp(g * HOLD, clamp01(v.on)), V(-1, -0.5, 0.1):Lerp(V(-0.6, -1, 0), clamp01(v.on))
		end)
	end

	add("LmgIdle", GUN_T, idle, A.Action, { loop = true })
	add("LmgWalk", MOVE.T, walkS, A.Action, { loop = true, speed = MOVE.speed, marks = { { 0, "Footstep", "L" }, { MOVE.T/2, "Footstep", "R" } } })
	add("LmgRun", run.T, runS, A.Action3, { loop = true, speed = run.speed, marks = { { 0, "Footstep", "L" }, { run.T/2, "Footstep", "R" } } })
	add("LmgCrouch", GUN_T, crouch, A.Action, { loop = true })
	add("LmgSlide", slide.T, gunSlide(gunPose, idle, fore, { brace = true, cy = -54, yaw = 32, at = Vector3.new(0.08, -0.7, -1.28) }), A.Action4, { travel = slide.travel, marks = { { 0.2333, "SlideStart" }, { 0.7667, "SlideEnd" } } })
	add("LmgDive", dive.T, gunDive(gunPose, idle, HOLD, { z = -0.24 }), A.Action4, { travel = dive.travel, marks = { { 0.20, "Launch" }, { 0.5667, "HandsDown" }, { 0.9667, "FeetDown" } } })
	add("LmgAim", GUN_T, aim(0), A.Action, { loop = true })
	add("LmgAimUp", GUN_T, aim(50), A.Action, { loop = true })
	add("LmgAimDown", GUN_T, aim(-50), A.Action, { loop = true })
	add("LmgProne", GUN_T, proneS(0), A.Action, { loop = true })
	add("LmgProneUp", GUN_T, proneS(30), A.Action, { loop = true })
	add("LmgCrawl", CRAWL_T, crawl, A.Action, { loop = true, speed = CRAWL_SPEED })
	add("LmgDraw", DRAW_T, draw, A.Action4, { upper = true })
	for name, g in GUNS do
		local shot = { { 0, "Shot" } }
		add(name .. "Fire", g.shot, aim(0, g), A.Action4, { upper = true, marks = shot })
		add(name .. "FireUp", g.shot, aim(50, g), A.Action4, { upper = true, marks = shot })
		add(name .. "FireDown", g.shot, aim(-50, g), A.Action4, { upper = true, marks = shot })
		add(name .. "ProneFire", g.shot, proneS(0, g), A.Action4, { upper = true, marks = shot })
		add(name .. "ProneFireUp", g.shot, proneS(30, g), A.Action4, { upper = true, marks = shot })
		local beats = { { 0.20*g.load, "MagOut" }, { 0.71*g.load, "MagIn" }, { 0.85*g.load, "Bolt" } }
		add(name .. "Reload", g.load, load(g), A.Action4, { upper = true, marks = beats })
		add(name .. "ProneReload", g.load, loadLow(g), A.Action4, { upper = true, marks = beats })
	end
end)()
---------------------------------------------------------------- melee: prone and crawl
-- Every melee weapon lying down, from its own hold. Places are in the figure's space on the ground: x right, y up from the floor, -z ahead.
-- The crawl is a low crawl: the right arm and the left knee work together, then the other two. A planted fist goes back as fast as the
-- body goes forward, so it stays where it is on the floor; the shoulders swing with the reach and the hips against them.
do
	local PT, CT, ACT = 6, CRAWL_T, Enum.AnimationPriority.Action
	local function frame(d, e) return CFrame.fromMatrix(Vector3.zero, d:Cross(-e), d, -e) end
	-- point: the weapon leaves the fist forward; claw: out of the bottom of it (karambit, combat knife). e: its edge
	local POINT = { b = BLADE.Unit, c = 0.643, HAND = (GRIP.Rotation * frame(BLADE.Unit, V(0, -0.643, -0.766))):Inverse() }
	local CLAW = { b = V(0, -1, 0), c = 0, HAND = (GRIP.Rotation * frame(V(0, -1, 0), V(0, 0, -1))):Inverse() }
	local lying = { bend = 0, miss = 0 }

	local function belly(o)
		local p = pose { dy = -1.36 + (o.dy or 0), dx = o.dx or -0.12, df = -0.95 + (o.slide or 0), pelvis = { -86, o.hip or 0, o.roll or 0 }, chest = { 20 + (o.lift or 0), 0, o.twist or 0 }, head = { 0, 0, 0 },
			LA = { 0, 0, 0 }, RA = { 0, 0, 0 }, LE = 0, RE = 0, L = FLAT, R = FLAT }
		for side, long in { [-1] = "Left", [1] = "Right" } do
			local k = side < 0 and o.kL or side > 0 and o.kR or 0
			p[long.."UpperLeg"] = CFrame.Angles(0, 0, rad(side*(9 + 58*k))) * CFrame.Angles(0, rad(-side*90*math.clamp(k*1.6, 0, 1)), 0) * CFrame.Angles(rad(-3), 0, 0)
			p[long.."LowerLeg"] = R(-4 - 96*k - (side < 0 and o.heel or 0))
			p[long.."Foot"] = R(-58 + 30*k)
		end
		p.Head = chestOf(p).Rotation:Inverse() * R(o.look or 0, o.face or 0, o.tilt or 0)
		return p
	end
	-- The right fist at a place, the weapon pointing along d with its edge toward e as far as the wrist can follow. A number for e turns the
	-- weapon that many degrees from how the fist naturally holds it: a moving arm needs that, a fixed edge would flip the wrist over
	local function wield(p, grip, at, d, e, pole, give)
		local chest, fore = chestOf(p), nil
		local shoulder = chest * V(1, 1.363, 0)
		local arm = at - shoulder
		local goal = shoulder + arm.Unit * math.clamp(arm.Magnitude, 0.80, 1.60)
		lying.miss = math.max(lying.miss, (goal - at).Magnitude)
		local wrist = goal
		d = d.Unit
		for _ = 1, 16 do
			p.RightUpperArm, p.RightLowerArm, fore = solveArm(chest, 1, wrist, pole or V(1.1, -1, 0.1))
			local f = -fore.UpVector
			local own = f - d * f:Dot(d)
			if own.Magnitude < 1e-3 then own = fore.LookVector - d * fore.LookVector:Dot(d) end
			own = own.Unit
			if typeof(e) == "number" then      -- the shortest turn of the wrist, then e degrees about the weapon's own length
				local from = fore:VectorToWorldSpace(GRIP.Rotation * grip.b)
				local axis = from:Cross(d)
				local turn = if axis.Magnitude < 1e-4 then CFrame.identity else CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, from:Dot(d)))
				p.RightHand = fore:Inverse().Rotation * (CFrame.fromAxisAngle(d, rad(e)) * turn * fore.Rotation)
				wrist += (goal - (world(p).RightHand * GRIP).Position) * 0.6
				continue
			end
			local a = if e then math.atan2(own:Cross(e):Dot(d), own:Dot(e)) else 0
			local b1, b2 = math.acos(math.clamp(f:Dot(d), -1, 1)), math.acos(grip.c)
			local s = sin(b1) * sin(b2)
			local most = if s < 1e-3 then pi else math.acos(math.clamp((cos(rad(give or 60)) - cos(b1)*cos(b2)) / s, -1, 1))
			lying.a0, lying.a1, lying.most = math.min(lying.a0 or 9, a), math.max(lying.a1 or -9, a), math.min(lying.most or 9, most)
			p.RightHand = fore:Inverse() * (frame(d, CFrame.fromAxisAngle(d, math.clamp(a, -most, most)) * own) * grip.HAND)
			wrist += (goal - (world(p).RightHand * GRIP).Position) * 0.6
		end
		lying.bend = math.max(lying.bend, math.deg(math.acos(math.clamp(p.RightHand.UpVector.Y, -1, 1))))
		return goal, d
	end
	local function free(p, palm, pole)      -- the left hand: its palm at a place
		local chest, to, fore = chestOf(p), palm, nil
		for _ = 1, 14 do
			p.LeftUpperArm, p.LeftLowerArm, fore = solveArm(chest, -1, to, pole or V(-1.1, -1, 0.1))
			to += (palm - fore.UpVector * -0.28 - to) * 0.6
		end
		p.LeftHand = CFrame.identity
		lying.missL = math.max(lying.missL or 0, ((world(p).LeftHand * CFrame.new(0, -0.15, 0)).Position - palm).Magnitude - 0.03)
	end
	local function hands(p, w, G, D, E, L, pole, poleL)
		local g, d = wield(p, w.grip, G, D, E, pole, w.give)
		if typeof(L) == "Vector3" then free(p, L, poleL) else free(p, g + d*L, poleL) end
		if w.mid then p.Handle = CFrame.new(-w.grip.b * w.mid) end
		return p
	end

	-- a slow look to the right, one to the left; the shoulders follow the head a moment later
	local glance = curve({ {0,0}, {0.8,0}, {1.4,1}, {2.3,1}, {3.0,-0.8}, {3.9,-0.8}, {4.6,0} }, PT)
	local tap = curve({ {0,0}, {4.5,0}, {4.9,1}, {5.35,0} }, PT)
	local function still(w)
		return function(t)
			local b, late, g, k = sin(4*pi*t/PT), sin(4*pi*t/PT - 0.8), glance(t), tap(t)
			local p = belly { lift = w.lift + 1.4*b, dy = 0.012*b, hip = w.hip - 2*glance(t - 0.3), twist = w.twist + 5*glance(t - 0.15), kL = w.kL or 0.05, kR = w.kR or 0.40 + 0.03*sin(2*pi*t/PT), heel = 16*k,
				look = -1 + 3*math.abs(g) + 0.8*late, face = -28*g, tilt = 3*g }
			local G, D, L = w.G + V(0, 0.012*late, 0), w.D, w.L
			if w.fidget then local dg, dd = w.fidget(t) G += dg D += dd end
			if typeof(L) == "Vector3" then L += V(0, 0.01*late, 0) end
			return hands(p, w, G, D, w.E, L, w.pole, w.poleL)
		end
	end
	-- one arm's round: planted from 0 to 0.33 of it, then lifted and thrown ahead again
	local along = curve({ {0,-0.54}, {0.11,-0.17}, {0.22,0.20}, {0.33,0.56}, {0.50,0.50}, {0.72,-0.20}, {0.92,-0.56} }, 1)
	local lifted = curve({ {0,0}, {0.33,0}, {0.48,0.10}, {0.70,0.26}, {0.90,0.10} }, 1)
	local function crawl(w)
		return function(t)
			local q = t / CT
			local a = 2*pi*q
			local pull = cos(2*a - 2.07)
			local p = belly { lift = w.lift - 2 + 2*pull, dy = 0.05 + 0.03*pull, slide = 0.09*sin(2*a - 2.07), hip = w.hip*0.4 - 6*cos(a), twist = w.twist*0.4 + (w.swing or 15)*cos(a - 0.1), roll = 6*cos(a - 2*pi*0.8),
				kL = 0.06 + 0.78*(0.5 + 0.5*cos(a + 0.2))^1.5, kR = 0.06 + 0.78*(0.5 - 0.5*cos(a + 0.2))^1.5, look = 3 - 2*pull, face = -5*cos(a - 0.5), tilt = 2*cos(a) }
			local G, D, L = w.crawl(q, 0.88*along(q), lifted(q), a)
			return hands(p, w, G, D, w.turn or 0, L or (w.CL or V(-0.98, 0.46, -1.76)) + V(-0.12*lifted(q + 0.5), lifted(q + 0.5), (w.CLz or 0.88)*along(q + 0.5)), w.cpole or V(1.0, -0.28, 0.8), w.cpoleL or V(-1.0, -0.28, 0.8))
		end
	end
	local function points(from, to, wide)
		local out = {} for i = 0, 5 do table.insert(out, V(0, from + (to - from)*i/5, 0)) end
		for _, q in wide or {} do table.insert(out, q) end return out
	end

	local LF = V(-0.45, 0.44, -1.66)      -- the free forearm lying across in front
	local SETS = {
		-- The blades: the right fist on the handle, the blade lying across in front of him, edge ahead. Never pointing at the enemy
		{ name = "Breakwater", across = true, pts = points(-0.9, 5.6) },
		{ name = "Katana", across = true, pts = points(-0.8, 5.0) },
		{ name = "Machete", across = true, pts = points(-0.45, 2.85, { V(0,2.3,-0.26) }) },
		{ name = "Kukri", across = true, pts = points(-0.42, 2.2) },
		{ name = "Butterfly", across = true, pts = points(-0.5, 1.33) },
		-- Tomahawk: one hand right under the axe head, the handle sticking out behind the fist
		{ name = "Tomahawk", across = true, mid = 0.95, pts = points(-0.6, 2.1, { V(0,1.6,-0.66), V(0,1.6,0.66) }), x = 0.80, ahead = -1.90, high = 0.68 },
		-- Combat knife: reverse grip, the blade laid back along the outside of the arm
		{ name = "Knife", grip = CLAW, claw = 1.785, G = V(0.84, 0.54, -1.76), D = V(0.95, 0.08, -0.22), L = LF,
			crawl = function(q, z, y) return V(1.0 + 0.1*y, 0.52 + y, -1.76 + z), V(0.86, 0.08 + 0.4*y, -0.46) end },
		-- Karambit: on the elbow, the claw hanging beside the chin. It claws its way ahead
		{ name = "Karambit", grip = CLAW, claw = 0.94, G = V(0.82, 1.14, -1.58), D = V(0.18, -0.95, -0.10), L = LF,
			crawl = function(q, z, y) return V(0.98, 1.02 + 0.6*y, -1.84 + 0.75*z), V(0.16, -0.98, -0.25 - 1.2*y) end },
		-- The ones without a blade along them are held across in front with a hand near each end, the way a rifle is carried in a low crawl.
		-- mid: how far up the shaft the right hand is, L: from there to the left hand
		{ name = "Bat", ends = true, pts = points(-0.63, 4.4, { V(0,4.2,0.2) }), mid = 0.55, L = 2.70 },
		{ name = "Blunt", ends = true, pts = points(-1.2, 4.1, { V(0,3.75,-0.5), V(0,3.75,0.5) }), mid = 0.45, L = 2.70, E = V(0, 0.3, -1) },
		{ name = "Crowbar", ends = true, pts = points(-0.94, 2.6, { V(0,2.6,-0.6) }), mid = -0.50, L = 2.50, E = V(0, 0.2, -1) },
		{ name = "Axe", ends = true, pts = points(-1.1, 3.9, { V(0,3.84,-1.0), V(0,4.1,0.9) }), mid = 0.15, L = 2.70, E = V(0, 0.2, -1) },
		{ name = "Shovel", ends = true, pts = points(-1.18, 2.5, { V(-0.1,2,0.45), V(-0.1,2,-0.45) }), mid = -0.90, L = 2.20, E = V(0, 0.2, -1) },
		{ name = "Baton", ends = true, pts = points(-0.6, 2.9), mid = -0.10, L = 2.45 },
	}
	for _, w in SETS do
		if w.across then
			local x, edge = w.x or 0.95, V(0, 0.2, -1)
			local ahead, high = w.ahead or -2.22, w.high or 0.58
			w.G, w.D, w.E, w.CE, w.L = V(x, high, -1.78), V(-0.94, 0.04, 0.45*(ahead + 1.55)), edge, edge, V(-0.50, 0.44, -1.50)
			w.pole, w.cpole, w.CL, w.CLz = V(0.8, -1, 0.5), V(0.72, -0.34, 0.9), V(-0.98, 0.50, -1.48), 0.70
			-- the blade always lies just ahead of the free hand: it swings a little as the arms take turns
			w.crawl = function(q)
				local r = V(x, high + 0.8*lifted(q), -1.94 + 0.56*along(q))
				return r, (V(-0.95, high + 0.04 + 0.5*lifted(q + 0.5), ahead + 0.20*along(q + 0.5)) - r).Unit
			end
		end
		if w.ends then
			local h = w.L / 2
			w.G, w.D, w.pole, w.poleL = V(h, 0.62, -1.52), V(-1, 0.05, -0.06), V(0.7, -1, 0.5), V(-0.7, -1, 0.5)
			w.cpole, w.cpoleL, w.CE, w.flat = V(0.95, -0.62, 0.6), V(-0.95, -0.62, 0.6), w.E, true
			-- each end goes with its own arm: planted while that arm pulls, lifted and thrown ahead by the other half of the round
			w.crawl = function(q)
				local r = V(h, 0.64 + 0.9*lifted(q), -1.80 + 0.74*along(q))
				local d = (V(-h, 0.70 + 0.9*lifted(q + 0.5), -1.80 + 0.74*along(q + 0.5)) - r).Unit
				return r, d, w.L
			end
		end
		w.grip, w.lift, w.hip, w.twist = w.grip or POINT, w.lift or 0, w.hip or -8, w.twist or 0
		local function add(name, T, fn, more) table.insert(HEFT, with({ name = w.name .. name, T = T, prio = ACT, loop = true, pts = w.pts, claw = w.claw, fn = fn, lying = lying }, more or {})) end
		if w.CE then      -- how far the wrist must turn on average for that edge, as far as it can
			local go, x, y = crawl(w), 0, 0
			for i = 0, 27 do
				local p = go(CT*i/28)
				local hand = world(p).RightHand * GRIP
				local d = hand:VectorToWorldSpace(w.grip.b)
				local e = hand:VectorToWorldSpace(V(0, -0.643, -0.766))
				local want = w.CE - d*w.CE:Dot(d)
				if w.flat and want:Dot(e) < 0 then want = -want end
				local a = math.atan2(e:Cross(want):Dot(d), e:Dot(want))
				x += cos(a) y += sin(a)
			end
			local want = math.deg(math.atan2(y, x))
			for part = 1, 0, -0.1 do
				w.turn, lying.bend = want*part, 0
				for i = 0, 27 do go(CT*i/28) end
				if lying.bend <= 68 then break end
			end
			lying.said = (lying.said or "") .. w.name .. (" %.0f of %.0f, "):format(w.turn, want)
		end
		add("Prone", PT, still(w))
		add("Crawl", CT, crawl(w), { speed = CRAWL_SPEED })
	end
-- SWIM BEGIN
	local function water()      -- its own function: one block of Luau holds no more than 200 locals

	------------------------------------------------------------ in the water
	-- The game keeps him upright in the water with its surface at y 3.3 here (his collar bones), and tips him about 13 degrees ahead when he
	-- swims. Tread: upright, the legs turning like a mixer. Swim: laid out flat. A weapon is held exactly as in its prone and crawl.
	local TT, ST, SWIM_SPEED = 6, 1.2, 12.8
	local function afloat(o)
		local p = pose { dy = o.y or 0, dx = o.x or 0, df = o.f or 0, pelvis = { o.pitch, o.yaw or 0, o.roll or 0 }, chest = { o.lift or 0, o.turn or 0, o.twist or 0 }, head = { 0, 0, 0 },
			LA = { 0, 0, 0 }, RA = { 0, 0, 0 }, LE = 0, RE = 0, L = FLAT, R = FLAT }
		for side, long in { [-1] = "Left", [1] = "Right" } do
			local g = o.legs(side)      -- flex: thigh forward, wide: out to the side, out: turned out, knee, toe
			p[long.."UpperLeg"] = CFrame.Angles(0, 0, rad(side*g.wide)) * CFrame.Angles(rad(g.flex), 0, 0) * CFrame.Angles(0, rad(-side*(g.out or 0)), 0)
			p[long.."LowerLeg"], p[long.."Foot"] = R(-g.knee), R(g.toe)
		end
		p.Head = chestOf(p).Rotation:Inverse() * R(o.look or 0, o.face or 0, o.tilt or 0)
		return p
	end
	local function shoulder(p, side) return chestOf(p) * V(side, 1.363, 0) end
	-- one hand with nothing to hold on to but what is in the fist
	local function paddle(p, side, palm, pole)
		local chest, long, to, fore = chestOf(p), if side < 0 then "Left" else "Right", palm, nil
		for _ = 1, 14 do
			p[long.."UpperArm"], p[long.."LowerArm"], fore = solveArm(chest, side, to, pole)
			to += (palm - fore.UpVector * -0.28 - to) * 0.6
		end
		p[long.."Hand"] = CFrame.identity
	end
	-- One arm's round of the front crawl, from its shoulder: in ahead, down and back under him, out at the hip, over the water with a high elbow
	local sx = curve({ {0,0.05}, {0.14,-0.08}, {0.32,-0.42}, {0.50,-0.02}, {0.60,0.36}, {0.76,0.80}, {0.90,0.42} }, 1)      -- away from the middle
	local sy = curve({ {0,-0.12}, {0.14,-0.42}, {0.32,-1.28}, {0.50,-0.70}, {0.60,-0.16}, {0.76,0.10}, {0.90,0.12} }, 1)
	local sz = curve({ {0,-1.42}, {0.14,-1.34}, {0.32,-0.20}, {0.50,1.10}, {0.60,1.06}, {0.76,0.02}, {0.90,-1.06} }, 1)
	-- the elbow: out to the side while he pulls, straight up while the hand comes over
	local over = curve({ {0,0.5}, {0.12,0}, {0.46,0}, {0.62,1}, {0.90,1} }, 1)
	local function stroke(p, side, q, far)
		q = q % 1
		local z = sz(q) if z < 0 then z *= far or 1 end
		paddle(p, side, shoulder(p, side) + V(side*sx(q), sy(q), z), V(side*1, 0.35, 0.1):Lerp(V(side*0.15, 1, 0.12), over(q)))
	end
	-- the hand that is free while he floats: a flat eight just under the surface
	local function scull(p, side, a, wide)
		paddle(p, side, shoulder(p, side) + V(side*((wide or 0.62) + 0.26*sin(a)), -0.72 + 0.10*sin(2*a), -0.84 + 0.16*cos(a)), V(side*1, -0.7, 0.4))
	end
	local function mixer(a)
		return function(side)
			local b = a + (if side < 0 then 0 else pi)
			return { flex = 46 + 20*sin(b), wide = 13 + 7*cos(b), out = 14, knee = 74 + 30*sin(b + 1.9), toe = -34 + 16*sin(b + 2.4) }
		end
	end
	local function flutter(a, big)
		return function(side)
			local b = 3*a + (if side < 0 then 0 else pi)
			return { flex = 3 + 15*(big or 1)*sin(b), wide = 5, out = 0, knee = 14 + 17*math.max(sin(b - 1.1), -0.4), toe = -52 + 9*sin(b - 1.6) }
		end
	end
	-- floating: a slow bob, a look to each side, and what is in the hands moves with the breath
	local function tread(arms, steady)      -- steady: the hips hardly move, or what is aimed over them would sway
		return function(t)
			local a, b, g = 2*pi*t, sin(4*pi*t/TT), glance(t)      -- the legs go round once a second
			local p = afloat { y = -0.20 + 0.07*sin(2*pi*t*2/TT*2) + 0.025*sin(2*a), f = 0.02*b, x = 0.03*sin(2*pi*t/TT), pitch = if steady then -3 else -13 + 2*b, yaw = if steady then 0 else 3*sin(a), roll = if steady then 0 else 2*sin(2*pi*t/TT),
				lift = 1 + 1.6*b, turn = 5*glance(t - 0.15), look = 2 + 2*math.abs(g), face = -30*g, tilt = 2*g, legs = mixer(a) }
			arms(p, a, t)
			return p
		end
	end
	-- the front crawl: he rolls to the hand that goes in. both: the right arm swims too, half a round later
	local function front(arms, both)
		return function(t)
			local q = t / ST
			local a = 2*pi*q
			local big = if both then 17 else 11
			local p = afloat { y = 0.72 + 0.05*sin(2*a - 0.6), f = -0.42 + (if both then 0 else 0.08*cos(a)), pitch = -69, roll = big*0.6*cos(a - 0.5), yaw = 3*cos(a),
				lift = 13 + 2*sin(2*a), turn = big*0.8*cos(a - 0.35), twist = (if both then 7 else 9)*cos(a - 0.1), look = 6 + 2*sin(2*a), face = 5*cos(a - 0.6), tilt = -4*cos(a - 0.5), legs = flutter(a) }
			arms(p, q, a)
			return p
		end
	end
	-- With both hands on a shaft it is a breaststroke: pulled in to the chest while the legs draw up, then the kick shoots it ahead and he glides
	local pull = curve({ {0,0}, {0.20,0}, {0.46,1}, {0.54,1}, {0.72,0} }, 1)
	local draw = curve({ {0,0}, {0.26,0}, {0.52,1}, {0.60,0.85}, {0.74,0} }, 1)
	local whip = curve({ {0,0}, {0.44,0}, {0.60,1}, {0.70,0.55}, {0.80,0} }, 1)
	local function breast(arms)
		return function(t)
			local q = t / ST
			local u, d, k = pull(q), draw(q), whip(q)
			local p = afloat { y = 0.62 + 0.24*u, f = -0.42 - 0.10*u + 0.10*k, pitch = -72 + 12*u, lift = 8 + 14*u, look = 5 + 5*u - 4*k, legs = function()
				return { flex = 1 + 66*d, wide = 4 + 26*d + 14*k, out = 6 + 32*d, knee = 5 + 104*d, toe = -54 + 62*math.max(d, k)*(1 - 0.4*(1 - k)) }
			end }
			arms(p, u, k)
			return p
		end
	end
	local function swims(name, T, fn, more) table.insert(HEFT, with({ name = name, T = T, prio = ACT, loop = true, fn = fn, lying = lying }, more or {})) end

	swims("HandsTread", TT, tread(function(p, a) scull(p, -1, a) scull(p, 1, a + 0.5) end))
	swims("HandsSwim", ST, front(function(p, q) stroke(p, -1, q) stroke(p, 1, q + 0.5) end, true), { speed = SWIM_SPEED })
	-- Handguns: the right hand keeps the gun out of the water, the left one swims
	local function dry(p, x, y, z, yaw, up)
		local chest = chestOf(p)
		local hand, fore = CFrame.new(shoulder(p, 1) + V(x, y, z)) * CFrame.Angles(0, rad(yaw), 0) * CFrame.Angles(rad(up), 0, 0) * GRIP:Inverse(), nil
		p.RightUpperArm, p.RightLowerArm, fore = solveArm(chest, 1, (hand * WRIST_R).Position, V(1, -0.8, 0.1))
		p.RightHand = fore:Inverse() * hand.Rotation
	end
	swims("PistolTread", TT, tread(function(p, a, t) dry(p, -0.18, 0.02 + 0.03*sin(4*pi*t/TT - 0.8), -1.02, 5, 14 + 2*sin(4*pi*t/TT - 0.5)) scull(p, -1, a) end))
	swims("PistolSwim", ST, front(function(p, q, a) dry(p, -0.10, 0.62 + 0.04*sin(2*a), -1.16 - 0.08*cos(a), 3, 11 + 3*sin(a)) stroke(p, -1, q) end), { speed = SWIM_SPEED })
	-- Only the legs and the hips, for when the hands have something else to do up there: aiming, firing, reloading, a cut
	local legsOnly, aimed = tread(function() end, true), nil
	for _, c in HEFT do if c.name == "PistolAim" then aimed = c.fn end end
	swims("TreadLegs", TT, legsOnly, { prio = Enum.AnimationPriority.Action2, legs = true, lying = false, show = function(t)
		local p, top = legsOnly(t), aimed(t)
		for n, cf in top do if not (n:find("Leg") or n:find("Foot") or n == "LowerTorso") then p[n] = cf end end
		return p
	end })

	for _, w in SETS do
		local p0 = belly { lift = w.lift, hip = w.hip, twist = w.twist }
		local off = w.G - shoulder(p0, 1)      -- how it lies in front of him on the ground is how it lies in front of him in the water
		local more = { pts = w.pts, claw = w.claw }
		local tuned = {}
		-- the edge turned as far to where it should be as the wrist can follow, the same all the way round
		local function tune(key, T, go)
			tuned[key] = w.turn or 0
			if not w.E then return end
			local x, y = 0, 0
			for i = 0, 23 do
				local hand = world(go(T*i/24)).RightHand * GRIP
				local d, e = hand:VectorToWorldSpace(w.grip.b), hand:VectorToWorldSpace(V(0, -0.643, -0.766))
				local want = w.E - d*w.E:Dot(d)
				if w.flat and want:Dot(e) < 0 then want = -want end
				local a = math.atan2(e:Cross(want):Dot(d), e:Dot(want))
				x += cos(a) y += sin(a)
			end
			local from, want = tuned[key], math.deg(math.atan2(y, x))
			for part = 1, 0, -0.1 do
				tuned[key], lying.bend = from + want*part, 0
				for i = 0, 23 do go(T*i/24) end
				if lying.bend <= 68 then break end
			end
			lying.water = (lying.water or "") .. w.name .. key .. (" %.0f of %.0f, "):format(tuned[key] - from, want)
		end
		local floating, going
		if w.ends then
			local h = w.L / 2
			local function both(key, y, z, tip)
				return function(p, u, k)
					local chest = (shoulder(p, 1) + shoulder(p, -1)) / 2
					local g = chest + V(h, y(u), z(u, k))
					local G, d = wield(p, w.grip, g, V(-1, tip and tip(u) or 0.04, -0.03), tuned[key] or 0, V(0.95, -0.7, 0.5))
					free(p, G + d*w.L, V(-0.95, -0.7, 0.5))
					if w.mid then p.Handle = CFrame.new(-w.grip.b * w.mid) end
				end
			end
			floating = tread(both("Tread", function() return -0.42 end, function(a) return -0.86 + 0.10*sin(a) end, function(a) return 0.04 + 0.03*sin(a + 1) end))
			going = breast(both("Swim", function(u) return -0.10 - 0.36*u end, function(u, k) return -1.38 + 0.66*u end))
		elseif w.across then
			local function one(p, key, move, tip)
				local g, d = wield(p, w.grip, shoulder(p, 1) + off + move, (w.D.Unit + tip).Unit, tuned[key] or 0, V(0.95, -0.6, 0.4))
				if w.mid then p.Handle = CFrame.new(-w.grip.b * w.mid) end
				return g, d
			end
			floating = tread(function(p, a, t)
				one(p, "Tread", V(0, 0.10 + 0.03*sin(4*pi*t/TT - 0.8), 0.04*sin(a)), V(0, 0.03*sin(4*pi*t/TT - 1.2), 0.03*sin(a)))
				scull(p, -1, a, 0.45)
			end)
			going = front(function(p, q, a)      -- it lies on the water ahead and swings a little as the free arm goes round behind it
				one(p, "Swim", V(0, 0.36 + 0.03*sin(2*a), -0.10 - 0.10*cos(a - 0.4)), V(0, 0.03*sin(a), -0.10 - 0.09*cos(a + 0.5)))
				stroke(p, -1, q, 0.72)
			end)
		else      -- the reverse grips, beside the arm
			floating = tread(function(p, a, t)
				wield(p, w.grip, shoulder(p, 1) + off + V(0, 0.12 + 0.03*sin(4*pi*t/TT - 0.8), 0.04*sin(a)), w.D, nil, V(1.1, -1, 0.1))
				scull(p, -1, a)
			end)
			local _, out = w.crawl(0, 0, 0)      -- the way it points in the crawl
			going = front(function(p, q, a)
				wield(p, w.grip, shoulder(p, 1) + off + V(0.08, 0.30 + 0.03*sin(2*a), -0.10 - 0.10*cos(a - 0.4)), out + V(0, 0.04*sin(a), 0.06*cos(a + 0.5)), nil, V(1.1, -0.8, 0.2))
				stroke(p, -1, q, 0.85)
			end)
		end
		if w.ends or w.across then tune("Tread", TT, floating) tune("Swim", ST, going) end
		swims(w.name .. "Tread", TT, floating, more)
		swims(w.name .. "Swim", ST, going, with(more, { speed = SWIM_SPEED }))
	end
	end
	water()
	-- SWIM END
end

---------------------------------------------------------------- first aid: bandage and medkit
-- Upper body only, over whatever the legs do; the Prone ones lie on the belly. The hands land on the sounds of SaltlineSounds: bandage 0,
-- 0.75, 1.45 and the tape at 2.15; medkit zip 0, wiping 1.32 and 2.09, spray 2.86, winding 4.51 and the tape at 5.17. What the hands hold is
-- put there by effects/aid_props.luau, which has the same times. Places of the fists are seen from the chest; lying, `low` carries them to the floor.
-- WINDING: the fists go round each other. a = the turn: 0 the right fist over the left forearm, then in front of it, under it, behind it.
local function firstAid()
	local ACT = Enum.AnimationPriority.Action4
	local MID = V(0, 1.02, -1.20)
	local function low(v) return V(0.06 + v.X*(if v.X > 0 then 0.80 else 0.95), 1.02 + (v.Y - MID.Y)*0.54, -1.92 + (v.Z - MID.Z)*(if v.Z > MID.Z then 0.45 else 0.7)) end      -- from the chest to the floor in front of him
	local function wound(a)      -- right fist, left fist
		local u, f = cos(a), sin(a)
		return MID + V(0.04 + 0.46*f*f, 0.52*u, -0.30*f), MID + V(-0.04, -0.42*u, 0.17*f)
	end
	local function arm(p, chest, side, at, pole, turn)      -- the end of the fist goes to `at`; turn = the wrist's own bend
		local long, fore = if side > 0 then "Right" else "Left", nil
		local wrist = at
		for _ = 1, 7 do
			p[long .. "UpperArm"], p[long .. "LowerArm"], fore = solveArm(chest, side, wrist, pole)
			wrist = at - (fore.Rotation * turn).UpVector * -0.28
		end
		p[long .. "Hand"] = turn
		gap = math.max(gap, ((world(p)[long .. "Hand"] * CFrame.new(0, -0.15, 0)).Position - at).Magnitude)
	end
	local REST = { RA = { 4, 0, 9 }, RE = 22, LA = { 0, 0, -9 }, LE = 22 }

	-- s: T, wind { from, to, turns }, R, L = paths of the fists, RP, LP = where the elbows point, RW = the right wrist, ch = the body
	local function make(s, lying)
		local R, L, RP, LP, c = path(s.R), path(s.L), path(s.RP), path(s.LP), channels(s.ch)
		local RW, go = path(s.RW or { {0, V(0,0,0)} }), curve(s.turn)
		local rest
		local function body(t, home)
			local v = {} for n, f in c do v[n] = f(t) end
			if home then v = { cx = -3, cy = 0, cz = 0, hx = 2, hy = 0 } end
			local a = go(t)
			local first, last = s.turn[1][1], s.turn[#s.turn][1]
			local r, l = R(t), L(t)
			if t > first and t < last then
				local r2, l2 = wound(a)
				local k = ease(math.min((t - first)/0.10, (last - t)/0.10))
				r, l = r:Lerp(r2, k), l:Lerp(l2, k)
				v.cy += 5*sin(a)*k v.cx -= 3*cos(a)*k v.cz += 3*sin(a)*k v.hx += 2*cos(a)*k
			end
			local w = RW(t)
			local bend = CFrame.Angles(rad(w.X), 0, rad(w.Z))
			if lying then
				return pronePose { breath = 5 + (v.cx + 8)*0.25, look = -12 + (v.hx + 18)*0.5, face = v.hy*0.5, legL = 0.05, legR = 0.20, arms = function(p, chest)
					if home then return proneSword(V(0.85, 0.60, -1.70), V(-0.75, 0.56, -1.66), V(0.1, 0.03, -1))(p, chest) end
					arm(p, chest, 1, low(r), V(1, -0.30, 0.25), bend)
					arm(p, chest, -1, low(l), V(-1, -0.45, 0.15), CFrame.identity)
					return p
				end }
			end
			local p = pose({ dy = -0.06, pelvis = { 0, 0, 0 }, chest = { v.cx, v.cy, v.cz }, head = { v.hx, v.hy, 0 }, LA = REST.LA, LE = REST.LE, RA = REST.RA, RE = REST.RE,
				L = { x = -0.58, f = 0.16, y = ANKLE, pitch = 0, yaw = 10 }, R = { x = 0.60, f = -0.14, y = ANKLE, pitch = 0, yaw = -16 } })
			if home then return p end
			local chest = chestOf(p)
			arm(p, chest, 1, chest * r, chest.Rotation * RP(t), bend)
			arm(p, chest, -1, chest * l, chest.Rotation * LP(t), CFrame.identity)
			return p
		end
		return function(t)
			rest = rest or body(0, true)
			if lying and rest.RightHand then rest.LeftHand = rest.LeftHand or CFrame.identity end
			local k = ease(math.min(t/0.14, (s.T - t)/s.out))
			return lerpPose(rest, body(t), k)
		end
	end

	-- BANDAGE, 2.5 s: roll out of the pouch on the right hip, its end pressed on the forearm, three quick turns, pulled tight, tape slapped on.
	local W0, W0L = wound(0)
	local function bandage(lying)
		return make({ T = 2.5, out = 0.26,
			turn = { {0.48, 0}, {0.75, 1.1*pi}, {1.10, 2.6*pi}, {1.45, 4.2*pi}, {1.92, 6*pi} },
			R = { {0, if lying then V(1.2,0.75,-0.75) else V(1.45,-0.20,0.10)}, {0.09, if lying then V(1.25,0.6,-0.6) else V(1.42,-0.14,0.34)}, {0.28, V(0.85,1.35,-1.10)}, {0.42, W0 + V(0,0.16,0)}, {0.48, W0 + V(0,-0.06,0)}, {1.92, W0},
				{2.03, if lying then V(1.20,1.72,-1.25) else V(1.42,2.02,-0.92)}, {2.15, W0 + V(-0.08,-0.10,0)}, {2.26, W0 + V(0.02,-0.08,0)}, {2.5, V(1.1,0.5,-0.5)} },
			L = { {0, V(-1.0,0.35,-0.75)}, {0.26, W0L + V(0,0.10,0)}, {0.42, W0L + V(0,0.10,0)}, {0.48, W0L}, {1.92, W0L}, {2.03, W0L + V(-0.05,-0.10,0.05)}, {2.11, W0L + V(0,0.06,0)}, {2.17, W0L + V(0,-0.06,0)}, {2.26, W0L}, {2.5, V(-1.0,0.35,-0.7)} },
			RP = { {0, V(0.6,-0.4,0.8)}, {0.3, V(1,-0.35,0.2)}, {2.03, V(1,0.2,0.2)}, {2.15, V(1,-0.2,0.2)}, {2.5, V(0.8,-0.8,0.3)} }, LP = { {0, V(-0.8,-0.8,0.2)}, {0.3, V(-1,-0.35,0.1)}, {2.5, V(-0.9,-0.7,0.1)} },
			ch = { cx = { {0,-5}, {0.09,-3}, {0.30,-8}, {0.50,-12}, {1.9,-9}, {2.03,-1}, {2.15,-15}, {2.28,-11}, {2.5,-3} }, cy = { {0,-4}, {0.09,-24}, {0.32,-18}, {0.50,-23}, {1.9,-21}, {2.03,-36}, {2.15,-14}, {2.5,0} }, cz = { {0,0}, {0.5,-2}, {2.03,-6}, {2.15,3}, {2.5,0} },
				hx = { {0,-4}, {0.12,-16}, {0.45,-22}, {1.9,-22}, {2.03,-14}, {2.15,-24}, {2.30,-14}, {2.5,2} }, hy = { {0,0}, {0.10,-10}, {0.40,12}, {1.9,13}, {2.03,20}, {2.15,9}, {2.5,0} } },
		}, lying)
	end

	-- MEDKIT, 5.5 s: case swung to the belly and zipped open, pad out, two long wipes, can shaken, sprayed along the arm (it stings), roll out,
	-- two turns, tape, lid slapped shut.
	local DIP = if false then nil else V(0.12, 0.62, -0.98)
	local function medkit(lying)
		local dip = if lying then V(1.10, 0.62, -1.42) else DIP
		local top = if lying then V(0.85, 0.85, -1.30) else V(-0.42, 0.86, -0.98)      -- where the zip starts, and ends
		local tail = if lying then V(1.50, 0.80, -1.05) else V(0.92, 0.84, -0.92)
		local ON = W0 + V(0, -0.05, 0)
		return make({ T = 5.5, out = 0.24,
			turn = { {4.08, 0}, {4.51, 2*pi}, {4.92, 4*pi} },
			R = { {0, V(0.35,0.80,-0.95)}, {0.10, top}, {0.17, top}, {0.42, tail}, {0.52, tail + V(0.42,0.16,0.22)}, {0.66, dip + V(0.05,0.35,-0.25)}, {0.78, dip + (if lying then V(0.10,0.22,-0.34) else V(0.10,-0.15,-0.42))}, {0.92, dip + V(0,0.10,0)}, {1.00, dip + V(0,-0.04,0)}, {1.12, V(0.55,1.60,-1.05)},
				{1.22, ON + V(-0.36,0.05,0)}, {1.32, ON + V(-0.12,0,0)}, {1.48, ON + V(0.42,0,0)}, {1.60, V(0.62,1.80,-1.15)}, {1.78, ON + V(0.10,0.34,0)}, {1.94, ON + V(-0.38,0.05,0)}, {2.09, ON + V(-0.08,0,0)}, {2.24, ON + V(0.48,0,0)}, {2.34, V(0.80,1.60,-1.05)},
				{2.46, dip}, {2.58, V(0.98,1.42,-0.95)}, {2.64, V(1.00,1.62,-0.98)}, {2.70, V(0.98,1.36,-0.95)}, {2.76, V(1.00,1.64,-0.98)}, {2.81, V(0.92,1.45,-1.0)}, {2.90, V(0.62,1.92,-1.12)}, {3.20, V(0.92,1.88,-1.05)}, {3.46, V(0.56,1.94,-1.14)}, {3.68, V(0.82,1.88,-1.05)},
				{3.80, dip + V(0,0.12,0)}, {3.86, dip}, {3.97, V(0.60,1.55,-1.05)}, {4.04, W0 + V(0,0.10,0)}, {4.08, W0 + V(0,-0.04,0)}, {4.92, W0}, {5.03, if lying then V(1.20,1.72,-1.25) else V(1.42,2.02,-0.92)}, {5.17, W0 + V(-0.08,-0.10,0)}, {5.24, W0 + V(0,-0.06,0)}, {5.33, dip + V(0.10,0.02,-0.35)}, {5.5, V(1.1,0.5,-0.5)} },
			L = { {0, V(-1.15,0.25,-0.35)}, {0.13, V(-0.78,0.36,-0.98)}, {0.80, V(-0.76,0.36,-0.98)}, {1.06, W0L + V(0,0.08,0)}, {1.32, W0L}, {1.48, W0L + V(-0.05,-0.05,0)}, {1.78, W0L + V(0,0.06,0)}, {2.09, W0L}, {2.24, W0L + V(-0.05,-0.05,0)}, {2.60, W0L + V(0,0.02,0)},
				{2.88, W0L + V(0.02,0.10,-0.06)}, {2.96, W0L + V(-0.06,-0.10,0.06)}, {3.10, W0L + V(0.02,0.08,-0.04)}, {3.66, W0L + V(0,0.02,0)}, {4.08, W0L}, {4.92, W0L}, {5.03, W0L + V(-0.05,-0.10,0.05)}, {5.12, W0L + V(0,0.06,0)}, {5.19, W0L + V(0,-0.06,0)}, {5.26, W0L}, {5.5, V(-1.0,0.35,-0.7)} },
			RP = { {0, V(1,-0.4,0.2)}, {0.42, V(1,-0.1,0.4)}, {0.9, V(1,0.35,0.3)}, {1.2, V(1,-0.15,0.2)}, {2.34, V(1,0,0.2)}, {2.46, V(1,0.35,0.3)}, {2.62, V(1,-0.6,0.2)}, {2.9, V(1,0.3,0.3)}, {3.74, V(1,0.3,0.3)}, {3.86, V(1,0.35,0.3)}, {4.06, V(1,-0.35,0.2)}, {4.9, V(1,-0.35,0.2)}, {5.03, V(1,0.2,0.2)}, {5.17, V(1,-0.2,0.2)}, {5.5, V(0.8,-0.8,0.3)} },
			LP = { {0, V(-0.9,-0.6,0.3)}, {0.8, V(-1,-0.5,0.2)}, {1.1, V(-1,-0.35,0.1)}, {5.5, V(-0.9,-0.7,0.1)} },
			ch = { cx = { {0,-4}, {0.14,-11}, {0.48,-6}, {0.78,-14}, {1.0,-13}, {1.3,-10}, {1.5,-6}, {1.9,-10}, {2.25,-6}, {2.46,-14}, {2.64,-5}, {2.84,-8}, {2.95,4}, {3.2,-5}, {3.68,-8}, {3.86,-14}, {4.06,-10}, {4.9,-9}, {5.03,-1}, {5.17,-15}, {5.32,-10}, {5.5,-3} },
				cy = { {0,-6}, {0.15,8}, {0.46,-28}, {0.78,-8}, {1.0,-6}, {1.22,-4}, {1.48,-22}, {1.92,-4}, {2.25,-23}, {2.46,-6}, {2.64,-22}, {2.90,-16}, {3.2,-20}, {3.68,-16}, {3.86,-6}, {4.06,-22}, {4.9,-21}, {5.03,-36}, {5.17,-14}, {5.5,0} },
				cz = { {0,0}, {0.46,-5}, {0.8,2}, {1.48,-3}, {2.25,-3}, {2.95,4}, {3.4,0}, {4.9,-2}, {5.03,-6}, {5.17,3}, {5.5,0} },
				hx = { {0,-8}, {0.16,-28}, {0.8,-32}, {1.0,-32}, {1.25,-20}, {2.24,-20}, {2.46,-32}, {2.64,-8}, {2.84,-14}, {2.95,-2}, {3.15,-4}, {3.45,-18}, {3.86,-32}, {4.06,-22}, {4.9,-22}, {5.03,-14}, {5.17,-24}, {5.32,-20}, {5.5,2} },
				hy = { {0,4}, {0.16,-6}, {0.46,18}, {0.8,4}, {1.25,6}, {1.48,14}, {1.92,4}, {2.25,14}, {2.46,4}, {2.64,-8}, {2.84,4}, {2.95,-20}, {3.2,-16}, {3.5,6}, {4.06,10}, {4.9,9}, {5.03,16}, {5.17,6}, {5.5,0} } },
		}, lying)
	end
	for name, fn in { Bandage = bandage, Medkit = medkit } do
		local T = if name == "Bandage" then 2.5 else 5.5
		for _, lying in { false, true } do table.insert(HEFT, { name = name .. (if lying then "Prone" else ""), T = T, prio = ACT, fn = fn(lying), upper = true }) end
	end
end
firstAid()
-- FIRST AID END

local P = Enum.AnimationPriority
local STEPS = { { 0, "Footstep", "L" }, { MOVE.T/2, "Footstep", "R" } }
local FEET = { { 0, "Footstep", "L" }, { run.T/2, "Footstep", "R" } }
local clips = {
	{ name = "CrouchIdle", T = GUN_T, loop = true, fn = crouchIdle, prio = P.Action2, legs = true, show = holding(crouchIdle) },
	{ name = "GunCrouch", T = GUN_T, loop = true, fn = gunCrouch, prio = P.Action },
	{ name = "SwordCrouch", T = GUN_T, loop = true, fn = swordCrouch, prio = P.Action },
	{ name = "Prone", T = GUN_T, loop = true, fn = prone(0), prio = P.Action },
	{ name = "ProneUp", T = GUN_T, loop = true, fn = prone(30), prio = P.Action },
	{ name = "ProneCrawl", T = CRAWL_T, loop = true, fn = proneCrawl, prio = P.Action, speed = CRAWL_SPEED },
	{ name = "SwordProne", T = GUN_T, loop = true, fn = swordProne, prio = P.Action },
	{ name = "SwordCrawl", T = CRAWL_T, loop = true, fn = swordCrawl, prio = P.Action, speed = CRAWL_SPEED },
	{ name = "ProneReload", T = RELOAD_T, fn = proneReload, prio = P.Action4, upper = true, marks = { { 0.30, "MagOut" }, { 1.0667, "MagIn" }, { 1.2667, "Bolt" } } },
	{ name = "ThrowAim", T = GUN_T, loop = true, fn = throwAim, prio = P.Action4, upper = true },
	{ name = "Throw", T = THROW_T, fn = throw, prio = P.Action4, upper = true, marks = { { 0.1333, "Release" } } },
	{ name = "Reload", T = RELOAD_T, fn = reload, prio = P.Action4, upper = true, marks = { { 0.30, "MagOut" }, { 1.0667, "MagIn" }, { 1.2667, "Bolt" } } },
	{ name = "GunRun", T = run.T, loop = true, fn = gait(gunRun), prio = P.Action3, speed = run.speed, marks = FEET },
	{ name = "GunRunHeavy", T = run.T, loop = true, fn = gait(gunRunHeavy), prio = P.Action3, speed = run.speed, marks = FEET },
	{ name = "SwordIdle", T = GUN_T, loop = true, fn = swordIdle, prio = P.Action },
	{ name = "SwordRun", T = run.T, loop = true, fn = gait(swordRun), prio = P.Action3, speed = run.speed, marks = FEET },
	{ name = "SwordJump", T = JUMP_T, fn = swordJump, prio = P.Action2 },   -- room only; the game mixes the next three
	{ name = "SwordRise", T = AIR_T, loop = true, fn = swordRise, prio = P.Action2 },
	{ name = "SwordFall", T = AIR_T, loop = true, fn = swordFall, prio = P.Action2 },
	{ name = "SwordLand", T = LAND_T, fn = swordLand, prio = P.Action2 },
	{ name = "SwordSlide", T = slide.T, fn = action(swordSlide), prio = P.Action4, travel = slide.travel, marks = { { 0.2333, "SlideStart" }, { 0.7667, "SlideEnd" } } },
	{ name = "SwordDash", T = dash.T, fn = action(swordDash), prio = P.Action4, travel = dash.travel, marks = { { 0.10, "Burst" }, { 0.3333, "Brake" } } },
	{ name = "SwordDive", T = dive.T, fn = sheathDive, prio = P.Action4, travel = dive.travel, marks = { { 0.20, "Launch" }, { 0.5667, "HandsDown" }, { 0.9667, "FeetDown" } } },
	{ name = "SwordGuard", T = GUN_T, loop = true, fn = swordGuard, prio = P.Action },
	{ name = "SwordBlock", T = GUN_T, loop = true, fn = swordGuard, prio = P.Action },
	{ name = "Walk", T = MOVE.T, loop = true, fn = plainWalk, prio = P.Action, speed = MOVE.speed, marks = STEPS },
	{ name = "GunWalk", T = MOVE.T, loop = true, fn = gunWalk, prio = P.Action, speed = MOVE.speed, marks = STEPS },
	{ name = "SwordWalk", T = MOVE.T, loop = true, fn = swordWalk, prio = P.Action, speed = MOVE.speed, marks = STEPS },
	{ name = "KarambitWalk", T = MOVE.T, loop = true, fn = karWalk, prio = P.Action, speed = MOVE.speed, marks = STEPS },
	{ name = "KarambitIdle", T = GUN_T, fn = karIdle, prio = P.Action, loop = true },
	{ name = "KarambitCrouch", T = GUN_T, fn = karCrouch, prio = P.Action, loop = true },
	{ name = "KarambitRun", T = run.T, fn = gait(karRun), prio = P.Action3, loop = true, speed = run.speed, marks = FEET },
	{ name = "KarambitGuard", T = GUN_T, fn = karGuard, prio = P.Action, loop = true },
	{ name = "KarambitDraw", T = DRAW_T, fn = karDraw, prio = P.Action4 },
	{ name = "KarambitSpin", T = SPIN_T, fn = karSpin, prio = P.Action4 },
	{ name = "KarambitSlash1", T = CUT_T, fn = karSlash1, prio = P.Action4, marks = { { 0.10, "Cut" } } },
	{ name = "KarambitSlash2", T = CUT_T, fn = karSlash2, prio = P.Action4, marks = { { 0.10, "Cut" } } },
	{ name = "KarambitSlash3", T = RIP_T, fn = karSlash3, prio = P.Action4, marks = { { 0.1333, "Cut" } } },
	{ name = "KarambitStab", T = STAB_T, fn = karStab, prio = P.Action4, marks = { { 0.1667, "Cut" } } },
	{ name = "KarambitJump", T = KJUMP_T, fn = function(t) return karJump(t) end, prio = P.Action2 },
	{ name = "KarambitRise", T = AIR_T, loop = true, fn = karRise, prio = P.Action2 },
	{ name = "KarambitFall", T = AIR_T, loop = true, fn = karFall, prio = P.Action2 },
	{ name = "KarambitLand", T = KLAND_T, fn = karLand, prio = P.Action2 },
	{ name = "KarambitSlash1Up", T = CUT_T, fn = karSlash1, prio = P.Action4, upper = true, marks = { { 0.10, "Cut" } } },
	{ name = "KarambitSlash2Up", T = CUT_T, fn = karSlash2, prio = P.Action4, upper = true, marks = { { 0.10, "Cut" } } },
	{ name = "KarambitSlash3Up", T = RIP_T, fn = karSlash3, prio = P.Action4, upper = true, marks = { { 0.1333, "Cut" } } },
	{ name = "KarambitStabUp", T = STAB_T, fn = karStab, prio = P.Action4, upper = true, marks = { { 0.1667, "Cut" } } },
	{ name = "KarambitSlide", T = slide.T, fn = action(karSlide), prio = P.Action4, travel = slide.travel },
	{ name = "KarambitDash", T = dash.T, fn = action(karDash), prio = P.Action4, travel = dash.travel },
	{ name = "KarambitDive", T = dive.T, fn = action(karDive), prio = P.Action4, travel = dive.travel },
	{ name = "Idle", T = IDLE_T, loop = true, fn = idle, prio = P.Idle },
	{ name = "Run", T = run.T, loop = true, fn = gait(run), prio = P.Action3, speed = run.speed, marks = { { 0, "Footstep", "L" }, { run.T/2, "Footstep", "R" } } },
	{ name = "Slide", T = slide.T, fn = action(slide), prio = P.Action4, travel = slide.travel, marks = { { 0.2333, "SlideStart" }, { 0.7667, "SlideEnd" } } },
	{ name = "Dash", T = dash.T, fn = action(dash), prio = P.Action4, travel = dash.travel, marks = { { 0.10, "Burst" }, { 0.3333, "Brake" } } },
	{ name = "GunDash", T = dash.T, fn = action(gunDashLight), prio = P.Action4, travel = dash.travel, marks = { { 0.10, "Burst" }, { 0.3333, "Brake" } } },
	{ name = "GunDashHeavy", T = dash.T, fn = action(gunDashHeavy), prio = P.Action4, travel = dash.travel, marks = { { 0.10, "Burst" }, { 0.3333, "Brake" } } },
	{ name = "DiveRoll", T = dive.T, fn = action(dive), prio = P.Action4, travel = dive.travel, marks = { { 0.20, "Launch" }, { 0.5667, "HandsDown" }, { 0.9667, "FeetDown" } } },
	{ name = "GunAir", T = AIR_T, loop = true, fn = gunAir, prio = P.Action2, legs = true },
	{ name = "GunIdle", T = GUN_T, loop = true, fn = gunIdle, prio = P.Action },
	{ name = "GunAim", T = GUN_T, loop = true, fn = gunAim(0), prio = P.Action },
	{ name = "GunAimUp", T = GUN_T, loop = true, fn = gunAim(50), prio = P.Action },
	{ name = "GunAimDown", T = GUN_T, loop = true, fn = gunAim(-50), prio = P.Action },
}
-- the Breakwater's bullet deflecting: whole body standing still, "Up" = arms and chest over moving legs
table.insert(clips, { name = "BreakwaterGuard", T = GUN_T, loop = true, fn = deflectReady, prio = P.Action })
for name, s in { Cut1 = { cut1, PARRY_T }, Cut2 = { cut2, PARRY_T }, Cut3 = { cut3, PARRY_T }, Cut4 = { cut4, PARRY_T }, CutHeavy = { cutHeavy, HEAVY_T }, CutBreak = { cutBreak, BREAK_T } } do
	for _, up in { false, true } do table.insert(clips, { name = "Breakwater" .. name .. (if up then "Up" else ""), T = s[2], fn = s[1], prio = P.Action4, upper = up or nil, marks = { { CROSS, "Cut" } } }) end
end
for i, s in { { slash1, SLASH_T, 0.1333 }, { slash2, SLASH_T, 0.1333 }, { slash3, SLASH3_T, 0.1667 } } do   -- whole body standing still, "Up" = arms and chest over moving legs
	table.insert(clips, { name = "SwordSlash" .. i, T = s[2], fn = s[1], prio = P.Action4, marks = { { s[3], "Cut" } } })
	table.insert(clips, { name = "SwordSlash" .. i .. "Up", T = s[2], fn = s[1], prio = P.Action4, upper = true, marks = { { s[3], "Cut" } } })
end
for name, way in { GunForward = { 0, 1 }, GunBack = { 0, -1 }, GunLeft = { -1, 0 }, GunRight = { 1, 0 } } do
	table.insert(clips, { name = name, T = MOVE.T, loop = true, fn = gunMove(way[1], way[2], MOVE), prio = P.Action2, speed = MOVE.speed, legs = true,
		marks = { { 0, "Footstep", "L" }, { MOVE.T/2, "Footstep", "R" } } })
end
for name, way in { CrouchForward = { 0, 1 }, CrouchBack = { 0, -1 }, CrouchLeft = { -1, 0 }, CrouchRight = { 1, 0 } } do
	table.insert(clips, { name = name, T = CROUCH.T, loop = true, fn = gunMove(way[1], way[2], CROUCH), prio = P.Action2, speed = CROUCH.speed, legs = true, show = holding(gunMove(way[1], way[2], CROUCH)),
		marks = { { 0, "Footstep", "L" }, { math.round(CROUCH.T*FPS/2)/FPS, "Footstep", "R" } } })
end

table.move(HEFT, 1, #HEFT, #clips + 1, clips)

-- In the air the weapon stays where it is carried. It used to drop behind the body on the way up and go over the shoulder on the way
-- down, and mixed by the game that looked like the arm spinning around behind the back.
do
	local ONE, BOTH = { "RightUpperArm", "RightLowerArm", "RightHand" }, { "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand" }
	local by = {} for _, c in clips do by[c.name] = c end
	for name, arms in { Sword = ONE, Machete = ONE, Karambit = ONE, Knife = ONE, Butterfly = ONE, Kukri = ONE, Baton = ONE, Tomahawk = ONE, Bat = ONE, Katana = BOTH, Axe = BOTH, Blunt = BOTH, Crowbar = BOTH, Shovel = BOTH } do
		local carried = by[name .. (if name == "Blunt" then "Crouch" else "Idle")].fn(0)      -- the sledgehammer comes up level, or its head would be in the floor
		local function keep(fn) return function(t)
			local p = table.clone(fn(t)) for _, n in arms do p[n] = carried[n] end
			if arms == ONE then for _, n in { "LeftUpperArm", "LeftLowerArm", "LeftHand" } do p[n] = carried[n]:Lerp(p[n], 0.35) end end      -- the free arm only opens a little
			return p
		end end
		by[name .. "Rise"].fn, by[name .. "Fall"].fn = keep(by[name .. "Rise"].fn), keep(by[name .. "Fall"].fn)
		-- the landing takes it from there, straight down in front
		local land, jump, DOWN = by[name .. "Land"].fn, by[name .. "Jump"].fn, 0.1333
		if name == "Karambit" or name == "Knife" then      -- these two threw the hand behind the hip on landing: now it only dips
			local thrown = land
			land = function(t) local p = table.clone(thrown(t)) for _, n in arms do p[n] = carried[n]:Lerp(p[n], 0.25) end return p end
		end
		local low = land(DOWN)
		by[name .. "Land"].fn = function(t)
			local p = land(t)
			if t < DOWN then p = table.clone(p) for _, n in arms do p[n] = carried[n]:Lerp(low[n], ease(t / DOWN)) end end
			return p
		end
		by[name .. "Jump"].fn = function(t)
			if t >= COIL + FLY - 1e-6 then return by[name .. "Land"].fn(t - COIL - FLY) end
			return keep(jump)(t)
		end
	end
end

---------------------------------------------------------------- the low ready at a wall (approved 2026-12-28)
-- WALL HOLD BEGIN
-- A long gun held in front of you goes through a wall you stand close to. So near a wall it is lowered: across the body, the stock up in front of
-- the right shoulder, the muzzle diagonally down to the left, like "/" seen from behind. Both hands stay where they are on the gun.
-- One set of numbers per family, for the hold (stand) and the kneeling one; the numbers were searched for: both hands reach, nothing goes through
-- the body, and as little as possible sticks out in front. When it is lowered: ReplicatedStorage.Saltline.GunWall (animation/gun_wall.luau).
-- The game has <Family>Low, LowWalk and LowCrouch. The ones for one gun and the demo are only for the Melee Floor (build_wall_hold.py).
local LOWS = {}
;(function()
	local A, V = Enum.AnimationPriority, Vector3.new
	local PALM = CFrame.new(0, -0.12, 0)      -- as in the holds of these guns above
	local HOLDS = { Rifle = V(-0.08, 0.31, -1.58), Smg = V(-0.08, 0.44, -1.45), Sniper = V(-0.10, 0.20, -1.72), Shotgun = V(-0.14, 0.14, -1.45), Lmg = V(-0.08, 0.27, -1.46) }
	-- the left hand of these is somewhere else; in the game GunParts puts it there over the shared clip, on the floor they have a clip of their own
	local OWN = { AUG = V(-0.08, 0.05, -1.08), P90 = V(-0.08, -0.12, -0.55), Vector = V(-0.08, 0.06, -1.47), Uzi = V(-0.08, 0.28, -0.83) }
	local STAND = { L = { x = -0.58, f = 0.16, y = ANKLE, pitch = 0, yaw = 12 }, R = { x = 0.64, f = -0.26, y = ANKLE, pitch = 0, yaw = -24 } }
	local KNEEL = { L = { x = -0.60, f = 0.42, y = ANKLE, pitch = 0, yaw = 10 }, R = { x = 0.62, f = -0.6, y = 0.6, pitch = -46, yaw = -8 } }
	-- x, y, z, yaw, pitch, roll: the gun. cx, cy: the chest leans and turns. py: the hips turn. df: the body moves back over the feet. slide: the left
	-- hand along the fore-end. ex, ey, ez and lx, ly, lz: which way the right and the left elbow point
	local N = {
		Rifle = { x = 0.54, y = 3.05, z = -0.76, yaw = 79.9, pitch = -43.3, roll = 1.2, cx = -0.6, cy = -12.1, py = -0.9, dy = -0.13, df = -0.22, slide = 0.25, ex = 1.26, ey = -0.27, ez = -0.88, lx = -0.77, ly = 0.30, lz = 0.00 },
		Smg = { x = 0.20, y = 3.07, z = -0.84, yaw = 76.8, pitch = -43.5, roll = 1.5, cx = 0.5, cy = -19.9, py = -0.7, dy = -0.19, df = -0.22, slide = -0.08, ex = 1.22, ey = -0.38, ez = -0.82, lx = -0.85, ly = -1.00, lz = 0.96 },
		Sniper = { x = 0.69, y = 3.05, z = -0.78, yaw = 85.9, pitch = -30.2, roll = 1.0, cx = -0.6, cy = -13.0, py = 2.2, dy = -0.30, df = -0.22, slide = -0.20, ex = 1.21, ey = -0.49, ez = -1.00, lx = -0.18, ly = -0.11, lz = 0.08 },
		Shotgun = { x = 0.59, y = 3.13, z = -0.85, yaw = 85.5, pitch = -39.0, roll = -0.0, cx = -2.2, cy = -15.1, py = -1.6, dy = -0.11, df = -0.22, slide = -0.13, ex = 1.22, ey = -0.27, ez = -0.64, lx = -1.23, ly = -0.51, lz = -0.41 },
		Lmg = { x = 0.58, y = 2.98, z = -0.84, yaw = 83.7, pitch = -39.1, roll = -5.5, cx = -0.8, cy = -10.2, py = 0.5, dy = -0.24, df = -0.18, slide = -0.01, ex = 1.23, ey = -0.26, ez = -0.46, lx = -0.95, ly = -0.64, lz = -0.79 },
		RifleCrouch = { x = 0.72, y = 2.30, z = -0.82, yaw = 79.8, pitch = -31.6, roll = -6.8, cx = -4.0, cy = -15.7, py = 1.4, dy = -0.97, df = -0.22, slide = -0.18, ex = 0.74, ey = -0.40, ez = -0.65, lx = -0.76, ly = -0.36, lz = -0.54 },
		ShotgunCrouch = { x = 0.42, y = 2.16, z = -0.81, yaw = 84.7, pitch = -27.5, roll = -0.5, cx = -1.1, cy = -16.5, py = 2.5, dy = -0.94, df = -0.22, slide = -0.17, ex = 1.50, ey = -0.48, ez = 0.68, lx = -1.36, ly = -0.29, lz = -0.87 },
		SmgCrouch = { x = 0.20, y = 2.45, z = -0.92, yaw = 77.8, pitch = -31.4, roll = -2.3, cx = -1.7, cy = -12.7, py = 0.7, dy = -0.98, df = -0.22, slide = 0.05, ex = 1.46, ey = -0.74, ez = -1.00, lx = -0.78, ly = -0.59, lz = -0.00 },
		SniperCrouch = { x = 0.68, y = 2.44, z = -0.84, yaw = 86.3, pitch = -17.8, roll = -0.8, cx = -2.0, cy = -12.8, py = 2.8, dy = -0.95, df = -0.19, slide = -0.09, ex = 0.88, ey = -0.41, ez = -0.44, lx = -0.56, ly = -0.36, lz = 0.36 },
		LmgCrouch = { x = 0.59, y = 2.41, z = -0.74, yaw = 85.6, pitch = -28.0, roll = -7.7, cx = 1.2, cy = -13.1, py = 1.7, dy = -0.94, df = -0.22, slide = -0.20, ex = 0.85, ey = -0.26, ez = -0.46, lx = -1.39, ly = -0.49, lz = -0.30 },
	}
	local function at(x, y, z, yaw, pitch, roll) return CFrame.new(x, y, z) * CFrame.Angles(0, rad(yaw), 0) * CFrame.Angles(rad(pitch), 0, 0) * CFrame.Angles(0, 0, rad(roll or 0)) end
	local OUT = { P90 = V(-1.2, -1.0, 0), Uzi = V(-1.2, -1.0, 0) }      -- left hand close to the grip: that elbow goes out to the side
	local function hands(b, gun, fam, v, own)
		local palm, h = if fam == "Shotgun" then CFrame.identity else PALM, (OWN[own] or HOLDS[fam]) + V(0, 0, (if own then 0.4 else 1)*v.slide)
		b.elbow = function() return V(v.ex, v.ey, v.ez) end
		local held = if type(gun) == "function" then function(chest) return gun(chest) * palm end else gun * palm
		return gunPose(b, held, function(g) return g * palm:Inverse() * h, OUT[own] or V(v.lx, v.ly, v.lz) end)
	end
	-- standing still: slow breathing, the gun follows late, the eyes stay ahead
	local function still(fam, v, own, kneel)
		local feet = if kneel then KNEEL else STAND
		return function(t)
			return hands({
				dy = v.dy + 0.012*sway(t, 0.2), dx = 0.02*sway(t, 0, 1), df = v.df, pelvis = { -2, v.py, 1 }, chest = { v.cx + 1.4*sway(t), v.cy - 1.0*sway(t, 0.4, 1), -1 }, chestY = 0.015*sway(t),
				head = { -(v.cx - 2)*0.8 - 1.2*sway(t, 0.7), -(v.cy + v.py)*0.96 + 5*sway(t, 0.9, 1), 0 }, L = feet.L, R = feet.R,
			}, at(v.x + 0.01*sway(t, 1, 1), v.y + 0.025*sway(t, 0.7), v.z, v.yaw + 0.8*sway(t, 1.2, 1), v.pitch + 1.0*sway(t, 1), v.roll), fam, v, own)
		end
	end
	-- the same hold over the walking legs: the gun hangs on the chest, dips after each landing
	local function walking(fam, v)
		local p = pose { dy = v.dy, df = v.df, pelvis = { -2, v.py, 1 }, chest = { v.cx, v.cy, -1 }, head = { 0, 0, 0 }, L = STAND.L, R = STAND.R, LA = { 0, 0, 0 }, RA = { 0, 0, 0 }, LE = 0, RE = 0 }
		local seen = chestOf(p):ToObjectSpace(at(v.x, v.y, v.z, v.yaw, v.pitch, v.roll))
		return walk(v.cx - 3, v.cy + v.py, function(b, p, heave, beat)
			b.df = v.df
			local late = -cos(4*pi*(p - 0.20))
			return hands(b, function(chest) return chest * (seen + V(0.01*beat, 0.035*heave, 0)) * CFrame.Angles(rad(1.4*late), 0, rad(1.2*beat)) end, fam, v)
		end)
	end
	local function add(name, T, fn, more) table.insert(LOWS, with({ name = name, T = T, prio = A.Action, fn = fn, loop = true, fps = 10 }, more or {})) end
	for fam in HOLDS do add(fam .. "Low", GUN_T, still(fam, N[fam])) end
	for own, fam in { AUG = "Rifle", P90 = "Smg", Vector = "Smg", Uzi = "Smg" } do add(own .. "Low", GUN_T, still(fam, N[fam], own)) end
	for fam in HOLDS do
		add(fam .. "LowWalk", MOVE.T, walking(fam, N[fam]), { fps = 30, speed = MOVE.speed })
		add(fam .. "LowCrouch", GUN_T, still(fam, N[fam .. "Crouch"], nil, true))
	end
	-- LYING FLAT BEGIN
	-- Lying at a wall (approved 2026-12-28): the body stays facing ahead and the gun lies across in front under
	-- the chin, "-", in both hands. The numbers were searched for like the ones above. back: the body moves back over the elbows. turn: the hips turn
	local FLATS = {
		Rifle = { x = 0.617, y = 0.770, z = -1.148, yaw = 87.8, pitch = 0, roll = -32.4, cx = 3.9, back = 0.172, turn = 1.4, slide = -0.241, ex = 1.40, ey = -0.90, ez = 0.91, lx = -1.13, ly = -1.09, lz = 0.27 },
		Smg = { x = 0.684, y = 0.800, z = -1.150, yaw = 89.6, pitch = 1.0, roll = -40.0, cx = 10.9, back = 0.215, turn = -2.5, slide = -0.246, ex = 1.46, ey = 0.57, ez = 0.92, lx = -0.69, ly = -0.88, lz = -0.07 },
		Sniper = { x = 0.474, y = 0.636, z = -1.301, yaw = 90.4, pitch = -1.0, roll = -6.5, cx = 0.5, back = 0.176, turn = -3.9, slide = -0.226, ex = 1.22, ey = -0.60, ez = 0.65, lx = -1.26, ly = -0.48, lz = -0.28 },
		Shotgun = { x = 0.580, y = 0.705, z = -1.353, yaw = 88.7, pitch = 0.2, roll = -0.5, cx = 3.9, back = 0.200, turn = -0.8, slide = -0.187, ex = 0.38, ey = -1.20, ez = -0.69, lx = -0.96, ly = -1.12, lz = 0.57 },
		Lmg = { x = 0.597, y = 0.744, z = -1.214, yaw = 89.3, pitch = -0.8, roll = -24.3, cx = 1.8, back = 0.243, turn = -2.4, slide = -0.249, ex = 0.99, ey = -0.77, ez = 0.17, lx = -0.98, ly = -0.70, lz = 0.98 },
	}
	local function flat(fam, v, own)
		return function(t)
			local palm, h = if fam == "Shotgun" then CFrame.identity else PALM, (OWN[own] or HOLDS[fam]) + V(0, 0, (if own then 0.4 else 1)*v.slide)
			local gun = at(v.x, v.y + 0.02*sway(t, 0.6), v.z, v.yaw + 0.5*sway(t, 1.2, 1), v.pitch + 0.6*sway(t, 1), v.roll)
			return pronePose { up = 0, breath = v.cx + 0.8*sway(t), slide = -v.back, turn = v.turn, look = -1 + 0.6*sway(t, 0.8), legL = 0.05, legR = 0.16,
				arms = proneGun(gun * palm, function() return gun * h end, V(v.ex, v.ey, v.ez), V(v.lx, v.ly, v.lz)) }
		end
	end
	for fam in HOLDS do add(fam .. "ProneLow", GUN_T, flat(fam, FLATS[fam])) end
	-- the low crawl in it: the legs and hips of every crawl, the gun carried level in front of it, elbow after elbow
	for fam in HOLDS do
		local v, palm = FLATS[fam], if fam == "Shotgun" then CFrame.identity else PALM
		add(fam .. "CrawlLow", CRAWL_T, function(t)
			local w = 2*pi*t/CRAWL_T
			local function knee(q) return 0.08 + 0.80 * (0.5 - 0.5*cos(2*pi*(q % 1)))^1.4 end
			local gun = at(v.x + 0.03*sin(w), v.y + 0.08 + 0.04*cos(2*w), v.z - 0.02 - 0.09*sin(2*w), v.yaw + 3*sin(w), v.pitch + 3*cos(w), v.roll)
			return pronePose { legL = knee(t/CRAWL_T), legR = knee(t/CRAWL_T + 0.5), turn = 14 + v.turn + 7*sin(w), roll = 5*sin(w + 0.6), slide = 0.07*sin(2*w) - v.back - 0.06, dy = 0.05 + 0.03*sin(2*w), look = 3, face = -3*sin(w), breath = v.cx,
				arms = proneGun(gun * palm, function() return gun * (HOLDS[fam] + V(0, 0, v.slide)) end, V(v.ex, v.ey, v.ez), V(v.lx, v.ly, v.lz)) }
		end, { speed = CRAWL_SPEED, fps = 30 })
	end
	-- and with a wall close on the left, where the barrel must not sway to that side and across there is no room: the crawl with the gun straight ahead,
	-- the left shoulder in front as when lying still, the left knee kept close. Searched for too. far: how far the grip is in front. slide: the left hand comes back along the fore-end
	local AHEADS = {
		Rifle = { x = 0.41, y = 0.75, far = 1.36, roll = 23.6, slide = 0.62, turn = -8.3, dy = 0.14, look = 0.95, back = 0.06, pitch = 0.5, cx = 9.7, ex = 1.53, lx = -1.05 },
		Smg = { x = 0.63, y = 0.79, far = 1.32, roll = -18.4, slide = 0.62, turn = -10.5, dy = 0.1, look = 5.2, back = -0.04, pitch = 3.9, cx = 3.9, ex = 0.85, lx = -1.34 },
		Sniper = { x = 0.33, y = 0.61, far = 1.29, roll = 24.4, slide = 0.51, turn = -17.8, dy = 0.1, look = 1, back = -0.01, pitch = -3.5, cx = 1.3, ex = 2.48, lx = -1.28 },
		Shotgun = { x = 0.36, y = 1.08, far = 0.93, roll = -11.4, slide = 0.18, turn = -6.7, dy = 0.12, look = 1.5, back = 0, pitch = 1.2, cx = 5.3, ex = 2.14, lx = -1.44 },
		Lmg = { x = 0.55, y = 0.65, far = 1.01, roll = 6.3, slide = 0.23, turn = -8.5, dy = 0.13, look = 1, back = 0.05, pitch = 5.3, cx = 7.8, ex = 1.68, lx = -1.03 },
	}
	for fam, v in AHEADS do
		local palm, to = if fam == "Shotgun" then CFrame.identity else PALM, HOLDS[fam] + V(0, 0, v.slide)
		add(fam .. "CrawlAhead", CRAWL_T, function(t)
			local w = 2*pi*t/CRAWL_T
			local function knee(q) return 0.08 + 0.80 * (0.5 - 0.5*cos(2*pi*(q % 1)))^1.4 end
			local gun = at(v.x + 0.03*sin(w), v.y + 0.04*cos(2*w), -v.far - 0.07*sin(w), 2*sin(w) - 2, v.pitch + 2*cos(w), v.roll)
			return pronePose { legL = 0.15*knee(t/CRAWL_T), legR = knee(t/CRAWL_T + 0.5), turn = v.turn + 4*sin(w), roll = 3*sin(w + 0.6), slide = v.back + 0.07*sin(2*w), dy = v.dy + 0.03*sin(2*w), look = v.look, face = -2*sin(w), breath = v.cx,
				arms = proneGun(gun * palm, function() return gun * to end, V(v.ex, -1, 0.1), V(v.lx, -1, 0)) }
		end, { speed = CRAWL_SPEED, fps = 30 })
	end
	-- and the reloads: the gun stays across, the left hand goes to the magazine, to the pouch at the left shoulder, back, and to the bolt. The same
	-- clocks as the reloads above, for the sounds and GunParts (magazine out at 0.20 of it, in at 0.71, the bolt at 0.85).
	-- mag, pull, knob, lift, back: as above, dz counted in. hold: a left hand of its own. move: the gun shifts while the magazine is changed. out: which
	-- way the magazine leaves the gun. elbow: where the right one points while that hand works the bolt
	do
		local OUT, POUCH = V(0, -0.24, 0.06), V(-1.22, 0.66, -1.02)
		local LOADS = {
			M4 = { fam = "Rifle", T = 45/30, mag = V(0, -0.30, -0.81), pull = V(-0.34, 0.20, -0.55), back = 0 },
			AK = { fam = "Rifle", T = 54/30, mag = V(0, -0.34, -1.10), knob = V(0.32, 0.60, -0.68), lift = 0, back = 0.57, elbow = V(1, 0.6, 0.8) },
			SCAR = { fam = "Rifle", T = 48/30, mag = V(0, -0.28, -0.71), pull = V(-0.30, 0.47, -0.77), back = 0.48 },
			AUG = { fam = "Rifle", T = 53/30, mag = V(0, -0.30, 0.77), pull = V(-0.26, 0.57, -0.91), back = 0.45, hold = OWN.AUG, move = V(-1.05, 0.04, 0) },
			MP5 = { fam = "Smg", T = 39/30, mag = V(0, -0.30, -0.95), pull = V(-0.26, 0.80, -1.43), back = 0.29 },
			P90 = { fam = "Smg", T = 57/30, mag = V(-0.08, 0.58, 0.35), pull = V(-0.24, 0.24, -0.57), back = 0.37, hold = OWN.P90, move = V(-0.75, -0.10, -0.10), out = V(-0.10, 0.26, 0.18) },
			Vector = { fam = "Smg", T = 39/30, mag = V(0, -0.78, -0.77), pull = V(-0.24, 0.38, -1.51), back = 0.35, hold = OWN.Vector, move = V(-0.10, 0.18, -0.05), out = V(0, -0.08, 0.04) },
			Uzi = { fam = "Smg", T = 39/30, mag = V(0, -0.52, 0.10), pull = V(-0.12, 0.78, -0.49), back = 0.39, hold = OWN.Uzi, move = V(-0.60, 0.06, 0), out = V(0, -0.20, 0.04) },
			AWM = { fam = "Sniper", T = 69/30, mag = V(0, -0.22, -0.82), knob = V(0.36, 0.44, -0.12), lift = 55, back = 0.48, elbow = V(0.4, 0, -0.8) },
			SVD = { fam = "Sniper", T = 66/30, mag = V(0, -0.36, -1.14), knob = V(0.32, 0.46, -0.57), lift = 0, back = 0.495, elbow = V(1.6, 0.6, 0) },
			Barrett = { fam = "Sniper", T = 102/30, mag = V(0, -0.40, -0.98), knob = V(0.34, 0.65, -0.61), lift = 0, back = 0.504, elbow = V(1.6, 0.6, 0) },
			M249 = { fam = "Lmg", T = 126/30, mag = V(-0.14, -0.36, -0.68), knob = V(0.32, 0.66, -0.28), lift = 0, back = 0.72, cover = 0.18, move = V(-0.9, 0, -0.05), elbow = V(0.4, -0.6, -0.8) },
		}
		local function clamp(x) return math.clamp(x, 0, 1) end
		local function ramp(t, a, b) return ease((t - a)/(b - a)) end
		local mag, drop, belt = curve { {0,0}, {0.03,0}, {0.15,1}, {0.735,1}, {0.83,0}, {1,0} }, curve { {0,0}, {0.20,0}, {0.245,0.7}, {0.30,1}, {0.62,1}, {0.68,0.45}, {0.71,0}, {1,0} }, curve { {0,0}, {0.25,0}, {0.41,1}, {0.46,1}, {0.62,0}, {1,0} }
		local box = curve { {0,0}, {0.13,0}, {0.185,1}, {0.722,1}, {0.752,0}, {1,0} }
		local up, tilt = curve { {0,0}, {0.10,0.18}, {0.19,0.18}, {0.24,0.13}, {0.42,0.17}, {0.66,0.16}, {0.71,0.24}, {0.76,0.17}, {0.86,0.17}, {0.89,0.13}, {1,0} }, curve { {0,0}, {0.10,1}, {0.84,1}, {1,0} }
		local function open(s) return ramp(s, 0.085, 0.135)*(1 - ramp(s, 0.762, 0.785)) end      -- the cover of the M249, as GunParts moves it
		local function onCover(s) return ramp(s, 0.03, 0.08)*(1 - ramp(s, 0.137, 0.17)) + ramp(s, 0.725, 0.758)*(1 - ramp(s, 0.788, 0.83)) end
		-- the right hand goes from the grip to the bolt, on the side of the wall, and the gun stays where it is: the pose Handle
		local function onBolt(p, gun, g, k, lifted, back, f)
			if k <= 0.001 then p.Handle = CFrame.identity return p end
			local a, x, y = rad(g.lift*lifted), g.knob.X, g.knob.Y - 0.54
			local knob = gun * (if g.lift > 0 then V(x*cos(a) - y*sin(a), 0.54 + x*sin(a) + y*cos(a), g.knob.Z + g.back*back) else g.knob + V(0, 0, g.back*back))
			local chest, wrist, from, to, fore = chestOf(p), knob, V(f.ex, f.ey, f.ez), g.elbow or V(1, -0.5, 0.1), nil
			for _ = 1, 6 do
				local _, _, seen = solveArm(chest, 1, wrist, to)
				fore = seen
				wrist = knob - fore.UpVector * -0.28
			end
			local grip, there = gun * PALM * GRIP:Inverse(), fore.Rotation + (wrist - (fore.Rotation * WRIST_R.Position))
			local hand = grip:Lerp(there, k) + V(0, 0.16*sin(math.pi*k), 0)      -- over the stock
			p.RightUpperArm, p.RightLowerArm, fore = solveArm(chest, 1, (hand * WRIST_R).Position, from:Lerp(to, k))
			p.RightHand = fore:Inverse() * hand.Rotation
			p.Handle = (hand * GRIP):Inverse() * gun * PALM
			return p
		end
		local function body(f, k, arms) return pronePose { up = 0, breath = f.cx, slide = -f.back, turn = f.turn, look = -1 - 8*k, face = 5*k, legL = 0.05, legR = 0.16, arms = arms } end
		for name, g in LOADS do
			local f = FLATS[g.fam]
			add(name .. "ProneLowReload", g.T, function(t)
				local s = t/g.T
				local k, out, take = clamp(tilt(s)), clamp(drop(s)), clamp((if g.cover then box else mag)(s))
				local move = (g.move or V(0, 0, 0)) * (ramp(s, 0.02, 0.14)*(1 - ramp(s, 0.74, 0.90)))
				local there, pulled = ramp(s, 0.765, 0.84)*(1 - ramp(s, 0.935, 1)), ramp(s, 0.86, 0.885)*(1 - ramp(s, 0.90, 0.925))
				local bolt = if g.knob then there else 0      -- a little lower and further out for the right arm
				local gun = at(f.x + move.X, f.y + up(s) + move.Y - 0.14*bolt, f.z - 0.18*k - 0.05*bolt + move.Z, f.yaw, f.pitch, f.roll + 16*k)
				local left = gun * ((g.hold or HOLDS[g.fam]) + V(0, 0, (if g.hold then 0.4 else 1)*f.slide))
				left = left:Lerp((gun * (g.mag + (g.out or OUT)*out)):Lerp(POUCH, clamp(belt(s))), take)
				if g.pull then
					left = left:Lerp(gun * (g.pull + V(0, 0, g.back*(if s > 0.90 then 1 else pulled))), clamp(ramp(s, 0.75, 0.84)*(1 - ramp(s, 0.885, 1))))
				elseif g.cover then
					local a = rad(math.min(65*open(s), 34))
					left = left:Lerp(gun * V(-0.16, 0.912 + 0.22*cos(a) + 1.25*sin(a), -1.152 + g.cover + 1.25*cos(a) - 0.22*sin(a)), onCover(s))
				end
				local p = body(f, k, proneGun(gun * PALM, function() return left end, V(f.ex, f.ey, f.ez), V(f.lx, f.ly, f.lz):Lerp(V(-0.8, -1, 0.5), take):Lerp(V(-1.2, -0.2, -0.6), if g.cover then onCover(s) else 0)))
				return if g.knob then onBolt(p, gun, g, there, ramp(s, 0.84, 0.86)*(1 - ramp(s, 0.92, 0.94)), pulled, f) else p
			end, { loop = false, fps = 30, prio = A.Action4, upper = true, marks = { { 0.20*g.T, "MagOut" }, { 0.71*g.T, "MagIn" }, { 0.85*g.T, "Bolt" } } })
		end
		-- the pump gun: shells pushed up from below, then racked. The double barrel is lifted before the chin, so that its barrels can fold down to the ground
		for name, load in FLATLOAD do
			local f = FLATS.Shotgun
			add(name .. "ProneLowReload", 60/30, function(t)
				local v, hand, moved = load(t)
				local k = ease(math.min(t/0.18, (2 - t)/0.18))
				local fold = if name == "Break" then moved else 0
				if name == "Break" then v.hy = 0.42 + 0.5*(v.hy - 0.8) end      -- close over the breech, that is under the chin
				local gun = if name == "Break" then at(f.x - 0.44*fold, f.y + 0.10*k + 0.37*fold, f.z - 0.19*fold, f.yaw - 4*fold, f.pitch + 20*fold, f.roll - 9*fold)
					else at(f.x, f.y + (0.20 + 0.03*(v.push or 0))*k, f.z - 0.14*k, f.yaw, f.pitch, f.roll + 10*k)
				local from = gun * (HOLDS.Shotgun + V(0, 0, f.slide))
				return body(f, k, proneGun(gun, function(at) return from:Lerp(hand(at, POUCH), ease(math.min(t/0.12, (2 - t)/0.20))) end, V(f.ex, f.ey, f.ez), V(f.lx, f.ly, f.lz)))
			end, { loop = false, fps = 30, prio = A.Action4, upper = true, marks = if name == "Pump" then { { 0.20, "Shell" }, { 0.50, "Shell" }, { 0.80, "Shell" }, { 1.10, "Shell" }, { 1.40, "Shell" }, { 1.70, "Pump" } } else { { 0.1333, "Open" }, { 0.40, "Hulls" }, { 0.90, "Shell" }, { 1.2333, "Shell" }, { 1.7333, "Shut" } } })
		end
	end
	-- LYING FLAT END
	-- from the game's own hold down to this one and back, joint by joint as the game fades one clip into another
	local idle, low
	for _, c in clips do if c.name == "RifleIdle" then idle = c.fn end end
	low = still("Rifle", N.Rifle)
	add("RifleLowDemo", 4, function(t)
		local k = ease((t - 0.9)/0.25) * (1 - ease((t - 2.9)/0.3))
		local a, b = idle(t), low(t)
		for n, cf in b do b[n] = (a[n] or CFrame.identity):Lerp(cf, k) end
		return b
	end, { fps = 30 })
end)()
for _, c in LOWS do if c.name:match("^%u%l+Low$") and c.name ~= "UziLow" and c.name ~= "VectorLow" or c.name:match("LowWalk$") or c.name:match("LowCrouch$")
	or c.name:match("^%u%l+ProneLow$") or c.name:match("CrawlLow$") or c.name:match("CrawlAhead$") or c.name:match("ProneLowReload$") then table.insert(clips, c) end end
-- WALL HOLD END

---------------------------------------------------------------- bake
local TREE = { "LowerTorso", { "UpperTorso", { "Head" }, { "LeftUpperArm", { "LeftLowerArm", { "LeftHand" } } }, { "RightUpperArm", { "RightLowerArm", { "RightHand", { "Handle", { "HandleA" }, { "HandleB" } } } } } },
	{ "LeftUpperLeg", { "LeftLowerLeg", { "LeftFoot" } } }, { "RightUpperLeg", { "RightLowerLeg", { "RightFoot" } } } }
local function addPose(node, transforms, parent, legs, upper)
	if not transforms[node[1]] then return end      -- Handle: only clips that move the weapon in the hand
	local p = Instance.new("Pose")
	p.Name, p.CFrame, p.Weight, p.EasingStyle = node[1], transforms[node[1]], 1, Enum.PoseEasingStyle.Linear
	-- legs-only clips leave the upper body to the gun pose below them
	local lower = node[1]:find("Leg") or node[1]:find("Foot") or node[1] == "LowerTorso"
	if legs and not lower or upper and lower then p.Weight, p.CFrame = 0, CFrame.identity end
	for i = 2, #node do addPose(node[i], transforms, p, legs, upper) end
	p.Parent = parent
end
local report = {}
-- Fingerprint of a clip's poses. A clip whose fingerprint no longer matches was edited by hand and is kept.
local function fingerprint(seq)
	local sum, n = 0, 0
	for _, k in seq:GetKeyframes() do
		n += 1
		for _, p in k:GetDescendants() do if p:IsA("Pose") then
			local x, y, z = p.CFrame:ToOrientation()
			sum += (math.abs(x) + 2*math.abs(y) + 3*math.abs(z) + p.CFrame.Position.Magnitude) * (1 + k.Time) * (1 + #p.Name)
		end end
	end
	return string.format("%d/%.1f", n, sum)
end
local function edited(clip)
	local was = clip:GetAttribute("Fingerprint")
	return not clip:GetAttribute("MovementStudy") or (was ~= nil and was ~= fingerprint(clip))
end
local function bake(c)
	local seq = Instance.new("KeyframeSequence")
	seq.Name, seq.Loop, seq.Priority, seq.AuthoredHipHeight = c.name, c.loop == true, c.prio, 2
	seq:SetAttribute("MovementStudy", true)
	if c.speed then seq:SetAttribute("AuthoredSpeed", c.speed) end
	local trav = c.travel and curve(c.travel)
	if trav then
		-- how far the character should move while the clip plays: TravelDistance studs * Travel(time / length)
		local D, pts = trav(c.T), {}
		for i = 0, 19 do pts[i+1] = NumberSequenceKeypoint.new(i/19, trav(c.T*i/19)/D) end
		seq:SetAttribute("TravelDistance", D) seq:SetAttribute("Travel", NumberSequence.new(pts))
	end
	local FPS = c.fps or FPS      -- a slow breath needs fewer keys than a blow
	local frames = math.round(c.T * FPS)
	local low, lowAt, turnMax, turnAt, prev = math.huge, "", 0, "", nil
	local hips = {}
	local tip, tipAt, wrist, wristAt, miss = math.huge, 0, 0, 0, 0
	for i = 0, frames do
		local t = c.T * i / frames
		local kf = Instance.new("Keyframe") kf.Time = t
		for _, m in c.marks or {} do if math.round(m[1] * FPS) == i then
			local k = Instance.new("KeyframeMarker") k.Name, k.Value, k.Parent = m[2], m[3] or "", kf kf.Name = m[2] .. (m[3] or "") end end
		local tf = c.fn((c.loop and i == frames) and 0 or t)
		local y, who = lowest(tf)
		table.insert(hips, string.format("%.1f", 2 + tf.LowerTorso.Y))
		if y < low then low, lowAt = y, string.format("%s at %.2f", who, t) end
		if c.name:find("Sword") then
			local ty = (world(tf).RightHand * GRIP * (tf.Handle or CFrame.identity) * (BLADE * TIP)).Y
			local bend = math.deg(math.acos(math.clamp(tf.RightHand.UpVector.Y, -1, 1)))   -- without the forearm's roll
			if ty < tip then tip, tipAt = ty, t end
			if bend > wrist then wrist, wristAt = bend, t end
			miss = math.max(miss, sword.miss)
		elseif c.pts then
			for _, q in c.pts do local ty = (world(tf).RightHand * GRIP * (tf.Handle or CFrame.identity) * CFrame.fromMatrix(Vector3.zero, Vector3.xAxis, BLADE.Unit) * q).Y if ty < tip then tip, tipAt = ty, t end end
			local bend = math.deg(math.acos(math.clamp(tf.RightHand.UpVector.Y, -1, 1)))
			if bend > wrist then wrist, wristAt = bend, t end
		elseif c.point then      -- pointing forward
			local ty = (world(tf).RightHand * GRIP * (BLADE * c.point)).Y
			if ty < tip then tip, tipAt = ty, t end
		elseif c.claw then      -- held in the reverse grip, straight out of the bottom of the fist
			local ty = (world(tf).RightHand * GRIP * V(0, -c.claw, 0)).Y
			if ty < tip then tip, tipAt = ty, t end
		elseif tf.Handle then
			local ty = (world(tf).RightHand * GRIP * CFrame.new(0, 0.6, 0) * tf.Handle * CFrame.new(0, -0.6, 0) * KNIFE_TIP).Y
			if ty < tip then tip, tipAt = ty, t end
		end
		if prev then for n, cf in tf do local _, a = (prev[n].Rotation:Inverse() * cf.Rotation):ToAxisAngle() a = math.deg(math.abs(a))
			if a > turnMax then turnMax, turnAt = a, string.format("%s at %.2f", n, t) end end end
		prev = tf
		local root = Instance.new("Pose") root.Name, root.Weight, root.Parent = "HumanoidRootPart", 0, kf
		addPose(TREE, tf, root, c.legs, c.upper)
		kf.Parent = seq
	end
	table.insert(report, string.format("%-8s %.2fs %3d keys | lowest point %+.2f (%s) | fastest joint %.0f deg/frame (%s)", c.name, c.T, frames + 1, low, lowAt, turnMax, turnAt) .. (c.travel and "\n   hips " .. table.concat(hips, " ") or ""))
	if c.pts then table.insert(report, string.format("   weapon lowest %.2f at %.2f | wrist bends %.0f deg at %.2f | right hand misses by %.2f, left by %.2f | leg stretch %+.2f", tip, tipAt, wrist, wristAt, heft.miss, heft.left, stats.overreach)) end
	if c.claw or c.point or c.name:find("Karambit") then table.insert(report, string.format("   knife tip lowest %.2f at %.2f", tip, tipAt)) end
	if c.name:find("Sword") then table.insert(report, string.format("   blade tip lowest %.2f at %.2f | wrist bends %.0f deg at %.2f | grip misses its place by %.2f", tip, tipAt, wrist, wristAt, miss)) end
	if c.name == "SwordGuard" then seq:SetAttribute("SpinAxis", SPIN.axis) seq:SetAttribute("SpinTime", SPIN.turn) end      -- the game turns the real sword by these
	seq:SetAttribute("Fingerprint", fingerprint(seq))
	return seq
end

-- The Clip Editor moves only what is in a clip, and a gun's loose parts are moved by GunParts, which runs in the game. So the clip that a
-- figure on the floor keeps gets them as poses too: barrels, lever, pump, slide, hammer, trigger, cylinder, and the magazine while the left hand
-- has it. Only that copy: the game's clips stay without them. Fresh shells and flying hulls are made while the game runs; an editor can not show them.
local gunData, GunParts
local function gunPoses(seq, rig)
	local gun = rig:FindFirstChild("Gun")
	local held = gun and gun:FindFirstChildOfClass("Model")
	local handle = held and gun:FindFirstChild("Handle")
	if not handle then return end
	if not GunParts then      -- Studio keeps the first version of a module it was asked for; a copy is always the newest
		local home = game.ReplicatedStorage.Saltline
		local a, b = home.WeaponPack:Clone(), home.GunParts:Clone()
		a.Parent, b.Parent = home, home
		gunData, GunParts = require(a), require(b)
		local function newer(old, fresh) for k, v in fresh do if type(v) == "table" and type(old[k]) == "table" then newer(old[k], v) elseif type(v) == "number" then old[k] = v end end end
		newer(require(home.WeaponPack).Data.Guns, gunData.Data.Guns)
		a:Destroy() b:Destroy()
	end
	for _, w in gun:GetDescendants() do      -- joints a clip can turn
		if w:IsA("Weld") and (w.Part0 == handle or w.Part0 == held.PrimaryPart) then
			local m = Instance.new("Motor6D")
			m.Name, m.Part0, m.Part1, m.C0, m.C1 = w.Name, w.Part0, w.Part1, w.C0, w.C1
			local at = w.Parent w:Destroy() m.Parent = at
		end
	end
	local body = held.PrimaryPart
	local test = held:Clone()
	local rest, name, before = {}, seq.Name, {}
	for _, j in body:GetChildren() do if j:IsA("Motor6D") then rest[j.Name] = j end end
	for _, x in workspace:GetChildren() do before[x] = true end
	local function step(a, joint, b, turn) return rig[a][joint .. "RigAttachment"].CFrame * turn * rig[b][joint .. "RigAttachment"].CFrame:Inverse() end
	local function hand(P, side)
		return step("UpperTorso", side .. "Shoulder", side .. "UpperArm", P[side .. "UpperArm"]) * step(side .. "UpperArm", side .. "Elbow", side .. "LowerArm", P[side .. "LowerArm"]) * step(side .. "LowerArm", side .. "Wrist", side .. "Hand", P[side .. "Hand"])
	end
	local keys, taken = seq:GetKeyframes(), nil
	table.sort(keys, function(a, b) return a.Time < b.Time end)
	local long = keys[#keys].Time
	-- a move of the arms gets the legs it is played over (the figure's "Under" clip), or it would stand stiff, even lying down
	local under = game.ReplicatedStorage[LIVE]:FindFirstChild(rig:GetAttribute("Under") or "")
	local below = if under and under.Name ~= name then under:GetKeyframes() else {}
	for _, k in keys do
		local near
		for _, u in below do if not near or math.abs(u.Time - k.Time) < math.abs(near.Time - k.Time) then near = u end end
		local legs = {}
		if near then for _, p in near:GetDescendants() do if p:IsA("Pose") and p.Weight > 0 then legs[p.Name] = p.CFrame end end end
		for _, p in k:GetDescendants() do if p:IsA("Pose") and p.Weight == 0 and legs[p.Name] then p.CFrame, p.Weight = legs[p.Name], 1 end end
	end
	for _, k in keys do
		local t, P, right = k.Time, {}, nil
		for _, p in k:GetDescendants() do if p:IsA("Pose") then P[p.Name] = p.CFrame if p.Name == "RightHand" then right = p end end end
		GunParts.pose(test, { since = if name:find("Fire") then t else nil, count = if name:find("Fire") then 1 else nil, load = if name:find("Reload") then t/long else nil, drawn = if name:find("Draw") then t else nil, prone = name:find("Prone") ~= nil or name:find("Crawl") ~= nil })
		local function add(n, cf, parent) local p = Instance.new("Pose") p.Name, p.CFrame, p.Weight, p.EasingStyle, p.Parent = n, cf, 1, Enum.PoseEasingStyle.Linear, parent return p end
		local onBody = add(body.Name, CFrame.identity, right:FindFirstChild("Handle") or add("Handle", CFrame.identity, right))
		for n, j in rest do
			local now = test.PrimaryPart:FindFirstChild(n)
			local turn = if now then j.C0:Inverse() * now.C0 * now.C1:Inverse() * j.C1 else CFrame.identity
			if j.Part1.Name == "Mag" and name:find("Reload") and t/long >= 0.199 and t/long < 0.711 then      -- the times of Show and of the game
				local grip, weapon = rig.RightHand.RightGrip, handle.Weapon
				local inHand = hand(P, "Left"):Inverse() * hand(P, "Right") * grip.C0 * grip.C1:Inverse() * weapon.C0 * weapon.C1:Inverse()      -- the gun, as the left hand sees it
				taken = taken or inHand * j.C0 * j.C1:Inverse()
				turn = j.C0:Inverse() * inHand:Inverse() * taken * j.C1
			end
			add(j.Part1.Name, turn, onBody)
		end
	end
	test:Destroy()
	for _, x in workspace:GetChildren() do if not before[x] and (x.Name == "Hull" or x.Name == "Shell") then x:Destroy() end end
	seq:SetAttribute("Fingerprint", fingerprint(seq))
end

local saves = game.ServerStorage:FindFirstChild("RBX_ANIMSAVES")
if not saves then saves = Instance.new("Model") saves.Name, saves.Parent = "RBX_ANIMSAVES", game.ServerStorage end
local live = game.ReplicatedStorage:FindFirstChild(LIVE)
if not live then live = Instance.new("Folder") live.Name, live.Parent = LIVE, game.ReplicatedStorage end
for _, v in saves:GetChildren() do if v:IsA("ObjectValue") and v:GetAttribute("MovementStudy") and not (v.Value and v.Value:IsDescendantOf(game)) then v:Destroy() end end   -- rigs of a rebuilt room
for _, c in clips do
	if c.name:find("Dash") then continue end -- the dash was taken out of the game
	if ONLY and not ONLY[c.name] then continue end
	local rig = ROOM:FindFirstChild("Rig_" .. c.name)
	local mine
	if rig then for _, v in saves:GetChildren() do if v:IsA("ObjectValue") and v.Value == rig then mine = v end end end
	if rig and not mine then
		mine = Instance.new("ObjectValue") mine.Name, mine.Value, mine.Parent = rig.Name, rig, saves
		mine:SetAttribute("MovementStudy", true)
		local back = Instance.new("ObjectValue") back.Name, back.Value, back.Parent = "AnimSaves", mine, rig
	end
	gap, heft.miss, heft.left = 0, 0, 0
	stats.overreach, reach, sword.tip, sword.wrist = -math.huge, -math.huge, math.huge, 0
	local seq = bake(c)
	local full = seq
	if c.show and mine then   -- the rig gets the whole body, the game gets only the legs
		local whole = table.clone(c) whole.fn, whole.legs, whole.upper = c.show, nil, nil
		local n = #report full = bake(whole) while #report > n do table.remove(report) end
	end
	if c.name:find("Gun") or c.name:find("Pistol") or c.name:find("Prone") or c.upper then table.insert(report, string.format("   leg stretch %+.2f (over 0 = too far) | left palm at most %.2f from its hold", stats.overreach, gap)) end
	if c.name:find("Sword") then table.insert(report, string.format("   leg stretch %+.2f (over 0 = too far)", stats.overreach)) end
	if mine and not (EVEN_OPEN and EVEN_OPEN[c.name]) and #rig.Humanoid.Animator:GetPlayingAnimationTracks() > 0 then   -- open in the Clip Editor
		table.insert(report, "   rig is open in the Clip Editor: left its clip alone, updated only ReplicatedStorage." .. LIVE)
		mine = nil
	end
	for _, where in if FLOOR_ONLY then { mine } elseif mine then { mine, live } else { live } do
		local old = where:FindFirstChild(c.name)
		if old and edited(old) then table.insert(report, "kept your edited " .. c.name .. " in " .. where:GetFullName()) continue end
		local new = (if where == live then seq else full):Clone()
		if old then new:SetAttribute("AssetId", old:GetAttribute("AssetId")) old:Destroy() end
		if where == mine then gunPoses(new, rig) end
		new.Parent = where
	end
end
game:GetService("ChangeHistoryService"):SetWaypoint("Build animations")
return table.concat(report, "\n")
