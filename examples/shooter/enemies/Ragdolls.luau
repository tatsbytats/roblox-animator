-- SALTLINE Ragdolls: a dead mob goes limp and lies the way your bullets leave it. No animation: it is all physics.
-- Each screen does this by itself, on a copy of the body that only this screen has: nothing goes over the network and the server never knows.
-- Every shot is announced to all screens already (Effect "Shot"), so hits come from that. Bodies are few, fade after a while, and rest when they lie still.
local M = {}
local rad, clamp = math.rad, math.clamp
M.MOST, M.LIFE, M.FADE, M.FAR = 6, 6, 0.7, 220 -- bodies at a time, seconds they lie there, seconds they fade, studs from the camera
-- For each kind: the chain that can bend. Everything else on it stays fixed to the part it sits on
M.KINDS = {
	Roller = { Chain = { "Head", "Seg1", "Seg2", "Body", "Seg3", "Seg4", "Seg5", "Tail" }, Bend = 34, Twist = 10, Stiff = 0.6, Along = CFrame.Angles(0, rad(90), 0), Size = 8 },
	-- Rooted: it stays stuck in its hole and falls over from there, and in the end it slides back down into it
	Lugworm = { Chain = { "Body", "Seg1", "Seg2", "Seg3", "Seg4", "Seg5", "Seg6", "Seg7", "Head" }, Bend = 30, Twist = 12, Stiff = 0.8, Along = CFrame.Angles(0, 0, rad(90)), Size = 16, High = 9, Rooted = "Body", Deep = 34, Slide = 1.3 },
	-- Dying: seconds its fans still fight to hold it up before they shut off. Spin: degrees a second it goes round by then, one fan dead before the other
	Drifter = { Chain = { "Body", "PodR", "PodL", "Arm1", "Arm2", "Arm3", "Arm4", "Tip1", "Tip2", "Tip3", "Tip4" }, Bend = 48, Twist = 15, Stiff = 0.4, Along = CFrame.Angles(0, rad(90), 0), Size = 5, Spin = 170, Dying = 1.5, Fans = { "FanR", "FanL" },
		Firm = { PodR = 8, PodL = 8 } }, -- those hardly give
	-- Fuse: still a mine. It drops, its belt runs out, it blinks ever quicker, and that many seconds later it is gone (the server blows it up). Weigh: how far hits push it
	Urchin = { Chain = { "Body" }, Bend = 10, Twist = 10, Stiff = 1, Along = CFrame.identity, Size = 7, Fans = { "Belt" }, Fuse = 1, Weigh = 0.45 },
	-- Its fins hold it up a moment longer, then it drops, going round
	Tender = { Chain = { "Body", "Seg1", "Seg2", "Seg3", "Seg4", "Tail", "ArmR", "ForeR", "ToolR", "ArmL", "ForeL", "HandL" }, Bend = 32, Twist = 10, Stiff = 0.5, Along = CFrame.Angles(0, rad(90), 0), Size = 5, Spin = 260, Dying = 0.8, Weigh = 0.8 },
	-- The boss. Lift: how much of a grenade's heave it feels. Thud: how much dust it throws up when it comes down
	Lantern = { Chain = { "Body", "Arm1", "Arm2", "Arm3", "Arm4", "Arm5", "Arm6", "Mid1", "Mid2", "Mid3", "Mid4", "Mid5", "Mid6", "Tip1", "Tip2", "Tip3", "Tip4", "Tip5", "Tip6" }, Bend = 42, Twist = 14, Stiff = 0.5, Along = CFrame.Angles(0, rad(90), 0), Size = 11, Spin = 60, Dying = 2.2, Weigh = 0.4, Lift = 0.12, Thud = 40 },
	-- The forest's: flesh in a hard shell. The jaws and the core stay on it
	Nipper = { Chain = { "Body", "Head", "Abdomen", "ThighR_1", "ThighR_2", "ThighR_3", "ThighL_1", "ThighL_2", "ThighL_3", "ShinR_1", "ShinR_2", "ShinR_3", "ShinL_1", "ShinL_2", "ShinL_3" }, Bend = 46, Twist = 16, Stiff = 0.45, Along = CFrame.Angles(0, rad(90), 0), Size = 3.5, Lift = 0.8,
		Firm = { Head = 34, Abdomen = 30 }, Bleeds = true }, -- Bleeds: hits on it show BloodFX, dead or alive
	Scyther = { Chain = { "Body", "Head", "Abdomen", "ArmR", "ArmL", "BladeR", "BladeL", "ThighR_1", "ThighR_2", "ThighL_1", "ThighL_2", "ShinR_1", "ShinR_2", "ShinL_1", "ShinL_2" }, Bend = 44, Twist = 14, Stiff = 0.55, Along = CFrame.Angles(0, rad(90), 0), Size = 6, Lift = 0.7,
		Firm = { Head = 30, Abdomen = 26, BladeR = 60, BladeL = 60 }, Bleeds = true },
	Leaper = { Chain = { "Body", "Head", "Abdomen", "WingR", "WingL", "ThighR_1", "ThighR_2", "ThighR_3", "ThighL_1", "ThighL_2", "ThighL_3", "ShinR_1", "ShinR_2", "ShinR_3", "ShinL_1", "ShinL_2", "ShinL_3" }, Bend = 42, Twist = 14, Stiff = 0.5, Along = CFrame.Angles(0, rad(90), 0), Size = 5.5, Lift = 0.75,
		Firm = { Head = 28, Abdomen = 26, WingR = 24, WingL = 24 }, Bleeds = true },
	Spitter = { Chain = { "Body", "Head", "Abdomen", "ThighR_1", "ThighR_2", "ThighR_3", "ThighL_1", "ThighL_2", "ThighL_3", "ShinR_1", "ShinR_2", "ShinR_3", "ShinL_1", "ShinL_2", "ShinL_3" }, Bend = 40, Twist = 14, Stiff = 0.55, Along = CFrame.Angles(0, rad(90), 0), Size = 7, Lift = 0.5,
		Firm = { Head = 28, Abdomen = 18 }, Bleeds = true },
	-- the heaviest that walks: it goes down where it stands, and a grenade hardly lifts it
	Ramhorn = { Chain = { "Body", "Head", "Abdomen", "ThighR_1", "ThighR_2", "ThighR_3", "ThighL_1", "ThighL_2", "ThighL_3", "ShinR_1", "ShinR_2", "ShinR_3", "ShinL_1", "ShinL_2", "ShinL_3" }, Bend = 38, Twist = 12, Stiff = 0.6, Along = CFrame.Angles(0, rad(90), 0), Size = 9, Lift = 0.35, Weigh = 0.7,
		Firm = { Head = 20, Abdomen = 16 }, Bleeds = true },
	-- Feather: one of these, whichever, is torn off and comes down by itself like a sheet of paper. It goes down on that side
	-- Flutter: wings. They go on beating while it dies, one side gives up first and it goes down round and round; then they are limp like the rest
	Buzzer = { Chain = { "Body", "Head", "Abd1", "Abd2", "Abd3", "WingR_1", "WingR_2", "WingL_1", "WingL_2", "ThighR_1", "ThighR_2", "ThighR_3", "ThighL_1", "ThighL_2", "ThighL_3" }, Bend = 46, Twist = 16, Stiff = 0.45, Along = CFrame.Angles(0, rad(90), 0), Size = 4,
		Firm = { Head = 32, Abd1 = 22, Abd2 = 28, Abd3 = 32, WingR_1 = 36, WingR_2 = 36, WingL_1 = 36, WingL_2 = 36 }, Bleeds = true, Dying = 0.6, Spin = 340, Weigh = 0.5, Feather = { "WingR_1", "WingR_2", "WingL_1", "WingL_2" }, Flutter = { WingR_1 = 1, WingR_2 = 1, WingL_1 = -1, WingL_2 = -1 } },
	-- Pop: a bag of gas. It drops, swells and trembles, and that many seconds after the shot it bursts: its legs are thrown about, and what is left of
	-- it is an empty skin. Bag: what swells. Out: what goes dark. M.pop(where, kind) is told
	Puffer = { Chain = { "Body", "Head", "Tail", "WingR_1", "WingR_2", "WingL_1", "WingL_2", "ThighR_1", "ThighR_2", "ThighR_3", "ThighL_1", "ThighL_2", "ThighL_3", "ShinR_1", "ShinR_2", "ShinR_3", "ShinL_1", "ShinL_2", "ShinL_3" }, Bend = 46, Twist = 16, Stiff = 0.4, Along = CFrame.Angles(0, rad(90), 0), Size = 6,
		Firm = { Head = 30, Tail = 60, WingR_1 = 36, WingR_2 = 36, WingL_1 = 36, WingL_2 = 36 }, Bleeds = true, Dying = 0.42, Spin = 240, Weigh = 0.6, Flutter = { WingR_1 = 1, WingR_2 = 1, WingL_1 = -1, WingL_2 = -1 },
		Pop = 0.8, Bag = { "Body", "Core", "BodyGlow" }, Out = { "Core", "BodyGlow" } },
	-- The forest's boss. Far: from how far away it can still be seen falling. Beat: how quick its wings go while it dies (it is no fly). It goes round slowly, then all of that weight comes down
	Gloomwing = { Chain = { "Body", "Neck", "Head", "Abd1", "Abd2", "Abd3", "Abd4", "WingR_1", "WingR_2", "WingL_1", "WingL_2", "ArmR", "ArmL", "BladeR", "BladeL", "ThighR_1", "ThighR_2", "ThighL_1", "ThighL_2", "ShinR_1", "ShinR_2", "ShinL_1", "ShinL_2" }, Bend = 44, Twist = 14, Stiff = 0.6, Along = CFrame.Angles(0, rad(90), 0), Size = 10, Lift = 0.12, Weigh = 0.35, Thud = 40,
		Firm = { Neck = 24, Head = 28, Abd1 = 18, Abd2 = 20, Abd3 = 22, Abd4 = 26, WingR_1 = 30, WingR_2 = 30, WingL_1 = 30, WingL_2 = 30, BladeR = 55, BladeL = 55 }, Bleeds = true, Dying = 1.5, Spin = 95, Beat = 15, Far = 420, Flutter = { WingR_1 = 1, WingR_2 = 1, WingL_1 = -1, WingL_2 = -1 } },
	-- The forest's mother. Her legs try to hold her, slide away, and she comes down on her own orb: Sack is what bursts under her, M.burst(where, size) is told
	Broodmaw = { Chain = { "Body", "Neck", "Head", "Tail1", "Tail2", "Tail3", "Tail4", "ArmR", "ArmL", "BladeR", "BladeL", "ThighR_1", "ThighR_2", "ThighR_3", "ThighL_1", "ThighL_2", "ThighL_3", "ShinR_1", "ShinR_2", "ShinR_3", "ShinL_1", "ShinL_2", "ShinL_3" }, Bend = 42, Twist = 12, Stiff = 0.6, Along = CFrame.Angles(0, rad(90), 0), Size = 16, Lift = 0.08, Weigh = 0.2, Thud = 60, Buckle = 0.75, Sink = -9, Over = 0.7, Sack = "Core",
		Firm = { Neck = 22, Head = 26, Tail1 = 16, Tail2 = 18, Tail3 = 20, Tail4 = 24, BladeR = 60, BladeL = 60 }, Bleeds = true, Far = 420,
		Slip = { ShinR_1 = true, ShinR_2 = true, ShinR_3 = true, ShinL_1 = true, ShinL_2 = true, ShinL_3 = true } },
	-- (the Diver.) Buckle: seconds its legs still try to carry it before they give way
	Brute = { Chain = { "Body", "Chest", "Helmet", "UpperArmR", "LowerArmR", "Gun", "UpperArmL", "LowerArmL", "HandL", "UpperLegR", "LowerLegR", "FootR", "UpperLegL", "LowerLegL", "FootL" },
		Bend = 50, Twist = 14, Stiff = 0.5, Along = CFrame.Angles(0, 0, rad(-90)), Size = 6, Buckle = 0.7, Weigh = 0.7,
		Firm = { Chest = 20, Helmet = 22, Gun = 14, HandL = 30, FootR = 35, FootL = 35, UpperLegR = 120, UpperLegL = 120, LowerLegR = 125, LowerLegL = 125 },
		Slip = { UpperLegR = true, UpperLegL = true, LowerLegR = true, LowerLegL = true, FootR = true, FootL = true } },
}
function M.sizeOf(kind) return M.KINDS[kind].Size end
local bodies = {}
-- solid metal: you can't shove it about by walking into it, it doesn't bounce, and it grinds to a stop
local LIMP = PhysicalProperties.new(2.5, 0.7, 0, 1, 100)

