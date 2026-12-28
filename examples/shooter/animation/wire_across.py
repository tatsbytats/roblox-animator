# Long guns lying at a wall (2026-12-28): the gun lies across in front of the body, "-", and the body goes on facing ahead. Comes after wire_walls.py.
# Puts GunWall (gun_wall.luau) into the open place again and connects the new clips: MovementAnimations, GunParts (the bipod stays folded), SaltlineServer
# (no shot while the gun lies across).
# python wire_across.py [install] PLACE_ID      (env STUDIO)      without install: only tries it, changes nothing
# The clips first: <Family>ProneLow, CrawlLow and CrawlAhead, and <Gun>ProneLowReload (29) have to be in MovementClips with their ids, or MovementAnimations
# waits for them forever. Each edit has to fit exactly once, otherwise nothing is changed. The scripts as they were go to backup/walls_PLACE_ID_before_across/.
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
EDITS = {
"game.StarterPlayer.StarterCharacterScripts.MovementAnimations": [
('''	for _, name in { "Low", "LowWalk", "LowCrouch" } do
''','''	for _, name in { "Low", "LowWalk", "LowCrouch", "ProneLow", "CrawlLow", "CrawlAhead" } do
'''),
('''	for _, name in { "Reload", "ProneReload" } do table.insert(NAMES, kind .. name) end
''','''	for _, name in { "Reload", "ProneReload", "ProneLowReload" } do table.insert(NAMES, kind .. name) end
'''),
('''WaitForChild("NewGuns")).kits(KITS)
''','''WaitForChild("NewGuns")).kits(KITS)
for _, kit in KITS do -- lying at a wall with the gun across
	if kit.Hold ~= PISTOL then kit.Reload.ProneLowReload = kit.Reload.ProneReload:gsub("ProneReload$", "ProneLowReload") end
end
'''),
('''"UziReload", "UziProneReload", "M249Reload", "M249ProneReload" } do
''','''"UziReload", "UziProneReload", "M249Reload", "M249ProneReload",
	"AWMProneLowReload", "SVDProneLowReload", "BarrettProneLowReload", "M4ProneLowReload", "AKProneLowReload", "SCARProneLowReload", "AUGProneLowReload", "MP5ProneLowReload", "P90ProneLowReload", "VectorProneLowReload", "UziProneLowReload", "M249ProneLowReload" } do
'''),
('''	local wanted = if stance == "Prone" then "ProneReload" else "Reload"
	local kit = kitOf(gun)
''','''	local kit = kitOf(gun)
	local wanted = if stance ~= "Prone" then "Reload" elseif GunWall.down and kit and kit.Reload.ProneLowReload then "ProneLowReload" else "ProneReload"
'''),
('''local CRAWLS = { "ProneCrawl", "PistolCrawl", "ShotgunCrawl", "SniperCrawl", "RifleCrawl", "SmgCrawl", "LmgCrawl" }
''','''local CRAWLS = { "ProneCrawl", "PistolCrawl", "ShotgunCrawl", "SniperCrawl", "RifleCrawl", "SmgCrawl", "LmgCrawl", "ShotgunCrawlLow", "SniperCrawlLow", "RifleCrawlLow", "SmgCrawlLow", "LmgCrawlLow",
	"ShotgunCrawlAhead", "SniperCrawlAhead", "RifleCrawlAhead", "SmgCrawlAhead", "LmgCrawlAhead" }
'''),
('''if gunSlide then Config.SlideFire.Low else lower, look) then aiming = false end
''','''if gunSlide then Config.SlideFire.Low else lower, look, aiming) then aiming = false end
'''),
('''	hold("Prone", if prone and not blade and not crawling then 1 - raise else 0, math.max(0.15, slow))
	hold("ProneUp", if prone and not blade and not crawling then raise else 0, math.max(0.15, slow))
	hold("ProneCrawl", if crawling and not blade then 1 else 0, math.max(0.2, slow), phase)
''','''	local across = prone and GunWall.down and own ~= nil and own.Hold ~= PISTOL -- no room for the barrel: the gun lies across in front of the body, which goes on facing ahead
	hold("Prone", if prone and not blade and not crawling and not across then 1 - raise else 0, math.max(0.15, slow))
	hold("ProneUp", if prone and not blade and not crawling and not across then raise else 0, math.max(0.15, slow))
	local straight = crawling and GunWall.side == "CrawlAhead" and own ~= nil and own.Hold ~= PISTOL -- a wall close on the left: the barrel doesn't sway to that side
	hold("ProneCrawl", if crawling and not blade and not across and not straight then 1 else 0, math.max(0.2, slow), phase)
	hold("GunCrawlAhead", if straight and not across then 1 else 0, math.max(0.2, slow), phase)
	hold("GunProneLow", if across and not crawling then 1 else 0, math.max(0.18, slow))
	hold("GunCrawlLow", if across and crawling then 1 else 0, math.max(0.2, slow), phase)
'''),
('''turn or yawOf(look)) -- lying down or reloading at a wall: along it
''','''turn or yawOf(look)) -- reloading at a wall: along it
'''),
],
"game.ReplicatedStorage.Saltline.GunParts": [
('''	arms.Set = j[1].Transform
end
return GunParts''','''	arms.Set = j[1].Transform
end
GunParts.arms = armsOf -- for GunWall, which moves both arms at a wall
return GunParts'''),
('''		local lying = now.prone or torso ~= nil and torso.CFrame.LookVector.Y < -0.55
''','''		local lying = now.prone or torso ~= nil and torso.CFrame.LookVector.Y < -0.55 and body.CFrame.LookVector:Dot(torso.CFrame.UpVector) > 0.5 -- not while it lies across at a wall
'''),
],
"game.ServerScriptService.SaltlineServer": [
('''	-- No room for the barrel: a wall between the shoulder and the end of a long gun. Their own screen lowers the gun there and doesn't shoot
	if GunWall.blocked(hrp, tool, origin, player:GetNetworkPing() + 0.05) then
''','''	-- No room for the barrel: a wall between the shoulder and the end of a long gun, or it lies across in front of somebody lying at a wall. Their own
	-- screen lowers the gun there and doesn't shoot
	if GunWall.blocked(hrp, tool, origin, player:GetNetworkPing() + 0.05) or GunWall.across(char) then
'''),
],
}

