# starts Play in a map place and keeps the player there: python held_play.py PLACE_ID
import os,sys,time
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from studio import Studio
s=Studio(os.environ["STUDIO"]); place=sys.argv[1]
print(s.lua(f'''assert(game.PlaceId == {place})
local x = Instance.new("Script") x.Name = "HoldForTest"
x.Source = 'if not game:GetService("RunService"):IsStudio() then return end\\nlocal P = game:GetService("Players")\\nlocal function hold(p) p:SetAttribute("Leaving", true) end\\nP.PlayerAdded:Connect(hold)\\nfor _, p in P:GetPlayers() do hold(p) end'
x.Parent = game:GetService("ServerScriptService") return "holder in"''',"Edit",20))
try:
    print(str(s.call("start_stop_play", timeout=85, is_start=True))[:120])
except SystemExit as e: print("start:", e)
finally:
    print(s.lua('for _, x in game:GetService("ServerScriptService"):GetChildren() do if x.Name == "HoldForTest" then x:Destroy() end end return "holder out of the place: " .. tostring(game:GetService("ServerScriptService"):FindFirstChild("HoldForTest") == nil)',"Edit",20))
print(s.mode()); s.close()