local function remove(b)
	local i = table.find(bodies, b)
	if i then table.remove(bodies, i) end
	b.model:Destroy()
end
local function fade(b)
	if not b.fading then b.fading = os.clock() end
end

-- way: which way the bullet flies. power: its damage as a share of the mob's health. boom: it was an explosion
-- They are heavy metal: a bullet only shoves them, the one that kills makes them topple, and a grenade heaves them over but never makes them fly
function M.push(b, part, at, way, power, boom)
	if way.Magnitude < 0.01 then return end
	way = (way.Unit * Vector3.new(1, 0.15, 1)).Unit
	local first = b.shots == 0
	if first then b.way = (way * Vector3.new(1, 0, 1)).Magnitude > 0.05 and (way * Vector3.new(1, 0, 1)).Unit or nil end
	b.shots += 1
	-- studs a second it gives to the whole body, whatever each plate weighs
	local kick = boom and clamp(5 + 3 * power, 5, 11) * (first and 1 or 0.9) or clamp(3 + 7 * power, 3, 10) * (first and 1 or 0.1)
	kick *= b.kind.Weigh or 1
	local lift = boom and not b.dying and (first and 15 or 13) * (b.kind.Lift or 1) or 0 -- one that hangs in the air is only thrown aside
	local push = way * kick + Vector3.new(0, lift, 0)
	-- the plate that is struck gives a little more
	if boom then b.buckling = nil end
	if boom and b.dying then b.dying = math.min(b.dying, os.clock() - b.born + 0.35) end -- a grenade finishes its fans
	part:ApplyImpulseAtPosition(way * part:GetMass() * kick * 0.6, at)
	local over = Vector3.yAxis:Cross(way) * clamp(1.8 + 1.8 * power, 1.8, 4) * (first and 1 or boom and 0.5 or 0.06) -- and it topples the way it is hit
	if first then over += part.CFrame.LookVector * (math.random() < 0.5 and -1 or 1) * (0.5 + 0.7 * math.random()) end
	for _, p in b.plates do
		if p.Anchored then continue end
		p:ApplyImpulse(push * p:GetMass())
		p.AssemblyAngularVelocity += over
	end
