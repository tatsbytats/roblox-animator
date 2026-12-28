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
for _, c in LOWS do if c.name:match("^%u%l+Low$") and c.name ~= "UziLow" and c.name ~= "VectorLow" or c.name:match("LowWalk$") or c.name:match("LowCrouch$") then table.insert(clips, c) end end
-- WALL HOLD END
