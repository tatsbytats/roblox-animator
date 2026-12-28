-- Film B 3: nothing in his pockets, the whole island ahead
S.clear()
S.noob("Hero","AK47",V(296,30,104),-X,{hidden=true})
--ACT
local h=C.actor("Hero")
return C.capture("b_zero",4.5,function() task.wait(.3) h:go({V(230,0,114)},14) end)
