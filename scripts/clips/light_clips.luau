-- light_clips.luau : run in Edit (python <skill>/scripts/studio.py run light_clips.luau Edit --studio ID)
-- Players only need a little of each animation in ReplicatedStorage.MovementClips: its uploaded id and other attributes, the marks (Cut, MagOut ...)
-- and how the weapon turns in the hand (the poses Handle, HandleA, HandleB). The rest is played from the upload.
-- This puts such a light copy in the place of every uploaded clip and moves the full one to ServerStorage.MovementClipsFull, which players never
-- load. Nothing is deleted. Same path, same names, still KeyframeSequences: no script that reads them has to change.
--   * A clip without an AssetId is a draft: it stays whole. Upload it, then run this again: it only does what is not light yet
--   * To edit a clip again: destroy the light one and put the full one from MovementClipsFull back in its place
--   * Everything is compared first. If one clip reads differently, nothing is changed
local RS, SS = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local History = game:GetService("ChangeHistoryService")
assert(not game:GetService("RunService"):IsRunning(), "only in Edit")
local live = RS:FindFirstChild("MovementClips")
assert(live, "no MovementClips here")

local clock = os.clock()
local function breathe() if os.clock() - clock > 0.3 then task.wait() clock = os.clock() end end

local function lighten(full: KeyframeSequence): KeyframeSequence
	local new = Instance.new("KeyframeSequence")
	new.Name, new.Loop, new.Priority, new.AuthoredHipHeight = full.Name, full.Loop, full.Priority, full.AuthoredHipHeight
	for k, v in full:GetAttributes() do new:SetAttribute(k, v) end
	for _, tag in full:GetTags() do new:AddTag(tag) end
	for _, key in full:GetChildren() do -- in their own order: SaltlineKit takes the first Handle it finds
		local keep = {}
		for _, d in key:GetDescendants() do
			if d.Name == "Handle" and d:IsA("Pose") or d:IsA("KeyframeMarker") then table.insert(keep, d) end
		end
		if #keep == 0 then continue end
		local k = Instance.new("Keyframe")
		k.Name, k.Time = key.Name, (key :: Keyframe).Time
		for _, d in keep do d:Clone().Parent = k end -- a Handle brings its HandleA and HandleB along
		k.Parent = new
	end
	return new
end

-- What the scripts take out of a clip, as one text
local function num(v: number): string return string.format("%.17g", v) end
local function cf(c: CFrame): string
	local t = { c:GetComponents() }
	for i, v in t do t[i] = num(v) end
	return table.concat(t, ",")
end
local function read(clip: any): string
	local o = { clip.ClassName, clip.Name, tostring(clip.Loop), clip.Priority.Name, num(clip.AuthoredHipHeight) }
	local names = {}
	for k in clip:GetAttributes() do if k ~= "Light" then table.insert(names, k) end end
	table.sort(names)
	for _, k in names do table.insert(o, k .. "=" .. tostring(clip:GetAttribute(k))) end
	-- MovementAnimations: the time of the cut (the last one counts) and the turns; GunParts and SaltlineKit take the same turns
	for _, key in clip:GetKeyframes() do
		for _, d in key:GetDescendants() do
			if d:IsA("KeyframeMarker") then table.insert(o, "mark " .. d.Name .. " " .. d.Value .. " " .. num(key.Time)) end
			if d.Name == "Handle" and d:IsA("Pose") then
				local a, b = d:FindFirstChild("HandleA"), d:FindFirstChild("HandleB")
				table.insert(o, "turn " .. num(key.Time) .. " " .. cf(d.CFrame) .. " " .. (a and cf(a.CFrame) or "-") .. " " .. (b and cf(b.CFrame) or "-"))
			end
		end
	end
	local first = clip:FindFirstChild("Handle", true) -- SaltlineKit, lying down and in the water
	table.insert(o, "first " .. (first and cf(first.CFrame) or "-"))
	return table.concat(o, "\n")
end

local todo, drafts, already = {}, {}, 0
for _, c in live:GetChildren() do
	if not c:IsA("KeyframeSequence") then continue end
	if c:GetAttribute("Light") then already += 1 elseif c:GetAttribute("AssetId") then table.insert(todo, c) else table.insert(drafts, c.Name) end
end
local pairsOf, bad, before, after = {}, {}, 0, 0
for _, c in todo do
	local new = lighten(c)
	if read(c) ~= read(new) then table.insert(bad, c.Name) end
	before += 1 + #c:GetDescendants()
	after += 1 + #new:GetDescendants()
	new:SetAttribute("Light", true)
	table.insert(pairsOf, { c, new })
	breathe()
end
if #bad > 0 then return "STOPPED, nothing changed. These read differently: " .. table.concat(bad, ", ") end
if DRY then return `dry run: {#todo} clips would become light, {before} -> {after} objects, all read the same. drafts {#drafts}, light already {already}` end

local rec = History:TryBeginRecording("Light animation copies")
local store = SS:FindFirstChild("MovementClipsFull")
if not store then
	store = Instance.new("Folder")
	store.Name, store.Parent = "MovementClipsFull", SS
end
for _, p in pairsOf do
	local old = store:FindFirstChild(p[1].Name)
	if old then old:Destroy() end -- an older version of the same animation
	p[1].Parent = store
	p[2].Parent = live
	breathe()
end
if rec then History:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
return `{#todo} clips light now, {before} -> {after} objects for players. full ones kept: {#store:GetChildren()} in ServerStorage.MovementClipsFull. drafts left whole: {#drafts} {table.concat(drafts, " ")}. light already: {already}. MovementClips holds {#live:GetChildren()} clips, {#live:GetDescendants()} objects`
