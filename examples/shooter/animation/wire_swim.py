# Puts the approved swimming (2026-12-26) into the game: MovementAnimations, SaltlineKit, SaltlineClient, SaltlineServer.
# Works on live/<name>.before_swim.luau (the live script as pulled), writes live/<name>.luau. "python wire_swim.py install" puts them in,
# only if the scripts in the place are still what was pulled.
import os, sys, base64
def rd(p): return open(p, encoding="utf-8", newline="").read()
def make(name, pairs):
    s = rd(f"live/{name}.before_swim.luau"); crlf = "\r\n" in s; s = s.replace("\r\n", "\n")
    for a, b in pairs:
        assert s.count(a) == 1, (name, s.count(a), a[:90]); s = s.replace(a, b)
    s = s.replace("\n", "\r\n") if crlf else s
    open(f"live/{name}.luau", "w", encoding="utf-8", newline="").write(s)

make("MovementAnimations", [
('Prone: string, Crawl: string,\n', 'Prone: string, Crawl: string, Tread: string, Swim: string,\n'),
('"Slide", "Prone", "Crawl" } do new[part] = name .. part end', '"Slide", "Prone", "Crawl", "Tread", "Swim" } do new[part] = name .. part end'),
('SETS.Sword.Prone, SETS.Sword.Crawl = "BreakwaterProne", "BreakwaterCrawl"\n', 'SETS.Sword.Prone, SETS.Sword.Crawl, SETS.Sword.Tread, SETS.Sword.Swim = "BreakwaterProne", "BreakwaterCrawl", "BreakwaterTread", "BreakwaterSwim"\n'),
('	"BreakwaterGuard" }\n', '	"BreakwaterGuard",\n	"HandsTread", "HandsSwim", "PistolTread", "PistolSwim", "TreadLegs" } -- in the water; TreadLegs: only the legs, while the hands aim or guard\n'),
('set.DiveRoll, set.Prone, set.Crawl }', 'set.DiveRoll, set.Prone, set.Crawl, set.Tread, set.Swim }'),
('local lower = 0\nlocal function setStance', '''local lower = 0
local afloat = false -- swimming, or keeping still in the water
-- Moving any part of a weapon (the shaft in the fist, a slide, a magazine) makes the engine think he left the water: he "gets up", falls and
-- swims again, a tenth of a second each time. In deep water getting up is switched off, elsewhere he counts as swimming for a moment longer
local water = { look = 0, deep = false, swam = -1 }
local function stayAfloat(state: Enum.HumanoidStateType, now: number): Enum.HumanoidStateType
	local swims, deep = state == Enum.HumanoidStateType.Swimming, water.deep
	if not swims then
		deep = false
	elseif now >= water.look then
		water.look = now + 0.1
		local cell = root.Position // 4 * 4
		local kind, full = workspace.Terrain:ReadVoxels(Region3.new(cell, cell + Vector3.one * 4), 4)
		deep = kind[1][1][1] == Enum.Material.Water and full[1][1][1] > 0.4
	end
	if deep ~= water.deep then
		water.deep = deep
		humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, not deep)
	end
	if swims then
		water.swam = now
	elseif state == Enum.HumanoidStateType.Jumping then
		water.swam = -1
	elseif now - water.swam < 0.2 and humanoid.FloorMaterial == Enum.Material.Air and humanoid.Health > 0 then
		return Enum.HumanoidStateType.Swimming
	end
	return state
end
local function setStance'''),
('local function step(dt: number)\n	local state = humanoid:GetState()\n', 'local function step(dt: number)\n	local state = stayAfloat(humanoid:GetState(), os.clock())\n'),
('		grip = (grip or FORWARD):Lerp(lain[1].Turn * FORWARD, 1 - math.exp(-12 * dt))\n', '		local there = lain[1].Turn * FORWARD\n		grip = (grip or FORWARD):Lerp(there, 1 - math.exp(-12 * dt))\n		if (grip :: CFrame):FuzzyEq(there, 0.004) then grip = there end -- there: it stops being moved\n'),
('		grip = if grip then grip:Lerp(CLAW, 1 - math.exp(-25 * dt)) else CLAW\n', '		grip = if grip and not grip:FuzzyEq(CLAW, 0.004) then grip:Lerp(CLAW, 1 - math.exp(-25 * dt)) else CLAW\n'),
('	character:SetAttribute("BladePosed", nil)\n', '	character:SetAttribute("BladePosed", nil)\n	humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, true)\n'),
# the shaft runs through the fist in the water as it does lying down: the hold is the same one
('	local lain = not name and stance == "Prone" and set and spins[set.Prone]\n	if lain then -- lying down a long shaft', '	local lain = not name and (stance == "Prone" or afloat and not parry) and set and spins[set.Prone]\n	if lain then -- lying down and in the water a long shaft'),
('for _, set in SETS do table.insert(CRAWLS, set.Crawl) end\n', '''for _, set in SETS do table.insert(CRAWLS, set.Crawl) end
local SWIMS = { "HandsSwim", "PistolSwim" }
for _, set in SETS do table.insert(SWIMS, set.Swim) end
local swimSpeed = clips.HandsSwim:GetAttribute("AuthoredSpeed") * scale
local strokes = 0 -- one phase for every way to swim, so another weapon goes on in the middle of the stroke
'''),
('	local special = not ground and state ~= Enum.HumanoidStateType.Jumping and state ~= Enum.HumanoidStateType.Freefall\n', '''	local special = not ground and state ~= Enum.HumanoidStateType.Jumping and state ~= Enum.HumanoidStateType.Freefall
	afloat = state == Enum.HumanoidStateType.Swimming
	local able = not special or afloat -- the hands can aim, fire, guard and strike
	local going = afloat and wish.Magnitude > 0.1 and v.Magnitude > 0.75 -- also straight up and down
	if afloat and action then finish(0.2) end -- a dive or a slide ends at the surface, and he swims on
'''),
('	airTime = if ground then 0 else airTime + dt\n', '	airTime = if ground or state == Enum.HumanoidStateType.Swimming then 0 else airTime + dt -- out of the water is no landing\n'),
('	-- gun pose; swimming, climbing and sitting are left to the default Animate script\n', '	-- gun pose; climbing and sitting are left to the default Animate script\n'),
('	local gun, aim = armed and not special and not prone, if aiming then 1 else 0\n	GunAim.raised = aiming and not special and not reloadingGun\n', '	local gun, aim = armed and (not special or afloat and aiming) and not prone, if aiming then 1 else 0\n	GunAim.raised = aiming and able and not reloadingGun\n'),
('	local guarding = blade and held and not special and not prone', '	local guarding = blade and held and able and not prone'),
('	stepPistol(tool, if prone then raise else up, free and not special, firing or held or GunAim.want or reloadingGun ~= nil or throwing ~= nil)\n', '''	stepPistol(tool, if prone then raise else up, free and able, firing or held or GunAim.want or reloadingGun ~= nil or throwing ~= nil or going)
	-- in the water: flat on it while he swims, upright with the legs treading while the hands do something else. Every weapon in its lying hold
	local working = aiming or guarding or slash ~= nil or parry ~= nil or throwing ~= nil or reloadingGun ~= nil or drawing ~= nil and drawing.IsPlaying
	local swims, posed = going and not working, aiming or guarding -- posed: a whole pose of its own above the legs
	local pull = math.clamp(v.Magnitude / swimSpeed, 0.5, 1.8)
	strokes = (strokes + dt * pull / math.max(tracks.HandsSwim.Length, 0.1)) % 1
	local sidearm = armed and own ~= nil and own.Hold == PISTOL
	blend("HandsTread", if afloat and not swims and not blade and not sidearm and not posed then 1 else 0, 0.25)
	blend("HandsSwim", if swims and not blade and not sidearm then 1 else 0, 0.25, strokes)
	blend("PistolTread", if afloat and not swims and sidearm and not posed then 1 else 0, 0.25)
	blend("PistolSwim", if swims and sidearm then 1 else 0, 0.25, strokes)
	blend("TreadLegs", if afloat and posed then 1 else 0, 0.2)
	for _, s in SETS do
		local on = s == set and afloat
		blend(s.Tread, if on and not swims and not posed then 1 else 0, 0.25)
		blend(s.Swim, if on and swims then 1 else 0, 0.25, strokes)
	end
	for _, name in SWIMS do
		if weights[name] and weights[name] > 0 and math.abs(tracks[name].Speed - pull) > 0.05 then tracks[name]:AdjustSpeed(pull) end
	end
'''),
('	elseif sprinting or (pacing and not tool) then\n		target = yawOf(wish)\n	end\n', '''	elseif sprinting or (pacing and not tool) then
		target = yawOf(wish)
	elseif swims and Vector2.new(wish.X, wish.Z).Magnitude > 0.2 then -- he swims the way he goes
		target = yawOf(wish)
	end
'''),
])
make("SaltlineKit", [
('-- Lying down, another player holds a long weapon further along its shaft. The clip he plays tells it;', '-- Lying down and in the water, another player holds a long weapon further along its shaft. The clip he plays tells it;'),
('(clip.Name:find("Prone$") or clip.Name:find("Crawl$")) and', '(clip.Name:find("Prone$") or clip.Name:find("Crawl$") or clip.Name:find("Tread$") or clip.Name:find("Swim$")) and'),
('''		l.held = l.held or track.Animation and lain[track.Animation.AnimationId]
	end
''', '''		l.held = l.held or track.Animation and lain[track.Animation.AnimationId]
	end
	local struck = swings[p] and swings[p].started
	if struck and l.at - struck < 0.7 then l.held = nil end -- a blow in the water: the hand is at the end of the shaft for it
'''),
])
make("SaltlineClient", [
('local function equip(index)\n	if not hum or hum.Health <= 0 then return end\n', '''-- In the water only a handgun or a melee weapon can be out. The server refuses shots of the others there
local function wet() return hum ~= nil and hum:GetState() == Enum.HumanoidStateType.Swimming end
local water = { told = 0, ashore = 0, away = false } -- away: the main weapon was put away by the water, and comes back on land
local function equip(index)
	if not hum or hum.Health <= 0 then return end
	if Config.Slots[index] == "Primary" and wet() then return false end
'''),
('	hum:EquipTool(t)\n	return true\nend\n', '''	hum:EquipTool(t)
	water.away = false
	return true
end
local function choose(index) -- a key or a slot pressed for this weapon
	if equip(index) or Config.Slots[index] ~= "Primary" or not wet() or not inSlot(index) then return end
	if inSlot(2) or inSlot(3) then water.away = true end -- wanted: it comes as soon as they are out
	if os.clock() - water.told < 2 then return end
	water.told = os.clock()
	callout.Text, callout.TextTransparency = "HANDGUN OR MELEE ONLY IN THE WATER", 0
	TweenService:Create(callout, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 1.4), { TextTransparency = 1 }):Play()
end
local function stepWater(dt)
	if not hum or hum.Health <= 0 or not char then return end
	if wet() then
		water.ashore = 0
		local t = char:FindFirstChildOfClass("Tool")
		local held = t and Config.Weapons[t.Name]
		if held and held.Slot == "Primary" then
			if not equip(2) and not equip(3) then hum:UnequipTools() end
			water.away = true
		end
	elseif water.away then
		water.ashore = if hum.FloorMaterial ~= Enum.Material.Air then water.ashore + dt else 0
		if water.ashore > 0.3 then
			water.away = false
			equip(1)
		end
	end
end
'''),
('	conns, tool, spec = {}, nil, nil\n	-- Travelling', '	conns, tool, spec = {}, nil, nil\n	water.away = false\n	-- Travelling'),
('if tool and weaponIndex == i then reload() else equip(i) end', 'if tool and weaponIndex == i then reload() else choose(i) end'),
('act("Weapon1").Pressed:Connect(function() equip(1) end)\nact("Weapon2").Pressed:Connect(function() equip(2) end)\nact("Weapon3").Pressed:Connect(function() equip(3) end)\n',
 'act("Weapon1").Pressed:Connect(function() choose(1) end)\nact("Weapon2").Pressed:Connect(function() choose(2) end)\nact("Weapon3").Pressed:Connect(function() choose(3) end)\n'),
('			local state = hum:GetState() -- swimming, climbing and sitting the hands don\'t aim (MovementAnimations): don\'t wait for them\n			GunAim.want, GunAim.loose = true, state == Enum.HumanoidStateType.Swimming or state == Enum.HumanoidStateType.Climbing',
 '			local state = hum:GetState() -- climbing and sitting the hands don\'t aim (MovementAnimations): don\'t wait for them\n			GunAim.want, GunAim.loose = true, state == Enum.HumanoidStateType.Climbing'),
('	-- With the blade out, holding aim raises a guard instead of zooming\n', '	stepWater(dt)\n	-- With the blade out, holding aim raises a guard instead of zooming\n'),
])
make("SaltlineServer", [
('	if spec.AimOnly and aimed ~= true then return end\n', '	if spec.AimOnly and aimed ~= true then return end\n	if spec.Slot == "Primary" and char.Humanoid:GetState() == Enum.HumanoidStateType.Swimming then return end -- in the water only a handgun or a melee weapon\n'),
])
if sys.argv[1:] != ["install"]: sys.exit("made")
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
OLD = {n: open(f"live/{n}.installed.luau", encoding="utf-8", newline="").read() for n in ("MovementAnimations", "SaltlineKit", "SaltlineClient", "SaltlineServer") if os.path.exists(f"live/{n}.installed.luau")}
PATHS = {"MovementAnimations": "game.StarterPlayer.StarterCharacterScripts.MovementAnimations", "SaltlineKit": "game.StarterPlayer.StarterPlayerScripts.SaltlineKit",
    "SaltlineClient": "game.StarterPlayer.StarterPlayerScripts.SaltlineClient", "SaltlineServer": "game.ServerScriptService.SaltlineServer"}
