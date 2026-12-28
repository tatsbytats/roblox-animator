-- SALTLINE first aid props: what the hands hold while a bandage goes on or the medkit is used, and the winding that stays on the left forearm.
-- Only a picture on this screen: nothing here can be hit. The clips Bandage, BandageProne, Medkit and MedkitProne have the same times.
--   local prop = AidProps.new(character, "Bandage" or "Medkit", lying)
--   prop.step(t)   every frame after the animation, t = seconds since it began
--   prop.stop()    broken off or done: the hands are empty at once, a finished winding stays on the arm for STAYS seconds
local V, rad = Vector3.new, math.rad
local Aid = {}
Aid.STAYS = 8
Aid.LENGTH = { Bandage = 2.5, Medkit = 5.5 }

local WHITE, CREAM, CORE = Color3.fromRGB(236, 233, 224), Color3.fromRGB(214, 208, 193), Color3.fromRGB(150, 128, 98)
local GREEN, DARK, METAL = Color3.fromRGB(38, 128, 96), Color3.fromRGB(38, 46, 46), Color3.fromRGB(176, 184, 186)
-- name = { size, color, shape }. Cylinders lie along X
local PARTS = {
	Roll = { V(0.44, 0.62, 0.62), WHITE, "Cylinder" }, Core = { V(0.46, 0.22, 0.22), CORE, "Cylinder" },
	Tape = { V(0.34, 0.26, 0.05), GREEN },
	Case = { V(1.30, 0.86, 0.36), GREEN }, Inside = { V(1.14, 0.70, 0.04), DARK }, Lid = { V(1.30, 0.86, 0.14), GREEN }, Seam = { V(1.34, 0.90, 0.05), DARK },
	Handle = { V(0.52, 0.09, 0.12), DARK }, HandleL = { V(0.09, 0.18, 0.12), DARK }, HandleR = { V(0.09, 0.18, 0.12), DARK },
	Cross1 = { V(0.50, 0.17, 0.03), WHITE }, Cross2 = { V(0.17, 0.50, 0.03), WHITE },
	Item1 = { V(0.40, 0.34, 0.34), WHITE, "Cylinder" }, Item2 = { V(0.24, 0.46, 0.16), METAL }, Item3 = { V(0.26, 0.30, 0.16), CREAM },
	Pad = { V(0.46, 0.14, 0.42), WHITE },
	Can = { V(0.62, 0.30, 0.30), WHITE, "Cylinder" }, Band = { V(0.22, 0.32, 0.32), GREEN, "Cylinder" }, Cap = { V(0.14, 0.18, 0.18), DARK, "Cylinder" },
}
-- When what happens. wind = the turns of the winding clip: { time, turns }
local WHEN = {
	Bandage = { roll = { 0.10, 2.13 }, stuck = 0.45, wind = { { 0.48, 0 }, { 0.75, 0.55 }, { 1.10, 1.3 }, { 1.45, 2.1 }, { 1.92, 3 } }, tape = 2.14, turns = 3 },
	Medkit = { roll = { 3.88, 5.15 }, stuck = 4.05, wind = { { 4.08, 0 }, { 4.51, 1 }, { 4.92, 2 } }, tape = 5.16, turns = 3, pad = { 0.98, 2.44 }, can = { 2.47, 3.85 }, mist = { { 2.86, 3.24 }, { 3.30, 3.66 } }, open = { 0.62, 0.80 }, shut = { 5.24, 5.34 }, out = { 0, 0.13 }, away = { 5.36, 5.50 } },
}
local function ease(k) k = math.clamp(k, 0, 1) return k * k * (3 - 2 * k) end
local function along(keys, t)
	for i = 2, #keys do local a, b = keys[i - 1], keys[i] if t <= b[1] then return a[2] + (b[2] - a[2]) * math.clamp((t - a[1]) / (b[1] - a[1]), 0, 1) end end
	return keys[#keys][2]
end
local function within(span, t) return span and t >= span[1] and t < span[2] end

-- Where everything is at t. limb(name) = CFrame and size of a body part. Returns { name = CFrame }, { name = scale }, the strip { from, to }, whether it sprays
function Aid.layout(kind, t, limb, lying)
	local w, at, scale = WHEN[kind], {}, {}
	local hand, hs = limb("RightHand")
	local arm, as = limb("LeftLowerArm")
	local fist = hand * CFrame.new(0, -hs.Y / 2, 0)
	local axis = CFrame.fromMatrix(Vector3.zero, arm.UpVector, arm.RightVector) -- X along the forearm
	local strip
	local turns = along(w.wind, t)
	-- the winding: one band after another, from the elbow to the wrist, each a bit askew
	for i = 1, w.turns do
		local k = math.clamp((turns * w.turns / w.wind[#w.wind][2] - i + 1) * 1.6, 0, 1)
		if t >= w.stuck and k > 0 then
			at["Wrap" .. i] = arm * CFrame.new(0, as.Y * (0.24 - 0.25 * (i - 1)), 0) * CFrame.Angles(rad(i % 2 == 0 and 5 or -5), 0, rad(i % 2 == 0 and -6 or 7))
		end
	end
	if within(w.roll, t) then
		local left = 1 - 0.32 * turns / w.wind[#w.wind][2] -- the roll gets thinner
		local middle = fist * V(0, -0.20, 0)
		at.Roll = CFrame.new(middle) * axis * CFrame.Angles(-turns * 9, 0, 0)
		at.Core = at.Roll
		scale.Roll = V(1, left, left)
		if t >= w.stuck then
			local seen = arm:PointToObjectSpace(middle)
			local y = as.Y * (0.24 - 0.25 * math.clamp(turns * w.turns / w.wind[#w.wind][2] - 0.5, 0, w.turns - 1))
			local x, z = math.clamp(seen.X, -as.X / 2, as.X / 2), math.clamp(seen.Z, -as.Z / 2, as.Z / 2)
			strip = { arm * V(x * 1.04, y, z * 1.04), middle }
		end
	end
	if t >= w.tape then -- on the side the hand pressed it on: the top
		local up = arm:VectorToObjectSpace(Vector3.yAxis)
		local side = if math.abs(up.X) > math.abs(up.Z) then V(math.sign(up.X), 0, 0) else V(0, 0, math.sign(up.Z))
		at.Tape = side
	end
	if kind == "Medkit" then
		local case
		if lying then
			case = limb("HumanoidRootPart") * CFrame.new(1.35, 0.26 - (if type(lying) == "number" then lying else 3), -1.95) * CFrame.Angles(rad(90), 0, 0) -- flat on the ground beside his right hand
			local k = ease((t - w.out[1]) / 0.13) * (1 - ease((t - w.away[1]) / 0.12))
			scale.all = 0.2 + 0.8 * k
		else
			local chest, cs = limb("UpperTorso")
			local belly = CFrame.new(-0.05, -cs.Y / 2 + 0.32, -cs.Z / 2 - 0.24) * CFrame.Angles(rad(-6), 0, 0)
			local hip = CFrame.new(-cs.X / 2 - 0.30, -cs.Y / 2 - 0.25, 0.30) * CFrame.Angles(0, rad(90), rad(20))
			local k = ease((t - w.out[1]) / (w.out[2] - w.out[1])) * (1 - ease((t - w.away[1]) / (w.away[2] - w.away[1])))
			case = chest * hip:Lerp(belly, k)
		end
		local s = scale.all or 1
		local open = ease((t - w.open[1]) / (w.open[2] - w.open[1])) * (1 - ease((t - w.shut[1]) / (w.shut[2] - w.shut[1])))
		at.Case = case
		at.Seam = case * CFrame.new(0, 0, -0.18 * s)
		at.Handle, at.HandleL, at.HandleR = case * CFrame.new(0, 0.58 * s, 0), case * CFrame.new(-0.22 * s, 0.50 * s, 0), case * CFrame.new(0.22 * s, 0.50 * s, 0)
		-- the front swings down on its lower edge
		local lid = case * CFrame.new(0, -0.43 * s, -0.20 * s) * CFrame.Angles(rad(-112 * open), 0, 0) * CFrame.new(0, 0.43 * s, -0.07 * s)
		at.Lid, at.Cross1, at.Cross2 = lid, lid * CFrame.new(0, 0, -0.08 * s), lid * CFrame.new(0, 0, -0.08 * s)
		if open > 0.02 then
			at.Inside = case * CFrame.new(0, 0, -0.19)
			at.Item1, at.Item2, at.Item3 = case * CFrame.new(-0.32, 0.05, -0.24), case * CFrame.new(0.06, 0, -0.24), case * CFrame.new(0.38, -0.06, -0.24)
			if t >= w.roll[1] and t < w.shut[2] then at.Item1 = nil end
		end
		if within(w.pad, t) then -- its flat side to the arm
			local x, to = arm.UpVector, arm.Position - fist.Position
			at.Pad = CFrame.fromMatrix(fist * V(0, -0.10, 0), x, (to - x * to:Dot(x)).Unit)
		end
		if within(w.can, t) then
			-- upright in the fist until it sprays, then its nozzle looks at the arm
			local middle = fist * V(0, -0.16, 0)
			local aim = (arm.Position - middle)
			local k = ease((t - 2.78) / 0.10) * (1 - ease((t - 3.68) / 0.10))
			local dir = Vector3.yAxis:Lerp(aim.Unit, k * 0.85).Unit
			local can = CFrame.lookAlong(middle, dir) * CFrame.Angles(0, rad(90), 0) -- X = the way the nozzle is
			at.Can, at.Band, at.Cap = can, can, can * CFrame.new(0.37, 0, 0)
			at.Can, at.Band = can, can * CFrame.new(-0.06, 0, 0)
		end
	end
	local mist = false
	for _, span in w.mist or {} do if within(span, t) then mist = true end end
	return at, scale, strip, mist
end
Aid.PARTS = PARTS

function Aid.new(character, kind, lying)
	for _, old in character:GetChildren() do if old.Name == "AidProps" then old:Destroy() end end -- the last winding, if it is still on the arm
	local folder = Instance.new("Model")
	folder.Name = "AidProps"
	local hum, body = character:FindFirstChildOfClass("Humanoid"), character:FindFirstChild("HumanoidRootPart")
	if lying and hum and body then lying = hum.HipHeight + body.Size.Y / 2 end -- how far the ground is under the middle, on longer and shorter legs
	local parts, welds = {}, {}
	local function make(name, size, color, shape)
		local p = Instance.new("Part")
		p.Name, p.Size, p.Color, p.Material = name, size, color, Enum.Material.SmoothPlastic
		if shape then p.Shape = Enum.PartType[shape] end
		p.CanCollide, p.CanTouch, p.CanQuery, p.Massless, p.Anchored, p.CastShadow, p.Transparency = false, false, false, true, false, false, 1
		local w = Instance.new("Weld")
		w.Part1, w.Parent = p, p
		parts[name], welds[name] = p, w
		p.Parent = folder
	end
	-- what each thing hangs on. The rest is in the right fist
	local ON = { Case = "UpperTorso", Inside = "UpperTorso", Lid = "UpperTorso", Seam = "UpperTorso", Handle = "UpperTorso", HandleL = "UpperTorso", HandleR = "UpperTorso", Cross1 = "UpperTorso", Cross2 = "UpperTorso",
		Item1 = "UpperTorso", Item2 = "UpperTorso", Item3 = "UpperTorso", Tape = "LeftLowerArm", Wrap1 = "LeftLowerArm", Wrap2 = "LeftLowerArm", Wrap3 = "LeftLowerArm" }
	for name, v in PARTS do
		local kit = ON[name] == "UpperTorso" or name == "Pad" or name == "Can" or name == "Band" or name == "Cap"
		if kind == "Medkit" or not kit then make(name, v[1], v[2], v[3]) end
	end
	local arm = character:FindFirstChild("LeftLowerArm")
	if not arm or not character:FindFirstChild("RightHand") or not character:FindFirstChild("UpperTorso") then folder:Destroy() return { step = function() end, stop = function() end, clear = function() end } end -- not an R15 body
	for i = 1, 3 do make("Wrap" .. i, V(arm.Size.X + 0.09, arm.Size.Y * 0.27, arm.Size.Z + 0.09), i == 2 and CREAM or WHITE) end
	-- the strip between the roll and the arm
	local a, b, strip = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
	a.Name, b.Name, a.Parent, b.Parent = "Stuck", "Rolled", arm, parts.Roll
	strip.Name, strip.Attachment0, strip.Attachment1, strip.FaceCamera, strip.Segments = "Strip", a, b, true, 1
	strip.Width0, strip.Width1, strip.Color, strip.LightInfluence, strip.LightEmission, strip.Transparency, strip.Enabled = 0.30, 0.38, ColorSequence.new(WHITE), 1, 0, NumberSequence.new(0), false
	strip.Parent = folder
	-- the spray: a short soft cone, thin enough to see the arm through it
	local spray
	if parts.Cap then
		local nozzle = Instance.new("Attachment")
		nozzle.Name, nozzle.Position, nozzle.Axis, nozzle.Parent = "Nozzle", V(0.08, 0, 0), Vector3.xAxis, parts.Cap
		spray = Instance.new("ParticleEmitter")
		spray.Name, spray.Texture, spray.EmissionDirection = "Spray", "rbxasset://textures/particles/smoke_main.dds", Enum.NormalId.Right
		spray.Rate, spray.Lifetime, spray.Speed, spray.Drag, spray.SpreadAngle = 46, NumberRange.new(0.16, 0.34), NumberRange.new(4.5, 6.5), 5, Vector2.new(11, 11)
		spray.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.10), NumberSequenceKeypoint.new(0.4, 0.42, 0.08), NumberSequenceKeypoint.new(1, 0.85, 0.15) })
		spray.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.35, 0.62), NumberSequenceKeypoint.new(1, 1) })
		spray.Color = ColorSequence.new(Color3.fromRGB(240, 252, 248), Color3.fromRGB(178, 226, 214))
		spray.Rotation, spray.RotSpeed, spray.LightInfluence, spray.LightEmission, spray.LockedToPart, spray.Enabled = NumberRange.new(0, 360), NumberRange.new(-90, 90), 1, 0.1, false, false
		spray.Parent = nozzle
	end
	folder.Parent = character

	local base, taped, over = {}, nil, false
	for name, p in parts do base[name] = p.Size end
	local function limb(name) local p = character:FindFirstChild(name) if p then return p.CFrame, p.Size end return character:GetPivot(), Vector3.one end
	local prop = {}
	function prop.step(t)
		if over then return end
		local at, scale, line, mist = Aid.layout(kind, t, limb, lying)
		if typeof(at.Tape) == "Vector3" then
			taped = taped or at.Tape
			local s = arm.Size
			at.Tape = arm.CFrame * CFrame.new(taped * V(s.X / 2 + 0.06, 0, s.Z / 2 + 0.06)) * CFrame.lookAlong(Vector3.zero, taped, Vector3.yAxis) * CFrame.Angles(0, 0, rad(90))
		end
		for name, p in parts do
			local cf = at[name]
			p.Transparency = cf and 0 or 1
			if not cf then continue end
			local part0 = character:FindFirstChild(lying and ON[name] == "UpperTorso" and "HumanoidRootPart" or ON[name] or "RightHand")
			local w, k = welds[name], scale[name] or (ON[name] == "UpperTorso" and scale.all and Vector3.one * scale.all) or Vector3.one
			local size = base[name] * k
			if not p.Size:FuzzyEq(size, 1e-3) then p.Size = size end
			if w.Part0 ~= part0 then w.Part0 = part0 end
			w.C0 = part0.CFrame:ToObjectSpace(cf)
		end
		strip.Enabled = line ~= nil
		if line then a.Position = arm.CFrame:PointToObjectSpace(line[1]) end
		if spray then spray.Enabled = mist end
	end
	function prop.stop()
		if over then return end
		over = true
		local done = taped ~= nil
		strip.Enabled = false
		if spray then spray.Enabled = false end
		for name, p in parts do if ON[name] ~= "LeftLowerArm" or not done then p:Destroy() end end
		if not done then folder:Destroy() return end
		task.delay(Aid.STAYS, function()
			for _ = 1, 10 do for _, p in folder:GetChildren() do if p:IsA("BasePart") then p.Transparency += 0.1 end end task.wait(0.04) end
			folder:Destroy()
		end)
	end
	function prop.clear() over = true folder:Destroy() end
	return prop
end
return Aid
