-- Clean effects for @SCENE@, made from the @PACKS@ mesh flipbooks. Run in Edit mode, after the scene is built.
-- Needs those folders in ReplicatedStorage. Builds ReplicatedStorage.@SCENE@VFX: one timing module and one client script. Re-running replaces only that folder.
-- Off switches on the scene: Effects (everything), CameraShake, ScreenTone.
local SCENE = "@SCENE@"
local storage = game:GetService("ReplicatedStorage")
local scene = assert(workspace:FindFirstChild(SCENE), "Build " .. SCENE .. " first")
for name in ("@PACKS@"):gmatch("%w+") do assert(storage:FindFirstChild(name), "ReplicatedStorage." .. name .. " is missing") end
local old = storage:FindFirstChild(SCENE .. "VFX")
assert(not old or old:GetAttribute("MovementStudy"), "ReplicatedStorage already has another " .. SCENE .. "VFX")
local folder = Instance.new("Folder")
folder.Name = SCENE .. "VFX"
folder:SetAttribute("Scene", SCENE)
folder:SetAttribute("MovementStudy", true)
if storage:FindFirstChild("ArcSix") and "@PACKS@" == "ArcSix" then folder:SetAttribute("Palette", old and old:GetAttribute("Palette") or "Fight") end -- "Original" = the pack's own colours
local module = Instance.new("ModuleScript")
module.Name = "TimedEffects"
module.Source = [==[
--!strict
-- The picture at any clip time depends only on that time, so slow motion, seeking and looping always match the animation.
-- CUES: t = clip seconds, life = seconds on screen. Positions and directions are relative to fighter A's root part.
local Effects = {}
local storage = game:GetService("ReplicatedStorage")
local folder = script.Parent
local PACKS = {}
for name in ("@PACKS@"):gmatch("%w+") do table.insert(PACKS, storage:WaitForChild(name)) end
local V = Vector3.new
local FLOOR = -3
local function hex(ink: string, edge: string, core: string) return { Ink = Color3.fromHex(ink), Edge = Color3.fromHex(edge), Halo = Color3.fromHex(edge), Core = Color3.fromHex(core), Paint = Color3.fromHex(edge), Veil = Color3.fromHex(edge) } end
local PALETTE: { [string]: any } = {
	gold = hex("0c0a08", "ff9a00", "fffae1"),  -- the swordsman
	magic = hex("140a3c", "5a3cff", "eef4ff"), -- the mage
	moon = hex("f2f3ff", "5a3cff", "eef4ff"),  -- pale rock, burning cracks, white cut face
	blue = hex("10306e", "2a8cff", "eaf6ff"),  -- the plain enemy
}
local OWN: { [string]: any } = { -- ArcSix in its own colours, when the folder's Palette attribute is "Original"
	Razorfold = hex("26051c", "ff123c", "fff0eb"), Undertow = hex("174fc3", "13baff", "dcffff"), Ricochet = hex("b72503", "ff8e00", "fff5af"),
	Wildfire = hex("ad0917", "ff5000", "fff49b"), Gale = hex("096473", "21eeb6", "e3ffff"), Pulsar = hex("3d139d", "b02aff", "fff1ff") }
local FIRST_ARC = (CFrame.Angles(0, -0.22, 0) * CFrame.Angles(0.24, 0, 0) * CFrame.Angles(0, 0, 0.65)):Inverse() -- lays Razorfold's first arc flat on the blade's path
local HALO = 0.78 -- transparency of the soft glow
local VEIL = 0.5 -- of the thin paint in the torn ink meshes (Rupture, InkOrb)

type Cue = { [string]: any }
Effects.CUES = {
--%CUES%
} :: { Cue }

-- z along `out`, x along `across`
local function frame(at: Vector3, across: Vector3, out: Vector3): CFrame
	local z = out.Unit
	local side = across - z * across:Dot(z)
	if side.Magnitude < 1e-3 then side = if math.abs(z.X) > 0.9 then Vector3.yAxis else Vector3.xAxis side -= z * side:Dot(z) end
	local x = side.Unit
	return CFrame.fromMatrix(at, x, z:Cross(x), z)
end

function Effects.new(scene: Instance)
	local A, B = scene:WaitForChild(scene:GetAttribute("RigA") :: string) :: any, scene:WaitForChild(scene:GetAttribute("RigB") :: string) :: any
	local root = A:WaitForChild("HumanoidRootPart").CFrame :: CFrame
	local host = Instance.new("Folder")
	host.Name = "FightFXHost"
	host.Parent = workspace

	-- every mesh once, with its place relative to the effect's own origin
	local source: { [string]: any } = {}
	for _, pack in PACKS do for _, model in pack:GetChildren() do
		local poses: { any } = {}
		for _, p in model:GetDescendants() do
			local n = p.Name:match("(%d%d)_%a+$")
			for i = #poses + 1, tonumber(n) or 0 do poses[i] = {} end
		end
		for _, p in model:GetDescendants() do
			local n, layer = p.Name:match("(%d%d)_(%a+)$")
			if n and p:IsA("MeshPart") then poses[tonumber(n)][layer] = { mesh = p, at = p.CFrame, size = p.Size, spare = {} } end
		end
		source[model.Name] = poses
	end end
	-- Meshes stay in the world, tiny and inside the floor, while unused. A mesh that is only parented when needed shows up some frames late
	local parked = root * CFrame.new(0, FLOOR - 4, 0)
	local function park(p: MeshPart)
		p.Size, p.CFrame, p.Transparency = V(0.05, 0.05, 0.05), parked, 0
	end
	local function fresh(slot: any): MeshPart
		local p = slot.mesh:Clone()
		park(p)
		p.Parent = host
		return p
	end
	-- as many copies of each pose as are ever on screen together
	-- c.draw = seconds to run through the poses once, then hold the last (the seals). c.pin = one pose all the time
	local function poseAt(c: Cue, age: number): number
		local n = #source[c.name]
		if c.pin then return c.pin end
		if c.bounce then -- c.draw seconds up to pose c.from, then back and forth between c.from and c.upto, c.bounce poses a second
			local intro = c.draw or 0
			if age < intro then return 1 + math.floor(age / intro * (c.from - 1)) end
			local m = c.upto - c.from
			local p = math.floor((age - intro) * c.bounce) % (2 * m)
			return c.from + (if p > m then 2 * m - p else p)
		end
		if c.from then return c.from + math.min(math.floor(age / c.life * (c.upto - c.from + 1)), c.upto - c.from) end
		if c.draw then return math.clamp(math.floor(age / c.draw * n) + 1, 1, n) end
		return math.floor(age / c.life * n * (c.loops or 1)) % n + 1
	end
	local windows: { [string]: { { any } } } = {}
	for _, c in Effects.CUES do
		if c.fx ~= "mesh" then continue end
		local n = #source[c.name]
		local function on(i, a, b) local key = c.name .. i windows[key] = windows[key] or {} table.insert(windows[key], { c.t + a, c.t + b }) end
		if c.pin then on(c.pin, 0, c.life)
		elseif c.from then
			local start, pose = 0, poseAt(c, 0)
			for k = 1, math.ceil(c.life * 120) do
				local now = poseAt(c, k / 120)
				if now ~= pose then on(pose, start, k / 120) start, pose = k / 120, now end
			end
			on(pose, start, c.life)
		elseif c.draw then for i = 1, n do on(i, (i - 1) / n * c.draw, if i == n then c.life else i / n * c.draw) end
		else local all = n * (c.loops or 1) for k = 0, all - 1 do on(k % n + 1, k / all * c.life, (k + 1) / all * c.life) end end
	end
	for name, poses in source do for i, pose in poses do
		local most, list = 0, windows[name .. i] or {}
		for _, a in list do
			local n = 0
			for _, b in list do if b[1] <= a[1] + 0.02 and b[2] >= a[1] - 0.02 then n += 1 end end
			most = math.max(most, n)
		end
		for _ = 1, most do for _, slot in pose do table.insert(slot.spare, fresh(slot)) end end
	end end

	type Live = { step: (age: number) -> (), stop: () -> () }
	local make: { [string]: (Cue, number) -> Live } = {}

	-- one flipbook. c.at + c.across + c.out place it, c.size is a number or a Vector3, c.to = where it flies,
	-- c.grow = seconds to stretch out along z, c.tip = ride on the staff's crystal
	-- c.ease "i" | "o" = how it flies, c.spin = degrees a second round its own up axis, c.tumble = the same round z, c.fade = seconds to fade out
	-- c.ride = "A" | "B": c.at is an offset from that fighter's hips.  c.wear = c.at in the chest's own frame, turning with the body
	-- c.between = a beam from the crystal to the katana, wherever they are.  c.split = what is left of it behind the blade
	-- c.span + c.base = a mesh stretched along its own y, from `at` along `out`, c.len studs long (or as far as the katana).  c.cut = Razorfold laid on the cut
	-- c.lean = degrees, for c.wear
	-- c.face = always turned to the camera, tip up, or trailing behind when it flies. c.back = studs pushed away from the camera, to stand behind a body
	function make.mesh(c)
		local poses, colors = source[c.name], if folder:GetAttribute("Palette") == "Original" then OWN[c.name] or PALETTE[c.color] else PALETTE[c.color]
		local size = if typeof(c.size) == "number" then V(c.size, c.size, c.size) else c.size
		local held, shown = {} :: { any }, 0
		local staff, sword = B:FindFirstChild("SwordRoot", true), A:FindFirstChild("SwordRoot", true)
		local rider = if c.ride or c.wear then (if (c.ride or c.wear) == "A" then A else B)[if c.wear then "UpperTorso" else "LowerTorso"] else nil
		local function clear()
			for _, h in held do park(h[1]) table.insert(h[2].spare, h[1]) end
			table.clear(held)
		end
		return {
			step = function(age)
				local i, k = poseAt(c, age), age / c.life
				if i ~= shown then
					clear()
					shown = i
					for layer, slot in poses[i] do
						local p = table.remove(slot.spare) or fresh(slot)
						p.Color = colors[layer]
						table.insert(held, { p, slot, layer })
					end
				end
				local u = if c.ease == "i" then k * k elseif c.ease == "o" then 1 - (1 - k) ^ 2.6 else k
				local at, out = if c.to then c.at:Lerp(c.to, u) else c.at, c.out
				local s = size * (if c.swell then c.swell + (1 - c.swell) * (1 - (1 - k) ^ 2) else 1)
				if c.tip then at = root:PointToObjectSpace(staff.CFrame * V(0, @TIP@, 0)) end
				if c.between or c.split then
					local p, q = root:PointToObjectSpace(staff.CFrame * V(0, @TIP@, 0)), root:PointToObjectSpace(sword.CFrame * V(0, @BLADE@, 0))
					if c.split then at, out = q, (q - p).Unit + c.split else at, out = p, q - p s = if c.span then V(s.X, (q - p).Magnitude / c.span, s.Z) else V(s.X, s.Y, (q - p).Magnitude / 30) end
				end
				if rider and c.ride then at += root:PointToObjectSpace(rider.Position) end
				local cf = if c.wear then rider.CFrame * CFrame.new(c.at) else root * frame(at, c.across, out)
				if c.lean then cf *= CFrame.Angles(math.rad(c.lean.X), math.rad(c.lean.Y), math.rad(c.lean.Z)) end
				if c.cut then cf *= FIRST_ARC end
				if c.face then
					local eye = host:GetAttribute("Eye") or workspace.CurrentCamera.CFrame.Position
					local see = if (eye - cf.Position).Magnitude > 0.1 then (eye - cf.Position).Unit else Vector3.zAxis
					local up = if c.to and (c.to - c.at).Magnitude > 0.1 then -root:VectorToWorldSpace((c.to - c.at).Unit) else Vector3.yAxis
					up -= see * up:Dot(see)
					if up.Magnitude < 0.25 then up = Vector3.yAxis - see * see.Y end
					if up.Magnitude < 0.01 then up = Vector3.xAxis end
					up = up.Unit
					cf = CFrame.fromMatrix(cf.Position - see * (c.back or 0), up:Cross(see), up, see)
				end
				if c.span then
					if c.len then s = V(s.X, c.len / c.span, s.Z) end
					if c.grow then s = V(s.X, s.Y * math.clamp(age / c.grow, 0.05, 1), s.Z) end
					cf *= CFrame.Angles(math.pi / 2, 0, 0) * CFrame.new(0, -c.base * s.Y, 0)
				end
				if c.spin or c.tumble then cf *= CFrame.Angles(0, math.rad((c.spin or 0) * age), math.rad((c.tumble or 0) * age * k)) end
				if c.grow and not c.span then s = V(s.X, s.Y, s.Z * math.clamp(age / c.grow, 0.05, 1)) end
				local fade = if c.fade then math.clamp((age - c.life) / c.fade + 1, 0, 1) else math.clamp((k - 0.8) / 0.2, 0, 1) ^ 2
				if c.opens then s = V(s.X * (1 + c.opens * fade), s.Y, s.Z * (1 + c.opens * fade)) end
				for _, h in held do
					local slot = h[2]
					h[1].Size = slot.size * s
					h[1].CFrame = cf * CFrame.new(slot.at.Position * s) * slot.at.Rotation
					h[1].Transparency = if h[3] == "Halo" then HALO + (1 - HALO) * fade elseif h[3] == "Veil" then VEIL + (1 - VEIL) * fade else fade * (if c.fade then 1 else 0.8)
				end
			end,
			stop = clear,
		}
	end
	-- frozen copies of the body, left behind by the fast moves
	function make.ghost(c)
		local box, copies = Instance.new("Folder"), {}
		for _, d in (if c.who == "A" then A else B):GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				local p = d:Clone()
				p:ClearAllChildren()
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
				p.Material, p.Parent = Enum.Material.SmoothPlastic, box
				p.Color = PALETTE[c.color][if c.who == "A" then "Ink" else "Edge"]
				table.insert(copies, p)
			end
		end
		box.Parent = host
		return { step = function(age) for _, p in copies do p.Transparency = if age < 0.04 then 1 else 0.45 + 0.55 * age / c.life end end, stop = function() box:Destroy() end }
	end
	-- impact frames: a body goes white-hot, then flat dark with a bright edge. c.color = who hit
	function make.flash(c)
		local h, col = Instance.new("Highlight"), PALETTE[c.color]
		h.DepthMode, h.Adornee, h.FillTransparency, h.OutlineTransparency = Enum.HighlightDepthMode.Occluded, if c.who == "A" then A else B, 0, 0
		h.Parent = host
		return { step = function(age)
			local first = age < c.life * 0.5
			h.FillColor, h.OutlineColor = if first then col.Core else col.Ink, if first then col.Ink else col.Edge
		end, stop = function() h:Destroy() end }
	end
	function make.light(c)
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Transparency, p.Size, p.CFrame = true, false, false, false, 1, V(0.1, 0.1, 0.1), root * CFrame.new(c.at)
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Shadows, l.Parent = PALETTE[c.color].Edge, c.size, false, p
		p.Parent = host
		return { step = function(age) l.Brightness = c.power * (1 - age / c.life) ^ 2 end, stop = function() p:Destroy() end }
	end
	-- slabs of floor kicked up in a crater, sinking back at the end
	function make.rocks(c, seed)
		local rng, box, list = Random.new(seed * 97), Instance.new("Folder"), {}
		for i = 1, c.n do
			local s = c.size * rng:NextNumber(0.6, 1.4)
			local p = Instance.new("Part")
			p.Size, p.Color, p.Material = V(s * 1.5, s * 0.8, s), Color3.fromHex(if i % 3 == 0 then "#262422" else "#4b4a4c"), Enum.Material.Slate
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Parent = true, false, false, false, false, box
			table.insert(list, { p = p, a = (i + rng:NextNumber(-0.25, 0.25)) / c.n * math.pi * 2, r = c.radius * rng:NextNumber(0.85, 1.15), s = s, tilt = rng:NextNumber(0.5, 0.95), twist = rng:NextNumber(-0.5, 0.5) })
		end
		box.Parent = host
		return { step = function(age)
			local up, sink = 1 - (1 - math.clamp(age / 0.12, 0, 1)) ^ 3, math.clamp((age - (c.life - 0.4)) / 0.4, 0, 1)
			for _, k in list do
				k.p.CFrame = root * CFrame.new(c.at.X + math.cos(k.a) * k.r, FLOOR - k.s * 0.8 + k.s * (up - 2 * sink), c.at.Z + math.sin(k.a) * k.r) * CFrame.Angles(0, -k.a, 0) * CFrame.Angles(0, k.twist, k.tilt * up)
			end
		end, stop = function() box:Destroy() end }
	end

	-- pieces of floor that lose their weight and drift up
	function make.lift(c, seed)
		local rng, box, list = Random.new(seed * 31), Instance.new("Folder"), {}
		for i = 1, c.n do
			local p, s = Instance.new("Part"), c.size * rng:NextNumber(0.4, 1.3)
			p.Size, p.Color, p.Material = V(s * 1.4, s * 0.7, s), Color3.fromHex(if i % 3 == 0 then "#262422" else "#4b4a4c"), Enum.Material.Slate
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Parent = true, false, false, false, false, box
			table.insert(list, { p = p, a = rng:NextNumber(0, 6.28), r = c.radius * math.sqrt(rng:NextNumber(0.05, 1)), h = c.high * rng:NextNumber(0.4, 1), wait = rng:NextNumber(0, 0.45), turn = V(rng:NextNumber(-3, 3), rng:NextNumber(-3, 3), rng:NextNumber(-3, 3)) })
		end
		box.Parent = host
		return { step = function(age)
			local gone = math.clamp((age - c.life) / 0.25 + 1, 0, 1)
			for _, k in list do
				local u = math.clamp((age / c.life - k.wait) / (1 - k.wait), 0, 1)
				k.p.CFrame = root * CFrame.new(c.at.X + math.cos(k.a) * k.r, FLOOR - 1 + (k.h + 1) * u ^ 1.6 - (k.h + 2) * gone, c.at.Z + math.sin(k.a) * k.r) * CFrame.Angles(k.turn.X * u, k.turn.Y * u, k.turn.Z * u)
			end
		end, stop = function() box:Destroy() end }
	end

	local live: { [number]: Live } = {}
	local self = { host = host, shake = 0 }
	-- two versions of one fight side by side: only the one the camera is closer to may change the picture
	local rival = workspace:FindFirstChild(scene:GetAttribute("Rival") or "")
	local other = rival and (rival:WaitForChild(rival:GetAttribute("RigA") :: string) :: any):WaitForChild("HumanoidRootPart").CFrame
	local function near(at: Vector3): number -- 1 close to the fight, 0 far away
		local eye, mid = workspace.CurrentCamera.CFrame.Position, V(0, 5, @MID@)
		if other and (eye - other * mid).Magnitude < (eye - root * mid).Magnitude then return 0 end
		return math.clamp(1.5 - (workspace.CurrentCamera.CFrame.Position - root * at).Magnitude / 160, 0, 1)
	end
	function make.shake(c)
		return { step = function(age) self.shake = math.max(self.shake, c.power * (1 - age / c.life) ^ 2 * near(c.at)) end, stop = function() end }
	end
	-- the whole picture changes for a moment. only on this client, only near the fight, gone when the cue ends
	function make.tone(c)
		local e = Instance.new("ColorCorrectionEffect")
		e.Name, e.Parent = "FightTone", if scene:GetAttribute("ScreenTone") == false then nil else game:GetService("Lighting")
		local tint = Color3.fromHex(c.tint)
		return { step = function(age)
			local w = near(V(0, 5, @MID@)) * math.clamp(age / math.max(c.rise, 1e-3), 0, 1) * math.clamp((c.life - age) / math.max(c.fall, 1e-3), 0, 1)
			e.TintColor, e.Saturation, e.Contrast, e.Brightness = Color3.new(1, 1, 1):Lerp(tint, w), c.sat * w, c.con * w, c.bri * w
		end, stop = function() e:Destroy() end }
	end
	-- show exactly what belongs to clip time t. nil hides everything
	function self.render(t: number?)
		self.shake = 0
		for i, c in Effects.CUES do
			local age = if t then t - c.t else -1
			if (age < 0 or age >= c.life) and live[i] then live[i].stop() live[i] = nil :: any end
		end
		if not t then return end
		for i, c in Effects.CUES do
			local age = t - c.t
			if age >= 0 and age < c.life then
				if not live[i] then live[i] = make[c.fx](c, i) end
				live[i].step(age)
			end
		end
	end
	function self.destroy()
		self.render(nil)
		host:Destroy()
	end
	return self
end

return Effects
]==]
module.Parent = folder

