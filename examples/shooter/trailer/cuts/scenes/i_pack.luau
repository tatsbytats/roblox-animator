-- Scuttler: five after one man, in a wedge
S.clear() local D=V(-.866,0,.5) local R=V(.5,0,.866) local O=V(-48,30,-150)
S.noob("Bait","AK47",O+D*32,D)
for i,p in {{0,0},{-15,-15},{-15,15},{-30,-9},{-30,10}} do S.mob("p"..i,"Grunt",O+D*p[1]+R*p[2],D,20) end
--ACT
local D=V(-.866,0,.5) local R=V(.5,0,.866) local O=V(-48,0,-150)
local b=C.actor("Bait")
return C.capture("i_pack",3,function() task.wait(.3) b:go({O+D*54},18) end)
