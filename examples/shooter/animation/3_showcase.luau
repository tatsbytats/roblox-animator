-- Installs showcase.client.luau (generated copy below) as Workspace.AnimationRoom.Showcase.
local room = assert(workspace:FindFirstChild("AnimationRoom"), "run 1_room.luau first")
local old = room:FindFirstChild("Showcase") if old then old:Destroy() end
local s = Instance.new("Script")
s.Name, s.RunContext = "Showcase", Enum.RunContext.Client
s.Source = [==[-- Workspace.AnimationRoom.Showcase (Script, RunContext = Client). Studio only: does nothing in the live game.
-- Every rig loops the clip named in its "Clip" attribute. Moves with a TravelDistance really travel, then return.
--   P      go to the animation room / back to the arena
--   [  ]   slower / faster (the room's "PlaybackSpeed" attribute; a rig's own "PlaybackSpeed" multiplies it)
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end
local AnimationClipProvider = game:GetService("AnimationClipProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local room = script.Parent
local clips = ReplicatedStorage:WaitForChild("MovementClips")
local PAUSE = 0.6 -- seconds between repeats of a move
local SPEEDS = { 0.1, 0.25, 0.5, 1, 1.5 }

local function load(animator: Animator, name: string): AnimationTrack
	local clip = clips:WaitForChild(name)
	local animation = Instance.new("Animation")
	animation.AnimationId = clip:GetAttribute("AssetId") or AnimationClipProvider:RegisterAnimationClip(clip)
	return animator:LoadAnimation(animation)
end

-- Linear read of the Travel curve stored on the clip: 0..1 of the clip -> 0..1 of the distance
local function along(sequence: NumberSequence, x: number): number
	local keys = sequence.Keypoints
	for i = 2, #keys do
		if x <= keys[i].Time then
			local a, b = keys[i - 1], keys[i]
			return a.Value + (b.Value - a.Value) * (x - a.Time) / (b.Time - a.Time)
		end
	end
	return keys[#keys].Value
end

local function speedOf(rig: Instance): number
	return (room:GetAttribute("PlaybackSpeed") or 1) * (rig:GetAttribute("PlaybackSpeed") or 1)
end

local function show(rig: Model)
	local animator = rig:WaitForChild("Humanoid"):WaitForChild("Animator") :: Animator
	local root = rig:WaitForChild("HumanoidRootPart") :: BasePart
	local home = root.CFrame
	local idle = load(animator, rig:GetAttribute("Under") or "Idle") -- legs-only clips keep a gun pose on top
	idle.Looped = true
	idle:Play(0)

	local name, clip, track, rest = nil, nil, nil, 0
	return function(dt: number)
		local speed = speedOf(rig)
		idle:AdjustSpeed(speed)
		if rig:GetAttribute("Clip") ~= name then -- also runs when you type another clip name in Properties
			if track then track:Stop(0.1) end
			name, rest, track = rig:GetAttribute("Clip"), PAUSE, nil
			clip = clips:FindFirstChild(name)
			root.CFrame = home
			if clip and name ~= "Idle" then track = load(animator, name) end
		end
		if not track or track.Length == 0 then return end
		if track.IsPlaying then
			track:AdjustSpeed(speed)
			local travel = clip:GetAttribute("Travel")
			if travel then
				local x = along(travel, math.clamp(track.TimePosition / track.Length, 0, 1))
				root.CFrame = home * CFrame.new(0, 0, -x * clip:GetAttribute("TravelDistance"))
			end
		else
			rest -= dt * speed
			if rest <= 0 then
				rest = PAUSE
				root.CFrame = home
				track:Play(0.05, 1, speed)
			end
		end
	end
end

local steps = {}
for _, rig in room:GetChildren() do
	if rig:IsA("Model") then table.insert(steps, show(rig)) end
end
local update = RunService.PreAnimation:Connect(function(dt)
	for _, step in steps do step(dt) end
end)

local context = Instance.new("InputContext")
context.Name = "AnimationRoomKeys"
local function key(name: string, code: Enum.KeyCode, pressed: () -> ())
	local action = Instance.new("InputAction")
	action.Name, action.Type, action.Parent = name, Enum.InputActionType.Bool, context
	local binding = Instance.new("InputBinding")
	binding.KeyCode, binding.Parent = code, action
	action.Pressed:Connect(pressed)
end
local function changeSpeed(by: number)
	local at = table.find(SPEEDS, room:GetAttribute("PlaybackSpeed")) or 4
	room:SetAttribute("PlaybackSpeed", SPEEDS[math.clamp(at + by, 1, #SPEEDS)])
end
key("Visit", Enum.KeyCode.P, function()
	local character = Players.LocalPlayer.Character
	if not character then return end
	local floor = room:WaitForChild("Floor") :: BasePart
	local spawn = workspace:FindFirstChildWhichIsA("SpawnLocation")
	local here = (character:GetPivot().Position - floor.Position).Magnitude < 200
	if here and spawn then
		character:PivotTo(spawn.CFrame * CFrame.new(0, 5, 0))
	else
		character:PivotTo(room:GetPivot() * CFrame.new(0, 4, 32))
	end
end)
key("Slower", Enum.KeyCode.LeftBracket, function() changeSpeed(-1) end)
key("Faster", Enum.KeyCode.RightBracket, function() changeSpeed(1) end)
context.Parent = script

script.Destroying:Connect(function() update:Disconnect() end)
]==]
s.Parent = room
return "installed, " .. #s.Source .. " characters"
