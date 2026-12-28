give:InvokeServer("to", Vector3.new(0, 14, 48)) take("AK47") task.wait(0.6)
way = Vector3.new(0, 0, -1)
local t0 = os.clock() while hum:GetState() ~= Enum.HumanoidStateType.Swimming and os.clock() - t0 < 5 do rs.Heartbeat:Wait() end
task.wait(1.2) table.insert(out, "with the AK-47 into the water: in hand " .. hand() .. ", plays " .. on("Swim"))
ctx.Weapon1:Fire(true) task.wait(0.15) pcall(function() ctx.Weapon1:Fire(false) end)
local said = "no message" for _, d in p.PlayerGui:GetDescendants() do if d:IsA("TextLabel") and d.Text:find("IN THE WATER") then said = d.Text end end
table.insert(out, "pressing 1: " .. said .. ", in hand " .. hand())
local good, bad = 0, {}
for kind, set in WANT do
	take(kind) way = Vector3.zero task.wait(0.75) local a = on("Tread$") way = true task.wait(0.85) local b = on("Swim$")
	if a == set .. "Tread" and b == set .. "Swim" then good += 1 else table.insert(bad, ("%s: %s, %s (%s)"):format(kind, a, b, hum:GetState().Name)) end
end
table.insert(out, ("%d of 14 melee float and swim in their own hold. %s"):format(good, table.concat(bad, "; ")))
hum:UnequipTools() way = true task.wait(0.8) table.insert(out, "empty hands: " .. on("Swim$"))
way = Vector3.zero
return done()
