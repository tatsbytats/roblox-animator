-- the low ready at a wall: one set of numbers per family
local V = Vector3.new
local PALMS = { Rifle = CFrame.new(0, -0.12, 0), Smg = CFrame.new(0, -0.12, 0), Sniper = CFrame.new(0, -0.12, 0), Lmg = CFrame.new(0, -0.12, 0), Shotgun = CFrame.identity }
local HOLDS = { Rifle = V(-0.08, 0.31, -1.58), Smg = V(-0.08, 0.44, -1.45), Sniper = V(-0.10, 0.20, -1.72), Shotgun = V(-0.14, 0.14, -1.45), Lmg = V(-0.08, 0.27, -1.46) }
local OWNHOLD = { AUG = V(-0.08, 0.05, -1.08), P90 = V(-0.08, -0.12, -0.55), Vector = V(-0.08, 0.06, -1.47), Uzi = V(-0.08, 0.28, -0.83) }
local function at(x, y, z, yaw, pitch, roll) return CFrame.new(x, y, z) * CFrame.Angles(0, rad(yaw), 0) * CFrame.Angles(rad(pitch), 0, 0) * CFrame.Angles(0, 0, rad(roll or 0)) end
local STANDW = { L = { x = -0.58, f = 0.16, y = ANKLE, pitch = 0, yaw = 12 }, R = { x = 0.64, f = -0.26, y = ANKLE, pitch = 0, yaw = -24 } }
local KNEEL = { L = { x = -0.60, f = 0.42, y = ANKLE, pitch = 0, yaw = 10 }, R = { x = 0.62, f = -0.6, y = 0.6, pitch = -46, yaw = -8 } }
local function hold(b, gun, fam, kind, v)
	local palm, h = PALMS[fam], (OWNHOLD[kind] or HOLDS[fam])
	h += V(0, 0, (if OWNHOLD[kind] then 0.4 else 1)*(v.slide or 0))
	b.elbow = function() return V(v.ex, v.ey, v.ez) end
	return gunPose(b, gun * palm, function(g) return g * palm:Inverse() * h, V(v.lx, v.ly, v.lz) end)
end
local function still(v, fam, kind, kneel)
	local feet = if kneel then KNEEL else STANDW
	return hold({ dy = v.dy, df = v.df, pelvis = { v.px or -2, v.py or 0, 1 }, chest = { v.cx, v.cy, -1 }, head = { -(v.cx + (v.px or -2))*0.8, -(v.cy + (v.py or 0))*0.96, 0 }, L = feet.L, R = feet.R }, at(v.x, v.y, v.z, v.yaw, v.pitch, v.roll), fam, kind, v)
end
