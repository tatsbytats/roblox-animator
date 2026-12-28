give:InvokeServer("to", Vector3.new(0, 4, 0)) task.wait(1)
for i = 1, 2 do for _, kind in { "Tomahawk", "Kukri" } do
	take(kind) way = Vector3.zero task.wait(0.8) local a = on("Tread$") local h = hand() way = true task.wait(0.9)
	table.insert(out, ("%s: in hand %s, %s, %s, %s"):format(kind, h, a, on("Swim$"), hum:GetState().Name))
end end
way = Vector3.zero
return done()
