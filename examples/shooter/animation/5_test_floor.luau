-- Builds Workspace.AnimationFloor: a plain flat floor off the map, for looking at animations only. Running it again builds it anew.
local AT, SIZE = Vector3.new(500, 40, 1500), 300
local old = workspace:FindFirstChild("AnimationFloor")
if old then assert(old:GetAttribute("MovementStudy"), "Workspace.AnimationFloor exists and is not mine; nothing changed") end

local server = [==[-- Workspace.AnimationFloor.Boss (Script). Studio only: does nothing in the live game.
-- Puts one Keeper on the floor that only moves: no attacks, no damage, no salvage. SaltlineMobs animates it as in a real fight.
-- Type another name in the floor's "Show" attribute to look at something else.
-- The Drifter, by itself (the boss is put away): Drifter. The boss: Missiles, Idle, Stomp or Stun.
-- Missiles: a few steps, it stops, fires as in a real fight, and steps back to do it again. The missiles are only a picture here: they hurt nobody.
if not game:GetService("RunService"):IsStudio() then return end
local Players = game:GetService("Players")
local area = script.Parent
local floor = area:WaitForChild("Floor") :: BasePart
local folder = workspace:WaitForChild("Drones")
local effect = game:GetService("ReplicatedStorage"):WaitForChild("Saltline"):WaitForChild("Remotes"):WaitForChild("Effect")
-- the same times as Missiles in Config
local WIND, COUNT, EVERY, FLY, RADIUS = 0.8, 5, 0.16, 1.8, 10
local SPEED = 8
local top = floor.Position + Vector3.new(0, floor.Size.Y / 2, 0)

local model = game:GetService("ServerStorage"):WaitForChild("Mobs"):WaitForChild("Boss"):Clone()
local base, hum = model.PrimaryPart or model.HumanoidRootPart, model:FindFirstChildOfClass("Humanoid")
for _, s in { "Climbing", "Swimming", "FallingDown", "Ragdoll", "Seated", "Dead" } do hum:SetStateEnabled(Enum.HumanoidStateType[s], false) end
hum.UseJumpPower, hum.JumpPower, hum.AutoRotate, hum.WalkSpeed = true, 0, false, SPEED
local pin, face = Instance.new("Attachment"), Instance.new("AlignOrientation")
pin.Name, pin.Parent = "Face", base
face.Mode, face.Attachment0, face.MaxTorque, face.Responsiveness, face.MaxAngularVelocity = Enum.OrientationAlignmentMode.OneAttachment, pin, math.huge, 5, 0.8
face.CFrame, face.Parent = CFrame.Angles(0, math.pi, 0), base -- towards where P puts you
model:SetAttribute("MaxHealth", 18000)
model:SetAttribute("Health", 18000)
model:PivotTo(CFrame.new(top + Vector3.new(0, hum.HipHeight + base.Size.Y / 2, 0)) * CFrame.Angles(0, math.pi, 0))
base.Anchored = true
model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

-- The Drifter flies round in front of you: a slow bend, then darts from side to side with hard stops. In between it turns to you
-- and attacks: a burst, then a swoop, in turn. Both are only a picture here: they hurt nobody
local flyer = game:GetService("ServerStorage").Mobs:WaitForChild("Drifter"):Clone()
local flyerBase = flyer.PrimaryPart or flyer:WaitForChild("Root")
flyer:SetAttribute("Mob", true) -- one of free roam's, not of the hunt's
flyer:SetAttribute("MaxHealth", 60)
flyer:SetAttribute("Health", 60)
for _, d in flyer:GetDescendants() do
	if d:IsA("BasePart") then d.CanCollide = false end
end
flyer.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
-- the same numbers as in Config
local HIGH, FLY_SPEED, DIVE_SPEED, LOW = 11, 17, 70, 4.6
local BURST = { Wind = 0.7, Shots = 12, Every = 0.08 }
local SWOOP = 0.75
local START = Vector3.new(0, HIGH, 88)
flyer:PivotTo(CFrame.new(top + START) * CFrame.Angles(0, math.pi, 0))
flyerBase.Anchored = true
local hold, carry, turnTo = Instance.new("Attachment"), Instance.new("AlignPosition"), Instance.new("AlignOrientation")
hold.Name, hold.Parent = "Hold", flyerBase
carry.Mode, carry.Attachment0, carry.MaxForce, carry.Responsiveness = Enum.PositionAlignmentMode.OneAttachment, hold, math.huge, 6
carry.MaxVelocity, carry.Position, carry.Parent = FLY_SPEED, top + START, flyerBase
turnTo.Mode, turnTo.Attachment0, turnTo.MaxTorque, turnTo.Responsiveness = Enum.OrientationAlignmentMode.OneAttachment, hold, math.huge, 9
turnTo.CFrame, turnTo.Parent = CFrame.Angles(0, math.pi, 0), flyerBase
local flyerMuzzle = flyer:FindFirstChild("Muzzle", true)
-- where it goes, one after the other. face: it keeps looking at you, and slides sideways
local ROUTE = {
	{ at = Vector3.new(-24, HIGH, 72) }, { at = Vector3.new(0, HIGH + 2, 58) }, { at = Vector3.new(24, HIGH, 72) }, { at = Vector3.new(0, HIGH, 90) }, { attack = "Burst" },
	{ at = Vector3.new(-20, HIGH, 88), face = true }, { at = Vector3.new(20, HIGH + 1, 86), face = true }, { at = Vector3.new(-8, HIGH, 84), face = true }, { attack = "Swoop" },
	{ at = Vector3.new(0, HIGH, 80), face = true },
}
local leg, legTime, rounds = 1, 0, 0
local TOWARD_YOU = CFrame.Angles(0, math.pi, 0)
local function nextLeg()
	leg, legTime, rounds = leg % #ROUTE + 1, 0, 0
	flyer:SetAttribute("Act", nil)
	carry.MaxVelocity = FLY_SPEED
end
local function soar(dt: number)
	if flyerBase.Anchored then
		flyerBase.Anchored = false
		flyerBase:SetNetworkOwner(nil)
	end
	local now = ROUTE[leg]
	legTime += dt
	local at = flyerBase.Position
	if now.at then
		local goal = top + now.at
		carry.Position = goal
		local way = (goal - at) * Vector3.new(1, 0, 1)
		turnTo.CFrame = if now.face or way.Magnitude < 4 then TOWARD_YOU else CFrame.lookAt(Vector3.zero, way)
		-- in the bend it doesn't wait until it is there
		if (goal - at).Magnitude < (if now.face then 1.5 else 7) or legTime > 5 then nextLeg() end
		return
	end
	turnTo.CFrame = TOWARD_YOU
	local into = legTime - 0.6 -- it settles first
	if into < 0 then return end
	if now.attack == "Burst" then
		flyer:SetAttribute("Act", if into < BURST.Wind + BURST.Shots * BURST.Every then "Burst" else nil)
		while flyerMuzzle and rounds < BURST.Shots and into >= BURST.Wind + rounds * BURST.Every do
			rounds += 1
			local spot = Vector3.new(at.X + math.random(-30, 30) / 10, top.Y, at.Z + 24 + math.random(-20, 20) / 10)
			for _, p in Players:GetPlayers() do
				if p.Character and (p.Character:GetPivot().Position - top).Magnitude < 400 then effect:FireClient(p, "MobRound", flyerMuzzle, spot, false) end
			end
		end
		if into > BURST.Wind + BURST.Shots * BURST.Every + 1 then nextLeg() end
	else
		flyer:SetAttribute("Act", if into < SWOOP + 0.75 then "Swoop" else nil)
		if into >= SWOOP then
			carry.MaxVelocity = if into < SWOOP + 0.75 then DIVE_SPEED else FLY_SPEED
			carry.Position = top + (if into < SWOOP + 0.45 then Vector3.new(-4, LOW, 104) elseif into < SWOOP + 0.75 then Vector3.new(0, LOW, 110) else Vector3.new(0, HIGH, 100))
		end
		if into > SWOOP + 2 then nextLeg() end
	end
end

local function visited(): boolean
	for _, p in Players:GetPlayers() do
		if p.Character and (p.Character:GetPivot().Position - top).Magnitude < 400 then return true end
	end
	return false
end
local STEPS = 20 -- studs it walks before it stops to fire
local goal, stopped = STEPS, false
local again = 0
local clock, fired = 0, 0

local function volley()
	for _, name in { "RackMuzzleR", "RackMuzzleL" } do
		local muzzle = model:FindFirstChild(name, true)
		if not muzzle then continue end
		local ahead = base.CFrame.LookVector * Vector3.new(1, 0, 1) * 55
		local at = base.Position + ahead + Vector3.new(math.random(-24, 24), 0, math.random(-24, 24))
		at = Vector3.new(math.clamp(at.X, top.X - 145, top.X + 145), top.Y, math.clamp(at.Z, top.Z - 145, top.Z + 145))
		for _, p in Players:GetPlayers() do
			if p.Character and (p.Character:GetPivot().Position - top).Magnitude < 400 then effect:FireClient(p, "MobMissile", muzzle, at, FLY, RADIUS) end
		end
		task.delay(FLY, function()
			for _, p in Players:GetPlayers() do
				if p.Character and (p.Character:GetPivot().Position - top).Magnitude < 400 then effect:FireClient(p, "MobBoom", at, RADIUS) end
			end
		end)
	end
end
while true do
	local dt = task.wait(0.05)
	local alone = area:GetAttribute("Show") == "Drifter"
	if area:FindFirstChild(tostring(area:GetAttribute("Show"))) then -- its own script moves those (enemies/build_enemy_floor.py)
		model.Parent, flyer.Parent = nil, nil
		continue
	end
	model.Parent = if alone then nil else folder
	flyer.Parent = if alone then folder else nil
	if not visited() then
		base.Anchored, flyerBase.Anchored = true, true
		continue
	end
	if alone then
		soar(dt)
		continue
	end
	if base.Anchored then
		base.Anchored = false
		base:SetNetworkOwner(nil)
	end
	local show = area:GetAttribute("Show")
	model:SetAttribute("Stun", if show == "Stun" then true else nil)
	if show == "Stomp" then
		again -= dt
		if again <= 0 then again = 3.5 end
		model:SetAttribute("Act", if again > 2 then "Stomp" else nil)
	else
		again = 0
	end
	if show ~= "Missiles" then
		if show ~= "Stomp" then model:SetAttribute("Act", nil) end
		clock, fired, stopped = 0, 0, false
		hum:Move(Vector3.zero)
		continue
	end
	if not stopped then
		local left = top.Z + goal - base.Position.Z
		hum:Move(Vector3.new(0, 0, math.sign(left)))
		if math.abs(left) > 1.5 then continue end
		stopped, clock, fired = true, 0, 0
		goal = if goal > 0 then 0 else STEPS
	end
	hum:Move(Vector3.zero) -- it stands still for all of it, as in a real fight
	clock += dt
	local done = WIND + EVERY * COUNT + 0.5
	model:SetAttribute("Act", if clock < done then "Missiles" else nil)
	if fired < COUNT and clock >= WIND + EVERY * fired then
		fired += 1
		volley()
	end
	if clock > done + 1.2 then stopped = false end
end
]==]
local client = [==[-- Workspace.AnimationFloor.Visit (Script, RunContext = Client). Studio only: does nothing in the live game.
-- P: opens a window, drawn like the game's own ones, to go to the lobby or to one of the test floors.
-- SaltlineServer does the travelling (see visit there), so you have your weapons on the floors
if not game:GetService("RunService"):IsStudio() then return end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local player = Players.LocalPlayer
local area = script.Parent
local root = RS:WaitForChild("Saltline")
local UI = require(root:WaitForChild("UI")) :: any
local queue = root:WaitForChild("Remotes"):WaitForChild("Queue") :: RemoteEvent
local L, M, R = Enum.TextXAlignment.Left, Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
local WIDTH, HEIGHT = 1039, 350
local MENU = "Travel" -- the value of the player's Menu attribute while this window is open. The game hides its HUD and frees the mouse for it

local function body(): Model? return player.Character end
local function out(): boolean return player:GetAttribute("Where") == "Field" end -- you have weapons
local function inMatch(): boolean return out() and root:GetAttribute("Mode") ~= "None" end
local function near(model: Instance?): boolean
	local floor, me = model and model:FindFirstChild("Floor"), body()
	return floor ~= nil and me ~= nil and (me:GetPivot().Position - (floor :: BasePart).Position).Magnitude < 260
end

-- Id: what the server is asked for. state: the line above the button
local PLACES = {
	{
		Id = "Lobby", Name = "THE FREEPORT", Icon = "Squad", Color = UI.TEAL,
		Desc = "The lobby: gates to every game mode, the market, the workbench and your squad.",
		here = function() local me = body() return me ~= nil and me:GetPivot().Position.Z < -5000 end,
		state = function() return inMatch() and "YOU ARE IN A MATCH" or "LOBBY" end,
	},
	{
		Id = "AnimationFloor", Name = "ANIMATION FLOOR", Icon = "Drone", Color = UI.CORAL,
		Desc = "Flat ground with one enemy at a time, to look at how it moves and attacks. You have your weapons.",
		here = function() return near(area) end,
		state = function() return "SHOWING  " .. string.upper(tostring(area:GetAttribute("Show") or "")) end,
	},
	{
		Id = "VfxFloor", Name = "VFX FLOOR", Icon = "Orb", Color = UI.AMBER,
		Desc = "Flat ground with a pad for each effect, played over and over. You have your weapons.",
		here = function() return near(workspace:FindFirstChild("VfxFloor")) end,
		state = function()
			local vfx, n = workspace:FindFirstChild("VfxFloor"), 0
			local pads = vfx and vfx:FindFirstChild("Pads")
			for _, pad in pads and pads:GetChildren() or {} do
				if (pad:GetAttribute("Effect") or "") ~= "" then n += 1 end
			end
			return n == 1 and "1 EFFECT" or n .. " EFFECTS"
		end,
	},
	{
		Id = "MeleeFloor", Name = "MELEE FLOOR", Icon = "Squad", Color = UI.TEAL,
		Desc = "Every melee clip on its own figure, played over and over. [ and ] change the speed.",
		here = function() return near(workspace:FindFirstChild("MeleeFloor")) end,
		state = function()
			local n = 0
			for _, rig in workspace.MeleeFloor:GetChildren() do if rig:GetAttribute("Clip") then n += 1 end end
			return n .. " CLIPS"
		end,
	},
}

---------------------------------------------------------------- the window
local gui = UI.new("ScreenGui", { Name = "TestTravel", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 6, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
local speaker = UI.new("AudioDeviceOutput", {}, script)
local click = UI.new("AudioPlayer", { Asset = "rbxasset://sounds/volume_slider.ogg", Volume = 0.6 }, script)
UI.new("Wire", { SourceInstance = click, TargetInstance = speaker }, click)
local function tick(speed: number)
	click.PlaybackSpeed, click.TimePosition = speed, 0
	click:Play()
end
local function shut()
	if player:GetAttribute("Menu") == MENU then player:SetAttribute("Menu", nil) end
end

local shade = UI.box(gui, UDim2.new(), UDim2.fromScale(1, 1), nil, UI.INK, 0.4)
shade.Visible, shade.Active, shade.ZIndex = false, true, 10
shade.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then shut() end
end)
local win = UI.box(shade, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(WIDTH, HEIGHT), Vector2.new(0.5, 0.5), nil, 1)
win.Active = true
local scale = UI.new("UIScale", {}, win)
-- The same fit as the game's windows: below Roblox's top bar, and as large as there is room for
local function fit()
	local size, top = gui.AbsoluteSize, GuiService:GetGuiInset().Y
	scale.Scale = math.max(0.2, math.min((size.X - 16) / (WIDTH + 36), (size.Y - top - 8) / (HEIGHT + 54), math.max(1, size.Y / 860)))
	win.Position = UDim2.new(0.5, 0, 0.5, top / 2 + 9 * scale.Scale)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()
UI.board(win, WIDTH, HEIGHT, "SALTLINE  //  STUDIO ONLY")
UI.icon(UI.cell(win, 0, 0, nil, nil, "TL"), "Sonar")
UI.head(UI.cell(win, 45, 0, 260), UDim2.fromOffset(14, 0), UDim2.new(1, -28, 1, 0), 17, L, UI.BONE, "TRAVEL")
UI.button(win, "X", UDim2.fromOffset(WIDTH - 40, 0), UDim2.fromOffset(40, 40), shut, true)

---------------------------------------------------------------- one card for each place
local cards, able = {}, {}
for i, place in PLACES do
	local card = UI.cell(win, (i - 1) * 261, 45, 256, 305)
	UI.box(card, UDim2.new(), UDim2.new(1, 0, 0, 3), nil, place.Color)
	UI.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.72, 1) }, UI.box(card, UDim2.fromOffset(1, 3), UDim2.new(1, -2, 0, 110), nil, place.Color))
	UI.icon(UI.box(card, UDim2.fromOffset(14, 20), UDim2.fromOffset(40, 40), nil, nil, 1), place.Icon)
	UI.head(card, UDim2.new(1, -86, 0, 18), UDim2.fromOffset(70, 40), 30, R, place.Color, string.format("%02d", i)).TextTransparency = 0.45
	UI.hatch(card, 66, 36, 5, place.Color, 0.4)
	UI.head(card, UDim2.fromOffset(16, 72), UDim2.new(1, -24, 0, 26), 16, L, UI.BONE, place.Name)
	local desc = UI.text(card, UDim2.fromOffset(16, 104), UDim2.new(1, -32, 0, 96), 17, L, Color3.fromRGB(200, 200, 198))
	desc.Text, desc.TextWrapped, desc.TextYAlignment = place.Desc, true, Enum.TextYAlignment.Top
	local state = UI.text(card, UDim2.fromOffset(16, 214), UDim2.new(1, -32, 0, 22), 17, L)
	local button = UI.button(card, "", UDim2.fromOffset(16, 246), UDim2.fromOffset(224, 46), function()
		if not able[i] then return end
		tick(1.4)
		queue:FireServer("Test:" .. place.Id)
		shut()
	end)
	cards[i] = { state = state, button = button }
