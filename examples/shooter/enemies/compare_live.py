# Are the scripts in the open main place the same as the files here? python compare_live.py
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
def h(b):
    x = 5381
    for c in b: x = (x * 33 + c) % 4294967296
    return "%08x" % x
FILES = {"SaltlineMobs": "SaltlineMobs.client.luau", "SaltlineMobShots": "SaltlineMobShots.client.luau"}
for n in ("Ragdolls", "MobTools", "BugTools", "BugMoves", "AcidFX", "BloodFX", "NipperMoves", "ScytherMoves", "LeaperMoves", "SpitterMoves", "RamhornMoves", "BuzzerMoves"): FILES[n] = n + ".luau"
s = Studio(os.environ.get("STUDIO"))
got = dict(x.split(" ") for x in s.lua('''assert(game.PlaceId == 1000001) local o = {}
local function h(x) x = x:gsub("\\r\\n", "\\n") local v = 5381 for i = 1, #x do v = (v * 33 + x:byte(i)) % 4294967296 end return ("%08x"):format(v) end
for _, f in { game.ReplicatedStorage.Saltline, game.StarterPlayer.StarterPlayerScripts, game.ServerScriptService } do for _, d in f:GetDescendants() do if d:IsA("LuaSourceContainer") then table.insert(o, d.Name .. " " .. h(d.Source)) end end end
return table.concat(o, "\\n")''', "Edit", 50).split("\n")); s.close()
FILES["SaltlineMobFights"] = "SaltlineMobFights.server.luau"
for n, f in FILES.items():
    a = h(open(f, "rb").read().replace(b"\r\n", b"\n")) if os.path.exists(f) else "no file"
    print(f"{n:18} {'same' if a == got.get(n) else 'DIFFERENT'}  live {got.get(n, 'not there')}  file {a}")
