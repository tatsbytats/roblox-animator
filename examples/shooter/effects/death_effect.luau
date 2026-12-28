-- ReplicatedStorage.Saltline.DeathFX (client only)
-- Slow-motion death: the body flashes, falls away from the shot in slow motion and breaks into glowing shards,
-- starting at the wound. Only a local copy moves; the real character is just hidden. Nothing else in the game slows down.
--   DeathFX.play(character)     call once when they die
--   DeathFX.restore(character)  show the real character again (only needed if it is reused)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HitFX = require(script.Parent:WaitForChild("HitFX"))

local DeathFX = {}

-- Tune these (seconds, studs, degrees)
local FALL = 2.2 -- length of the slow-motion fall
local KICK, KICK_TIME = 0.22, 0.07 -- share of the fall that happens at full speed, just before time slows
local BACK, LIFT, TIP = 2.8, 0.7, 52 -- how far the body is thrown, how much it floats, how far it leans over
local BREAK_START, BREAK_SPREAD, BREAK_TIME = 0.5, 1.0, 0.35 -- first piece goes, time until the last one goes, time each takes
local SHARDS, SHARD_TEMPO = 9, 0.5 -- shards per body part, how slow they fly (1 = normal)
local HOT, RED = Color3.fromRGB(255, 226, 234), Color3.fromRGB(255, 18, 78)
-- Bend at each joint by the end of the fall: X forward, Z outward. "Spine" ones flip when falling forwards
local BENDS = {
	Head = { 24, 0, true }, UpperTorso = { 20, 0, true },
	LeftUpperArm = { 34, -30 }, RightUpperArm = { 26, 34 }, LeftLowerArm = { 24, 0 }, RightLowerArm = { 30, 0 },
	LeftUpperLeg = { 30, -6 }, RightUpperLeg = { 12, 8 }, LeftLowerLeg = { -42, 0 }, RightLowerLeg = { -24, 0 },
	LeftFoot = { -14, 0 }, RightFoot = { -18, 0 },
}

local hidden = setmetatable({}, { __mode = "k" }) :: { [Model]: { [Instance]: any } }
local bodies = {}

local function hide(character: Model)
	local was = {}
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then
			was[d] = { Transparency = d.Transparency, CanQuery = d.CanQuery }
			d.Transparency, d.CanQuery = 1, false
		elseif d:IsA("Decal") then
			was[d] = { Transparency = d.Transparency }
			d.Transparency = 1
		elseif d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") or d:IsA("Light") or d:IsA("BillboardGui") then
			was[d] = { Enabled = (d :: any).Enabled };
			(d :: any).Enabled = false
		end
	end
	hidden[character] = was
end

function DeathFX.restore(character: Model)
	for d, values in hidden[character] or {} do
		for k, v in values do (d :: any)[k] = v end
	end
	hidden[character], HitFX.bodies[character] = nil, nil
end

-- A frozen copy, plus how its parts hang together (parents before children)
local function copy(character: Model)
	local archivable = character.Archivable
	character.Archivable = true
	local clone = character:Clone()
	character.Archivable = archivable
	local root = clone and clone:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not clone or not root then return nil end

	local links = {}
	local function link(a: Instance?, b: Instance?, pivot: Vector3)
		if not a or not b then return end
		for _, l in { { a, b }, { b, a } } do
			links[l[1]] = links[l[1]] or {}
			table.insert(links[l[1]], { to = l[2], pivot = pivot })
		end
	end
	local parts, remove = {}, {}
	for _, d in clone:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		elseif d:IsA("AnimationConstraint") then
			if d.Attachment0 and d.Attachment1 then link(d.Attachment0.Parent, d.Attachment1.Parent, d.Attachment0.WorldPosition) end
		elseif d:IsA("JointInstance") then
			if d.Part0 then link(d.Part0, d.Part1, (d.Part0.CFrame * d.C0).Position) end
		elseif d:IsA("WeldConstraint") then
			if d.Part0 then link(d.Part0, d.Part1, d.Part0.Position) end
		end
		if d:IsA("LuaSourceContainer") or d:IsA("Constraint") or d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Sound") or d:IsA("Animator")
			or d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") or d:IsA("Light") or d:IsA("BillboardGui") or d:IsA("Highlight") or d:IsA("ForceField") then
			table.insert(remove, d)
		end
	end
	local order, seen = { { part = root } }, { [root] = true }
	local i = 1
	while order[i] do
		local from = order[i]
		for _, l in links[from.part] or {} do
			if not seen[l.to] then
				seen[l.to] = true
				table.insert(order, { part = l.to, parent = from, rest = from.part.CFrame:ToObjectSpace(l.to.CFrame), pivot = from.part.CFrame:PointToObjectSpace(l.pivot) })
			end
		end
		i += 1
	end
	for _, p in parts do
		if not seen[p] then table.insert(order, { part = p, parent = order[1], rest = root.CFrame:ToObjectSpace(p.CFrame), pivot = Vector3.zero }) end
		p.Anchored, p.CanCollide, p.CanTouch, p.Massless = true, false, false, true
	end
	return clone, root, order, remove
end

