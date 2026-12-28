-- Film A 4: three Drifters come down on him by the whale bones, he shoots them out of the air
S.clear()
S.noob("Hero","AK47",V(-66,20,404),-Z)
S.mob("d1","Drifter",V(-52,30,350),Z,1.2) S.mob("d2","Drifter",V(-84,30,344),Z,1.6) S.mob("d3","Drifter",V(-66,30,330),Z,1.2)
task.delay(1.3,function() S.act("d1","Swoop","Hero") end) task.delay(2.5,function() S.act("d2","Swoop","Hero") end) task.delay(1.6,function() S.act("d3","Burst","Hero") end)
--ACT
local h=C.actor("Hero") local function mob(n) for _,m in workspace.Drones:GetChildren() do if m:GetAttribute("Cine")==n and not m:GetAttribute("Down") then return m end end end
local seen=V(-60,16,360) local function aim(n) return function() local m=mob(n) if m and m.PrimaryPart then seen=m.PrimaryPart.Position end return seen end end
return C.capture("a_drift",6,function()
 h:go({V(-82,0,398)},13) h:look(aim("d1")) local t0=os.clock() while mob("d1") and (mob("d1").PrimaryPart.Position-h.root.Position).Magnitude>34 and os.clock()-t0<2.2 do task.wait() end
 for i=1,9 do if mob("d1") then h:fire(aim("d1"),32) task.wait(.09) end end
 h:go({V(-88,0,390)},10) h:look(aim("d2")) task.wait(.4) for i=1,12 do if mob("d2") then h:fire(aim("d2"),16) task.wait(.1) end end
 h:look(aim("d3")) task.wait(.35) for i=1,10 do if mob("d3") then h:fire(aim("d3"),16) task.wait(.1) end end
end)
