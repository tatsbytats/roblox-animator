-- Film A 5: a katana, three Scuttlers, no stopping. The old lighthouse stands behind
S.clear()
S.noob("Hero","Katana",V(-552,30,-131),X,{hidden=true})
S.mob("s1","Grunt",V(-512,30,-140.5),V(-1,0,.35),9) S.mob("s2","Grunt",V(-487,30,-139.5),V(-1,0,.35),9) S.mob("s3","Grunt",V(-461,30,-140.5),V(-1,0,.35),9)
--ACT
local h=C.actor("Hero")
local function mob(n) for _,m in workspace.Drones:GetChildren() do if m:GetAttribute("Cine")==n and not m:GetAttribute("Down") then return m.PrimaryPart end end end
return C.capture("a_kat",6,function()
 h:go({V(-430,0,-131)},25)
 for i,n in {"s1","s2","s3"} do local t=os.clock() while mob(n) and mob(n).Position.X-h.root.Position.X>6.5 and os.clock()-t<3 do task.wait() end h:swing(i,900,17) task.wait(.35) end
end)
