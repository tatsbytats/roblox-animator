--!strict
-- Empty IDs leave the normal avatar animation system untouched.
local Players=game:GetService("Players")
local player=Players.LocalPlayer
local config=require(game:GetService("ReplicatedStorage").Shared.Config).Animations
local ids:{[string]:string}=config.Ids
local Clips={}
local current:Model?=nil
local tracks:{[string]:AnimationTrack}={}
local requested:{[string]:boolean}={}
local function reset(char:Model?)
	for _,track in tracks do
		track:Stop(.1)
		track:Destroy()
	end
	table.clear(tracks)
	table.clear(requested)
	current=char
end
local function get(name:string,priority:Enum.AnimationPriority,looped:boolean):AnimationTrack?
	local id=ids[name]
	if not id or not string.match(id,"^[1-9]%d*$") then return nil end
	local char=player.Character
	if current~=char then reset(char) end
	if not char or not char:IsDescendantOf(workspace) then return nil end
	if requested[name] then return tracks[name] end
	local h=char:FindFirstChildOfClass("Humanoid")
	if not h or h.RigType~=Enum.HumanoidRigType.R15 then return nil end
	local animator=h:FindFirstChildOfClass("Animator")
	if not animator then return nil end
	requested[name]=true
	local asset=Instance.new("Animation")
	asset.AnimationId="rbxassetid://"..id
	local ok,track=pcall(function() return animator:LoadAnimation(asset) end)
	asset:Destroy()
	if not ok then return nil end
	if current~=char then track:Destroy() return nil end
	track.Looped=looped
	track.Priority=priority
	tracks[name]=track
	return track
end
function Clips.action(name:string):boolean
	local track=get(name,Enum.AnimationPriority.Action2,false)
	if not track then return false end
	track:Play(.05)
	return track.Length>0
end
function Clips.update(active:boolean)
	local char=player.Character
	if current~=char then reset(char) end
	local h=char and char:FindFirstChildOfClass("Humanoid")
	local root=h and h.RootPart
	local moving=""
	local rate=1
	local hold=false
	if active and char and h and root and h.Health>0 then
		hold=char:FindFirstChild("HeldItem")~=nil
		if h:GetState()==Enum.HumanoidStateType.Running and h.FloorMaterial~=Enum.Material.Air then
			local v=root.AssemblyLinearVelocity
			local speed=Vector3.new(v.X,0,v.Z).Magnitude
			if speed<.5 or h.MoveDirection.Magnitude<.05 then moving="Idle"
			elseif speed<(config.WalkSpeed+config.RunSpeed)/2 then moving="Walk" rate=speed/config.WalkSpeed
			else moving="Run" rate=speed/config.RunSpeed end
		end
	end
	for _,name in {"Idle","Walk","Run","Weapon_Hold"} do
		local held=name=="Weapon_Hold"
		if name==moving or (held and hold) then
			local priority=if held then Enum.AnimationPriority.Action elseif name=="Idle" then Enum.AnimationPriority.Idle else Enum.AnimationPriority.Movement
			local track=get(name,priority,true)
			if track then
				if not track.IsPlaying then track:Play(.12) end
				track:AdjustSpeed(if held then 1 else math.clamp(rate,.5,1.6))
			end
		else
			local track=tracks[name]
			if track and track.IsPlaying then track:Stop(.12) end
		end
	end
end
player.CharacterRemoving:Connect(function(char)
	if current==char then reset(nil) end
end)
return Clips
