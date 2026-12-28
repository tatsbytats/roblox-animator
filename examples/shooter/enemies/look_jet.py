# The jet and a puddle, frozen at moments, in Edit; everything is removed again. python look_jet.py OUT.png AcidFX.luau "0.12,0.5,0.9,1.65" [side|top|front]
import os, sys, time
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
q = lambda p: "[====[" + open(p, encoding="utf-8").read().replace("\r\n", "\n") + "]====]"
view = sys.argv[4] if len(sys.argv) > 4 else "side"
s = Studio(os.environ.get("STUDIO")); s.need_edit()
code = f"local SRC, WHEN = {q(sys.argv[2])}, {{ {sys.argv[3]} }}\n" + '''
assert(not workspace:FindFirstChild("AcidLook"))
local keep = Instance.new("Folder") keep.Name, keep.Parent = "AcidLook", workspace
local floor = workspace.AnimationFloor.Floor
local mid = floor.Position + Vector3.new(0, floor.Size.Y / 2, 130)
local blast = game.ReplicatedStorage.Saltline.BlastFX:Clone()
blast.Source = blast.Source:gsub('folder%.Parent = "Blasts", workspace', 'folder.Parent = "Blasts", workspace.AcidLook')
blast.Parent = keep
local m = Instance.new("ModuleScript")
m.Source = SRC:gsub('require%(game:GetService%("ReplicatedStorage"%):WaitForChild%("Saltline"%):WaitForChild%("BlastFX"%)%)', "require(script.Parent.BlastFX)")
	:gsub("RunService%.PreRender:Connect%(function%(dt%)", "A.tick = (function(dt)"):gsub("workspace%.Terrain", "workspace.AcidLook.Pins"):gsub("local MOST|", "")
	:gsub(", 40 %-%- pictures of each", ", 400 -- pictures of each")
local pins = Instance.new("Part") pins.Name, pins.Anchored, pins.Transparency, pins.CFrame, pins.Parent = "Pins", true, 1, CFrame.new(mid - Vector3.new(0, 8, 0)), keep
m.Parent = keep
local A = require(m)
local t0 = os.clock()
local ok = A.prepare()
local took = os.clock() - t0
local jobs, clock = {}, 0
for i, when in WHEN do
	local x = mid + Vector3.new(-13, 0, (i - (#WHEN + 1) / 2) * 7)
	local job = { when = when, mouth = x + Vector3.new(0, 4.2, 0), aim = x }
	table.insert(jobs, job)
end
-- each jet starts so that it is as old as asked for at the same moment
local last = 0 for _, k in jobs do last = math.max(last, k.when) end
for f = 1, math.ceil(last * 60) do
	clock += 1 / 60
	for _, k in jobs do
		local age = clock - (last - k.when)
		if age > 0 then
			k.s = k.s or A.stream(function() return k.mouth end, 0.95)
			if age > 1.5 then k.s.over = true end
			k.s.to = k.aim + Vector3.new(27, 0, 5 * math.cos(age * 3))
		end
	end
	if A.tick then A.tick(1 / 60) end
end
local n = 0 for _, d in keep:GetDescendants() do if d:IsA("MeshPart") and d.Position.Magnitude < 5000 then n += 1 end end
return ("made %s in %.1f s, %d pieces shown|%s"):format(tostring(ok), took, n, tostring(mid))'''
try:
    r = s.lua(code, "Edit", 100); print(r)
    m = [float(v) for v in r.split("|")[1].split(",")]
    time.sleep(2)
    cam = {"side": [m[0], m[1] + 14, m[2] + 24], "top": [m[0], m[1] + 34, m[2] + 1], "front": [m[0] + 30, m[1] + 9, m[2] + 12], "near": [m[0] + 1, m[1] + 6, m[2] + 13]}[view]
    s.picture(cam, [m[0] + (1 if view == "near" else 0), m[1] + 2, m[2]]).save(sys.argv[1])
finally:
    print(s.lua('local f = workspace:FindFirstChild("AcidLook") if f then f:Destroy() end return "removed"')); s.close()
