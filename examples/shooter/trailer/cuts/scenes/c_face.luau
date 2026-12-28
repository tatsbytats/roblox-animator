-- Film C 2 and 3: he does not run. Three more come out of the fog beside him
S.clear()
S.noob("Hero","Katana",V(172,30,-121),-X,{hidden=true}) S.noob("Two","M249",V(196,30,-133),-X,{hidden=true}) S.noob("Three","AK47",V(200,30,-111),-X,{hidden=true}) S.noob("Four","Remington870",V(206,30,-124),-X,{hidden=true})
S.mob("boss","Boss",V(122,70,-124),X,30)
--ACT
local A=C.actors for _,n in {"Hero","Two","Three","Four"} do C.actor(n) end
return C.capture("c_face",9,function()
 local eye=V(122,24,-124) A.Hero:turn(eye) for _,n in {"Two","Three","Four"} do A[n]:turn(eye) end task.wait(.6) A.Hero:play("KatanaDraw") task.wait(1.6)
 A.Two:go({V(176,0,-130)},10) A.Three:go({V(177,0,-111)},11) A.Four:go({V(180,0,-119.5)},11.5) task.wait(2.6) for _,n in {"Two","Three","Four"} do A[n]:look(eye) end
end)
