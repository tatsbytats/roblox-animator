-- FILM PLACE, client side, in Play.
-- 1. Actors: noob rigs that walk by physics and are animated by the game's own rules (SaltlineBots.animate, Slide, Roll, GunAim) with the game's clips.
-- 2. C.capture: everything that lives (people, enemies, wrecks) is written down 60 times a second while the game's own scripts move it.
-- 3. C.shot: plays that again with doubles on a fixed 30 a second grid, so a recording can lose no movement and every camera sees the same action.
assert(game.PlaceId==0 or game.PlaceId==1000005 and workspace:GetAttribute("FilmPlace"),"film place only")
local RunService,RS,UIS=game:GetService("RunService"),game.ReplicatedStorage,game:GetService("UserInputService")
if _G.C and _G.C.off then _G.C.off() end
local C={actors={},takes={},t=0,links={}} _G.C=C
local V,CF=Vector3.new,CFrame.new C.V,C.CF=V,CF
local me=game.Players.LocalPlayer C.exposure=game.Lighting.ExposureCompensation
local cast,drones=workspace:WaitForChild("CineCast"),workspace:WaitForChild("Drones")
local ask,fxE,Effect=RS:WaitForChild("CineAsk"),RS:WaitForChild("CineFX"),RS.Saltline.Remotes.Effect
local Config=require(RS.Saltline.Config)
local Slide,Roll=require(RS.Saltline.Slide),require(RS.Saltline.Roll)
local GunAim,Tracers,MuzzleFX,HitFX,DeathFX,BloodFX=require(RS.Saltline.GunAim),require(RS.Saltline.Tracers),require(RS.Saltline.MuzzleFX),require(RS.Saltline.HitFX),require(RS.Saltline.DeathFX),require(RS.Saltline.BloodFX)
C.Config,C.DeathFX=Config,DeathFX
local function link(ev,f) C.links[#C.links+1]=ev:Connect(f) end
local flatV=V(1,0,1) local function flat(v) return v*flatV end
function C.ease(x) x=math.clamp(x,0,1) return x*x*(3-2*x) end
function C.lin(t,a,b) return math.clamp((t-a)/(b-a),0,1) end
function C.noise(t,s) return V(math.noise(t,s,.3),math.noise(t,s+9,.7),math.noise(t,s+21,.1)) end
local only=RaycastParams.new() only.FilterType=Enum.RaycastFilterType.Include only.FilterDescendantsInstances={workspace.Terrain,workspace.Map}
function C.ground(x,z,from) local h=workspace:Raycast(V(x,from or 60,z),V(0,-200,0),only) return h and h.Position.Y or 0 end

---------------------------------------------------------------- clips
local ACP=game:GetService("AnimationClipProvider") local ids=C.ids or {} C.ids=ids
local function idOf(name)
	if ids[name] then return ids[name] end
	local from=RS.FilmClips:FindFirstChild(name) or error("no clip "..name)
	local k=from:Clone() for _,p in k:GetDescendants() do if p.Name=="Handle" then p:Destroy() end end
	ids[name]=ACP:RegisterAnimationClip(k) return ids[name]
end
local function strideOf(name) local c=RS.FilmClips:FindFirstChild(name) return c and c:GetAttribute("AuthoredSpeed") or RS.MovementClips:FindFirstChild(name) and RS.MovementClips[name]:GetAttribute("AuthoredSpeed") or 0 end

---------------------------------------------------------------- people
local HOLD={M4A1="Rifle",AK47="Rifle",SCARL="Rifle",AUG="Rifle",MP5="Smg",P90="Smg",Vector="Smg",Uzi="Smg",Remington870="Shotgun",DoubleBarrel="Shotgun",AWM="Sniper",SVD="Sniper",M249="Lmg",Katana="Katana"}
local SHOTS={M4A1="M4",AK47="AK",MP5="MP5",Remington870="Pump",M249="M249",AWM="AWM"}
local LEGS={"GunForward","GunBack","GunRight","GunLeft"}
local Actor={} Actor.__index=Actor
function C.actor(name)
	local m=cast:WaitForChild(name,8) assert(m,"no actor "..name)
	local a=C.actors[name] if a and a.model==m then return a end
	a=setmetatable({name=name,model=m,root=m:WaitForChild("HumanoidRootPart"),hum=m:WaitForChild("Humanoid"),tracks={},weights={},speeds={},phase=0,up=0,pace=25},Actor)
	a.face=a.root:WaitForChild("Face") if not a.face:IsA("AlignOrientation") then a.face=a.root:FindFirstChildOfClass("AlignOrientation") end
	a.animator=a.hum:WaitForChild("Animator")
	local t0=os.clock() while not m:FindFirstChildOfClass("Tool") and os.clock()-t0<1 do task.wait() end
	a.tool=m:FindFirstChildOfClass("Tool") a.spec=a.tool and Config.held(a.tool)
	a.set=a.tool and (HOLD[a.tool.Name] or (Config.Weapons[a.tool.Name].Slot=="Secondary" and "Pistol")) or ""
	a.shots=a.tool and (SHOTS[a.tool.Name] or a.set) a.blade=a.set=="Katana" or a.set==""
	a.muzzle=a.tool and a.tool:FindFirstChild("Muzzle",true)
	local need={} local P=a.set
	if a.blade then need={P.."Idle",P.."Walk",P.."Run"} if P=="Katana" then for _,n in {"KatanaFall","KatanaSlide","KatanaDive","KatanaSlash1","KatanaSlash2","KatanaSlash3","KatanaSlash1Up","KatanaSlash2Up","KatanaSlash3Up","KatanaDraw"} do need[#need+1]=n end end
	else for _,n in {"Idle","Walk","Run","Aim","AimUp","AimDown"} do need[#need+1]=P..n end for _,n in LEGS do need[#need+1]=n end need[#need+1]="GunAir"
		for _,n in {"Slide","Dive"} do if RS.FilmClips:FindFirstChild(P..n) then need[#need+1]=P..n end end need[#need+1]="SlideLegs"
		for _,n in {"Fire","FireUp","FireDown"} do if RS.FilmClips:FindFirstChild(a.shots..n) then need[#need+1]=a.shots..n end end end
	for _,n in need do local an=Instance.new("Animation") an.AnimationId=idOf(n) a.tracks[n]=a.animator:LoadAnimation(an) a.speeds[n]=strideOf(n)*a.hum.HipHeight/2 end
	t0=os.clock() for _,n in need do while a.tracks[n].Length==0 and os.clock()-t0<8 do task.wait() end end
	a.stepped=os.clock() C.actors[name]=a a:blend(P.."Idle",1,0)
	return a
end
function Actor:blend(name,w,fade)
	local old,t=self.weights[name] or 0,self.tracks[name] if not t then return end
	if w<.03 then w=0 end if w==old or w>0 and old>0 and math.abs(w-old)<.06 then return end
	self.weights[name]=w
	if w==0 then t:Stop(fade) elseif old==0 then t:Play(fade,w) if self.speeds[name]>0 then t.TimePosition=self.phase*t.Length end else t:AdjustWeight(w,fade) end
end
local function spot(x) if type(x)=="function" then x=x() end if typeof(x)=="Instance" then x=x:IsA("Model") and x:GetPivot().Position or x.Position end return x end
-- the way SaltlineBots and MovementAnimations blend their clips
function Actor:animate(dt)
	local v=flat(self.root.AssemblyLinearVelocity) local speed=v.Magnitude local P=self.set
	local air=self.hum.FloorMaterial==Enum.Material.Air local moving=speed>1.5 and not air
	local aim=self.aimAt and spot(self.aimAt) local running=moving and speed>18 and not aim local walking=moving and not running
	if self.act then self:stepAct(dt,moving) end
	local busy=self.act and not self.act.split
	if self.blade then
		local lead=self.tracks[P..(running and "Run" or "Walk")] local rate=lead.Length>0 and speed/math.max(self.speeds[P..(running and "Run" or "Walk")],1)/lead.Length or 0
		self.phase=(self.phase+dt*rate)%1
		self:blend(P.."Idle",(busy or moving) and 0 or 1,.18) self:blend(P.."Walk",not busy and walking and 1 or 0,.15) self:blend(P.."Run",not busy and running and 1 or 0,.15)
		for _,n in {P.."Walk",P.."Run"} do local t=self.tracks[n] if (self.weights[n] or 0)>0 and math.abs(t.Speed-rate*t.Length)>.05 then t:AdjustSpeed(rate*t.Length) end end
		return
	end
	local run=P.."Run" local lead=self.tracks[running and run or "GunForward"] local rate=lead.Length>0 and speed/math.max(self.speeds[running and run or "GunForward"],1)/lead.Length or 0
	self.phase=(self.phase+dt*rate)%1
	local on,up=aim and 1 or 0,0
	if aim then local gap=aim-self.root.Position-V(0,1.5,0) up=math.clamp(math.deg(math.atan2(gap.Y,flat(gap).Magnitude))/50,-1,1) end self.up=up
	local k=busy and 0 or 1
	self:blend(P.."Idle",k*(walking and 0 or running and 0 or 1-on),.18) self:blend(P.."Walk",k*(walking and 1-on or 0),.18)
	local r=aim and .12 or .18 self:blend(P.."Aim",k*on*(1-math.abs(up)),r) self:blend(P.."AimUp",k*on*math.max(up,0),r) self:blend(P.."AimDown",k*on*math.max(-up,0),r)
	self:blend("GunAir",air and k or 0,.12) self:blend(run,running and k or 0,.15)
	if self.act then k=0 end
	local way=walking and self.root.CFrame:VectorToObjectSpace(v) or Vector3.zero local sum=math.max(math.abs(way.X)+math.abs(way.Z),.01)
	self:blend("GunForward",k*math.max(-way.Z,0)/sum,.15) self:blend("GunBack",k*math.max(way.Z,0)/sum,.15) self:blend("GunRight",k*math.max(way.X,0)/sum,.15) self:blend("GunLeft",k*math.max(-way.X,0)/sum,.15)
	for _,n in {run,P.."Walk","GunForward","GunBack","GunRight","GunLeft"} do local t=self.tracks[n] if (self.weights[n] or 0)>0 and self.speeds[n]>0 and math.abs(t.Speed-rate*t.Length)>.05 then t:AdjustSpeed(rate*t.Length) end end
end
-- where they go: waypoints one after another, at this speed
function Actor:go(points,pace,done) self.path,self.i,self.pace,self.done=points,1,pace or self.pace,done end
function Actor:stop() self.path=nil end
function Actor:look(x) self.aimAt=x end             -- guns up at this (a place, a part, a function); nil: guns down
function Actor:turn(x) self.lookAt=x end            -- faces this without raising the gun
function Actor:step(dt)
	local dir=Vector3.zero
	if self.path then
		local p=self.path[self.i] local gap=flat(p-self.root.Position)
		while gap.Magnitude<1.6 do self.i+=1 p=self.path[self.i] if not p then break end gap=flat(p-self.root.Position) end
		if p then dir=gap.Unit else self.path=nil if self.done then task.spawn(self.done) end end
	end
	self.wish=dir self.hum.WalkSpeed=self.pace self.hum:Move(dir)
	local look=self.aimAt and spot(self.aimAt) or self.lookAt and spot(self.lookAt)
	if self.act then look=self.act.dir and self.root.Position+self.act.dir*10 end
	self.hum.AutoRotate=not look self.face.Enabled=look~=nil
	if look then local f=flat(look-self.root.Position) if f.Magnitude>.1 then self.face.CFrame=CFrame.lookAt(Vector3.zero,f) end end
end
-- a slide or a dive, driven by the game's own modules
function Actor:start(kind)
	local name=self.set..kind local t=self.tracks[name] if not t or self.act then return end
	local dir=flat(self.root.AssemblyLinearVelocity) dir=dir.Magnitude>1 and dir.Unit or flat(self.root.CFrame.LookVector).Unit
	local s=kind=="Slide" and Slide.new(self.root,dir) or Roll.new(self.root,dir)
	local at=self.root:FindFirstChild("RootAttachment") or Instance.new("Attachment",self.root)
	local p=Instance.new("LinearVelocity") p.Attachment0,p.RelativeTo,p.VelocityConstraintMode=at,Enum.ActuatorRelativeTo.World,Enum.VelocityConstraintMode.Plane
	p.PrimaryTangentAxis,p.SecondaryTangentAxis=Vector3.xAxis,Vector3.zAxis p.PlaneVelocity=Vector2.new(dir.X,dir.Z)*s.speed p.MaxForce=self.root.AssemblyMass*(kind=="Slide" and 600 or 3000) p.Parent=self.root
	t:Play(.06) self.act={kind=kind,name=name,track=t,s=s,push=p,dir=dir}
end
function Actor:jump(up) self.hum.JumpPower=up or 50 self.hum.Jump=true end
function Actor:play(name,rate,w) local t=self.tracks[name] t:Play(.1,w or 1,rate or 1) return t end
function Actor:slide() self:start("Slide") end
function Actor:dive() self:start("Dive") end
function Actor:finish(fade) local a=self.act if not a then return end self.act=nil a.push:Destroy() a.track:Stop(fade) if a.split then self.tracks.SlideLegs:Stop(fade) end if a.kind=="Slide" then Slide.stop() else Roll.stop() end end
function Actor:stepAct(dt,moving)
	local a=self.act local t=a.track.TimePosition if a.track.Length==0 then return end
	if not a.track.IsPlaying and not a.split then return self:finish(0) end if a.split then t=self.tracks.SlideLegs.TimePosition if not self.tracks.SlideLegs.IsPlaying then return self:finish(0) end end
	local speed,rate if a.kind=="Slide" then speed,rate=Slide.step(a.s,t,self.wish or Vector3.zero,true,self.hum.FloorMaterial~=Enum.Material.Air,dt) if not speed then return self:finish(.25) end if a.s.up and moving and t>.92 then return self:finish(.15) end
	else if moving and t>1.08 then return self:finish(.15) end speed,rate=Roll.step(a.s,t,self.wish or Vector3.zero,true,dt) end
	a.dir=a.s.dir a.push.PlaneVelocity=Vector2.new(a.dir.X,a.dir.Z)*speed
	for _,tr in {a.track,a.split and self.tracks.SlideLegs or nil} do if math.abs(tr.Speed-rate)>.08 then tr:AdjustSpeed(rate) end end
end
-- once a gun is fired in a slide only the legs go on sliding, as in the game
function Actor:split() local a=self.act if a and a.kind=="Slide" and not a.split and self.tracks.SlideLegs then a.split=true local l=self.tracks.SlideLegs l:Play(.08) l.TimePosition=a.track.TimePosition l:AdjustSpeed(a.track.Speed) a.track:Stop(.08) end end
local shotRay=RaycastParams.new() shotRay.FilterType=Enum.RaycastFilterType.Exclude shotRay.CollisionGroup="Shot"
local function owner(part) local m=part while m and m.Parent~=drones do m=m.Parent end return m end
-- one shot: out of the barrel and straight on, the kick of the clip, what it hits is told to the server side
function Actor:fire(at,dmg)
	local m,spec=self.muzzle,self.spec if not m then return end
	if self.act then self:split() end
	local from=m.WorldPosition local aim=spot(at) local way=(aim-from).Unit local ways={}
	local n=spec.Pellets and 8 or 1
	for i=1,n do ways[i]=n==1 and way or (CFrame.lookAt(Vector3.zero,way)*CFrame.Angles(math.rad((math.random()-.5)*7),math.rad((math.random()-.5)*7),0)).LookVector end
	self.tool:SetAttribute("Shot",os.clock()) if C.mine~=self then GunAim.fired(self.model,way,spec.Auto) end
	local up=self.up if math.abs(up)<.96 and self.tracks[self.shots.."Fire"] then self.tracks[self.shots.."Fire"]:Play(.03,1-math.abs(up)) end
	local other=self.tracks[self.shots..(up>0 and "FireUp" or "FireDown")] if math.abs(up)>.04 and other then other:Play(.03,math.abs(up)) end
	C.event("Shot",self.model,m,self.tool.Name,ways)
	ask:FireServer("tell","BotShot",self.model,self.tool.Name,from,ways)
	shotRay.FilterDescendantsInstances={cast}
	for i,w in ways do local h=workspace:Raycast(from,w*400,shotRay) local mob=h and owner(h.Instance)
		if mob then ask:FireServer("hit",mob,(dmg or spec.Damage*3)/#ways,self.name) if i<=3 then C.event("Hit",h.Position,w,Config.mobOf(mob) and Config.mobOf(mob).Flesh==true,(dmg or 40)) end end end
end
function Actor:burst(at,n,gap,dmg) task.spawn(function() for _=1,n do if not self.model.Parent then return end self:fire(at,dmg) task.wait(gap or 60/(self.spec.RPM or 700)) end end) end
-- a cut with a blade: whole body when standing, arms and chest while running
function Actor:swing(k,dmg,reach)
	local moving=flat(self.root.AssemblyLinearVelocity).Magnitude>1.5 local t=self.tracks["KatanaSlash"..k..(moving and "Up" or "")] t:Play(.05,1,1.15)
	C.event("Swing",self.root.Position)
	local sweep=self.tool:FindFirstChild("Sweep",true) if sweep then sweep.Enabled=true task.delay(.32,function() sweep.Enabled=false end) end
	task.delay(.14,function() local best,far=nil,reach or 11 for _,m in drones:GetChildren() do local b=m:IsA("Model") and m.PrimaryPart if b and not m:GetAttribute("Down") then local g=b.Position-self.root.Position if g.Magnitude<far and flat(g).Unit:Dot(flat(self.root.CFrame.LookVector).Unit)>.1 then best,far=m,g.Magnitude end end end
		ask:FireServer("tell","Swing",self.model)
		if best then ask:FireServer("hit",best,dmg or 90,self.name) local at=best.PrimaryPart.Position+V(0,.6,0) C.event("Cut",at,(at-self.root.Position).Unit) end end)
end
-- shot: the game's own slow-motion death, falling along the bullet
function Actor:die(way,where)
	if self.dead then return end self.dead=true self.path,self.aimAt,self.lookAt=nil,nil,nil self:finish(0)
	HitFX.wounds[self.model]={position=where or self.root.Position+V(0,.9,0),direction=way,time=os.clock()} C.event("Died",self.root.Position) DeathFX.play(self.model) self.frozen=true self.root.Anchored=true
end
_G.rawShard=_G.rawShard or HitFX.shard HitFX.shard=function(a,b,c,k) if C.capturing() then C.event("Shard",a,b,c,k) else _G.rawShard(a,b,c,k) end end
link(RunService.PreAnimation,function(dt) for n,a in C.actors do if not a.model.Parent then C.actors[n]=nil elseif not a.frozen then a:step(dt) a:animate(dt) end end end)
-- a.full: in a slide the body leans back further than GunAim may turn it. This turns the waist the rest of the way, so the barrel is on the spot and the bullet needs no bend
local CHAIN={{"LowerTorso","Root"},{"UpperTorso","Waist"},{"RightUpperArm","RightShoulder"},{"RightLowerArm","RightElbow"},{"RightHand","RightWrist"}}
function Actor:finishAim(to)
	local j,a,b={},{},{} for i,n in CHAIN do local x=self.model[n[1]][n[2]] j[i]=x if x:IsA("Motor6D") then a[i],b[i]=x.C0,x.C1:Inverse() else a[i],b[i]=x.Attachment0.CFrame,x.Attachment1.CFrame:Inverse() end end
	local grip=self.model.RightHand:FindFirstChild("RightGrip") if not grip or not self.muzzle then return end
	local waist=self.root.CFrame*a[1]*j[1].Transform*b[1]*a[2] local arm=b[2] for i=3,5 do arm=arm*a[i]*j[i].Transform*b[i] end arm=arm*grip.C0*grip.C1:Inverse()*self.muzzle.CFrame
	local goal=waist:PointToObjectSpace(to) for _=1,3 do local c=j[2].Transform*arm local want,way=(goal-c.Position).Unit,c.LookVector local axis=way:Cross(want) if axis.Magnitude>1e-4 then j[2].Transform=CFrame.fromAxisAngle(axis.Unit,math.atan2(axis.Magnitude,way:Dot(want))*math.min(1,((os.clock()-self.full)/.16)))*j[2].Transform end end
end
-- C.mine: the one whose gun is turned the way the game turns the player's own (every frame, exactly onto the spot), not the way it shows other people's
link(RunService.PreSimulation,function(dt) GunAim.others(dt) local m=C.mine if m and m.model.Parent then local to=m.exact and spot(m.exact) GunAim.raised,GunAim.spot,GunAim.sharp=to~=nil,to,.9 if to then GunAim.look=(to-m.root.Position).Unit end GunAim.step(m.model,m.root,dt) if to and m.full then m:finishAim(to) end end end)

---------------------------------------------------------------- the capture
local STATE={ParticleEmitter="Enabled",Beam="Enabled",Trail="Enabled",PointLight="Enabled",SpotLight="Enabled",SurfaceLight="Enabled"}
local rec=nil function C.capturing() return rec~=nil end
function C.event(kind,...) if rec then rec.events[#rec.events+1]={t=os.clock()-rec.t0,k=kind,a={...},n=select("#",...)} end if not rec or rec.live then C.play(kind,...) end end
link(Effect.OnClientEvent,function(kind,...) if rec and kind:sub(1,3)=="Mob" or rec and kind=="Break" then rec.events[#rec.events+1]={t=os.clock()-rec.t0,k=kind,a={...},n=select("#",...)} end end)
local function track(model,isMob)
	if not rec or rec.has[model] then return end
	local e={model=model,mob=isMob,parts={},fx={},name=model:GetAttribute("Cine") or model.Name} rec.has[model]=e rec.list[#rec.list+1]=e
	local function add(p) if p:IsA("BasePart") and not e.parts[p] and p.Name~="HumanoidRootPart" then e.parts[p]={cf={},tr={},co={}} elseif STATE[p.ClassName] and not e.fx[p] then e.fx[p]={en={},br={}} end end
	for _,p in model:GetDescendants() do add(p) end
	rec.links[#rec.links+1]=model.DescendantAdded:Connect(add)
end
local function snap()
	local n=#rec.times+1 rec.times[n]=os.clock()-rec.t0
	for i=#C.drops,1,-1 do local f=C.drops[i] for _,a in C.actors do if not a.dead and not f.left and (a.root.Position-f.at).Magnitude<(f.reach or 7) then C.event("Take",f.value,f.at,a.name) f.model:Destroy() table.remove(C.drops,i) break end end end
	for _,e in rec.list do if e.mob=="body" then local h=e.model:FindFirstChildOfClass("Highlight") if h then e.glow=e.glow or {} e.glow[n]={h.FillColor,h.FillTransparency} end end end
	for _,e in rec.list do for p,d in e.parts do if p.Parent and p:IsDescendantOf(workspace) then
		d.cf[n]=p.CFrame local tr=math.max(p.Transparency,p.LocalTransparencyModifier) if d.lt~=tr then d.tr[n]=tr d.lt=tr end if p.Material==Enum.Material.Neon and d.lc~=p.Color then d.co[n]=p.Color d.lc=p.Color end
		if not d.first then d.first=n d.copy=p:Clone() d.kids={} local a,b=p:GetDescendants(),d.copy:GetDescendants() for i,x in a do if b[i] then d.kids[x]=b[i] end end end
		d.last=n
	end end
	for x,d in e.fx do local on=x.Enabled if d.on~=on then d.en[n]=on d.on=on end if x:IsA("Light") and d.b~=x.Brightness then d.br[n]=x.Brightness d.b=x.Brightness end end end
end
-- credits on the ground, drawn as the game's SaltlineRoam draws them: a box of scrap in a ring of light, bigger the more it is worth
local AMBER=Color3.fromRGB(255,190,90) C.drops={}
function C.salvage(at,value)
	local big=math.clamp(.8+value/120,.9,2.2) local f=Instance.new("Model") f.Name="Salvage" f:SetAttribute("Cine","Salvage"..value)
	local function block(size,cf,color,mat,form) local p=Instance.new("Part") p.Anchored,p.CanCollide,p.CanQuery,p.CanTouch,p.CastShadow=true,false,false,false,false p.Material,p.Color,p.Size,p.CFrame,p.Shape=mat or Enum.Material.Neon,color,size,cf,form or Enum.PartType.Block p.Parent=f return p end
	local floor=CF(at+V(0,.05,0)) block(V(.08,2.4*big,2.4*big),floor*CFrame.Angles(0,0,math.pi/2),AMBER,nil,Enum.PartType.Cylinder).Transparency=.7
	local up=floor*CF(0,.5*big,0)*CFrame.Angles(0,math.rad(value*37%90),0) block(V(1.1,.7,.8)*big,up,Color3.fromRGB(74,78,86),Enum.Material.Metal) block(V(1.14,.14,.84)*big,up*CF(0,.12*big,0),AMBER)
	local foot=block(V(.2,.2,.2),floor,AMBER) foot.Transparency=1 foot.Name="Foot"
	local low,high=Instance.new("Attachment"),Instance.new("Attachment") high.Position=V(0,3+big*2,0) low.Parent,high.Parent=foot,foot
	local b=Instance.new("Beam") b.Attachment0,b.Attachment1,b.Width0,b.Width1,b.FaceCamera,b.Segments,b.LightEmission,b.LightInfluence,b.Color,b.Transparency=low,high,.9,.4,true,1,1,0,ColorSequence.new(AMBER),NumberSequence.new(.5,1) b.Parent=foot
	f.Parent=workspace local d={model=f,at=at,value=value} C.drops[#C.drops+1]=d if rec then track(f,true) end return d
end
-- write down what happens for some seconds while `run` directs it
function C.capture(name,secs,run)
	rec={t0=os.clock(),times={},events={},list={},has={},links={},name=name,live=C.live~=false}
	for _,m in cast:GetChildren() do track(m,false) end for _,m in drones:GetChildren() do track(m,true) end
	rec.links[1]=cast.ChildAdded:Connect(function(m) task.defer(track,m,false) end)
	rec.links[2]=drones.ChildAdded:Connect(function(m) task.defer(track,m,true) end)
	rec.links[4]=workspace.ChildAdded:Connect(function(m) if m.Name=="DeathBody" then task.defer(track,m,"body") end end) -- the game's slow-motion death
	rec.links[5]=workspace.RoamDrops.ChildAdded:Connect(function(p) task.defer(C.salvage,p.Position-V(0,1.6,0),p:GetAttribute("Value")) end) -- what the enemies leave behind
	rec.links[3]=workspace.CurrentCamera.ChildAdded:Connect(function(m) if m:IsA("Model") then task.defer(track,m,true) end end) -- the falling bodies
	-- the camera stands by: far from it the game moves enemies less often and lets no wreck fall
	local keep=C.view C.view=function() local p,n=Vector3.zero,0 for _,m in cast:GetChildren() do local r=m:FindFirstChild("HumanoidRootPart") if r then p+=r.Position n+=1 end end if n==0 then return end p/=n return CFrame.lookAt(p+V(22,22,30),p),70 end
	local s=RunService.PostSimulation:Connect(snap)
	if run then task.spawn(function() local ok,e=pcall(run) if not ok then warn("capture: "..tostring(e)) rec.err=e end end) end
	while os.clock()-rec.t0<secs do task.wait() end
	for _,f in C.drops do f.model:Destroy() end table.clear(C.drops)
	C.view=keep s:Disconnect() for _,l in rec.links do l:Disconnect() end
	local tk=rec rec=nil C.build(tk) C.takes[name]=tk
	local parts=0 for _,e in tk.list do for _ in e.parts do parts+=1 end end
	local ev,o={},{} for _,e in tk.events do local x=ev[e.k] if not x then x={n=0,a=e.t} ev[e.k]=x o[#o+1]=e.k end x.n+=1 x.b=e.t end for i,k in o do o[i]=string.format("%s x%d %.2f-%.2f",k,ev[k].n,ev[k].a,ev[k].b) end
	return string.format("%s: %d frames in %.2fs, %d bodies, %d parts, %d events %s",name,#tk.times,tk.times[#tk.times],#tk.list,parts,#tk.events,(tk.err and "ERR "..tostring(tk.err) or "").."\n"..table.concat(o," | "))
end
---------------------------------------------------------------- the doubles
local stage=workspace:FindFirstChild("CineDoubles") or Instance.new("Folder") stage.Name="CineDoubles" stage.Parent=workspace
local AWAY=CF(0,-2500,0)
local DROP={"JointInstance","Constraint","WeldConstraint","NoCollisionConstraint","LuaSourceContainer","BillboardGui","BodyMover","Sound","TouchTransmitter"}
function C.build(tk)
	local f=Instance.new("Folder") f.Name=tk.name tk.folder=f tk.map={} tk.rows={} tk.fx={}
	local dr=Instance.new("Folder") dr.Name="Drones" dr.Parent=f
	for _,e in tk.list do
		local m=Instance.new("Model") m.Name=e.model.Name m.Parent=e.mob and dr or f e.double=m tk.map[e.model]=m
		for p,d in e.parts do local c=d.copy if c then
			tk.map[p]=c for a,b in d.kids do tk.map[a]=b end
			for _,x in c:GetDescendants() do for _,k in DROP do if x:IsA(k) then x:Destroy() break end end end
			c.Anchored,c.CanCollide,c.CanTouch,c.LocalTransparencyModifier=true,false,false,0 c.CanQuery=e.mob c.CollisionGroup="Default" c.CFrame=AWAY c.Parent=m
			local face={} for _,x in c:GetChildren() do if x:IsA("Decal") then face[#face+1]=x end end
			tk.rows[#tk.rows+1]={c=c,d=d,e=e,face=face} d.copy=nil d.kids=nil
		end end
	end
	for _,e in tk.list do for x,d in e.fx do local c=tk.map[x] if typeof(c)=="Instance" and c.Parent then tk.fx[#tk.fx+1]={c=c,d=d} end end end
	for _,e in tk.list do if e.glow then local h=Instance.new("Highlight") h.DepthMode,h.OutlineColor,h.OutlineTransparency,h.Enabled=Enum.HighlightDepthMode.Occluded,Color3.fromRGB(255,18,78),0,false h.Adornee,h.Parent=e.double,e.double e.hl=h end end
	for a,b in tk.map do if (a:IsA("Beam") or a:IsA("Trail")) and typeof(b)=="Instance" and b.Parent then b.Attachment0,b.Attachment1=tk.map[a.Attachment0],tk.map[a.Attachment1] end end
	f.Parent=nil
end
function C.use(name) -- this take on the stage, the others away
	for _,x in stage:GetChildren() do x.Parent=nil end
	local tk=C.takes[name] assert(tk,"no take "..tostring(name)) tk.folder.Parent=stage C.now=tk return tk
end
local function at(times,t) local a,b=1,#times while b-a>1 do local m=(a+b)//2 if times[m]<=t then a=m else b=m end end return a,b,math.clamp((t-times[a])/math.max(times[b]-times[a],1e-4),0,1) end
local function last(map,n) while n>0 do if map[n]~=nil then return map[n] end n-=1 end end
C.off_=CFrame.identity
-- everybody where they were at this second of the take
function C.show(t)
	local tk=C.now local a,b,k=at(tk.times,t) local ps,cs={},{}
	for i,r in tk.rows do local d=r.d local x,y=d.cf[a],d.cf[b] ps[i]=r.c
		cs[i]=x and (y and (y.Position-x.Position).Magnitude<12 and x:Lerp(y,k) or x) or AWAY
		if r.push and cs[i]~=AWAY then local q=r.push.d.cf[a] if q then cs[i]+=q.LookVector*r.away end end
		if r.hide then cs[i]=AWAY elseif cs[i]~=AWAY and C.off_~=CFrame.identity then cs[i]=C.off_*cs[i] end
		local tr=last(d.tr,a) or 0 if r.tuck then tr=1 end if r.c.Transparency~=tr then r.c.Transparency=tr for _,x in r.face do x.Transparency=x.Name=="face" and r.c.Name=="Head" and 1 or tr end end
		if next(d.co) then local co=last(d.co,a) if co and r.c.Color~=co then r.c.Color=co end end
	end
	workspace:BulkMoveTo(ps,cs,Enum.BulkMoveMode.FireCFrameChanged)
	for _,e in tk.list do if e.hl then local g=e.glow[a] e.hl.Enabled=g~=nil if g then e.hl.FillColor,e.hl.FillTransparency=g[1],g[2] end end end
	for _,r in tk.fx do local on=last(r.d.en,a) or false if r.c.Enabled~=on then r.c.Enabled=on end local br=last(r.d.br,a) if br and r.c.Brightness~=br then r.c.Brightness=br end end
end
-- Looks through a take for what must never be in the film. Every line says who, what and when.
-- jumps: a part moves on its own faster than anything may; gaps: two parts of a noob that no longer touch at their joint; in the map / in each other / under the ground; feet that slide while they stand
function C.check(name,from,to)
	local tk=C.use(name) local out,hit={},{} local function say(k,t,x) local h=hit[k] if not h then h={n=0,a=t,x=x} hit[k]=h out[#out+1]=k end h.n+=1 h.b=t if x>=h.x then h.x=x h.at=t end end
	local times=tk.times
	for _,r in tk.rows do local cf=r.d.cf if r.c.Transparency<1 and r.c.Name~="Muzzle" then for i=2,#times-1 do local a,b,c=cf[i-1],cf[i],cf[i+1] local t=times[i] if a and b and c and t>=(from or 0) and t<=(to or 1e9) then
		local odd=(b.Position-(a.Position+c.Position)/2).Magnitude if odd>.9 and (c.Position-a.Position).Magnitude<odd*1.2 then say("JUMP "..r.e.name.."."..r.c.Name,t,odd) end end end end end
	local map=OverlapParams.new() map.FilterType=Enum.RaycastFilterType.Include map.FilterDescendantsInstances={workspace.Map}
	local bodies={} for _,r in tk.rows do bodies[r.e]=bodies[r.e] or {} table.insert(bodies[r.e],r) end
	local n0=0 for _,r in tk.rows do r.c.CanQuery=true end
	for t=from or 0,math.min(to or 1e9,times[#times]),.1 do C.show(t) n0+=1 if n0%6==0 then task.wait() end
		for e,rows in bodies do
			local att={}
			for _,r in rows do local p=r.c if p.Transparency<.95 and p.Position.Y>-200 then
				local small=p.Size*.8 -- a touch is no clipping
				for _,q in workspace:GetPartBoundsInBox(p.CFrame,small,map) do if q.Transparency<.5 then local ok=workspace:GetPartsInPart(p,map) if table.find(ok,q) then say("MAP "..e.name.."."..p.Name.." in "..q.Parent.Name.."/"..q.Name,t,0) end end end
				local g=workspace:Raycast(V(p.Position.X,p.Position.Y+6,p.Position.Z),V(0,-7,0),only) if g and p.Position.Y<g.Position.Y-.35 then say("UNDER "..e.name.."."..p.Name.." "..(g.Instance==workspace.Terrain and "ground" or g.Instance.Parent.Name.."/"..g.Instance.Name),t,g.Position.Y-p.Position.Y) end
				if not e.mob then
					for _,o in p.ClassName~="UnionOperation" and workspace:GetPartsInPart(p) or {} do if o:IsDescendantOf(tk.folder) and o.Transparency<.95 then local m=o while m.Parent~=tk.folder and m.Parent~=tk.folder.Drones do m=m.Parent end if m~=e.double then say("BODY "..e.name.." in "..m.Name.."."..o.Name,t,0) end end end
					for _,x in p:GetChildren() do if x:IsA("Attachment") and x.Name:sub(-13)=="RigAttachment" then if att[x.Name] then local d=(att[x.Name]-x.WorldPosition).Magnitude if d>.35 then say("GAP "..e.name.." "..x.Name,t,d) end else att[x.Name]=x.WorldPosition end end end
				end
			end end
		end
	end
	for _,r in tk.rows do r.c.CanQuery=r.e.mob end
	-- the feet of the noobs: how fast the lower one moves over the ground
	for e,rows in bodies do if not e.mob then local L,R for _,r in rows do if r.c.Name=="LeftFoot" then L=r.d elseif r.c.Name=="RightFoot" then R=r.d end end if L and R then local s,n=0,0
		for i=2,#times-1 do local l,r=L.cf[i],R.cf[i] if l and r and L.cf[i+1] and L.cf[i-1] and times[i]>=(from or 0) and times[i]<=(to or 1e9) then local f=l.Y<r.Y and L or R local v=(f.cf[i+1].Position-f.cf[i-1].Position) if math.abs(v.Y)<.05 and f.cf[i].Y-C.ground(f.cf[i].X,f.cf[i].Z,f.cf[i].Y+3)<.42 then s+=(v*V(1,0,1)).Magnitude/(times[i+1]-times[i-1]) n+=1 end end end
		out[#out+1]="FEET "..e.name hit["FEET "..e.name]={n=n,a=0,b=0,x=s/math.max(n,1)} end end end
	table.sort(out) local r={} for i,k in out do local h=hit[k] r[i]=string.format("%s x%d %.1f-%.1fs max %.2f @%.2f",k,h.n,h.a,h.b,h.x,h.at or h.a) end
	return #r==0 and "clean" or table.concat(r,"\n")
end
function C.find(name,part) for _,r in C.now.rows do if r.e.name==name and r.c.Name==part then return r end end end
function C.at(name,part,t) local r=C.find(name,part) or error("no "..name.."."..part) local a,b,k=at(C.now.times,t) local x,y=r.d.cf[a],r.d.cf[b] return x and C.off_*(y and x:Lerp(y,k) or x) or AWAY end
function C.hide(name,test) for _,r in C.now.rows do if r.e.name==name and (not test or test(r.c)) then r.hide=true end end end
-- a stock end that sits inside the block shoulder and comes out behind it is left out, for the whole take
local LIMB={} for w in ("ClassicHead Head UpperTorso LowerTorso RightUpperArm RightLowerArm RightHand LeftUpperArm LeftLowerArm LeftHand RightUpperLeg RightLowerLeg RightFoot LeftUpperLeg LeftLowerLeg LeftFoot HumanoidRootPart"):gmatch("%S+") do LIMB[w]=true end
function C.tuck(name) local n=0 for _,r in C.now.rows do if r.e.name==name and not LIMB[r.c.Name] and r.c.Transparency<.95 then local inside,all=0,0 for f=10,#C.now.times,15 do local c=r.d.cf[f] if c then all+=1 for _,b in {"RightUpperArm","UpperTorso"} do local q=C.find(name,b) local w=q and q.d.cf[f] if w then local o=w:PointToObjectSpace(c.Position) local h=q.c.Size/2 if math.abs(o.X)<h.X+.12 and math.abs(o.Y)<h.Y+.12 and math.abs(o.Z)<h.Z+.12 then inside+=1 break end end end end end if all>0 and inside/all>.5 then r.tuck=true n+=1 end end end return n end
function C.unhide() C.cap=nil for _,r in C.now.rows do r.hide=nil r.push=nil end end
-- the gun this far out in front of the chest: a block body is thicker than the one the carrying clips were made for
function C.push(name,far) local q=C.find(name,"UpperTorso") for _,r in C.now.rows do if r.e.name==name and not LIMB[r.c.Name] then r.push,r.away=q,far end end end
-- muzzle light no brighter than this, for shots right beside the camera
function C.dim(k) C.cap=k C.lamps={} for _,x in stage:GetDescendants() do if x:IsA("PointLight") and x.Name=="MuzzleLight" then C.lamps[#C.lamps+1]=x end end end
RunService:BindToRenderStep("CineDim",Enum.RenderPriority.Last.Value+50,function() if C.cap then for _,x in C.lamps do if x.Brightness>C.cap then x.Brightness=C.cap end end end end)
-- where the credits of this take lie: {second they fall, place}
function C.lie() local o={} for _,e in C.now.list do if e.name:sub(1,7)=='Salvage' then for p,d in e.parts do if p.Name=='Foot' then o[#o+1]={C.now.times[d.first],d.cf[d.first].Position} end end end end table.sort(o,function(a,b) return a[2].X<b[2].X end) return o end
-- smoothed place of a part, for cameras that follow
function C.soft(name,part,t,w) local p=Vector3.zero local n=0 for i=-4,4 do p+=C.at(name,part,t+i/4*(w or .25)).Position n+=1 end return p/n end

-- The player's own eyes: head and chest away, arms, legs and gun stay. dir: where they look; k: how much of the head's own bobbing is kept
function C.eyes(name) C.hide(name,function(p) return p.Name=="ClassicHead" or p.Name=="Head" or p.Name=="UpperTorso" or p.Name=="LowerTorso" end) end
function C.pov(name,T,to,k,off) local h=C.at(name,"Head",T).Position local s=C.soft(name,"Head",T,.35) local p=s:Lerp(h,k or .45) local d=CFrame.lookAt(p,to) return d*CF(off or V(0,.35,.25)) end
function C.mix(list,t) local a=list[1] for i=2,#list do local b=list[i] if t<b[1] then return a[2]:Lerp(b[2],C.ease((t-a[1])/(b[1]-a[1]))) end a=b end return a[2] end -- a smooth path through {time, Vector3 or CFrame}
function C.slow(from,a,b,k) return function(t) if t<a then return from+t elseif t<b then return from+a+(t-a)*k end return from+a+(b-a)*k+(t-b) end end -- real time, k times slower between the seconds a and b of the film
function C.num(list,t) local a=list[1] for i=2,#list do local b=list[i] if t<b[1] then return a[2]+(b[2]-a[2])*C.ease((t-a[1])/(b[1]-a[1])) end a=b end return a[2] end

---------------------------------------------------------------- what is seen and heard at an event (the game's own effect modules)
C.log={}
function C.say(what,where,after) local cam=workspace.CurrentCamera.CFrame.Position table.insert(C.log,{t=C.t+(after or 0),w=what,d=where and math.floor((where-cam).Magnitude) or 0}) end
local own={} C.rate=1
function own.Shard(a,b,c,k) _G.rawShard(a,b,c,k*C.rate) end
function own.Died(p) C.say("died",p) end
function own.Take(value,p,who) C.say("take:"..value,p) end
function own.Shot(model,muzzle,weapon,ways) local spec=Config.Weapons[weapon] local from=muzzle.WorldPosition if not C.studio then for _,w in ways do Tracers.fly(spec,from,from,w,model) end end MuzzleFX.shot(spec,muzzle) C.say("gun:"..weapon,from) end
function own.Hit(p,way,flesh,dmg) if flesh then BloodFX.hit(p,way,1) else HitFX.hit(p,way,{C.now and C.now.folder.Parent and C.now.folder or drones},HitFX.power(dmg),false,1) end C.say("impact",p) end
function own.Cut(p,way) HitFX.hit(p,way*3,{C.now and C.now.folder.Parent and C.now.folder or drones},1.6,true,2) C.say("slash",p) end
function own.Swing(p) C.say("swing",p) end
function own.Break(p,kind) C.say("down:"..tostring(kind),p) end
local SAY={MobRound="round",MobShell="shell",MobMissile="missile",MobSlam="slam",MobBoom="boom",MobRing="ring",MobSwing="claw",MobLand="land",MobSnap="snap",MobLaser="laser",MobSpit="spit",MobBurst="burst"}
function C.play(kind,...)
	if own[kind] then return own[kind](...) end
	fxE:Fire(kind,...)
	local a,b,c=... local w=SAY[kind] if w then local p=typeof(a)=="Instance" and a:IsA("Attachment") and a.WorldPosition or typeof(a)=="Vector3" and a or nil C.say(w,p) if kind=="MobMissile" then C.say("boom",b,c) end end
	if (kind=="MobBoom" or kind=="MobSlam") and typeof(a)=="Vector3" then C.shake(math.clamp(1.5-(a-workspace.CurrentCamera.CFrame.Position).Magnitude/45,0,1.1)) end
end
local function replay(tk,e) local a={} for i=1,e.n do local x=e.a[i] if typeof(x)=="Instance" then x=tk.map[x] or (x:IsDescendantOf(workspace) and x) or nil if x==nil then return end end a[i]=x end C.play(e.k,table.unpack(a,1,e.n)) end

---------------------------------------------------------------- time of day, for the cinematic: only on this screen, put back at every shot that asks for none
local Light=game.Lighting local air,grade,bloom,rays=Light:FindFirstChildOfClass("Atmosphere"),Light:FindFirstChild("Grade"),Light:FindFirstChildOfClass("BloomEffect"),Light:FindFirstChildOfClass("SunRaysEffect")
local WHAT={[Light]={"ClockTime","Brightness","Ambient","OutdoorAmbient","ColorShift_Top","EnvironmentDiffuseScale"},[air]={"Density","Offset","Color","Decay","Glare","Haze"},[grade]={"Brightness","Contrast","Saturation","TintColor"},[bloom]={"Intensity","Size","Threshold"},[rays]={"Enabled"}}
if not _G.day then _G.day={} for x,l in WHAT do _G.day[x]={} for _,k in l do _G.day[x][k]=x[k] end end end
local rgb=Color3.fromRGB
C.moods={
	dusk={[Light]={ClockTime=17.6,Brightness=2.6,Ambient=rgb(104,80,112),OutdoorAmbient=rgb(128,98,128),ColorShift_Top=rgb(255,170,96),EnvironmentDiffuseScale=.4},[air]={Density=.34,Offset=.1,Color=rgb(255,186,140),Decay=rgb(150,80,90),Glare=.6,Haze=2.2},[grade]={Contrast=.18,Saturation=.14,TintColor=rgb(255,238,222)},[bloom]={Intensity=.45,Size=28,Threshold=1.5}},
	fog={[Light]={ClockTime=5.2,Brightness=1.7,Ambient=rgb(76,88,122),OutdoorAmbient=rgb(96,112,152),ColorShift_Top=rgb(120,150,210),EnvironmentDiffuseScale=.35},[air]={Density=.52,Offset=.05,Color=rgb(96,116,150),Decay=rgb(44,56,86),Glare=0,Haze=2.6},[grade]={Contrast=.16,Saturation=-.08,TintColor=rgb(214,226,255)},[bloom]={Intensity=.7,Size=34,Threshold=1.2},[rays]={Enabled=false}},
}
function C.mood(name) for x,l in _G.day do for k,v in l do x[k]=v end end for x,l in name and C.moods[name] or {} do for k,v in l do x[k]=v end end Light.ExposureCompensation=(C.exposure or 0)+(name=='fog' and .5 or 0) C.lampOff() end
-- a turning light with a beam you can see in the fog. Moved every frame by the view: C.lamp(where, towards, strength)
local lampAt=workspace:FindFirstChild("CineLamp") if lampAt then lampAt:Destroy() end lampAt=Instance.new("Folder") lampAt.Name="CineLamp" lampAt.Parent=workspace
local function plate(n) local p=Instance.new("Part") p.Name,p.Anchored,p.CanCollide,p.CanQuery,p.CanTouch,p.CastShadow,p.Transparency,p.Size=n,true,false,false,false,false,1,Vector3.one*.2 p.Parent=lampAt return p end
local src,far,near=plate("Source"),plate("Far"),plate("Near") local sA,fA=Instance.new("Attachment",src),Instance.new("Attachment",far)
local beams={} for i=1,10 do local q=(1-(i-1)/10)^1.35 local b=Instance.new("Beam") b.Attachment0,b.Attachment1,b.Width0,b.Width1,b.FaceCamera,b.Segments,b.LightEmission,b.LightInfluence,b.Color=sA,fA,.5+1.3*q,34*q,true,8,1,0,ColorSequence.new(rgb(255,232,190)) b.Parent=src beams[i]={b,i<4 and .95 or i<8 and .93 or .9} end -- many thin layers: a soft edge
local spotNear=Instance.new("SpotLight",near) spotNear.Face,spotNear.Angle,spotNear.Range,spotNear.Color,spotNear.Shadows=Enum.NormalId.Front,34,60,rgb(255,226,180),true
local ball=plate("Ball") ball.Shape=Enum.PartType.Ball ball.Material=Enum.Material.Neon ball.Color=rgb(255,240,214) ball.Size=Vector3.one*3
local glow=Instance.new("PointLight",ball) glow.Range,glow.Color=40,rgb(255,226,180)
function C.lampOff() for _,b in beams do b[1].Enabled=false end spotNear.Enabled,glow.Enabled=false,false ball.Transparency=1 end
function C.lamp(from,to,k,long,lit) k=k or 1 local d=to-from local dist=d.Magnitude local L=long or 190 src.CFrame=CF(from) far.CFrame=CF(from+d.Unit*L) ball.CFrame=CF(from) ball.Transparency=k>.02 and 0 or 1
	for _,b in beams do b[1].Enabled=k>.02 local o=1-(1-b[2])*k b[1].Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,o),NumberSequenceKeypoint.new(.55,1-(1-o)*.45),NumberSequenceKeypoint.new(1,1)}) end
	spotNear.Enabled,glow.Enabled=k>.02,k>.02 near.CFrame=CFrame.lookAt(to-d.Unit*math.min(dist*.8,46),to) spotNear.Brightness,glow.Brightness=9*k*(lit or .5),4*k end
C.lampOff()

---------------------------------------------------------------- frame stamp: 13 squares along the bottom edge, cut off in the edit
local gui=Instance.new("ScreenGui") gui.Name,gui.IgnoreGuiInset,gui.DisplayOrder,gui.ResetOnSpawn="CineStamp",true,9999,false gui.ScreenInsets=Enum.ScreenInsets.None
local bits={} for i=0,12 do local f=Instance.new("Frame") f.BorderSizePixel,f.Size,f.Position,f.BackgroundColor3=0,UDim2.fromOffset(16,14),UDim2.new(0,i*16,1,-14),Color3.new() f.Parent=gui bits[i]=f end
gui.Parent=me:WaitForChild("PlayerGui")
local function stamp(n) bits[0].BackgroundColor3=n and Color3.new(1,0,0) or Color3.new(0,0,1) for i=1,12 do bits[i].BackgroundColor3=n and bit32.btest(n,2^(i-1)) and Color3.new(1,1,1) or Color3.new() end end stamp(nil)

---------------------------------------------------------------- camera and clock
local shake=0 function C.shake(a) shake=math.max(shake,a) end
local shot=nil C.view=function() return nil end
-- o: { take, from (second of the take), len, speed (1 is real time), pre (seconds that run before the film starts), cam=function(t,T) return cf,fov end, cues={{t,f}}, hold (film frames each picture stands: 2 records at half speed) }
RunService:BindToRenderStep("CineStage",1,function()
	local s=shot if not s then return end
	local n=math.floor((os.clock()-s.start)*30/s.hold+s.phase)-s.lead
	if n==s.n then return end s.n=n
	local t=n/30 local T=s.time(t) C.t=t C.rate=math.max(.05,(T-s.time(t-1/30))*30)
	if t>=s.len then shot=nil s.done=true stamp(nil) return end
	if C.now then C.show(T) if s.fx then while s.ev<=#C.now.events and C.now.events[s.ev].t<=T do task.spawn(replay,C.now,C.now.events[s.ev]) s.ev+=1 end end end
	for _,q in s.cues do if not q.done and t>=q[1] then q.done=true task.spawn(q[2]) end end
	s.cf,s.fov=s.cam(math.max(t,0),T) stamp(n>=0 and n or nil)
end)
RunService:BindToRenderStep("CineCam",Enum.RenderPriority.Last.Value+50,function(dt)
	local cam=workspace.CurrentCamera local cf,fov if shot and shot.cf then cf,fov=shot.cf,shot.fov else cf,fov=C.view(dt) end if not cf then return end C.lastView={cf,fov}
	shake*=math.exp(-6*dt) if shake>.01 then local q=C.noise(os.clock()*14,3) cf=cf*CF(q.X*shake,q.Y*shake,0)*CFrame.Angles(q.Y*shake*.03,q.X*shake*.03,q.Z*shake*.05) end
	cam.CameraType=Enum.CameraType.Scriptable cam.CFrame=cf cam.Focus=cf*CF(0,0,-20) cam.FieldOfView=fov or 60
end)
-- the wrecks of the living ones lie about for some seconds; the film shows only their doubles
local function empty() local t0=os.clock() while workspace.CurrentCamera:FindFirstChild("Ragdoll") and os.clock()-t0<9 do task.wait(.1) end end
function C.shot(o)
	empty()
	game.Lighting.ExposureCompensation=C.exposure if o.take then C.use(o.take) C.unhide() end C.mood(o.mood) if o.before then o.before() end C.log={} C.t=0
	local s={len=o.len,cam=o.cam,cues=o.cues or {},from=o.from or 0,speed=o.speed or 1,hold=o.hold or 1,fx=o.fx~=false,time=o.time or function(t) return (o.from or 0)+t*(o.speed or 1) end,lead=math.floor((o.pre or .3)*30),phase=C.phase or 0,start=os.clock(),n=-1e9,ev=1}
	for _,q in s.cues do q.done=nil end
	local T0=s.time(-s.lead/30) if C.now then while C.now.events[s.ev] and C.now.events[s.ev].t<T0 do s.ev+=1 end end
	shot=s while not s.done and os.clock()-s.start<(o.len+(o.pre or .3))*s.hold+4 do task.wait() end
	C.view=function() if C.lastView then return C.lastView[1],C.lastView[2] end end
	-- footfalls, read from the feet themselves
	if C.now then local tm=C.now.times for _,r in C.now.rows do local k=r.c.Name:match("Foot") if k and not r.hide then local cf,free=r.d.cf,0 for i=5,#tm-3 do if tm[i]>=s.time(0) and tm[i]<=s.time(o.len) and tm[i]>free then local a,b,c=cf[i-4],cf[i],cf[i+2] if a and b and c and a.Y-b.Y>(r.e.mob and .5 or .22) and math.abs(c.Y-b.Y)<.06 then
		free=tm[i]+.18 local ft=0 while ft<o.len and s.time(ft)<tm[i] do ft+=1/60 end table.insert(C.log,{t=ft,w=(r.e.mob and "step:" or "foot:")..r.e.model.Name,d=C.lastView and math.floor((b.Position-C.lastView[1].Position).Magnitude) or 20}) end end end end end end
	return game:GetService("HttpService"):JSONEncode(C.log)
end
-- one picture of a shot, to look at it
function C.still(o,t) empty() if o.take then C.use(o.take) C.unhide() end C.mood(o.mood) if o.before then o.before() end local T=o.time and o.time(t) or (o.from or 0)+t*(o.speed or 1) if C.now then C.show(T) end o.cam(t,T) C.view=function() return o.cam(t,T) end task.wait(.1) return "still" end
-- a picture with everything that happens in it: runs up to second t of the shot, then dust, sparks and flashes stand still
local still={} function C.thaw() for e,k in still do if e.Parent then e.TimeScale=k end end table.clear(still) gui.Enabled=true end
function C.icon(o,t) C.thaw() local n=table.clone(o) n.len=t+1/30 n.pre=o.pre or math.min(1.2,t+.6) C.shot(n) for _,e in workspace:GetDescendants() do if e:IsA("ParticleEmitter") then still[e]=e.TimeScale e.TimeScale=0 end end gui.Enabled=false return "still" end
C.off=function() for _,l in C.links do l:Disconnect() end RunService:UnbindFromRenderStep("CineDim") RunService:UnbindFromRenderStep("CineCam") RunService:UnbindFromRenderStep("CineStage") gui:Destroy() end
pcall(function() game.StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All,false) end)
return "client stage 2 ready"
