-- Film A 1-3: straight at the Keeper through its missiles, a slide under it, and the gun up at its lamp from behind
S.clear()
S.noob("Hero","M4A1",V(200,40,-120),-X)
S.mob("boss","Boss",V(128,70,-124),X,12)
task.delay(2.2,function() S.act("boss","Missiles","Hero") end)
--ACT
local h=C.actor("Hero")
return C.capture("a_keep",8.5,function()
 task.wait(.9) h:go({V(150,0,-124),V(128,0,-122),V(104,0,-112),V(84,0,-106)},25)
 while h.root.Position.X>152 do task.wait() end h:slide()
 while h.act do task.wait() end
 while h.root.Position.X>87 do task.wait() end h:stop() h:look(function() local m=workspace.Drones:FindFirstChildWhichIsA("Model") return m and m.PrimaryPart.Position+V(0,9,0) or V(98,24,-121) end)
 task.wait(.35) h:burst(function() local m=workspace.Drones:FindFirstChildWhichIsA("Model") return m and m.PrimaryPart.Position+V(0,9,0) or V(98,24,-121) end,16,.085)
end)
