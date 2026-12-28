-- thumbnails: Lugworm, Breach
S.clear() local D=V(-.866,0,.5) local R=V(.5,0,.866) local O=V(-48,30,-150)
S.noob("Bait","AK47",O+D*26,-D)
S.mob("foe","Lugworm",O,D,60)
task.delay(1.2,function() S.act("foe","Breach","Bait") end)
--ACT
local D=V(-.866,0,.5) local R=V(.5,0,.866) local O=V(-48,0,-150)
C.actor("Bait")
return C.capture("th_breach",4)
