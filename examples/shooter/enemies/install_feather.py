# Puts the Buzzer's falling wing (approved 2026-12-26) into the main place's game, exactly as it is on the floor.
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
q = lambda p: "[====[" + open(p, encoding="utf-8").read().replace("\r\n", "\n") + "]====]"
s = Studio(os.environ.get("STUDIO"))
print(s.lua(f"local RAG, WAS = {q('Ragdolls.luau')}, {q('backup/Ragdolls.buzzer_no_feather.luau')}\n" + '''
assert(game.PlaceId == 1000001, "not the main place")
assert(not game:GetService("RunService"):IsRunning(), "this is the playtest, not the saved place")
local live, floor = game.ReplicatedStorage.Saltline.Ragdolls, workspace.AnimationFloor.Buzzer.Ragdolls
local function lf(x) return (x:gsub("\\r\\n", "\\n")) end
assert(lf(floor.Source) == RAG, "the floor has other Ragdolls") assert(lf(live.Source) == WAS, "live Ragdolls changed")
assert(loadstring(RAG))
local CH = game:GetService("ChangeHistoryService")
local rec = CH:TryBeginRecording("Buzzer's falling wing")
game:GetService("ScriptEditorService"):UpdateSourceAsync(live, function() return RAG end)
if rec then CH:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
return "in the game: " .. tostring(lf(live.Source) == RAG)''', "Edit", 60)); s.close()
