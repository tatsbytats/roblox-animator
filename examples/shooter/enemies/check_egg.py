# One of the Broodmaw's eggs, from her belly to the hatching, in Edit on a copy: where its lowest point is, how it leans, and whether anything is not a number
import os,sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
q = lambda p: "[====[" + open(p, encoding="utf-8").read().replace("\r\n", "\n") + "]====]"
s=Studio(os.environ.get("STUDIO"))
print(s.lua(f'local MT, BT, MV = {q("MobTools.luau")}, {q("BugTools.luau")}, {q("BroodmawMoves.luau")}\n' + '''
local box = Instance.new("Folder")
local function mod(n, src) local m = Instance.new("ModuleScript") m.Name, m.Source, m.Parent = n, src, box return m end
mod("MobTools", MT) mod("BugTools", BT)
local M = require(mod("Moves", MV))
local out, splats, hatched = {}, 0, 0
M.setup({ splat = function() splats += 1 end, hatch = function() hatched += 1 end })
local m = game.ServerStorage.Mobs.Egg:Clone()
m.PrimaryPart.CFrame = CFrame.new(18, 2.5, 5)
m:SetAttribute("From", Vector3.new(0, 7, 1)) m:SetAttribute("Laid", 100) m:SetAttribute("Hatch", 102.5)
local j = m:FindFirstChildWhichIsA("Motor6D", true)
local r = { base = m.PrimaryPart, joints = { Shell = j }, t = 0, seed = 2.1, hurt = 0, near = true }
local rest, bad, low, wide = m.PrimaryPart.CFrame * j.C0 * j.C1:Inverse(), 0, 99, 0
for i = 1, 156 do
	local now = 100 + i / 60
	r.t += 1 / 60
	M.egg(r, 1 / 60, now)
	local c, z = m.PrimaryPart.CFrame * j.C0 * j.Transform * j.C1:Inverse(), j.Part1.Size
	if c ~= c or z ~= z then bad += 1 end
	local ext = (math.abs(c.RightVector.Y) * z.X + math.abs(c.UpVector.Y) * z.Y + math.abs(c.LookVector.Y) * z.Z) / 2
	if i > 50 then low = math.min(low, c.Y - ext) wide = math.max(wide, math.deg(math.acos(math.clamp(math.abs(c.LookVector.Y), -1, 1)))) end
	if i % 12 == 0 then table.insert(out, ("%.2f at %.1f,%.1f,%.1f size %.1f,%.1f,%.1f lean %.0f col %.2f"):format(i / 60, c.X, c.Y, c.Z, z.X, z.Y, z.Z, math.deg(math.acos(math.clamp(math.abs(c.LookVector.Y), -1, 1))), j.Part1.Color.R)) end
end
for _ = 1, 150 do M.skins(1 / 60) end
table.insert(out, ("rest height %.2f; bad %d; lowest corner on the ground %.2f; most lean %.0f; splats %d hatched %d; skins left %d"):format(rest.Y, bad, low, wide, splats, hatched, #workspace.CurrentCamera:GetChildren()))
for _, x in workspace.CurrentCamera:GetChildren() do if x.Name == "EggSkin" then x:Destroy() end end
m:Destroy() box:Destroy()
return table.concat(out, "\\n")''',"Edit",40)); s.close()
