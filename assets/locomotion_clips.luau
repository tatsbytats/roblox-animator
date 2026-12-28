-- R15 movement set, authored pose-to-pose and baked to KeyframeSequences.
-- Run in Studio's Command Bar (or execute_luau, Edit). Saves onto Workspace.Rig, so the clips
-- open in the Animation Editor. Re-running replaces only clips this script made (attribute
-- "MovementStudy"); it stops if another clip already uses one of its names.
--
-- Units: studs, seconds, degrees. f = forward, y = height above ground.
-- Signs: hip +X forward | knee -X bends | elbow +X bends | spine -X leans forward
--        yaw - = left side forward | roll - = right side drops | foot pitch + = toe up
local RIG_NAME, FPS = "Rig", 60            -- any R15 rig in Workspace with this name
local LIVE = "MovementClips"               -- folder in ReplicatedStorage read by player_movement.client.luau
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
		local function arm(q, side)                                     -- shoulder, elbow, wrist: each later
			local x = armX(q)
			return { x, side * math.max(x, 0) * g.armIn, side*g.armOut }, elbow(q - 0.05), (g.wrist or 12)*sin(2*pi*(q - 0.12))
		end
		if g.arms then arm = g.arms end
		local LA, LE, LW = arm(beat + 0.5 - 0.03, -1)
		local RA, RE, RW = arm(beat - 0.03, 1)
		return pose {
			dy = dy(p), dx = -g.sway * sin(2*pi*(p + 0.02)), df = g.df or 0,
			pelvis = { g.lean[1] + g.pitchBob * cos(4*pi*(p - 0.1)), yaw, roll },
			chest = { g.lean[2] - g.pitchBob * cos(4*pi*(p - 0.16)), chestYaw, -roll*1.3 }, chestY = (dy(p) - g.bobMid) * 0.12,
			head = { g.lean[3] - (bounce - g.bobMid)*14, -(yaw + chestYaw)*0.9, roll*0.3 },
			LA = LA, LE = LE, LW = LW, RA = RA, RE = RE, RW = RW,
			L = foot(p, -1), R = foot(p + 0.5, 1),
		}
	end
end

local walk = { T = 0.76, duty = 0.54, speed = 6, f0 = 1.02, width = 0.47, toeOut = 5,
	stancePitch = { {0, 22}, {0.09, 0}, {0.30, 0}, {0.54, -48} },
	--        phase  f     y     pitch
	swing = { {0.66, -0.75, 0.74, -48}, {0.78, 0.10, 0.56, -10}, {0.90, 0.92, 0.50, 16} },
	bob = { {0.0, -0.20}, {0.09, -0.27}, {0.29, -0.08}, {0.42, -0.13} }, bobMid = -0.17,
	arm = { {0.02, 32}, {0.27, 2}, {0.52, -34}, {0.77, -4} }, elbow = { {0.02, 40}, {0.5, 12} },
	armIn = 0.5, armOut = 5, hipYaw = 8, chestYaw = 7, hipRoll = 4, sway = 0.10, lean = { -3, -2, 4 }, pitchBob = 1.2 }

local runClassic = { T = 0.60, duty = 0.22, speed = 16, f0 = 0.80, width = 0.45, toeOut = 2,
	stancePitch = { {0, 8}, {0.04, 0}, {0.10, 0}, {0.22, -55} },
	swing = { {0.33, -1.16, 1.12, -92}, {0.48, -0.42, 1.30, -70}, {0.63, 0.62, 1.30, -24}, {0.80, 1.06, 0.92, 2}, {0.91, 0.98, 0.52, 10} },
	bob = { {0.0, -0.20}, {0.09, -0.34}, {0.23, -0.12}, {0.35, 0.06} }, bobMid = -0.13,
	arm = { {0.02, 58}, {0.25, 0}, {0.50, -62}, {0.75, -8} }, elbow = { {0.02, 108}, {0.5, 72} },
	armIn = 0.55, armOut = 9, hipYaw = 11, chestYaw = 13, hipRoll = 5, sway = 0.06, lean = { -13, -11, 19 }, pitchBob = 2.5 }

