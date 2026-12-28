-- SALTLINE kit: blade motion, plasma effects, status list, area name, the map scan's radar and DEAD tags.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")

local player = Players.LocalPlayer
local root = RS:WaitForChild("Saltline")
local Config = require(root:WaitForChild("Config"))
local UI = require(root:WaitForChild("UI"))
local Island = require(root:WaitForChild("IslandMap"))
local DeathFX = require(root:WaitForChild("DeathFX"))
local Pack = require(root:WaitForChild("WeaponPack"))
local GunParts = require(root:WaitForChild("GunParts"))
local PlasmaFX = require(root:WaitForChild("PlasmaFX"))
task.spawn(PlasmaFX.prepare)
local DeflectFX = require(root:WaitForChild("DeflectFX"))
local Sounds = require(root:WaitForChild("Sounds"))
local remotes = root:WaitForChild("Remotes")
local terrain = workspace.Terrain
local new, box = UI.new, UI.box
local BONE, INK, TEAL, AMBER, CORAL = UI.BONE, UI.INK, UI.TEAL, UI.AMBER, UI.CORAL

local function sparks(pos, color, count, speed)
	local at = new("Attachment", {}, terrain)
	at.WorldPosition = pos
	local e = new("ParticleEmitter", { Enabled = false, Color = ColorSequence.new(color), LightEmission = 0.8, Lifetime = NumberRange.new(0.15, 0.5), Speed = NumberRange.new(speed * 0.4, speed), SpreadAngle = Vector2.new(180, 180), Drag = 4, Size = NumberSequence.new(0.55, 0) }, at)
	e:Emit(count)
	task.delay(0.8, at.Destroy, at)
end

