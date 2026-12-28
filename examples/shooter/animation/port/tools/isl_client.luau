local old = game.ReplicatedStorage:FindFirstChild("AllSeen") if old then old:Destroy() end
local RS = game:GetService("RunService")
local log = Instance.new("StringValue") log.Name, log.Parent = "AllSeen", game.ReplicatedStorage
local t0 = os.clock()
local function say(s) log.Value ..= ("%.1f %s\n"):format(os.clock() - t0, s) end
game:GetService("LogService").MessageOut:Connect(function(m, k) if k == Enum.MessageType.MessageError or k == Enum.MessageType.MessageWarning and m:find("Saltline") then say("ERROR " .. m:sub(1, 240)) end end)
local folder, seen, rags = workspace:WaitForChild("Drones"), {}, {}
local frames, slow, began = 0, 0, os.clock()
RS.PostSimulation:Connect(function(dt)
	frames += 1 if dt > 1 / 30 then slow += 1 end
	for _, m in folder:GetChildren() do
		if m:GetAttribute("Down") or m.Name == "Egg" then continue end
		local s = seen[m]
		if not s then s = { most = 0, at = "", last = {}, moved = 0 } seen[m] = s end
		for _, j in m:GetDescendants() do if j:IsA("Motor6D") then
			local c = j.Transform
			if s.last[j] then local _, a = (s.last[j]:Inverse() * c):ToAxisAngle() a = math.abs(math.deg(a)) / math.max(1, dt * 60) s.moved += a if a > s.most and not j.Parent.Name:find("Wing") then s.most, s.at = a, j.Parent.Name .. " in " .. tostring(m:GetAttribute("Act")) end end
			s.last[j] = c
		end end
	end
	for m, s in seen do if (not m.Parent or m:GetAttribute("Down")) and not s.done then s.done = true say(("%s: moved %d, most in a frame %.0f (%s), %.0f fps, %d slow"):format(m.Name, s.moved, s.most, s.at, frames / (os.clock() - began), slow)) frames, slow, began = 0, 0, os.clock() end end
	for _, x in workspace.CurrentCamera:GetChildren() do if x.Name == "Ragdoll" and not rags[x] then rags[x] = true say("   a body goes limp, " .. #x:GetChildren() .. " parts") end end
end)
return "watching " .. game.PlaceId
