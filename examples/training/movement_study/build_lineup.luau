-- Lines up one copy of Workspace.Rig per animation, facing the spawn. Run in Studio's Command Bar.
-- Press Play to watch. Slow motion: change the PlaybackSpeed attribute on Workspace.AnimationLineup.
-- Re-running replaces only the AnimationLineup folder this script made.
local ORDER = { "Idle", "Walk", "Run", "Jump", "Fall", "Land" }
local SPACING, DISTANCE = 8, 24

local rig = workspace.Rig
local spawnPoint = workspace:FindFirstChildWhichIsA("SpawnLocation")
local center = if spawnPoint then spawnPoint.Position else Vector3.zero
local old = workspace:FindFirstChild("AnimationLineup")
assert(not old or old:GetAttribute("MovementStudy"), "Workspace already has another AnimationLineup")
if old then old:Destroy() end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { workspace.Baseplate }

local folder = Instance.new("Folder")
folder.Name = "AnimationLineup"
folder:SetAttribute("MovementStudy", true)
folder:SetAttribute("PlaybackSpeed", 1)
for i, name in ORDER do
	local copy = rig:Clone()
	copy.Name = "Rig_" .. name
	copy:SetAttribute("Clip", name)
	copy.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- always loaded, however far the player is
	for _, d in copy:GetDescendants() do if d:IsA("LuaSourceContainer") then d:Destroy() end end
	local root, humanoid = copy.HumanoidRootPart, copy.Humanoid
	local x, z = center.X + (i - (#ORDER + 1) / 2) * SPACING, center.Z - DISTANCE
	local floor = workspace:Raycast(Vector3.new(x, 100, z), Vector3.new(0, -200, 0), params)
	local y = (if floor then floor.Position.Y else 0) + humanoid.HipHeight + root.Size.Y / 2
	copy:PivotTo(CFrame.new(x, y, z) * CFrame.Angles(0, math.pi, 0) * root.CFrame:ToObjectSpace(copy:GetPivot()))
	root.Anchored = true
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None

	local label = Instance.new("BillboardGui")
	label.Name, label.Size, label.StudsOffsetWorldSpace, label.MaxDistance = "Label", UDim2.fromScale(5, 1.2), Vector3.new(0, 4.2, 0), 150
	label.Adornee = root
	local text = Instance.new("TextLabel")
	text.Size, text.BackgroundTransparency, text.TextScaled = UDim2.fromScale(1, 1), 1, true
	text.Text, text.TextColor3, text.TextStrokeTransparency, text.Font = name, Color3.new(1, 1, 1), 0.3, Enum.Font.GothamBold
	text.Parent = label
	label.Parent = copy
	copy.Parent = folder
end

local player = Instance.new("Script")
player.Name = "PlayLineup"
player.RunContext = Enum.RunContext.Client
player.Source = [==[
-- Loops each rig's own clip. One-shot clips (Jump, Land) hold their last pose briefly, then replay.
local AnimationClipProvider = game:GetService("AnimationClipProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HOLD = 0.6

local folder = script.Parent
local clips = ReplicatedStorage:WaitForChild("MovementClips")

local function speed()
	return math.clamp(folder:GetAttribute("PlaybackSpeed") or 1, 0, 5)
end

local function start(rig)
	local name = rig:GetAttribute("Clip")
	if not name then return end
	local clip = clips:WaitForChild(name)
	local id = clip:GetAttribute("AssetId")
	if not id then
		if not RunService:IsStudio() then return end -- temporary ids only work in Studio
		id = AnimationClipProvider:RegisterAnimationClip(clip)
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local track = rig:WaitForChild("Humanoid"):WaitForChild("Animator"):LoadAnimation(animation)
	while track.Length == 0 do task.wait() end
	local connection = folder:GetAttributeChangedSignal("PlaybackSpeed"):Connect(function() track:AdjustSpeed(speed()) end)
	rig.Destroying:Once(function() connection:Disconnect() end)
	track:Play(0, 1, speed())
	if clip.Loop then return end
	local last = track.Length - 1 / 60
	-- The game moves the body during a jump, not the clip, so add the same arc here.
	local root, humanoid = rig:WaitForChild("HumanoidRootPart"), rig:WaitForChild("Humanoid")
	local ground = root.CFrame
	local launch = if humanoid.UseJumpPower then humanoid.JumpPower else math.sqrt(2 * workspace.Gravity * humanoid.JumpHeight)
	local function arc()
		if name ~= "Jump" then return end
		local t = track.TimePosition
		root.CFrame = ground + Vector3.new(0, math.max(0, launch * t - workspace.Gravity / 2 * t * t), 0)
	end
	while rig.Parent do
		arc()
		if track.TimePosition >= last or not track.IsPlaying then
			if not track.IsPlaying then track:Play(0, 1, 0) end
			track.TimePosition = last
			track:AdjustSpeed(0)
			task.wait(HOLD)
			track.TimePosition = 0
			arc()
			track:AdjustSpeed(speed())
		end
		RunService.PreAnimation:Wait()
	end
end

for _, rig in folder:GetChildren() do
	if rig:IsA("Model") then task.spawn(start, rig) end
end
folder.ChildAdded:Connect(function(rig)
	if rig:IsA("Model") then start(rig) end
end)
]==]
player.Parent = folder
folder.Parent = workspace
game:GetService("ChangeHistoryService"):SetWaypoint("Build animation lineup")
return "lined up " .. #ORDER .. " rigs"