---------------------------------------------------------------- blade motion (everyone's)
-- Poses are relative to the body, so the arm animation can't twist them
local REST = CFrame.Angles(0, math.rad(-14), 0) * CFrame.Angles(math.rad(62), 0, 0)
local GUARD = CFrame.Angles(0, math.rad(80), 0) * CFrame.Angles(math.rad(22), 0, 0)
local HELD = CFrame.Angles(math.rad(50), 0, 0) -- how the hilt sits in the hand when the arm animation aims the blade
local CLAW = CFrame.Angles(0, 0, math.pi) * CFrame.Angles(math.pi / 2, 0, 0) -- the karambit, blade out of the bottom of the fist
local poses = setmetatable({}, { __mode = "k" })
local SWING = 0.24
-- The sword clips aim the blade themselves: on your own character while MovementAnimations runs, on everyone's once the clips are published
local function animated(p)
	if p == player then return p.Character:GetAttribute("BladePosed") == true end
	local clips = RS:FindFirstChild("MovementClips")
	local clip = clips and clips:FindFirstChild("SwordIdle")
	return clip ~= nil and clip:GetAttribute("AssetId") ~= nil
end
local swings = {} -- [player] = { started, side }
-- Lying down and in the water, another player holds a long weapon further along its shaft. The clip he plays tells it; your own is moved by MovementAnimations (BladeGrip)
local lain = nil -- [animation id] = how the weapon sits in the hand
local lying = setmetatable({}, { __mode = "k" }) -- [tool] = { at, held }
local function prone(p, tool)
	local l = lying[tool]
	if l and os.clock() - l.at < 0.15 then return l.held end
	if not lain then
		lain = {}
		for _, clip in RS.MovementClips:GetChildren() do
			local id = (clip.Name:find("Prone$") or clip.Name:find("Crawl$") or clip.Name:find("Tread$") or clip.Name:find("Swim$")) and clip:GetAttribute("AssetId")
			local turn = id and clip:FindFirstChild("Handle", true)
			if turn then lain[id] = turn.CFrame * HELD end
		end
	end
	l = { at = os.clock() }
	lying[tool] = l
	local hum = p.Character:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	for _, track in animator and animator:GetPlayingAnimationTracks() or {} do
		l.held = l.held or track.Animation and lain[track.Animation.AnimationId]
	end
	local struck = swings[p] and swings[p].started
	if struck and l.at - struck < 0.7 then l.held = nil end -- a blow in the water: the hand is at the end of the shaft for it
	return l.held
end
local function poseBlades(dt)
	local now, ease = os.clock(), 1 - math.exp(-22 * dt)
	for _, p in Players:GetPlayers() do
		local tool = p.Character and p.Character:FindFirstChildOfClass("Tool")
		local joint = tool and tool:FindFirstChild("BladeJoint", true)
		local body = joint and p.Character:FindFirstChild("HumanoidRootPart")
		if body and joint.Part0 and animated(p) then
			local since = p == player and p.Character:GetAttribute("Swing") or swings[p] and swings[p].started
			local sweep = tool:FindFirstChild("Sweep", true)
			if sweep then sweep.Enabled = since ~= nil and now - since < SWING end
			poses[tool] = nil
			local held = p.Character:GetAttribute("BladeGrip") or (tool.Name == "Karambit" or tool.Name == "CombatKnife") and CLAW or p ~= player and prone(p, tool) or HELD -- BladeGrip: your own, from MovementAnimations
			if joint.C0 ~= held then joint.C0 = held end
		elseif body and joint.Part0 then
			local pose = poses[tool] or REST
			local s = swings[p]
			local k = s and (now - s.started) / SWING or 1
			local sweep = tool:FindFirstChild("Sweep", true)
			if sweep then sweep.Enabled = k < 1 end
			if k < 1 then
				local t = 1 - (1 - k) ^ 2
				pose = CFrame.Angles(0, math.rad(-85 + 185 * t) * s.side, 0) * CFrame.Angles(math.rad(38 - 52 * t), 0, 0)
			else
				pose = pose:Lerp(tool:GetAttribute("Guarding") and GUARD or REST, ease)
			end
			poses[tool] = pose
			joint.C0 = joint.Part0.CFrame.Rotation:Inverse() * body.CFrame.Rotation * pose
		end
	end
end

-- The slide, hammer, trigger and cylinder of everybody's handgun, the pump, barrels and shells of a shotgun. SaltlineClient puts "Shot" on a gun when it is fired
local worked = setmetatable({}, { __mode = "k" }) -- [tool] = { model, drawn, shot, count, loading, takes }
local function workGun(body, who)
	local tool = body and body:FindFirstChildOfClass("Tool")
	local spec = tool and Config.Weapons[tool.Name]
	if not spec or not GunParts.KICK[tool.Name] then return end
	local g, now = worked[tool], os.clock()
	if not g then
		g = { count = 0, shot = tool:GetAttribute("Shot") }
		worked[tool] = g
	end
	if not g.seen or now - g.seen > 0.25 then g.drawn = now end -- back in the hand
	g.seen = now
	g.model = g.model or tool:FindFirstChildOfClass("Model")
	if not g.model then return end
	local shot = tool:GetAttribute("Shot")
	if shot ~= g.shot then
		g.shot, g.count, g.drawn = shot, g.count + 1, -math.huge
	end
	local load
	if tool:GetAttribute("Reloading") then
		if not g.loading then g.loading, g.takes = now, math.max(Config.reload(who, tool), 0.2) end
		load = math.min((now - g.loading) / g.takes, 1)
	else
		g.loading = nil
	end
	-- The ammo comes from the server a moment after the shot; a reload fills it at its end, so the slide is shut by then
	if load == nil or g.empty == nil then g.empty = tool:GetAttribute("Ammo") == 0 end
	GunParts.pose(g.model, { since = shot and now - shot, count = g.count, empty = g.empty, load = load, drawn = now - g.drawn, hand = body:FindFirstChild("LeftHand"), loader = Config.readFit(tool.Name, tool:GetAttribute("Fit") or "").Load ~= nil })
end
local function stepGuns(dt)
	for _, p in Players:GetPlayers() do
		workGun(p.Character, p)
	end
	local bots = workspace:FindFirstChild("Bots")
	for _, bot in bots and bots:GetChildren() or {} do
		workGun(bot, bot)
	end
end

---------------------------------------------------------------- server messages
local on = {}
function on.Swing(who)
	local last = swings[who]
	swings[who] = { started = os.clock(), side = last and -last.side or 1 }
	local body = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
	local blade = who ~= player and body and who.Character:FindFirstChildOfClass("Tool") -- your own is heard at once, in SaltlineClient
	if blade then Sounds.swing(blade.Name, body) end
end
function on.Block(who, from, broke, cost)
	local body = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
	if not body then return end
	if who == player and who.Character:GetAttribute("BladePosed") then return end -- MovementAnimations cuts it out of the air
	if who ~= player and animated(who) and DeflectFX.other(who.Character, from, DeflectFX.kind(broke, cost)) then return end
	-- only while the clips are not there: plain sparks
	local gap = from - body.Position
	local at = body.Position + Vector3.new(0, 0.8, 0) + (gap.Magnitude > 0.1 and gap.Unit * 2.6 or Vector3.zero)
	sparks(at, broke and CORAL or TEAL, broke and 40 or 16, broke and 34 or 22)
	Sounds.at(broke and "GuardBreak" or "Block", at)
end
function on.Blast(pos, radius) -- the plasma grenade
	sparks(pos, BONE, 40, 70)
	Sounds.at("BlastPlasma", pos)
	Sounds.at("Debris", pos, 0.7)
	if (workspace.CurrentCamera.CFrame.Position - pos).Magnitude < radius * 1.5 then Sounds.muffle(0.45, 1.2) end
	-- see-through when you stand in it
	if PlasmaFX.burst(pos, radius, (workspace.CurrentCamera.CFrame.Position - pos).Magnitude < radius * 1.2) then return end
	-- a plain ball of light where that can't be drawn
	local ball = new("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = TEAL, Size = Vector3.new(3, 3, 3), Position = pos, Transparency = 0.25 }, workspace)
	local light = new("PointLight", { Color = TEAL, Range = radius * 2, Brightness = 6 }, ball)
	TweenService:Create(ball, TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = Vector3.one * radius * 1.9 }):Play()
	TweenService:Create(ball, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
	TweenService:Create(light, TweenInfo.new(0.42), { Brightness = 0 }):Play()
	task.delay(0.45, ball.Destroy, ball)
end

---------------------------------------------------------------- sounding radar
local gui = new("ScreenGui", { Name = "SaltlineKit", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = -1, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
local scope = UI.scaled(box(gui, UDim2.new(1, -44, 0.5, -20), UDim2.fromOffset(190, 190), Vector2.new(1, 0.5), INK, 0.22))
scope.Visible = false
UI.round(scope)
new("UIStroke", { Color = BONE, Thickness = 1.5, Transparency = 0.2 }, scope)
for _, k in { 0.33, 0.66 } do
	local c = box(scope, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(k, k), Vector2.new(0.5, 0.5), nil, 1)
	UI.round(c)
	new("UIStroke", { Color = UI.GREEN, Transparency = 0.7 }, c)
end
box(scope, UDim2.fromScale(0.5, 0.5), UDim2.new(1, -8, 0, 1), Vector2.new(0.5, 0.5), UI.GREEN, 0.75)
box(scope, UDim2.fromScale(0.5, 0.5), UDim2.new(0, 1, 1, -8), Vector2.new(0.5, 0.5), UI.GREEN, 0.75)
UI.brackets(scope, 16, 8, BONE, 0.35)
local arm = box(scope, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), Vector2.new(0.5, 0.5), UI.GREEN, 0.55)
UI.round(arm)
-- The sweep: a wedge of light that trails off behind the arm
new("UIGradient", { Type = Enum.GradientType.Conical, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.8, 1), NumberSequenceKeypoint.new(1, 0) }) }, arm)
local me = box(scope, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(8, 8), Vector2.new(0.5, 0.5), BONE)
me.Rotation = 45
local scanTitle = UI.micro(UI.cell(scope, 15, 204, 160, 20), UDim2.new(), UDim2.fromScale(1, 1), Enum.TextXAlignment.Center, UI.GREEN)
local dots, blips, scanAt = {}, {}, -10
local function eye()
	local body = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return body and body.Position or workspace.CurrentCamera.CFrame.Position