-- Anime ninja sprint: deep lean, toes only, long drive, arms streaming behind like ribbons.
local runNinja = { T = 0.56, duty = 0.24, speed = 16, f0 = 0.52, width = 0.40, toeOut = 0,
	stancePitch = { {0, -10}, {0.06, -4}, {0.12, -14}, {0.24, -62} },
	swing = { {0.35, -1.08, 0.98, -96}, {0.47, -0.62, 1.08, -84}, {0.58, 0.12, 1.14, -56}, {0.70, 0.92, 1.36, -30}, {0.82, 1.20, 1.08, -4}, {0.92, 0.90, 0.58, -4} },
	bob = { {0.0, -0.26}, {0.08, -0.38}, {0.24, -0.17}, {0.36, 0.02} }, bobMid = -0.19,
	hipYaw = 11, chestYaw = 5, hipRoll = 5, sway = 0.05, df = -0.12, lean = { -20, -24, 37 }, pitchBob = 2.5,
	-- Arms are dragged by the body: small flutter, each joint later than the last.
	arms = function(q, side)
		local function flutter(lag) return sin(4*pi*(q - lag)) end
		return { -41 + 5*flutter(0.10) + 4*cos(2*pi*q), side*-8, side*(17 + 3*flutter(0.16)) }, 9 + 5*flutter(0.22), -8 + 11*flutter(0.30)
	end }

-- Shonen power sprint: heavy shoulders, fists pumping chin to hip, wide stance, knees punching forward.
-- Hips stay square and wrists stay locked: sway and loose hands are what make a run look soft.
local runPower = { T = 0.56, duty = 0.24, speed = 16, f0 = 0.57, width = 0.52, toeOut = 4,
	stancePitch = { {0, -6}, {0.05, 0}, {0.11, -6}, {0.24, -60} },
	swing = { {0.35, -1.04, 0.96, -90}, {0.47, -0.62, 1.10, -78}, {0.58, 0.12, 1.18, -48}, {0.70, 0.94, 1.40, -22}, {0.82, 1.20, 1.10, 2}, {0.92, 0.92, 0.58, 0} },
	bob = { {0.0, -0.26}, {0.08, -0.42}, {0.24, -0.16}, {0.36, 0.03} }, bobMid = -0.20,
	arm = { {0.00, 82}, {0.10, 74}, {0.27, 0}, {0.48, -66}, {0.58, -60}, {0.76, 6} }, elbow = { {0.02, 112}, {0.28, 88}, {0.52, 80}, {0.78, 100} }, wrist = 3,
	armIn = 0.28, armOut = 8, hipYaw = 7, chestYaw = 17, hipRoll = 2, sway = 0.02, df = -0.08, lean = { -14, -15, 21 }, pitchBob = 3.5 }

-- Built from a reference sprint: same open scissor stride and loose elbow timing (closed in
-- front, open behind). Pushed further: feet locked to the floor, real lean, a clear hang in flight.
local runScissor = { T = 0.60, duty = 0.24, speed = 16, f0 = 1.00, width = 0.52, toeOut = 3,
	stancePitch = { {0, 14}, {0.05, 0}, {0.11, -4}, {0.24, -60} },
	swing = { {0.33, -1.30, 0.94, -84}, {0.43, -1.36, 1.22, -90}, {0.53, -0.84, 1.24, -84}, {0.62, -0.14, 1.08, -56}, {0.71, 0.54, 1.18, -26}, {0.80, 1.00, 0.98, 4}, {0.90, 1.05, 0.66, 14} },
	bob = { {0.0, -0.30}, {0.09, -0.42}, {0.24, -0.14}, {0.37, 0.08} }, bobMid = -0.19,
	arm = { {0.00, 50}, {0.10, 42}, {0.30, -18}, {0.48, -62}, {0.57, -58}, {0.78, -2} },
	elbow = { {0.02, 100}, {0.14, 104}, {0.34, 74}, {0.52, 42}, {0.66, 60}, {0.84, 90} }, wrist = 4,
	armIn = 0.6, armOut = 7, hipYaw = 9, chestYaw = 14, hipRoll = 2, sway = 0.02, df = 0, lean = { -10, -8, 12 }, pitchBob = 3 }

