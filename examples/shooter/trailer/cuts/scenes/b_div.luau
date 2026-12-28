-- Film B 5: past a Diver's harpoon on his back, firing at its chest: the barrel is on it, the shots go where the barrel points
S.clear()
S.noob("Hero","AK47",V(318,30,98),-Z)
S.mob("div","Brute",V(320.5,30,37),Z,9)
task.delay(.35,function() S.act("div","Harpoon","Hero") end)
--ACT
local h=C.actor("Hero") local last=V(320.5,14,37) local function m() for _,m in workspace.Drones:GetChildren() do if m.PrimaryPart and not m:GetAttribute("Down") then last=m.PrimaryPart.Position return m end end end
local function aim() m() return last+V(0,1.6,0) end
local function along() local c=h.muzzle.WorldCFrame return c.Position+c.LookVector*40 end
_G.offs={} local function mark(n) local b=h.muzzle.WorldCFrame.LookVector local w=(aim()-h.muzzle.WorldPosition) _G.offs[#_G.offs+1]=string.format("%s off %.1f pitch barrel %.0f aim %.0f away %.1f",n,math.deg(b:Angle(w.Unit)),math.deg(math.asin(b.Y)),math.deg(math.asin(w.Unit.Y)),w.Magnitude) end
return C.capture("b_div",7,function()
 task.wait(.35) h:go({V(316,0,68),V(316,0,26)},25) while h.root.Position.Z>77 do task.wait() end h:slide() task.wait(.1) C.mine,h.exact,h.full=h,aim,os.clock() h:look(aim) h:split()
 while (aim()-h.muzzle.WorldPosition).Magnitude>19 do task.wait() end
 for i=1,9 do if m() and h.act then mark(i) h:fire(along,34) task.wait(.085) end end h.exact,h.full=nil,nil while h.act do task.wait() end h:stop() h:look(aim) task.wait(1.4) h:look(nil) task.wait(1.2) h:go({V(last.X-7.6,0,last.Z-4),V(last.X-7.6,0,last.Z+16)},25)
end)
