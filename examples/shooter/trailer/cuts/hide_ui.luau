local p=game.Players.LocalPlayer
for _,g in p.PlayerGui:GetChildren() do if g:IsA("ScreenGui") then g.Enabled=false end end
pcall(function() game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.All,false) end)
local L=game.Lighting
local o={"clock "..L.ClockTime.." bright "..L.Brightness.." exp "..L.ExposureCompensation}
for _,e in L:GetChildren() do table.insert(o,e.ClassName..(e:IsA("PostEffect") and tostring(e.Enabled) or "")) end
return table.concat(o," ").." map "..#workspace.Map:GetDescendants()
