# Puts the enemies' barrel aim (2026-12-26) into the main place's game: bullets and harpoons leave straight along the barrel. On the saved place, never a playtest.
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
q = lambda p: "[====[" + open(p, encoding="utf-8").read().replace("\r\n", "\n") + "]====]"
RS, SP, SS = "game.ReplicatedStorage.Saltline.", "game.StarterPlayer.StarterPlayerScripts.", "game.ServerScriptService."
LIST = [(RS + "MobTools", "backup/MobTools.before_barrel.luau", "MobTools.luau"), (SP + "SaltlineMobs", "backup/SaltlineMobs.before_barrel.luau", "SaltlineMobs.client.luau"),
	(SP + "SaltlineMobShots", "backup/SaltlineMobShots.before_barrel.luau", "SaltlineMobShots.client.luau"), (SS + "SaltlineMobFights", "backup/SaltlineMobFights.before_barrel.luau", "SaltlineMobFights.server.luau")]
s = Studio(os.environ.get("STUDIO"))
print(s.lua("local LIST = {" + ",".join(f"{{ {at}, {q(was)}, {q(now)} }}" for at, was, now in LIST) + "}\n" + '''
assert(game.PlaceId == 1000001, "not the main place")
assert(not game:GetService("RunService"):IsRunning(), "this is the playtest, not the saved place")
for _, x in LIST do assert(x[1].Source:gsub("\\r\\n", "\\n") == x[2], x[1].Name .. ": the live one is not the one I know") local f, e = loadstring(x[3]) assert(f, x[1].Name .. ": " .. tostring(e)) end
local CH = game:GetService("ChangeHistoryService") local rec = CH:TryBeginRecording("Enemy bullets along the barrel")
for _, x in LIST do game:GetService("ScriptEditorService"):UpdateSourceAsync(x[1], function() return x[3] end) end
if rec then CH:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
local out = {} for _, x in LIST do table.insert(out, x[1].Name .. " " .. tostring(x[1].Source == x[3])) end
return "in the game: " .. table.concat(out, ", ")''', "Edit", 60))
