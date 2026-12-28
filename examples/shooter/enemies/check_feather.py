# The torn wing's way down, on a hidden copy in Edit with a clock of its own: path, sharpest turn, where it ends. python check_feather.py [KIND] [tries]
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
q = lambda p: "[====[" + open(p, encoding="utf-8").read().replace("\r\n", "\n") + "]====]"
K, N = (sys.argv + ["Buzzer", "8"][len(sys.argv) - 1:])[1:3]; s = Studio(os.environ.get("STUDIO"))
print(s.lua(f'local KIND, TRIES, SRC = "{K}", {N}, {q("Ragdolls.luau")}\n' + '''
assert(not game:GetService("RunService"):IsRunning())
local box = Instance.new("ModuleScript")
-- its own clock, 60 steps a second
box.Source = "local CLOCK = { now = 100 }\\n" .. SRC:gsub("os%.clock%(%)", "CLOCK.now"):gsub("copy%.Parent = workspace%.CurrentCamera", 'copy.Parent = workspace.FeatherDry'):gsub("return M%s*$", "M.CLOCK, M.bodies = CLOCK, bodies return M")
local M = require(box)
local home = Instance.new("Folder") home.Name, home.Parent = "FeatherDry", workspace
local floor = workspace.AnimationFloor.Floor
local top = floor.Position + Vector3.new(0, floor.Size.Y / 2, 0)
local out, names = {}, {}
local ok, why = pcall(function()
	M.FAR = 1e9
	for try = 1, TRIES do
		local m = game.ServerStorage.Mobs[KIND]:Clone()
		for _, d in m:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true end end
		m:PivotTo(CFrame.new(top + Vector3.new(50, 10, 0))) m.Parent = home
		local b = M.make(m, KIND, Vector3.new(6, 0, 0), { at = m:GetPivot().Position - Vector3.zAxis * 2, way = Vector3.zAxis, power = 0.6 }, 60)
		local f = b.feather
		names[f.part.Name] = (names[f.part.Name] or 0) + 1
		local start, last, most, bad, high, flips, side, line = f.part.Position, f.part.CFrame, 0, 0, 0, 0, 0, {}
		local down
		for i = 1, 60 * 7 do
			M.CLOCK.now += 1 / 60
			M.step()
			local c = f.part.CFrame
			if c ~= c then bad += 1 end
			local _, a = (last:Inverse() * c):ToAxisAngle()
			if a == a then most = math.max(most, math.deg(math.abs(a))) end
			last = c
			high = math.max(high, c.Position.Y - start.Y)
			local s = math.sign(math.cos(f.sway)) if s ~= side then side = s flips += 1 end
			if try == 1 and i % 15 == 0 and not down then
				local n = (c * f.rest:Inverse()).UpVector
				table.insert(line, ("%.2f high %.1f off %.1f,%.1f tilt %.0f"):format(i / 60, c.Position.Y - top.Y, c.Position.X - start.X, c.Position.Z - start.Z, math.deg(math.acos(math.clamp(n.Y, -1, 1)))))
			end
			if f.lies and not down then down = i / 60 end
			if not f.part.Parent then break end
		end
		if try == 1 then for _, l in line do table.insert(out, "  " .. l) end end
		local e = last.Position
		local n = (last * f.rest:Inverse()).UpVector
		table.insert(out, ("%s: bad %d, plates %d, popped up %.1f, down after %s s, %d swings, ends %.1f away, %.2f above the ground, tilt %.0f, sharpest turn %.0f deg a frame"):format(f.part.Name, bad, #b.plates, high, down and ("%.1f"):format(down) or "never", flips, ((e - start) * Vector3.new(1, 0, 1)).Magnitude, e.Y - top.Y, math.deg(math.acos(math.clamp(n.Y, -1, 1))), most))
		M.clear() m:Destroy()
	end
end)
if not ok then table.insert(out, "ERROR " .. tostring(why)) end
home:Destroy()
return table.concat(out, "\\n")''', "Edit", 60)); s.close()
