local rs, p = game:GetService("RunService"), game.Players.LocalPlayer
local char = p.Character local hum, root = char:WaitForChild("Humanoid"), char:WaitForChild("HumanoidRootPart")
local ctx, give = game.ReplicatedStorage.Inputs.PlayContext, workspace:WaitForChild("TestGive")
local out, errs, keys, refused = {}, {}, 0, 0
local con = game:GetService("LogService").MessageOut:Connect(function(m, t) if t == Enum.MessageType.MessageError then table.insert(errs, m:sub(1, 200)) end end)
local con2 = game:GetService("UserInputService").InputBegan:Connect(function() keys += 1 end)
local con3 = game.ReplicatedStorage.Saltline.Remotes.Effect.OnClientEvent:Connect(function(k) if k == "Refused" then refused += 1 end end)
local names = {} for _, c in game.ReplicatedStorage.MovementClips:GetChildren() do local id = c:GetAttribute("AssetId") if id then names[id] = c.Name end end
local function lows() local best, w = nil, 0.5 for _, t in hum.Animator:GetPlayingAnimationTracks() do local n = t.Animation and (names[t.Animation.AnimationId] or t.Animation.Name) if n and n:find("Low") and t.WeightTarget > w then best, w = n, t.WeightTarget end end return best end
local C, FACE = Vector3.new(500, 300, 1180), 1160
local way = Vector3.zero
pcall(function() rs:UnbindFromRenderStep("TestMove") end)
rs:BindToRenderStep("TestMove", 150, function() hum:Move(way, false) end)
local function tool() return char:FindFirstChildOfClass("Tool") end
local function take(kind) give:InvokeServer(kind) task.wait(0.1) local t = p.Backpack:WaitForChild(kind, 3) if t then hum:EquipTool(t) end end
local function to(x, z, look) give:InvokeServer("to", CFrame.lookAlong(C + Vector3.new(x, 3, z), look or -Vector3.zAxis)) task.wait(0.25) end
local bindings = {}
local function key(action) local k = Instance.new("InputBinding") k.Name, k.Type, k.Parent = "Test", Enum.InputBindingType.Scriptable, ctx[action] table.insert(bindings, k) return k end
local function solid(part) return part:IsA("BasePart") and part.Transparency < 0.98 and part.Name ~= "HumanoidRootPart" end
-- how far the closest visible corner is from the wall: gun, and body
local function gap(list) local best, who = 1e3, "" for _, part in list do if part.Parent then local cf, s = part.CFrame, part.Size / 2
	local z = cf.Position.Z - (math.abs(cf.RightVector.Z) * s.X + math.abs(cf.UpVector.Z) * s.Y + math.abs(cf.LookVector.Z) * s.Z) - FACE
	if z < best and math.abs(cf.Position.X - C.X) < 30 then best, who = z, part.Name end end end return best, who end
local function parts(of) local l = {} for _, d in of:GetDescendants() do if solid(d) then table.insert(l, d) end end return l end
-- watches for some seconds. Gives the worst gaps, how often the gun went down, and the last state
local function watch(secs)
	local g, b = parts(tool() or char), {}
	for _, d in char:GetChildren() do if solid(d) then table.insert(b, d) end end
	local w = { gun = 1e3, body = 1e3, gunEnd = 0, bodyEnd = 0, flips = 0, root = 1e3, first = nil }
	local was, t0 = lows() ~= nil, os.clock()
	while os.clock() - t0 < secs do
		rs.Heartbeat:Wait()
		local x, xn = gap(g) local y, yn = gap(b)
		if x < w.gun then w.gun, w.gunWho, w.gunAt = x, xn, root.Position.Z - FACE end
		if y < w.body then w.body, w.bodyWho = y, yn end
		w.gunEnd, w.bodyEnd = x, y
		local dt = os.clock() - (w.t or os.clock()) w.t = os.clock() if x < -0.03 then w.gs = (w.gs or 0) + dt end if y < -0.03 then w.bs = (w.bs or 0) + dt end
		w.root = math.min(w.root, root.Position.Z - FACE) w.rootEnd = root.Position.Z - FACE
		local now = lows() if (now ~= nil) ~= was then was = now ~= nil w.flips += 1 if was and not w.first then w.first = root.Position.Z - FACE end end
		w.low = now or "up" w.n = (w.n or 0) + 1
	end
	w.took = os.clock() - t0
	return w
