-- build_wall_hold.py check: every long gun in its low ready, measured over the whole clip (nothing in the place changes)
-- shapes of the guns, and how a pose measures up
local SRV = workspace
local GUNLIST = { M4A1 = "Rifle", AK47 = "Rifle", SCARL = "Rifle", AUG = "Rifle", MP5 = "Smg", P90 = "Smg", Vector = "Smg", Uzi = "Smg", AWM = "Sniper", SVD = "Sniper", BarrettM82 = "Sniper", Remington870 = "Shotgun", DoubleBarrel = "Shotgun", M249 = "Lmg" }
local CLOUD, GRIPS = {}, {}
local function clouds(kinds)
	local home = game.ReplicatedStorage.Saltline
	local f = home.Arsenal:Clone() f.Name = "ArsenalFresh" f.Parent = home
	local A = require(f) f:Destroy()
	for _, k in kinds do
		local tool = A.tool(k, "", 1)
		local h, m, base = tool.Handle, Instance.new("Model"), CFrame.new(0, 3500, 0)
		for _, d in tool:GetDescendants() do if d:IsA("BasePart") and d.Transparency < 1 then
			local c = d:Clone() c:ClearAllChildren() c.Anchored, c.CanQuery, c.CanCollide = true, true, true
			c.CFrame = base * h.CFrame:ToObjectSpace(d.CFrame) c.Parent = m
		end end
		m.Parent = workspace task.wait()
		local P = RaycastParams.new() P.FilterType = Enum.RaycastFilterType.Include P.FilterDescendantsInstances = { m }
		local pts = {}
		for y = -1.3, 1.5, 0.1 do for z = -7, 2.3, 0.1 do
			local a = workspace:Raycast((base * CFrame.new(3, y, z)).Position, Vector3.new(-6, 0, 0), P)
			if a then
				local b = workspace:Raycast((base * CFrame.new(-3, y, z)).Position, Vector3.new(6, 0, 0), P)
				local x1, x2 = a.Position.X, if b then b.Position.X else a.Position.X
				table.insert(pts, Vector3.new(x1, y, z)) table.insert(pts, Vector3.new(x2, y, z))
				if x1 - x2 > 0.2 then table.insert(pts, Vector3.new((x1 + x2)/2, y, z)) end
			end
		end end
		CLOUD[k], GRIPS[k] = pts, tool.Grip
		m:Destroy() tool:Destroy()
	end
end
local function deep(cf, half, p)      -- how far a point is inside a box, 0 outside
	local q = cf:PointToObjectSpace(p)
	local a, b, c = half.X - math.abs(q.X), half.Y - math.abs(q.Y), half.Z - math.abs(q.Z)
	return math.max(0, math.min(a, b, c))
end
local GRID = {}
do for x = -1, 1, 0.5 do for y = -1, 1, 0.5 do for z = -1, 1, 0.5 do table.insert(GRID, Vector3.new(x, y, z)) end end end end
-- p: a pose; kind: which gun. All in the figure's own space, feet on y = 0
local function judge(p, kind, wallFrom)
	local W = world(p)
	local handle = W.RightHand * GRIP * GRIPS[kind]:Inverse()
	local r = { front = 0, low = 9, who = "", reach = {}, hits = {} }
	local function hit(n, d) if d > (r.hits[n] or 0) then r.hits[n] = d end end
	local muzzle, back = nil, nil
	for _, q in CLOUD[kind] do
		local w = handle * q
		r.low = math.min(r.low, w.Y)
		if -w.Z > (r.reach.gun or -9) then r.reach.gun = -w.Z end
		for _, n in { "UpperTorso", "LowerTorso", "Head", "LeftUpperArm", "RightUpperArm", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } do hit("gun>" .. n, deep(W[n], SIZE[n], w)) end
		if q.Z < -0.5 or q.Z > 0.7 then hit("gun>RightLowerArm", deep(W.RightLowerArm, SIZE.RightLowerArm, w)) end
		if not muzzle or q.Z < muzzle.Z then muzzle = q end
		if not back or q.Z > back.Z then back = q end
	end
	for _, n in { "LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand", "LeftUpperArm", "RightUpperArm" } do
		for _, g in GRID do
			local w = W[n] * (g * SIZE[n])
			r.reach[n] = math.max(r.reach[n] or -9, -w.Z)
			if not n:find("UpperArm") then hit("arm>UpperTorso", deep(W.UpperTorso, SIZE.UpperTorso, w)) hit("arm>LowerTorso", deep(W.LowerTorso, SIZE.LowerTorso, w)) hit("arm>Head", deep(W.Head, SIZE.Head, w)) end
			if n:find("^Left") then for _, o in { "RightHand", "RightLowerArm" } do hit("Larm>R", deep(W[o], SIZE[o], w)) end end
			if n:find("Lower") or n:find("Hand") then for _, o in { "LeftUpperLeg", "RightUpperLeg" } do hit("arm>leg", deep(W[o], SIZE[o], w)) end end
		end
	end
	for _, n in { "UpperTorso", "Head", "LeftFoot", "RightFoot", "LeftLowerLeg", "LeftUpperLeg", "RightUpperLeg" } do for _, g in GRID do r.reach[n] = math.max(r.reach[n] or -9, -(W[n] * (g * SIZE[n])).Z) end end
	r.muzzle, r.butt, r.dir = handle * muzzle, handle * back, handle.LookVector
	local function bend(n) local _, a = p[n]:ToAxisAngle() return math.deg(math.abs(a)) end
	r.wristR, r.wristL = math.deg(math.acos(math.clamp(p.RightHand.UpVector.Y, -1, 1))), bend("LeftHand")
	r.palm = (handle * GRIPS[kind]):PointToObjectSpace((W.LeftHand * CFrame.new(0, -0.15, 0)).Position)
	r.W, r.handle = W, handle
	return r
