local FAM, KINDS, KNEELING, START, PREF, N, SEED = --[[ARGS]]nil
clouds(KINDS)
for k, c in CLOUD do local t = {} for i = 1, #c, math.max(1, #c // 220) do table.insert(t, c[i]) end CLOUD[k] = t end
do local t = {} for _, g in GRID do if math.max(math.abs(g.X), math.abs(g.Y), math.abs(g.Z)) == 1 and math.abs(g.X)+math.abs(g.Y)+math.abs(g.Z) > 1.4 then table.insert(t, g) end end GRID = t end
local STEP = { x = 0.12, y = 0.12, z = 0.10, yaw = 8, pitch = 5, roll = 6, cx = 3, cy = 6, py = 3, slide = 0.10, ex = 0.3, ez = 0.3, lx = 0.3, ly = 0.3, lz = 0.3, ey = 0.3, df = 0.05, dy = 0.03 }
local LIM = { x = { 0.2, 1.7 }, y = { 1.4, 4 }, z = { -1.4, 0.2 }, yaw = { 25, 92 }, pitch = { -62, -8 }, roll = { -25, 25 }, cx = { -14, 6 }, cy = { -45, 12 }, py = { -14, 8 }, slide = { -0.2, 0.5 }, ex = { 0.1, 1.5 }, ez = { -1, 1.5 }, lx = { -1.5, 0.3 }, ly = { -1, 0.3 }, ey = { -1, -0.25 }, lz = { -1, 1 }, df = { -0.22, 0.05 }, dy = { -0.3, -0.1 } }
LIM.y[2] = 3.35 if KNEELING then LIM.dy = { -0.98, -0.94 } LIM.y = { 1.0, 2.45 } end
local function cost(v)
	local sum = 0
	for _, k in KINDS do
		gap = 0
		local p = still(v, FAM, k, KNEELING)
		do      -- a breath must not flip an elbow
			local w = table.clone(v) w.y += 0.03 w.pitch += 1.5 w.cx += 1.6 w.cy -= 1.2
			local q, most = still(w, FAM, k, KNEELING), 0
			for _, n in { "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm" } do local _, a = (p[n].Rotation:Inverse() * q[n].Rotation):ToAxisAngle() most = math.max(most, math.deg(math.abs(a))) end
			sum += math.max(0, most - 5)*0.35
			gap = 0 p = still(v, FAM, k, KNEELING)
		end
		local r = judge(p, k)
		local c = 45*math.max(0, gap - 0.03)
		for n, d in r.hits do
			local w, free = 22, 0.02
			if n == "gun>RightUpperArm" then w, free = 8, 0.12 elseif n == "gun>RightLowerArm" then w, free = 6, 0.16 elseif n == "arm>UpperTorso" or n == "arm>LowerTorso" then w, free = 10, 0.14 elseif n == "arm>leg" then w, free = 10, 0.08 elseif n == "Larm>R" then w, free = 14, 0.05 end
			c += w*math.max(0, d - free)
		end
		local f = 0 for n, q in r.reach do f = math.max(f, q) end
		c += PREF.front*math.max(0, f - 1.25) + 12*math.max(0, (PREF.low or 0.45) - r.low) + 6*math.max(0, r.butt.Z - 0.4) + math.max(0, r.wristR - 38)/12
		sum += c
	end
	sum /= #KINDS
	sum += ((v.pitch - PREF.pitch)/(PREF.pw or 7))^2 + ((v.cy - PREF.cy)/22)^2*0.6 + ((v.cx - PREF.cx)/7)^2*0.5 + (v.roll/14)^2*0.4 + ((v.ey + 0.8)/1)^2*0.2 + ((v.ly + 0.5)/1)^2*0.2 + (v.slide/0.4)^2*0.3 + (v.py/8)^2*0.3
	return sum
end
local R = Random.new(SEED)
local best, bestC, clock = nil, math.huge, os.clock()
for try = 1, 3 do
	local v = table.clone(START)
	if try > 1 then for n, s in STEP do v[n] = math.clamp(v[n] + R:NextNumber(-3, 3)*s, LIM[n][1], LIM[n][2]) end end
	local c = cost(v)
	for i = 1, N do
		local heat = (1 - i/N)
		local w = table.clone(v)
		for n, s in STEP do if R:NextNumber() < 0.35 then w[n] = math.clamp(w[n] + R:NextNumber(-1, 1)*s*(0.25 + 1.6*heat), LIM[n][1], LIM[n][2]) end end
		local d = cost(w)
		if d < c or R:NextNumber() < math.exp(-(d - c)/(0.6*heat^2 + 1e-3)) then v, c = w, d end
		if c < bestC then best, bestC = table.clone(v), c end
		if os.clock() - clock > 0.25 then task.wait() clock = os.clock() end
	end
end
local s = {} for n, x in best do table.insert(s, n .. string.format(" = %.3f", x)) end table.sort(s)
local out = { string.format("%s cost %.2f { %s }", FAM, bestC, table.concat(s, ", ")) }
for _, k in KINDS do gap = 0 table.insert(out, say(FAM, k, judge(still(best, FAM, k, KNEELING), k))) end
return table.concat(out, "\n")
