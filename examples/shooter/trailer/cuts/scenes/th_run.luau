-- thumbnails: running with the rifle, with a pistol and with the katana
S.clear() local D=V(-.866,0,.5) local R=V(.5,0,.866) local O=V(-48,30,-150)
S.noob("Hero","M4A1",O-D*30,D) S.noob("Two","Katana",O-D*30+R*18,D) S.noob("Three","AK47",O-D*30-R*18,D)
--ACT
local D=V(-.866,0,.5) local R=V(.5,0,.866) local O=V(-48,0,-150)
for _,n in {"Hero","Two","Three"} do C.actor(n) end
return C.capture("th_run",2.6,function() for i,n in {"Hero","Two","Three"} do C.actors[n]:go({C.actors[n].root.Position+D*80},25) end end)