end
local function say(name, kind, r)
	local h = {} for n, d in r.hits do if d > 0.03 then table.insert(h, n .. string.format(" %.2f", d)) end end table.sort(h)
	local f = 0 for n, v in r.reach do f = math.max(f, v) end
	local rr = {} for _, n in { "gun", "LeftHand", "LeftLowerArm", "RightHand", "UpperTorso", "LeftFoot" } do table.insert(rr, n .. string.format(" %.2f", r.reach[n])) end
	local yaw, pitch = math.deg(math.atan2(-r.dir.X, -r.dir.Z)), math.deg(math.asin(r.dir.Y))
	return string.format("%-12s %-10s front %.2f (%s) | muzzle %.2f %.2f %.2f low %.2f | butt %.2f %.2f %.2f | yaw %.0f pitch %.0f | wristR %.0f twist L %.0f | left gap %.2f\n      clips: %s", name, kind, f, table.concat(rr, ", "), r.muzzle.X, r.muzzle.Y, r.muzzle.Z, r.low, r.butt.X, r.butt.Y, r.butt.Z, yaw, pitch, r.wristR, r.wristL, gap, table.concat(h, ", "))
end

local byName, all, out, worst = {}, {}, {}, 0
for _, c in LOWS do byName[c.name] = c end
if RARE then      -- the newer guns hold like the ones they are made after
	local old, list = GUNLIST, require(game.ReplicatedStorage.Saltline.NewGuns).List
	GUNLIST = {}
	for k, n in list do local f = old[n.Clips or n.Like] if f then GUNLIST[k] = f end end
end
for k in GUNLIST do table.insert(all, k) end table.sort(all)
clouds(all)
local function run(name, kind)
	local c, most, far, turn, last = byName[name], nil, 0, 0, nil
	gap = 0
	local n = 24
	for i = 0, n do
		local p = c.fn(c.T*i/n)
		local r = judge(p, kind)
		local f = 0 for _, v in r.reach do f = math.max(f, v) end
		if not most then most = r end
		for h, d in r.hits do most.hits[h] = math.max(most.hits[h] or 0, d) end
		for h, d in r.reach do most.reach[h] = math.max(most.reach[h], d) end
		most.low = math.min(most.low, r.low)
		far = math.max(far, f)
	end
	-- the quickest turn of any joint between two keys, in degrees per 1/30 s
	for i = 0, math.round(c.T*30) do
		local p = c.fn((i/30) % c.T)
		if last then for j, cf in p do local _, a = (last[j]:Inverse() * cf):ToAxisAngle() turn = math.max(turn, math.deg(math.abs(a))) end end
		last = p
	end
	if not name:find("Walk") then worst = math.max(worst, far) end
	table.insert(out, say(name, kind, most) .. string.format(" | turn %.1f", turn))
	task.wait()
end
for _, k in all do run(if byName[k .. "Low"] then k .. "Low" else GUNLIST[k] .. "Low", k) end
for _, k in all do
	local fam = GUNLIST[k]
	run(fam .. "LowWalk", k) run(fam .. "LowCrouch", k)
end
return table.concat(out, "\n") .. string.format("\nfurthest in front, standing or kneeling still: %.2f", worst)
