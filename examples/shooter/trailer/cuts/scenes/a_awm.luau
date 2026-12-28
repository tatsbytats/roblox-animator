-- Film A 6: one round out of the AWM, a Diver far off goes down
S.clear()
S.noob("Hero","AWM",V(-318,30,-392),-X)
S.mob("div","Brute",V(-366,30,-356),X,9) S.mob("div2","Brute",V(-378,30,-350),X,9)
--ACT
local h=C.actor("Hero") local function m() for _,m in workspace.Drones:GetChildren() do if m:GetAttribute("Cine")=="div" then return m.PrimaryPart end end end local last=V(-366,14,-356)
local function aim() local p=m() if p then last=p.Position+V(0,1.2,0) end return last end
return C.capture("a_awm",4,function() h:look(aim) task.wait(.6) C.mine,h.exact=h,aim task.wait(1.1) h:fire(aim,9999) end)