end
local function say(what, w) table.insert(out, ("%s: gun %.2f (%s, body at %.1f, %.2f s) end %.2f | body %.2f (%s, %.2f s) end %.2f | root min %.2f end %.2f | %s flips %d first down at %s, %d fps"):format(what, w.gun, tostring(w.gunWho), w.gunAt or 0, w.gs or 0, w.gunEnd, w.body, tostring(w.bodyWho), w.bs or 0, w.bodyEnd, w.root, w.rootEnd, tostring(w.low), w.flips, w.first and ("%.1f"):format(w.first) or "-", w.n / w.took)) end
local function done() pcall(function() rs:UnbindFromRenderStep("TestMove") end) con:Disconnect() con2:Disconnect() con3:Disconnect() for _, k in bindings do k:Destroy() end table.insert(out, ("refused %d, keys %d, errors: %s"):format(refused, keys, #errs == 0 and "none" or table.concat(errs, " | "))) return table.concat(out, "\n") end
local cam = workspace.CurrentCamera
local stick = Instance.new("InputBinding") stick.Name, stick.Type, stick.Parent = "Test", Enum.InputBindingType.Scriptable, ctx.Look table.insert(bindings, stick)
local function yawNow() local l = cam.CFrame.LookVector return math.deg(math.atan2(-l.X, -l.Z)) end
-- turns the view: 0 looks at the wall, 90 is to its left
local function turn(a)
	local t0, sign = os.clock(), nil
	while os.clock() - t0 < 4 do
		local d = (a - yawNow() + 180) % 360 - 180
		if math.abs(d) < 1.5 then break end
		stick:Fire(Vector2.new(-math.clamp(d / 40, -0.6, 0.6) - math.sign(d) * 0.03, 0)) rs.RenderStepped:Wait()
	end
	stick:Fire(Vector2.zero) task.wait(0.05) return yawNow()
end

local crouch, aim, fire, reload = key("Crouch"), key("Aim"), key("Fire"), key("Reload")
local function prone(on) for i = 1, 4 do local s = char:GetAttribute("Stance") if on and s == "Prone" or not on and s == nil then break end
	if on then crouch:Fire(true) task.wait(0.6) crouch:Fire(false) task.wait(0.8) else crouch:Fire(true) task.wait(0.06) crouch:Fire(false) task.wait(0.7) end end end
local function faces() local l = root.CFrame.LookVector return math.deg(math.atan2(-l.X, -l.Z)) end
local GW = game.ReplicatedStorage.Saltline.GunWall
local function clip() local best, w = "-", 0.5 for _, t in hum.Animator:GetPlayingAnimationTracks() do local n = t.Animation and (names[t.Animation.AnimationId] or t.Animation.Name) if n and (n:find("Prone") or n:find("Crawl") or n:find("Reload")) and t.WeightTarget >= w then best, w = n, t.WeightTarget end end return best end
local function tell(what, w) table.insert(out, ("%s: gun %.2f (%s, %.2f s) end %.2f | body %.2f (%s, %.2f s) end %.2f | from the wall %.2f | faces %.0f, looks %.0f | %s"):format(what, w.gun, tostring(w.gunWho), w.gs or 0, w.gunEnd, w.body, tostring(w.bodyWho), w.bs or 0, w.bodyEnd, w.rootEnd, faces(), yawNow(), clip())) end

local function lies(phi, extra) local a = math.rad(phi) return math.abs(math.sin(a)) * 0.94 + math.cos(a) * 2.05 + (extra or 0.05) end
-- lying in front of the wall, that is phi degrees to the right of ahead
local function settle(phi, extra) to(0, -20 + lies(phi, extra)) turn(phi) end
local function barrel() local m = tool():FindFirstChild("Muzzle", true) local h = tool().Handle local l = root.CFrame:VectorToObjectSpace((h.CFrame * tool().Grip).LookVector) return math.deg(math.atan2(-l.X, -l.Z)) end
local function chestYaw() local l = root.CFrame:VectorToObjectSpace(char.UpperTorso.CFrame.UpVector) return math.deg(math.atan2(-l.X, -l.Z)) end
local function step() local lt = char.LowerTorso return 0 end
