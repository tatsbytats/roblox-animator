local p, RS, Run = game.Players.LocalPlayer, game.ReplicatedStorage, game:GetService("RunService")
local char = p.Character local hum = char:WaitForChild("Humanoid") local animator = hum:FindFirstChildOfClass("Animator")
local give = workspace:WaitForChild("TestGive")
local out = workspace:FindFirstChild("DrawLog") or Instance.new("StringValue") out.Name, out.Value, out.Parent = "DrawLog", "", workspace
local errs = {} local le = game:GetService("ScriptContext").Error:Connect(function(m, t) table.insert(errs, m .. " @ " .. t:sub(1, 120)) end)
local names = {} for _, c in RS.MovementClips:GetChildren() do local id = c:GetAttribute("AssetId") if id then names[id] = c.Name end end
local touched = false local guard = game:GetService("UserInputService").InputBegan:Connect(function() touched = true end)
local function go() if touched then error("the user is playing", 0) end end
local HELD = CFrame.Angles(math.rad(50), 0, 0)
local CLAW = CFrame.Angles(0, 0, math.pi) * CFrame.Angles(math.pi / 2, 0, 0)
local RING, FLAT = 0.6, CFrame.Angles(-math.pi / 2, 0, 0) -- the middle of the ring over the grip; the butterfly knife is modelled standing up
local TOSSED = { CombatKnife = true, Karambit = true, ButterflyKnife = true, Tomahawk = true }
local tosses = nil -- [animation id] = { { Time, Turn, A, B }, ... }
local tossing = setmetatable({}, { __mode = "k" }) -- [tool] = { at, track, keys, hinges }
local function hinge(t, name, turn)
	local w = t.hinges[name]
	t[name] = turn
end
local function tossed(p, tool)
	if not TOSSED[tool.Name] then return nil end
	local now, t = os.clock(), tossing[tool]
	if not t then
		t = { at = 0, hinges = {} }
		tossing[tool] = t
		for _, d in tool.Name == "ButterflyKnife" and tool:GetDescendants() or {} do
			if d:IsA("Weld") and (d.Name == "HandleA" or d.Name == "HandleB") then t.hinges[d.Name] = { d, d.C0 } end
		end
	end
	if t.track and not t.track.IsPlaying then
		t.track = nil
		hinge(t, "HandleA", CFrame.identity) hinge(t, "HandleB", CFrame.identity)
	end
	if not t.track then
		if now - t.at < 0.08 then return nil end
		t.at = now
		if not tosses then
			tosses = {}
			for _, clip in RS.MovementClips:GetChildren() do
				local id, keys = clip.Name:find("Draw$") and clip:GetAttribute("AssetId"), {}
				for _, key in id and clip:GetKeyframes() or {} do
					local turn = key:FindFirstChild("Handle", true)
					local a, b = turn and turn:FindFirstChild("HandleA"), turn and turn:FindFirstChild("HandleB")
					if turn then table.insert(keys, { Time = key.Time, Turn = turn.CFrame, A = a and a.CFrame or CFrame.identity, B = b and b.CFrame or CFrame.identity }) end
				end
				if #keys > 1 then
					table.sort(keys, function(x, y) return x.Time < y.Time end)
					tosses[id] = keys
				end
			end
		end
		local hum = p.Character:FindFirstChildOfClass("Humanoid")
		local animator = hum and hum:FindFirstChildOfClass("Animator")
		for _, track in animator and animator:GetPlayingAnimationTracks() or {} do
			local keys = track.Animation and tosses[track.Animation.AnimationId]
			if keys then t.track, t.keys = track, keys end
		end
		if not t.track then return nil end
	end
	local at, keys, i = t.track.TimePosition, t.keys, 2
	while i < #keys and keys[i].Time < at do i += 1 end
	local a, b = keys[i - 1], keys[i]
	local k = math.clamp((at - a.Time) / (b.Time - a.Time), 0, 1)
	local turn = a.Turn:Lerp(b.Turn, k)
	hinge(t, "HandleA", a.A:Lerp(b.A, k)) hinge(t, "HandleB", a.B:Lerp(b.B, k))
	if tool.Name == "ButterflyKnife" then return HELD * FLAT * turn * FLAT:Inverse() end
	if tool.Name == "Tomahawk" then return turn * HELD end
	return CFrame.new(0, RING, 0) * turn * CFrame.new(0, -RING, 0) * CLAW
end

