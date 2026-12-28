-- Film B 1: three seconds from home, somebody on the containers behind him, one shot, and all he carried is a light on the salt
S.clear()
S.noob("Hero","AK47",V(64,20,-60),-X,{hidden=true}) S.noob("Stranger","AWM",V(119,40,-60),-X,{hidden=true,fit="SniperScope"})
--ACT
local h,s=C.actor("Hero"),C.actor("Stranger") local g=V(64,G(64,-60),-60)
return C.capture("b_die",7.5,function()
 local chest=function() return g+V(0,3.7,0) end
 s:look(chest) task.wait(.5) h:turn(function() return h.root.Position+V(-8,0,-7) end) task.wait(1) h:turn(function() return h.root.Position+V(-8,0,2) end) task.wait(1)
 local from=s.muzzle.WorldPosition local way=(chest()-from).Unit s:fire(chest,0) h:die(way,chest()) task.wait(1.9) C.salvage(g,1240)
end)
