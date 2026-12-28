-- Film B, the last picture: he was hunting. So was something else
S.clear()
S.noob("Stranger","AWM",V(119,40,-60),V(-1,0,-.15),{fit="SniperScope"})
S.mob("boss","Boss",V(128,70,-128),Z,20)
task.delay(2,function() S.act("boss","Missiles","Stranger") end)
--ACT
local s=C.actor("Stranger")
return C.capture("b_sting",5,function() s:look(V(60,8,-78)) task.wait(.9) s:look(nil) s:turn(V(60,8,-78)) task.wait(.9) s:turn(V(128,30,-128)) end)