end
local function draw()
	for i, place in PLACES do
		local c, here = cards[i], place.here()
		local there = i == 1 or workspace:FindFirstChild(place.Id) ~= nil
		c.state.Text = there and place.state() or "NOT IN THIS PLACE"
		local yes, label = there and not here, there and "GO" or "-"
		if i == 1 and inMatch() then
			label = root:GetAttribute("Mode") ~= "Roam" and "LEAVE THE MATCH" or player:GetAttribute("ExitAt") and "CANCEL LOG OUT" or "LOG OUT  -  3 MINUTES"
			yes = true
		elseif here and i > 1 and not inMatch() then -- the same trip again brings a fresh set of weapons
			yes, label = true, out() and "REFILL WEAPONS" or "GET YOUR WEAPONS"
		elseif here then
			label = "YOU ARE HERE"
		end
		able[i], c.button.Text = yes, label
		c.button.AutoButtonColor, c.button.BackgroundTransparency = yes, yes and 0 or 0.88
		c.button.TextColor3 = yes and UI.INK or UI.GREY
	end
end

---------------------------------------------------------------- opening and closing
player:GetAttributeChangedSignal("Menu"):Connect(function()
	local open = player:GetAttribute("Menu") == MENU
	if open == shade.Visible then return end
	if open then draw() end
	shade.Visible = open
	tick(open and 1.4 or 0.9)
end)
local context, action, binding = Instance.new("InputContext"), Instance.new("InputAction"), Instance.new("InputBinding")
context.Name, action.Name, action.Type = "TestTravelKeys", "Travel", Enum.InputActionType.Bool
binding.KeyCode, binding.Parent, action.Parent = Enum.KeyCode.P, action, context
action.Pressed:Connect(function()
	local menu = player:GetAttribute("Menu")
	if UIS:GetFocusedTextBox() or menu == "Watch" then return end
	player:SetAttribute("Menu", menu ~= MENU and MENU or nil)
end)
context.Parent = script
]==]
assert(loadstring(server)) assert(loadstring(client))
if old then old:Destroy() end
local area = Instance.new("Model")
area.Name = "AnimationFloor"
area:SetAttribute("MovementStudy", true)
area:SetAttribute("Show", "Drifter")
area.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
local floor = Instance.new("Part")
floor.Name, floor.Anchored, floor.Size, floor.Position = "Floor", true, Vector3.new(SIZE, 4, SIZE), AT
floor.Material, floor.Color, floor.TopSurface, floor.Parent = Enum.Material.SmoothPlastic, Color3.fromRGB(70, 73, 78), Enum.SurfaceType.Smooth, area
local a = Instance.new("Script") a.Name, a.Source, a.Parent = "Boss", server, area
local b = Instance.new("Script") b.Name, b.RunContext, b.Source, b.Parent = "Visit", Enum.RunContext.Client, client, area
area.Parent = workspace
return "AnimationFloor built at " .. tostring(AT) .. ", parts " .. #area:GetChildren()
