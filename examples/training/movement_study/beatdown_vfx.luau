-- NOTE: every texture id was replaced by 0 (they came from a gallery with unknown authors). Put your own particle textures in before you run this.
-- Effects for Workspace.BeatdownScene. Run in Studio's Command Bar (Edit), after beatdown_choreography.luau.
-- Builds ReplicatedStorage.BeatdownVFX: editable emitter templates, one timing module and one client script.
-- Re-running replaces only that folder. Turn effects off with the Effects attribute on BeatdownScene.
local V = Vector3.new
local storage = game:GetService("ReplicatedStorage")
local scene = assert(workspace:FindFirstChild("BeatdownScene"), "Build BeatdownScene first")
local old = storage:FindFirstChild("BeatdownVFX")
assert(not old or old:GetAttribute("MovementStudy"), "ReplicatedStorage already has another BeatdownVFX")

---------------------------------------------------------------- emitter building blocks
local WHITE, CREAM, GOLD, ORANGE, RED = "#ffffff", "#fff1c9", "#ffc24a", "#ff7a1f", "#d92a0c"
local INK, DUST, SMOKE = "#000000", "#b9b1a6", "#8d8a88"
local function seq(list) -- {time, value, time, value, ...}
	local keys = {}
	for i = 1, #list, 2 do table.insert(keys, NumberSequenceKeypoint.new(list[i], list[i+1])) end
	return NumberSequence.new(keys)
end
local function grow(from, to) -- impact growth: most of the size early, slow finish
	local keys = {}
	for i = 0, 10 do local t = i / 10 table.insert(keys, NumberSequenceKeypoint.new(t, from + (to - from) * (1 - (1 - t)^3))) end
	return NumberSequence.new(keys)
end
local function tint(list)
	if type(list) == "string" then return ColorSequence.new(Color3.fromHex(list)) end
	local keys = {}
	for i, hex in list do table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#list - 1), Color3.fromHex(hex))) end
	return ColorSequence.new(keys)
end
local function emitter(parent, name, o)
	local e = Instance.new("ParticleEmitter")
	e.Name, e.Enabled = name, false
	e.Texture = "rbxassetid://" .. o.tex
	e.Rate, e.Lifetime = o.rate or 0, NumberRange.new(o.life[1], o.life[2] or o.life[1])
	e.Speed = if o.speed then NumberRange.new(o.speed[1], o.speed[2] or o.speed[1]) else NumberRange.new(0.01)
	e.Drag, e.Acceleration = o.drag or 0, o.accel or Vector3.zero
	e.Size = if typeof(o.size) == "NumberSequence" then o.size else seq(o.size)
	e.Transparency = seq(o.alpha or { 0, 0, 1, 1 })
	e.Color = tint(o.color)
	e.LightInfluence, e.LightEmission, e.Brightness = o.lit or 0, o.glow or 0, o.bright or 1
	e.Orientation = Enum.ParticleOrientation[o.face or "FacingCamera"]
	e.EmissionDirection = Enum.NormalId[o.dir or "Front"]
	e.SpreadAngle = Vector2.new(o.spread and o.spread[1] or 0, o.spread and o.spread[2] or 0)
	e.Rotation = if o.rot then NumberRange.new(o.rot[1], o.rot[2] or o.rot[1]) else NumberRange.new(-180, 180)
	e.RotSpeed = if o.spin then NumberRange.new(-o.spin, o.spin) else NumberRange.new(0)
	e.ZOffset, e.LockedToPart = o.z or 0, o.lock or false
	if o.squash then e.Squash = seq(o.squash) end
	if o.grid then
		e.FlipbookLayout, e.FlipbookMode = Enum.ParticleFlipbookLayout["Grid" .. o.grid], Enum.ParticleFlipbookMode.OneShot
	end
	if o.count then e:SetAttribute("EmitCount", o.count) end
	e.Parent = parent
	return e
end
local folder = Instance.new("Folder")
folder.Name = "BeatdownVFX"
folder:SetAttribute("MovementStudy", true)
local templates = Instance.new("Folder")
templates.Name, templates.Parent = "Templates", folder
local function template(name, layers, light)
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.Transparency, part.Size = name, true, 1, V(0.5, 0.5, 0.5)
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	local main = Instance.new("Attachment")
	main.Name, main.Parent = "Main", part
	for _, l in layers do emitter(main, l[1], l[2]) end
	if light then
		local p = Instance.new("PointLight")
		p.Name, p.Enabled, p.Shadows, p.Color, p.Brightness, p.Range = "Flash", false, false, Color3.fromHex(GOLD), light[1], light[2]
		p.Parent = main
	end
	part.Parent = templates
end

