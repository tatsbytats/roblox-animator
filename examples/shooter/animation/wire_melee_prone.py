# Gives every melee weapon its own prone and crawl in the main place (approved 2026-12-26). Edits the live scripts, never pastes an old file over them
import os, sys, base64
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
def edit(path, pairs):
    raw = open(path, encoding="utf-8", newline="").read(); nl = "\r\n" if "\r\n" in raw else "\n"; s = raw.replace("\r\n", "\n")
    for a, b in pairs:
        assert s.count(a) == 1, (path, s.count(a), a[:100]); s = s.replace(a, b)
    return raw, s.replace("\n", nl)
player = edit("live/MovementAnimations.before_melee_prone.luau", [
 ("Slide: string, DiveRoll: string,\n", "Slide: string, DiveRoll: string, Prone: string, Crawl: string,\n"),
 ('"Fall", "Land", "Slide" } do new[part]', '"Fall", "Land", "Slide", "Prone", "Crawl" } do new[part]'),
 ('addSet("Sword", { "Slash1", "Slash2", "Slash3" }, 3)\n', 'addSet("Sword", { "Slash1", "Slash2", "Slash3" }, 3)\nSETS.Sword.Prone, SETS.Sword.Crawl = "BreakwaterProne", "BreakwaterCrawl"\n'),
 ('"ProneCrawl", "SwordProne", "SwordCrawl", "ProneReload"', '"ProneCrawl", "ProneReload"'),
 ("set.Land, set.Slide, set.DiveRoll }", "set.Land, set.Slide, set.DiveRoll, set.Prone, set.Crawl }"),
 ("	local turns = name and spins[name]\n	local claw =", '''	local lain = not name and stance == "Prone" and set and spins[set.Prone]
	if lain then -- lying down a long shaft is held further along: it runs through the fist on the way down
		grip = (grip or FORWARD):Lerp(lain[1].Turn * FORWARD, 1 - math.exp(-12 * dt))
		character:SetAttribute("BladeGrip", grip)
		return
	end
	local turns = name and spins[name]
	local claw ='''),
 ('''		local goal = if stance == "Prone" then FORWARD else CLAW -- lying down it points ahead like the sword
		grip = if grip then grip:Lerp(goal, 1 - math.exp(-25 * dt)) else goal
''', '''		grip = if grip then grip:Lerp(CLAW, 1 - math.exp(-25 * dt)) else CLAW
'''),
 ('	blend("SwordProne", if prone and blade and not crawling then 1 else 0, math.max(0.2, slow))\n', ""),
 ('	blend("SwordCrawl", if crawling and blade then 1 else 0, math.max(0.2, slow), phase)\n', '''	for _, s in SETS do -- every melee weapon in its own hold
		local on = s == set and blade and prone
		blend(s.Prone, if on and not crawling then 1 else 0, math.max(0.2, slow))
		blend(s.Crawl, if on and crawling then 1 else 0, math.max(0.2, slow), phase)
	end
'''),
 ('	for _, name in { "ProneCrawl", "PistolCrawl", "ShotgunCrawl", "SniperCrawl", "RifleCrawl", "SmgCrawl", "LmgCrawl", "SwordCrawl" } do\n', "	for _, name in CRAWLS do\n"),
 ("table.move(WALKS, 1, #WALKS, #CYCLES + 1, CYCLES)\n", '''table.move(WALKS, 1, #WALKS, #CYCLES + 1, CYCLES)
local CRAWLS = { "ProneCrawl", "PistolCrawl", "ShotgunCrawl", "SniperCrawl", "RifleCrawl", "SmgCrawl", "LmgCrawl" }
for _, set in SETS do table.insert(CRAWLS, set.Crawl) end
'''),
])
kit = edit("live/SaltlineKit.before_melee_prone.luau", [
 ("local function poseBlades(dt)\n", '''-- Lying down, another player holds a long weapon further along its shaft. The clip he plays tells it; your own is moved by MovementAnimations (BladeGrip)
local lain = nil -- [animation id] = how the weapon sits in the hand
local lying = setmetatable({}, { __mode = "k" }) -- [tool] = { at, held }
local function prone(p, tool)
	local l = lying[tool]
	if l and os.clock() - l.at < 0.15 then return l.held end
	if not lain then
		lain = {}
		for _, clip in RS.MovementClips:GetChildren() do
			local id = (clip.Name:find("Prone$") or clip.Name:find("Crawl$")) and clip:GetAttribute("AssetId")
			local turn = id and clip:FindFirstChild("Handle", true)
			if turn then lain[id] = turn.CFrame * HELD end
		end
	end
	l = { at = os.clock() }
	lying[tool] = l
	local hum = p.Character:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	for _, track in animator and animator:GetPlayingAnimationTracks() or {} do
		l.held = l.held or track.Animation and lain[track.Animation.AnimationId]
	end
	return l.held
end
local function poseBlades(dt)
'''),
 ('and CLAW or p ~= player and shield(tool, dt) or HELD', 'and CLAW or p ~= player and (prone(p, tool) or shield(tool, dt)) or HELD'),
])
open("player.client.luau", "a").close()
for name, (old, new) in (("MovementAnimations", player), ("SaltlineKit", kit)): open("live/%s.luau" % name, "w", encoding="utf-8", newline="").write(new)
s = Studio(os.environ.get("STUDIO"))
def b64(t): return base64.b64encode(t.encode()).decode()
for path, (old, new) in (("game.StarterPlayer.StarterCharacterScripts.MovementAnimations", player), ("game.StarterPlayer.StarterPlayerScripts.SaltlineKit", kit)):
    print(s.lua('''assert(game.PlaceId == 1000001) assert(not game:GetService("RunService"):IsRunning(), "in Play")
local E = game:GetService("EncodingService") local function dec(t) return buffer.tostring(E:Base64Decode(buffer.fromstring(t))) end
local d, old, new = %s, dec("%s"), dec("%s")
if d.Source == new then return d.Name .. " already done" end
assert(d.Source == old, d.Name .. " changed since it was read")
local ok, err = loadstring(new) assert(ok, err)
game:GetService("ScriptEditorService"):UpdateSourceAsync(d, function() return new end)
return d.Name .. " written " .. tostring(d.Source == new)''' % (path, b64(old), b64(new)), "Edit", 60))
s.close()
