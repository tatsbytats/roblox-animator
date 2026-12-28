-- Effects for SpikedCleaverScene, made from the void_sakuga_pack CrimsonVoid sheets. Run in Edit mode, after cleaver_choreography.luau.
-- Builds ReplicatedStorage.SpikedCleaverSceneVFX: one timing module and one client script. Re-running replaces only that folder.
-- Other colours: put other 4x4 sheet ids in the folder's SlashSheet, ImpactSheet and BoltSheet attributes.
-- Off switch: the Effects attribute on the scene.
local SHEETS = { SlashSheet = "rbxassetid://0", ImpactSheet = "rbxassetid://0", BoltSheet = "rbxassetid://0" }
local SCENE = "SpikedCleaverScene"
local storage = game:GetService("ReplicatedStorage")
local scene = assert(workspace:FindFirstChild(SCENE), "Build " .. SCENE .. " first")
local old = storage:FindFirstChild(SCENE .. "VFX")
assert(not old or old:GetAttribute("MovementStudy"), "ReplicatedStorage already has another " .. SCENE .. "VFX")
local folder = Instance.new("Folder")
folder.Name = SCENE .. "VFX"
folder:SetAttribute("Scene", SCENE)
folder:SetAttribute("MovementStudy", true)
for k, v in SHEETS do folder:SetAttribute(k, v) end
local module = Instance.new("ModuleScript")
module.Name = "TimedEffects"
module.Source = [==[
--!strict
-- The picture at any clip time depends only on that time, so slow motion, seeking and looping always match the animation.
-- CUES: t = clip seconds. Positions and directions are measured from the clip, relative to the swordsman's root part.
local Effects = {}
local folder = script.Parent
local V = Vector3.new
local RED, HOT, INK, WHITE = Color3.fromHex("#ff1f2e"), Color3.fromHex("#ffb3b3"), Color3.fromHex("#0a0508"), Color3.new(1, 1, 1)
local FLOOR = -3

type Cue = { [string]: any }
Effects.CUES = {
	{ t = 1.17, fx = "ghost", life = 0.24, who = "B" },
	{ t = 1.26, fx = "ghost", life = 0.24, who = "B" },
	{ t = 1.35, fx = "ghost", life = 0.24, who = "B" },
	{ t = 1.53, fx = "hit", life = 0.36, at = V(0.71, 0.085, -1.985), size = 8 },
	{ t = 1.53, fx = "shards", life = 0.5, at = V(0.71, 0.085, -1.985), dir = V(0, 0.2, 1), n = 12, speed = 45, size = 1, wide = 0.8 },
	{ t = 1.53, fx = "light", life = 0.25, at = V(0.71, 0.085, -1.985), size = 11.2, power = 0.9 },
	{ t = 1.53, fx = "ring", life = 0.34, at = V(0.71, 0.085, -1.985), dir = V(0, 0, 1), size = 9 },
	{ t = 1.77, fx = "ring", life = 0.34, at = V(0.015, -0.15, -3.348), dir = V(0, 0, 1), size = 10 },
	{ t = 2.18, fx = "slash", life = 0.34, at = V(-0.982, -1.151, -3.543), dir = V(0.455, 0.173, -0.873), sweep = V(-0.889, 0.691, -0.456), size = 15.5 },
	{ t = 2.27, fx = "hit", life = 0.36, at = V(0.04, -0.246, -8.371), size = 6 },
	{ t = 2.27, fx = "shards", life = 0.5, at = V(0.04, -0.246, -8.371), dir = V(-0.889, 0.041, -0.956), n = 12, speed = 60, size = 1, wide = 0.8 },
	{ t = 2.27, fx = "light", life = 0.25, at = V(0.04, -0.246, -8.371), size = 11.2, power = 0.9 },
	{ t = 2.71, fx = "slash", life = 0.34, at = V(-0.32, -1.243, -5.125), dir = V(0.195, 0.411, -0.891), sweep = V(-0.06, -0.901, -0.429), size = 14.5 },
	{ t = 2.8, fx = "hit", life = 0.36, at = V(0.021, 0.37, -10.122), size = 6.5 },
	{ t = 2.8, fx = "shards", life = 0.5, at = V(0.021, 0.37, -10.122), dir = V(0, 1, 0.4), n = 9, speed = 45, size = 1, wide = 0.8 },
	{ t = 3.23, fx = "hit", life = 0.36, at = V(0.03, 1.171, -5.966), size = 11 },
	{ t = 3.23, fx = "shards", life = 0.5, at = V(0.03, 1.171, -5.966), dir = V(0, 0.3, -1), n = 16, speed = 75, size = 1, wide = 0.8 },
	{ t = 3.23, fx = "light", life = 0.25, at = V(0.03, 1.171, -5.966), size = 14.4, power = 1.5 },
	{ t = 3.23, fx = "ring", life = 0.36, at = V(0.03, 1.171, -5.966), dir = V(0, 0, 1), size = 13 },
	{ t = 3.23, fx = "flash", life = 0.07, who = "B" },
	{ t = 3.58, fx = "slash", life = 0.34, at = V(-0.955, -1.42, -6.112), dir = V(0.425, 0.322, -0.846), sweep = V(-0.521, -0.677, -0.52), size = 15.5 },
	{ t = 3.67, fx = "hit", life = 0.36, at = V(0.029, -0.324, -10.953), size = 6 },
	{ t = 3.67, fx = "shards", life = 0.5, at = V(0.029, -0.324, -10.953), dir = V(-0.521, -0.677, -1.02), n = 12, speed = 60, size = 1, wide = 0.8 },
	{ t = 3.67, fx = "light", life = 0.25, at = V(0.029, -0.324, -10.953), size = 11.2, power = 0.9 },
	{ t = 3.84, fx = "slash", life = 0.34, at = V(1.214, -0.824, -7.207), dir = V(-0.472, -0.099, -0.876), sweep = V(0.855, -0.461, -0.482), size = 15.5 },
	{ t = 3.93, fx = "hit", life = 0.36, at = V(0.149, -0.314, -12.052), size = 6.5 },
	{ t = 3.93, fx = "shards", life = 0.5, at = V(0.149, -0.314, -12.052), dir = V(0.855, 0.189, -0.982), n = 12, speed = 60, size = 1, wide = 0.8 },
	{ t = 3.93, fx = "light", life = 0.25, at = V(0.149, -0.314, -12.052), size = 11.2, power = 0.9 },
	{ t = 4.34, fx = "slash", life = 0.38, at = V(-0.491, -1.574, -7.969), dir = V(0.486, 0.042, -0.873), sweep = V(-0.86, 0.904, -0.469), size = 16 },
	{ t = 4.43, fx = "hit", life = 0.36, at = V(-0, -1.303, -12.566), size = 9 },
	{ t = 4.43, fx = "shards", life = 0.5, at = V(-0, -1.303, -12.566), dir = V(0, 1, -0.3), n = 14, speed = 60, size = 1, wide = 0.8 },
	{ t = 4.43, fx = "light", life = 0.25, at = V(-0, -1.303, -12.566), size = 12.8, power = 0.9 },
	{ t = 4.97, fx = "slash", life = 0.36, at = V(-0.085, -1.519, -6.395), dir = V(-0, -0.04, 0.999), sweep = V(0.01, -0.999, -0.04), size = 17.5, echo = true },
	{ t = 5.07, fx = "hit", life = 0.36, at = V(0, -1.6, -1.794), size = 14 },
	{ t = 5.07, fx = "shards", life = 0.5, at = V(0, -1.6, -1.794), dir = V(0, 1, 0), n = 6, speed = 60, size = 1, wide = 0.8 },
	{ t = 5.07, fx = "ring", life = 0.5, at = V(-0, -3, -1.794), size = 22.1 },
	{ t = 5.07, fx = "bolts", life = 0.5, at = V(-0, -3, -1.794), n = 7, radius = 5.1, size = 8.075 },
	{ t = 5.07, fx = "rocks", life = 1.7, at = V(-0, -3, -1.794), n = 13, radius = 4.165, size = 1.0625 },
	{ t = 5.07, fx = "shards", life = 0.7, at = V(-0, -2.6, -1.794), dir = V(0, 1, 0), n = 20, speed = 63.75, size = 1.4, wide = 0.85 },
	{ t = 5.07, fx = "light", life = 0.35, at = V(-0, -3, -1.794), size = 20, power = 1.8 },
	{ t = 5.07, fx = "flash", life = 0.08, who = "B" },
	{ t = 5.14, fx = "ring", life = 0.5, at = V(-0, -3, -1.794), size = 14.45 },
	{ t = 6.33, fx = "ring", life = 0.34, at = V(0.311, -0.53, -3.595), dir = V(0, 0, 1), size = 9 },
	{ t = 6.35, fx = "wheel", life = 0.8, size = 12.5, spin = -1 },
	{ t = 6.5, fx = "streak", life = 0.45, at = V(0, -1.526, -4.826), to = V(-0, -0.711, 2.776), n = 6 },
	{ t = 6.55, fx = "ghost", life = 0.24, who = "A" },
	{ t = 6.63, fx = "hit", life = 0.36, at = V(-0, -0.301, 6.057), size = 12 },
	{ t = 6.63, fx = "shards", life = 0.5, at = V(-0, -0.301, 6.057), dir = V(0, 0.5, 1), n = 18, speed = 80, size = 1, wide = 0.8 },
	{ t = 6.63, fx = "light", life = 0.25, at = V(-0, -0.301, 6.057), size = 16, power = 1.5 },
	{ t = 6.63, fx = "ring", life = 0.38, at = V(-0, -0.301, 6.057), dir = V(0, 0, 1), size = 14 },
	{ t = 6.63, fx = "flash", life = 0.08, who = "B" },
	{ t = 6.64, fx = "ghost", life = 0.24, who = "A" },
	{ t = 6.73, fx = "ghost", life = 0.24, who = "A" },
	{ t = 6.82, fx = "ghost", life = 0.24, who = "A" },
	{ t = 6.93, fx = "ring", life = 0.4, at = V(-0, -0.711, 2.776), size = 13 },
	{ t = 6.93, fx = "rocks", life = 0.8, at = V(-0, -0.711, 2.776), n = 8, radius = 2.6, size = 0.6 },
	{ t = 6.99, fx = "ghost", life = 0.24, who = "A" },
	{ t = 7.07, fx = "ghost", life = 0.24, who = "A" },
	{ t = 7.17, fx = "hit", life = 0.3, at = V(-0.698, 9.959, 4.763), size = 7 },
	{ t = 7.17, fx = "charge", life = 0.4,  },
	{ t = 7.51, fx = "slash", life = 0.38, at = V(-0.132, 8.842, 6.351), dir = V(0.029, -0.173, 0.985), sweep = V(0.138, -0.975, -0.176), size = 19, echo = true },
	{ t = 7.6, fx = "hit", life = 0.36, at = V(0, 6.783, 10.791), size = 14 },
	{ t = 7.6, fx = "shards", life = 0.5, at = V(0, 6.783, 10.791), dir = V(0, -1, 0.4), n = 20, speed = 90, size = 1, wide = 0.8 },
	{ t = 7.6, fx = "light", life = 0.25, at = V(0, 6.783, 10.791), size = 17.6, power = 1.8 },
	{ t = 7.6, fx = "flash", life = 0.08, who = "B" },
	{ t = 7.83, fx = "ring", life = 0.5, at = V(-0, -3, 11.932), size = 27.3 },
	{ t = 7.83, fx = "bolts", life = 0.5, at = V(-0, -3, 11.932), n = 7, radius = 6.3, size = 9.975 },
	{ t = 7.83, fx = "rocks", life = 1.7, at = V(-0, -3, 11.932), n = 13, radius = 5.145, size = 1.3125 },
	{ t = 7.83, fx = "shards", life = 0.7, at = V(-0, -2.6, 11.932), dir = V(0, 1, 0), n = 20, speed = 78.75, size = 1.4, wide = 0.85 },
	{ t = 7.83, fx = "light", life = 0.35, at = V(-0, -3, 11.932), size = 20, power = 1.8 },
	{ t = 7.83, fx = "hit", life = 0.36, at = V(0, -1.4, 11.932), size = 15 },
	{ t = 7.83, fx = "shards", life = 0.5, at = V(0, -1.4, 11.932), dir = V(0, 1, 0), n = 6, speed = 70, size = 1, wide = 0.8 },
	{ t = 7.9, fx = "ring", life = 0.5, at = V(-0, -3, 11.932), size = 17.85 },
	{ t = 8.1, fx = "ring", life = 0.4, at = V(0, -1.784, 5.912), size = 12 },
	{ t = 9.9, fx = "rocks", life = 0.98, at = V(-0, -1.549, 7.527), n = 12, radius = 4.4, size = 0.55, lift = 4.5 },
	{ t = 9.95, fx = "ring", life = 0.24, at = V(-0, -1.549, 7.527), size = 17, gather = true },
	{ t = 9.95, fx = "charge", life = 0.56,  },
	{ t = 9.95, fx = "bolts", life = 0.5, at = V(-0, -1.549, 7.527), n = 4, radius = 6, size = 5 },
	{ t = 10.12, fx = "ring", life = 0.24, at = V(-0, -1.549, 7.527), size = 15, gather = true },
	{ t = 10.2, fx = "bolts", life = 0.4, at = V(-0, -1.549, 7.527), n = 6, radius = 6.4, size = 6 },
	{ t = 10.29, fx = "ring", life = 0.24, at = V(-0, -1.549, 7.527), size = 13, gather = true },
	{ t = 10.41, fx = "slash", life = 0.42, at = V(0.585, -1.121, 9.954), dir = V(-0.405, 0.169, 0.898), sweep = V(0.903, -0.527, 0.423), size = 18.5, echo = true },
	{ t = 10.5, fx = "hit", life = 0.46, at = V(0.002, -0.252, 14.57), size = 20 },
	{ t = 10.5, fx = "shards", life = 0.5, at = V(0.002, -0.252, 14.57), dir = V(0, 0.25, 1), n = 34, speed = 150, size = 1.7, wide = 0.6 },
	{ t = 10.5, fx = "light", life = 0.25, at = V(0.002, -0.252, 14.57), size = 24, power = 2.7 },
	{ t = 10.5, fx = "ring", life = 0.4, at = V(0.002, -0.252, 14.57), dir = V(0, 0.12, 1), size = 17 },
	{ t = 10.5, fx = "ring", life = 0.55, at = V(0.002, -0.252, 14.57), size = 30 },
	{ t = 10.5, fx = "rocks", life = 1.6, at = V(0.002, -0.252, 14.57), n = 14, radius = 5.4, size = 1.2 },
	{ t = 10.5, fx = "flash", life = 0.12, who = "B" },
	{ t = 10.5, fx = "flash", life = 0.06, who = "A" },
	{ t = 10.5, fx = "bolts", life = 0.5, at = V(0.002, -0.252, 14.57), n = 7, radius = 6.5, size = 11 },
	{ t = 10.58, fx = "ring", life = 0.42, at = V(0, 0.3, 18.57), dir = V(0, 0.12, 1), size = 24 },
	{ t = 10.72, fx = "bolts", life = 0.7, at = V(0, -3, 17.5), to = V(0, -3, 33), n = 8, radius = 1, size = 9, spread = 0.32 },
	{ t = 10.82, fx = "ghost", life = 0.24, who = "B" },
	{ t = 10.9, fx = "ghost", life = 0.24, who = "B" },
	{ t = 10.98, fx = "ghost", life = 0.24, who = "B" },
	{ t = 11.06, fx = "ghost", life = 0.24, who = "B" },
	{ t = 11.27, fx = "ring", life = 0.5, at = V(-0, -3, 34.921), size = 19.5 },
	{ t = 11.27, fx = "bolts", life = 0.5, at = V(-0, -3, 34.921), n = 7, radius = 4.5, size = 7.125 },
	{ t = 11.27, fx = "rocks", life = 1.7, at = V(-0, -3, 34.921), n = 13, radius = 3.675, size = 0.9375 },
	{ t = 11.27, fx = "shards", life = 0.7, at = V(-0, -2.6, 34.921), dir = V(0, 1, 0), n = 20, speed = 56.25, size = 1.4, wide = 0.85 },
	{ t = 11.27, fx = "light", life = 0.35, at = V(-0, -3, 34.921), size = 20, power = 1.8 },
	{ t = 11.34, fx = "ring", life = 0.5, at = V(-0, -3, 34.921), size = 12.75 },
	{ t = 11.67, fx = "ring", life = 0.4, at = V(0, -2.457, 39.833), size = 11 },
} :: { Cue }

-- frame helpers: cards show the picture's right along X and its top along Y
local function flat(at: Vector3, right: Vector3, up: Vector3): CFrame
	local x = right.Unit
	local y = (up - x * up:Dot(x)).Unit
	return CFrame.fromMatrix(at, x, y, x:Cross(y))
end
local function facing(at: Vector3, dir: Vector3): CFrame -- card square to a direction
	local side = if math.abs(dir.Unit.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis:Cross(dir)
	return flat(at, side, dir:Cross(side))
end
local ON_FLOOR = function(at: Vector3): CFrame return flat(V(at.X, FLOOR + 0.08, at.Z), Vector3.xAxis, Vector3.zAxis) end
local function out(x: number): number return 1 - (1 - math.clamp(x, 0, 1)) ^ 3 end

local function part(size: Vector3, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Size, p.Color, p.Material = size, color, material
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	return p
end

function Effects.new(scene: Instance)
	local A, B = scene:WaitForChild(scene:GetAttribute("RigA") :: string) :: any, scene:WaitForChild(scene:GetAttribute("RigB") :: string) :: any
	local root = A:WaitForChild("HumanoidRootPart").CFrame :: CFrame
	local blade = A:WaitForChild("SpikedCleaver"):WaitForChild("SwordRoot") :: any
	local host = Instance.new("Folder")
	host.Name = "FightFXHost"
	host.Parent = workspace
	local function sheet(name: string): string return tostring(folder:GetAttribute(name) or "") end

	-- one 4x4 sheet picture. frame counts 0..15. mirrored for the back of a card
	local function picture(gui: any, name: string, mirror: boolean)
		local l = Instance.new("ImageLabel")
		l.BackgroundTransparency, l.Size = 1, UDim2.fromScale(1, 1)
		l.Image, l.ImageRectSize = sheet(name), Vector2.new(if mirror then -256 else 256, 256)
		l.Parent = gui
		return function(frame: number, alpha: number)
			local f = math.clamp(math.floor(frame), 0, 15)
			l.ImageRectOffset = Vector2.new((f % 4) * 256 + (if mirror then 256 else 0), (f // 4) * 256)
			l.ImageTransparency = alpha
		end, l
	end
	-- a flat card in the world, seen from both sides
	local function card(name: string, parent: Instance)
		local p = part(V(1, 1, 0.05), INK, Enum.Material.SmoothPlastic)
		p.Name, p.Transparency = "Card", 1
		local sides = {}
		for _, face in { Enum.NormalId.Back, Enum.NormalId.Front } do
			local g = Instance.new("SurfaceGui")
			g.Face, g.LightInfluence, g.Brightness, g.Active = face, 0, 1.25, false
			g.SizingMode, g.CanvasSize = Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(512, 512)
			table.insert(sides, (picture(g, name, face == Enum.NormalId.Front)))
			g.Parent = p
		end
		p.Parent = parent
		return function(cf: CFrame, w: number, h: number, frame: number, alpha: number)
			p.Size = V(w, h, 0.05)
			p.CFrame = root * cf
			for _, set in sides do set(frame, alpha) end
		end
	end
	-- a card that always faces the camera, pulled towards it so bodies do not hide it
	local function sprite(name: string, parent: Instance, at: Vector3, size: number, turn: number, pull: number)
		local p = part(V(0.1, 0.1, 0.1), INK, Enum.Material.SmoothPlastic)
		p.Name, p.Transparency, p.CFrame = "Sprite", 1, root * CFrame.new(at)
		local g = Instance.new("BillboardGui")
		g.Size, g.StudsOffset, g.LightInfluence, g.Brightness, g.Active = UDim2.fromScale(size, size), V(0, 0, pull), 0, 1.35, false
		local set, label = picture(g, name, false)
		label.Rotation = turn
		g.Parent, p.Parent = p, parent
		return set
	end

	type Live = (age: number, t: number) -> ()
	local make: { [string]: (Cue, Instance, Random) -> Live } = {}

	-- the arc of a swing. c.dir = where the blade points at contact, c.sweep = which way its tip moves
	function make.slash(c, box)
		local set, echo = card("SlashSheet", box), if c.echo then card("SlashSheet", box) else nil
		local cf = flat(c.at, c.dir, -c.sweep)
		return function(age)
			local k = 1 + 0.12 * out(age / c.life)
			set(cf, c.size * k, c.size * k, age / c.life * 16, 0)
			if echo then
				local late = math.max(age - 0.05, 0) / c.life
				echo(cf * CFrame.Angles(0.22, 0, -0.18), c.size * 1.15, c.size * 1.15, late * 16, 0.35)
			end
		end
	end
	function make.hit(c, box, rng)
		local set = sprite("ImpactSheet", box, c.at, c.size, rng:NextInteger(0, 90), 2.2)
		return function(age) set(age / c.life * 16, 0) end
	end
	function make.ring(c, box, rng)
		local set, a = card("ImpactSheet", box), rng:NextNumber(0, 6)
		local cf = (if c.dir then facing(c.at, c.dir) else ON_FLOOR(c.at)) * CFrame.Angles(0, 0, a)
		return function(age)
			local x = age / c.life
			if c.gather then -- played backwards and closing in
				set(cf, c.size * (1.15 - 0.8 * x), c.size * (1.15 - 0.8 * x), 9 - 7 * x, 0.65 - 0.5 * x)
			else set(cf, c.size, c.size, 2 + x * 14, 0) end
		end
	end
	-- upright bolts standing on the floor around a point, or marching along c.to
	function make.bolts(c, box, rng)
		local list = {}
		for i = 1, c.n do
			local turn, r = (i + rng:NextNumber(-0.3, 0.3)) / c.n * math.pi * 2, c.radius * rng:NextNumber(0.75, 1.15)
			local at = if c.to then c.at:Lerp(c.to, (i - 1) / (c.n - 1)) + V(rng:NextNumber(-1, 1), 0, 0) else c.at + V(math.cos(turn) * r, 0, math.sin(turn) * r)
			local h = c.size * rng:NextNumber(0.75, 1.2)
			local s = sprite("BoltSheet", box, V(at.X, FLOOR + h * 0.42, at.Z), h, rng:NextNumber(-14, 14), 0)
			table.insert(list, { set = s, wait = if c.to then c.spread * (i - 1) / (c.n - 1) else rng:NextNumber(0, 0.09), life = rng:NextNumber(0.24, 0.36) })
		end
		return function(age)
			for _, b in list do
				local x = (age - b.wait) / b.life
				b.set(x * 14, if x < 0 or x >= 1 then 1 else 0)
			end
		end
	end
	-- electricity crawling on the blade itself
	function make.charge(c, box, rng)
		local one, two = card("BoltSheet", box), card("BoltSheet", box)
		return function(age, t)
			local cf = root:ToObjectSpace(blade.CFrame) * CFrame.new(0, 2.9, 0)
			local f = math.floor(age * 22)
			local size = 6.4 * (0.8 + 0.35 * math.min(age / 0.45, 1))
			one(cf, size, size, 2 + (f * 5) % 9, 0)
			two(cf * CFrame.Angles(0, math.pi / 2, if f % 2 == 0 then 0 else math.pi), size, size, 2 + (f * 7 + 3) % 9, 0.1)
		end
	end
	-- the thrown cleaver: a crescent wheel spinning with it
	function make.wheel(c, box)
		local one, two = card("SlashSheet", box), card("SlashSheet", box)
		return function(age)
			local b = root:ToObjectSpace(blade.CFrame)
			local cf = flat(b * V(0, 1.2, 0), b.UpVector, -b.RightVector * c.spin)
			local f = 4 + math.floor(age * 30) % 4
			one(cf, c.size, c.size, f, 0)
			two(cf * CFrame.Angles(0, 0, math.pi), c.size * 0.85, c.size * 0.85, f, 0.25)
		end
	end
	-- lightning streaks laid along a dash
	function make.streak(c, box, rng)
		local list = {}
		for i = 1, c.n do
			table.insert(list, { set = card("BoltSheet", box), x = rng:NextNumber(-1.1, 1.1), y = rng:NextNumber(-2.1, 0.7), wait = (i - 1) / c.n * 0.22, turn = rng:NextNumber(0, 3) })
		end
		local way = c.to - c.at
		return function(age)
			for i, s in list do
				local x = (age - s.wait) / 0.2
				local at = c.at:Lerp(c.to, math.clamp((i - 0.5) / c.n, 0, 1)) + V(s.x, s.y, 0)
				s.set(flat(at, V(0, 1, 0), way) * CFrame.Angles(0, s.turn, 0), 4, way.Magnitude * 0.55, 1 + x * 11, if x < 0 or x >= 1 then 1 else 0)
			end
		end
	end
	-- hard-edged splinters, half black and half red
	function make.shards(c, box, rng)
		local list = {}
		local aim = c.dir.Unit
		for i = 1, c.n do
			local dark = i % 5 < 2
			local p = part(V(1, 1, 1), if dark then INK elseif i % 5 == 2 then HOT else RED, if dark then Enum.Material.SmoothPlastic else Enum.Material.Neon)
			p.Name, p.Parent = "Shard", box
			local dir = (aim + rng:NextUnitVector() * c.wide).Unit
			table.insert(list, { p = p, dir = dir, speed = c.speed * rng:NextNumber(0.45, 1.1), life = rng:NextNumber(0.55, 1) * c.life, len = rng:NextNumber(0.8, 1.9) * c.size, fat = rng:NextNumber(0.1, 0.2) * c.size })
		end
		return function(age)
			for _, s in list do
				local x = age / s.life
				if x >= 1 then s.p.Transparency = 1 continue end
				local travel = (1 - math.exp(-6 * age)) / 6 * s.speed
				local at = c.at + s.dir * travel + V(0, -28 * age * age, 0)
				if at.Y < FLOOR + 0.1 then at = V(at.X, FLOOR + 0.1, at.Z) end
				local w = s.fat * (1 - x)
				s.p.Size = V(math.max(w, 0.05), math.max(w, 0.05), math.max(s.len * (1 - x) * math.exp(-2 * age) + 0.1, 0.1))
				s.p.CFrame = root * CFrame.lookAlong(at, s.dir, if math.abs(s.dir.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis)
			end
		end
	end
	-- slabs of floor kicked up in a crater, sinking back at the end
	function make.rocks(c, box, rng)
		local list = {}
		for i = 1, c.n do
			local s = c.size * rng:NextNumber(0.6, 1.4)
			local p = part(V(s * 1.5, s * 0.8, s), Color3.fromHex(if i % 3 == 0 then "#2a2427" else "#4b4a50"), Enum.Material.Slate)
			p.Name, p.Parent = "Rock", box
			local a, r = (i + rng:NextNumber(-0.25, 0.25)) / c.n * math.pi * 2, c.radius * rng:NextNumber(0.85, 1.15)
			table.insert(list, { p = p, a = a, r = r, s = s, tilt = rng:NextNumber(0.5, 0.95), twist = rng:NextNumber(-0.5, 0.5) })
		end
		return function(age)
			local up, sink = out(age / 0.12), math.clamp((age - (c.life - 0.4)) / 0.4, 0, 1)
			for _, k in list do
				local y = if c.lift then FLOOR + c.lift * k.tilt * (age / c.life) ^ 1.4 * (1 - sink) - k.s * sink else FLOOR - k.s * 0.8 + k.s * (up - sink)
				k.p.CFrame = root * CFrame.new(c.at.X + math.cos(k.a) * k.r, y, c.at.Z + math.sin(k.a) * k.r) * CFrame.Angles(0, -k.a, 0) * CFrame.Angles(0, k.twist, if c.lift then age * k.twist * 5 else k.tilt * up)
			end
		end
	end
	function make.light(c, box)
		local p = part(V(0.1, 0.1, 0.1), INK, Enum.Material.SmoothPlastic)
		p.Transparency, p.CFrame = 1, root * CFrame.new(c.at + V(0, 1, 0))
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Shadows = RED, c.size, false
		l.Parent, p.Parent = p, box
		return function(age) l.Brightness = c.power * (1 - age / c.life) ^ 2 end
	end
	-- two-tone impact frames: a body goes flat white, then flat black with a red edge
	function make.flash(c, box)
		local h = Instance.new("Highlight")
		h.DepthMode, h.Adornee = Enum.HighlightDepthMode.Occluded, if c.who == "A" then A else B
		h.Parent = box
		return function(age)
			local first = age < c.life * 0.5
			h.FillColor, h.OutlineColor = if first then WHITE else INK, if first then INK else RED
			h.FillTransparency, h.OutlineTransparency = 0, 0
		end
	end
	-- frozen copies of the body, left behind
	function make.ghost(c, box)
		local copies = {}
		for _, d in (if c.who == "A" then A else B):GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				local p = d:Clone()
				p:ClearAllChildren()
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
				p.Material, p.Parent = Enum.Material.SmoothPlastic, box
				if c.who == "A" then p.Color = if #copies % 2 == 0 then INK else Color3.fromHex("#6b0f18") end
				table.insert(copies, p)
			end
		end
		return function(age) for _, p in copies do p.Transparency = 0.5 + 0.5 * age / c.life end end
	end

	local live: { [number]: { box: Folder, step: Live } } = {}
	local self = { host = host }
	local function drop(i: number)
		live[i].box:Destroy()
		live[i] = nil :: any
	end
	-- show exactly what belongs to clip time t. nil hides everything
	function self.render(t: number?)
		for i, c in Effects.CUES do
			local age = if t then t - c.t else -1
			if age < 0 or age >= c.life then
				if live[i] then drop(i) end
			else
				if not live[i] then
					local box = Instance.new("Folder")
					box.Name = "FX_" .. c.fx
					live[i] = { box = box, step = make[c.fx](c, box, Random.new(i * 97)) }
					live[i].step(age, t :: number)
					box.Parent = host
				else live[i].step(age, t :: number) end
			end
		end
	end
	function self.destroy()
		self.render(nil)
		host:Destroy()
	end
	return self
end

function Effects.images(): { string }
	return { folder:GetAttribute("SlashSheet"), folder:GetAttribute("ImpactSheet"), folder:GetAttribute("BoltSheet") }
end

return Effects
]==]
module.Parent = folder

local player = Instance.new("Script")
player.Name, player.RunContext = "PlayEffects", Enum.RunContext.Client
player.Source = [==[
-- Draws the effects for the swordsman's current clip time, on this client only.
-- Turn off: set the Effects attribute on the scene to false.
local RunService = game:GetService("RunService")
local Effects = require(script.Parent:WaitForChild("TimedEffects"))
local scene = workspace:WaitForChild(script.Parent:GetAttribute("Scene"))
local animator = scene:WaitForChild(scene:GetAttribute("RigA")):WaitForChild("Humanoid"):WaitForChild("Animator")
local fx = Effects.new(scene)

task.spawn(function() -- load the sheets before the first hit
	local images = {}
	for _, id in Effects.images() do
		if id ~= "" then
			local label = Instance.new("ImageLabel")
			label.Image = id
			table.insert(images, label)
		end
	end
	pcall(function() game:GetService("ContentProvider"):PreloadAsync(images) end)
	for _, label in images do label:Destroy() end
end)

RunService.PostSimulation:Connect(function()
	local track = animator:GetPlayingAnimationTracks()[1]
	local on = scene:GetAttribute("Effects") ~= false and track ~= nil and track.Length > 0
	fx.render(if on then track.TimePosition else nil)
end)
]==]
player.Parent = folder

if scene:GetAttribute("Effects") == nil then scene:SetAttribute("Effects", true) end
if old then old:Destroy() end
folder.Parent = storage
game:GetService("ChangeHistoryService"):SetWaypoint("Build " .. SCENE .. " effects")
return "SpikedCleaverSceneVFX built"
