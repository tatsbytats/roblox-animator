-- thumbnails: the noobs, each alone: aiming, firing, running, cutting
S.clear() local D=V(-.866,0,.5) local R=V(.5,0,.866) local O=V(-48,30,-150)
S.noob("Hero","M4A1",O,D) S.noob("Two","AK47",O+R*22,D) S.noob("Three","M249",O-R*22,D) S.noob("Four","Remington870",O-R*44,D)
--ACT
local D=V(-.866,0,.5) local R=V(.5,0,.866) local O=V(-48,0,-150)
local far=O+D*200+V(0,7,0) for _,n in {"Hero","Two","Three","Four"} do C.actor(n) end
return C.capture("th_man",3.4,function() task.wait(.3) for i,n in {"Hero","Two","Three","Four"} do local a=C.actors[n] a:look(function() return a.root.Position+D*60+V(0,1.5+(i==1 and 4 or 0),0) end) end task.wait(1.3) C.actors.Two:burst(function() return C.actors.Two.root.Position+D*60+V(0,1.5,0) end,8,.1) C.actors.Three:burst(function() return C.actors.Three.root.Position+D*60+V(0,1.5,0) end,10,.08) C.actors.Four:burst(function() return C.actors.Four.root.Position+D*60+V(0,1.5,0) end,1,.8) end)
