-- DeflectFX (client only): the Breakwater cutting bullets out of the air. After the user's reference: every bullet gets its own cut, the
-- blade leaves a wide see-through fan with a round edge, a white-hot star where the two meet, long curved sparks and a few slow specks.
-- The bullet ends there: it does not bounce off (the user's choice). Everything is pooled; nothing is created during a fight.
--   local take = DeflectFX.guard(body, play)      body = whoever holds the sword, play(clip, fade, from) starts "BreakwaterCut1" and so on
--   take(from, way, kind, lead)                   a bullet arrives in `lead` seconds along `way`; kind = nil, "Heavy" or "Break"
--   DeflectFX.aim(root, from), DeflectFX.kind(broke, cost)   from and kind out of the server's "Block" message
--   DeflectFX.other(body, from, kind)             somebody else's sword: his own computer picks the cut, the fan and sparks wait for it to arrive
--   DeflectFX.tempo = 0.25                        slow motion
-- MovementAnimations plays your own cuts, SaltlineKit shows everybody else's.
local RunService = game:GetService("RunService")
local Saltline = game:GetService("ReplicatedStorage"):WaitForChild("Saltline")
local Sounds = require(Saltline:WaitForChild("Sounds")) :: any
local UI = require(Saltline:WaitForChild("UI")) :: any
local terrain = workspace.Terrain

local DeflectFX = { rng = Random.new(), tempo = 1 }

-- Tune these (seconds, studs)
DeflectFX.CROSS, DeflectFX.CUT = 2/30, 4/30 -- when the blade is in the bullet's path, and when the next cut may take over (as in 2_clips.luau)
local AGAIN = 0.45 -- after this long the sword is back in the guard and the figure of eight starts over
local GRIND, THROW = 0.14, 7/30 -- a sniper round scrapes on the blade this long; he sweeps it aside at THROW
local FAN_LIFE, EDGE_LIFE = 0.21, 0.07
local TURNED = math.rad(5) -- the fan gets a new piece whenever the blade has turned this far; each piece is an arc, so the edge stays round
local SPARKS, SPECKS = 12, 8
local SPARK_SPEED, SPARK_LIFE, SPARK_SPAN = NumberRange.new(20, 48), NumberRange.new(0.24, 0.44), 0.13
local SPECK_SPEED, SPECK_LIFE = NumberRange.new(5, 17), NumberRange.new(0.40, 0.80)
local DRAG, FALL = 4.6, 78
local HEAVY = 25 -- a hit that takes this much of the guard is met with both hands (Config: Block, Guard)
local LIGHT_POWER, LIGHT_RANGE, LIGHT_TIME = 4, 15, 0.12
local POOL = 140
-- one hue in steps, light to dark; the sparks are hot metal
local WHITE, LIGHT, MIDDLE, DEEP, DARK = Color3.fromRGB(242, 255, 252), Color3.fromRGB(166, 250, 236), Color3.fromRGB(86, 216, 198), Color3.fromRGB(30, 146, 138), Color3.fromRGB(10, 80, 86)
local HOT, GOLD, ORANGE = Color3.fromRGB(255, 238, 186), Color3.fromRGB(255, 190, 78), Color3.fromRGB(232, 104, 24)

-- Which way each cut moves (x right, y up, -z ahead) and how high its bullet comes in. They follow each other: each ends where the next begins
local CUTS = {
	{ name = "Cut1", push = Vector3.new(0.90, -0.34, -0.25), high = 3.20 }, { name = "Cut2", push = Vector3.new(-0.95, -0.04, -0.30), high = 2.24 },
	{ name = "Cut3", push = Vector3.new(0.72, 0.62, -0.25), high = 3.14 }, { name = "Cut4", push = Vector3.new(-0.94, 0.20, -0.30), high = 4.10 },
}
local SPECIAL = { Heavy = { name = "CutHeavy", push = Vector3.new(0.72, 0.50, -0.48), high = 3.80 }, Break = { name = "CutBreak", push = Vector3.new(0.66, 0.62, -0.42), high = 3.35 } }

local clock = 0
local idle, busy, soon, blades, lights = {}, {}, {}, {}, {}
local nextLight = 0

-- the fan in hard steps from the blade backwards: { from this share of its life, colour, how see-through }
local FAN = { { 0, LIGHT, 0.38 }, { 0.20, MIDDLE, 0.52 }, { 0.52, DEEP, 0.68 }, { 0.80, DARK, 0.84 } }
local EDGE = { { 0, WHITE, 0.05 }, { 0.55, LIGHT, 0.45 } }

local function streak()
	local s = table.remove(idle)
	if s then return s end
	if #busy >= POOL then return table.remove(busy, 1) end -- the oldest one
	local a, b, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
	a.Name, b.Name, a.Parent, b.Parent = "Deflect", "Deflect", terrain, terrain
	beam.Name, beam.Attachment0, beam.Attachment1, beam.FaceCamera, beam.Enabled = "Deflect", a, b, true, false
	beam.LightInfluence, beam.Segments, beam.Parent = 0, 7, terrain
	return { a = a, b = b, beam = beam }
end
local function put(s, look: ColorSequence, glow: number, bright: number)
	s.beam.Color, s.beam.LightEmission, s.beam.Brightness, s.beam.Transparency = look, glow, bright, NumberSequence.new(0)
	s.born, s.spark, s.star, s.fly = clock, nil, nil, nil
	table.insert(busy, s)
	return s
end
local function later(seconds: number, run: () -> ()) table.insert(soon, { at = clock + seconds, run = run }) end
DeflectFX.later = later
local TAIL_GOLD, TAIL_ORANGE = ColorSequence.new({ ColorSequenceKeypoint.new(0, ORANGE), ColorSequenceKeypoint.new(0.40, GOLD), ColorSequenceKeypoint.new(0.75, GOLD), ColorSequenceKeypoint.new(1, HOT) }), ColorSequence.new(ORANGE, GOLD)

-- the parts of a sword the effect uses, made ready once
local function bladeOf(body: Instance)
	local tip = body:FindFirstChild("Tip", true)
	local base = tip and tip.Parent and tip.Parent:FindFirstChild("Base")
	if not (tip and base and tip:IsA("Attachment")) then return nil end
	local b = blades[tip]
	if b then return b end
	-- inner, outer: which part of the blade draws it, 0 = guard, 1 = tip
	local function ribbon(inner: number, outer: number, life: number, look: any, glow: number, over: number) return { inner = inner, outer = outer, life = life, look = look, glow = glow, over = over, nodes = {}, spare = {} } end
	b = { tip = tip, base = base, off = 0, ribbons = { ribbon(0, 1, FAN_LIFE, FAN, 0.25, 0), ribbon(0.84, 1.01, EDGE_LIFE, EDGE, 0.8, 0.05) } }
	blades[tip] = b
	tip.Destroying:Once(function()
		blades[tip] = nil
		for _, r in b.ribbons do for _, list in { r.nodes, r.spare } do for _, n in list do n.a:Destroy() n.beam:Destroy() end end end
	end)
	return b
end

-- The fan. A node is where the blade was at one moment: its middle, the way it points, the way it moves. Between two nodes a flat beam
-- runs along the arc the blade went, as wide as the blade is long. The last node always sits on the blade itself.
local function node(r, at: Vector3, up: Vector3, wide: number)
	local n = table.remove(r.spare)
	if not n then
		local a, beam = Instance.new("Attachment"), Instance.new("Beam")
		a.Name, a.Parent = "Fan", terrain
		beam.Name, beam.FaceCamera, beam.Segments, beam.LightInfluence, beam.LightEmission, beam.ZOffset, beam.Attachment1, beam.Enabled, beam.Parent = "Fan", false, 8, 0, r.glow, r.over, a, false, terrain
		n = { a = a, beam = beam }
	end
	n.at, n.up, n.wide, n.born, n.way, n.came, n.first = at, up, wide, clock, nil, nil, false
	table.insert(r.nodes, n)
	return n
end
-- the ways the blade moves at both ends of the arc from p to q
local function arc(p, q): (Vector3?, Vector3?)
	local chord, axis = q.at - p.at, p.up:Cross(q.up)
	if chord.Magnitude < 1e-3 then return nil, nil end
	chord = chord.Unit
	if axis.Magnitude < 1e-3 then return chord, chord end
	local half = math.asin(math.clamp(axis.Magnitude, 0, 1)) / 2
	if p.up:Dot(q.up) < 0 then half = math.pi / 2 - half end
	return CFrame.fromAxisAngle(axis.Unit, -half) * chord, CFrame.fromAxisAngle(axis.Unit, half) * chord
end
local function place(n)
	local way = n.way or n.up:Cross(Vector3.yAxis)
	way -= n.up * way:Dot(n.up)
	if way.Magnitude < 1e-3 then way = n.up:Cross(Vector3.xAxis) end
	n.a.WorldCFrame = CFrame.fromMatrix(n.at, way.Unit, n.up)
end
local function drop(r, i: number)
	local n = table.remove(r.nodes, i)
	n.beam.Enabled = false
	table.insert(r.spare, n)
	if r.nodes[i] and i == 1 then r.nodes[1].first = true end
end
local function look(steps, life: number, old: number, new: number): (ColorSequence, NumberSequence)
	local colors, clears = {}, {}
	local function at(age: number) -- the step this age is in
		local k, now = age / life, steps[1]
		for _, s in steps do if k >= s[1] then now = s end end
		return now
	end
	local function key(k: number, s, gone: boolean?)
		table.insert(colors, ColorSequenceKeypoint.new(k, s[2]))
		table.insert(clears, NumberSequenceKeypoint.new(k, if gone then 1 else s[3]))
	end
	local span = math.max(old - new, 1e-4)
	key(0, at(old), old >= life)
	local last = 0
	for i = #steps + 1, 2, -1 do -- a hard border wherever one step ends inside this piece
		local age = if steps[i] then steps[i][1] * life else life
		local k = (old - age) / span
		if k > last + 0.02 and k < 0.98 then
			key(k - 0.004, steps[i] or steps[#steps], steps[i] == nil)
			key(k + 0.004, steps[i - 1])
			last = k
		end
	end
	key(1, at(new), new >= life)
	return ColorSequence.new(colors), NumberSequence.new(clears)
end
local function drawFan(b)
	local p, q = b.base.WorldPosition, b.tip.WorldPosition
	local long, up = (q - p).Magnitude, (q - p).Unit
	for _, r in b.ribbons do
		local at, wide, nodes = p:Lerp(q, (r.inner + r.outer) / 2), long * (r.outer - r.inner), r.nodes
		if clock < b.off then
			local n = nodes[#nodes]
			if not n or not r.on then
				node(r, at, up, wide).first = true
				n = node(r, at, up, wide)
			end
			r.on = true
			local before = nodes[#nodes - 1]
			n.at, n.up, n.wide, n.born = at, up, wide, clock
			local out, into = arc(before, n)
			if out and into then
				if before.first then before.way = out
				elseif before.came then
					if before.came:Dot(out) < -0.2 then -- the blade turned back: a new fan begins here
						n.beam.Enabled = false
						before = node(r, before.at, before.up, before.wide)
						before.first = true
						-- the new one belongs before the live node
						table.remove(nodes)
						table.insert(nodes, #nodes, before)
						before.way, before.born = out, clock
					else
						before.way = (before.came + out).Unit
					end
				end
				n.way, n.came = into, into
				place(before)
			end
			place(n)
			if before.up:Dot(up) < math.cos(TURNED) or (at - before.at).Magnitude > 1.2 then node(r, at, up, wide).way = n.way end
		else
			r.on = false
		end
		for i = #nodes, 1, -1 do -- whatever has faded goes back
			local n, after = nodes[i], nodes[i + 1]
			if clock - (if after and not after.first then after.born else n.born) >= r.life then drop(r, i) end
		end
		for i, n in nodes do
			local before = nodes[i - 1]
			if n.first or not before or (n.at - before.at).Magnitude < 0.01 then n.beam.Enabled = false continue end
			local chord = (n.at - before.at).Magnitude
			local bend = math.acos(math.clamp(before.a.WorldCFrame.RightVector:Dot(n.a.WorldCFrame.RightVector), -1, 1))
			local hand = chord * (if bend < 0.02 then 1/3 else 2/3 * math.tan(bend / 4) / math.sin(bend / 2)) -- a Bezier that follows a circle
			n.beam.Attachment0, n.beam.CurveSize0, n.beam.CurveSize1 = before.a, hand, hand
			n.beam.Width0, n.beam.Width1 = before.wide, n.wide
			n.beam.Color, n.beam.Transparency = look(r.look, r.life, clock - before.born, clock - n.born)
			n.beam.Enabled = true
		end
	end
end
local function swing(b, seconds: number)
	b.off = clock + seconds
end

-- The spot on the blade nearest to the bullet's line
local function meet(b, from: Vector3, way: Vector3): Vector3
	local p, q = b.base.WorldPosition, b.tip.WorldPosition
	local u, w = q - p, p - from
	local uu, uv, uw, vw = u:Dot(u), u:Dot(way), u:Dot(w), way:Dot(w)
	local d = uu - uv * uv
	return p + u * math.clamp(if d > 1e-3 then (uv * vw - uw) / d else 0.5, 0.12, 0.94)
end

local function sparks(at: Vector3, way: Vector3, push: Vector3, count: number, specks: number, power: number)
	local rng = DeflectFX.rng
	for i = 1, count + specks do
		local slow = i > count
		local s = put(streak(), if slow or i % 3 == 0 then TAIL_ORANGE else TAIL_GOLD, 0.45, if slow then 1.1 else 1.25)
		-- all around the hit, a little more the way the blade goes and away from him
		local out = (rng:NextUnitVector() + push * 0.45 - way * 0.35 + Vector3.yAxis * 0.22).Unit
		local fast = if slow then SPECK_SPEED else SPARK_SPEED
		local life = if slow then SPECK_LIFE else SPARK_LIFE
		s.spark, s.from, s.v = true, at + out * 0.12, out * rng:NextNumber(fast.Min, fast.Max) * power
		s.life, s.span, s.wide = rng:NextNumber(life.Min, life.Max), if slow then 0.022 else SPARK_SPAN * rng:NextNumber(0.75, 1.2), (if slow then 0.06 else rng:NextNumber(0.085, 0.15)) * math.sqrt(power)
		s.beam.Segments = if slow then 1 else 7
	end
end
local function star(at: Vector3, size: number)
	local rng, eye = DeflectFX.rng, workspace.CurrentCamera.CFrame
	local turn = rng:NextNumber(0, math.pi)
	for i = 1, 11 do -- four long deep ones behind, seven short white-hot ones in front
		local back = i <= 4
		local k = if back then turn + i * math.pi / 2 + rng:NextNumber(-0.25, 0.25) else turn + i * math.pi * 2 / 7 + rng:NextNumber(-0.3, 0.3)
		local s = put(streak(), if back then ColorSequence.new(MIDDLE, DEEP) else ColorSequence.new(WHITE, LIGHT), if back then 0.35 else 1, if back then 1.4 else 3)
		s.star, s.at = true, at - eye.LookVector * (if back then 0.1 else 0.25)
		s.out = eye.RightVector * math.cos(k) + eye.UpVector * math.sin(k)
		s.long, s.wide, s.life = (if back then rng:NextNumber(2.1, 3.3) else rng:NextNumber(0.8, 1.7)) * size, (if back then 0.62 else 0.50) * size, if back then 0.13 else 0.10
		s.beam.Segments, s.beam.CurveSize0, s.beam.CurveSize1 = 1, 0, 0
	end
	nextLight = nextLight % 3 + 1
	local l = lights[nextLight]
	if not l then
		local a, light = Instance.new("Attachment"), Instance.new("PointLight")
		a.Name, light.Color, light.Range, light.Shadows, light.Parent, a.Parent = "DeflectLight", LIGHT, LIGHT_RANGE, false, a, terrain
		l = { a = a, light = light }
		lights[nextLight] = l
	end
	l.a.WorldPosition, l.born, l.power = at - eye.LookVector * 0.5, clock, LIGHT_POWER * size
end

-- A flying bullet
local function fly(from: Vector3, way: Vector3, far: number, speed: number, long: number, wide: number, color: ColorSequence, done: (() -> ())?)
	local s = put(streak(), color, 0.6, 1.4)
	s.fly, s.from, s.way, s.far, s.speed, s.long, s.wide, s.done = true, from, way, far, speed, long, wide, done
	s.beam.Segments, s.beam.CurveSize0, s.beam.CurveSize1 = 1, 0, 0
end
-- for the floor: a shot as the game draws it, up to `to`
function DeflectFX.shot(from: Vector3, to: Vector3, speed: number, heavy: boolean?)
	fly(from, (to - from).Unit, (to - from).Magnitude, speed, speed * 0.03, if heavy then 0.34 else 0.16, ColorSequence.new(if heavy then UI.AMBER else UI.TEAL))
end
local function strike(b, body: Instance, from: Vector3, way: Vector3, push: Vector3, power: number, quiet: boolean)
	local at = meet(b, from, way)
	local far = (workspace.CurrentCamera.CFrame.Position - at).Magnitude
	local share = if far > 260 then 0.25 elseif far > 120 then 0.5 else 1
	star(at, 0.85 * math.sqrt(power))
	sparks(at, way, push, math.ceil(SPARKS * share * power), math.ceil(SPECKS * share * power), 0.85 + 0.15 * power)
	if not quiet then
		Sounds.at("Block", at, nil, if power > 1.5 then 0.8 else nil)
	end
end

-- What happens when blade and bullet meet
local function land(b, body: Model, cut, kind: string?, from: Vector3, way: Vector3, power: number, quiet: boolean)
	local root = (body.PrimaryPart or body:FindFirstChild("HumanoidRootPart")) :: BasePart
	if not root or not b.tip:IsDescendantOf(workspace) then return end -- put away or gone in between
	local push = root.CFrame:VectorToWorldSpace(cut.push)
	if kind == "Heavy" then
		strike(b, body, from, way, push, 1.9, quiet)
		for i = 1, 4 do later(i * GRIND / 4, function() sparks(meet(b, from, way), way, (push + Vector3.yAxis).Unit, 4, 1, 0.8) end) end
		later(THROW - DeflectFX.CROSS, function()
			swing(b, 0.12)
			sparks(meet(b, from, way), way, push, 8, 5, 1.1)
		end)
	else
		strike(b, body, from, way, push, if kind == "Break" then 2.1 else power, quiet)
		if kind == "Break" and not quiet then Sounds.at("GuardBreak", b.base.WorldPosition) end
	end
end

-- The server's "Block" message: where the shot came from, whether it broke the guard, how much of the guard it took
function DeflectFX.kind(broke: boolean?, cost: number?): string?
	return if broke then "Break" elseif cost and cost >= HEAVY then "Heavy" else nil
end
function DeflectFX.aim(root: BasePart, from: Vector3): (any) -> (Vector3, Vector3)
	return function(cut)
		local way = root.Position + Vector3.yAxis * (cut.high - 3) - from
		return from, if way.Magnitude > 0.5 then way.Unit else -root.CFrame.LookVector
	end
end

local others = setmetatable({}, { __mode = "k" }) :: any -- [character] = { cut, begun, waiting }
local cutOf: { [string]: any }? = nil -- [animation id] = which cut that is
function DeflectFX.other(body: Model, from: Vector3, kind: string?): boolean
	local humanoid, root = body:FindFirstChildOfClass("Humanoid"), body:FindFirstChild("HumanoidRootPart") :: BasePart?
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not (animator and root and bladeOf(body)) then return false end
	if not cutOf then
		local list, clips = {}, game:GetService("ReplicatedStorage"):FindFirstChild("MovementClips")
		for _, cut in { CUTS[1], CUTS[2], CUTS[3], CUTS[4], SPECIAL.Heavy, SPECIAL.Break } do
			for _, up in { "", "Up" } do
				local clip = clips and clips:FindFirstChild("Breakwater" .. cut.name .. up)
				local id = clip and clip:GetAttribute("AssetId")
				if id then list[id] = cut end
			end
		end
		cutOf = list
	end
	local w = others[body]
	local function flush(w)
		local b = bladeOf(body)
		for _, hit in w.waiting do
			if b and not hit.done then
				local at, way = DeflectFX.aim(root :: BasePart, hit.from)(w.cut)
				land(b, body, w.cut, hit.kind, at, way, 1, false)
			end
			hit.done = true
		end
		table.clear(w.waiting)
	end
	if not w then
		w = { cut = CUTS[1], begun = -10, waiting = {} }
		others[body] = w
		animator.AnimationPlayed:Connect(function(track: AnimationTrack)
			local cut = track.Animation and (cutOf :: any)[track.Animation.AnimationId]
			local b = cut and bladeOf(body)
			if not b then return end
			w.cut, w.begun = cut, clock
			swing(b, DeflectFX.CUT + 0.03)
			later(DeflectFX.CROSS, function() flush(w) end)
		end)
	end
	local hit = { from = from, kind = kind, done = false }
	table.insert(w.waiting, hit)
	if clock - w.begun > DeflectFX.CROSS and clock - w.begun < DeflectFX.CUT then
		flush(w) -- his blade is on its way through: it catches this one too
	else
		later(0.3, function() if not hit.done then flush(w) end end) -- no cut came: the sparks alone
	end
	return true
end

function DeflectFX.guard(body: Model, play: (string, number, number) -> ())
	local last, begun, held, single = 0, -10, -10, 0
	return function(from: any, way: any, kind: string?, lead: number, quiet: boolean?): any -- from: a place, or aim(cut) -> place, way
		local b = bladeOf(body)
		if not b then return CUTS[1] end
		local cut = kind and SPECIAL[kind]
		local since = clock - begun
		if not cut and (since < DeflectFX.CUT - 0.012 or clock < held) then
			-- the blade is still on its way through: it catches this one too
			local now = CUTS[math.max(last, 1)]
			if type(from) == "function" then from, way = from(now) end
			later(lead, function() land(b, body, now, nil, from, way, 0.8, quiet == true) end)
			return now
		end
		if not cut then
			if since > AGAIN then -- out of the guard: the first or the third one, both start near it
				single = 1 - single
				last = if single == 1 then 1 else 3
			else
				last = last % #CUTS + 1
			end
			cut = CUTS[last]
		else
			last, held = 0, clock + (if kind == "Heavy" then 0.40 else 0.9)
		end
		if type(from) == "function" then from, way = from(cut) end
		-- the clip starts so that the blade gets there together with the bullet
		local start = math.max(0, DeflectFX.CROSS - lead)
		begun = clock - start
		play("Breakwater" .. cut.name, 0.03, start)
		swing(b, DeflectFX.CUT + 0.03 - start)
		later(lead, function() land(b, body, cut, kind, from, way, 1, quiet == true) end)
		return cut
	end
end

-- where a spark is after t seconds, and how fast it goes: slowed by the air, pulled down
local SINK = Vector3.new(0, -FALL / DRAG, 0)
local function along(s, t: number): (Vector3, Vector3)
	local left = math.exp(-DRAG * t)
	return s.from + SINK * t + (s.v - SINK) * (1 - left) / DRAG, (s.v - SINK) * left + SINK
end
local TURN = CFrame.Angles(0, math.pi / 2, 0) -- a beam leaves an attachment along its X
local function step(dt: number)
	clock += dt * DeflectFX.tempo
	for i = #soon, 1, -1 do
		local s = soon[i]
		if clock >= s.at then
			table.remove(soon, i)
			s.run()
		end
	end
	local eye = workspace.CurrentCamera.CFrame.Position
	for i = #busy, 1, -1 do
		local s = busy[i]
		local t, gone = clock - s.born, false
		local beam = s.beam
		if s.spark then
			local k = t / s.life
			gone = k >= 1
			if not gone then
				local tail = math.max(0, t - s.span * (1 - 0.5 * k))
				local p, v = along(s, math.max(t, 0.004))
				local p0, v0 = along(s, tail)
				local third = (math.max(t, 0.004) - tail) / 3
				s.a.WorldCFrame, s.b.WorldCFrame = CFrame.lookAlong(p0, v0) * TURN, CFrame.lookAlong(p, v) * TURN
				beam.CurveSize0, beam.CurveSize1 = v0.Magnitude * third, v.Magnitude * third
				local wide = math.max(s.wide, (eye - p).Magnitude * 0.0011) * (1 - k * k)
				beam.Width0, beam.Width1 = wide * 0.15, wide
			end
		elseif s.star then
			local k = t / s.life
			gone = k >= 1
			if not gone then
				local open = 1 - (1 - math.min(1, k * 2.6)) ^ 2
				s.a.WorldPosition, s.b.WorldPosition = s.at + s.out * s.long * 0.5 * math.max(0, k - 0.45), s.at + s.out * s.long * (0.35 + 0.65 * open)
				beam.Width0, beam.Width1 = s.wide * (1 - k) ^ 0.7, 0
			end
		else
			local head, tail = math.min(s.far, t * s.speed), math.max(0, t * s.speed - s.long)
			gone = tail >= s.far
			if head >= s.far and s.done then
				local done = s.done
				s.done = nil
				done()
			end
			if not gone then
				local at = s.from + s.way * head
				s.a.WorldPosition, s.b.WorldPosition = s.from + s.way * tail, at
				local wide = math.clamp((eye - at).Magnitude * 0.0022, s.wide, 0.9)
				beam.Width0, beam.Width1 = wide * 0.4, wide
			end
		end
		beam.Enabled = not gone
		if gone then
			table.remove(busy, table.find(busy, s) or i)
			table.insert(idle, s)
		end
	end
	for _, b in blades do drawFan(b) end
	for _, l in lights do l.light.Brightness = l.power * math.max(0, 1 - (clock - l.born) / LIGHT_TIME) end
end
DeflectFX.count = function(): (number, number) return #busy, #idle end

if RunService:IsRunning() and RunService:IsClient() then RunService.PreRender:Connect(step) end
return DeflectFX
