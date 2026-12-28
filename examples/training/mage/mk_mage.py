import sys
sp, root = sys.argv[1:3]
s = open(root + "/katana/katana_choreography.luau", encoding="utf-8").read()
def ed(a, b, n=1):
    global s
    assert s.count(a) == n, (s.count(a), a); s = s.replace(a, b)
i, j = s.index("---------------------------------------------------------------- CHOREOGRAPHY"), s.index("---------------------------------------------------------------- check")
s = s[:i] + open(sp + "/final_choreo.luau", encoding="utf-8").read() + s[j:]
ed('"KatanaScene", "KatanaFight"', '"MageScene", "MageFight"'); ed('B = "Enemy"', 'B = "Mage"')
ed("local HOME = { A = -7, B = 7 } ", "local HOME = { A = -26, B = 26 } "); ed("local FPS, T = 30, 10 ", "local FPS, T = 30, 26 ")
ed("CFrame.new(-10, 0, -92)", "CFrame.new(-10, 0, -200)")
ed("-- blade (BL, fighter A): {", "-- blade (BL; A's katana, B's staff, which points along its shaft): {")
ed('LH = {"h"}: left hand on the handle', 'LH = {"h", gap}: left hand on the handle, gap studs behind the right')
ed("local GRIP = CFrame.Angles(-pi/2, 0, 0) --", "local STAFF_AT, STAFF_SIZE = CFrame.new(0, 0.45, 0), V(0.3, 6.2, 0.3) -- the mage's staff, scale 2.5\nlocal FREE = { math.huge } -- from this time the staff flies on its own \"fly\" track {s, y, x, angle}\nlocal GRIP = CFrame.Angles(-pi/2, 0, 0) --")
ed("local gap, shoulder = 0.7, chest", "local gap, shoulder = target[2] or 0.7, chest")
ed('local FORE = if who == "A" then 0.8845 else FORE -- A\'s targets are the middle of the fist', "local FORE = 0.8845 -- targets are the middle of the fist")
ed("			for _, k in SHEATHED do if t >= k[1] and t < k[2] then w.Sword = pivot * SHEATH_AT end end\n			w.Blade = w.Sword * BLADE_AT\n",
"""			if who == "A" then
				for _, k in SHEATHED do if t >= k[1] and t < k[2] then w.Sword = pivot * SHEATH_AT end end
				w.Blade = w.Sword * BLADE_AT
			else
				if t >= FREE[1] then
					local p = num(f.fly, t, 4)
					w.Sword = CFrame.new(p[3], p[2], -p[1]) * CFrame.Angles(rad(p[4]), 0, 0) * CFrame.Angles(0, pi / 2, 0)
				end
				w.Staff = w.Sword * STAFF_AT
			end
""")
ed('"RightFoot", "blade" }', '"RightFoot", "blade", "fly" }')
ed("f.side[1], f.turn[1]", "f.fly[1] = { 0 } f.side[1], f.turn[1]")
ed("Blade=BLADE_SIZE,", "Blade=BLADE_SIZE,Staff=STAFF_SIZE,")
ed('(p=="Blade" and -.6 or -.2)', '((p=="Blade" or p=="Staff") and -.6 or -.2)')
ed('for pb,cb in b do if pa=="Sword" then', 'for pb,cb in b do if pa=="Sword" or pb=="Sword" then')
k = s.index('	if who == "A" then -- the sword, on an animated joint'); ed('	if who == "A" then -- the sword, on an animated joint in the right hand\n		local held = Instance.new("Model") held.Name = "Hornetsong"',
 '	do -- the weapon, on an animated joint in the right hand\n		local held = Instance.new("Model") held.Name = if who == "A" then "Hornetsong" else "Tidemoon"')
ed("local source = workspace.Hornetsong\n", "local source = workspace[held.Name]\n")
ed('		local sheath, shell = Instance.new("Model")', '	end\n	if who == "A" then\n		local sheath, shell = Instance.new("Model")')
# --- the final battle: feet planted anywhere on the stage, fewer keys, faster checks
ed('		if k == "w" then return V(0, target[3], -target[2]) + face * V(target[4], 0, 0) end\n', '		if k == "w" then return V(0, target[3], -target[2]) + face * V(target[4], 0, 0) end\n		if k == "f" then return V(target[3], target.y or ANKLE, -target[2]) + face * V(target[4], 0, -target[5]) end\n')
ed('--   {"w", s, y, x} fixed on stage', '--   {"f", s, side, x, f} planted round a point on the stage   {"w", s, y, x} fixed on stage')
ed('if k[4] or k[2][1] ~= "g" then', 'if k[4] or (k[2][1] ~= "g" and k[2][1] ~= "f") then')
ed('if target[1] == "g" then return face', 'if target[1] == "g" or target[1] == "f" then return face')
ed(' local d=b.Position-a.Position local ax', ' local d=b.Position-a.Position if d.Magnitude>(sa.Magnitude+sb.Magnitude)/2 then return (sa.Magnitude+sb.Magnitude)/2-d.Magnitude end local ax')
i = s.index("	for i = 0, frames do\n		-- 30 keys a second"); j = s.index("		if keep then\n")
s = s[:i] + """	-- a key only where a straight blend from the last one would show: 1 degree or 0.03 studs off, at most 6 frames apart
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
""" + s[j:]
open(root + "/mage/mage_choreography.luau", "w", encoding="utf-8", newline="\n").write(s)
open(sp + "/mage_check.luau", "w", encoding="utf-8", newline="\n").write(s.replace("local CHECK_ONLY = false", "local CHECK_ONLY = true"))
