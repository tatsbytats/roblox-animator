-- appended after the helpers of 2_clips.luau (everything before "bake"): shapes of the guns, and how a pose measures up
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