def h(t):
    x = 5381
    for c in t.encode(): x = (x*33 + c) % 4294967296
    return x
s = Studio(os.environ["STUDIO"])
print(s.lua("game.ServerStorage:SetAttribute('SwimDraft', nil) local f = game.ServerStorage:FindFirstChild('SwimDraft') if f then f:Destroy() end f = Instance.new('Folder') f.Name = 'SwimDraft' f.Parent = game.ServerStorage return 'draft'", "Edit", 20))
for n in PATHS:      # in pieces: a call holds only so much
    b = base64.b64encode(rd(f"live/{n}.luau").encode()).decode()
    for i in range(0, len(b), 30000):
        r = s.lua(f"local v = Instance.new('StringValue') v.Name = '{n}_{i//30000:03d}' v.Value = '{b[i:i+30000]}' v.Parent = game.ServerStorage.SwimDraft return 'ok'", "Edit", 20); assert r.strip() == "ok", r
want = ", ".join(f"{n} = {{ {PATHS[n]}, {h(OLD.get(n) or rd(f'live/{n}.before_swim.luau'))}, {h(rd(f'live/{n}.luau'))} }}" for n in PATHS)
print(s.lua('''assert(game.PlaceId == 1000001)
local E, CHS = game:GetService("EncodingService"), game:GetService("ChangeHistoryService")
local function hash(t) local x = 5381 for i = 1, #t do x = (x*33 + t:byte(i)) % 4294967296 end return x end
local draft, new, out = game.ServerStorage.SwimDraft, {}, {}
local ALL = { ''' + want + ''' }
for n, w in ALL do
	if hash(w[1].Source) == w[3] then table.insert(out, n .. " already in") continue end
	if hash(w[1].Source) ~= w[2] then draft:Destroy() return n .. " was changed by somebody else: nothing put in" end
	local parts = {} for _, v in draft:GetChildren() do if v.Name:match("^(.*)_%d+$") == n then table.insert(parts, v) end end
	table.sort(parts, function(a, b) return a.Name < b.Name end)
	local t = "" for _, v in parts do t ..= v.Value end
	new[n] = buffer.tostring(E:Base64Decode(buffer.fromstring(t)))
	assert(hash(new[n]) == w[3], n .. " arrived broken")
end
draft:Destroy()
CHS:SetWaypoint("Before swimming")
for n, t in new do ALL[n][1].Source = t end
CHS:SetWaypoint("Swimming")
for n, w in ALL do table.insert(out, n .. (if hash(w[1].Source) == w[3] then " in" else " WRONG")) end
return table.concat(out, ", ")''', "Edit", 40)); s.close()
for n in PATHS: open(f"live/{n}.installed.luau", "w", encoding="utf-8", newline="").write(rd(f"live/{n}.luau"))
