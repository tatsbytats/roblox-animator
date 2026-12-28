-- the healing test, this screen: uses the real key's remote and watches the hands, the props, the weapon and the draw every frame
local RS, Run = game:GetService("ReplicatedStorage"), game:GetService("RunService")
local p = game.Players.LocalPlayer local char = p.Character local hum = char:WaitForChild("Humanoid")
local give, use = workspace:WaitForChild("TestGive", 10), RS.Saltline.Remotes.Aid
local out = workspace:FindFirstChild("AidLog") or Instance.new("StringValue") out.Name, out.Value, out.Parent = "AidLog", "", workspace
local errs = {} local le = game:GetService("ScriptContext").Error:Connect(function(m, t) table.insert(errs, m .. " @ " .. t:sub(1, 160)) end)
local ids = {} for _, n in { "Bandage", "BandageProne", "Medkit", "MedkitProne" } do ids[RS.MovementClips[n]:GetAttribute("AssetId"):match("%d+")] = n end
local names = {} for _, c in RS.MovementClips:GetChildren() do local id = c:GetAttribute("AssetId") if id then names[id:match("%d+")] = c.Name end end
local animator = hum:FindFirstChildOfClass("Animator")
local JOINTS = {} for _, l in { "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand", "UpperTorso" } do for _, j in char[l]:GetChildren() do if j:IsA("AnimationConstraint") or j:IsA("Motor6D") then table.insert(JOINTS, { l, j }) end end end
local function hold(kind) hum:UnequipTools() task.wait(0.15) if not kind then return end local t = p.Backpack:FindFirstChild(kind) if t then hum:EquipTool(t) end task.wait(1.4) end
local function case(label, id, during)
	give:InvokeServer("hurt") task.wait(0.25)
	local d = { seen = {}, frames = 0, hid = 0, full = 0, gap = 0, most = 0, mostAt = "", wraps = 0, worn = 0, len = 0, last = 0, spray = false, base = {} }
	local before, t0 = {}, os.clock()
	local c = Run.PostSimulation:Connect(function()
		d.frames += 1
		local at = os.clock() - t0
		for _, j in JOINTS do local now = j[2].Transform if before[j[1]] then local _, g = (before[j[1]]:Inverse() * now):ToAxisAngle() g = math.deg(math.abs(g)) if g > d.most then d.most, d.mostAt = g, ("%s %.2f"):format(j[1], at) end end before[j[1]] = now end
		for _, t in animator:GetPlayingAnimationTracks() do local n = names[t.Animation.AnimationId:match("%d+") or ""] if n and t.WeightTarget > 0.4 then if ids[t.Animation.AnimationId:match("%d+")] then d.seen[n] = (d.seen[n] or 0) + 1 d.last = t.TimePosition elseif at > 0.4 and at < 1.2 then d.base[n] = true elseif n:find("Draw$") then d.draw = n end end end
		local prop, tool = char:FindFirstChild("AidProps"), char:FindFirstChildOfClass("Tool")
		if char:GetAttribute("HandsFull") then d.full += 1
			local clear = true if tool then for _, x in tool:GetDescendants() do if x:IsA("BasePart") and x.Transparency < 1 then clear = false end end end if clear then d.hid += 1 end
			local gear = tool and char:FindFirstChild("Gear") and char.Gear:FindFirstChild("Worn" .. tool.Name) if gear then for _, x in gear:GetDescendants() do if x:IsA("BasePart") and x.Transparency < 1 then d.worn += 1 break end end end
		end
		local n = 0 if prop then for _, x in prop:GetChildren() do if x:IsA("BasePart") then if x.Name:find("Wrap") and x.Transparency < 1 then n += 1 end if x.Name == "Roll" and x.Transparency < 1 then d.gap = math.max(d.gap, (x.Position - char.RightHand.Position).Magnitude) end end end local s = prop:FindFirstChild("Spray", true) if s and s.Enabled then d.spray = true end end
		d.wraps = math.max(d.wraps, n)
	end)
	use:FireServer(id)
	local t1 = os.clock() while not p:GetAttribute("Healing") and os.clock() - t1 < 1 do task.wait() end
	local began = os.clock()
	if during then task.spawn(during) end
	while p:GetAttribute("Healing") and os.clock() - began < 7 do task.wait() end
	d.len = os.clock() - began
	task.wait(0.35)
	local tool, left = char:FindFirstChildOfClass("Tool"), 0
	if tool then for _, x in tool:GetDescendants() do if x:IsA("BasePart") and x.Transparency >= 1 and not x:FindFirstChildOfClass("SpecialMesh") then left += 1 end end end
	task.wait(0.35) c:Disconnect()
	local seen, base = {}, {} for n, k in d.seen do table.insert(seen, n .. "x" .. k) end for n in d.base do table.insert(base, n) end table.sort(base)
	local life, b, m = give:InvokeServer("life")
	out.Value ..= ("%-26s healed in %.2f s | clips %s to %.2f | hands full %d, weapon hidden %d, worn %d | wraps %d roll gap %.2f spray %s | after: hidden parts %d full %s draw %s | fastest %.0f deg %s | under %s | life %d b%s m%s\n"):format(label, d.len, table.concat(seen, " "), d.last, d.full, d.hid, d.worn, d.wraps, d.gap, tostring(d.spray), left, tostring(char:GetAttribute("HandsFull")), tostring(d.draw), d.most, d.mostAt, table.concat(base, ","), life, tostring(b), tostring(m))
	task.wait(0.4)
end
local keys = RS.Inputs.PlayContext
local touched = false
local guard = game:GetService("UserInputService").InputBegan:Connect(function() touched = true end) -- they play: hands off
local function go() if touched then error("the user is playing", 0) end end
local base = {}
task.spawn(function()
	local home = char:GetPivot()
	local ok, e = pcall(function()
		local mine = {} for _, t in p.Backpack:GetChildren() do table.insert(mine, t.Name) end out.Value ..= "backpack " .. table.concat(mine, ", ") .. "\n"
		task.wait(0.2) go() hold("DoubleBarrel") case("carried shotgun, medkit", "Medkit")
		go() case("a second one at once", "Bandage", function() task.wait(1) local n = 0 for _, m in char:GetChildren() do if m.Name == "AidProps" then n += 1 end end out.Value ..= "props at once: " .. n .. "\n" end)
		go() keys.Crouch:Fire(true) task.wait(0.55) keys.Crouch:Fire(false) task.wait(0.8)
		go() case("lying, medkit", "Medkit", function() task.wait(3) if char:FindFirstChild("AidProps") then local c = char.AidProps.Case local g = workspace:Raycast(c.Position + Vector3.yAxis, Vector3.new(0, -8, 0)) out.Value ..= ("bottom of the case over the ground %.2f\n"):format(c.Position.Y - 0.18 - (g and g.Position.Y or 0)) end end)
	end)
	give:InvokeServer("home", home)
	out.Value ..= (ok and "done" or "STOPPED " .. tostring(e)) .. " | errors: " .. (#errs == 0 and "none" or table.concat(errs, " || "):sub(1, 900)) .. "\nEND"
	le:Disconnect() guard:Disconnect()
end)
return "started"