-- Aggressive charge: the scissor run leaned in, faster, long back leg, low knees, arms on the legs' beat.
local run = { T = 12/30, duty = 0.24, speed = 22, lead = 0.21, f0 = 0.67, width = 0.52, toeOut = 3,
	stancePitch = { {0, 6}, {0.04, 0}, {0.11, -6}, {0.24, -62} },
	swing = { {0.32, -1.55, 1.12, -80}, {0.39, -1.655, 1.42, -92}, {0.47, -1.20, 1.34, -98}, {0.54, -0.70, 1.04, -84}, {0.62, -0.14, 0.76, -52}, {0.70, 0.32, 0.72, -24}, {0.79, 0.68, 0.70, -6}, {0.89, 0.76, 0.48, 4} },
	bob = { {0.0, -0.32}, {0.09, -0.47}, {0.23, -0.12}, {0.36, 0.10} }, bobMid = -0.20,
	arm = { {0.00, 68}, {0.10, 60}, {0.29, -10}, {0.48, -64}, {0.57, -60}, {0.78, 4} },
	elbow = { {0.02, 108}, {0.14, 110}, {0.34, 86}, {0.52, 66}, {0.66, 76}, {0.84, 98} }, wrist = 3,
	armIn = 0.45, armOut = 8, hipYaw = 9, chestYaw = 17, hipRoll = 2, sway = 0.02, df = -0.05, lean = { -16, -14, 21 }, pitchBob = 4 }

---------------------------------------------------------------- idle / air clips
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

-- Builds a clip from per-channel keys, so each body part keeps its own timing (overlap).
local function keyed(ch, period)
	local c = {}
	for name, keys in ch do c[name] = curve(keys, period) end
	return function(t)
		local function g(n, default) return c[n] and c[n](t) or default or 0 end
		local function foot(s, side) return { x = g(s.."x", side*0.5), f = g(s.."f"), y = g(s.."y"), pitch = g(s.."p"), yaw = g(s.."yaw") } end
		return pose {
			dy = g"dy", dx = g"dx", df = g"df",
			pelvis = { g"px", g"py", g"pz" }, chest = { g"cx", g"cy", g"cz" }, chestY = g"chestY", head = { g"hx", g"hy", g"hz" },
			LA = { g"LAx", g"LAy", g"LAz" }, RA = { g"RAx", g"RAy", g"RAz" }, LE = g"LE", RE = g"RE", LW = g"LW", RW = g"RW",
			L = foot("L", -1), R = foot("R", 1),
		}
	end
end
-- Fall pose at t = 0; Jump ends on it and Land starts from it, so the three clips connect.
local FALL_T = 0.8
local function osc(mid, amp, phase, harmonics)
	local keys = {}
	for i = 0, 15 do keys[i+1] = { FALL_T*i/16, mid + amp*sin(2*pi*((harmonics or 1)*i/16 - phase)) } end
	return keys
