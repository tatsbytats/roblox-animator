# The 14 short melee draws (approved 2026-12-26) in a place's own scripts, on top of whatever that place has. Run after wire_aid (install_aid.py).
from wire_aid import EDITS as _AID
EDITS = {}
def wire(name, s):
    """the text with the edits; None if they are all in already"""
    s = s.replace("\r\n", "\n"); n = 0
    for a, b in EDITS[name]:
        if s.count(b) == 1 and (a in b or a not in s): continue   # already in
        assert s.count(a) == 1, (name, s.count(a), a[:110]); s = s.replace(a, b); n += 1
    return s if n else None
EDITS["MovementAnimations"] = [
('local drawnTool: Tool? = nil\n', 'local drawnTool: Tool? = nil\nlocal redraw = false -- the hands were busy with a bandage: the weapon in them is drawn once more\n'),
('''	if tool ~= drawnTool then
		drawnTool, calmSince = tool, now
''', '''	if tool ~= drawnTool or redraw then
		local again = redraw
		drawnTool, calmSince, redraw = tool, now, false
'''),
('''			extra = draw
			tracks[draw]:Play(0)
''', '''			extra = draw
			tracks[draw]:Play(if again then 0.1 else 0)
'''),
('		aid.drawn = done == nil and aid.name ~= nil\n', '		aid.drawn = done == nil and aid.name ~= nil\n		redraw = aid.drawn\n'),
]
EDITS["SaltlineSounds"] = [
('CombatKnife = { { 0.1, "DrawKnife" } }', 'CombatKnife = { { 0.08, "DrawKnife" }, { 0.2, "Whirl", 0.7 }, { 0.66, "Flip", 1, 0.85 } }'), # off the leg, up in the air, caught
('Kukri = { { 0.25, "DrawKnife", 1, 0.9 } }', 'Kukri = { { 0.06, "DrawKnife", 1, 0.9 } }'),
('Machete = { { 0.25, "DrawKnife", 1.1, 0.82 } }', 'Machete = { { 0.06, "DrawKnife", 1.1, 0.82 } }'),
('Katana = { { 0.6, "DrawKatana" } }', 'Katana = { { 0.12, "DrawKatana" } }'),
('Karambit = { { 0.12, "DrawKnife", 0.9, 1.15 }, { 0.2, "Whirl" } }', 'Karambit = { { 0.06, "DrawKnife", 0.9, 1.15 }, { 0.1, "Whirl" } }'),
('ButterflyKnife = { { 0.17, "Flip" }, { 0.3, "Flip" }, { 0.45, "Flip", 1.2 } }', 'ButterflyKnife = { { 0.22, "Flip" }, { 0.4, "Flip" }, { 0.6, "Flip" }, { 0.68, "Flip", 1.2 } }'),
('Breakwater = { { 0.33, "PlasmaDraw" } }', 'Breakwater = { { 0.08, "PlasmaDraw" } }'),
('BaseballBat = { { 0.3, "DrawBlunt", 1, 0.9 } }', 'BaseballBat = { { 0.1, "DrawBlunt", 1, 0.9 } }'),
('PoliceBaton = { { 0.33, "BatonOpen" }, { 0.45, "Whirl", 0.5 } }', 'PoliceBaton = { { 0.12, "BatonOpen" } }'),
('Crowbar = { { 0.3, "DrawBlunt", 1, 1.1 } }', 'Crowbar = { { 0.06, "DrawBlunt", 1, 1.1 } }'),
('FoldingShovel = { { 0.3, "DrawBlunt" } }', 'FoldingShovel = { { 0.08, "DrawBlunt" } }'),
('FireAxe = { { 0.4, "DrawHammer", 0.9, 1.1 } }', 'FireAxe = { { 0.12, "DrawHammer", 0.9, 1.1 } }'),
('Tomahawk = { { 0.35, "DrawBlunt", 0.9, 1.15 }, { 1.07, "SwingLight", 0.5 } }', 'Tomahawk = { { 0.06, "DrawBlunt", 0.9, 1.15 }, { 0.17, "SwingLight", 0.5 } }'),
('Sledgehammer = { { 0.35, "DrawHammer", 1.1, 0.92 } }', 'Sledgehammer = { { 0.14, "DrawHammer", 1.1, 0.92 } }'),
]
EDITS["SaltlineKit"] = [
('local function poseBlades(dt)\n', '''-- Another player's draw: a knife that is thrown up or turned in the fingers does it on your screen too. The clip he plays tells how;
-- your own is moved by MovementAnimations (BladeGrip)
local RING, FLAT = 0.6, CFrame.Angles(-math.pi / 2, 0, 0) -- the middle of the ring over the grip; the butterfly knife is modelled standing up
local TOSSED = { CombatKnife = true, Karambit = true, ButterflyKnife = true, Tomahawk = true }
local tosses = nil -- [animation id] = { { Time, Turn, A, B }, ... }
local tossing = setmetatable({}, { __mode = "k" }) -- [tool] = { at, track, keys, hinges }
local function hinge(t, name, turn)
	local w = t.hinges[name]
	if w then w[1].C0 = w[2] * turn end
end
local function tossed(p, tool)
	if not TOSSED[tool.Name] then return nil end
	local now, t = os.clock(), tossing[tool]
	if not t then
		t = { at = 0, hinges = {} }
		tossing[tool] = t
		for _, d in tool.Name == "ButterflyKnife" and tool:GetDescendants() or {} do
			if d:IsA("Weld") and (d.Name == "HandleA" or d.Name == "HandleB") then t.hinges[d.Name] = { d, d.C0 } end
		end
	end
	if t.track and not t.track.IsPlaying then
		t.track = nil
		hinge(t, "HandleA", CFrame.identity) hinge(t, "HandleB", CFrame.identity)
	end
	if not t.track then
		if now - t.at < 0.08 then return nil end
		t.at = now
		if not tosses then
			tosses = {}
			for _, clip in RS.MovementClips:GetChildren() do
				local id, keys = clip.Name:find("Draw$") and clip:GetAttribute("AssetId"), {}
				for _, key in id and clip:GetKeyframes() or {} do
					local turn = key:FindFirstChild("Handle", true)
					local a, b = turn and turn:FindFirstChild("HandleA"), turn and turn:FindFirstChild("HandleB")
					if turn then table.insert(keys, { Time = key.Time, Turn = turn.CFrame, A = a and a.CFrame or CFrame.identity, B = b and b.CFrame or CFrame.identity }) end
				end
				if #keys > 1 then
					table.sort(keys, function(x, y) return x.Time < y.Time end)
					tosses[id] = keys
				end
			end
		end
		local hum = p.Character:FindFirstChildOfClass("Humanoid")
		local animator = hum and hum:FindFirstChildOfClass("Animator")
		for _, track in animator and animator:GetPlayingAnimationTracks() or {} do
			local keys = track.Animation and tosses[track.Animation.AnimationId]
			if keys then t.track, t.keys = track, keys end
		end
		if not t.track then return nil end
	end
	local at, keys, i = t.track.TimePosition, t.keys, 2
	while i < #keys and keys[i].Time < at do i += 1 end
	local a, b = keys[i - 1], keys[i]
	local k = math.clamp((at - a.Time) / (b.Time - a.Time), 0, 1)
	local turn = a.Turn:Lerp(b.Turn, k)
	hinge(t, "HandleA", a.A:Lerp(b.A, k)) hinge(t, "HandleB", a.B:Lerp(b.B, k))
	if tool.Name == "ButterflyKnife" then return HELD * FLAT * turn * FLAT:Inverse() end
	if tool.Name == "Tomahawk" then return turn * HELD end
	return CFrame.new(0, RING, 0) * turn * CFrame.new(0, -RING, 0) * CLAW
end
local function poseBlades(dt)
'''),
('local held = p.Character:GetAttribute("BladeGrip") or (tool.Name', 'local held = p.Character:GetAttribute("BladeGrip") or p ~= player and tossed(p, tool) or (tool.Name'),
]
