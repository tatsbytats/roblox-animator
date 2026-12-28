# Puts the approved Puffer (2026-12-26) and its exploding attack into the main place's game. Every script it changes has to be the one these files were made from.
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
q = lambda p: "[====[" + open(p, encoding="utf-8").read().replace("\r\n", "\n") + "]====]"
s = Studio(os.environ.get("STUDIO"))
LIB, SP, SS = "game.ReplicatedStorage.Saltline", "game.StarterPlayer.StarterPlayerScripts", "game.ServerScriptService"
OLD = [(f"{LIB}.Config", "Config.luau", "backup/Config.before_puffer_game.luau"), (f"{SS}.SaltlineMobFights", "SaltlineMobFights.server.luau", "backup/SaltlineMobFights.before_puffer_game.luau"),
       (f"{SS}.SaltlineRoam", "SaltlineRoam.server.luau", "backup/SaltlineRoam.before_puffer_game.luau"), (f"{SP}.SaltlineMobs", "SaltlineMobs.client.luau", "backup/SaltlineMobs.before_puffer_game.luau"),
       (f"{SP}.SaltlineMobShots", "SaltlineMobShots.client.luau", "backup/SaltlineMobShots.before_puffer_game.luau"), (f"{LIB}.Ragdolls", "Ragdolls.luau", "backup/Ragdolls.before_puffer.luau"), (f"{LIB}.AcidFX", "AcidFX.luau", "backup/AcidFX.before_yellow.luau")]
head = '''assert(game.PlaceId == 1000001, "not the main place") assert(not game:GetService("RunService"):IsRunning(), "a playtest")
local function lf(x) return (x:gsub("\\r\\n", "\\n")) end
local held = game.ServerStorage:FindFirstChild("PufferInstall") or Instance.new("Folder") held.Name, held.Parent = "PufferInstall", game.ServerStorage
local function hold(name, text) local v = held:FindFirstChild(name) or Instance.new("ModuleScript") v.Name, v.Source, v.Parent = name, text, held end
'''
def go(code):
    r = s.lua(head + code, "Edit", 60)
    if not r.startswith("ok"): s.lua('local h = game.ServerStorage:FindFirstChild("PufferInstall") if h then h:Destroy() end return "ok"', "Edit", 20); s.close(); sys.exit(r[:800])
    print(r)
# first everything is carried over and compared, only then anything changes
for i, (path, new, was) in enumerate(OLD):
    go(f"local WAS = {q(was)}\nassert(lf({path}.Source) == WAS, 'live {path} changed')\nreturn 'ok same as before: {path}'")
    go(f"local NEW = {q(new)}\nassert(loadstring(NEW))\nhold('New{i}', NEW) return 'ok carried {new}'")
for n in ("PufferMoves", "GasFX"):
    go(f"local NEW = {q(n + '.luau')}\nassert(loadstring(NEW)) assert(not {LIB}:FindFirstChild('{n}'), 'already there')\nassert(lf(workspace.AnimationFloor.Puffer.{'Moves' if n == 'PufferMoves' else n}.Source) == NEW, 'the floor has another {n}')\nhold('{n}', NEW) return 'ok carried {n}'")
go("assert(lf(workspace.AnimationFloor.Puffer.Ragdolls.Source) == lf(held.New5.Source), 'the floor has other Ragdolls') assert(lf(workspace.AnimationFloor.Puffer.AcidFX.Source) == lf(held.New6.Source), 'the floor has another AcidFX') return 'ok the floor has these'")
swap = "\n".join(f"SE:UpdateSourceAsync({p}, function() return held.New{i}.Source end)" for i, (p, _, _) in enumerate(OLD))
same = " and ".join(f"{p}.Source == held.New{i}.Source" for i, (p, _, _) in enumerate(OLD))
go(f'''local CH, SE = game:GetService("ChangeHistoryService"), game:GetService("ScriptEditorService")
local rec = CH:TryBeginRecording("Puffer into the game")
for _, n in {{ "PufferMoves", "GasFX" }} do local m = Instance.new("ModuleScript") m.Name, m.Source, m.Parent = n, held[n].Source, {LIB} end
{swap}
local all = {same}
held:Destroy()
if rec then CH:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
return "ok in the game, all as written: " .. tostring(all)''')
s.close()