local JOINTS = {} for _, l in { "UpperTorso", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm" } do for _, j in char[l]:GetChildren() do if j:IsA("AnimationConstraint") or j:IsA("Motor6D") then table.insert(JOINTS, { l, j }) end end end
local function angle(a, b) local _, g = (a:Inverse() * b):ToAxisAngle() return math.deg(math.abs(g)) end
local function watch(label, long, during)
	local d, before, t0 = { most = 0, mostAt = "", draw = {}, base = {}, far = 0, off = 0, offs = 0, sounds = {}, hinge = 0, last = 0 }, {}, os.clock()
	local rest = {}
	local sc = char.DescendantAdded:Connect(function(x) if x:IsA("Sound") then table.insert(d.sounds, ("%.2f"):format(os.clock() - t0)) end end)
	local wc = workspace.DescendantAdded:Connect(function(x) if x:IsA("Sound") and not x:IsDescendantOf(char) then table.insert(d.sounds, ("w%.2f"):format(os.clock() - t0)) end end)
	local c = Run.PreRender:Connect(function()
		local at, tool = os.clock() - t0, char:FindFirstChildOfClass("Tool")
		for _, j in JOINTS do local now = j[2].Transform if before[j[1]] then local g = angle(before[j[1]], now) if g > d.most then d.most, d.mostAt = g, ("%s %.2f"):format(j[1], at) end end before[j[1]] = now end
		for _, t in animator:GetPlayingAnimationTracks() do local n = names[t.Animation.AnimationId] if n and t.WeightTarget > 0.4 then if n:find("Draw$") then d.draw[n] = math.max(d.draw[n] or 0, t.TimePosition) if not d.first then d.first = at end d.last = at elseif at > long - 0.3 then d.base[n] = true end end end
		if tool then
			local g = char:GetAttribute("BladeGrip")
			if g then d.far = math.max(d.far, g.Position.Magnitude) end
			local mine = tossed(p, tool)
			if mine and g then d.offs += 1 d.off = math.max(d.off, (mine.Position - g.Position).Magnitude + angle(mine, g) / 90) end
		end
	end)
	if during then task.spawn(during) end
	task.wait(long) c:Disconnect() sc:Disconnect() wc:Disconnect()
	local tool, g = char:FindFirstChildOfClass("Tool"), char:GetAttribute("BladeGrip")
	local dl, bl = {}, {} for n, k in d.draw do table.insert(dl, n .. " to " .. ("%.2f"):format(k)) end for n in d.base do table.insert(bl, n) end table.sort(bl)
	out.Value ..= ("%-24s %s from %.2f | fastest %.0f deg %s | out of the hand %.2f, at the end %.2f | others see it off by %.3f (%d) | then %s | sounds %s\n"):format(label, table.concat(dl, " "), d.first or -1, d.most, d.mostAt, d.far, g and g.Position.Magnitude or 0, d.off, d.offs, table.concat(bl, ","), table.concat(d.sounds, " "))
end
local function take(kind) local t = p.Backpack:WaitForChild(kind, 3) hum:EquipTool(t) end
task.spawn(function()
	local ok, e = pcall(function()
		for _, aid in { "Bandage", "Medkit" } do
			go() hum:UnequipTools() give:InvokeServer("Katana") task.wait(0.4) take("Katana") task.wait(1.2) give:InvokeServer("hurt") task.wait(0.2)
			local seen, full, prop, drew, t0 = {}, 0, 0, false, os.clock()
			local w = Run.PreRender:Connect(function() for _, t in animator:GetPlayingAnimationTracks() do local n = names[t.Animation.AnimationId] if n == aid then seen[n] = math.max(seen[n] or 0, t.TimePosition) elseif n == "KatanaDraw" and next(seen) then drew = true end end if char:GetAttribute("HandsFull") then full += 1 end if char:FindFirstChild("AidProps") then prop += 1 end end)
			give:InvokeServer(aid) task.wait(0.3)
			while p:GetAttribute("Healing") and os.clock() - t0 < 7 do task.wait() end
			local long = os.clock() - t0 task.wait(0.6) w:Disconnect()
			out.Value ..= ("%s healed in %.1f s, clip to %.2f, hands full %d frames, props %d frames, katana drawn again %s, health %.0f\n"):format(aid, long, seen[aid] or -1, full, prop, tostring(drew), hum.Health)
		end
	end)
	hum:UnequipTools()
	out.Value ..= (ok and "done" or "STOPPED " .. tostring(e)) .. " | errors: " .. (#errs == 0 and "none" or table.concat(errs, " || "):sub(1, 900)) .. "\nEND"
	le:Disconnect() guard:Disconnect()
end)
return "started"