---------------------------------------------------------------- one-shot templates (Front = hit direction, Top = up)
local HOLD = { 0, 0, 0.45, 0, 1, 1 }
template("HitLight", {
	{ "Flash", { tex = 0, count = 1, life = { 0.12 }, size = { 0, 2.8, 1, 0.6 }, color = GOLD, glow = 0.7, bright = 1.4, z = 1.2, alpha = HOLD } },
	{ "Star", { tex = 0, count = 1, life = { 0.12, 0.16 }, size = { 0, 0.8, 0.3, 3.8, 1, 0 }, color = CREAM, glow = 0.8, bright = 1.5, z = 1.6, alpha = { 0, 0, 1, 0 }, rot = { -20, 20 } } },
	{ "Ring", { tex = 0, count = 1, life = { 0.18 }, size = grow(0.6, 5), color = GOLD, glow = 0.7, bright = 1.4, face = "VelocityPerpendicular", alpha = HOLD, z = 1 } },
	{ "Shards", { tex = 0, count = 7, life = { 0.16, 0.26 }, speed = { 25, 50 }, drag = 10, size = { 0, 0, 0.25, 1.9, 1, 0 }, color = GOLD, glow = 0.6, bright = 1.4, face = "VelocityParallel", rot = { 90 }, spread = { 180, 180 }, alpha = { 0, 0, 1, 0 } } },
	{ "ShardsInk", { tex = 0, count = 5, life = { 0.16, 0.28 }, speed = { 25, 45 }, drag = 10, size = { 0, 0, 0.25, 1.9, 1, 0 }, color = INK, face = "VelocityParallel", rot = { 90 }, spread = { 180, 180 }, alpha = { 0, 0, 1, 0 }, z = -0.5 } },
})
template("HitHeavy", {
	{ "FlashInk", { tex = 0, count = 1, life = { 0.2 }, size = { 0, 9.5, 1, 3 }, color = INK, z = -2.5, alpha = { 0, 0.15, 0.4, 0.4, 1, 1 } } },
	{ "Flash", { tex = 0, count = 1, life = { 0.17 }, size = { 0, 8, 1, 1.5 }, color = GOLD, glow = 0.7, bright = 1.5, z = -2, alpha = HOLD } },
	{ "Core", { tex = 0, count = 1, life = { 0.12 }, size = { 0, 3.2, 1, 0.5 }, color = CREAM, glow = 0.8, bright = 1.6, z = 1.2, alpha = HOLD } },
	{ "Cross", { tex = 0, count = 1, life = { 0.3 }, size = { 0, 3, 0.2, 11, 1, 0 }, color = CREAM, glow = 0.8, bright = 1.5, z = 1.6, alpha = { 0, 0.15, 0.6, 0.2, 1, 1 }, rot = { -15, 15 } } },
	{ "Shockwave", { tex = 0, count = 2, life = { 0.24, 0.36 }, size = grow(1, 12), color = { CREAM, GOLD, ORANGE }, glow = 0.7, bright = 1.5, face = "VelocityPerpendicular", spread = { 12, 12 }, alpha = HOLD, z = 1 } },
	{ "ShockwaveInk", { tex = 0, count = 1, life = { 0.4 }, size = grow(1, 15), color = INK, face = "VelocityPerpendicular", alpha = { 0, 0.35, 0.4, 0.55, 1, 1 } } },
	{ "Wind", { tex = 0, count = 2, life = { 0.45, 0.65 }, size = grow(2, 17), color = WHITE, glow = 0.4, face = "VelocityPerpendicular", spread = { 20, 20 }, spin = 60, alpha = { 0, 1, 0.1, 0.55, 1, 1 } } },
	{ "Shards", { tex = 0, count = 18, life = { 0.25, 0.42 }, speed = { 45, 95 }, drag = 10, size = { 0, 0, 0.25, 3.2, 1, 0 }, color = { GOLD, GOLD, ORANGE }, glow = 0.6, bright = 1.4, face = "VelocityParallel", rot = { 90 }, spread = { 180, 180 }, alpha = { 0, 0, 1, 0 } } },
	{ "ShardsInk", { tex = 0, count = 13, life = { 0.25, 0.45 }, speed = { 40, 85 }, drag = 10, size = { 0, 0, 0.25, 3, 1, 0 }, color = INK, face = "VelocityParallel", rot = { 90 }, spread = { 180, 180 }, alpha = { 0, 0, 1, 0 }, z = -0.5 } },
	{ "Sparks", { tex = 0, count = 22, life = { 0.4, 0.8 }, speed = { 40, 110 }, drag = 7, accel = V(0, -25, 0), size = { 0, 0, 0.2, 0.55, 1, 0 }, color = { WHITE, GOLD, RED }, glow = 1, bright = 4, spread = { 70, 70 }, alpha = { 0, 0, 1, 0 } } },
	{ "Smoke", { tex = 0, grid = "4x4", count = 8, life = { 0.45, 0.75 }, speed = { 14, 26 }, drag = 6, size = { 0, 2, 0.4, 4, 1, 4.6 }, color = WHITE, lit = 0.6, spread = { 180, 180 }, spin = 60, alpha = { 0, 0.6, 0.6, 0.75, 1, 1 }, z = -2 } },
}, { 3, 18 })
template("Slam", {
	{ "Flash", { tex = 0, count = 1, life = { 0.2 }, size = { 0, 10, 1, 2 }, color = GOLD, glow = 0.7, bright = 1.5, z = -1, alpha = HOLD } },
	{ "FloorInk", { tex = 0, count = 1, life = { 1.6 }, size = { 0, 6, 0.05, 12.5, 1, 12.5 }, color = INK, face = "VelocityPerpendicular", dir = "Top", alpha = { 0, 0, 0.6, 0.15, 1, 1 } } },
	{ "FloorCrack", { tex = 0, count = 2, life = { 1.4 }, size = { 0, 5, 0.05, 12.5, 1, 13 }, color = { GOLD, ORANGE, RED }, glow = 1, bright = 1.6, face = "VelocityPerpendicular", dir = "Top", alpha = { 0, 0, 0.55, 0.1, 1, 1 }, z = 0.1 } },
	{ "Ring", { tex = 0, count = 2, life = { 0.35, 0.55 }, size = grow(2, 27), color = { CREAM, GOLD, ORANGE }, glow = 0.7, bright = 1.5, face = "VelocityPerpendicular", dir = "Top", spread = { 6, 6 }, alpha = HOLD } },
	{ "DustRing", { tex = 0, grid = "4x4", count = 30, life = { 0.6, 1.2 }, speed = { 30, 48 }, drag = 5, accel = V(0, 3, 0), size = { 0, 2.5, 0.3, 5.5, 1, 7 }, color = DUST, lit = 0.7, spread = { 0, 180 }, spin = 40, alpha = { 0, 0.3, 0.4, 0.55, 1, 1 } } },
	{ "Column", { tex = 0, grid = "4x4", count = 12, life = { 0.6, 1.1 }, speed = { 18, 46 }, drag = 5, dir = "Top", size = { 0, 3, 0.4, 5.5, 1, 6 }, color = DUST, lit = 0.7, spread = { 28, 28 }, spin = 50, alpha = { 0, 0.2, 0.5, 0.45, 1, 1 } } },
	{ "Rocks", { tex = 0, count = 22, life = { 0.7, 1.2 }, speed = { 35, 75 }, drag = 1.5, accel = V(0, -110, 0), dir = "Top", size = { 0, 1.1, 0.6, 0.8, 1, 0 }, color = "#3b3835", lit = 1, spread = { 55, 55 }, alpha = { 0, 0, 1, 0 } } },
	{ "Sparks", { tex = 0, count = 24, life = { 0.4, 0.9 }, speed = { 40, 95 }, drag = 5, accel = V(0, -50, 0), dir = "Top", size = { 0, 0, 0.2, 0.55, 1, 0 }, color = { WHITE, GOLD, RED }, glow = 1, bright = 4, spread = { 75, 75 }, alpha = { 0, 0, 1, 0 } } },
}, { 3.5, 24 })
template("Land", {
	{ "DustRing", { tex = 0, grid = "4x4", count = 14, life = { 0.4, 0.8 }, speed = { 16, 28 }, drag = 5, accel = V(0, 2, 0), size = { 0, 1.5, 0.3, 3.2, 1, 4 }, color = DUST, lit = 0.7, spread = { 0, 180 }, spin = 40, alpha = { 0, 0.4, 0.4, 0.65, 1, 1 } } },
	{ "Wind", { tex = 0, count = 1, life = { 0.4 }, size = grow(2, 11), color = WHITE, face = "VelocityPerpendicular", dir = "Top", spin = 60, alpha = { 0, 1, 0.1, 0.6, 1, 1 } } },
})
template("DashBurst", {
	{ "Boom", { tex = 0, count = 2, life = { 0.16, 0.24 }, size = grow(1, 10), color = WHITE, glow = 0.5, bright = 1.2, face = "VelocityPerpendicular", spread = { 8, 8 }, alpha = { 0, 0.1, 0.5, 0.35, 1, 1 } } },
	{ "Ring", { tex = 0, count = 1, life = { 0.3 }, size = grow(1, 8), color = GOLD, glow = 0.7, bright = 1.5, face = "VelocityPerpendicular", alpha = HOLD } },
	{ "Lines", { tex = 0, count = 16, life = { 0.12, 0.25 }, speed = { 50, 120 }, drag = 6, dir = "Back", size = { 0, 4, 1, 2 }, color = CREAM, glow = 0.7, bright = 1.4, face = "VelocityParallel", rot = { 90 }, spread = { 28, 28 }, alpha = { 0, 0.2, 0.5, 0.2, 1, 1 } } },
	{ "Dust", { tex = 0, grid = "4x4", count = 12, life = { 0.45, 0.9 }, speed = { 18, 40 }, drag = 5, accel = V(0, 3, 0), dir = "Back", size = { 0, 1.6, 0.3, 3.8, 1, 4.8 }, color = DUST, lit = 0.7, spread = { 35, 60 }, spin = 40, alpha = { 0, 0.35, 0.4, 0.6, 1, 1 } } },
})
template("Finisher", { -- played on top of an oversized HitHeavy
	{ "Disc", { tex = 0, count = 1, life = { 0.45 }, size = grow(3, 17), color = { GOLD, GOLD, ORANGE }, glow = 0.7, bright = 1.2, face = "VelocityPerpendicular", alpha = { 0, 0.4, 0.4, 0.6, 1, 1 } } },
	{ "SpikeRing", { tex = 0, count = 2, life = { 0.3, 0.5 }, size = grow(3, 28), color = { CREAM, GOLD, RED }, glow = 0.7, bright = 1.6, face = "VelocityPerpendicular", spread = { 8, 8 }, alpha = HOLD } },
	{ "Lightning", { tex = 0, grid = "4x4", count = 9, life = { 0.25, 0.5 }, speed = { 28, 60 }, drag = 6, size = { 0, 3.5, 1, 6 }, color = { CREAM, GOLD }, glow = 0.8, bright = 2, spread = { 180, 180 }, alpha = { 0, 0, 0.7, 0, 1, 1 }, z = 1.5 } },
	{ "Blast", { tex = 0, count = 34, life = { 0.18, 0.36 }, speed = { 90, 210 }, drag = 6, size = { 0, 7, 1, 3 }, color = { CREAM, GOLD }, glow = 0.7, bright = 1.5, face = "VelocityParallel", rot = { 90 }, spread = { 24, 24 }, alpha = { 0, 0, 0.6, 0.1, 1, 1 } } },
	{ "BlastInk", { tex = 0, count = 18, life = { 0.18, 0.4 }, speed = { 80, 180 }, drag = 6, size = { 0, 6, 1, 3 }, color = INK, face = "VelocityParallel", rot = { 90 }, spread = { 30, 30 }, alpha = { 0, 0, 0.6, 0.1, 1, 1 }, z = -0.5 } },
})

