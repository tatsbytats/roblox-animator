# The dice of the Puffer in Edit: how often does it go mad at 60%, 50% and 45% health? python check_mad.py
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
q = lambda p: "[====[" + open(p, encoding="utf-8").read().replace("\r\n", "\n") + "]====]"
s = Studio(os.environ.get("STUDIO"))
print(s.lua(f"local SRC = {q('PufferFigures.luau')}\n" + '''
local m = Instance.new("ModuleScript") m.Source = SRC local F = require(m)
local lib = Instance.new("Folder")
for _, x in game.ReplicatedStorage.Saltline:GetChildren() do if x:IsA("ModuleScript") then x:Clone().Parent = lib end end
local rules = require(lib.Config)
local out = {}
for _, share in { 1, 0.6, 0.5, 0.49, 0.2 } do
	local mad = 0
	for i = 1, 400 do
		local model = Instance.new("Model") local base = Instance.new("Part") base.Parent = model model.PrimaryPart = base
		local f = F.new(model, F.LIST[1], Vector3.zero, rules)
		f.share = share
		for _ = 1, 12 do F.tick(f, 1 / 60) end
		if f.mad then mad += 1 end
		model:Destroy()
	end
	table.insert(out, ("%d%% health: %d of 400 go mad"):format(share * 100, mad))
end
return table.concat(out, "\\n")''', "Edit", 40)); s.close()
