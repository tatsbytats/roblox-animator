-- Film C 9: the light is out. They walk away with what it carried
S.clear()
S.noob("Hero","Katana",V(163,30,-112),X,{hidden=true}) S.noob("Two","M249",V(160,30,-120),X,{hidden=true}) S.noob("Three","AK47",V(161,30,-104),X,{hidden=true}) S.noob("Four","Remington870",V(157,30,-112),X,{hidden=true})
S.mob("boss","Boss",V(112,70,-124),X,30)
task.delay(.3,function() S.hit(S.mobs.boss.base.Parent,1e6,"Hero") end)
--ACT
local A=C.actors for _,n in {"Hero","Two","Three","Four"} do C.actor(n) end
return C.capture("c_end",7,function() task.wait(2.2) A.Hero:go({V(188,0,-118),V(214,0,-120)},9) A.Two:go({V(188,0,-126),V(214,0,-128)},8.6) A.Three:go({V(188,0,-101),V(214,0,-100)},8.8) A.Four:go({V(188,0,-108),V(214,0,-105.5)},8.2) end)
