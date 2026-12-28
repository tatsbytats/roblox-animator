# same.py STUDIO_A STUDIO_B : are these scripts and clips the same in two open places (script names from the shooter example: change the list in Q)
import os,sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from studio import Studio
Q='''local function hash(t) t = t:gsub("\\r\\n", "\\n") local x = 5381 for i = 1, #t do x = (x * 33 + t:byte(i)) % 4294967296 end return x end
local S, P, C, R = game.ServerScriptService, game.StarterPlayer.StarterPlayerScripts, game.StarterPlayer.StarterCharacterScripts, game.ReplicatedStorage.Saltline
local o = {} for _, d in { C.MovementAnimations, P.SaltlineKit, P.SaltlineGear, P.SaltlineAidShow, S.SaltlineBots, S.SaltlineAid, R.AidProps, R.Gear, R.GunParts, R.Arsenal } do table.insert(o, d.Name .. "=" .. hash(d.Source)) end
local x, n = 0, 0 local l = game.ReplicatedStorage.MovementClips:GetChildren() table.sort(l, function(a, b) return a.Name < b.Name end)
for _, c in l do if c:IsA("PackageLink") then continue end n += 1 x = (x * 33 + hash(c.Name .. tostring(c:GetAttribute("AssetId")) .. tostring(c:GetAttribute("Fingerprint")))) % 4294967296 end
table.insert(o, "clips" .. "=" .. n .. "/" .. x)
local A = require(R.Config).Aid for _, k in { "Bandage", "Medkit" } do table.insert(o, k .. "=" .. A[k].Time .. "/" .. A[k].Heal) end
return table.concat(o, "\\n")'''
r=[]
for i in sys.argv[1:]:
    s=Studio(i); t=s.lua(Q,"Edit",25); s.close(); r.append(dict(l.split("=",1) for l in t.split("\n") if "=" in l) or {"error":t[:300]})
for k in r[0]: print("same" if all(x.get(k)==r[0][k] for x in r) else "DIFF",k,*[x.get(k) for x in r])
