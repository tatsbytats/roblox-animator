# Long guns and walls (2026-12-28): puts ReplicatedStorage.Saltline.GunWall (gun_wall.luau) into the open place and connects it: MovementAnimations (the
# lowered hold), SaltlineClient (no shot while it is down), SaltlineServer (no shot through a wall, hits where the body is seen).
# python wire_walls.py [install] PLACE_ID      (env STUDIO)      without install: only tries it, changes nothing
# The clips first: <Family>Low, LowWalk, LowCrouch have to be in MovementClips with their ids, or MovementAnimations waits for them forever.
# Each edit has to fit exactly once, otherwise nothing is changed. A script that has them already is left alone. The scripts as they were go to backup/walls_PLACE_ID/.
import os, sys, json, hashlib
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
EDITS = {
"game.StarterPlayer.StarterCharacterScripts.MovementAnimations": [
('local GunAim = require(ReplicatedStorage.Saltline:WaitForChild("GunAim"))\n',
 'local GunAim = require(ReplicatedStorage.Saltline:WaitForChild("GunAim"))\nlocal GunWall = require(ReplicatedStorage.Saltline:WaitForChild("GunWall"))\n'),
('table.insert(NAMES, "LmgDraw")\n', '''table.insert(NAMES, "LmgDraw")
-- With a wall in the way a long gun comes down across the body (GunWall)
for family, map in { Shotgun = SHOTGUN, Sniper = SNIPER, Rifle = RIFLE, Smg = SMG, Lmg = LMG } do
	for _, name in { "Low", "LowWalk", "LowCrouch" } do
		map["Gun" .. name] = family .. name
		table.insert(NAMES, family .. name)
	end
end
'''),
('"RifleWalk", "SmgWalk", "LmgWalk" } --', '"RifleWalk", "SmgWalk", "LmgWalk",\n	"ShotgunLowWalk", "SniperLowWalk", "RifleLowWalk", "SmgLowWalk", "LmgLowWalk" } --'),
('	local aiming = armed and free and (held and not heals or now < aimUntil)\n', '''	local aiming = armed and free and (held and not heals or now < aimUntil)
	-- no room for the barrel: the gun stays down, whatever it is wanted for
	local how = if stance == "Prone" then "Prone" elseif aiming then "Aim" elseif stance == "Crouch" then "Crouch" elseif moving and ground then "Walk" else "Idle"
	local reloads = armed and tool:GetAttribute("Reloading") == true
	GunWall.side = if not (armed and free and able and not heals and not action) then nil elseif stance == "Prone" then (if reloads then "ProneReload" elseif moving then "Crawl" else "Prone") elseif reloads then "Reload" else nil
	local place = if turnedAlong then CFrame.new(root.Position) * CFrame.Angles(0, yawOf(look), 0) else root.CFrame
	if GunWall.check(root, place, if armed and free and able and not heals then tool else nil, how, if gunSlide then Config.SlideFire.Low else lower, look) then aiming = false end
'''),
('''	hold("GunIdle", if gun and stance ~= "Crouch" and not pacing then 1 - aim else 0, math.max(0.18, slow))
	hold("GunWalk", if gun and pacing then 1 - aim else 0, 0.18, phase)
''', '''	GunWall.low = if not (GunWall.down and gun and (gunSlide or not action) and own and own.Hold ~= PISTOL) then nil elseif gunSlide or stance == "Crouch" then "LowCrouch" elseif pacing or sprinting then "LowWalk" else "Low"
	local ready = if GunWall.low then 0 else 1 - aim
	GunWall.rest = gun and not GunWall.low and not action and not aiming and stance ~= "Crouch" and not sprinting and not reloads
	hold("GunIdle", if gun and stance ~= "Crouch" and not pacing then ready else 0, math.max(0.18, slow))
	hold("GunWalk", if gun and pacing then ready else 0, 0.18, phase)
	hold("GunLow", if GunWall.low == "Low" then 1 else 0, math.max(0.18, slow))
	hold("GunLowWalk", if GunWall.low == "LowWalk" then 1 else 0, 0.18, phase)
	hold("GunLowCrouch", if GunWall.low == "LowCrouch" then 1 else 0, math.max(0.18, slow))
'''),
('	hold("GunCrouch", if gun and stance == "Crouch" then 1 - aim else 0, math.max(0.18, slow))\n', '	hold("GunCrouch", if gun and stance == "Crouch" then ready else 0, math.max(0.18, slow))\n'),
('splitSlide(gunSlide and (aiming or reloadingGun ~= nil) or', 'splitSlide(gunSlide and (aiming or reloadingGun ~= nil or GunWall.down) or'),
('	local walking = moving and ground and not sprinting and not prone\n', '	local runs = sprinting and not GunWall.low -- right in front of a wall a run is only in the legs\n	local walking = moving and ground and not runs and not prone\n'),
('blend(name, if sprinting and name == runClip then 1 else 0', 'blend(name, if runs and name == runClip then 1 else 0'),
('	face(target, yawOf(look), dt)\nend\n', '''	local along, quick = GunWall.along(root, tool, target or yawOf(look), turn or yawOf(look)) -- lying down or reloading at a wall: along it
	turnedAlong = along ~= nil
	face(along or target, yawOf(look), dt, quick)
end
'''),
('local function face(target: number?, cameraYaw: number, dt: number)\n', 'local turnedAlong = false -- it faces along a wall now (GunWall)\nlocal function face(target: number?, cameraYaw: number, dt: number, quick: number?)\n'),
('	now += gap * (1 - math.exp(-20 * dt))\n', '	now += gap * (1 - math.exp(-(quick or 20) * dt))\n'),
('	if drawing and drawing.IsPlaying and (busy or not free or stance == "Prone") then drawing:Stop(0.1) end\n', '''	if drawing and drawing.IsPlaying and (busy or not free or stance == "Prone") then drawing:Stop(0.1) end
	if drawing and drawing.IsPlaying and GunWall.down and drawing.TimePosition > drawing.Length * 0.45 then drawing:Stop(0.2) end -- a draw ends with the gun held out
'''),
('''	fitHips()
	GunAim.step(character, root, dt) -- last: it goes by where all of that has put the gun
	GunAim.others(dt)
''', '''	GunWall.off()
	fitHips()
	GunWall.on(dt) -- a step back from a wall for everybody with a long gun
	GunAim.step(character, root, dt) -- it goes by where all of that has put the gun
	GunAim.others(dt)
	GunWall.chest()
'''),
('table.insert(connections, RunService.PreSimulation:Connect(function(dt)\n', '''-- Lying down, the chest and the hips touch the ground. They collide, so the physics pushed the whole body along it: 0.2 studs a second lying still, 1.2
-- while aiming, more on a slope. So then they don't collide, and a box above the ground keeps chest and head out of walls instead. Only here: this
-- screen moves the body
local hull: Part? = nil
local hullWeld: Weld? = nil
local hullOut = 0 -- 0 to 1: how far it has come out in front
local function stepHull(dt)
	local lies = stance == "Prone" or hull ~= nil and lower > 1.2 -- until the chest is up again
	if not lies and not hull then return end
	for _, name in { "UpperTorso", "LowerTorso" } do
		local part = character:FindFirstChild(name)
		if part and part:IsA("BasePart") and part.CanCollide == lies then part.CanCollide = not lies end
	end
	if not lies then
		if hull then hull:Destroy() end
		hull, hullWeld, hullOut = nil, nil, 0
		return
	end
	if not hull then
		local box, weld = Instance.new("Part"), Instance.new("Weld")
		box.Name, box.Size, box.Transparency, box.Massless = "LyingHull", Vector3.new(1.5, 0.6, 2.2), 1, true
		box.CanQuery, box.CanTouch, box.CastShadow = false, false, false
		box.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0, 100, 1)
		weld.Part0, weld.Part1, weld.C0 = root, box, CFrame.new(0, -1.25, 0.6)
		box.CFrame = root.CFrame * weld.C0
		weld.Parent, box.Parent = box, character
		hull, hullWeld = box, weld
	end
	if hullOut < 1 and hullWeld then
		hullOut = math.min(hullOut + dt / 0.3, 1)
		hullWeld.C0 = CFrame.new(0, -1.25, 0.6 - 1.55 * hullOut)
	end
end
table.insert(connections, RunService.PreSimulation:Connect(function(dt)
	stepHull(dt)
'''),
('	GunAim.raised = false\n	finish(0)\n', '	GunAim.raised = false\n	GunWall.down, GunWall.shut, GunWall.low, GunWall.side, GunWall.rest = false, false, nil, nil, false\n	finish(0)\n'),
('	character:SetAttribute("Lower", nil)\n	for name in weights do', '	character:SetAttribute("Lower", nil)\n	lower = 0\n	stepHull(0) -- whoever dies lying down collides again\n	for name in weights do'),
],
"game.StarterPlayer.StarterPlayerScripts.SaltlineClient": [
('local MuzzleFX = require(root:WaitForChild("MuzzleFX"))\n', 'local MuzzleFX, GunWall = require(root:WaitForChild("MuzzleFX")), require(root:WaitForChild("GunWall"))\n'),
('	local scoped = aiming and spec ~= nil and spec.Scope ~= nil and tool.Parent == char and not tool:GetAttribute("Reloading")\n',
 '	local scoped = aiming and spec ~= nil and spec.Scope ~= nil and tool.Parent == char and not tool:GetAttribute("Reloading") and not GunWall.down\n'),
('		local able = wants and not blind and not guarding and not tool:GetAttribute("Reloading")\n',
 '		local able = wants and not blind and not guarding and not tool:GetAttribute("Reloading") and (blade or not GunWall.shut) -- GunWall: a wall in the way of the barrel\n'),
('	if aiming and spec and now > nextAim and Config.fighting() then\n', '	if aiming and spec and not GunWall.down and now > nextAim and Config.fighting() then\n'),
('function on.Threat(id, muzzle, target, fan, track)\n', '''function on.Refused(t, left) -- the server didn't let a shot go off: the round is still in the gun
	if t == tool then ammo = left end
end
function on.Threat(id, muzzle, target, fan, track)
'''),
],
"game.ServerScriptService.SaltlineServer": [
('local Bullets = require(script.Parent:WaitForChild("SaltlineBullets"))\n', 'local Bullets, GunWall = require(script.Parent:WaitForChild("SaltlineBullets")), require(root:WaitForChild("GunWall"))\n'),
('			local pos = positionAt(p, hrp, when)\n			local head = char:FindFirstChild("Head")\n',
 '			local pos = positionAt(p, hrp, when) + (if p:IsA("Player") then GunWall.moved(char, hrp) else Vector3.zero) -- right at a wall the body is seen a step back\n			local head = char:FindFirstChild("Head")\n'),
('	if st.reloading or ammo <= 0 or now + 0.06 < st.next then return end\n', '''	if st.reloading or ammo <= 0 or now + 0.06 < st.next then return end
	-- No room for the barrel: a wall between the shoulder and the end of a long gun. Their own screen lowers the gun there and doesn't shoot
	if GunWall.blocked(hrp, tool, origin, player:GetNetworkPing() + 0.05) then
		Effect:FireClient(player, "Refused", tool, ammo)
		return
	end
'''),
],
}
if __name__ == "__main__":
    install, place = "install" in sys.argv, [a for a in sys.argv[1:] if a.isdigit()][0]
    s = Studio(os.environ["STUDIO"]); s.need_edit()
    assert s.lua("return game.PlaceId") == place, "another place is open"
    get = lambda p: s.lua(f'return game:GetService("ScriptEditorService"):GetEditorSource({p})')
    new, old = {}, {}
    for path, edits in EDITS.items():
        t = old[path] = get(path)
        if "GunWall" in t: print(path.split(".")[-1], "has it already"); continue
        for a, b in edits:
            assert t.count(a) == 1, (path, t.count(a), a[:90])
            t = t.replace(a, b)
        new[path] = t
    module = open("gun_wall.luau", encoding="utf-8").read().replace("\r\n", "\n")
    # does it all compile? as modules that are only read, never run
    code = 'local h = game:GetService("HttpService") local o = {} '
    lit = lambda t: "[=======[\n" + t + "]=======]"
    for n, t in list(new.items()) + [("GunWall", None)]:
        src = ("return function(...)\n" + t + "\nend") if t else "return function(...)\n" + module + "\nend"
        print(n.split(".")[-1], s.lua(f'local m = Instance.new("ModuleScript") m.Source = {lit(src)} m.Parent = game.ServerStorage local ok, e = pcall(require, m) m:Destroy() return tostring(ok) .. " " .. (if ok then "" else tostring(e))'))
    if not install: s.close(); sys.exit("tried, nothing changed")
    d = f"backup/walls_{place}"; os.makedirs(d, exist_ok=True)
    for path in new:
        f = f"{d}/{path.split('.')[-1]}.luau"
        if not os.path.exists(f): open(f, "w", encoding="utf-8", newline="").write(old[path])
    print(s.lua(f'''local home = game.ReplicatedStorage.Saltline
game:GetService("ChangeHistoryService"):SetWaypoint("Before long guns and walls")
local m = home:FindFirstChild("GunWall") or Instance.new("ModuleScript")
m.Name, m.Source, m.Parent = "GunWall", {lit(module)}, home return "GunWall in"'''))
    for path, t in new.items():      # read once more right before writing: somebody else may be typing in it
        print(path.split(".")[-1], s.lua(f'''local SE, was, now = game:GetService("ScriptEditorService"), {lit(old[path])}, {lit(t)}
local done = "changed by somebody else: left alone"
SE:UpdateSourceAsync({path}, function(source) if source ~= was then return nil end done = "in" return now end) return done'''))
        if get(path) != t: print("   NOT AS WRITTEN")
    s.lua('game:GetService("ChangeHistoryService"):SetWaypoint("Long guns and walls") return 1'); s.close()
