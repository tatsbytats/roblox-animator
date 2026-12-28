-- StarterPlayer.StarterCharacterScripts.MovementAnimations
-- Plays the clips in ReplicatedStorage.MovementClips on the local character.
-- They outrank the default Animate script (Core priority), which still handles climb, swim, sit and emotes.
-- Hold Left Ctrl to walk.
--
-- Temporary clip ids only work in Studio. For the live game, publish each clip and put its
-- "rbxassetid://..." in an "AssetId" attribute on the matching clip.
local AnimationClipProvider = game:GetService("AnimationClipProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local WALK_SPEED = 6
local WALK_RUN_SWITCH = 11 -- studs/s
local MOVING = 0.75
local JUMP_TO_FALL = 0.40 -- start blending into Fall just before Jump ends

local character = script.Parent
local humanoid = character:WaitForChild("Humanoid") :: Humanoid
local root = character:WaitForChild("HumanoidRootPart") :: BasePart
local animator = humanoid:WaitForChild("Animator") :: Animator
local clips = ReplicatedStorage:WaitForChild("MovementClips")
if humanoid.RigType ~= Enum.HumanoidRigType.R15 then return end

-- Joint angles fit any avatar, but hip movement is in studs: scale it to this avatar's leg
-- height, or the feet leave the floor when the body squashes.
local scale = humanoid.HipHeight / 2
local function fitted(clip: Instance): KeyframeSequence
	local copy = clip:Clone() :: KeyframeSequence
	for _, pose in copy:GetDescendants() do
		if pose:IsA("Pose") then pose.CFrame = pose.CFrame.Rotation + pose.CFrame.Position * scale end
	end
	return copy
end

local tracks: { [string]: AnimationTrack } = {}
local authoredSpeed: { [string]: number } = {}
for _, name in { "Idle", "Walk", "Run", "Jump", "Fall", "Land" } do
	local clip = clips:WaitForChild(name)
	local id = clip:GetAttribute("AssetId")
	if not id then
		if not RunService:IsStudio() then
			warn("MovementAnimations: " .. name .. " has no AssetId, using the default animations")
			return
		end
		id = AnimationClipProvider:RegisterAnimationClip(fitted(clip))
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	tracks[name] = animator:LoadAnimation(animation)
	authoredSpeed[name] = clip:GetAttribute("AuthoredSpeed") or 0
end

local current: string? = nil
local function switch(name: string?, fade: number)
	if current == name then return end
	local old = if current then tracks[current] else nil
	local new = if name then tracks[name] else nil
	if new then
		new:Play(fade)
		-- Walk and Run share the same step order, so keep the same foot forward.
		if old and authoredSpeed[name :: string] > 0 and authoredSpeed[current :: string] > 0 and old.Length > 0 then
			new.TimePosition = old.TimePosition / old.Length * new.Length
		end
	end
	if old then old:Stop(fade) end
	current = name
end

local GROUND = {
	[Enum.HumanoidStateType.Running] = true, [Enum.HumanoidStateType.RunningNoPhysics] = true, [Enum.HumanoidStateType.Landed] = true,
}
local AIR = { [Enum.HumanoidStateType.Jumping] = true, [Enum.HumanoidStateType.Freefall] = true }

local wasInAir = false
local connections = {}
table.insert(connections, humanoid.StateChanged:Connect(function(_, state)
	if state == Enum.HumanoidStateType.Jumping then
		current = if current == "Jump" then nil else current -- allow a quick second jump to restart it
		switch("Jump", 0.05)
	end
end))

table.insert(connections, RunService.PreAnimation:Connect(function()
	local state = humanoid:GetState()
	local v = root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	local moving = speed > MOVING and humanoid.MoveDirection.Magnitude > 0 -- released keys go straight to Idle

	if AIR[state] then
		wasInAir = true
		local jump = tracks.Jump
		if current ~= "Jump" or not jump.IsPlaying or jump.TimePosition >= JUMP_TO_FALL then
			switch("Fall", if current == "Jump" then 0.12 else 0.2)
		end
	elseif GROUND[state] then
		if wasInAir then
			wasInAir = false
			if not moving then switch("Land", 0.04) end
		end
		if current == "Land" and tracks.Land.IsPlaying and not moving then return end
		if moving then
			local gait = if speed < WALK_RUN_SWITCH then "Walk" else "Run"
			switch(gait, if current == "Land" then 0.1 else 0.15)
			-- Match step rate to ground speed so planted feet do not slide.
			tracks[gait]:AdjustSpeed(speed / (authoredSpeed[gait] * scale))
		else
			switch("Idle", if current == "Land" then 0.1 else 0.2)
		end
	else
		wasInAir = false
		switch(nil, 0.15) -- climbing, swimming, sitting: default Animate takes over
	end
end))

local normalSpeed = humanoid.WalkSpeed
table.insert(connections, UserInputService.InputBegan:Connect(function(input, typing)
	if input.KeyCode == Enum.KeyCode.LeftControl and not typing then
		normalSpeed = humanoid.WalkSpeed
		humanoid.WalkSpeed = WALK_SPEED
	end
end))
table.insert(connections, UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.LeftControl then humanoid.WalkSpeed = normalSpeed end
end))

script.Destroying:Connect(function()
	for _, c in connections do c:Disconnect() end
end)