---------------------------------------------------------------- sustained templates, copied onto body parts
template("DashAura", {
	{ "Flame", { tex = 0, grid = "4x4", rate = 90, life = { 0.18, 0.34 }, speed = { 2, 6 }, dir = "Bottom", spread = { 25, 25 }, size = { 0, 3.4, 1, 0.8 }, color = { GOLD, ORANGE, RED }, glow = 0.6, bright = 1.4, alpha = { 0, 0.35, 0.5, 0.5, 1, 1 }, z = -1 } },
	{ "Lines", { tex = 0, rate = 80, life = { 0.08, 0.2 }, speed = { 30, 80 }, dir = "Bottom", spread = { 8, 8 }, size = { 0, 3.5, 1, 2.5 }, color = CREAM, glow = 0.7, bright = 1.4, face = "VelocityParallel", rot = { 90 }, alpha = { 0, 0.3, 1, 0.8 } } },
})
template("Charge", {
	{ "Flame", { tex = 0, grid = "4x4", rate = 16, life = { 0.3, 0.5 }, speed = { 3, 6 }, accel = V(0, 14, 0), dir = "Top", size = { 0, 0.6, 0.3, 2.1, 1, 0.2 }, squash = { 0, -0.24, 1, 0.76 }, color = { GOLD, ORANGE, RED }, glow = 0.6, bright = 1.4, rot = { -15, 15 }, alpha = { 0, 0.3, 0.6, 0.45, 1, 1 }, z = -1 } },
	{ "FlameInk", { tex = 0, grid = "4x4", rate = 6, life = { 0.35, 0.5 }, speed = { 3, 6 }, accel = V(0, 14, 0), dir = "Top", size = { 0, 0.8, 0.3, 2.4, 1, 0.2 }, squash = { 0, -0.24, 1, 0.76 }, color = INK, rot = { -15, 15 }, alpha = { 0, 0.5, 0.6, 0.6, 1, 1 }, z = -1.6 } },
})
template("ChargeCore", {
	{ "Gather", { tex = 0, rate = 11, life = { 0.3 }, size = { 0, 13, 1, 1 }, color = GOLD, glow = 0.7, bright = 1.2, alpha = { 0, 1, 0.4, 0.35, 1, 0.1 }, lock = true } },
	{ "Lightning", { tex = 0, grid = "4x4", rate = 22, life = { 0.15, 0.3 }, speed = { 3, 9 }, size = { 0, 2.5, 1, 4 }, color = { CREAM, GOLD }, glow = 0.8, bright = 2, spread = { 180, 180 }, alpha = { 0, 0, 0.7, 0, 1, 1 }, z = 1 } },
	{ "Specks", { tex = 0, rate = 55, life = { 0.4, 0.8 }, speed = { 6, 16 }, accel = V(0, 26, 0), drag = 2, size = { 0, 0, 0.3, 0.38, 1, 0 }, color = { CREAM, GOLD }, glow = 1, bright = 4, spread = { 180, 180 }, alpha = { 0, 0, 1, 0 } } },
})
template("Tumble", {
	{ "Smoke", { tex = 0, grid = "4x4", rate = 45, life = { 0.35, 0.7 }, speed = { 1, 4 }, spread = { 180, 180 }, size = { 0, 1.6, 1, 3.6 }, color = WHITE, lit = 0.6, spin = 50, alpha = { 0, 0.55, 0.5, 0.75, 1, 1 }, z = -1 } },
})
template("Skid", {
	{ "Dust", { tex = 0, grid = "4x4", rate = 55, life = { 0.4, 0.8 }, speed = { 3, 9 }, accel = V(0, 5, 0), dir = "Top", spread = { 60, 60 }, size = { 0, 0.9, 1, 3.2 }, color = DUST, lit = 0.7, spin = 50, alpha = { 0, 0.4, 0.5, 0.65, 1, 1 } } },
})

