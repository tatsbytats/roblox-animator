# Checks MobTools.onto by numbers, in Edit, with the gun enemies' real bodies: how far the barrel is off the line of its shot, before and after. Changes nothing in the place.
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
src = open("MobTools.luau", encoding="utf-8").read().replace("\r\n", "\n")
s = Studio(os.environ.get("STUDIO"))
print(s.lua("local SRC = [====[" + src + "]====]\n" + r'''
assert(game.PlaceId == 1000001, "not the main place")
local out = {}
local T = loadstring(SRC)()
local rng = Random.new(7)
local function deg(x) return math.rad(rng:NextNumber(-x, x)) end
local GUNS = { { "Grunt", "Turret", "Turret", "Muzzle", { 180, 50, 24 }, 7, 80 }, { "Drifter", "Gun", "Gun", "Muzzle", { 75, 26, 80 }, 10, 90 }, { "Lantern", "GunR", "GunR", "GunMuzzle", { 70, 20, 78 }, 20, 140 },
	{ "Lantern", "GunL", "GunL", "GunMuzzle", { 70, 20, 78 }, 20, 140 }, { "Boss", "CannonL", "Barrels", "CannonMuzzle", { 55, 45, 40 }, 24, 160 }, { "Brute", "Gun", "Gun", "Muzzle", { 40, 45, 45 }, 11, 100 } }
for _, g in GUNS do
	local m = game.ServerStorage.Mobs[g[1]]:Clone()
	local base = m.PrimaryPart
	local size = m:GetExtentsSize()
	base.CFrame = CFrame.new(100, 50, -30) * CFrame.Angles(0, 1.1, 0)
	local r = { base = base, joints = {}, sights = {}, t = 1, roundAt = 1 }
	local above = {}
	for _, d in m:GetDescendants() do if d:IsA("Motor6D") then r.joints[d.Parent.Name] = r.joints[d.Parent.Name] or d above[d.Part1] = d end end
	-- worked out another way than onto() does it
	local muzzle = m[g[3]][g[4]]
	local function where(part) if part == base then return base.CFrame end local j = above[part] return where(j.Part0) * j.C0 * j.Transform * j.C1:Inverse() end
	local function off(spot) local at = where(muzzle.Parent) * muzzle.CFrame return math.deg(at.LookVector:Angle(spot - at.Position)), (spot - at.Position).Magnitude end
	local rest = (where(muzzle.Parent) * muzzle.CFrame.Position - base.Position).Magnitude
	local n, was, now, turned, left, near = 0, 0, 0, 0, 0, 0
	local ground = -(m:FindFirstChildOfClass("Humanoid") and m:FindFirstChildOfClass("Humanoid").HipHeight + base.Size.Y / 2 or g[1] == "Lantern" and 23 or 11) + 3
	for i = 1, 400 do
		for name, j in r.joints do if name ~= g[2] then j.Transform = CFrame.Angles(deg(6), deg(6), name == "Barrels" and deg(180) or deg(6)) end end
		local side = g[1] == "Grunt" and 180 or g[1] == "Brute" and 35 or 70
		local far = rng:NextNumber(g[6], g[7])
		local spot = base.CFrame * CFrame.Angles(0, deg(side), 0) * Vector3.new(0, ground + rng:NextNumber(-2, 6), -far)
		-- as the engine would have it: point() reads where the part before it was
		local j = r.joints[g[2]]
		j.Part0.CFrame = where(j.Part0)
		r.goal = spot + Vector3.new(rng:NextNumber(-3, 3), rng:NextNumber(-1, 1), rng:NextNumber(-3, 3))
		for _ = 1, 40 do T.point(r, g[2], 1 / 60, 1, g[5], 0, 0, 0.4) end
		local a = off(spot)
		local before = j.Transform
		T.onto(r, g[2], muzzle, spot, 1)
		local b, long = off(spot)
		if before == j.Transform and b > 0.5 then
			-- those the server holds its fire for (SaltlineMobFights: beyond)
			if g[1] == "Boss" and (spot - base.Position).Magnitude <= rest + 2 then near += 1 else left += 1 end
		else
			n += 1 was = math.max(was, a) now = math.max(now, b)
			turned += a
		end
	end
	table.insert(out, string.format("%s %s: of 400 poses %d turned onto it: worst %.1f before, %.3f after (%.1f on average before) | left alone: %d the server holds its fire for, %d others", g[1], g[2], n, was, now, turned / math.max(n, 1), near, left))
	m:Destroy()
end
return table.concat(out, "\n")''', "Edit", 90)); s.close() if hasattr(s, "close") else None
