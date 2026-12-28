-- Workspace.MeleeFloor.Bullets (Script, RunContext = Client). Studio only: does nothing in the live game.
-- Fires real guns, with their real speed and rate, at the Demo_ figures holding the Breakwater, and lets them knock the bullets away.
-- Slow motion: the keys [ and ] while you stand on the floor.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end
local Players = game:GetService("Players")
local AnimationClipProvider = game:GetService("AnimationClipProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local area = script.Parent
local floor = area:WaitForChild("Floor") :: BasePart
local clips = ReplicatedStorage:WaitForChild("MovementClips")
local Saltline = ReplicatedStorage:WaitForChild("Saltline")
local DeflectFX = require(area:WaitForChild("DeflectFX")) :: any
local Config = require(Saltline:WaitForChild("Config")) :: any
local MuzzleFX = require(Saltline:WaitForChild("MuzzleFX")) :: any
local Sounds = require(Saltline:WaitForChild("Sounds")) :: any
-- rounds in a row, and the rest after them
local PATTERN = { Single = { 1, 1.05 }, Burst = { 14, 1.6 }, Walk = { 10, 1.5 }, Heavy = { 1, 2.6 }, Break = { 12, 3.0 } }
local AHEAD = 3.3 -- studs in front of the figure where the bullet stops, as far as you can see

local function eye(): Vector3? local me = Players.LocalPlayer.Character return me and me:GetPivot().Position end
local function near(): boolean local at = eye() return at ~= nil and (at - floor.Position).Magnitude < 260 end
local function speed(): number return area:GetAttribute("PlaybackSpeed") or 1 end
local function wait(seconds: number) while seconds > 0 do seconds -= RunService.Heartbeat:Wait() * speed() end end

local demos = {}
local function start(rig: Model)
	local kind, gunName = rig:GetAttribute("Shots") :: string, rig:GetAttribute("Kind") :: string
	local gun = area:WaitForChild("Shooter_" .. kind) :: Model
	local muzzle = gun:FindFirstChild("Muzzle", true) :: Attachment
	local animator = rig:WaitForChild("Humanoid"):WaitForChild("Animator") :: Animator
	local root = rig:WaitForChild("HumanoidRootPart") :: BasePart
	local spec = Config.Weapons[gunName]
	local tracks = {}
	local function track(name: string): AnimationTrack
		if not tracks[name] then
			local a = Instance.new("Animation")
			a.AnimationId = AnimationClipProvider:RegisterAnimationClip(clips:WaitForChild(name) :: KeyframeSequence)
			tracks[name] = animator:LoadAnimation(a)
		end
		return tracks[name]
	end
	local d = { root = root, tracks = tracks, kick = 0, gun = gun, rest = gun:GetPivot() }
	table.insert(demos, d)
	for _, n in { "Cut1", "Cut2", "Cut3", "Cut4", "CutHeavy", "CutBreak" } do track("Breakwater" .. n .. (if kind == "Walk" then "Up" else "")) end
	local guard, idle = track("BreakwaterGuard"), track("SwordIdle")
	idle.Priority = Enum.AnimationPriority.Movement -- below the guard, or the two are mixed half and half
	idle:Play(0) guard:Play(0)
	if kind == "Walk" then track("GunForward"):Play(0) end
	local now: AnimationTrack? = nil
	local take = DeflectFX.guard(rig, function(clip: string, fade: number, from: number)
		local t = track(clip .. (if kind == "Walk" then "Up" else ""))
		if now and now ~= t then now:Stop(0.05 / speed()) end
		t:Play(fade / speed(), 1, speed())
		t.TimePosition = from
		now = t
	end)
	local pattern = PATTERN[kind]
	local flight = (gun:GetPivot().Position - root.Position).Magnitude / spec.Velocity
	local lead = math.max(DeflectFX.CROSS, flight)
	while rig.Parent do
		if not near() then task.wait(0.5) continue end
		for shot = 1, pattern[1] do
			local me = eye()
			local loud = d.loud == true and me ~= nil
			local to = Vector3.zero
			take(function(cut)
				-- the gun turns so that its barrel, and so the bullet, points at this spot on him
				local spot = root.Position + Vector3.new(0, cut.high - 3, 0)
				d.rest = CFrame.lookAt(d.rest.Position, spot)
				gun:PivotTo(d.rest)
				local from = muzzle.WorldPosition
				local way = (spot - from).Unit
				to = spot - way * AHEAD
				return from, way
			end, nil, (if kind == "Heavy" then "Heavy" elseif kind == "Break" and shot == pattern[1] then "Break" else nil), lead, not loud)
			DeflectFX.later(lead - flight, function()
				d.kick = 1
				MuzzleFX.shot(spec, muzzle)
				DeflectFX.shot(muzzle.WorldPosition, to, spec.Velocity, spec.Class == "Heavy")
				if loud then Sounds.shot(gunName, false, muzzle.WorldPosition) end
			end)
			if kind == "Break" and shot == pattern[1] then
				guard:Stop(0.1) -- tired: his ordinary ready pose until the guard is back
				wait(pattern[2])
				guard:Play(0.15)
				wait(0.8)
			elseif shot < pattern[1] then
				wait(spec.Interval or 0.12)
			else
				wait(pattern[2])
			end
		end
	end
end

local begun = false
RunService.PreAnimation:Connect(function(dt)
	if not near() then return end
	if not begun then
		begun = true
		for _, rig in area:GetChildren() do if rig:IsA("Model") and rig:GetAttribute("Shots") then task.spawn(start, rig) end end
	end
	local at, best, who = eye() :: Vector3, 55, nil
	DeflectFX.tempo = speed()
	for _, d in demos do
		d.loud = false
		local far = (d.root.Position - at).Magnitude
		if far < best then best, who = far, d end
		for _, t in d.tracks do if t.IsPlaying and t.Speed ~= speed() then t:AdjustSpeed(speed()) end end
		if d.kick > 0 then
			d.kick = math.max(0, d.kick - dt * speed() * 11)
			d.gun:PivotTo(d.rest * CFrame.new(0, 0, 0.22 * d.kick))
		end
	end
	if who then who.loud = true end -- only the nearest one is heard
end)
