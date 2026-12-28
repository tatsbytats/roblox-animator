# python wire_aid.py DIR  : puts the healing clips into a place's own scripts. Reads DIR/{MovementAnimations,SaltlineGear,SaltlineBots}.luau,
# writes DIR/new/. The same edits go into every place, on top of whatever that place has.
import sys, os
EDITS = {}
def edit(name, pairs): EDITS[name] = pairs
def wire(name, s):
    """the text with the edits; None if they are all in already"""
    s = s.replace("\r\n", "\n"); n = 0
    for a, b in EDITS[name]:
        if s.count(b) == 1 and (a in b or a not in s): continue   # already in
        assert s.count(a) == 1, (name, s.count(a), a[:90]); s = s.replace(a, b); n += 1
    return s if n else None
edit("MovementAnimations",[
('--   Throwing (read here)    "Aim" while','--   HandsFull (read here, set by SaltlineAidShow)  the weapon is out of the hands while a bandage or the medkit is used\n--   Throwing (read here)    "Aim" while'),
('"HandsTread", "HandsSwim", "PistolTread", "PistolSwim", "TreadLegs" }','"Bandage", "BandageProne", "Medkit", "MedkitProne", -- first aid, see stepAid\n\t"HandsTread", "HandsSwim", "PistolTread", "PistolSwim", "TreadLegs" }'),
('---------------------------------------------------------------- handguns and shotguns: drawing and firing\n','''---------------------------------------------------------------- first aid
-- Arms and chest only, like a reload. The server sets "Healing" on the player for as long as it takes, and SaltlineAidShow draws what the hands
-- hold and puts the weapon away. may: nothing else needs the hands; if something does, this goes on afterwards where it would be by now.
local aid = { done = nil :: number?, from = 0, name = nil :: string?, drawn = false } -- drawn: it is over, and the gun has to come up again
local function stepAid(may: boolean): boolean
	local me = Players.LocalPlayer
	local done, with = me:GetAttribute("Healing"), me:GetAttribute("HealingWith") or ""
	local now = os.clock()
	if done ~= aid.done then
		aid.drawn = done == nil and aid.name ~= nil
		aid.done, aid.from = done, now
	end
	local spec = done and Config.Aid[with]
	local wanted = if spec and may then with .. (if stance == "Prone" then "Prone" else "") else nil
	if wanted ~= aid.name then
		if aid.name then tracks[aid.name]:Stop(if wanted then 0.25 else 0.15) end
		if wanted then tracks[wanted]:Play(if aid.name then 0.25 else 0.12) end
		aid.name = wanted
		if wanted and spec and tracks[wanted].Length > 0 then
			local track = tracks[wanted]
			track:AdjustSpeed(track.Length / spec.Time)
			track.TimePosition = math.min((now - aid.from) * track.Length / spec.Time, track.Length - 0.05)
		end
	elseif wanted and tracks[wanted].Length > 0 and tracks[wanted].TimePosition > tracks[wanted].Length - 0.05 and tracks[wanted].Speed ~= 0 then
		tracks[wanted]:AdjustSpeed(0) -- the last pose stays until the server says that it is over
	end
	return wanted ~= nil
end

---------------------------------------------------------------- handguns and shotguns: drawing and firing
'''),
('\tif gun ~= pistolTool then\n','\tlocal again = aid.drawn and gun ~= nil -- from the holster or the sling once more after a bandage\n\taid.drawn = false\n\tif gun ~= pistolTool or again then\n'),
('\t\t\ttracks[kit.Draw]:Play(0)\n','\t\t\ttracks[kit.Draw]:Play(if again then 0.1 else 0)\n'),
('\tlocal aiming = armed and free and (held or now < aimUntil)\n','''	-- a bandage or the medkit: not while the hands shoot, strike, guard, throw, reload or roll
	local heals = stepAid(free and able and not action and not (armed and (now < aimUntil or tool:GetAttribute("Reloading"))) and not (blade and (firing or held)) and not slash and not parry)
	local aiming = armed and free and (held and not heals or now < aimUntil)
'''),
('\tlocal sprinting = moving and ground and not stance and not throwing and','\tlocal sprinting = moving and ground and not stance and not throwing and not heals and'),
('\tlocal calm = still and set ~= nil and not guarding and','\tlocal calm = still and set ~= nil and not heals and not guarding and'),
('or reloadingGun ~= nil or throwing ~= nil or going)','or reloadingGun ~= nil or throwing ~= nil or heals or going)'),
('\tlocal working = aiming or guarding or','\tlocal working = aiming or heals or guarding or'),
('\t\tif kit then GunParts.fitHand(model','\t\tif kit and not model:GetAttribute("HandsFull") then GunParts.fitHand(model'),
('\tstepThrow()\n\tstopSlash(0.1)\n','\tstepThrow()\n\tstepAid(false)\n\tstopSlash(0.1)\n'),
])
edit("SaltlineGear",[
('\t\tworn.refresh(tool and tool.Name)\n','\t\tworn.refresh(not character:GetAttribute("HandsFull") and tool and tool.Name) -- with a bandage in the hands (SaltlineAidShow) it hangs on the body\n'),
('\t\tlinks = { new.ChildAdded:Connect(changed), new.ChildRemoved:Connect(changed) }','\t\tlinks = { new.ChildAdded:Connect(changed), new.ChildRemoved:Connect(changed), new:GetAttributeChangedSignal("HandsFull"):Connect(refresh) }'),
])
edit("SaltlineBots",[
('local CLIPS = { "GunIdle",','local CLIPS = { "Bandage", "GunIdle",'),
('\t-- The reload takes as long as the gun\'s does\n','''	-- A bandage: arms and chest only, over whatever the legs do. What the hands hold is drawn on each screen (SaltlineAidShow)
	local heals = b.model:GetAttribute("Healing") ~= nil and not b.reloading
	if heals ~= (b.heals or false) then
		b.heals = heals
		if heals then b.tracks.Bandage:Play(0.12) else b.tracks.Bandage:Stop(0.15) end
	end

	-- The reload takes as long as the gun's does
'''),
])

if __name__ == "__main__":
    D = sys.argv[1]; os.makedirs(D + "/new", exist_ok=True)
    for name in EDITS:
        t = wire(name, open(f"{D}/{name}.luau", encoding="utf-8", newline="").read())
        if t: open(f"{D}/new/{name}.luau", "w", encoding="utf-8", newline="").write(t); print(name, "ok", len(t))