function DeathFX.play(character: Model)
	if hidden[character] or not character:IsDescendantOf(workspace) then return end
	local clone, root, order, remove = copy(character)
	if not clone then return end

	-- Marks already on the body move over to the copy
	local twins, mine, theirs = {}, clone:GetDescendants(), character:GetDescendants()
	if #mine == #theirs then
		for i, d in theirs do twins[d] = mine[i] end
	end
	HitFX.move(twins)
	for _, d in remove do d:Destroy() end
	local own = Players.LocalPlayer and Players.LocalPlayer.Character == character
	local hum = clone:FindFirstChildOfClass("Humanoid")
	if hum then -- kept only so shirts and pants still show
		hum.DisplayDistanceType, hum.HealthDisplayType = Enum.HumanoidDisplayDistanceType.None, Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.BreakJointsOnDeath, hum.EvaluateStateMachine = false, false
	end

	for _, o in order do
		o.clear = o.part.Transparency
		o.worn = o.part:FindFirstAncestor("Gear") ~= nil -- weapons on the body are many small parts: they get fewer shards
		o.decals = {}
		for _, d in o.part:GetChildren() do
			if d:IsA("Decal") then table.insert(o.decals, { d, d.Transparency }) end
		end
		if own then o.part.CanQuery = false end -- or the camera would bump into it
	end
	local glow = Instance.new("Highlight")
	glow.DepthMode, glow.FillColor, glow.OutlineColor = Enum.HighlightDepthMode.Occluded, HOT, RED
	glow.FillTransparency, glow.OutlineTransparency = 0, 0
	glow.Adornee, glow.Parent = clone, clone

	hide(character)
	clone.Name = "DeathBody"
	clone.Parent = workspace
	HitFX.bodies[character] = clone
	table.insert(bodies, { character = character, clone = clone, root = root, start = root.CFrame, order = order, glow = glow, age = 0, own = own })
end

-- Which way they fall and where they start to break. The shot can arrive a moment after the death, so this runs late
local function aim(b)
	local wound = HitFX.wounds[b.character] or HitFX.wounds[b.clone]
	if wound and os.clock() - wound.time > 0.5 then wound = nil end
	local way = wound and wound.direction or -b.start.LookVector
	way = Vector3.new(way.X, 0, way.Z)
	way = if way.Magnitude > 0.05 then way.Unit else -b.start.LookVector
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { b.clone, b.character }
	params.RespectCanCollide = true
	local wall = workspace:Raycast(b.start.Position, way * (BACK + 2), params)
	b.push = way * (if wall then math.max(0, wall.Distance - 2) else BACK)
	b.axis = Vector3.yAxis:Cross(way)
	b.spine = if way:Dot(b.start.LookVector) > 0.3 then -1 else 1
	local from = wound and wound.position or b.start.Position + Vector3.new(0, 0.8, 0)
	local far = 0.1
	for _, o in b.order do
		o.gap = (o.part.Position - from).Magnitude
		if o.clear < 0.95 then far = math.max(far, o.gap) end
	end
	for _, o in b.order do
		o.breakAt = BREAK_START + BREAK_SPREAD * math.min(1, o.gap / far) + HitFX.rng:NextNumber(0, 0.12)
		o.thrown = 0
	end
end

local function step(dt: number)
	for i = #bodies, 1, -1 do
		local b = bodies[i]
		b.age += dt
		if not b.clone.Parent then
			table.remove(bodies, i)
			continue
		end
		if not b.push then
			if b.age < 0.05 then continue end -- frozen on impact
			aim(b)
		end
		local t = b.age - 0.05
		-- a short kick at full speed, then time slows down
		local x = KICK * (1 - math.exp(-t / KICK_TIME)) + (1 - KICK) * math.min(1, t / FALL)
		local float = math.sin(math.min(1, x) * math.pi * 0.6) * LIFT
		local frame = CFrame.new(b.start.Position + b.push * x + Vector3.new(0, float, 0))
			* CFrame.fromAxisAngle(b.axis, math.rad(TIP) * x) * b.start.Rotation

		local parts, frames, left = {}, {}, false
		for _, o in b.order do
			if o.parent then
				local bend = BENDS[o.part.Name]
				local turn = if bend then CFrame.Angles(math.rad(bend[1] * (if bend[3] then b.spine else 1)) * x, 0, math.rad(bend[2]) * x) else CFrame.identity
				o.at = o.parent.at * CFrame.new(o.pivot) * turn * CFrame.new(-o.pivot) * o.rest
			else
				o.at = frame
			end
			table.insert(parts, o.part)
			table.insert(frames, o.at)
			if o.clear >= 0.95 or o.gone then continue end
			local k = math.clamp((b.age - o.breakAt) / BREAK_TIME, 0, 1)
			if k > 0 then
				local size: Vector3 = o.part.Size
				local want = math.ceil(k * math.clamp(math.round(SHARDS * (size.Magnitude / 2) ^ 0.7), 3, 14))
				if o.worn then want = math.min(want, if size.Magnitude > 2 then 5 else 1) end
				for _ = o.thrown + 1, want do
					local r = HitFX.rng
					local spot = o.at * (size * Vector3.new(r:NextNumber(-0.5, 0.5), r:NextNumber(-0.5, 0.5), r:NextNumber(-0.5, 0.5)))
					local out = spot - o.at.Position
					HitFX.shard(spot, (if out.Magnitude > 0.01 then out.Unit else Vector3.yAxis) + Vector3.new(0, 0.5, 0), b.push * 0.15, SHARD_TEMPO)
				end
				o.thrown = math.max(o.thrown, want)
				o.part.Transparency = o.clear + (1 - o.clear) * k
				for _, d in o.decals do d[1].Transparency = d[2] + (1 - d[2]) * k end
			end
			if k >= 1 then o.gone = true else left = true end
		end
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)

		-- white-hot flash, then a red glow that grows until the body is gone
		local cool = math.clamp(b.age / 0.3, 0, 1)
		b.glow.FillColor = HOT:Lerp(RED, cool)
		b.glow.FillTransparency = 0.85 * cool - 0.45 * math.clamp((b.age - BREAK_START) / BREAK_SPREAD, 0, 1)
		if not left then
			b.clone:Destroy()
			table.remove(bodies, i)
		end
	end
end

if RunService:IsRunning() and RunService:IsClient() then RunService.PreRender:Connect(step) end
return DeathFX

