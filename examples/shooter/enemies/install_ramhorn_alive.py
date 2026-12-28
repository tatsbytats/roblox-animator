# Puts the livelier Ramhorn (approved 2026-12-26) into the main place's game. It works on the saved place, so a running playtest is left alone.
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
q = lambda p: "[====[" + open(p, encoding="utf-8").read().replace("\r\n", "\n") + "]====]"
s = Studio(os.environ.get("STUDIO"))
print(s.lua(f"local WAS, NOW = {q('backup/RamhornMoves.before_alive.luau')}, {q('RamhornMoves.luau')}\n" + '''
assert(game.PlaceId == 1000001, "not the main place")
assert(not game:GetService("RunService"):IsRunning(), "this is the playtest, not the saved place")
local m = game.ReplicatedStorage.Saltline.RamhornMoves
assert(m.Source:gsub("\\r\\n", "\\n") == WAS, "the live one is not the one I know") assert(loadstring(NOW))
local CH = game:GetService("ChangeHistoryService") local rec = CH:TryBeginRecording("Livelier Ramhorn")
game:GetService("ScriptEditorService"):UpdateSourceAsync(m, function() return NOW end)
if rec then CH:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
return "in the game: " .. tostring(m.Source == NOW) .. ", recorded " .. tostring(rec ~= nil)''', "Edit", 60)); s.close()
