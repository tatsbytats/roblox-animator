-- FILM PLACE, server side, in Play. The enemies are run by a copy of the game's own SaltlineRoam (walking, turning, choosing, attacking);
-- the people are noob rigs only. `S` is the director's handle.
assert(game.PlaceId==0 or game.PlaceId==1000005 and workspace:GetAttribute("FilmPlace"),"film place only")
local RS,SS,SSS,Players=game.ReplicatedStorage,game.ServerStorage,game.ServerScriptService,game:GetService("Players")
local S=_G.S or {} if S.off then S.off() end S={} _G.S=S
local plr=Players:GetPlayers()[1]
Players.CharacterAutoLoads=false if plr.Character then plr.Character:Destroy() end -- the signed-in avatar is never in the film
local Config,Arsenal=require(RS.Saltline.Config),require(RS.Saltline.Arsenal)
local Effect=RS.Saltline.Remotes.Effect
for _,m in Config.Mobs do if type(m)=="table" and m.Attacks and m.Attacks.Beam then m.Attacks.Beam=nil end end -- drawn by the main client script, which is not here
S.Config=Config
S.cast=workspace:FindFirstChild("CineCast") or Instance.new("Folder") S.cast.Name="CineCast" S.cast.Parent=workspace
local drones=workspace:WaitForChild("Drones")

---------------------------------------------------------------- noobs
local Y,B,G=Color3.fromRGB(245,205,48),Color3.fromRGB(13,105,172),Color3.fromRGB(164,189,71)
local function template()
	local d=Instance.new("HumanoidDescription")
	d.HeadColor,d.LeftArmColor,d.RightArmColor,d.TorsoColor,d.LeftLegColor,d.RightLegColor=Y,Y,Y,B,G,G
	d.HeightScale,d.WidthScale,d.DepthScale,d.HeadScale,d.BodyTypeScale,d.ProportionScale=1,1,1,1,0,0
	local m=Players:CreateHumanoidModelFromDescriptionAsync(d,Enum.HumanoidRigType.R15)
	for _,x in m:GetDescendants() do if x:IsA("LuaSourceContainer") or x:IsA("FaceControls") or x:IsA("WrapTarget") then x:Destroy() end end
	-- the classic head and smile
	local h=m.Head h.Transparency=1 for _,x in h:GetChildren() do if x:IsA("Decal") then x:Destroy() end end
	local c=Instance.new("Part") c.Name="ClassicHead" c.Size=Vector3.new(2,1,1) c.Color=Y c.Material=Enum.Material.SmoothPlastic c.CanCollide,c.CanQuery,c.CanTouch,c.Massless=false,false,false,true
	c.TopSurface,c.BottomSurface=Enum.SurfaceType.Smooth,Enum.SurfaceType.Smooth
	local s=Instance.new("SpecialMesh") s.MeshType=Enum.MeshType.Head s.Scale=Vector3.new(1.25,1.25,1.25) s.Parent=c
	local f=Instance.new("Decal") f.Name="face" f.Texture="rbxasset://textures/face.png" f.Face=Enum.NormalId.Front f.Parent=c
	local w=Instance.new("Weld") w.Part0,w.Part1=h,c w.Parent=c c.Parent=m
	for _,p in m:GetDescendants() do if p:IsA("MeshPart") then p.Material=Enum.Material.SmoothPlastic end end
	local hum=m.Humanoid
	hum.DisplayName="" hum.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None hum.HealthDisplayType=Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.BreakJointsOnDeath,hum.RequiresNeck=false,false hum.UseJumpPower,hum.JumpPower=true,50
	for _,st in {"Climbing","Swimming","FallingDown","Ragdoll","Seated"} do hum:SetStateEnabled(Enum.HumanoidStateType[st],false) end
	local root=m.HumanoidRootPart local pin=Instance.new("Attachment") pin.Name="Face" pin.Parent=root
	local a=Instance.new("AlignOrientation") a.Name="Face" a.Mode=Enum.OrientationAlignmentMode.OneAttachment a.Attachment0=pin a.Enabled=false a.MaxTorque=40000 a.Responsiveness=30 a.Parent=root
	return m
