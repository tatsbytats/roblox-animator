local V = Vector3.new
local PALM = CFrame.new(0, -0.12, 0)
local HOLDS = { Rifle = V(-0.08, 0.31, -1.58), Smg = V(-0.08, 0.44, -1.45), Sniper = V(-0.10, 0.20, -1.72), Shotgun = V(-0.14, 0.14, -1.45), Lmg = V(-0.08, 0.27, -1.46) }
local OWN = { AUG = V(-0.08, 0.05, -1.08), P90 = V(-0.08, -0.12, -0.55), Vector = V(-0.08, 0.06, -1.47), Uzi = V(-0.08, 0.28, -0.83) }
local function at(x, y, z, yaw, pitch, roll) return CFrame.new(x, y, z) * CFrame.Angles(0, rad(yaw), 0) * CFrame.Angles(rad(pitch), 0, 0) * CFrame.Angles(0, 0, rad(roll or 0)) end
local function twoHands(gun, reachFor, poleR, poleL)
	return function(p, chest)
		local hand, fore = gun * GRIP:Inverse(), nil
		p.RightUpperArm, p.RightLowerArm, fore = solveArm(chest, 1, (hand * WRIST_R).Position, poleR)
		p.RightHand = fore:Inverse() * hand.Rotation
		local h = reachFor local wrist = h
		for _ = 1, 6 do
			p.LeftUpperArm, p.LeftLowerArm, fore = solveArm(chest, -1, wrist, poleL)
			wrist = h - fore.UpVector * -0.28
		end
		gap = math.max(gap, ((world(p).LeftHand * CFrame.new(0, -0.15, 0)).Position - h).Magnitude)
		return p
	end
end
local function flat(v, fam, kind)
	local palm, h = if fam == "Shotgun" then CFrame.identity else PALM, (OWN[kind] or HOLDS[fam]) + V(0, 0, (if OWN[kind] then 0.4 else 1)*v.slide)
	local g = at(v.x, v.y, v.z, v.yaw, v.pitch, v.roll)
	return pronePose { up = 0, breath = v.cx, slide = -v.back, turn = v.turn, look = -1, face = 0, legL = 0.05, legR = 0.16, arms = twoHands(g * palm, g * h, V(v.ex, v.ey, v.ez), V(v.lx, v.ly, v.lz)) }
end
local function lowOf(W, n) local lo = 9 for _, g in GRID do lo = math.min(lo, (W[n]*(g*SIZE[n])).Y) end return lo end
local function sayP(fam, k, r)
	local h = {} for n, d in r.hits do if d > 0.02 then table.insert(h, n .. string.format(" %.2f", d)) end end table.sort(h)
	local f, w = -9, "" for n, v in r.reach do if v > f then f, w = v, n end end
	local rr = {} for _, n in { "gun", "Head", "LeftHand", "LeftLowerArm", "LeftUpperArm", "RightHand", "RightLowerArm" } do table.insert(rr, n .. string.format(" %.2f", r.reach[n])) end
	local lo = {} for _, n in { "LeftHand", "LeftLowerArm", "LeftUpperArm", "RightHand", "RightLowerArm", "RightUpperArm" } do table.insert(lo, string.format("%s %.2f", n:gsub("Left", "L"):gsub("Right", "R"):gsub("Lower", "l"):gsub("Upper", "u"), lowOf(r.W, n))) end
	return string.format("%s %s front %.2f %s (%s) | gun low %.2f | %s | butt %.2f %.2f %.2f muzzle %.2f %.2f %.2f | wristR %.0f L %.0f | gap %.2f\n   clips: %s", fam, k, f, w, table.concat(rr, ", "), r.low, table.concat(lo, " "), r.butt.X, r.butt.Y, r.butt.Z, r.muzzle.X, r.muzzle.Y, r.muzzle.Z, r.wristR, r.wristL, gap, table.concat(h, ", "))
end