WALL = "game.ReplicatedStorage.Saltline.GunWall"
lit = lambda t: "[=======[\n" + t + "]=======]"
if __name__ == "__main__":
    install, place = "install" in sys.argv, [a for a in sys.argv[1:] if a.isdigit()][0]
    s = Studio(os.environ["STUDIO"]); s.need_edit()
    assert s.lua("return game.PlaceId") == place, "another place is open"
    get = lambda p: s.lua(f'return game:GetService("ScriptEditorService"):GetEditorSource({p})')
    old = {p: get(p) for p in list(EDITS) + [WALL]}
    new = {WALL: open("gun_wall.luau", encoding="utf-8").read().replace("\r\n", "\n")}
    if new[WALL] == old[WALL]: print("GunWall is this one already"); del new[WALL]
    for path, edits in EDITS.items():
        t = old[path]
        if edits[0][1] in t: print(path.split(".")[-1], "has it already"); continue
        for a, b in edits:
            assert t.count(a) == 1, (path, t.count(a), a[:90])
            t = t.replace(a, b)
        new[path] = t
    for n, t in new.items():      # does it all compile? as modules that are only read, never run
        src = "return function(...)\n" + t + "\nend"
        print(n.split(".")[-1], s.lua(f'local m = Instance.new("ModuleScript") m.Source = {lit(src)} m.Parent = game.ServerStorage local ok, e = pcall(require, m) m:Destroy() return tostring(ok) .. " " .. (if ok then "" else tostring(e))'))
    if not install: s.close(); sys.exit("tried, nothing changed")
    d = f"backup/walls_{place}_before_across"; os.makedirs(d, exist_ok=True)
    s.lua('game:GetService("ChangeHistoryService"):SetWaypoint("Before guns across at walls") return 1')
    for path, t in new.items():
        f = f"{d}/{path.split('.')[-1]}.luau"
        if not os.path.exists(f): open(f, "w", encoding="utf-8", newline="").write(old[path])
        print(path.split(".")[-1], s.lua(f'''local SE, was, now = game:GetService("ScriptEditorService"), {lit(old[path])}, {lit(t)}
local done = "changed by somebody else: left alone"
SE:UpdateSourceAsync({path}, function(source) if source ~= was then return nil end done = "in" return now end) return done'''))
        if get(path) != t: print("   NOT AS WRITTEN")
    s.lua('game:GetService("ChangeHistoryService"):SetWaypoint("Guns across at walls") return 1'); s.close()