end
local V3=Vector3.new
local function cast(origin,vector,hitDrones,hitPlayers)
	local skip={} if not hitDrones then skip[#skip+1]=drones end if not hitPlayers then skip[#skip+1]=S.cast end
	local q=RaycastParams.new() q.FilterType=Enum.RaycastFilterType.Exclude q.FilterDescendantsInstances=skip
	if hitDrones then q.CollisionGroup="Shot" end
	return workspace:Raycast(origin,vector,q),q
end
S.people={}
local function person(m) return {Name=m.Name,Character=m,UserId=-1,Parent=Players,at={},GetAttribute=function(s,k) return s.at[k] end,SetAttribute=function(s,k,v) s.at[k]=v end,
	IsA=function() return false end,FindFirstChild=function() return nil end} end
local field={}
function S.noob(name,weapon,pos,look,o)
	S.model=S.model or template()
	S.gone(name)
	local m=S.model:Clone() m.Name=name
	local h=cast(pos,V3(0,-200,0)) if h then pos=h.Position+V3(0,3.1,0) end
	m:PivotTo(CFrame.lookAt(pos,pos+(look or Vector3.zAxis)))
	local hum=m.Humanoid hum.MaxHealth=o and o.health or 1e6 hum.Health=hum.MaxHealth
	m.Parent=S.cast
	if weapon and weapon~="" then local t=Arsenal.tool(weapon,o and o.fit or "",o and o.coat or 1) for _,p in t:GetDescendants() do if p:IsA("BasePart") then p.Anchored,p.CanCollide,p.Massless=false,false,true end end hum:EquipTool(t) end
	for _,p in m:GetDescendants() do if p:IsA("BasePart") then p.Anchored=false end end
	m.HumanoidRootPart:SetNetworkOwner(plr)
	S.people[name]=person(m)
	if not (o and o.hidden) then field[S.people[name]]=true end -- hidden: enemies do not know about them
	return m
end
function S.gone(name) local p=S.people[name] if p then field[p]=nil S.people[name]=nil if p.Character then p.Character:Destroy() end end end
function S.seen(name,on) field[S.people[name]]=on and true or nil end

---------------------------------------------------------------- what the main server script lends the enemies (the same rules, for the noobs)
local function living(p) local c=p and p.Character local h=c and c:FindFirstChildOfClass("Humanoid") local r=c and c:FindFirstChild("HumanoidRootPart")
	if h and r and h.Health>0 and c:IsDescendantOf(workspace) then return c,h,r end return nil end
local function toField(...) Effect:FireClient(plr,...) end
S.list={}
local none=function() end
local Roam=require(SSS.SaltlineRoam) local film=Roam.film
Roam.setup({hidden=function() return false end,living=living,cast=cast,groundY=function(x,z) local h=cast(Vector3.new(x,160,z),Vector3.new(0,-220,0)) return h and h.Position.Y or 0 end,
	tell=function(_,kind,...) if kind=="MobCrit" then return end end,banner=none,field=field,moving={},telegraph=none,drones=S.list,folder=drones,send=none,toField=toField,guard=function() return false end,everyone=toField})
local Fights=require(SSS.SaltlineMobFights)
S.mobs={}
-- An enemy the way free roam makes it. calm: seconds before it may fire by itself (it does everything else at once)
function S.mob(name,kind,pos,look,calm)
	local h=cast(pos,V3(0,-200,0)) if h then pos=h.Position end -- down onto the ground
	local d=film.spawn(kind,pos) local m=d.base.Parent
	local p=m:GetPivot().Position m:PivotTo(CFrame.lookAt(p,p+(look or Vector3.zAxis)))
	m:SetAttribute("Cine",name) S.mobs[name]=d d.calm=os.clock()+(calm or 0)
	return d
end
function S.fight(name,who) local d,p=S.mobs[name],S.people[who] d.target,d.alarm,d.seen,d.angry,d.angryAt=p,p,os.clock(),p,os.clock()+60 end
function S.act(name,attack,who) local d=S.mobs[name] if d and not d.busy and not d.gone then S.fight(name,who) task.spawn(Fights.run,d,attack,S.people[who]) end end
function S.hit(model,amount,who)
	for n,d in S.mobs do if d.base.Parent==model and not d.gone and not d.dead then
		d.hp-=amount d.by[S.people[who] or 1]=true d.angry,d.angryAt=S.people[who],os.clock()
		if d.hp>0 then model:SetAttribute("Health",d.hp) else d.dead=true S.list[model]=nil local at=d.base.Position Roam.fall(model,d) Roam.felled(d,at) film.mobs[model]=nil end -- and its credits fall out
		return d.hp
	end end
end
function S.clear()
	for m,d in table.clone(film.mobs) do d.dead,d.gone=true,true film.mobs[m]=nil S.list[m]=nil m:Destroy() end
	table.clear(S.mobs) for n in table.clone(S.people) do S.gone(n) end S.cast:ClearAllChildren() workspace.RoamDrops:ClearAllChildren()
end
-- SaltlineRoam's own round does this for every enemy ten times a second
local on=true S.off=function() on=false S.clear() end
task.spawn(function() while on do task.wait(0.1) for m,d in table.clone(film.mobs) do if film.mobs[m] then
	if d.calm and os.clock()<d.calm then d.nextFire=math.max(d.nextFire,d.calm) d.nextRush=math.max(d.nextRush or 0,d.calm) end
	local ok,e=pcall(film.think,d) if not ok then warn("film mob: "..tostring(e)) task.wait(.3) end end end end end)
-- from the camera side: hits, and gunfire for the falling bodies to feel
local ask=RS:FindFirstChild("CineAsk") or Instance.new("RemoteEvent") ask.Name="CineAsk" ask.Parent=RS
if _G.askLink then _G.askLink:Disconnect() end
_G.askLink=ask.OnServerEvent:Connect(function(_,what,...) if what=="hit" then S.hit(...) elseif what=="tell" then Effect:FireClient(plr,...) end end)
return "stage 2 ready"
