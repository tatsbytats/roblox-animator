-- Scuttler: the claw blow (the man stands out of reach, so nothing is inside anything)
S.clear() local D=V(-.866,0,.5) local R=V(.5,0,.866) local O=V(-48,30,-150)
S.noob("Bait","AK47",O+D*25,-D)
S.mob("scut","Grunt",O,D,20)
task.delay(1,function() S.act("scut","Claws","Bait") end)
--ACT
local D=V(-.866,0,.5) local R=V(.5,0,.866) local O=V(-48,0,-150)
C.actor("Bait")
return C.capture("i_claw",2)
