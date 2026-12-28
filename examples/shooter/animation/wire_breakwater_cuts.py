# The Breakwater cuts bullets out of the air instead of spinning, in the main place (approved 2026-12-26). Edits the live scripts, never pastes an old file over them
import os, sys, base64
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
def edit(path, pairs):
    raw = open(path, encoding="utf-8", newline="").read(); nl = "\r\n" if "\r\n" in raw else "\n"; s = raw.replace("\r\n", "\n")
    for a, b in pairs:
        assert s.count(a) == 1, (path, s.count(a), a[:100]); s = s.replace(a, b)
    return raw, s.replace("\n", nl)
def between(path, a, b):
    s = open(path, encoding="utf-8", newline="").read().replace("\r\n", "\n"); i = s.index(a); return s[i:s.index(b, i)]
P, K = "live/MovementAnimations.before_cuts.luau", "live/SaltlineKit.before_cuts.luau"
player = edit(P, [
 ('	"SwordGuard" }\n', '''	"BreakwaterGuard" }
for _, name in { "Cut1", "Cut2", "Cut3", "Cut4", "CutHeavy", "CutBreak" } do -- the Breakwater against bullets, see stepParry
	table.insert(NAMES, "Breakwater" .. name)
	table.insert(NAMES, "Breakwater" .. name .. "Up")
end
'''),
 ('''-- Drawing the weapon, or spinning it while waiting: anything else ends it
''', '''-- The raised Breakwater's cuts at bullets: the whole body when standing, only arms and chest ("Up") over moving legs
local parry: string? = nil
local function stopParry(fade: number)
	if parry then tracks[parry]:Stop(fade) end
	parry = nil
end
-- Drawing the weapon, or spinning it while waiting: anything else ends it
'''),
 ("	finish(0.05)\n	stopSlash(0.06)\n", "	finish(0.05)\n	stopSlash(0.06)\n	stopParry(0.06)\n"),
 ("	finish(0.06)\n	stopSlash(0.05)\n", "	finish(0.06)\n	stopSlash(0.05)\n	stopParry(0.05)\n"),
 (between(P, "-- The Breakwater spins in the hand for as long", "local function stepGrip("), '''-- Every shot the raised Breakwater stops gets a cut of its own. The server says what was stopped, DeflectFX picks the cut and draws the
-- fan and the sparks. The news comes as the bullet lands, so the cut starts a little way in and is there at once.
local DeflectFX = require(ReplicatedStorage:WaitForChild("Saltline"):WaitForChild("DeflectFX")) :: any
local BULLET_LEAD = 0.03
local take = DeflectFX.guard(character, function(name: string, fade: number, from: number)
	if not still then name ..= "Up" end
	if parry ~= name then stopParry(0.05) end
	parry = name
	tracks[name]:Play(fade)
	tracks[name].TimePosition = from
end)
table.insert(connections, ReplicatedStorage.Saltline:WaitForChild("Remotes"):WaitForChild("Effect").OnClientEvent:Connect(function(kind, who, from, broke, cost)
	if kind == "Block" and who == Players.LocalPlayer and humanoid.Health > 0 then take(DeflectFX.aim(root, from), nil, DeflectFX.kind(broke, cost), BULLET_LEAD) end
end))
local function stepParry(set: Set?, guarding: boolean)
	if not parry then return end
	local track = tracks[parry]
	if set ~= SETS.Sword or stance == "Prone" or not guarding and not parry:find("Break") then -- a broken guard plays to its end
		stopParry(0.12)
	elseif not track.IsPlaying then
		parry = nil
	elseif not still and not parry:find("Up") then -- walked off: free the legs, carry on with the arms
		local at, up = track.TimePosition, parry .. "Up"
		stopParry(0.12)
		parry = up
		tracks[up]:Play(0.08)
		tracks[up].TimePosition = at
	end
end
'''),
 ("local function stepGrip(set: Set?, guarding: boolean, dt: number)\n", "local function stepGrip(set: Set?, dt: number)\n"),
 ("	if set == SETS.Sword and stepShield(guarding, dt) then return end\n	spun = 0\n", ""),
 ("	stepSlash(set, guarding)\n", "	stepSlash(set, guarding)\n	stepParry(set, guarding)\n"),
 ("not guarding and not slash and not action and not throwing\n", "not guarding and not slash and not parry and not action and not throwing\n"),
 ("	stepGrip(set, guarding, dt)\n", "	stepGrip(set, dt)\n"),
 ('	-- the blade spinning in front to block\n	blend("SwordGuard",', '	-- the Breakwater held ready across the body, waiting for a bullet\n	blend("BreakwaterGuard",'),
 ("	stopSlash(0.1)\n	stopExtra(0.1)\n", "	stopSlash(0.1)\n	stopParry(0.1)\n	stopExtra(0.1)\n"),
])
kit = edit(K, [
 ('task.spawn(PlasmaFX.prepare)\n', 'task.spawn(PlasmaFX.prepare)\nlocal DeflectFX = require(root:WaitForChild("DeflectFX"))\n'),
 (between(K, "-- Another player's Breakwater spins while", "-- Lying down, another player holds"), ""),
 ("p ~= player and (prone(p, tool) or shield(tool, dt)) or HELD", "p ~= player and prone(p, tool) or HELD"),
 ('''function on.Block(who, from, broke)
	local body = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
	if not body then return end
''', '''function on.Block(who, from, broke, cost)
	local body = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
	if not body then return end
	if who == player and who.Character:GetAttribute("BladePosed") then return end -- MovementAnimations cuts it out of the air
	if who ~= player and animated(who) and DeflectFX.other(who.Character, from, DeflectFX.kind(broke, cost)) then return end
	-- only while the clips are not there: plain sparks
'''),
])
fx = open("../effects/deflect_effect.luau", encoding="utf-8").read()
def b64(t): return base64.b64encode(t.encode()).decode()
s = Studio(os.environ["STUDIO"])
def must(answer, want): # Studio hands an error back as text: stop here instead of writing on
    print(answer)
    if want not in str(answer): sys.exit("STOPPED, nothing more is written")
