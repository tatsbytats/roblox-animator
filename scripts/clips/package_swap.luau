-- package_swap.luau : run in Edit, after light_clips.luau and after the package was inserted into ServerStorage.
-- Compares every clip of the package with the light clips the place uses now. Only if none differ it takes their place, as ReplicatedStorage.MovementClips.
local PACKAGE_ID = "0" -- the asset id of your package
local RS, SS = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local History = game:GetService("ChangeHistoryService")
assert(not game:GetService("RunService"):IsRunning(), "only in Edit")
local old, new = RS:FindFirstChild("MovementClips"), SS:FindFirstChild("MovementClips")
assert(old and new, "both folders have to be there")
assert(not old:FindFirstChildOfClass("PackageLink"), "this place has the package already")
local link = new:FindFirstChildOfClass("PackageLink")
assert(link and link.PackageId:match("%d+") == PACKAGE_ID, "that is not our package")

-- notes that only the package has and no script reads (looked for in every script of the Forest, 2026-12-27): they may be missing here
local ONLY_NOTES = { Travel = true, SpinAxis = true }
-- one clip as a set of facts, whatever order its parts are in: the order differs between places that got their clips in different ways
local function facts(c: any): { [string]: number }
	local t = {}
	local function put(s: string) t[s] = (t[s] or 0) + 1 end
	for k, v in c:GetAttributes() do put("attribute " .. k .. "=" .. tostring(v)) end
	put(("loop %s %s hip %.6g"):format(tostring(c.Loop), c.Priority.Name, c.AuthoredHipHeight))
	for _, k in c:GetChildren() do
		if not k:IsA("Keyframe") then put("other " .. k.ClassName .. " " .. k.Name) continue end
		local at = ("%.4f"):format(k.Time)
		put("key " .. at .. " " .. k.Name)
		for _, d: any in k:GetDescendants() do
			if d:IsA("KeyframeMarker") then
				put("mark " .. at .. " " .. d.Name .. "=" .. d.Value)
			elseif d:IsA("Pose") then
				local x: { any } = { d.CFrame:GetComponents() }
				for n, v in x do
					x[n] = ("%.4f"):format(v)
					if x[n] == "-0.0000" then x[n] = "0.0000" end
				end
				put("pose " .. at .. " " .. (d.Parent :: any).Name .. "." .. d.Name .. " w" .. d.Weight .. d.EasingStyle.Name .. d.EasingDirection.Name .. " " .. table.concat(x, ","))
			end
		end
	end
	return t
end
local bad, notes, n = {}, 0, 0
for i, c in old:GetChildren() do
	n += 1
	local d = new:FindFirstChild(c.Name)
	if not d then table.insert(bad, "not in the package: " .. c.Name) continue end
	local a, b, wrong, noted = facts(c), facts(d), nil, false
	for k, v in a do if b[k] ~= v then wrong = wrong or "here: " .. k:sub(1, 90) end end
	for k, v in b do
		if a[k] == v then continue end
		local name = k:match("^attribute ([%w_]+)=")
		if name and ONLY_NOTES[name] and c:GetAttribute(name) == nil then noted = true else wrong = wrong or "package: " .. k:sub(1, 90) end
	end
	if wrong then table.insert(bad, c.Name .. " (" .. wrong .. ")") elseif noted then notes += 1 end
	if i % 60 == 0 then task.wait() end
end
for _, d in new:GetChildren() do
	if not d:IsA("PackageLink") and not old:FindFirstChild(d.Name) then table.insert(bad, "only in the package: " .. d.Name) end
end
if #bad > 0 then return `STOPPED, nothing swapped. {#bad} of {n} differ: ` .. table.concat(bad, "; "):sub(1, 1500) end

local rec = History:TryBeginRecording("Shared animation package")
old:Destroy() -- every clip of it is in the package, compared above
new.Parent = RS
if rec then History:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
local now = RS.MovementClips
return `{n} compared: the same movement, marks and turns ({notes} get a note that no script reads). In place: {now:GetFullName()}, {#now:GetChildren() - 1} clips, package {now.PackageLink.PackageId} version {now.PackageLink.VersionNumber}`
