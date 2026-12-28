-- Scuttler: it draws back over somebody who stands just out of reach and fires
S.clear() local D=V(-.866,0,.5) local R=V(.5,0,.866) local O=V(-48,30,-150)
S.noob("Bait","AK47",O+D*19,-D)
S.mob("scut","Grunt",O,D,60)
task.delay(1.25,function() S.act("scut","Claws","Bait") end)
--ACT
local D=V(-.866,0,.5) local R=V(.5,0,.866) local O=V(-48,0,-150)
local b=C.actor("Bait") local function at() for _,m in workspace.Drones:GetChildren() do if m.PrimaryPart then return m.PrimaryPart.Position+V(0,1,0) end end return O end
C.mine,b.exact=b,at b:look(at)
return C.capture("i_pov",2,function() task.wait(.2) for _=1,12 do b:fire(at,1) task.wait(.085) end end)
