# The Ramhorn's charge stops when its horn touches the wall. In the live Config only that one line is changed.
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
q = lambda p: "[====[" + open(p, encoding="utf-8").read().replace("\r\n", "\n") + "]====]"
s = Studio(os.environ.get("STUDIO")); s.need_edit()
code = f"local WAS, NOW = {q('backup/SaltlineMobFights.before_nose.luau')}, {q('SaltlineMobFights.server.luau')}\n" + '''
assert(game.PlaceId == 1000001, "not the main place")
local fights, config = game.ServerScriptService.SaltlineMobFights, game.ReplicatedStorage.Saltline.Config
assert(fights.Source:gsub("\\r\\n", "\\n") == WAS, "live fights changed")
local a, b = "Speed = 44, Time = 2.2, Bend = 34, Radius = 7.5,", "Speed = 44, Time = 2.2, Bend = 34, Radius = 7.5, Nose = 15,"
local src = config.Source
local i, k = src:find(a, 1, true)
assert(i and not src:find(a, k, true) and not src:find("Nose = 15", 1, true), "config line")
local new = src:sub(1, i - 1) .. b .. src:sub(k + 1)
assert(loadstring(NOW)) assert(loadstring(new))
local CH, SE = game:GetService("ChangeHistoryService"), game:GetService("ScriptEditorService")
local rec = CH:TryBeginRecording("Ramhorn horn meets the wall")
SE:UpdateSourceAsync(fights, function() return NOW end) SE:UpdateSourceAsync(config, function() return new end)
if rec then CH:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
return ("fights %s, config %s"):format(tostring(fights.Source == NOW), tostring(config.Source == new))'''
print(s.lua(code, "Edit", 60)); s.close()
