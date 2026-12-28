# Brings files here up to date with the scripts in the open main place (other sessions change those too). The old file goes to backup/NAME.before_sync.luau
# python sync_live.py            shows what differs      python sync_live.py write   also writes
import os, sys, base64, difflib
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
WHAT = {"SaltlineMobs.client.luau": "game.StarterPlayer.StarterPlayerScripts.SaltlineMobs", "SaltlineMobShots.client.luau": "game.StarterPlayer.StarterPlayerScripts.SaltlineMobShots",
        "Ragdolls.luau": "game.ReplicatedStorage.Saltline.Ragdolls", "SaltlineMobFights.server.luau": "game.ServerScriptService:FindFirstChild('SaltlineMobFights', true)", "Config.luau": "game.ReplicatedStorage.Saltline.Config",
        "AcidFX.luau": "game.ReplicatedStorage.Saltline.AcidFX", "BloodFX.luau": "game.ReplicatedStorage.Saltline.BloodFX", "MobTools.luau": "game.ReplicatedStorage.Saltline.MobTools"}
s = Studio(os.environ["STUDIO"])
for f, path in WHAT.items():
    parts, i = [], 1
    while True:
        r = s.lua('assert(game.PlaceId == 1000001) local E = game:GetService("EncodingService") local t = (%s).Source local p = t:sub(%d, %d) return "OK:" .. #t .. ":" .. buffer.tostring(E:Base64Encode(buffer.fromstring(p)))' % (path, i, i + 14999), "Edit", 30)
        if not r.startswith("OK:"): sys.exit(f + " could not be read: " + r[:200])
        _, n, b = r.split(":", 2); parts.append(base64.b64decode(b)); i += 15000
        if i > int(n): break
    live = b"".join(parts); assert len(live) == int(n), f
    live = live.decode("utf-8").replace("\r\n", "\n"); mine = open(f, encoding="utf-8", newline="").read().replace("\r\n", "\n")
    if live.rstrip("\n") == mine.rstrip("\n"): print("same     ", f); continue
    d = [l for l in difflib.unified_diff(mine.split("\n"), live.split("\n"), lineterm="", n=0) if not l.startswith(("---", "+++"))]
    print("DIFFERENT", f, len(d), "lines"); print("\n".join("   " + l[:170] for l in d[:26]))
    if "write" in sys.argv:
        open("backup/" + f.split(".")[0] + ".before_sync.luau", "w", encoding="utf-8", newline="").write(mine); open(f, "w", encoding="utf-8", newline="").write(live)
s.close()
