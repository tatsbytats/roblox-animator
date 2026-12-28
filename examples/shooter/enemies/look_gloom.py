# Pictures of the Gloomwing's body as it is, in the sky, removed again. python look_gloom.py OUT.png
import sys, os, time
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
s = Studio(os.environ.get("STUDIO")); s.need_edit()
print(s.lua('''local f = Instance.new("Folder") f.Name = "GloomLook"
for i, a in { 205, -90, 0 } do local m = game.ServerStorage.Mobs.Gloomwing:Clone() for _, d in m:GetDescendants() do if d:IsA("Humanoid") or d:IsA("LuaSourceContainer") then d:Destroy() elseif d:IsA("BasePart") then d.Anchored = true end end
m:PivotTo(CFrame.new(500 + (i - 2) * 32, 700, 1500) * CFrame.Angles(i == 3 and 1.2 or 0, 0, 0) * CFrame.Angles(0, math.rad(a), 0)) m.Parent = f end
f.Parent = workspace return "ok"''', "Edit", 30))
try:
    time.sleep(3); s.picture([501, 702, 1534], [501, 699, 1500]).save(sys.argv[1])
finally: print(s.lua('workspace.GloomLook:Destroy() return "gone"')); s.close()