STALE = "f97e40d6 22752" # SaltlineKit as this script first wrote it, from a copy that missed the DEAD tag fix
DEC = 'assert(game.PlaceId == 1000001) local E = game:GetService("EncodingService") local function dec(t) return buffer.tostring(E:Base64Decode(buffer.fromstring(t))) end\n'
# everything is checked before anything is written
for path, (old, new) in (("game.StarterPlayer.StarterCharacterScripts.MovementAnimations", player), ("game.StarterPlayer.StarterPlayerScripts.SaltlineKit", kit)):
    must(s.lua(DEC + 'local d, old, new = %s, dec("%s"), dec("%s") local h = 5381 for i = 1, #d.Source do h = (h * 33 + d.Source:byte(i)) %% 4294967296 end assert(d.Source == old or d.Source == new or ("%%08x %%d"):format(h, #d.Source) == "%s", d.Name .. " changed since it was read") local ok, err = loadstring(new) assert(ok, err) return d.Name .. " fits"' % (path, b64(old), b64(new), STALE), "Edit", 60), "fits")
if "write" in sys.argv:
    print(s.lua(DEC + '''local new, home = dec("%s"), game.ReplicatedStorage.Saltline
local ok, err = loadstring(new) assert(ok, err)
local m = home:FindFirstChild("DeflectFX") or Instance.new("ModuleScript")
m.Name, m.Source, m.Parent = "DeflectFX", new, home
local server, a, b = game.ServerScriptService.SaltlineServer, 'Effect:FireAllClients("Block", player, from, left <= 0)', 'Effect:FireAllClients("Block", player, from, left <= 0, cost)'
local src = server.Source
if not src:find(b, 1, true) then
	local i, j = src:find(a, 1, true) assert(i and not src:find(a, j, true), "server line not found once")
	src = src:sub(1, i - 1) .. b .. src:sub(j + 1) assert(loadstring(src))
	game:GetService("ScriptEditorService"):UpdateSourceAsync(server, function() return src end)
end
return "DeflectFX " .. #m.Source .. ", server passes the cost: " .. tostring(server.Source:find(b, 1, true) ~= nil)''' % b64(fx), "Edit", 60))
    for path, name, (old, new) in (("game.StarterPlayer.StarterCharacterScripts.MovementAnimations", "MovementAnimations", player), ("game.StarterPlayer.StarterPlayerScripts.SaltlineKit", "SaltlineKit", kit)):
        must(s.lua(DEC + 'local d, new = %s, dec("%s") game:GetService("ScriptEditorService"):UpdateSourceAsync(d, function() return new end) return d.Name .. " written " .. tostring(d.Source == new)' % (path, b64(new)), "Edit", 60), "written true")
        open("live/%s.luau" % name, "w", encoding="utf-8", newline="").write(new)
s.close()
