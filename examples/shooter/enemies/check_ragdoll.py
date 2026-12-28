# Dry run of an enemy's limp death on a hidden copy in Edit (nothing falls there): does it come apart and get cleared without errors. python check_ragdoll.py KIND
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
q = lambda p: "[====[" + open(p, encoding="utf-8").read().replace("\r\n", "\n") + "]====]"
K = sys.argv[1]; s = Studio(os.environ.get("STUDIO"))
print(s.lua(f'local KIND, SRC = "{K}", {q("Ragdolls.luau")}\n' + '''
assert(not game:GetService("RunService"):IsRunning())
local box = Instance.new("ModuleScript") box.Source = SRC:gsub("copy%.Parent = workspace%.CurrentCamera", 'copy.Parent = workspace.RagdollDry') local M = require(box)
local home = Instance.new("Folder") home.Name, home.Parent = "RagdollDry", workspace
local out = {}
local ok, why = pcall(function()
	M.FAR = 1e9 M.KINDS[KIND].Far = nil
	local m = game.ServerStorage.Mobs[KIND]:Clone()
	for _, d in m:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true end end
	m:PivotTo(CFrame.new(500, 700, 1500)) m.Parent = home
	local b = M.make(m, KIND, Vector3.new(6, 0, 0), { at = Vector3.new(500, 700, 1498), way = Vector3.new(0, 0, 1), power = 0.6 }, 60)
	local missing = {} for i, n in b.kind.Chain do if not b.plates[i] then table.insert(missing, n) end end
	local on = 0 for _, x in b.sockets do if x.Enabled then on += 1 end end
	table.insert(out, ("plates %d of %d%s, all parts %d, joints %d (%d on), wings beating %d, mass %.0f"):format(#b.plates, #b.kind.Chain, #missing > 0 and " missing " .. table.concat(missing, " ") or "", #b.all, #b.sockets, on, #b.flaps, b.mass))
	local t0 = os.clock()
	while os.clock() - t0 < (b.kind.Dying or 0) + 0.2 do M.step() M.push(b, b.plates[1], b.plates[1].Position, Vector3.new(0, 0, 1), 0.2) task.wait() end
	on = 0 for _, x in b.sockets do if x.Enabled then on += 1 end end
	table.insert(out, ("after its last beats: joints on %d, wings beating %d"):format(on, #b.flaps))
	M.push(b, b.plates[1], b.plates[1].Position, Vector3.new(0, 1, 1), 1, true)
	M.clear()
	table.insert(out, "bodies left " .. M.count())
end)
if not ok then table.insert(out, "ERROR " .. tostring(why)) end
home:Destroy()
return table.concat(out, "\\n")''', "Edit", 40)); s.close()