local player = Instance.new("Script")
player.Name, player.RunContext = "PlayEffects", Enum.RunContext.Client
player.Source = [==[
-- Draws the effects for the fight's current clip time, on this client only.
-- Turn off: set the Effects attribute on the scene to false.
local RunService = game:GetService("RunService")
local Effects = require(script.Parent:WaitForChild("TimedEffects"))
local scene = workspace:WaitForChild(script.Parent:GetAttribute("Scene"))
local animator = scene:WaitForChild(scene:GetAttribute("RigA")):WaitForChild("Humanoid"):WaitForChild("Animator")
local storage = game:GetService("ReplicatedStorage")
for name in ("@PACKS@"):gmatch("%w+") do -- all meshes before the first hit
	local pack = storage:FindFirstChild(name)
	if pack then pcall(function() game:GetService("ContentProvider"):PreloadAsync(pack:GetDescendants()) end) end
end
local fx = Effects.new(scene)

RunService.PostSimulation:Connect(function()
	local track = animator:GetPlayingAnimationTracks()[1]
	local on = scene:GetAttribute("Effects") ~= false and track ~= nil and track.Length > 0
	fx.render(if on then track.TimePosition else nil)
end)
-- big hits shake the default camera. It is placed anew every frame, so nothing adds up
local rng = Random.new()
RunService:BindToRenderStep(script.Parent.Name .. "Shake", Enum.RenderPriority.Camera.Value + 1, function()
	local camera = workspace.CurrentCamera
	if fx.shake < 0.01 or camera.CameraType ~= Enum.CameraType.Custom or scene:GetAttribute("CameraShake") == false then return end
	local p = fx.shake
	camera.CFrame *= CFrame.new(rng:NextNumber(-p, p), rng:NextNumber(-p, p), 0) * CFrame.Angles(0, 0, rng:NextNumber(-p, p) * 0.012)
end)
]==]
player.Parent = folder

for _, name in { "Effects", "CameraShake", "ScreenTone" } do if scene:GetAttribute(name) == nil then scene:SetAttribute(name, true) end end
if old then old:Destroy() end
folder.Parent = storage
game:GetService("ChangeHistoryService"):SetWaypoint("Build " .. SCENE .. " effects")
return SCENE .. "VFX built"
