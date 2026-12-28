-- Film B 6: a Lantern over the salt, its guns on him; it comes down, and it was carrying a lot
S.clear()
S.noob("Hero","AK47",V(-128,30,384),-Z)
S.mob("lan","Lantern",V(-126,40,338),Z,9)
task.delay(.5,function() S.act("lan","Guns","Hero") end)
--ACT
local h=C.actor("Hero") local last=V(-126,34,338) local function m() for _,m in workspace.Drones:GetChildren() do if m.PrimaryPart and not m:GetAttribute("Down") then last=m.PrimaryPart.Position return m end end end
local function aim() m() return last end
return C.capture("b_lan",8,function()
 h:look(aim) task.wait(.4) h:go({V(-112,0,388),V(-96,0,386)},13) task.wait(.3) for i=1,26 do if m() then h:fire(aim,210) task.wait(.09) end end h:stop() task.wait(.7) h:look(nil) task.wait(.3) local c,n=V(0,0,0),0 for _,d in C.drops do c+=d.at n+=1 end c/=math.max(n,1) h:go({c+V(7,0,12),c+V(5.5,0,-1),c+V(6,0,-24)},25)
end)
