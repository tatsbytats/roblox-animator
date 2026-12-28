# clipcmp.py STUDIO OUT.json : one number per clip (order of children does not matter) to compare places or before/after
import os,sys,json
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from studio import Studio
CODE='''local o, n = {}, 0
for _, c in game.ReplicatedStorage.MovementClips:GetChildren() do
	local h, k = 5381, 0
	for _, d in c:GetDescendants() do
		local t = d.Name
		if d:IsA("Pose") then local x, y, z = d.CFrame:ToOrientation() t ..= ("%.2f %.2f %.2f %.2f %.2f %.2f %.2f"):format(d.CFrame.X, d.CFrame.Y, d.CFrame.Z, x, y, z, d.Weight) elseif d:IsA("Keyframe") then t ..= ("%.3f"):format(d.Time) end
		k += 1
		local s = 0 for i = 1, #t do s = (s * 33 + t:byte(i)) % 4294967296 end
		h = (h + s) % 4294967296
	end
	o[c.Name] = { h, k, c:GetAttribute("AssetId") or "" }
	n += 1 if n % 60 == 0 then task.wait() end
end
return game:GetService("HttpService"):JSONEncode(o)'''
s=Studio(sys.argv[1]); r=s.lua(CODE,"Edit",55); s.close(); open(sys.argv[2],"w").write(r)
