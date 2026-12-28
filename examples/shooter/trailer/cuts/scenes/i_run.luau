-- Scuttler: after somebody at full speed, on open salt, the sun on its face
S.clear() local D=V(-.866,0,.5) local R=V(.5,0,.866) local O=V(-48,30,-150)
S.noob("Bait","AK47",O+D*8,D)
S.mob("scut","Grunt",O-D*18,D,20)
--ACT
local D=V(-.866,0,.5) local R=V(.5,0,.866) local O=V(-48,0,-150)
local b=C.actor("Bait")
return C.capture("i_run",4.5,function() task.wait(.6) b:go({O+D*50},19) end)
