# Runs the live AcidFX on a copy in Edit, step by step, through what the game can do with it. Everything must end by itself. Removed again after.
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
s = Studio(os.environ.get("STUDIO"))
SRC = open('AcidFX.luau', encoding='utf-8').read().replace('\r\n', '\n')
print(s.lua('local SRC = [====[' + SRC + ']====]\n' + '''
assert(not game:GetService("RunService"):IsRunning() and not workspace:FindFirstChild("AcidLook"))
local keep = Instance.new("Folder") keep.Name, keep.Parent = "AcidLook", workspace
local pins = Instance.new("Part") pins.Name, pins.Anchored, pins.Transparency, pins.CFrame, pins.Parent = "Pins", true, 1, CFrame.new(500, 700, 1500), keep
local out = {}
local ok, why = pcall(function()
	local live = game.ReplicatedStorage.Saltline
	local blast = live.BlastFX:Clone()
	blast.Source = blast.Source:gsub('folder%.Parent = "Blasts", workspace', 'folder.Parent = "Blasts", workspace.AcidLook') blast.Parent = keep
	local m = Instance.new("ModuleScript")
	m.Source = SRC:gsub('require%(game:GetService%("ReplicatedStorage"%):WaitForChild%("Saltline"%):WaitForChild%("BlastFX"%)%)', "require(script.Parent.BlastFX)")
		:gsub("RunService%.PreRender:Connect%(function%(dt%)", "A.tick = (function(dt)"):gsub("workspace%.Terrain", "workspace.AcidLook.Pins"):gsub("return A%s*$", "A.left = function() return #live end return A")
	m.Parent = keep
	local A = require(m)
	local far = workspace.CurrentCamera.CFrame.Position + Vector3.new(0, 0, -40)
	table.insert(out, "before it is ready: " .. tostring(A.stream(function() return far end, 1)))
	assert(A.prepare(), "not made")
	local function case(name, start, each)
		local most, t = 0, 0
		local x = start()
		for i = 1, 60 * 8 do
			t += 1 / 60
			if each then each(x, t) end
			if A.tick then A.tick(1 / 60) end
			most = math.max(most, A.left())
			if A.left() == 0 and t > 0.1 then break end
		end
		table.insert(out, ("%s: ended %s after %.1f s, most at once %d"):format(name, tostring(A.left() == 0), t, most))
	end
	local to = far + Vector3.new(26, -4, 0)
	local mouth = far
	local function jet() mouth = far return A.stream(function() return mouth end, 0.95) end
	case("spray", jet, function(s, t) if t > 0.8 then s.to = to + Vector3.new(0, 0, 6 * math.cos(t * 3)) end if t > 2.3 then s.over = true end end)
	case("spray that hits nothing", jet, function(s, t) s.hits = false if t > 0.8 then s.to = to end if t > 2.3 then s.over = true end end)
	case("killed while it fills", jet, function(s, t) if t > 0.4 then mouth, s.over = nil, true end end)
	case("killed in the spray", jet, function(s, t) if t > 0.8 then s.to = to end if t > 1.4 then mouth, s.over = nil, true end end)
	case("you in its face", jet, function(s, t) if t > 0.8 then s.to = far + Vector3.new(0.5, -0.5, 0) end if t > 2.3 then s.over = true end end)
	case("the Gloomwing's breath, 100 studs", function() mouth = far return A.stream(function() return mouth end, 1.3) end, function(s, t)
		if t > 0.8 then s.to = far + Vector3.new(97, -21, 8 * math.cos(t * 2)) end if t > 3 then s.over = true end
		if t > 2.5 and t < 2.52 then -- is it whole from the mouth to the end?
			local n = 0 for _, d in workspace.AcidLook:GetDescendants() do if d:IsA("BasePart") and d.Size.Z > 3 and d.Position.X > far.X and d.Position.X < far.X + 97 and d.Transparency < 1 then n += 1 end end
			table.insert(out, "  long parts in it: " .. n)
		end
	end)
	case("volley", function() local function w(u) return far:Lerp(to, u) + Vector3.new(0, 20 * u * (1 - u), 0) end return A.spit(w, 0.6, 1, 1.5) end)
	case("splash", function() return A.burst(to, 6.5, nil, true) end)
	case("puddle", function() return A.pool(to, 5, 5) end)
end)
if not ok then table.insert(out, "ERROR " .. tostring(why)) end
keep:Destroy()
return table.concat(out, "\\n")''', "Edit", 80)); s.close()
