-- Builds ServerStorage.AnimationWeapons: shaped stand-ins for the animation room, in the sizes of Saltline.WeaponPack.
-- 1_room.luau uses them only while the models in ReplicatedStorage.Weapons.Melee are still marked StandIn.
-- Frame, as in WeaponPack: grip at the origin, +Y up the shaft, -Z toward the edge.
local INK, BONE, TEAL, STEEL, WOOD = Color3.fromRGB(24, 28, 34), Color3.fromRGB(226, 222, 206), Color3.fromRGB(110, 255, 220), Color3.fromRGB(120, 130, 142), Color3.fromRGB(112, 80, 56)
local METAL, NEON, BALL, ROUND = Enum.Material.Metal, Enum.Material.Neon, Enum.PartType.Ball, Enum.PartType.Cylinder
local old = game.ServerStorage:FindFirstChild("AnimationWeapons")
if old then assert(old:GetAttribute("MovementStudy"), "ServerStorage.AnimationWeapons exists and is not mine; nothing changed") old:Destroy() end
local folder = Instance.new("Folder")
folder.Name = "AnimationWeapons" folder:SetAttribute("MovementStudy", true)
local at, turn, V = CFrame.new, CFrame.Angles, Vector3.new
local function build(name, make)
	local model = Instance.new("Model")
	model.Name = name
	make(function(size, cf, color, material, shape)
		local p = Instance.new("Part")
		p.Name, p.Shape, p.Size, p.Color, p.Material = "Part", shape or Enum.PartType.Block, size, color, material or Enum.Material.SmoothPlastic
		p.CFrame = if shape == ROUND then cf * turn(0, 0, math.pi/2) else cf      -- cylinders: length first, standing up
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.TopSurface, p.BottomSurface = true, false, false, false, 0, 0
		p.Parent = model
	end)
	model.WorldPivot = CFrame.identity
	model.Parent = folder
end
-- a blade in short pieces: from, how far each piece leans on (toward the edge if positive), length, widths
local function blade(part, from, lean, step, long, wide, narrow, n)
	for i = 1, n do
		lean += step
		local dir, len, w = V(0, math.cos(lean), -math.sin(lean)), long/n, wide + (narrow - wide)*(i - 1)/(n - 1)
		local mid = CFrame.fromMatrix(from + dir*len/2, Vector3.xAxis, dir)
		part(V(0.09, len + 0.03, w), mid, STEEL, METAL)
		part(V(0.05, len + 0.03, 0.06), mid * at(0, 0, -w/2), TEAL, NEON)
		from += dir*len
	end
end
build("Karambit", function(part)
	for i = 0, 7 do part(V(0.13, 0.16, 0.08), at(0, -0.60, 0) * turn(i*math.pi/4, 0, 0) * at(0, 0, 0.19), STEEL, METAL) end
	part(V(0.18, 0.62, 0.26), at(0, -0.08, 0.02), INK)
	part(V(0.22, 0.09, 0.32), at(0, 0.24, 0), BONE)
	blade(part, V(0, 0.26, 0.03), 0, math.rad(8), 0.78, 0.28, 0.06, 7)
end)
build("Katana", function(part)
	part(V(0.20, 1.12, 0.28), at(0, -0.20, 0), INK)
	for i = 0, 3 do part(V(0.23, 0.07, 0.31), at(0, -0.62 + i*0.26, 0) * turn(0.5, 0, 0), BONE) end
	part(V(0.24, 0.10, 0.32), at(0, -0.76, 0), STEEL, METAL)
	part(V(0.43, 0.09, 0.43), at(0, 0.40, 0), STEEL, METAL)
	blade(part, V(0, 0.44, 0), 0, math.rad(-0.55), 4.56, 0.27, 0.14, 8)
end)
build("FireAxe", function(part)
	part(V(5.0, 0.26, 0.26), at(0, 1.40, 0), WOOD, nil, ROUND)
	part(V(0.70, 0.31, 0.31), at(0, 0, 0), INK, nil, ROUND)
	part(V(0.60, 0.31, 0.31), at(0, -0.84, 0), INK, nil, ROUND)
	part(V(0.27, 0.62, 0.62), at(0, 3.52, 0), INK)
	part(V(0.20, 0.34, 0.66), at(0, 3.56, 0.56), STEEL, METAL)
	part(V(0.20, 0.76, 0.40), at(0, 3.50, -0.46), STEEL, METAL)
	part(V(0.13, 1.10, 0.34), at(0, 3.46, -0.80), STEEL, METAL)
	part(V(0.06, 1.12, 0.08), at(0, 3.46, -0.98), TEAL, NEON)
end)
build("Sledgehammer", function(part)
	part(V(5.0, 0.26, 0.26), at(0, 1.30, 0), WOOD, nil, ROUND)
	part(V(1.30, 0.31, 0.31), at(0, -0.42, 0), INK, nil, ROUND)
	part(V(0.38, 0.56, 0.78), at(0, 3.55, 0), INK)
	for _, z in { -0.46, 0.46 } do part(V(0.42, 0.62, 0.14), at(0, 3.55, z), STEEL, METAL) end
	for _, z in { -0.36, 0.36 } do part(V(0.40, 0.58, 0.05), at(0, 3.55, z), TEAL, NEON) end
	part(V(0.30, 0.18, 0.30), at(0, 3.92, 0), STEEL, METAL)
end)
build("BaseballBat", function(part)
	part(V(0.10, 0.36, 0.36), at(0, -0.58, 0), INK, nil, ROUND)
	part(V(1.10, 0.23, 0.23), at(0, 0, 0), INK, nil, ROUND)
	for i, w in { 0.23, 0.27, 0.32, 0.37, 0.40, 0.40 } do part(V(0.64, w, w), at(0, 0.82 + (i - 1)*0.62, 0), WOOD, nil, ROUND) end
	part(V(0.40, 0.40, 0.40), at(0, 4.26, 0), WOOD, nil, BALL)
	part(V(0.09, 0.42, 0.42), at(0, 2.5, 0), TEAL, NEON, ROUND)
end)
build("Crowbar", function(part)
	part(V(3.2, 0.17, 0.17), at(0, 0.72, 0), INK, nil, ROUND)
	part(V(0.90, 0.21, 0.21), at(0, -0.02, 0), TEAL, nil, ROUND)
	part(V(0.15, 0.36, 0.17), at(0, 2.42, -0.07) * turn(-0.5, 0, 0), INK)
	part(V(0.15, 0.40, 0.17), at(0, 2.62, -0.28) * turn(-1.3, 0, 0), INK)
	part(V(0.15, 0.34, 0.12), at(0, 2.56, -0.55) * turn(-2.1, 0, 0), STEEL, METAL)
	part(V(0.15, 0.26, 0.12), at(0, -0.88, -0.06) * turn(0.5, 0, 0), STEEL, METAL)
end)
folder.Parent = game.ServerStorage
return "stand-ins built: " .. #folder:GetChildren()