---------------------------------------------------------------- timing module + player script
local module = Instance.new("ModuleScript")
module.Name = "BeatdownEffects"
module.Source = [==[
--!strict
-- Every effect in the beatdown, timed in clip seconds. Change a time or a scale here, change the look in Templates.
local Effects = {}
local templates = script.Parent:WaitForChild("Templates")

export type Event = { t: number, fx: string, scale: number, limb: string?, on: string?, at: string?, dir: string? }
-- limb/on: attacker limb hitting a victim part.  at: "A" or "B" (their hips).  dir: f forward, b back, u up, floor
Effects.EVENTS = {
	{ t = 1.03, fx = "DashBurst", scale = 1.1, at = "A", dir = "f" },
	{ t = 1.30, fx = "HitHeavy", scale = 0.95, limb = "RightHand", on = "UpperTorso" },
	{ t = 1.70, fx = "HitLight", scale = 1, limb = "LeftHand", on = "Head" },
	{ t = 1.80, fx = "HitLight", scale = 1, limb = "RightHand", on = "Head" },
	{ t = 1.90, fx = "HitLight", scale = 1.1, limb = "LeftHand", on = "UpperTorso" },
	{ t = 2.00, fx = "HitLight", scale = 1, limb = "RightHand", on = "Head" },
	{ t = 2.10, fx = "HitLight", scale = 1.1, limb = "LeftHand", on = "Head" },
	{ t = 2.17, fx = "HitLight", scale = 1.3, limb = "RightHand", on = "UpperTorso" },
	{ t = 2.38, fx = "HitHeavy", scale = 0.75, limb = "RightLowerLeg", on = "UpperTorso" },
	{ t = 2.77, fx = "HitHeavy", scale = 1.1, limb = "RightFoot", on = "UpperTorso" },
	{ t = 3.07, fx = "DashBurst", scale = 1.1, at = "A", dir = "f" },
	{ t = 3.53, fx = "HitHeavy", scale = 1, limb = "RightHand", on = "UpperTorso" },
	{ t = 3.74, fx = "DashBurst", scale = 1.1, at = "A", dir = "b" },
	{ t = 4.13, fx = "HitHeavy", scale = 1, limb = "RightFoot", on = "UpperTorso" },
	{ t = 4.47, fx = "Land", scale = 0.8, at = "A", dir = "floor" },
	{ t = 4.56, fx = "DashBurst", scale = 1.3, at = "A", dir = "u" },
	{ t = 4.93, fx = "HitLight", scale = 1.1, limb = "LeftHand", on = "Head" },
	{ t = 5.00, fx = "HitLight", scale = 1.1, limb = "RightHand", on = "Head" },
	{ t = 5.10, fx = "HitLight", scale = 1.2, limb = "LeftHand", on = "UpperTorso" },
	{ t = 5.17, fx = "HitLight", scale = 1.2, limb = "RightHand", on = "Head" },
	{ t = 5.23, fx = "HitLight", scale = 1.3, limb = "LeftHand", on = "Head" },
	{ t = 5.30, fx = "HitLight", scale = 1.4, limb = "RightHand", on = "UpperTorso" },
	{ t = 5.70, fx = "HitHeavy", scale = 1.15, limb = "RightFoot", on = "UpperTorso" },
	{ t = 5.97, fx = "Slam", scale = 1, at = "B", dir = "floor" },
	{ t = 6.28, fx = "Land", scale = 1, at = "B", dir = "floor" },
	{ t = 6.43, fx = "Land", scale = 1.1, at = "A", dir = "floor" },
	{ t = 7.96, fx = "DashBurst", scale = 1.6, at = "A", dir = "f" },
	{ t = 8.40, fx = "HitHeavy", scale = 1.35, limb = "RightHand", on = "Head" },
	{ t = 8.40, fx = "Finisher", scale = 1, limb = "RightHand", on = "Head" },
	{ t = 8.66, fx = "DashBurst", scale = 1.6, at = "B", dir = "f" },
	{ t = 9.07, fx = "Slam", scale = 0.6, at = "B", dir = "floor" },
	{ t = 9.34, fx = "Land", scale = 1, at = "B", dir = "floor" },
} :: { Event }

local ALL = { "Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" }
local DASHES = { { 1.05, 1.30 }, { 3.08, 3.38 }, { 3.76, 4.00 }, { 4.56, 4.82 }, { 7.97, 8.40 } }
Effects.WINDOWS = {
	{ fx = "DashAura", who = "A", parts = { "UpperTorso", "LowerTorso" }, times = DASHES },
	{ fx = "Charge", who = "A", parts = ALL, times = { { 7.50, 8.40 } } },
	{ fx = "ChargeCore", who = "A", parts = { "LowerTorso" }, times = { { 7.50, 7.97 } } },
	{ fx = "Tumble", who = "B", parts = { "UpperTorso" }, times = { { 2.88, 3.48 }, { 3.66, 4.05 }, { 4.20, 4.60 }, { 5.80, 5.96 }, { 8.66, 9.04 } } },
	{ fx = "Skid", who = "A", parts = { "LeftFoot", "RightFoot" }, times = { { 3.38, 3.52 }, { 4.00, 4.05 }, { 6.43, 6.52 }, { 8.64, 8.76 } } },
	{ fx = "Skid", who = "B", parts = { "LowerTorso", "UpperTorso" }, times = { { 6.28, 6.50 }, { 9.34, 9.68 } } },
}
-- ribbons: a dash streak off the shoulders and hips, and a thin arc off whichever limb is striking
Effects.TRAILS = {
	{ part = "UpperTorso", a = Vector3.new(-0.9, 0.3, 0), b = Vector3.new(0.9, 0.3, 0), life = 0.22, alpha = 0.55, times = DASHES },
	{ part = "LowerTorso", a = Vector3.new(0, 0.7, 0), b = Vector3.new(0, -0.7, 0), life = 0.18, alpha = 0.6, times = DASHES },
	{ part = "RightHand", a = Vector3.new(-0.35, 0, 0), b = Vector3.new(0.35, 0, 0), life = 0.14, alpha = 0.1, times = { { 1.23, 1.33 }, { 1.74, 1.82 }, { 1.94, 2.02 }, { 2.11, 2.19 }, { 3.46, 3.55 }, { 4.94, 5.02 }, { 5.11, 5.18 }, { 5.25, 5.32 }, { 8.28, 8.43 } } },
	{ part = "LeftHand", a = Vector3.new(-0.35, 0, 0), b = Vector3.new(0.35, 0, 0), life = 0.14, alpha = 0.1, times = { { 1.64, 1.72 }, { 1.84, 1.92 }, { 2.03, 2.11 }, { 4.86, 4.94 }, { 5.03, 5.11 }, { 5.18, 5.25 } } },
	{ part = "RightFoot", a = Vector3.new(0, 0.5, 0), b = Vector3.new(0, -0.3, 0), life = 0.22, alpha = 0.05, times = { { 2.30, 2.40 }, { 2.58, 2.80 }, { 4.05, 4.20 }, { 5.50, 5.73 } } },
}
-- ghosts left behind in the dashes
Effects.AFTERIMAGES = { 1.13, 1.20, 3.15, 3.24, 3.83, 3.91, 4.64, 4.72, 8.03, 8.10, 8.18, 8.25, 8.32 }

local function scaled(s: NumberSequence, k: number): NumberSequence
	local keys = {}
	for _, p in s.Keypoints do table.insert(keys, NumberSequenceKeypoint.new(p.Time, p.Value * k, p.Envelope * k)) end
	return NumberSequence.new(keys)
end
local function range(r: NumberRange, k: number) return NumberRange.new(r.Min * k, r.Max * k) end
local function inside(times: { { number } }, t: number): boolean
	for _, w in times do if t >= w[1] and t < w[2] then return true end end
	return false
end

function Effects.new(scene: Instance)
	local A, B = scene:WaitForChild("Attacker") :: any, scene:WaitForChild("Victim") :: any
	for _, rig in { A, B } do
		for _, name in ALL do rig:WaitForChild(name) end
		for _, name in { "HumanoidRootPart", "LeftHand", "RightHand", "LeftFoot", "RightFoot" } do rig:WaitForChild(name) end
	end
	local forward, floor = A.HumanoidRootPart.CFrame.LookVector, A.HumanoidRootPart.Position.Y - 3
	local owned: { Instance } = {}
	local host = Instance.new("Part")
	host.Name, host.Anchored, host.Transparency, host.Size = "BeatdownFXHost", true, 1, Vector3.one
	host.CanCollide, host.CanTouch, host.CanQuery, host.CastShadow = false, false, false, false
	host.CFrame = A.HumanoidRootPart.CFrame
	host.Parent = workspace
	table.insert(owned, host)
	local self = { host = host, speed = 1 }
	local layers: { { emitter: ParticleEmitter, scale: number, times: any } } = {}
	local trails: { { trail: Trail, life: number, times: any } } = {}

	for _, w in Effects.WINDOWS do
		local rig = if w.who == "A" then A else B
		for _, name in w.parts do
			local main = templates[w.fx].Main:Clone()
			main.Name = "FX_" .. w.fx
			main.Parent = rig[name]
			table.insert(owned, main)
			for _, e in main:GetChildren() do
				if e:IsA("ParticleEmitter") then table.insert(layers, { emitter = e, scale = e.TimeScale, times = w.times }) end
			end
		end
	end
	for _, r in Effects.TRAILS do
		local a0, a1, trail = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Trail")
		a0.Name, a1.Name, trail.Name = "FX_TrailA", "FX_TrailB", "FX_Trail"
		a0.Position, a1.Position = r.a, r.b
		a0.Parent, a1.Parent = A[r.part], A[r.part]
		trail.Attachment0, trail.Attachment1, trail.Enabled = a0, a1, false
		trail.Lifetime, trail.MinLength, trail.FaceCamera, trail.LightEmission, trail.LightInfluence, trail.Brightness = r.life, 0.05, true, 0.6, 0, 1.3
		trail.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromHex("#ffd27a")), ColorSequenceKeypoint.new(0.35, Color3.fromHex("#ff9a2e")), ColorSequenceKeypoint.new(1, Color3.fromHex("#d92a0c")) })
		trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, r.alpha), NumberSequenceKeypoint.new(1, 1) })
		trail.WidthScale = NumberSequence.new(1, 0)
		trail.Parent = A[r.part]
		for _, x in { a0, a1, trail } do table.insert(owned, x) end
		table.insert(trails, { trail = trail, life = r.life, times = r.times })
	end

	-- where an event happens and which way it points
	function self.frame(e: Event): CFrame
		if e.limb and e.on then
			local target, limb = B[e.on].Position, A[e.limb].Position
			local gap = limb - target
			local point = target + (if gap.Magnitude > 0.05 then gap.Unit * math.min(gap.Magnitude, 0.7) else Vector3.zero)
			local dir = target - A.LowerTorso.Position
			dir = if dir.Magnitude > 0.1 then dir.Unit else forward
			return CFrame.lookAlong(point, dir, if math.abs(dir.Y) > 0.95 then forward else Vector3.yAxis)
		end
		local hips = (if e.at == "B" then B else A).LowerTorso.Position
		if e.dir == "floor" then return CFrame.lookAlong(Vector3.new(hips.X, floor + 0.12, hips.Z), forward) end
		if e.dir == "u" then return CFrame.lookAlong(Vector3.new(hips.X, floor + 0.6, hips.Z), Vector3.yAxis, -forward) end
		return CFrame.lookAlong(hips, if e.dir == "b" then -forward else forward)
	end

	function self.burst(name: string, frame: CFrame, scale: number)
		local main = templates[name].Main:Clone()
		local longest = 0.3
		main.Name = "FX_" .. name
		main.CFrame = host.CFrame:ToObjectSpace(frame)
		main.Parent = host
		for _, e in main:GetChildren() do
			if e:IsA("ParticleEmitter") then
				e.Size, e.Speed, e.Acceleration = scaled(e.Size, scale), range(e.Speed, scale), e.Acceleration * scale
				e.TimeScale = math.clamp(self.speed, 0, 1)
				longest = math.max(longest, e.Lifetime.Max)
				e:Emit(e:GetAttribute("EmitCount") or 1)
			elseif e:IsA("PointLight") then
				e.Range *= scale
				e.Enabled = true
				game:GetService("TweenService"):Create(e, TweenInfo.new(0.25 / math.max(self.speed, 0.05)), { Brightness = 0 }):Play()
			end
		end
		task.delay(longest / math.max(self.speed, 0.05) + 0.2, main.Destroy, main)
		return main
	end

	function self.afterimage()
		local ghost = Instance.new("Folder")
		ghost.Name = "FX_Afterimage"
		local fade = TweenInfo.new(0.22 / math.max(self.speed, 0.05), Enum.EasingStyle.Linear)
		for _, part in A:GetChildren() do
			if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
				local copy = part:Clone()
				copy:ClearAllChildren()
				copy.Anchored, copy.CanCollide, copy.CanTouch, copy.CanQuery, copy.CastShadow = true, false, false, false, false
				copy.Material, copy.Transparency = Enum.Material.SmoothPlastic, 0.6
				copy.Parent = ghost
				game:GetService("TweenService"):Create(copy, fade, { Transparency = 1 }):Play()
			end
		end
		ghost.Parent = host
		task.delay(fade.Time + 0.05, ghost.Destroy, ghost)
	end

	-- sustained layers simply follow the clock, so looping, seeking and slow motion all stay right
	function self.sustain(t: number?)
		for _, l in layers do
			local on = t ~= nil and inside(l.times, t)
			if l.emitter.Enabled ~= on then l.emitter.Enabled = on end
			l.emitter.TimeScale = l.scale * math.clamp(self.speed, 0, 1)
		end
		for _, r in trails do
			local on = t ~= nil and inside(r.times, t)
			if r.trail.Enabled ~= on then r.trail.Enabled = on end
			r.trail.Lifetime = r.life / math.max(self.speed, 0.05)
		end
	end

	-- play everything between two clip times
	function self.advance(from: number, to: number)
		for _, e in Effects.EVENTS do if e.t > from and e.t <= to then self.burst(e.fx, self.frame(e), e.scale) end end
		for _, t in Effects.AFTERIMAGES do if t > from and t <= to then self.afterimage() break end end
	end
	function self.reset() -- clears leftovers when the clip jumps back to the start
		self.sustain(nil)
		host:ClearAllChildren()
		for _, l in layers do l.emitter:Clear() end
		for _, r in trails do r.trail:Clear() end
	end
	function self.destroy()
		for _, x in owned do x:Destroy() end
	end
	return self
