-- SALTLINE first aid, as everyone sees it (this player's screen): whoever puts on a bandage or uses the medkit holds the roll, the case, the pad
-- and the can (Saltline.AidProps), and their weapon hangs on the body meanwhile. The hands move by the clips Bandage and Medkit, which
-- MovementAnimations plays for you and SaltlineBots for the bots: as long as one plays, this follows it.
-- On the body, on this screen only:  HandsFull  true while the hands are busy with it: the weapon is out of them (SaltlineGear wears it)
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local root = RS:WaitForChild("Saltline")
local Config = require(root:WaitForChild("Config"))
local AidProps = require(root:WaitForChild("AidProps"))
local clips = RS:WaitForChild("MovementClips")

local FAR = 260 -- studs: further away nobody sees what the hands hold
local KNOWN = {} -- the digits of a clip's id = { kind, lying }
for _, kind in { "Bandage", "Medkit" } do
	for _, lying in { false, true } do
		local id = clips:WaitForChild(kind .. (if lying then "Prone" else "")):GetAttribute("AssetId")
		if id then KNOWN[id:match("%d+")] = { kind, lying } end
	end
end

local function playing(body)
	local hum = body:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum.Health > 0 and hum:FindFirstChildOfClass("Animator")
	local best, is, most = nil, nil, 0.01
	for _, track in animator and animator:GetPlayingAnimationTracks() or {} do
		local what = track.Animation and KNOWN[track.Animation.AnimationId:match("%d+") or ""]
		if what and track.WeightTarget > most then best, is, most = track, what, track.WeightTarget end
	end
	return best, is
end

-- The weapon out of the hand. What was seen of it, and how it was
local function putAway(body, tool)
	local hidden = {}
	for _, d in tool and tool:GetDescendants() or {} do
		if d:IsA("BasePart") or d:IsA("Decal") then
			hidden[d] = d.Transparency
			d.Transparency = 1
		elseif d:IsA("Light") or d:IsA("Beam") or d:IsA("ParticleEmitter") then -- a lamp or a laser under the barrel
			hidden[d] = d.Enabled
			d.Enabled = false
		end
	end
	body:SetAttribute("HandsFull", true)
	return hidden
end
local function takeUp(body, hidden)
	for d, was in hidden do
		if d:IsA("BasePart") or d:IsA("Decal") then
			if d.Transparency == 1 then d.Transparency = was end
		elseif not d.Enabled then
			d.Enabled = was
		end
	end
	body:SetAttribute("HandsFull", nil)
end

local busy = {} -- [player or bot] = what is shown on them
local function rest(b)
	if b.prop then b.prop.stop() end
	if b.hidden then takeUp(b.body, b.hidden) end
	b.prop, b.hidden, b.tool, b.is = nil, nil, nil, nil
end
local function step()
	for who, b in busy do
		local healing = who:GetAttribute("Healing")
		local body = if who:IsA("Player") then who.Character else who
		if b.body ~= body or not body or not body.Parent then
			if b.body then rest(b) end
			b.body = body
			if not body or not body.Parent or not healing then busy[who] = nil end
			continue
		end
		local track, is = playing(body)
		if not healing or not track then -- over, broken off, or the hands are needed for something else for a moment
			rest(b)
			if not healing then busy[who] = nil end
			continue
		end
		local tool = body:FindFirstChildOfClass("Tool")
		if not b.hidden or tool ~= b.tool then -- also when they take another weapon meanwhile
			if b.hidden then takeUp(body, b.hidden) end
			b.hidden, b.tool = putAway(body, tool), tool
		end
		-- Someone else's clip may have been taken up again in the middle: here it would begin at the start
		local due = os.clock() - b.since
		if who ~= Players.LocalPlayer and due < track.Length and math.abs(track.TimePosition - due) > 0.6 then track.TimePosition = due end
		local seen = (body:GetPivot().Position - workspace.CurrentCamera.CFrame.Position).Magnitude < FAR
		if b.is ~= is or not seen then -- lay down or got up halfway: the same moment, with the case on the ground
			if b.prop then b.prop.clear() end
			b.prop, b.is = if seen then AidProps.new(body, is[1], is[2]) else nil, if seen then is else nil
		end
		if b.prop then b.prop.step(track.TimePosition) end
	end
end

local function follow(who)
	local function begin()
		if not who:GetAttribute("Healing") or not Config.Aid[who:GetAttribute("HealingWith") or ""] then return end
		local b = busy[who]
		if b then rest(b) else b = {} busy[who] = b end
		b.since = os.clock()
	end
	who:GetAttributeChangedSignal("Healing"):Connect(begin)
	begin()
end
Players.PlayerAdded:Connect(follow)
Players.PlayerRemoving:Connect(function(who)
	if busy[who] then rest(busy[who]) end
	busy[who] = nil
end)
for _, who in Players:GetPlayers() do follow(who) end
task.spawn(function()
	local bots = workspace:WaitForChild("Bots", math.huge)
	bots.ChildAdded:Connect(follow)
	bots.ChildRemoved:Connect(function(who)
		if busy[who] then rest(busy[who]) end
		busy[who] = nil
	end)
	for _, who in bots:GetChildren() do follow(who) end
end)
RunService.PostSimulation:Connect(step)
