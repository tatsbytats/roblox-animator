# Pictures of one enemy's model as it is built: from the front, the side and above. python look_mob.py OUT.png KIND
import os, sys, time
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
out, kind = sys.argv[1], sys.argv[2]
s = Studio(os.environ.get("STUDIO")); s.need_edit()
try:
    print(s.lua(f'local KIND = "{kind}"\n' + '''
local old = workspace:FindFirstChild("MobLook") if old then old:Destroy() end
local show = Instance.new("Folder") show.Name = "MobLook"
for i, a in { CFrame.Angles(0, math.rad(200), 0), CFrame.Angles(0, -math.pi / 2, 0), CFrame.Angles(math.rad(70), 0, 0) * CFrame.Angles(0, math.pi, 0) } do
	local c = game.ServerStorage.Mobs[KIND]:Clone()
	for _, d in c:GetDescendants() do if d:IsA("Humanoid") or d:IsA("LuaSourceContainer") then d:Destroy() elseif d:IsA("BasePart") then d.Anchored = true end end
	c:PivotTo(CFrame.new(500 + (i - 2) * 16, 700, 1500) * a) c.Parent = show
end
show.Parent = workspace return "ok"'''))
    time.sleep(3)
    s.picture([500, 703, 1530], [500, 700, 1500]).save(out)
finally:
    print(s.lua('local p = workspace:FindFirstChild("MobLook") if p then p:Destroy() end return "cleared"')); s.close()
