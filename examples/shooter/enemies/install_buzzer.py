# Puts the approved Buzzer (2026-12-26) into the main place's game, exactly as it is on the floor. The falling wing is not in it: that is on the floor to be approved.
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
q = lambda p: "[====[" + open(p, encoding="utf-8").read().replace("\r\n", "\n") + "]====]"
s = Studio(os.environ.get("STUDIO"))
print(s.lua(f"local MOVES = {q('BuzzerMoves.luau')}\nlocal RAG, RAGWAS = {q('backup/Ragdolls.buzzer_no_feather.luau')}, {q('backup/Ragdolls.before_buzzer.luau')}\nlocal MOBS, MOBSWAS = {q('SaltlineMobs.client.luau')}, {q('backup/SaltlineMobs.before_buzzer.luau')}\nlocal SHOTS, SHOTSWAS = {q('SaltlineMobShots.client.luau')}, {q('backup/SaltlineMobShots.before_buzzer.luau')}\n" + '''
assert(game.PlaceId == 1000001, "not the main place")
assert(not game:GetService("RunService"):IsRunning(), "this is the playtest, not the saved place")
local lib, sp, fl = game.ReplicatedStorage.Saltline, game.StarterPlayer.StarterPlayerScripts, workspace.AnimationFloor.Buzzer
local function lf(x) return (x:gsub("\\r\\n", "\\n")) end
assert(lf(fl.Moves.Source) == MOVES, "the floor has other Moves") assert(lf(fl.Ragdolls.Source) == RAG, "the floor has other Ragdolls")
assert(lf(lib.Ragdolls.Source) == RAGWAS, "live Ragdolls changed") assert(lf(sp.SaltlineMobs.Source) == MOBSWAS, "live SaltlineMobs changed") assert(lf(sp.SaltlineMobShots.Source) == SHOTSWAS, "live SaltlineMobShots changed")
assert(not lib:FindFirstChild("BuzzerMoves"), "already there")
for _, x in { MOVES, RAG, MOBS, SHOTS } do assert(loadstring(x)) end
local CH, SE = game:GetService("ChangeHistoryService"), game:GetService("ScriptEditorService")
local rec = CH:TryBeginRecording("Buzzer into the game")
local m = Instance.new("ModuleScript") m.Name, m.Source, m.Parent = "BuzzerMoves", MOVES, lib
SE:UpdateSourceAsync(lib.Ragdolls, function() return RAG end)
SE:UpdateSourceAsync(sp.SaltlineMobs, function() return MOBS end)
SE:UpdateSourceAsync(sp.SaltlineMobShots, function() return SHOTS end)
if rec then CH:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
return ("in the game: moves %s, ragdolls %s, mobs %s, shots %s"):format(tostring(lib.BuzzerMoves.Source == MOVES), tostring(lib.Ragdolls.Source == RAG), tostring(sp.SaltlineMobs.Source == MOBS), tostring(sp.SaltlineMobShots.Source == SHOTS))''', "Edit", 60)); s.close()
