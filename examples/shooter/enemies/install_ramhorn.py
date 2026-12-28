# Puts the approved Ramhorn into the main place's game, exactly as it is on the floor. Undoable in Studio.
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
def src(p): return open(p, encoding="utf-8").read().replace("\r\n", "\n")
q = lambda p: "[====[" + src(p) + "]====]"
s = Studio(os.environ.get("STUDIO")); s.need_edit()
code = f"local MOVES, RAG, MOBS, RAGWAS, MOBSWAS, TOOLS, BUGS = {q('RamhornMoves.luau')}, {q('Ragdolls.luau')}, {q('SaltlineMobs.client.luau')}, {q('backup/Ragdolls.before_ramhorn.luau')}, {q('backup/SaltlineMobs.before_ramhorn.luau')}, {q('MobTools.luau')}, {q('BugTools.luau')}\n" + '''
assert(game.PlaceId == 1000001, "not the main place")
local lib, sp, fl = game.ReplicatedStorage.Saltline, game.StarterPlayer.StarterPlayerScripts, workspace.AnimationFloor.Ramhorn
local function same(a, b) return (a:gsub("%s+$", "")) == (b:gsub("%s+$", "")) end
assert(same(fl.Moves.Source, MOVES), "floor Moves differ") assert(same(fl.Ragdolls.Source, RAG), "floor Ragdolls differ")
assert(same(lib.Ragdolls.Source, RAGWAS), "live Ragdolls changed") assert(same(sp.SaltlineMobs.Source, MOBSWAS), "live SaltlineMobs changed")
assert(same(lib.MobTools.Source, TOOLS), "MobTools differ") assert(same(lib.BugTools.Source, BUGS), "BugTools differ")
assert(not lib:FindFirstChild("RamhornMoves"), "already there")
for _, x in { MOVES, RAG, MOBS } do assert(loadstring(x)) end
local CH, SE = game:GetService("ChangeHistoryService"), game:GetService("ScriptEditorService")
local rec = CH:TryBeginRecording("Ramhorn into the game")
local m = Instance.new("ModuleScript") m.Name, m.Source, m.Parent = "RamhornMoves", MOVES, lib
SE:UpdateSourceAsync(lib.Ragdolls, function() return RAG end)
SE:UpdateSourceAsync(sp.SaltlineMobs, function() return MOBS end)
if rec then CH:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
return ("in: moves %s, ragdolls %s, mobs %s"):format(tostring(lib.RamhornMoves.Source == MOVES), tostring(lib.Ragdolls.Source == RAG), tostring(sp.SaltlineMobs.Source == MOBS))'''
print(s.lua(code, "Edit", 60)); s.close()
