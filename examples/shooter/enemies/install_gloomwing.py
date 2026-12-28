# Puts the approved Gloomwing (2026-12-26) into the main place's game. Every script it changes has to be the one these files were made from.
# Config and SaltlineMobFights are left alone: its attacks, damage and times stay what they were, and other sessions work on those.
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
q = lambda p: "[====[" + open(p, encoding="utf-8").read().replace("\r\n", "\n") + "]====]"
s = Studio(os.environ.get("STUDIO"))
LIB, SP = "game.ReplicatedStorage.Saltline", "game.StarterPlayer.StarterPlayerScripts"
OLD = [(f"{SP}.SaltlineMobs", "SaltlineMobs.client.luau", "backup/SaltlineMobs.before_gloomwing.luau"), (f"{SP}.SaltlineMobShots", "SaltlineMobShots.client.luau", "backup/SaltlineMobShots.before_gloomwing.luau"),
       (f"{LIB}.Ragdolls", "Ragdolls.luau", "backup/Ragdolls.before_gloomwing.luau"), (f"{LIB}.AcidFX", "AcidFX.luau", "backup/AcidFX.before_gloomwing.luau")]
head = '''assert(game.PlaceId == 1000001, "not the main place") assert(not game:GetService("RunService"):IsRunning(), "this is the playtest, not the saved place")
local function lf(x) return (x:gsub("\\r\\n", "\\n")) end
local held = game.ServerStorage:FindFirstChild("GloomInstall") or Instance.new("Folder") held.Name, held.Parent = "GloomInstall", game.ServerStorage
local function hold(name, text) local v = held:FindFirstChild(name) or Instance.new("ModuleScript") v.Name, v.Source, v.Parent = name, text, held end
'''
def go(code):
    r = s.lua(head + code, "Edit", 60)
    if not r.startswith("ok"): s.lua('local h = game.ServerStorage:FindFirstChild("GloomInstall") if h then h:Destroy() end return "ok"', "Edit", 20); s.close(); sys.exit(r[:800])
    print(r)
# first everything is carried over and compared, only then anything changes
for i, (path, new, was) in enumerate(OLD):
    go(f"local WAS = {q(was)}\nassert(lf({path}.Source):gsub('%s+$', '') == WAS:gsub('%s+$', ''), 'live {path} changed')\nreturn 'ok same as before: {path}'")
    go(f"local NEW = {q(new)}\nassert(loadstring(NEW))\nhold('New{i}', NEW) return 'ok carried {new}'")
go(f"local NEW = {q('GloomwingMoves.luau')}\nassert(loadstring(NEW)) assert(not {LIB}:FindFirstChild('GloomwingMoves'), 'already there')\nassert(lf(workspace.AnimationFloor.Gloomwing.Moves.Source) == NEW, 'the floor has other Moves')\nhold('GloomwingMoves', NEW) return 'ok carried GloomwingMoves'")
go("assert(lf(workspace.AnimationFloor.Gloomwing.Ragdolls.Source) == lf(held.New2.Source), 'the floor has other Ragdolls') assert(lf(workspace.AnimationFloor.Gloomwing.AcidFX.Source) == lf(held.New3.Source), 'the floor has another AcidFX') return 'ok the floor has these'")
swap = "\n".join(f"SE:UpdateSourceAsync({p}, function() return held.New{i}.Source end)" for i, (p, _, _) in enumerate(OLD))
same = " and ".join(f"lf({p}.Source) == lf(held.New{i}.Source)" for i, (p, _, _) in enumerate(OLD))
go(f'''local CH, SE = game:GetService("ChangeHistoryService"), game:GetService("ScriptEditorService")
local rec = CH:TryBeginRecording("Gloomwing into the game")
local m = Instance.new("ModuleScript") m.Name, m.Source, m.Parent = "GloomwingMoves", held.GloomwingMoves.Source, {LIB}
{swap}
local all = {same}
held:Destroy()
if rec then CH:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
return "ok in the game, all as written: " .. tostring(all)''')
s.close()
