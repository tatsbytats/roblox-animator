# Pictures of the Puffer's gas in Edit, next to a still Puffer, removed again. python look_gas.py OUT.png
import os, sys, time
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
from PIL import Image
q = lambda p: "[====[" + open(p, encoding="utf-8").read().replace("\r\n", "\n") + "]====]"
s = Studio(os.environ.get("STUDIO")); s.need_edit()
code = f"local SRC = {q('GasFX.luau')}\n" + '''
assert(not workspace:FindFirstChild("GasLook"))
local keep = Instance.new("Folder") keep.Name, keep.Parent = "GasLook", workspace
local top = workspace.AnimationFloor.Floor.Position + Vector3.new(0, workspace.AnimationFloor.Floor.Size.Y / 2, 0)
local mid = top + Vector3.new(0, 0, 124)
local pad = Instance.new("Part") pad.Anchored, pad.Size, pad.Position, pad.Color, pad.Material, pad.Parent = true, Vector3.new(44, 0.1, 40), mid + Vector3.new(0, 0.05, 0), Color3.fromRGB(150, 146, 134), Enum.Material.SmoothPlastic, keep
local m = game.ServerStorage.Mobs.Puffer:Clone()
for _, d in m:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true elseif d:IsA("LuaSourceContainer") then d:Destroy() end end
m:PivotTo(CFrame.new(mid + Vector3.new(0, 8.5, 0)) * CFrame.Angles(0, math.rad(130), 0)) m.Parent = keep
local mod = Instance.new("ModuleScript") mod.Source, mod.Parent = SRC, keep
local G = require(mod)
local vent = m.Body.Muzzle
task.spawn(function()
	G.puff(vent.WorldPosition, 1, vent.Parent.CFrame.UpVector)
	G.cloud(mid + Vector3.new(0, 2, 0), 13, 9)
	for i = 1, 30 do task.wait(0.13) if not keep.Parent then return end G.puff(vent.WorldPosition, 0.45, vent.Parent.CFrame.UpVector) end
end)
return tostring(mid)'''
shots = []
try:
    r = s.lua(code, "Edit", 60); print(r); t0 = time.time(); m = [float(v) for v in r.split(",")]
    for wait in (0.4, 3.5, 6.5):
        time.sleep(max(0, wait - (time.time() - t0))); shots.append(s.picture([m[0] + 4, m[1] + 8, m[2] + 24], [m[0], m[1] + 6, m[2]])); print("%.1f" % (time.time() - t0))
    w, h = shots[0].size; sheet = Image.new("RGB", (w, h * len(shots)))
    for i, x in enumerate(shots): sheet.paste(x, (0, h * i))
    sheet.save(sys.argv[1])
finally:
    print(s.lua('local f = workspace:FindFirstChild("GasLook") if f then f:Destroy() end local n = 0 for _, d in workspace.Terrain:GetChildren() do if d.Name == "Gas" or d.Name == "GasCloud" then d:Destroy() n += 1 end end return "removed " .. n')); s.close()