end

return Effects
]==]
module.Parent = folder

local player = Instance.new("Script")
player.Name, player.RunContext = "PlayBeatdownEffects", Enum.RunContext.Client
player.Source = [==[
-- Follows the attacker's animation clock and plays the matching effects on this client only.
-- Turn off: set the Effects attribute on Workspace.BeatdownScene to false.
local RunService = game:GetService("RunService")
local Effects = require(script.Parent:WaitForChild("BeatdownEffects"))
local scene = workspace:WaitForChild("BeatdownScene")
local animator = scene:WaitForChild("Attacker"):WaitForChild("Humanoid"):WaitForChild("Animator")
local fx = Effects.new(scene)
local last, wasOn = nil, false

RunService.PostSimulation:Connect(function()
	local track = animator:GetPlayingAnimationTracks()[1]
	local on = scene:GetAttribute("Effects") ~= false and track ~= nil and track.Length > 0
	if not on then
		if wasOn then fx.reset() end
		wasOn, last = false, nil
		return
	end
	wasOn = true
	local now = track.TimePosition
	fx.speed = math.max(track.Speed, 0)
	if last and now < last then fx.reset() last = 0 end
	-- after a hitch or a skip, drop the missed hits instead of firing them all at once
	if last and now > last and now - last < 0.25 then fx.advance(last, now) end
	fx.sustain(now)
	last = now
end)
]==]
player.Parent = folder

if scene:GetAttribute("Effects") == nil then scene:SetAttribute("Effects", true) end
if old then old:Destroy() end
folder.Parent = storage
game:GetService("ChangeHistoryService"):SetWaypoint("Build beatdown effects")
local n = 0
for _, d in templates:GetDescendants() do if d:IsA("ParticleEmitter") then n += 1 end end
return string.format("BeatdownVFX: %d templates, %d emitters", #templates:GetChildren(), n)
