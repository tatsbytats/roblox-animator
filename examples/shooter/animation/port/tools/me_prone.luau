give:InvokeServer("to", Vector3.new(0, 14, 75)) task.wait(0.6)
local key = Instance.new("InputBinding") key.Name = "Test" key.Type = Enum.InputBindingType.Scriptable key.Parent = ctx.Crouch
local function press(t) key:Fire(true) task.wait(t) key:Fire(false) end
local good, bad, side = 0, {}, 1
for kind, set in WANT do
	if char:GetAttribute("Stance") then press(0.06) task.wait(0.35) end
	take(kind) task.wait(0.25) press(0.42) task.wait(0.75) local a = on("Prone$")
	way = Vector3.new(side, 0, 0) side = -side task.wait(0.8) local b = on("Crawl$") way = Vector3.zero
	if a == set .. "Prone" and b == set .. "Crawl" then good += 1 else table.insert(bad, ("%s: %s, %s (%s)"):format(kind, a, b, tostring(char:GetAttribute("Stance")))) end
end
table.insert(out, ("%d of 14 melee lie and crawl in their own hold. %s"):format(good, table.concat(bad, "; ")))
if char:GetAttribute("Stance") then press(0.06) task.wait(0.4) end
take("Breakwater") task.wait(0.5)
local cuts = {}
for i = 1, 5 do give:InvokeServer("block", root.Position + root.CFrame.LookVector * 60 + Vector3.new(i * 4 - 12, 2, 0), 20) task.wait(0.09) table.insert(cuts, on("^BreakwaterCut")) task.wait(0.25) end
give:InvokeServer("block")
table.insert(out, "Breakwater against five bullets: " .. table.concat(cuts, ", "))
key:Destroy()
return done()
