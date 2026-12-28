local FAM, KINDS, START, PREF, N, SEED = --[[ARGS]]nil
clouds(KINDS)
for k, c in CLOUD do local t = {} for i = 1, #c, math.max(1, #c // 240) do table.insert(t, c[i]) end CLOUD[k] = t end
do local t = {} for _, g in GRID do if math.max(math.abs(g.X), math.abs(g.Y), math.abs(g.Z)) == 1 and math.abs(g.X)+math.abs(g.Y)+math.abs(g.Z) > 1.4 then table.insert(t, g) end end GRID = t end
local STEP = { x = 0.12, y = 0.1, z = 0.08, yaw = 3, pitch = 3, roll = 8, cx = 3, back = 0.08, turn = 5, slide = 0.10, ex = 0.3, ey = 0.3, ez = 0.3, lx = 0.3, ly = 0.3, lz = 0.3 }
local LIM = { x = { -0.2, 1.3 }, y = { 0.3, 1.5 }, z = { -2, -1.1 }, yaw = { 82, 98 }, pitch = { -5, 5 }, roll = { -40, 40 }, cx = { -8, 12 }, back = { 0, 0.4 }, turn = { -4, 22 }, slide = { -0.25, 0.6 }, ex = { 0.1, 1.5 }, ey = { -1.2, 1 }, ez = { -1.5, 1 }, lx = { -1.5, 0.3 }, ly = { -1.2, 1 }, lz = { -1.5, 1.2 } }
local function cost(v)
	local sum = 0
	for _, k in KINDS do
		gap = 0
		local p = flat(v, FAM, k)
		local r = judge(p, k)
		local c = 45*math.max(0, gap - 0.03)
		for n, d in r.hits do
			local w, free = 24, 0.02
			if n == "gun>RightUpperArm" then w, free = 14, 0.06 elseif n == "gun>RightLowerArm" then w, free = 16, 0.08 elseif n == "arm>UpperTorso" or n == "arm>LowerTorso" then w, free = 12, 0.10 elseif n == "Larm>R" then w, free = 14, 0.05 end
			c += w*math.max(0, d - free)
		end
		local f = 0 for n, q in r.reach do f = math.max(f, q) end
		c += 16*math.max(0, f - PREF.front) + 14*math.max(0, 0.06 - r.low) + math.max(0, r.wristR - 35)/9
		for _, n in { "LeftHand", "LeftLowerArm", "LeftUpperArm", "RightHand", "RightLowerArm", "RightUpperArm" } do c += 14*math.max(0, -0.03 - lowOf(r.W, n)) end
		-- elbows on the ground, not in the air
		c += 1.2*math.max(0, lowOf(r.W, "LeftLowerArm") - 0.25) + 1.2*math.max(0, lowOf(r.W, "RightLowerArm") - 0.25)
		do local top = -9 local cf = r.handle for _, q in CLOUD[k] do local p = cf*q if math.abs(p.X - 0.15) < 0.6 then top = math.max(top, p.Y) end end c += 9*math.max(0, top - 1.42) end
		local w = table.clone(v) w.y += 0.03 w.pitch += 1 w.cx += 1.2
		local q, most = flat(w, FAM, k), 0
		for _, n in { "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm" } do local _, a = (p[n].Rotation:Inverse() * q[n].Rotation):ToAxisAngle() most = math.max(most, math.deg(math.abs(a))) end
		sum += c + math.max(0, most - 6)*0.3
	end
	sum /= #KINDS
	return sum + ((v.pitch - 0)/2.5)^2*0.5 + ((v.yaw - 90)/4)^2*0.5 + (v.roll/28)^2*0.4 + (v.cx/7)^2*0.4 + (v.back/0.2)^2*0.5 + (v.turn/8)^2*0.3 + (v.slide/0.4)^2*0.2
end
local R = Random.new(SEED)
local best, bestC, clock = nil, math.huge, os.clock()
for try = 1, 5 do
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
for _, k in KINDS do gap = 0 table.insert(out, sayP(FAM, k, judge(flat(best, FAM, k), k))) end
return table.concat(out, "\n")
