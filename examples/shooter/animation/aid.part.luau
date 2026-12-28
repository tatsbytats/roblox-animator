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

