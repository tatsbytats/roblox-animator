give:InvokeServer("to", Vector3.new(0, 14, 62)) task.wait(0.5)
local clips = game.ReplicatedStorage.MovementClips
-- how far the clip itself turns the gun in the hand
local function most(name) local m = 0 for _, d in clips[name]:GetDescendants() do if d.Name == "Handle" then local _, a = d.CFrame:ToAxisAngle() m = math.max(m, math.deg(math.abs(a))) end end return m end
for _, g in { { "AWM", "AWMFire" }, { "SVD", "SVDFire" }, { "BarrettM82", "BarrettFire" } } do
	take(g[1]) task.wait(1.3)
	local tool = char:FindFirstChildOfClass("Tool")
	local weld = char.RightHand:FindFirstChild("RightGrip")
	local rest, turned, played = weld and weld.C0, 0, "-"
	tool:SetAttribute("Shot", os.clock())
	local t0 = os.clock()
	while os.clock() - t0 < 1.6 do
		local w = char.RightHand:FindFirstChild("RightGrip")
		if w and rest then local _, a = (rest:Inverse() * w.C0):ToAxisAngle() turned = math.max(turned, math.deg(math.abs(a))) end
		if played == "-" then played = on("Fire") end
		rs.PreRender:Wait()
	end
	table.insert(out, ("%s: plays %s, gun turns %.1f deg in the hand (the clip says %.1f)"):format(g[1], played, turned, most(g[2])))
end
-- a slide with a gun: run, then crouch
take("AK47") task.wait(0.8)
local function key(action) local k = Instance.new("InputBinding") k.Name, k.Type, k.Parent = "Test", Enum.InputBindingType.Scriptable, ctx[action] return k end
local crouch, sprint = key("Crouch"), key("Sprint")
way = Vector3.new(1, 0, 0) sprint:Fire(true) task.wait(1.1)
crouch:Fire(true) task.wait(0.06) crouch:Fire(false)
local slid, t0 = "-", os.clock()
while os.clock() - t0 < 0.8 do if slid == "-" then slid = on("Slide") end rs.PreRender:Wait() end
table.insert(out, "run and crouch with the AK-47: " .. slid .. ", Sliding " .. tostring(char:GetAttribute("Sliding")) .. ", speed " .. math.round(root.AssemblyLinearVelocity.Magnitude))
way = Vector3.zero sprint:Fire(false) crouch:Destroy() sprint:Destroy()
return done()
