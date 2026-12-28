-- Film A 9 and 10: four against the Keeper, and it goes down
S.clear()
S.noob("Hero","M4A1",V(104,30,-92),V(.7,0,-1)) S.noob("Two","M249",V(97,30,-97),V(.7,0,-1)) S.noob("Three","AK47",V(111,30,-86),V(.7,0,-1)) S.noob("Four","Remington870",V(92,30,-104),V(.7,0,-1))
S.mob("boss","Boss",V(140,70,-140),V(-.7,0,1),20)
task.delay(2.2,function() S.act("boss","Cannon","Two") end)
task.delay(6.2,function() S.hit(S.mobs.boss.base.Parent,1e6,"Hero") end)
--ACT
local L={"Hero","Two","Three","Four"} for _,n in L do C.actor(n) end
local last=V(140,22,-140) local function eye() for _,m in workspace.Drones:GetChildren() do if m.PrimaryPart and not m:GetAttribute("Down") then last=m.PrimaryPart.Position+V(0,3,0) end end return last end
return C.capture("a_squad",9.5,function() for i,n in L do C.actors[n]:look(eye) end task.wait(.8)
 C.actors.Hero:burst(eye,46,.09) C.actors.Two:burst(eye,55,.075) task.wait(.2) C.actors.Three:burst(eye,40,.1) C.actors.Four:burst(eye,5,.85) end)
