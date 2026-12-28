-- Scuttler: a leap from open ground, legs hanging behind, and down on all six
S.clear() local D=V(-.866,0,.5) local R=V(.5,0,.866) local O=V(-48,30,-150)
S.noob("Bait","AK47",O+D*48,-D)
S.mob("scut","Grunt",O-D*10,D,20)
task.delay(1.3,function() local b=S.mobs.scut.base b:SetNetworkOwner(nil) b.AssemblyLinearVelocity=D*32+V(0,66,0) end)
--ACT
local D=V(-.866,0,.5) local R=V(.5,0,.866) local O=V(-48,0,-150)
C.actor("Bait")
return C.capture("i_leap",2.5)
