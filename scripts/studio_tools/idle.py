# idle.py : is the person at the keyboard while a playtest runs? Counts keys, mouse moves and walking for 8 s. Never take over a playtest that somebody uses
import os,sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from studio import Studio
s=Studio(os.environ["STUDIO"]); print(s.mode())
print(s.lua('''local U = game:GetService("UserInputService") local n, m = 0, 0
local a = U.InputBegan:Connect(function() n += 1 end) local b = U.InputChanged:Connect(function() m += 1 end)
local c = game.Players.LocalPlayer.Character local p = c and c:GetPivot().Position
task.wait(8) a:Disconnect() b:Disconnect()
return ("keys %d, mouse moves %d, walked %.1f"):format(n, m, c and p and (c:GetPivot().Position - p).Magnitude or -1)''',"Client",20)); s.close()
