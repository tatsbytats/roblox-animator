-- Film B 7 and 8: the same three seconds, the same shot. This time he is not there when it lands
S.clear()
S.noob("Hero","AK47",V(64,20,-60),-X,{hidden=true}) S.noob("Stranger","AWM",V(119,40,-60),-X,{hidden=true,fit="SniperScope"})
--ACT
local h,s=C.actor("Hero"),C.actor("Stranger") local g=V(64,G(64,-60),-60) local chest=g+V(0,3.7,0)
return C.capture("b_win",6,function()
 local on=function() return chest end
 s:look(on) task.wait(.5) h:turn(function() return h.root.Position+V(-8,0,-7) end) task.wait(1) h:turn(function() return h.root.Position+V(8,0,-6) end) task.wait(.72) h:turn(nil)
 h:go({V(57,0,-90)},25) task.wait(.14) h:dive() task.wait(.14) s:fire(on,0)
 while h.act do task.wait() end h:stop() s:look(function() return h.root.Position+V(0,.7,0) end) h:look(function() return s.root.Position end) task.wait(1) s:fire(function() return h.root.Position+V(0,.7,0) end,0)
end)
