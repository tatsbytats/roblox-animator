-- thumbnails: the katana's three cuts, standing, whole body
S.clear() local D=V(-.866,0,.5) local R=V(.5,0,.866) local O=V(-48,30,-150)
S.noob("Hero","Katana",O,D) S.noob("Two","Katana",O+R*24,D) S.noob("Three","Katana",O-R*24,D)
--ACT
local D=V(-.866,0,.5) local R=V(.5,0,.866) local O=V(-48,0,-150)
for _,n in {"Hero","Two","Three"} do C.actor(n) end
return C.capture("th_kat",1.7,function() task.wait(.4) for i,n in {"Hero","Two","Three"} do C.actors[n]:swing(i) end end)
