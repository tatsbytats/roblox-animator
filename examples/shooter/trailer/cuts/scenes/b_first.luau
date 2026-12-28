-- Film B 4: the first Scuttler, and what it leaves
S.clear()
S.noob("Hero","AK47",V(146,30,376),-Z)
S.mob("scut","Grunt",V(151,30,332),Z,3)
--ACT
local h=C.actor("Hero") local last=V(150,8,336) local function m() for _,m in workspace.Drones:GetChildren() do if m.PrimaryPart and not m:GetAttribute("Down") then last=m.PrimaryPart.Position return m end end end
local function aim() m() return last+V(0,.3,0) end
return C.capture("b_first",7.5,function()
 h:go({V(146,0,350)},25) task.wait(.3) h:look(aim) h.pace=13 task.wait(.15) for i=1,9 do if m() then h:fire(aim,21) task.wait(.095) end end
 h:stop() task.wait(1) h:look(nil) task.wait(1.6) h:go({V(last.X-3.6,0,last.Z+2),V(last.X-4,0,last.Z-24)},25)
end)
