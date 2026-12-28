-- Film C 5 and 6: missiles in the fog, and four of them running at it
S.clear()
S.noob("Hero","Katana",V(204,30,-120),-X) S.noob("Two","M249",V(210,30,-131),-X,{hidden=true}) S.noob("Three","AK47",V(210,30,-109),-X,{hidden=true}) S.noob("Four","Remington870",V(216,30,-125),-X,{hidden=true})
S.mob("boss","Boss",V(124,70,-124),X,12)
task.delay(.7,function() S.act("boss","Missiles","Hero") end)
--ACT
local A=C.actors for _,n in {"Hero","Two","Three","Four"} do C.actor(n) end local function eye() local m=workspace.Drones:FindFirstChildWhichIsA("Model") return m and m.PrimaryPart.Position+V(0,8,0) or V(122,24,-124) end
return C.capture("c_run",7,function()
 task.wait(1.1) A.Hero:go({V(154,0,-124),V(130,0,-122),V(106,0,-112),V(88,0,-106)},25) A.Two:go({V(178,0,-138)},22) A.Three:go({V(180,0,-104)},22) A.Four:go({V(186,0,-130)},21)
 task.spawn(function() while A.Hero.root.Position.X>156 do task.wait() end A.Hero:slide() while A.Hero.act do task.wait() end A.Hero:swing(3,60,26) end)
 task.wait(1.35) A.Two:look(eye) A.Three:look(eye) A.Four:look(eye) A.Two:burst(eye,46,.08,20) A.Three:burst(eye,36,.1,20) A.Four:burst(eye,5,.8,20)
end)
