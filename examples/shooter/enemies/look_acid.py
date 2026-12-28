# The old and the new acid side by side in Edit, from copies that are removed again. python look_acid.py OUT.png OLD.luau NEW.luau
import os, sys, time
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
from PIL import Image
q = lambda p: "[====[" + open(p, encoding="utf-8").read().replace("\r\n", "\n") + "]====]"
s = Studio(os.environ.get("STUDIO")); s.need_edit()
code = f"local SRC = {{ {q(sys.argv[2])}, {q(sys.argv[3])} }}\n" + '''
assert(not workspace:FindFirstChild("AcidLook"))
local keep = Instance.new("Folder") keep.Name, keep.Parent = "AcidLook", workspace
local top = workspace.AnimationFloor.Floor.Position + Vector3.new(0, workspace.AnimationFloor.Floor.Size.Y / 2, 0)
local mid = top + Vector3.new(0, 0, 120)
local out = {}
for i = -8, 8 do
	local b = Instance.new("Part")
	b.Anchored, b.Size, b.Position, b.Color, b.Material, b.Parent = true, Vector3.new(1, 0.1, 14), mid + Vector3.new(i * 2, 0.03, 0), Color3.fromRGB(200, 196, 186), Enum.Material.SmoothPlastic, keep
end
for side, src in SRC do
	local home = Instance.new("Folder") home.Parent = keep
	local blast = game.ReplicatedStorage.Saltline.BlastFX:Clone()
	blast.Source = blast.Source:gsub('folder%.Parent = "Blasts", workspace', 'folder.Parent = "Blasts", workspace.AcidLook')
	blast.Parent = home
	local m = Instance.new("ModuleScript")
	m.Source = src:gsub('require%(game:GetService%("ReplicatedStorage"%):WaitForChild%("Saltline"%):WaitForChild%("BlastFX"%)%)', "require(script.Parent.BlastFX)")
	m.Parent = home
	local A = require(m)
	table.insert(out, tostring(A.prepare()))
	local x = side == 1 and -9 or 9
	A.still("fly", 3, CFrame.lookAlong(mid + Vector3.new(x + 2, 3.2, -3), Vector3.new(-1, 0, 0.25)), 1.6)
	A.still("splash", 5, CFrame.new(mid + Vector3.new(x - 3, 0.1, 3)), 3 * Vector3.new(1, 0.26, 1))
	A.still("splash", 3, CFrame.new(mid + Vector3.new(x + 4, 0.1, 4)), 2.4 * Vector3.new(1, 0.26, 1))
end
return table.concat(out, ",") .. "|" .. tostring(mid)'''
try:
    r = s.lua(code, "Edit", 100); print(r)
    m = [float(v) for v in r.split("|")[1].split(",")]
    time.sleep(2)
    s.picture([m[0], m[1] + 14, m[2] + 14], [m[0], m[1] + 0.5, m[2]]).save(sys.argv[1])
finally:
    print(s.lua('local f = workspace:FindFirstChild("AcidLook") if f then f:Destroy() end return "removed, Blasts left: " .. tostring(workspace:FindFirstChild("Blasts") ~= nil)')); s.close()
