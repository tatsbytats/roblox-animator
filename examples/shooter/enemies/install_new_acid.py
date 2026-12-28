# Puts the approved spray and acid (2026-12-26) into the main place's game: Spitter and Leaper. On the saved place, so a running playtest is left alone.
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
q = lambda p: "[====[" + open(p, encoding="utf-8").read().replace("\r\n", "\n") + "]====]"
RS, SP = "game.ReplicatedStorage.Saltline.", "game.StarterPlayer.StarterPlayerScripts."
LIST = [(RS + "AcidFX", "backup/AcidFX.before_lighter.luau", "AcidFX.luau"), (RS + "SpitterMoves", "backup/SpitterMoves.before_new_spray.luau", "SpitterMoves.luau"),
	(SP + "SaltlineMobs", "backup/SaltlineMobs.before_early_acid.luau", "SaltlineMobs.client.luau")]
s = Studio(os.environ.get("STUDIO"))
print(s.lua("local LIST = {" + ",".join(f"{{ {at}, {q(was)}, {q(now)} }}" for at, was, now in LIST) + "}\n" + '''
assert(game.PlaceId == 1000001, "not the main place")
assert(not game:GetService("RunService"):IsRunning(), "this is the playtest, not the saved place")
for _, x in LIST do assert(x[1].Source:gsub("\\r\\n", "\\n") == x[2], x[1].Name .. ": the live one is not the one I know") local f, e = loadstring(x[3]) assert(f, x[1].Name .. ": " .. tostring(e)) end
local CH = game:GetService("ChangeHistoryService") local rec = CH:TryBeginRecording("New spray and acid")
for _, x in LIST do game:GetService("ScriptEditorService"):UpdateSourceAsync(x[1], function() return x[3] end) end
if rec then CH:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
local out = {} for _, x in LIST do table.insert(out, x[1].Name .. " " .. tostring(x[1].Source == x[3])) end
return "in the game: " .. table.concat(out, ", ")''', "Edit", 60)); s.close()
