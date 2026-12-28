-- Film A 7: he runs, the ground opens behind him
S.clear()
S.noob("Hero","MP5",V(440,30,-206),Z)
S.mob("worm","Lugworm",V(446,30,-186),-Z,9)
task.delay(1.6,function() S.act("worm","Breach","Hero") end)
--ACT
local h=C.actor("Hero")
local r=C.capture("a_worm",5.5,function() task.wait(.95) h:go({V(441,0,-150),V(436,0,-120)},25) end)
-- in the game's own model the Lugworm's lights hang 1.5 studs over their seats (Root>Body joint moved after the welds were made): put back
for _,q in C.takes.a_worm.rows do if q.e.name=="worm" and q.c.Name:find("Glow") then for f,cf in q.d.cf do q.d.cf[f]=cf*CFrame.new(0,-1.5,0) end end end
return r
