-- Film C 1: the Keeper going down. Played backwards it stands up under the lighthouse
S.clear()
S.noob("Hero","Katana",V(172,30,-121),-X,{hidden=true})
S.mob("boss","Boss",V(128,70,-124),X,20)
task.delay(1.6,function() S.hit(S.mobs.boss.base.Parent,1e6,"Hero") end)
--ACT
local h=C.actor("Hero")
return C.capture("c_rise",6,function() h:turn(V(128,8,-124)) end)
