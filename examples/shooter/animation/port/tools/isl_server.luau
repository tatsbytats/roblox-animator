for _, n in { "AllLog", "AllSeen" } do local v = game.ReplicatedStorage:FindFirstChild(n) if v then v:Destroy() end end
for _, m in workspace.Drones:GetChildren() do m:Destroy() end
local plr = game.Players:GetPlayers()[1] or game.Players.PlayerAdded:Wait()
local char = plr.Character or plr.CharacterAdded:Wait()
task.wait(2)
local SSS, RS = game.ServerScriptService, game.ReplicatedStorage
local O = Vector3.new(-6000, 90, 6000)
if workspace:FindFirstChild("AllTest") then workspace.AllTest:Destroy() end
local arena = Instance.new("Folder") arena.Name = "AllTest" arena.Parent = workspace
local function block(size, at, name) local p = Instance.new("Part") p.Name, p.Size, p.Position, p.Anchored, p.Parent = name or "Block", size, O + at, true, arena return p end
block(Vector3.new(260, 4, 260), Vector3.new(0, -2, 0), "Ground").Color = Color3.fromRGB(90, 110, 80)
for i = -1, 1 do block(Vector3.new(4, 50, 4), Vector3.new(i * 9, 25, 14), "Tree").Color = Color3.fromRGB(110, 80, 60) end
char.HumanoidRootPart.CFrame = CFrame.new(O + Vector3.new(0, 4, -20))
char.HumanoidRootPart.Anchored = false
local log = Instance.new("StringValue") log.Name, log.Parent = "AllLog", RS
local t0 = os.clock()
local function say(s) log.Value ..= ("%.1f %s\n"):format(os.clock() - t0, s) end
task.spawn(function() local ok, err = xpcall(function()
	local Config = require(RS.Saltline.Config)
	Config.inRoam = function() return true end
	for k in Config.Roam.Count do local none = {} for n in Config.Mobs do none[n] = 0 end Config.Roam.Count[k] = none end
	local Brood = require(SSS.SaltlineBrood)
	local hatch, was = nil, Brood.setup
	Brood.setup = function(lent, h) hatch = h return was(lent, h) end
	local fresh = SSS.SaltlineRoam:Clone() fresh.Name = "RoamForTest" fresh.Parent = SSS
	local Roam = require(fresh)
	local effect, drones, field = RS.Saltline.Remotes.Effect, {}, { [plr] = true }
	local folder = workspace.Drones
	local function living(p) local c = p.Character local h, r = c and c:FindFirstChildOfClass("Humanoid"), c and c:FindFirstChild("HumanoidRootPart") if r and h.Health > 0 then return c, h, r end end
	local function cast(from, way) local q = RaycastParams.new() q.FilterDescendantsInstances = { folder, plr.Character } return workspace:Raycast(from, way, q) end
	local function all(...) effect:FireAllClients(...) end
	Roam.setup({ hidden = function() return false end, living = living, cast = cast, groundY = function(x, z) local h = cast(Vector3.new(x, 160, z), Vector3.new(0, -220, 0)) return h and h.Position.Y or 0 end,
		tell = function(p, ...) effect:FireClient(p, ...) end, banner = function() end, field = field, moving = {}, telegraph = function() end, drones = drones, folder = folder, send = function() end,
		toField = function(kind, ...) if kind == "MobSlam" or kind == "MobSpew" or kind == "MobSpewEnd" then say("event " .. kind) end all(kind, ...) end, guard = function() return false end, everyone = all })
	Roam.prepare()
	say("prepared")
	task.spawn(function() local a, b = pcall(Roam.run) say("run ended " .. tostring(b)) end)

	char.Humanoid.MaxHealth, char.Humanoid.Health = 1e6, 1e6
	task.spawn(function() while task.wait(0.2) and arena.Parent do -- it stays there, and stays alive
		local c = plr.Character local h, r = c and c:FindFirstChildOfClass("Humanoid"), c and c:FindFirstChild("HumanoidRootPart")
		if h and r then h.Health = h.MaxHealth if (r.Position - (O + Vector3.new(0, 4, -20))).Magnitude > 12 then say("back in place") r.CFrame, r.AssemblyLinearVelocity = CFrame.new(O + Vector3.new(0, 4, -20)), Vector3.zero end end
	end end)
	hatch("Boss", O + Vector3.new(60, 0, 80), plr) task.wait(0.5)
	for _, x in { { "Tender", 5, 60 }, { "Lantern", 7, 40 }, { "Brute", 5, 30 }, { "Grunt", 4.5, 26 } } do
		local d = hatch(x[1], O + Vector3.new(0, 0, x[3] - 20), plr)
		local model = type(d) == "table" and d.base and d.base.Parent
		if type(d) ~= "table" or not model then say("NO " .. x[1]) continue end
		say("== " .. x[1])
		local c = model:GetAttributeChangedSignal("Act"):Connect(function() say("   act " .. tostring(model:GetAttribute("Act"))) end)
		if x[1] == "Puffer" then task.wait(1.5) d.hp = d.spec.Health * 0.4 model:SetAttribute("Health", d.hp) end
		task.wait(x[2])
		c:Disconnect()
		if not d.dead and model.Parent then
			effect:FireAllClients("Shot", plr, "AK47", d.base.Position + Vector3.new(4, 0, -30), { Vector3.new(-0.1, 0, 1) })
			drones[model] = nil d.dead = true local at = d.base.Position Roam.fall(model, d) Roam.felled(d, at)
		else say("   it is gone by itself") end
		task.wait(0.4)
	end
	task.wait(2)
end, debug.traceback) if not ok then say("ERR " .. tostring(err)) end say("END") end)
return "armed"
