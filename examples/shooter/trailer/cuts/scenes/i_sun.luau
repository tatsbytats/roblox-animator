-- Scuttler: the low sun behind it, claws up, and then after its man
S.clear() local D=V(-.866,0,.5) local R=V(.5,0,.866) local O=V(-48,30,-150)
S.noob("Bait","AK47",O-D*27,D)
S.mob("scut","Grunt",O+D*6,-D,20)
task.delay(1.2,function() S.act("scut","Claws","Bait") end)
--ACT
local D=V(-.866,0,.5) local R=V(.5,0,.866) local O=V(-48,0,-150)
local b=C.actor("Bait")
return C.capture("i_sun",4,function() task.wait(.6) b:go({O-D*56},18) end)
