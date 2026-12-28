# The Puffer's yellow explosion in Edit, frozen at a few moments, with its acid and smoke; removed again. python look_boom.py OUT.png
import os, sys, time
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
from PIL import Image
q = lambda p: "[====[" + open(p, encoding="utf-8").read().replace("\r\n", "\n") + "]====]"
s = Studio(os.environ.get("STUDIO")); s.need_edit()
code = f"local ACID, GAS = {q('AcidFX.luau')}, {q('GasFX.luau')}\n" + '''
assert(not workspace:FindFirstChild("BoomLook"))
local keep = Instance.new("Folder") keep.Name, keep.Parent = "BoomLook", workspace
local top = workspace.AnimationFloor.Floor.Position + Vector3.new(0, workspace.AnimationFloor.Floor.Size.Y / 2, 0)
local mid = top + Vector3.new(0, 0, 118)
local blast = game.ReplicatedStorage.Saltline.BlastFX:Clone()
blast.Source = blast.Source:gsub('folder%.Parent = "Blasts", workspace', 'folder.Parent = "Blasts", workspace.BoomLook')
blast.Parent = keep
local function mod(n, src)
	local m = Instance.new("ModuleScript")
	m.Name, m.Source = n, src:gsub('require%(game:GetService%("ReplicatedStorage"%):WaitForChild%("Saltline"%):WaitForChild%("BlastFX"%)%)', "require(script.Parent.BlastFX)")
	m.Parent = keep
	return require(m)
end
local B, A, G = require(blast), mod("A", ACID), mod("G", GAS)
B.prepare() A.prepare()
B.start(mid + Vector3.new(-24, 0, 0), 7).seek(0.3) -- the real fireball beside it
for i, t in { 0.12, 0.3, 0.55 } do B.start(mid + Vector3.new(-24 + 17 * i, 0, 0), 7, false, G.BOOM).seek(t) end
A.pool(mid + Vector3.new(-9, 0.06, 13), 5, 60, nil, A.YELLOW)
A.pool(mid + Vector3.new(4, 0.06, 14), 5, 60)
G.cloud(mid + Vector3.new(20, 1.5, 12), 8, 60, true)
return tostring(mid)'''
try:
    r = s.lua(code, "Edit", 100); print(r); m = [float(v) for v in r.split(",")]
    time.sleep(2.5)
    s.picture([m[0], m[1] + 14, m[2] + 31], [m[0], m[1] + 3, m[2]]).save(sys.argv[1])
finally:
    print(s.lua('local f = workspace:FindFirstChild("BoomLook") if f then f:Destroy() end local n = 0 for _, d in workspace.Terrain:GetChildren() do if d.Name == "Gas" or d.Name == "GasCloud" or d.Name == "AcidSmoke" then d:Destroy() n += 1 end end return "removed " .. n .. ", Blasts left: " .. tostring(workspace:FindFirstChild("Blasts") ~= nil)')); s.close()