end

-- Makes one of a model as it stands now, and hides the model. speed: how fast it was going. hit: { at, way, power } or nil
function M.make(model, kindName, speed, hit, health)
	local kind = M.KINDS[kindName]
	local eye = workspace.CurrentCamera.CFrame.Position
	if not kind or (model:GetPivot().Position - eye).Magnitude > (kind.Far or M.FAR) then return nil end
	local most = game:GetService("Players").LocalPlayer:GetAttribute("Saver") and 2 or M.MOST -- BATTERY SAVER is on
	while #bodies >= most do remove(bodies[1]) end
	local copy = Instance.new("Model")
	copy.Name = "Ragdoll"
	local parts, b = {}, { model = copy, plates = {}, all = {}, born = os.clock(), shots = 0, mass = 0, fans = {}, flaps = {}, sockets = {}, kind = kind, health = health or 170 }
	local joints, welds = {}, {}
	for _, d in model:GetDescendants() do
		if d:IsA("WeldConstraint") then table.insert(welds, d) end
		if d:IsA("Motor6D") and d.Part0 and d.Part1 then table.insert(joints, d) end
		if not d:IsA("BasePart") then continue end
		if d.Transparency < 1 then
			local p = d:Clone()
			for _, c in p:GetChildren() do if not c:IsA("SurfaceAppearance") and not c:IsA("SpecialMesh") and not c:IsA("Decal") then c:Destroy() end end
			p.CFrame, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = d.CFrame, false, false, false, true, true
			p.LocalTransparencyModifier, p.CustomPhysicalProperties = 0, LIMP
			parts[d], b.all[#b.all + 1] = p, p
		end
		d.LocalTransparencyModifier = 1
	end
	local chain, torn = kind.Chain, nil
	if kind.Feather then
		torn, chain = kind.Feather[math.random(#kind.Feather)], table.clone(chain)
		table.remove(chain, table.find(chain, torn))
	end
	local place = {}
	for i, name in chain do place[name] = i end
	for d, p in parts do
		if place[d.Name] then
			p.CanCollide, p.Massless = true, false
			b.plates[place[d.Name]] = p
		end
		p.Parent = copy
	end
	-- thin arms under a heavy shell would be torn off their sockets: they get some weight of their own
	local big = 0
	for _, p in b.plates do big = math.max(big, p:GetMass()) end
	for _, p in b.plates do
		local short = big * 0.15 / p:GetMass()
		if short > 1 then p.CustomPhysicalProperties = PhysicalProperties.new(math.min(LIMP.Density * short, 90), LIMP.Friction, 0, 1, 100) end
	end
	for _, j in kind.Bleeds and welds or {} do -- small things stuck on a part of a living one stay on it
		local a, c = parts[j.Part0], parts[j.Part1]
		if a and c and not (place[j.Part0.Name] and place[j.Part1.Name]) then
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1, weld.Parent = a, c, a
		end
	end
	for _, j in joints do
		local a, c = parts[j.Part0], parts[j.Part1]
		if not a or not c then continue end
		if c.Name == torn then
			c.Anchored, c.CanQuery = true, false
			-- rest: how the wing lies in its part. x and z are its flat side, y looks up
			b.feather = { part = c, rest = j.C1.Rotation:Inverse(), at = c.Position, from = c.CFrame.Rotation * j.C1.Rotation, side = kind.Flutter and kind.Flutter[torn] }
			continue
		end
		if place[j.Part0.Name] and place[j.Part1.Name] then
			local from, to, socket = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("BallSocketConstraint")
			local along = kind.Along -- the socket's own axis is X: along the body
			from.CFrame, to.CFrame = j.C0 * along, j.C1 * along
			from.Parent, to.Parent = a, c
			socket.Attachment0, socket.Attachment1 = from, to
			socket.LimitsEnabled, socket.UpperAngle, socket.Restitution = true, kind.Firm and kind.Firm[c.Name] or kind.Bend, 0
			socket.TwistLimitsEnabled, socket.TwistLowerAngle, socket.TwistUpperAngle = true, -kind.Twist, kind.Twist
			socket.MaxFrictionTorque = kind.Stiff * c:GetMass() * 100 -- the joints grind instead of flapping
			socket.Parent = c
			table.insert(b.sockets, socket)
			local side = kind.Flutter and kind.Dying and kind.Flutter[c.Name]
			if side then -- held by something that can beat, until it is over
				local w = Instance.new("Weld")
				w.C0, w.C1 = j.C0, j.C1
				w.Part0, w.Part1, w.Parent = a, c, c
				socket.Enabled, c.CanCollide, c.Massless = false, false, true
				table.insert(b.flaps, { weld = w, rest = j.C0, side = side, part = c, socket = socket, late = c.Name:sub(-1) == "2" and 0.8 or 0, much = 1 })
			end
		elseif kind.Fans and table.find(kind.Fans, c.Name) then
			local w = Instance.new("Weld") -- one that can still turn
			w.C0, w.C1 = j.C0 * j.Transform, j.C1
			w.Part0, w.Part1, w.Parent = a, c, c
			table.insert(b.fans, { weld = w, rest = w.C0, side = c.Name == "FanR" and 1 or -1, turn = 0, speed = 1900 })
		else
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1, w.Parent = a, c, c
		end
	end
	-- neighbours lie over one another; the ends may touch, so it can't fold through itself
	local parent = {}
	for _, j in joints do parent[j.Part1.Name] = j.Part0.Name end
	local function near(a, c) -- at most two joints between them
		local pa, pc = parent[a], parent[c]
		return pa == c or pc == a or pa == pc or pa and parent[pa] == c or pc and parent[pc] == a
	end
	for i, p in b.plates do
		if not (kind.Beat and p.Massless) then b.mass += p:GetMass() end -- its big wings weigh nothing while they beat
		for k = i + 1, #b.plates do
			if not near(p.Name, b.plates[k].Name) then continue end
			local n = Instance.new("NoCollisionConstraint")
			n.Part0, n.Part1, n.Parent = p, b.plates[k], p
		end
	end
	if kind.Rooted then
		for _, p in b.plates do if p.Name == kind.Rooted then p.Anchored, b.root, b.rootAt = true, p, p.CFrame end end
	end
	copy.Parent = workspace.CurrentCamera -- everything that looks for ground to stand on leaves that out
	for _, p in b.plates do
		if not p.Anchored then p.AssemblyLinearVelocity = speed or Vector3.zero end
	end
	if kind.Dying then
		b.dying, b.body = kind.Dying, b.plates[1]
		b.side = b.feather and b.feather.side or math.random() < 0.5 and -1 or 1 -- the fan that dies first
		for _, s in b.sockets do s.MaxFrictionTorque *= 0.25 end -- while it hangs there its arms swing loose
	end
	b.sack = kind.Sack and copy:FindFirstChild(kind.Sack) or nil
	b.buckling = kind.Buckle ~= nil and not (hit and hit.boom)
	if kind.Pop and hit and hit.own then b.own, b.born = true, b.born - kind.Pop end -- hit.own: it blew itself up, there is nothing to wait for
	if kind.Slip then -- its legs: nothing in them holds, and they slide out from under it
		for _, p in b.plates do if kind.Slip[p.Name] then p.CustomPhysicalProperties = PhysicalProperties.new(p.CurrentPhysicalProperties.Density, 0.02, 0, 100, 100) end end
		for _, s in b.sockets do if kind.Slip[s.Parent.Name] then s.MaxFrictionTorque *= 0.03 end end
	end
	table.insert(bodies, b)
	if b.feather then
		-- it is thrown up and away from the body, a little the way of the hit
		local f = b.feather
		local out = (f.at - b.plates[1].Position) * Vector3.new(1, 0, 1)
		f.v = (speed or Vector3.zero) * 0.35 + (out.Magnitude > 0.1 and out.Unit or Vector3.xAxis) * 5 + Vector3.new(0, 9, 0) + (hit and (hit.way * Vector3.new(1, 0, 1)) * (4 / math.max(hit.way.Magnitude, 0.01)) or Vector3.zero)
		f.axis = (out.Magnitude > 0.1 and out.Unit or Vector3.xAxis):Cross(Vector3.yAxis) * (math.random() < 0.5 and -1 or 1)
		f.sway, f.way, f.yaw, f.turn = math.random() * 6, math.random() * 6, math.random() * 6, (math.random() < 0.5 and -1 or 1) * (0.7 + 0.7 * math.random())
		f.wide, f.gap = 1, 9
		-- it lies on whatever is solid, but not on somebody's head
		f.solid = RaycastParams.new()
		f.solid.RespectCanCollide = true
		f.solid.FilterDescendantsInstances = { copy, model, workspace.CurrentCamera, workspace:FindFirstChild("Drones") }
		for _, p in game:GetService("Players"):GetPlayers() do if p.Character then f.solid:AddToFilter(p.Character) end end
	end
	if hit then
		local near, far = b.plates[1], math.huge
		for _, p in b.plates do
			local d = (p.Position - hit.at).Magnitude
			if d < far then near, far = p, d end
		end
		M.push(b, near, hit.at, hit.way, hit.power, hit.boom)
	end
	return b
end

local function nearest(b, at, far)
	local best = nil
	for _, p in b.plates do
		local d = (p.Position - at).Magnitude
		if d < far then best, far = p, d end
	end
	return best, far
end
-- A bullet: does it strike one that lies around, before anything else? body: whoever fired. power: its damage
local seen = RaycastParams.new()
seen.FilterType = Enum.RaycastFilterType.Exclude
M.bleed = nil -- set by whoever shows it: (where, which way, kind), for a bullet that strikes one
function M.shot(from, way, damage, body)
	if #bodies == 0 then return end
	seen.FilterDescendantsInstances = { body }
	pcall(function() seen.CollisionGroup = "Shot" end) -- as the bullets themselves: through the invisible box a mob walks with
	local hit = workspace:Raycast(from, way, seen)
	if not hit then return end
	for _, b in bodies do
		if hit.Instance:IsDescendantOf(b.model) then
			local part = table.find(b.plates, hit.Instance) and hit.Instance or nearest(b, hit.Position, math.huge)
			M.push(b, part, hit.Position, way, damage / b.health)
			if M.bleed then M.bleed(hit.Position, way, b.kind) end
			return
		end
	end
end
function M.blast(at, radius, damage)
	for _, b in bodies do
		local best, far = nearest(b, at, radius)
		if best then M.push(b, best, best.Position, best.Position - at + Vector3.new(0, 1.5, 0), damage / b.health * (1 - 0.6 * far / radius), true) end
	end
end
function M.swing(from, look, reach, arc, damage)
	for _, b in bodies do
		local best = nearest(b, from, reach + 1.5)
		local gap = best and best.Position - from
		if gap and (gap.Magnitude < 3 or gap.Unit:Dot(look) > math.cos(rad(arc))) then M.push(b, best, best.Position, look, damage / b.health) end
	end
end

-- What was fired, swung or blown up lately, so a mob that goes down falls away from it
local lately = {}
local function note(e)
	e.t = os.clock()
	table.insert(lately, 1, e)
	lately[13] = nil
end
-- What brought down the one that stands there: { at, way, power }
function M.cause(at, size, health)
	local now = os.clock()
	for _, e in lately do
		if now - e.t > 1.2 then break end
		if e.radius then
			local gap = at - e.at
			if gap.Magnitude < e.radius + size then return { at = at - (gap.Magnitude > 0.1 and gap.Unit or Vector3.yAxis) * 2, way = gap + Vector3.new(0, 1.5, 0), power = e.damage / health, boom = true } end
		elseif e.reach then
			if (at - e.from).Magnitude < e.reach + size then return { at = at - e.look, way = e.look, power = e.damage / health } end
		else
			local count, spot, way = 0, nil, nil
			for _, w in e.ways do
				local u = w.Unit
				local along = (at - e.from):Dot(u)
				if along > 0 and (e.from + u * along - at).Magnitude < size then
					count += 1
					spot, way = spot or e.from + u * (along - 1), way or u
				end
			end
			if count > 0 then return { at = spot, way = way, power = e.damage * count / health } end
		end
	end
	return nil
end
-- Everything the server tells all screens anyway. rules: Config
function M.listen(effect, rules)
	effect.OnClientEvent:Connect(function(kind, a, b, c, d)
		if kind == "Shot" or kind == "BotShot" then
			local spec = rules.Weapons[b]
			if not spec or typeof(c) ~= "Vector3" or type(d) ~= "table" then return end
			note({ from = c, ways = d, damage = spec.Damage })
			local body = a and (a:IsA("Player") and a.Character or a) or nil
			for _, way in d do M.shot(c, way.Unit * math.min(spec.Range or 300, 500), spec.Damage, body) end
		elseif kind == "Swing" then
			local body = a and (a:IsA("Player") and a.Character or a)
			local root, tool = body and body:FindFirstChild("HumanoidRootPart"), body and body:FindFirstChildOfClass("Tool")
			local spec = tool and rules.Weapons[tool.Name]
			if not root or not spec or not spec.Reach then return end
			note({ from = root.Position, look = root.CFrame.LookVector, reach = spec.Reach, damage = spec.Damage })
			M.swing(root.Position, root.CFrame.LookVector, spec.Reach, spec.Arc or 60, spec.Damage)
		elseif (kind == "Blast" or kind == "MobBoom") and typeof(a) == "Vector3" and type(b) == "number" then
			note({ at = a, radius = b, damage = 130 })
			M.blast(a, b, 130)
		end
	end)
end
-- Shot down, its fans still fight to hold it up. The hit drops it, they catch it with a howl, one coughs and dies, it tips over to that side
-- and goes round ever faster; then the other gives up too and it falls. The fans hold the shell only: the arms hang from it, and bullets still knock it about
local function fight(b, now, dt)
	local t, lasts, body = now - b.born, b.dying, b.body
	local u = t / lasts
	local over = u >= 1
	for _, f in b.fans do
		local first = f.side == b.side
		local cough = math.sin(t * 31 + f.side) > (first and 0.1 or 0.75)
		local want = (over or first and u > 0.55) and 0 or cough and 350 or 2100
		f.speed += (want - f.speed) * (1 - math.exp(-(want == 0 and 2.2 or 16) * dt))
		f.turn += f.speed * f.side * dt
		f.weld.C0 = f.rest * CFrame.Angles(0, rad(f.turn), 0)
	end
	for _, f in b.flaps do
		local first = f.side == b.side
		local want = first and u > 0.4 and 0.15 or math.sin(t * 27 + f.side) > (first and 0 or 0.6) and 0.3 or 1.1
		f.much += (want - f.much) * (1 - math.exp(-24 * dt))
		f.weld.C0 = f.rest * CFrame.Angles(rad(10 + 34 * f.much * math.sin(t * (b.kind.Beat or 146) - f.late)), 0, 0)
	end
	if over then
		if not b.off then
			b.off = true
			for _, s in b.sockets do s.MaxFrictionTorque *= 4 end
			for _, f in b.flaps do
				f.weld:Destroy()
				f.socket.Enabled, f.part.CanCollide, f.part.Massless = true, true, false
				f.part.AssemblyLinearVelocity, f.part.AssemblyAngularVelocity = body.AssemblyLinearVelocity, body.AssemblyAngularVelocity
			end
			table.clear(b.flaps)
		end
		if t > lasts + 2.5 then b.dying = nil end -- they have run out
		return
	end
	local power = 1 - clamp((u - 0.86) / 0.14, 0, 1)
	-- dropped by the hit, caught, held a moment, sinking. Every cough lets it sag
	local rise = u < 0.14 and -7 or u < 0.42 and 5 or u < 0.62 and -1 or -6
	if u > 0.4 and math.sin(t * 31 + b.side) > 0.3 then rise -= 5 end
	local v = body.AssemblyLinearVelocity
	local hold = 1 - math.exp(-9 * dt)
	local push = Vector3.new(-v.X * hold * 0.25, (rise - v.Y) * hold, -v.Z * hold * 0.25)
	-- its shell leans, and it slips away to the side it leans to
	local lean = b.side * (6 + 42 * clamp((u - 0.4) / 0.5, 0, 1))
	local look = body.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.1 then look = Vector3.zAxis end
	local level = CFrame.lookAlong(Vector3.zero, look.Unit)
	push += level.RightVector * b.side * 16 * clamp((u - 0.45) / 0.4, 0, 1) * dt
	body:ApplyImpulse((push + Vector3.new(0, workspace.Gravity * dt, 0)) * b.mass * power)
	local up = (level * CFrame.Angles(rad(9 * math.sin(t * 8.3)), 0, rad(-lean + (10 - 4 * u) * math.sin(t * 11)))).UpVector
	local round = body.CFrame.UpVector:Cross(up) * 16 - Vector3.yAxis * b.side * rad(b.kind.Spin) * clamp((u - 0.35) / 0.55, 0, 1)
	body.AssemblyAngularVelocity += (round - body.AssemblyAngularVelocity) * (1 - math.exp(-32 * dt)) * power
end
-- The wing that came off. First it tumbles, then it hangs on the air: it swings from side to side, highest and most tilted at the ends, sinks slowly
-- and turns as it goes. Close to the ground it flattens out and lies down
local function drift(f, t, dt)
	if f.lies then return end
	local ease = clamp((t - 0.2) / 0.7, 0, 1)
	ease = ease * ease * (3 - 2 * ease)
	f.v = Vector3.new(f.v.X * math.exp(-2 * dt), f.v.Y + (-3.3 - f.v.Y) * (1 - math.exp(-3.4 * dt)), f.v.Z * math.exp(-2 * dt))
	f.at += f.v * dt
	f.sway += dt * 4.1
	f.way += dt * 0.35
	f.yaw += dt * f.turn
	local low = clamp(f.gap / 2.6, 0, 1)
	local s = math.sin(f.sway)
	local wide = 2.1 * ease * f.wide * (0.35 + 0.65 * low)
	local to = Vector3.new(math.cos(f.way), 0, math.sin(f.way))
	local spot = f.at + to * wide * s + Vector3.new(0, 0.75 * wide * s * s * low, 0)
	local was = f.part.Position
	-- a wall: it slides down along it. The ground: it is there
	local step = spot - was
	local wall = step.Magnitude > 0.001 and workspace:Raycast(was, step + step.Unit * 0.4, f.solid)
	if wall and wall.Normal.Y < 0.5 then
		f.at, f.v, f.wide, spot = Vector3.new(was.X, f.at.Y, was.Z), f.v * Vector3.yAxis, 0.15, Vector3.new(was.X, math.min(spot.Y, was.Y), was.Z)
	end
	local under = workspace:Raycast(spot + Vector3.new(0, 1, 0), Vector3.new(0, -7, 0), f.solid)
	f.gap = under and spot.Y - under.Position.Y or 9
	local flat = CFrame.fromAxisAngle(to:Cross(Vector3.yAxis), rad(42) * s * low * ease) * CFrame.fromAxisAngle(to, rad(15) * math.sin(f.sway * 0.63 + 1) * low) * CFrame.Angles(0, f.yaw, 0)
	if under and f.gap < 1.4 then
		-- the last bit it takes the slope of what it comes down on
		local up = under.Normal
		local axis = Vector3.yAxis:Cross(up)
		if axis.Magnitude > 0.01 then flat = CFrame.fromAxisAngle(axis.Unit, math.asin(clamp(axis.Magnitude, 0, 1)) * (1 - f.gap / 1.4)) * flat end
	end
	local pose = flat
	if ease < 1 then
		-- from how it sat on the body, once head over heels, into that
		if not f.off then f.offAxis, f.off = (f.from * flat.Rotation:Inverse()):ToAxisAngle() end
		pose = CFrame.fromAxisAngle(f.offAxis, f.off * (1 - ease)) * CFrame.fromAxisAngle(f.axis, math.pi * 2 * (1 - clamp(t / 0.9, 0, 1)) ^ 2) * flat
	end
	if f.gap < 0.12 and ease > 0.5 then
		f.lies = true
		spot = Vector3.new(spot.X, under.Position.Y + 0.12, spot.Z)
	end
	f.part.CFrame = CFrame.new(spot) * pose * f.rest
end
-- A heavy man shot dead on his feet: the legs still catch some of it, so the suit sinks onto its knees, then nothing holds it up
local function buckle(b, now, dt)
	local u = (now - b.born) / b.kind.Buckle
	local body, chest = b.plates[1], b.plates[2]
	if u >= 1 then
		b.buckling = nil
		-- on its knees, and over it goes, the way it was shot
		local over = Vector3.yAxis:Cross(b.way or body.CFrame.LookVector) * (b.kind.Over or 2.6)
		for _, p in b.plates do if p.Position.Y > body.Position.Y - 0.5 then p.AssemblyAngularVelocity += over end end
		return
	end
	local power = 1 - u ^ 3
	local v = body.AssemblyLinearVelocity
	local sink = u < 0.15 and 0 or b.kind.Sink or -4.5
	body:ApplyImpulse(Vector3.new(0, workspace.Gravity * dt + (sink - v.Y) * (1 - math.exp(-14 * dt)), 0) * b.mass * power * 0.9)
	-- the trunk stays up, swaying, while the knees go
	for _, p in { body, chest } do
		local up = p.CFrame.UpVector:Cross(Vector3.yAxis) * 14 + p.CFrame.RightVector * -0.9 * u
		p.AssemblyAngularVelocity += (up - p.AssemblyAngularVelocity) * (1 - math.exp(-38 * dt)) * power
	end
	if u > 0.12 then
		local across = body.CFrame.RightVector
		for name, turn in { UpperLegR = 3.2, UpperLegL = 2.5, LowerLegR = -3, LowerLegL = -2.5 } do
			local p = b.model:FindFirstChild(name)
			if p then p.AssemblyAngularVelocity += (across * turn - p.AssemblyAngularVelocity) * (1 - math.exp(-40 * dt)) end
		end
	end
end
-- She comes down on her own sack: it bursts between her ribs and the ground, and is gone
M.burst = nil -- set by whoever shows it: (where, how big)
local function press(b)
	local p = b.sack
	if not p or not p.Parent then b.sack = nil return end
	if not b.under then
		b.under = RaycastParams.new()
		b.under.RespectCanCollide = true
		b.under.FilterDescendantsInstances = { b.model, workspace.CurrentCamera, workspace:FindFirstChild("Drones") }
		for _, o in game:GetService("Players"):GetPlayers() do if o.Character then b.under:AddToFilter(o.Character) end end
	end
	local hit = workspace:Raycast(p.Position, Vector3.new(0, -p.Size.Y * 0.62, 0), b.under)
	if not hit then return end
	b.sack = nil
	if M.burst then M.burst(hit.Position, p.Size.X) end
	p:Destroy()
end
-- A bag of gas that dies
M.pop = nil -- set by whoever shows it: (where, kind, own). own: it blew itself up
local function swell(b, now)
	local kind, body = b.kind, b.plates[1]
	local t = now - b.born
	local u = t / kind.Pop
	if not b.bag then
		b.bag, b.pins = {}, {}
		-- one that blew itself up was swollen already
		for _, name in kind.Bag do local p = b.model:FindFirstChild(name) if p then b.bag[p] = p.Size * (b.own and 0.72 or 1) end end
		for _, s in b.sockets do if s.Attachment0.Parent == body then b.pins[s.Attachment0] = s.Attachment0.Position end end
	end
	local size
	if u < 1 then
		local s = 1 + 0.17 * u * u + 0.025 * u * math.sin(now * 74)
		size = Vector3.new(s, 1 + 0.8 * (s - 1), s)
	else
		if not b.popped then
			b.popped = true
			for _, name in kind.Out do local p = b.model:FindFirstChild(name) if p then p.Transparency = 1 end end
			-- nothing holds its legs up any more, so the skin sinks down between them
			for _, s in b.sockets do s.UpperAngle, s.MaxFrictionTorque = 125, s.MaxFrictionTorque * 0.08 end
			for i, p in b.plates do
				local out = p.Position - body.Position
				if i == 1 then
					p.AssemblyLinearVelocity += Vector3.new(0, 15, 0)
					p.AssemblyAngularVelocity += Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 7
				elseif out.Magnitude > 0.1 then
					p.AssemblyLinearVelocity += out.Unit * 17 + Vector3.new(0, 11, 0)
				end
			end
			if M.pop then M.pop(body.Position, kind, b.own) end
		end
		-- the skin falls in on itself, wrinkles once, and lies there
		local k = clamp((t - kind.Pop) / 0.3, 0, 1)
		local flat = 1 - (1 - k) ^ 3
		size = Vector3.new(1.17 - 0.21 * flat, 1.14 - 0.72 * flat + 0.07 * math.sin(k * 9) * (1 - k), 1.17 - 0.25 * flat)
		b.empty = k >= 1
	end
	if b.swelled and (b.swelled - size).Magnitude < 0.012 and not b.empty then return end
	b.swelled = size
	for p, was in b.bag do p.Size = was * size end
	for pin, was in b.pins do pin.Position = was * size end
end
local HOT, PALE = Color3.fromRGB(255, 58, 36), Color3.fromRGB(255, 236, 214)
local function burnDown(b, now, dt)
	local t, core, body = now - b.born, b.model:FindFirstChild("Core"), b.plates[1]
	local u = t / b.kind.Fuse
	if core then core.Color = math.sin(t * t * 30 + t * 14) > 0 and HOT or PALE end
	for _, f in b.fans do
		f.speed *= math.exp(-3.2 * dt)
		f.turn += f.speed * dt * (math.sin(t * 27) > 0.5 and 0.2 or 1)
		f.weld.C0 = f.rest * CFrame.Angles(0, rad(f.turn), 0)
	end
	-- it rattles where it lies, harder and harder
	body.AssemblyAngularVelocity += Vector3.new(math.sin(now * 61), 0, math.sin(now * 53)) * 26 * u * u * dt
end
-- Once a frame: only looks at the time
local last = os.clock()
-- Something big comes down: M.thud(where, dust), if anybody set it. And M.slam(where) if it was alive: a boss makes the ground shake
local function land(b)
	local body = b.plates[1]
	local v = body.AssemblyLinearVelocity.Y
	if (b.sank or 0) < -16 and v > b.sank + 9 then
		b.landed = true
		if M.thud then M.thud(body.Position - Vector3.new(0, body.Size.Y * 0.4, 0), b.kind.Thud) end
		if M.slam and b.kind.Bleeds then M.slam(body.Position) end
	end
	b.sank = math.min(v, (b.sank or 0) * 0.98)
end
-- One that never lived hits the ground, or has sunk down where it stood: M.fell(where, kind), if anybody set it. Once for each
local function settle(b, now)
	if b.dying and not b.off then return end -- its fans still hold it
	local body = b.plates[1]
	local v = body.AssemblyLinearVelocity.Y
	if (b.fell or 0) < -9 and v > b.fell + 6 or now - b.born > (b.kind.Dying or b.kind.Buckle or 0) + 0.9 then
		b.heard = true
		if M.fell then M.fell(body.Position, b.kind) end
	end
	b.fell = math.min(v, (b.fell or 0) * 0.98)
end
function M.step()
	local now = os.clock()
	local dt = clamp(now - last, 0, 0.05)
	last = now
	for i = #bodies, 1, -1 do
		local b = bodies[i]
		if b.dying then fight(b, now, dt) end
		if b.kind.Pop and not b.empty then swell(b, now) end
		if b.sack then press(b) end
		if b.feather then drift(b.feather, now - b.born, dt) end
		if b.kind.Thud and not b.landed then land(b) end
		if not b.heard and not b.kind.Bleeds then settle(b, now) end
		if b.buckling then buckle(b, now, dt) end
		if b.kind.Fuse then
			if now - b.born > b.kind.Fuse then remove(b) continue end
			burnDown(b, now, dt)
		end
		if not b.fading and now - b.born > M.LIFE + (b.kind.Dying or 0) then fade(b) end
		if b.fading then
			local u = (now - b.fading) / (b.root and b.kind.Slide or M.FADE)
			if u >= 1 then
				remove(b)
			elseif b.root then
				if not b.loose then
					b.loose = true
					for _, p in b.plates do p.CanCollide = false end
				end
				b.root.CFrame = b.rootAt - Vector3.new(0, b.kind.Deep * u * u, 0)
			else
				for _, p in b.all do p.LocalTransparencyModifier = u end
			end
		end
	end
end
function M.count() return #bodies end
function M.clear() while bodies[1] do remove(bodies[1]) end end
return M
