-- Film A 8: a Roller at full speed, a dive out of its way
S.clear()
S.noob("Hero","M4A1",V(-318,30,70),X)
S.mob("roll","Roller",V(-272,30,60),-X,9)
task.delay(1.5,function() S.act("roll","Roll","Hero") end)
--ACT
local h=C.actor("Hero") local function r() for _,m in workspace.Drones:GetChildren() do if m.PrimaryPart then return m.PrimaryPart.Position end end return V(-330,8,60) end
return C.capture("a_roll",5,function() h:go({V(-306,0,66)},14) while (r()-h.root.Position).Magnitude>24 do task.wait() end h:go({V(-302,0,100)},25) task.wait(.12) h:dive() while h.act do task.wait() end
 h:stop() h:look(r) task.wait(.3) h:burst(r,14,.06,30) end)
