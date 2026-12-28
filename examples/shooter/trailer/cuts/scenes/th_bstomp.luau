-- thumbnails: Broodmaw, Stomp
S.clear() local D=V(-.866,0,.5) local R=V(.5,0,.866) local O=V(-48,30,-150)
S.noob("Bait","AK47",O+D*24,-D)
S.mob("foe","Broodmaw",O,D,60)
task.delay(4.5,function() S.act("foe","Stomp","Bait") end)
--ACT
local D=V(-.866,0,.5) local R=V(.5,0,.866) local O=V(-48,0,-150)
C.actor("Bait")
return C.capture("th_bstomp",7)