end
local fallCh = {
	px = osc(-6, 1.5, 0), py = osc(-5, 2, 0.1), cx = osc(-4, 2.5, 0.12), cy = osc(6, 2, 0.2), hx = osc(-10, 2, 0.3), hy = osc(0, 2, 0.3),
	LAx = osc(20, 9, 0.10), LAy = osc(-10, 0, 0), LAz = osc(-88, 9, 0.2), LE = osc(34, 9, 0.32), LW = osc(0, 12, 0.45),
	RAx = osc(12, 9, 0.60), RAy = osc(10, 0, 0), RAz = osc(94, 9, 0.7), RE = osc(28, 9, 0.82), RW = osc(0, 12, 0.95),
	Lf = osc(0.62, 0.07, 0), Ly = osc(0.98, 0.05, 0.1), Lp = osc(-14, 5, 0.25), Lx = osc(-0.52, 0, 0),
	Rf = osc(-0.52, 0.07, 0.5), Ry = osc(0.66, 0.05, 0.6), Rp = osc(-44, 5, 0.75), Rx = osc(0.52, 0, 0),
}
local function withFall(ch, at)   -- pins every channel to the fall pose at time `at`
	for name, keys in fallCh do
		ch[name] = ch[name] or {}
		table.insert(ch[name], at == 0 and 1 or #ch[name] + 1, { at, curve(keys, FALL_T)(0) })
	end
	return ch
end
local JUMP_T, LAND_T = 0.46, 0.70
local jumpCh = withFall({
	--    start        anticipation   launch stretch   tuck
	dy = { {0,-0.16}, {0.05,-0.52}, {0.14, 0.12}, {0.30, 0.04}, {JUMP_T, 0} },
	px = { {0,-6}, {0.05,-20}, {0.14,-2}, {0.30,-9} }, cx = { {0,-4}, {0.055,-15}, {0.16, 9}, {0.33,-7} },
	chestY = { {0,0}, {0.05,-0.06}, {0.14,0.08}, {JUMP_T,0} },
	hx = { {0,4}, {0.065,22}, {0.17,8}, {0.34,-4} }, hy = { {0,0} }, py = { {0,0} }, cy = { {0,0} },
	LAx = { {0,-15}, {0.055,-52}, {0.17,140}, {0.32,86} }, LAz = { {0,-8}, {0.055,-14}, {0.17,-16}, {0.32,-58} }, LAy = { {0,0} },
	RAx = { {0,-15}, {0.065,-58}, {0.185,152}, {0.34,80} }, RAz = { {0,8}, {0.065,14}, {0.185,16}, {0.34,64} }, RAy = { {0,0} },
	LE = { {0,35}, {0.07,62}, {0.21,14}, {0.36,40} }, RE = { {0,35}, {0.08,66}, {0.225,10}, {0.37,36} },
	LW = { {0,0}, {0.09,18}, {0.26,-22} }, RW = { {0,0}, {0.10,18}, {0.275,-22} },
	Lf = { {0,0.10}, {0.055,0.10}, {0.14,-0.10}, {0.31,0.70} }, Ly = { {0,0.25}, {0.055,0.25}, {0.14,0.45}, {0.31,1.14} }, Lp = { {0,0}, {0.055,0}, {0.14,-62}, {0.32,-24} },
	Rf = { {0,-0.10}, {0.055,-0.10}, {0.15,-0.28}, {0.33,-0.66} }, Ry = { {0,0.25}, {0.055,0.25}, {0.15,0.46}, {0.33,0.72} }, Rp = { {0,0}, {0.055,0}, {0.15,-66}, {0.34,-62} },
	Lx = { {0,-0.5} }, Rx = { {0,0.5} },
}, JUMP_T)
local landCh = withFall({
	--      contact        squash          hold           overshoot     settle
	dy = { {0,0}, {0.05,-0.12}, {0.13,-0.92}, {0.19,-0.88}, {0.40,-0.02}, {0.54,-0.15}, {LAND_T,-0.10} },
	dx = { {0,0}, {0.13,0.02}, {LAND_T,0.10} }, df = { {0,0}, {0.13,-0.12}, {0.40,0.03}, {LAND_T,0.02} },
	px = { {0.05,-8}, {0.14,-30}, {0.21,-28}, {0.42,1}, {0.56,-2} }, cx = { {0.05,-2}, {0.17,-20}, {0.24,-18}, {0.45,4}, {0.59,-4} },
	chestY = { {0,0}, {0.14,-0.10}, {0.42,0.04}, {LAND_T,0} }, hx = { {0.05,-6}, {0.12,2}, {0.24,26}, {0.48,-3}, {0.61,4} },
	LAx = { {0.05,26}, {0.17,34}, {0.26,20}, {0.48,-20} }, LAz = { {0.05,-92}, {0.17,-46}, {0.26,-38}, {0.48,-12} },
	RAx = { {0.05,18}, {0.19,-40}, {0.28,-36}, {0.50,6} }, RAz = { {0.05,98}, {0.19,44}, {0.28,36}, {0.50,13} },
	LE = { {0.05,26}, {0.20,64}, {0.30,58}, {0.52,12} }, RE = { {0.05,22}, {0.22,52}, {0.32,48}, {0.54,16} },
	LW = { {0.06,-14}, {0.22,20}, {0.40,-10} }, RW = { {0.06,-14}, {0.24,20}, {0.42,-10} },
	Lf = { {0.05,IDLE_L.f} }, Ly = { {0.05,0.25} }, Lp = { {0.05,0} }, Lx = { {0.05,IDLE_L.x} }, Lyaw = { {0,0}, {0.05,IDLE_L.yaw} },
	Rf = { {0.05,IDLE_R.f} }, Ry = { {0.05,0.25} }, Rp = { {0.05,0} }, Rx = { {0.05,IDLE_R.x} }, Ryaw = { {0,0}, {0.05,IDLE_R.yaw} },
}, 0)
local landRaw = keyed(landCh)
local function land(t)   -- last stretch eases exactly onto Idle's first frame
	local a, k = landRaw(t), math.clamp((t - 0.50) / (LAND_T - 0.50), 0, 1)
	k = k*k*(3 - 2*k)
	if k == 0 then return a end
	-- Both sides keep the same planted feet, so blend the body and let the legs follow in joint space.
	local b = idle(0)
	for n, cf in a do a[n] = cf:Lerp(b[n], k) end
	return a
end

local P = Enum.AnimationPriority
local clips = {
	{ name = "Idle", T = IDLE_T, loop = true, fn = idle, prio = P.Idle, names = {} },
	{ name = "Walk", T = walk.T, loop = true, fn = gait(walk), prio = P.Movement, speed = walk.speed,
		names = { [0] = "Contact_L", [0.09] = "Down_L", [0.27] = "Passing_L", [0.42] = "Up_L", [0.5] = "Contact_R", [0.59] = "Down_R", [0.77] = "Passing_R", [0.92] = "Up_R" }, steps = { L = 0, R = 0.5 } },
	{ name = "Run", fps = 30, T = run.T,   -- 30 fps = one key per Animation Editor frame, easy to edit by hand
		 loop = true, fn = gait(run), prio = P.Movement, speed = run.speed,
		names = { [0] = "Contact_L", [0.09] = "Down_L", [0.24] = "PushOff_L", [0.36] = "Flight_L", [0.5] = "Contact_R", [0.59] = "Down_R", [0.74] = "PushOff_R", [0.86] = "Flight_R" }, steps = { L = 0, R = 0.5 } },
	{ name = "RunScissor", T = runScissor.T, loop = true, fn = gait(runScissor), prio = P.Movement, speed = runScissor.speed, names = {}, steps = { L = 0, R = 0.5 } },
	{ name = "RunPower", T = runPower.T, loop = true, fn = gait(runPower), prio = P.Movement, speed = runPower.speed, names = {}, steps = { L = 0, R = 0.5 } },
	{ name = "RunNinja", T = runNinja.T, loop = true, fn = gait(runNinja), prio = P.Movement, speed = runNinja.speed, names = {}, steps = { L = 0, R = 0.5 } },
	{ name = "RunClassic", T = runClassic.T, loop = true, fn = gait(runClassic), prio = P.Movement, speed = runClassic.speed, names = {}, steps = { L = 0, R = 0.5 } },
	{ name = "Jump", T = JUMP_T, loop = false, fn = keyed(jumpCh), prio = P.Movement, names = { [0.05/JUMP_T] = "Anticipation", [0.14/JUMP_T] = "Launch", [0.31/JUMP_T] = "Tuck" } },
	{ name = "Fall", T = FALL_T, loop = true, fn = keyed(fallCh, FALL_T), prio = P.Movement, names = {} },
	{ name = "Land", T = LAND_T, loop = false, fn = land, prio = P.Action, names = { [0.05/LAND_T] = "Impact", [0.13/LAND_T] = "Squash", [0.40/LAND_T] = "Overshoot" }, steps = { Both = 0.05/LAND_T } },
}

---------------------------------------------------------------- bake
local TREE = { "LowerTorso", { "UpperTorso", { "Head" }, { "LeftUpperArm", { "LeftLowerArm", { "LeftHand" } } }, { "RightUpperArm", { "RightLowerArm", { "RightHand" } } } },
	{ "LeftUpperLeg", { "LeftLowerLeg", { "LeftFoot" } } }, { "RightUpperLeg", { "RightLowerLeg", { "RightFoot" } } } }
local function addPose(node, transforms, parent)
	local p = Instance.new("Pose")
	p.Name, p.CFrame, p.Weight, p.EasingStyle = node[1], transforms[node[1]], 1, Enum.PoseEasingStyle.Linear
	for i = 2, #node do addPose(node[i], transforms, p) end
	p.Parent = parent
end
local function nearest(map, i, frames)
	for u, label in map do if math.round(u * frames) == i then return label end end
	return nil
end
local function bake(c)
	local seq = Instance.new("KeyframeSequence")
	seq.Name, seq.Loop, seq.Priority, seq.AuthoredHipHeight = c.name, c.loop, c.prio, 2
	if c.speed then seq:SetAttribute("AuthoredSpeed", c.speed) end
	local frames = math.round(c.T * (c.fps or FPS))
	for i = 0, frames do
		local kf = Instance.new("Keyframe")
		kf.Time = c.T * i / frames
		kf.Name = nearest(c.names, i, frames) or "Keyframe"
		for foot, u in c.steps or {} do
			if math.round(u * frames) == i then
				local m = Instance.new("KeyframeMarker") m.Name, m.Value, m.Parent = "Footstep", foot, kf
			end
		end
		local rootPose = Instance.new("Pose") rootPose.Name, rootPose.Weight, rootPose.Parent = "HumanoidRootPart", 0, kf
		addPose(TREE, c.fn((c.loop and i == frames) and 0 or kf.Time), rootPose)
		kf.Parent = seq
	end
	return seq
end

local rig = workspace:FindFirstChild(RIG_NAME, true)
assert(rig, "Workspace." .. RIG_NAME .. " not found")
local saves = game.ServerStorage:FindFirstChild("RBX_ANIMSAVES")
if not saves then saves = Instance.new("Model") saves.Name, saves.Parent = "RBX_ANIMSAVES", game.ServerStorage end
local mine
for _, v in saves:GetChildren() do if v:IsA("ObjectValue") and v.Value == rig then mine = v end end
if not mine then mine = Instance.new("ObjectValue") mine.Name, mine.Value, mine.Parent = RIG_NAME, rig, saves end
for _, c in clips do
	local old = mine:FindFirstChild(c.name)
	assert(not old or old:GetAttribute("MovementStudy"), "Rig already has its own clip called " .. c.name .. "; nothing changed")
end
local report = {}
for _, c in clips do
	stats.overreach = -math.huge
	local seq = bake(c)
	seq:SetAttribute("MovementStudy", true)
	local old = mine:FindFirstChild(c.name)
	if old then old:Destroy() end
	seq.Parent = mine
	table.insert(report, string.format("%-5s %.2fs loop=%s maxLegStretch=%.3f", c.name, c.T, tostring(c.loop), stats.overreach))
end
-- Copies for the player script. Clips there that were not made by this script are left alone.
local live = game.ReplicatedStorage:FindFirstChild(LIVE)
if not live then live = Instance.new("Folder") live.Name, live.Parent = LIVE, game.ReplicatedStorage end
for _, name in { "Idle", "Walk", "Run", "Jump", "Fall", "Land" } do
	local old = live:FindFirstChild(name)
	if old and not old:GetAttribute("MovementStudy") then table.insert(report, "kept your own " .. name) continue end
	local new = mine[name]:Clone()
	if old then new:SetAttribute("AssetId", old:GetAttribute("AssetId")) old:Destroy() end
	new.Parent = live
end
game:GetService("ChangeHistoryService"):SetWaypoint("Build movement animations")
return table.concat(report, "\n")