end
-- The map scan. list: { where, a big one, whose UserId }. They stay where they were: it is a picture of one moment
local heard, beeped = 0, 0 -- marks of this scan that have lit up so far, and when the last one beeped
function on.Scan(list)
	local here = eye()
	table.sort(list, function(a, b) return (a[1] - here).Magnitude < (b[1] - here).Magnitude end) -- the compass has room for the nearest only
	for _, b in list do b.down = math.clamp(select(2, Island.at(b[1])), 0, 1) end
	blips, scanAt, heard = list, os.clock(), 0
	Sounds.play("Sonar")
	Sounds.play("Sweep")
end
local mates = {} -- [UserId] = true: your own squad doesn't show as contacts
local CREW = 6 -- rows of people at most
local function stepRadar(cam, now)
	local age = now - scanAt
	local stay = Config.Scan.Stay
	local showing = age < stay
	local line = age / Config.Scan.Sweep -- they light up as it passes over them
	UI.scanLine = line < 1 and line or nil
	local touch = UIS.PreferredInput == Enum.PreferredInput.Touch
	scope.Visible = showing and not touch -- there the small map takes its place and shows the same contacts
	scope.AnchorPoint = touch and Vector2.zero or Vector2.new(1, 0.5)
	if touch and showing then scope.Position = UDim2.fromOffset(40, UI.under(gui) + 6) elseif not touch then scope.Position = UDim2.new(1, -44, 0.5, -20) end
	if not showing then
		if #UI.contacts > 0 then UI.contacts = {} end
		return
	end
	arm.Rotation = now * 200 % 360
	local body = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local here = body and body.Position or cam.CFrame.Position
	local ahead = (cam.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	local side = Vector3.new(-ahead.Z, 0, ahead.X)
	local used, marks = 0, {}
	for _, b in blips do
		if b[3] ~= player.UserId and not mates[b[3]] and b.down <= line then
			used += 1
			local d = dots[used]
			if not d then
				d = box(scope, UDim2.new(), UDim2.fromOffset(9, 9), Vector2.new(0.5, 0.5), CORAL)
				new("UICorner", { CornerRadius = UDim.new(1, 0) }, d)
				dots[used] = d
			end
			local gap = b[1] - here
			local v = Vector2.new(gap:Dot(side), -gap:Dot(ahead)) / Config.Scan.Reach
			if v.Magnitude > 0.94 then v = v.Unit * 0.94 end
			d.Position = UDim2.fromScale(0.5 + v.X / 2, 0.5 + v.Y / 2)
			d.BackgroundColor3 = b[2] and AMBER or CORAL
			d.Size = b[2] and UDim2.fromOffset(14, 14) or UDim2.fromOffset(9, 9)
			d.BackgroundTransparency, d.Visible = math.clamp((age - stay) / Config.Scan.Fade + 1, 0, 1) * 0.8, true
			table.insert(marks, { b[1], d.BackgroundColor3, d.BackgroundTransparency, b[2] and 11 or 7 })
		end
	end
	if used > heard and os.clock() - beeped > 0.17 then -- forest and island hold ninety mobs: a few beeps, not one for each
		beeped = os.clock()
		Sounds.play("Mark", 1, 1 + math.min(used, 12) * 0.04)
	end
	heard = math.max(heard, used)
	for i = used + 1, #dots do dots[i].Visible = false end
	UI.contacts, scanTitle.Text = marks, `MAP SCAN  {used} MARK{used == 1 and "" or "S"}`
end

---------------------------------------------------------------- status list, top left: you, your crew, the wave, the next sounding
local list = UI.scaled(box(gui, UDim2.fromOffset(40, 70), UDim2.fromOffset(200, 400), nil, nil, 1))
new("UIListLayout", { Padding = UDim.new(0, UI.GAP), SortOrder = Enum.SortOrder.LayoutOrder }, list)
UI.list = list
local function entry(order, icon)
	local r = UI.row(list, 0, icon, 150)
	r.frame.LayoutOrder = order
	return r
end
local people, wave, sounding = {}, entry(100, "Drone"), entry(101, "Sonar")
sounding.name.Text = "MAP SCAN"
local warned = false
-- The part of the map you're standing in
local place = UI.text(list, UDim2.new(), UDim2.fromOffset(195, 22), 17, nil, BONE, 0.55)
place.LayoutOrder, place.FontFace = 102, UI.BOLD
local function placeAt(pos)
	for _, p in Config.Places do
		if (pos.X - p.X) ^ 2 + (pos.Z - p.Z) ^ 2 < p.Radius ^ 2 then return p.Name end
	end
	return Config.map().Wild
end
local peak, peakFor = 1, nil
local function stepList()
	local away = player:GetAttribute("Where") == "Field"
	list.Visible = player:GetAttribute("Menu") == nil
	local touch = UIS.PreferredInput == Enum.PreferredInput.Touch
	list.Position = touch and UDim2.fromOffset(12, 64) or UDim2.fromOffset(40, 70)
	wave.slim(touch)
	sounding.slim(touch)
	local rivals, phase, number = away and Config.inRivals(), root:GetAttribute("Phase"), root:GetAttribute("Wave")
	local royale, roam, rows = away and Config.inRoyale(), away and Config.inRoam(), 1
	table.clear(mates)
	for _, p in Players:GetPlayers() do
		if not people[p] then
			people[p] = entry(p == player and 0 or 1, "Person")
		end
	end
	for p, r in people do
		if not p.Parent then
			r.frame:Destroy()
			people[p], swings[p] = nil, nil
		else
			-- Your squad, and out on the island whoever fights at your side. Never more than fits
			local mate = UI.isMate and UI.isMate(p)
			if mate then mates[p.UserId] = true end
			local there = p:GetAttribute("Where") == "Field"
			local show = p == player or rows < CREW and (mate or away and not rivals and not royale and not roam and there)
			if show and p ~= player then rows += 1 end
			r.frame.Visible, r.frame.LayoutOrder = show, p == player and 0 or mate and 1 or 2
			r.slim(touch)
			r.name.TextColor3 = mate and UI.BLUE or BONE
			local called = string.upper(Config.nameOf(p))
			if r.name.Text ~= called then r.name.Text = called end
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			local health = hum and hum.Health / math.max(1, hum.MaxHealth) or p:GetAttribute("Life") or 0
			local apart = p ~= player and away ~= there -- one of you is out there, the other isn't
			if apart then health = 0 end
			r.set(health, UI.life(health))
			r.note.Text = apart and (there and Config.map().Short or royale and "OUT" or "FREEPORT") or tostring(math.ceil(health * (hum and hum.MaxHealth or 100)))
		end
	end
	-- The bar empties as drones fall, or as a Rivals match runs out
	local left = root:GetAttribute(rivals and "TimeLeft" or "DronesLeft") or 0
	local key = rivals and `Round{root:GetAttribute("Round")}` or number
	peak, peakFor = key == peakFor and math.max(peak, left) or math.max(1, left), key
	if away and not royale and not roam then wave.set(left / peak) end
	if not away then
		-- In the Freeport the row shows the gate you picked
		local mode = Config.ModeById[player:GetAttribute("Queue") or ""]
		local wait = player:GetAttribute("GoesIn") or 0
		local leaving = mode ~= nil and player:GetAttribute("GoesIn") ~= nil
		wave.name.Text = mode and mode.Name or "NO GATE PICKED"
		wave.note.Text = leaving and tostring(wait) or mode and "WAITING" or ""
		wave.set(leaving and 1 - wait / (mode.Wait or Config.GateWait) or 0)
	elseif royale then
		-- How long until the circle closes, or until it has closed
		local now, start, stop = workspace:GetServerTimeNow(), root:GetAttribute("ZoneStart") or 0, root:GetAttribute("ZoneStop") or 0
		local waiting = now < start
		local gap = waiting and start - now or stop - now
		if phase == "Countdown" then
			wave.name.Text, wave.note.Text = "STARTS IN", tostring(root:GetAttribute("TimeLeft") or 0)
			wave.set((root:GetAttribute("TimeLeft") or 0) / Config.Royale.Countdown)
		else
			local rules = Config.Royale.Zone[math.max(1, root:GetAttribute("ZoneStage") or 1)]
			wave.name.Text = waiting and "CIRCLE" or gap > 0 and "CLOSING" or "CLOSED"
			wave.note.Text = UI.clock(gap)
			wave.set(gap / (waiting and rules.Wait or rules.Shrink), waiting and BONE or CORAL)
		end
	elseif roam then
		-- First how long the peace lasts, then how long the island stays open
		local rules, now = Config.Roam, workspace:GetServerTimeNow()
		local peace, open = (root:GetAttribute("RoamPvP") or 0) - now, (root:GetAttribute("RoamEnd") or 0) - now
		wave.name.Text, wave.note.Text = peace > 0 and "PEACE" or "PVP ON", UI.clock(peace > 0 and peace or open)
		wave.set(peace > 0 and peace / rules.Peace or open / (rules.Length - rules.Peace), peace > 0 and UI.GREEN or CORAL)
	elseif rivals then
		-- Your own takedowns. SaltlineRivals has what the sides have
		local stats = player:FindFirstChild("leaderstats")
		wave.name.Text = string.format("RIVALS %d:%02d", left // 60, left % 60)
		wave.note.Text = `{stats and stats.Takedowns.Value or 0} DOWN`
	else
		wave.name.Text = `HUNT {number}`
		wave.note.Text = phase == "Fight" and `{left} LEFT` or phase == "Intermission" and "GET READY" or string.upper(phase)
	end
	local wait = root:GetAttribute("ScanIn") or -1
	sounding.frame.Visible = away and wait > 0 and (not touch or wait <= 30)
	-- On a touch screen a row that has nothing to tell isn't there
	wave.frame.Visible = not touch or (if away then royale or roam or rivals or phase ~= "Idle" else player:GetAttribute("Queue") ~= nil and Config.ModeById[player:GetAttribute("Queue")] ~= nil)
	sounding.note.Text = UI.clock(wait)
	local soon = away and wait > 0 and wait <= Config.Scan.Warn
	if soon and not warned then Sounds.play("ScanSoon") end
	warned = soon
	sounding.set(1 - wait / Config.Scan.Every)
	local body = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	-- In the Freeport it says where your gate leads
	local to = not away and player:GetAttribute("Queue") and Config.MapById[player:GetAttribute("MapPick") or ""]
	place.Visible = not touch or to ~= nil and to ~= false
	if to then
		local going = Config.MapById[player:GetAttribute("GoesTo") or ""] -- the others may have outvoted you
		place.Text = "TO " .. (going or to).Name
	elseif body then
		place.Text = placeAt(body.Position)
	end
end

---------------------------------------------------------------- DEAD tag and slow-motion break-up for players who go down
local function goesDown(at)
	Sounds.at("Fall", at)
	task.delay(0.5, Sounds.at, "Derez", at) -- when the first piece breaks off (DeathFX)
end
local function watchPlayer(p)
	local link = nil
	local function watch(character)
		local hum = character:WaitForChild("Humanoid", 10)
		if not hum then return end
		if link then link:Disconnect() end
		link = hum.Died:Connect(function()
			local body = character:FindFirstChild("HumanoidRootPart")
			if body then UI.dead(body.Position - Vector3.new(0, 2.6, 0), gui.Parent, 3.4, character:FindFirstChild("UpperTorso") or body) end
			if body then goesDown(body.Position) end
			DeathFX.play(character)
		end)
	end
	p.CharacterAdded:Connect(watch)
	if p.Character then watch(p.Character) end
end
-- Bots go down the same way
local botLinks = {} -- until it leaves: far away the same bot goes and comes back (streaming)
local function watchBot(model)
	local hum = model:WaitForChild("Humanoid", 10)
	if not hum or not model.Parent or botLinks[model] then return end
	botLinks[model] = hum.Died:Connect(function()
		local body = model:FindFirstChild("HumanoidRootPart")
		if body then UI.dead(body.Position - Vector3.new(0, 2.6, 0), gui.Parent, 3.4, model:FindFirstChild("UpperTorso") or body) end
		if body then goesDown(body.Position) end
		DeathFX.play(model)
	end)
end
task.spawn(function()
	local bots = workspace:WaitForChild("Bots")
	bots.ChildAdded:Connect(watchBot)
	bots.ChildRemoved:Connect(function(model)
		if botLinks[model] then botLinks[model]:Disconnect() end
		botLinks[model] = nil
	end)
	for _, m in bots:GetChildren() do task.spawn(watchBot, m) end
end)
Players.PlayerAdded:Connect(watchPlayer)
for _, p in Players:GetPlayers() do task.spawn(watchPlayer, p) end

remotes.Effect.OnClientEvent:Connect(function(kind, ...)
	if on[kind] then on[kind](...) end
end)
local slow = 0
RunService:BindToRenderStep("SaltlineKit", Enum.RenderPriority.Camera.Value + 2, function(dt)
	local cam, now = workspace.CurrentCamera, os.clock()
	poseBlades(dt)
	stepGuns(dt)
	stepRadar(cam, now)
	slow += dt
	if slow > 0.15 then
		slow = 0
		stepList()
	end
end)

