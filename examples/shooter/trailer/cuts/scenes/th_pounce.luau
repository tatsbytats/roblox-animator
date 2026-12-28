-- thumbnails: Scyther, Pounce
S.clear() local D=V(-.866,0,.5) local R=V(.5,0,.866) local O=V(-48,30,-150)
S.noob("Bait","AK47",O+D*34,-D)
S.mob("foe","Scyther",O,D,60)
task.delay(1.3,function() S.act("foe","Pounce","Bait") end)
--ACT
local D=V(-.866,0,.5) local R=V(.5,0,.866) local O=V(-48,0,-150)
C.actor("Bait")
return C.capture("th_pounce",3.3)
