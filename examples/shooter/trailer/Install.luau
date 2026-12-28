-- SALTLINE | Crossing Fire. Run in the the game Studio Command Bar in Edit mode to rebuild the TrailerFloor scripts.
-- Needs Workspace.TrailerFloor with its Floor, and the block R15 in ServerStorage.TrailerRig.
assert(not game:GetService("RunService"):IsRunning(), "Stop the playtest first")
local floor = workspace.TrailerFloor
local History = game:GetService("ChangeHistoryService")
local take = History:TryBeginRecording("TrailerFloor choreography")
local function put(parent, name, class, source)
	local s = parent:FindFirstChild(name)
	if not s then s = Instance.new(class) s.Name = name s.Parent = parent end
	s.Source = source
	return s
end
put(floor, "Cast", "Script", [====[
-- Studio only. Keep the real actors and the arena out of the shoot.
if not game:GetService("RunService"):IsStudio() then return end
local store = game:GetService("ServerStorage")
local pack = Instance.new("Folder")
pack.Name = "TrailerCast"
local function copy(model, name)
	local m = model:Clone()
	for _, v in m:GetDescendants() do
		if v:IsA("LuaSourceContainer") or v:IsA("Sound") or v:IsA("BillboardGui") or v:IsA("SurfaceGui") then
			v:Destroy()
		end
	end
	m.Name, m.Parent = name, pack
end
-- Use a clean snapshot of the selected block R15, even if the reference is moved.
copy(store:WaitForChild("TrailerRig"), "Rig")
local map = workspace.Map.MapModels
for zone, names in {
	Works = {"Factory","Truck2","Tank5","PumpHouse","Container3","Barrier","Lamp18","Stores"},
	Station = {"Mast","Crate","Dish3","Barracks"},
	Harbour = {"Crane","Warehouse","PortOffice"},
	Pit = {"Drill","Refinery"},
} do
	for _, name in names do
		local prop = map[zone]:FindFirstChild(name)
		if prop then copy(prop, name) end
	end
end
pack.Parent = game:GetService("ReplicatedStorage")
]====])
local director = put(floor, "Director", "Script", [====[
-- SALTLINE | Crossing Fire | Studio only, 22 s
-- K to roll or cut. For a still, set Hold (film seconds) on the client Director.
-- Moves are in Choreography, shots in Camera. Both use action time; Motion.clock() slows it for the big moments.
local RIVAL = Color3.fromRGB(92, 152, 208) -- same block rig, tinted so the two can be told apart; nil = plain gray
local Run = game:GetService("RunService")
if not Run:IsStudio() then return end
local RS = game:GetService("ReplicatedStorage")
local Light = game:GetService("Lighting")
local UI = game:GetService("StarterGui")
local UIS = game:GetService("UserInputService")
local gui = game.Players.LocalPlayer:WaitForChild("PlayerGui")
local area = script.Parent
local floor = area:WaitForChild("Floor")
local cast = RS:WaitForChild("TrailerCast")
local kit = RS:WaitForChild("Saltline")
local Arsenal = require(kit:WaitForChild("Arsenal"))
local Muzzle = require(kit.MuzzleFX)
local Motion = require(script:WaitForChild("Choreography"))
local Operator = require(script:WaitForChild("Camera"))
local Blast = require(kit.BlastFX)

local V, CF, A, rgb = Vector3.new, CFrame.new, CFrame.Angles, Color3.fromRGB
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
local amber, straw = rgb(255,119,44),rgb(255,220,151)
local function unit(x) return math.clamp(x,0,1) end
local function ease(x)
	x = unit(x)
	return x*x*(3-2*x)
end
local function pulse(t, at, speed)
	return if t<at then 0 else math.exp(-(t-at)*speed)
end
local active, stop, busy
local function roll()
	local cam = workspace.CurrentCamera
	local blur=Light:FindFirstChildOfClass("DepthOfFieldEffect")
	local scene = Instance.new("Folder")
	scene.Name, scene.Parent = "Take", area
	local zero = floor.Position + V(0,floor.Size.Y/2,0)
	local function at(x,y,z) return zero+V(x,y,z) end
	local links, hidden, saved = {}, {}, {}
	local hud = Instance.new("ScreenGui")
	hud.Name, hud.IgnoreGuiInset, hud.DisplayOrder, hud.ResetOnSpawn = "Cinema",true,100000,false
	hud.ScreenInsets = Enum.ScreenInsets.None
	local function set(obj,props)
		local prev = {}
		for k,v in props do prev[k]=obj[k] obj[k]=v end
		table.insert(saved,function() for k,v in prev do obj[k]=v end end)
	end
	local function connect(signal,f) table.insert(links,signal:Connect(f)) end
	stop = function()
		active = false
		Run:UnbindFromRenderStep("SaltlineTake")
		for _,c in links do c:Disconnect() end
		for _,fn in saved do pcall(fn) end
		for screen in hidden do if screen.Parent then screen.Enabled=true end end
		scene:Destroy()
		hud:Destroy()
		script:SetAttribute("Playing",false)
		script:SetAttribute("Time",nil)
	end
	local function prop(name,x,z,yaw,y)
		local original = cast:FindFirstChild(name)
		if not original then return end
		local m = original:Clone()
		local base,size = m:GetBoundingBox()
		m:PivotTo(CF(at(x,(y or 0)+size.Y/2-.1,z))*A(0,rad(yaw),0)*base:ToObjectSpace(m:GetPivot()))
		for _,p in m:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored,p.CanCollide,p.CanTouch,p.CanQuery = true,false,false,false
				if p.Material==Enum.Material.Neon then
					p.Color=straw
					if p:IsA("MeshPart") then p.TextureID="" end
				end
			end
		end
		m.Parent=scene
		return m
	end
	local function part(color, material)
		local p = Instance.new("Part")
		p.Anchored,p.CanCollide,p.CanTouch,p.CanQuery,p.CastShadow = true,false,false,false,false
		p.Color,p.Material,p.Parent = color,material or Enum.Material.Neon,scene
		return p
	end
	local function block(pos,size,color,material)
		local p=part(color,material)
		p.Size,p.Position=size,pos
		return p
	end
	local function lamp(p,c,s,r)
		local v=Instance.new("PointLight")
		v.Color,v.Brightness,v.Range,v.Parent=c,s,r,p
		return v
	end
	-- A shipping lane assembled from MapModels. The permanent floor stays clear.
	block(at(0,-2.06,0),V(1000,4,1000),floor.Color,Enum.Material.Asphalt)
	for _,p in {
		{"Tank5",-46,92,0},{"Tank5",-69,70,0},{"Warehouse",-56,152,90},{"Factory",100,143,30},
		{"Mast",47,180,0},{"Stores",-106,99,0},{"PumpHouse",11,167,0},
		{"Factory",-85,-88,15},{"Warehouse",85,-67,-90},{"Crane",0,-135,0},
		{"Refinery",83,-116,0},{"Mast",-103,-10,20},{"PumpHouse",54,4,180},
		{"Stores",-60,30,0},{"PortOffice",82,68,140},{"Drill",-61,101,20},
		{"Barracks",28,121,180},{"Tank5",-48,-43,0},{"Tank5",-51,-16,0},
		{"Dish3",56,52,40},{"Truck2",-27,55,14},{"Truck2",29,-38,-170},
		{"Container3",29,71,-8},{"Container3",31,71,-4,10},{"Container3",-31,-68,20},
		{"Container3",-32,2,-10},{"Container3",28,22,14},{"Container3",0,127,90},
		{"Crate",23,46,8},{"Crate",21,51,20},{"Crate",-23,-27,8},{"Crate",-23,-27,12,4},
	} do prop(table.unpack(p)) end
	for _,side in {-1,1} do
		local x=side*12
		block(at(x,.012,0),V(.16,.025,240),rgb(205,147,69),Enum.Material.Concrete)
		block(at(x+side*.45,.012,0),V(.08,.025,240),rgb(222,204,158),Enum.Material.Concrete)
		for z=-97,100,17 do
			block(at(x-side*4,.017,z),V(.24,.035,6),rgb(203,188,161),Enum.Material.Concrete)
			if z> -60 then
				prop("Barrier",side*19,z,90)
				local c=if side==1 then amber else straw
				local bar=block(at(side*18.95,4.05,z),V(.4,.15,4),c)
				lamp(bar,c,1.6,12)
			end
		end
		for z=-82,91,42 do prop("Lamp18",side*23,z,side*90) end
	end
	local function actor(name,x,y,z,yaw)
		local m=cast:WaitForChild("Rig"):Clone()
		m.Name=name
		local root=m.PrimaryPart
		local h=m:FindFirstChildOfClass("Humanoid")
		if h then
			h.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None
			h.EvaluateStateMachine,h.AutoRotate,h.AutomaticScalingEnabled=false,false,false
		end
		for _,p in m:GetDescendants() do
			if p:IsA("BasePart") then p.Anchored,p.CanCollide,p.CanQuery,p.CanTouch=p==root,false,false,false end
		end
		root.PivotOffset=CF()
		m:PivotTo(CF(at(x,y,z))*A(0,yaw or 0,0))
		m.Parent=scene
		return m
	end
	local function arm(m,kind)
		local tool=Arsenal.tool(kind,"",1)
		local pack=Instance.new("Model")
		pack.Name,pack.Parent=kind,m
		local grip=Instance.new("Weld")
		grip.Name,grip.Part0,grip.Part1="RightGrip",m.RightHand,tool.Handle
		grip.C0,grip.C1=m.RightHand.RightGripAttachment.CFrame,tool.Grip
		for _,p in tool:GetChildren() do p.Parent=pack end
		for _,p in pack:GetDescendants() do
			if p:IsA("BasePart") then p.Massless,p.Anchored,p.CanCollide,p.CanQuery,p.CanTouch=true,false,false,false,false end
		end
		grip.Parent=m.RightHand
		tool:Destroy()
		return pack
	end
	local lead=actor("Runner",-2,3,58)
	local rival=actor("Lookout",-9.4,3,-28,pi)
	if RIVAL then
		local tone=rival:FindFirstChildOfClass("BodyColors")
		if tone then tone:Destroy() end
		for _,p in rival:GetChildren() do if p:IsA("BasePart") then p.Color=RIVAL end end
	end
	local rifle=arm(lead,"M4A1")
	local auto=arm(rival,"AK47")
	local runner=Motion.performer(lead,rifle,true,zero)
	local lookout=Motion.performer(rival,auto,false,zero)
	-- soft key and warm rim travel with the fighters but never tumble with them
	local lights={}
	for _,who in {"lead","sentry"} do
		local p=part(straw)
		p.Transparency,p.Size=1,V(.2,.2,.2)
		local fill=Instance.new("Attachment",p)
		fill.Position=V(4,2,-3)
		lamp(fill,rgb(240,242,248),.55,12)
		local rim=Instance.new("Attachment",p)
		rim.Position=V(-3,3,4)
		lamp(rim,rgb(255,190,130),.8,11)
		lights[who]=p
	end
	local function pose(t)
		runner(t)
		lookout(t)
		for who,p in lights do p.Position=zero+Motion[who](t) end
	end
	for _,v in Motion.CRATES do
		local m=prop("Crate",v[1],v[3],v[4],v[2])
		if m and v[5]~=1 then
			m:ScaleTo(m:GetScale()*v[5])
			local box,size=m:GetBoundingBox()
			m:PivotTo(m:GetPivot()+V(0,zero.Y+v[2]+size.Y/2-box.Y,0))
		end
	end
	local drums={}
	local function drum(x,z)
		local group=Instance.new("Model")
		group.Name,group.Parent="Fuel",scene
		local function ring(y,r,h,color)
			local p=block(at(x,y,z),V(h,r,r),color,Enum.Material.Metal)
			p.Shape,p.Orientation,p.Parent=Enum.PartType.Cylinder,V(0,0,90),group
			p.CastShadow=true
		end
		ring(1.53,2.3,3.05,rgb(168,52,29))
		for _,h in {.08,.9,2.15,3.02} do ring(h,2.38,.11,rgb(66,57,51)) end
		ring(1.52,2.315,.69,rgb(231,162,61))
		local mark=block(at(x,1.52,z+1.16),V(.63,.63,.03),rgb(49,38,35),Enum.Material.SmoothPlastic)
		mark.Orientation,mark.Parent=V(0,0,45),group
		table.insert(drums,{group,group:GetPivot()})
	end
	for _,v in Motion.DRUMS do drum(v.X,v.Z) end
	local target=at(Motion.DRUMS[1].X,2,Motion.DRUMS[1].Z)
	local function marks(t)
		return zero+Motion.lead(t),zero+Motion.sentry(t)
	end
	-- Warm, short streaks, ballistic brass and grit. No energy effects.
	local debris,rounds={},{}
	local random=Random.new(317)
	local function toss(pos,v,gravity,life,size,color,material,angular)
		local p=part(color,material)
		p.Size=size
		p.Position=pos
		table.insert(debris,{p,pos,v,gravity,life,angular,0})
		return p
	end
	local function hit(pos,size)
		for i=1,size do
			local hot=i%3~=0
			local v=V(random:NextNumber(-10,10),random:NextNumber(3,14),random:NextNumber(-7,7))
			toss(pos,v,45,random:NextNumber(.16,.48),if hot then V(.026,.026,.46) else V(.1,.095,.12),
				if hot then straw else rgb(123,105,86),if hot then Enum.Material.Neon else Enum.Material.Concrete,if hot then 0 else 11)
		end
	end
	local function shot(cue,t)
		local gun=if cue.hero then rifle else auto
		local handle=gun.Handle
		local muzzle=handle.Muzzle
		local a,b=marks(t)
		local start=muzzle.WorldPosition
		local goal=if cue.hero then b else a
		local i=cue.index
		local slow=cue.kind=="fuel"
		local solid=true
		if slow then -- just past his hip, into the shoulder of the drum
			local ahead=(target-start).Unit
			goal=target+ahead:Cross(V(0,1,0)).Unit*.75-ahead*.87
		elseif cue.kind=="crate" then goal=at(1.9*sin(i*2.3),2.2+.7*cos(i*4),0)
		elseif cue.kind=="chase" then
			-- stitching the floor behind his heels, now and then past his head
			if i%4==1 then goal+=V(1.3,1.5,6) solid=false
			else goal+=V(1.6*sin(i*1.7),-goal.Y+zero.Y+.03,2.8-i*.35) end
		elseif cue.kind=="reply" then goal+=V(1.7*cos(i*2),if i%2==0 then 1.2 else -2.9,-1.5)
		elseif cue.kind=="body" then goal+=if i==3 or i==5 then V(-.4,.4,0) else V(1.8*cos(i*2),.9*sin(i),-3)
		else goal=start+muzzle.WorldCFrame.LookVector*90 solid=false end
		Muzzle.flash(muzzle,if slow then 1.2 else .78)
		local eject=handle.Eject.WorldCFrame
		local casing=toss(eject.Position,handle.CFrame.RightVector*8+V(0,4+random:NextNumber(0,3),0)-handle.CFrame.LookVector*3,
			31,.88,V(.21,.076,.076),rgb(225,164,67),Enum.Material.Metal,21)
		casing.Shape=Enum.PartType.Cylinder
		local p=part(if slow then rgb(224,156,66) else straw,if slow then Enum.Material.Metal else Enum.Material.Neon)
		local nose,wake
		if slow then
			p.Shape=Enum.PartType.Cylinder
			nose,wake=part(rgb(196,112,58),Enum.Material.Metal),part(straw)
			nose.Shape,nose.Size,wake.Transparency=Enum.PartType.Ball,V(.14,.14,.14),.55
		end
		local length=(goal-start).Magnitude
		table.insert(rounds,{part=p,start=start,goal=goal,at=t,life=if slow then Motion.BOOM-t else length/630,slow=slow,hit=solid,nose=nose,wake=wake})
	end
	local function action(t,previous)
		local dt=math.max(0,t-previous)
		for _,cue in Motion.cues do
			if cue.time>previous and cue.time<=t and t-cue.time<.12 then shot(cue,cue.time) end
		end
		for i=#rounds,1,-1 do
			local r=rounds[i]
			local u=unit((t-r.at)/r.life)
			local p=r.part
			local forward=(r.goal-r.start).Unit
			local pos=r.start:Lerp(r.goal,u)
			if r.slow then
				p.Size=V(.46,.14,.14)
				p.CFrame=CFrame.lookAt(pos,pos+forward)*A(0,pi/2,0)
				local long=math.min(3.4,(pos-r.start).Magnitude) -- the hot nose and the torn air behind it
				r.nose.CFrame=CFrame.lookAt(pos+forward*.23,pos+forward)
				r.wake.Size=V(.035,.035,long)
				r.wake.CFrame=CFrame.lookAt(pos,pos+forward)*CF(0,0,long*.5+.24)
			else
				local dist=(r.goal-r.start).Magnitude
				local length=math.min(dist*.25,5.2)
				p.Size=V(.031,.031,length)
				p.CFrame=CFrame.lookAt(pos,pos+forward)*CF(0,0,length*(u-.5))
			end
			if u>=1 then
				p:Destroy()
				if r.slow then r.nose:Destroy() r.wake:Destroy() end
				table.remove(rounds,i)
				if r.hit then hit(r.goal,if r.slow then 24 else 8) end
			end
		end
		-- Grit where weight meets the floor: slides, heels dragged back, landings.
		for _,g in {{4.46,5.2,"lead"},{10.08,10.5,"sentry"},{12.94,13.1,"lead"},{13.66,14.15,"lead"},{15.9,16.4,"sentry"}} do
			if t>g[1] and t<g[2] and math.floor(t*40)~=math.floor(previous*40) then
				local spot=zero+Motion[g[3]](t)*V(1,0,1)
				toss(spot+V(random:NextNumber(-.7,.7),.1,random:NextNumber(-.7,.7)),V(random:NextNumber(-4,4),random:NextNumber(1,4),random:NextNumber(-4,4)),18,.4,V(.09,.08,.14),rgb(150,122,89),Enum.Material.Concrete,8)
			end
		end
		for _,g in {{5.22,"lead",8},{8.06,"lead",9},{12.37,"lead",20},{13.69,"lead",12},{15.87,"sentry",20}} do
			if previous<g[1] and t>=g[1] and t-g[1]<.12 then
				local spot=zero+Motion[g[2]](t)*V(1,0,1)
				for _=1,g[3] do
					toss(spot+V(0,.12,0),V(random:NextNumber(-9,9),random:NextNumber(2,7),random:NextNumber(-9,9)),26,.5,V(.12,.1,.17),rgb(150,122,89),Enum.Material.Concrete,9)
				end
			end
		end
		-- Steel on steel, and the empty magazine.
		if previous<8.56 and t>=8.56 and t<8.68 then hit(auto.Handle.Muzzle.WorldPosition:Lerp(rifle.Handle.Muzzle.WorldPosition,.5),12) end
		if previous<8.94 and t>=8.94 and t<9.06 then hit(rival.Head.Position:Lerp(lead.RightHand.Position,.35),6) end
		if previous<Motion.MAG.drop and t>=Motion.MAG.drop and t<Motion.MAG.drop+.12 then
			toss(lead.LeftHand.Position,V(2.5,1.5,1.5),40,1.2,V(.2,.85,.45),rgb(38,38,42),Enum.Material.Metal,7)
		end
		for i=#debris,1,-1 do
			local d=debris[i]
			d[7]+=math.min(.07,dt)
			local p,base,v,g,life,spin,age=table.unpack(d)
			local pos=base+v*age-V(0,.5*g*age^2,0)
			if age>=life or pos.Y<zero.Y then
				p:Destroy()
				table.remove(debris,i)
			else
				p.CFrame=if spin~=0 then CF(pos)*A(spin*age,spin*age*.65,age*5) else CFrame.lookAt(pos,pos+v-V(0,g*age,0))
				p.Transparency=unit((age/life-.6)/.4)
			end
		end
		for _,e in {{Motion.BOOM,-3.7,-11,8},{Motion.BOOM+.14,-6.1,-10.6,10},{Motion.BOOM+.26,-4.9,-7.5,9}} do
			if previous<e[1] and t>=e[1] and t-e[1]<.12 then
				local spot=at(e[2],0,e[3])
				Blast.burst(spot,e[4])
				for _=1,18 do
					toss(spot+V(0,1,0),V(random:NextNumber(-22,22),random:NextNumber(7,30),random:NextNumber(-20,20)),
						48,1.4,V(.24,.1,.56),rgb(80,51,38),Enum.Material.Metal,12)
				end
			end
		end
		for i,d in drums do
			local u=math.max(0,t-Motion.BOOM-(i-1)*.085)
			if u>0 then
				d[1]:PivotTo((d[2]+V((i*9-21)*u,24*u-18*u*u,(i*7-9)*u))*A(u*6,u*4,u*3))
			end
		end
	end
	local function panel(name,x,y,w,h,color)
		local f=Instance.new("Frame")
		f.Name,f.Position,f.Size,f.BorderSizePixel,f.BackgroundColor3=name,UDim2.fromScale(x,y),UDim2.fromScale(w,h),0,color
		f.Parent=hud
		return f
	end
	local black=Color3.new()
	local top=panel("Top",0,0,1,0,black)
	local low=panel("Bottom",0,1,1,0,black)
	local fade=panel("Iris",0,0,1,1,black)
	local title=Instance.new("TextLabel")
	title.Font,title.Text,title.TextScaled=Enum.Font.GothamBlack,"P R O J E C T G U N S",true
	title.AnchorPoint,title.Position,title.BackgroundTransparency=Vector2.new(.5,.5),UDim2.fromScale(.5,.49),1
	title.TextColor3,title.Parent=rgb(240,236,223),hud
	local rule=panel("Ember",.5,.585,0,.004,amber)
	rule.AnchorPoint=Vector2.new(.5,0)
	local function frame(film,t) -- film seconds for the cut, action seconds for everything in front of the lens
		local pos,focus,lens,rollAngle=Operator.view(t,Motion.steady("A",t),Motion.steady("B",t))
		pos,focus=zero+pos,zero+focus
		local insert=false
		if t>15.03 and t<Motion.BOOM then
			for _,r in rounds do -- ride the last round
				if r.slow then
					local u=unit((t-15.03)/(Motion.BOOM-15.03))
					local tip=r.start:Lerp(r.goal,unit((t-r.at)/r.life))
					local ahead=(r.goal-r.start).Unit
					local beside=ahead:Cross(V(0,1,0)).Unit
					pos=tip+beside*(1.25-.25*u)-ahead*(.75-.2*u)+V(0,.22,0)
					focus=tip+ahead*(.55+.25*u)
					lens,rollAngle,insert=46-8*u,-7+7*u,true
				end
			end
		end
		local shake=.1*pulse(t,2.02,7)+.16*pulse(t,5.22,7)+.14*pulse(t,5.74,8)+.14*pulse(t,8.07,8)+.16*pulse(t,8.56,12)
			+.4*pulse(t,8.94,9)+.3*pulse(t,10,8)+.42*pulse(t,11.85,8)+.4*pulse(t,12.37,8)+.24*pulse(t,13.69,8)+.2*pulse(t,14.96,15)
			+.6*pulse(t,Motion.BOOM,5)+.4*pulse(t,Motion.BOOM+.14,4)+.3*pulse(t,15.87,8)
		for _,c in Motion.cues do shake+=.05*pulse(t,c.time,20) end
		pos+=V(.045*sin(film*3.1),.036*sin(film*4.7),.02*cos(film*2.6))
		local aspect=cam.ViewportSize.X/math.max(1,cam.ViewportSize.Y)
		local bar=math.clamp((1-aspect/2.35)*.5,0,.32)
		top.Size,low.Size=UDim2.fromScale(1,bar),UDim2.fromScale(1,bar)
		low.Position=UDim2.fromScale(0,1-bar)
		cam.CameraType=Enum.CameraType.Scriptable
		if blur then
			blur.FocusDistance=(focus-pos).Magnitude
			blur.InFocusRadius=if insert then 1.2 else math.max(5,(focus-pos).Magnitude*.75)
		end
		cam.CFrame=CFrame.lookAt(pos,focus)*A(shake*.026*sin(film*64),shake*.022*cos(film*87),rad(rollAngle+shake*sin(film*43)))
		cam.Focus=CF(focus)
		cam.FieldOfView=math.min(112,math.deg(2*math.atan(math.tan(rad(lens*.5))*1.78/math.min(aspect,2.35))))
		local flash=pulse(t,Motion.BOOM,15)*.47
		fade.BackgroundColor3=if flash>.01 then rgb(255,211,148) else black
		fade.BackgroundTransparency=1-math.max(1-ease(film/.22),flash,ease((film-19.1)/.36))
		local reveal=ease((film-19.42)/.18)*(1-ease((film-21.5)/.42))
		title.TextTransparency,rule.BackgroundTransparency=1-reveal,1-reveal
		title.Size=UDim2.fromScale(.54+.025*(film-19.42),.18)
		rule.Size=UDim2.fromScale(.39*ease((film-19.42)/.7),.004)
		UIS.MouseIconEnabled=false
	end
	pose(Motion.clock(0))
	Blast.prepare()
	if not active then return end
	set(cam,{CFrame=cam.CFrame,CameraType=Enum.CameraType.Scriptable,FieldOfView=cam.FieldOfView,Focus=cam.Focus})
	set(UIS,{MouseIconEnabled=false})
	set(Light,{ClockTime=17.15,ExposureCompensation=.12,Brightness=3.4,Ambient=rgb(131,127,132),OutdoorAmbient=rgb(136,132,135),ColorShift_Top=rgb(255,168,95)})
	local atm=Light:FindFirstChildOfClass("Atmosphere")
	if atm then set(atm,{Density=.39,Haze=2.3,Glare=.29,Color=rgb(218,217,213),Decay=rgb(139,117,103)}) end
	local grade=Light:FindFirstChildOfClass("ColorCorrectionEffect")
	if grade then set(grade,{Enabled=true,Contrast=.06,Saturation=-.08,TintColor=rgb(255,249,240)}) end
	
	if blur then set(blur,{Enabled=true,NearIntensity=.18,FarIntensity=.18,InFocusRadius=32,FocusDistance=22}) end
	pcall(function()
		local flags={}
		for _,item in Enum.CoreGuiType:GetEnumItems() do
			if item.Name~="All" then pcall(function() flags[item]=UI:GetCoreGuiEnabled(item) end) end
		end
		table.insert(saved,function() for item,v in flags do pcall(UI.SetCoreGuiEnabled,UI,item,v) end end)
		UI:SetCoreGuiEnabled(Enum.CoreGuiType.All,false)
	end)
	hud.Parent=gui
	local function hide(screen)
		if screen~=hud and screen:IsA("ScreenGui") and screen.Enabled then hidden[screen]=true screen.Enabled=false end
	end
	for _,screen in gui:GetChildren() do hide(screen) end
	connect(gui.ChildAdded,hide)
	local t,previous=0,-1
	local function abort(reason)
		warn("Saltline trailer: "..tostring(reason))
		stop()
	end
	connect(Run.PreSimulation,function(dt)
		t=script:GetAttribute("Hold") or math.min(22,t+dt)
		local ok,err=pcall(pose,Motion.clock(t))
		if not ok then abort(err) end
	end)
	local function render()
		if t>=22 then stop() return end
		local now=Motion.clock(t)
		action(now,previous)
		frame(t,now)
		previous=now
		script:SetAttribute("Time",t)
	end
	Run:BindToRenderStep("SaltlineTake",Enum.RenderPriority.Last.Value+10,function()
		local ok,err=pcall(render)
		if not ok then abort(err) end
	end)
	script:SetAttribute("Playing",true)
end
local function toggle()
	if busy then return end
	if active then stop() return end
	active,busy=true,true
	local ok,err=xpcall(roll,debug.traceback)
	if not ok then
		warn("Saltline trailer: "..err)
		if stop then stop() end
		active=false
	end
	busy=false
end
local context=Instance.new("InputContext")
local key=Instance.new("InputAction")
local binding=Instance.new("InputBinding")
context.Name,key.Name,key.Type="Trailer","Roll",Enum.InputActionType.Bool
binding.KeyCode,binding.Parent,key.Parent=Enum.KeyCode.K,key,context
key.Pressed:Connect(function() if not UIS:GetFocusedTextBox() then toggle() end end)
context.Parent=script
local event=Instance.new("BindableEvent")
event.Name,event.Parent="Roll",script
event.Event:Connect(toggle)
if area:GetAttribute("AutoPlay") then task.delay(4,toggle) end
]====])
director.RunContext = Enum.RunContext.Client
local moves = put(director, "Choreography", "ModuleScript", [====[
-- CROSSING FIRE | one unbroken fight for two block R15s: ambush, sprint, slide, reload, vault, close combat, dive, last shot.
-- Times here are ACTION time. RAMPS slows the film down around the big moments; clock() turns film time into action time.
-- A = the runner (M4A1), starts at the far end facing -Z. B = the lookout (AK47), faces him. Yaw grows to the left.
--   hip {x, y, z} world     rot {yaw, pitch, roll}: pitch - leans forward, roll + leans left     chest {pitch, yaw, roll} on the hips
--   gaze {space, x, y, forward} what the eyes follow     nod {pitch, yaw, roll, weight} on top of the gaze
--   gun {space, x, y, forward, pitch, yaw, roll}: "a" aims from the chest, "c" is carried by the chest, "w" is fixed in the world
--   LH LF RF {space, x, y, forward}: c chest, p hips, w world, g own rifle, G the other rifle, oc op oh the opponent's body
local E = require(script:WaitForChild("Engine"))
local V, CF = Vector3.new, CFrame.new
local sin, cos, rad = math.sin, math.cos, math.rad
local key, steps, gait, hit = E.key, E.steps, E.gait, E.hit
local M = { LENGTH = 18.2, END = 22 }

local function HOLD() return { "g", -.23, -.02, .89 } end -- support hand under the rifle
local function AIM(yaw, roll, x) return { "a", x or .62, .4, .82, 0, yaw or 0, roll or 0 } end
local function LOW() return { "c", .36, -.3, .8, -32, 26, 6 } end
local function PORT() return { "c", .45, -.22, .85, 26, 52, 4 } end

---------------------------------------------------------------- 0.0 - 2.4 walks in, hears it, ducks the first burst
key("A", 0, { hip = { -2.2, 1.84, 58 }, rot = { 3, -2, 0 }, chest = { -5, -6, 0 }, gun = LOW(), gaze = { "w", -16, 3.5, 40 }, nod = { -4, 0, 2 }, LH = HOLD() })
key("A", .7, { hip = { -2.05, 1.84, 54.6 }, rot = { 1, -3, 1 }, chest = { -6, 4, -1 }, gaze = { "w", -13, 3.8, 36 }, gun = { "c", .5, -.34, .8, -36, 26, 6 } })
key("A", 1.1, { gaze = { "w", 9, 3.2, 38 } })
key("A", 1.35, { hip = { -2.1, 1.82, 51.6 }, rot = { -3, -3, -1 }, chest = { -5, -4, 1 }, gaze = { "w", 10, 3.2, 34 } })
key("A", 1.62, { gaze = { "oh", 0, 0, 0 }, nod = { 3, 0, -4 } }) -- the eyes catch him first
key("A", 1.74, { hip = { -2.15, 1.82, 50.5 }, rot = { -8, -5, 0 }, chest = { 2, -2, 0 }, gun = { "c", .52, -.22, .82, -26, 24, 4 } })
key("A", 1.98, { hip = { -2.2, 1.8, 50.35, stop = true }, rot = { -14, -7, 1 }, chest = { -5, 2, 0 }, gun = { "c", .56, .12, .84, -10, 14, 0 }, nod = { 0, 0, 0 } })
key("A", 2.1, { gun = { "c", .5, .05, .7, 8, 30, 10 }, nod = { -26, -8, 14 }, chest = { -26, -10, 8 }, gaze = { "w", 1, 0, 44 } })
key("A", 2.26, { hip = { -2.95, 1.12, 50 }, rot = { 6, -26, 14 }, chest = { -24, -4, 9 }, gun = PORT(), nod = { -20, 0, 6 }, gaze = { "w", -6, 1, 40 } })
key("A", 2.48, { hip = { -4.4, 1.5, 48 }, rot = { 27, -34, 15 }, chest = { -10, 6, 4 }, nod = { 2, 0, 0 }, gaze = { "w", -7, 2.4, 34 } })
steps("A", "RF", { { 1.86, 2.36, -1.5, 50.7, -30 } })
steps("A", "LF", { { 2.12, 2.46, -3.6, 49.3, 8 } })

---------------------------------------------------------------- 2.5 - 4.4 flat-out sprint, weaving between the bursts
key("A", 2.95, { hip = { -5.7, 1.84, 40.6 }, rot = { 4, -21, 3 }, chest = { -5, 0, 0 }, gaze = { "oh", 0, 0, 0 }, gun = { "c", .42, -.18, .86, 30, 54, 2 } })
key("A", 3.2, { nod = { -4, 0, -5 }, chest = { -8, -6, -3 } })
key("A", 3.42, { hip = { -4.8, 1.82, 32.2 }, rot = { -15, -20, -10 }, chest = { -7, 2, 0 }, gaze = { "w", 1, 2.4, 14 } })
key("A", 3.66, { chest = { -22, 8, -6 }, nod = { -14, 0, -8 }, gun = { "c", .42, -.1, .76, 38, 50, 8 } }) -- one goes past his ear
key("A", 3.86, { hip = { -2.2, 1.78, 24.4 }, rot = { -18, -23, -7 }, chest = { -9, -2, 0 }, nod = { 0, 0, 0 }, gaze = { "w", .5, 1.5, 4 } })
key("A", 4.2, { hip = { .1, 1.72, 17.6 }, rot = { -12, -17, 0 }, chest = { -8, 2, 0 }, gun = { "c", .5, -.05, .84, 14, 36, 0 }, gaze = { "oh", 0, 0, 0 } })
gait("A", -.48, 1.5, { step = .495, first = "LF", width = .4 })
gait("A", 2.56, 4.2, { step = .235, run = 1, first = "RF", width = .34 })

---------------------------------------------------------------- 4.4 - 5.6 drops into the slide, fires over his boots, boots meet the crate
key("A", 4.4, { hip = { .75, 1.3, 13.9 }, rot = { -14, 12, 8 }, chest = { -14, -6, 0 }, gun = { "c", .6, .15, .88, 4, 16, -4 }, LF = { "p", -.4, -1.05, .1, toe = -30 }, RF = { "p", .4, -1.3, 1.15, toe = 4 } })
key("A", 4.58, { hip = { .95, .74, 10.6 }, rot = { -24, 42, 12 }, chest = { -10, -4, -6 }, gun = AIM(0, -10), LF = { "p", -.6, -.78, .34, toe = -30, pole = V(-.9, .2, -1) }, RF = { "p", .42, -1.36, .98, toe = 0 } })
key("A", 4.95, { hip = { .95, .62, 6.4 }, rot = { -26, 46, 14 }, chest = { -16, 0, -8 }, gun = AIM(0, -12), LF = { "p", -.62, -.76, .32, toe = -30, pole = V(-.9, .2, -1) }, RF = { "p", .42, -1.4, .94, toe = 0 } })
key("A", 5.2, { hip = { .85, .7, 4.55 }, rot = { -14, 28, 10 }, chest = { -26, 2, -4 }, gun = { "c", .55, .1, .82, 8, 22, -4 }, RF = { "w", 1.0, .72, 3.1, yaw = -5, toe = 40 }, LF = { "p", -.55, -.8, .7, toe = -20, pole = V(-.9, .3, -1) }, gaze = { "w", .5, 2.6, 1 } })
key("A", 5.38, { hip = { .7, 1.0, 4.0 }, rot = { 30, -6, 4 }, chest = { -26, 10, 0 }, gun = PORT(), nod = { -8, 0, 0 } })
hit("A", 5.22, { chest = V(-12, 0, 0), head = V(-10, 0, 0), gun = V(0, -.1, -.1) })
-- the rest of the speed turns him round and puts his back against the crate
key("A", 5.6, { hip = { .45, 1.12, 3.62 }, rot = { 118, -8, 0 }, chest = { -14, 14, 0 }, gaze = { "w", -4, 2, 9 }, gun = PORT() })
key("A", 5.76, { hip = { .3, .98, 3.42, stop = true }, rot = { 176, 7, 0 }, chest = { 3, 2, 0 }, nod = { 8, 0, 0 } })
key("A", 6.02, { hip = { .25, .66, 3.6 }, rot = { 184, 15, 2 }, chest = { -14, 2, -2 }, gun = { "c", .5, -.1, .85, 26, 38, -14 }, gaze = { "g", 0, .1, 1.3 }, nod = { 0, 0, 0 } })
hit("A", 5.74, { chest = V(9, 0, 0), head = V(13, 0, 0), gun = V(0, .1, .12) })
steps("A", "LF", { { 5.42, 5.6, -.5, 4.6, 60 }, { 5.74, 6.98, .95, 5.1, 176 } })
steps("A", "RF", { { 5.6, 5.8, .35, 4.9, 150 }, { 5.94, 7.0, -.55, 5.45, 192 } })

---------------------------------------------------------------- 6.0 - 7.0 reload with bullets chewing the crate behind his head
key("A", 5.86, { LH = HOLD() })
key("A", 5.98, { LH = { "g", 0, -.62, 1.34 } })
key("A", 6.1, { LH = { "c", -.75, -1.05, .75 } }) -- old magazine is dropped, not placed
key("A", 6.22, { LH = { "p", -1.05, .15, .3 } })
key("A", 6.38, { LH = { "g", -.15, -1.1, 1.3 } })
key("A", 6.47, { LH = { "g", 0, -.55, 1.32, snap = true } })
key("A", 6.55, { LH = { "g", -.2, -.2, 1.0 } })
key("A", 6.65, { LH = { "g", -.18, .62, .72 } })
key("A", 6.74, { LH = { "g", -.2, .6, .22 } })
key("A", 6.9, { LH = HOLD() })
hit("A", 6.47, { gun = V(0, .09, 0), tilt = V(5, 0, -7) })
hit("A", 6.75, { gun = V(0, 0, .08), tilt = V(3, 0, 5) })
key("A", 6.3, { hip = { .25, .64, 3.62 }, rot = { 185, 13, 0 }, chest = { -20, -3, 3 }, gun = { "c", .48, 0, .85, 34, 34, -20 }, gaze = { "g", 0, 0, 1.3 } })
key("A", 6.6, { chest = { -12, 5, 0 }, gun = { "c", .5, -.05, .85, 24, 36, 4 }, gaze = { "g", 0, .4, 1 } })
hit("A", 5.95, { head = V(-9, 6, 5), chest = V(-7, 0, 3) })
hit("A", 6.56, { head = V(-12, -5, -6), chest = V(-9, 0, -4) })
key("A", 6.76, { hip = { .25, .68, 3.62 }, rot = { 188, 10, 0 }, gaze = { "w", 6, 2.8, 1 } }) -- looks back over the shoulder, decides
key("A", 6.95, { hip = { .22, .8, 3.8 }, rot = { 198, -4, 0 }, chest = { -20, 14, 0 }, gun = PORT(), gaze = { "w", 1, 2.6, 0 } })

---------------------------------------------------------------- 7.0 - 8.0 rolls off the crate, plants a hand and goes over it
key("A", 7.14, { hip = { .1, 1.25, 4.6 }, rot = { 268, -22, 6 }, chest = { -16, 10, 0 }, gaze = { "w", -1, 2.6, 1 } })
key("A", 7.3, { hip = { -.2, 1.22, 5.35 }, rot = { 338, -28, 0 }, chest = { -18, 6, 0 }, gun = { "c", .55, -.1, .8, 34, 40, 0 }, LH = HOLD() })
key("A", 7.46, { hip = { -.3, 1.66, 4.5, air = false }, rot = { 356, -30, 4 }, chest = { -10, -4, 0 }, gun = { "c", .7, .05, .8, 38, 30, 0 }, LH = { "c", -1.2, .3, 1.1, pole = V(-1, -.3, .5) } })
key("A", 7.6, { hip = { -.25, 3.0, 2.8 }, rot = { 350, -44, 34 }, chest = { 4, -8, 4 }, LH = { "w", -1.55, 3.02, 1.55, pole = V(-1, .3, .6) }, gun = { "c", .8, .1, .85, 30, 22, 0 } })
key("A", 7.72, { hip = { .1, 3.95, 1.0 }, rot = { 342, -34, 62 }, chest = { 6, -4, -8 }, LH = { "w", -1.55, 3.02, 1.5, pole = V(-1, .3, .6) }, gaze = { "oh", 0, 0, 0 } })
key("A", 7.86, { hip = { -.2, 3.25, -1.0 }, rot = { 354, -18, 26 }, chest = { -8, 0, 0 }, LH = { "c", -1.5, .1, .5, pole = V(-1, .1, .6) }, gun = { "c", .8, -.05, .85, 22, 30, 0 } })
key("A", 8.05, { hip = { -.45, 1.5, -3.1 }, rot = { 360, -24, 0 }, chest = { -20, 0, 0 }, LH = { "c", -1.35, -.2, .5 }, gun = { "c", .6, -.2, .8, 16, 42, 0 } })
key("A", 8.2, { LH = HOLD() })
steps("A", "LF", { { 7.16, 7.5, -.75, 4.3, 340, toe = -45 } })
steps("A", "RF", { { 7.16, 7.4, .4, 5.9, 330, toe = -40 } })
key("A", 7.62, { LF = { "p", -.3, -1.45, -.45, toe = -50 }, RF = { "p", .5, -1.5, -.3, toe = -50 } })
key("A", 7.76, { LF = { "p", -.1, -1.25, .35, toe = -40 }, RF = { "p", .55, -1.4, .75, toe = -30 } })
key("A", 7.92, { LF = { "p", -.2, -1.15, .1, toe = -30 }, RF = { "p", .4, -1.5, .75, toe = -10 } })
hit("A", 8.07, { chest = V(-7, 0, 0), head = V(-9, 0, 0), gun = V(0, -.12, 0) })
gait("A", 8.05, 8.4, { step = .175, run = 1, first = "RF", width = .34 })

---------------------------------------------------------------- 8.4 - 9.1 knocks the AK aside, steps through, stock to the jaw
key("A", 8.3, { hip = { -.6, 1.66, -5.9 }, rot = { 366, -24, 3 }, chest = { -6, 14, 0 }, gun = { "c", .25, -.35, .85, 28, 66, 0 } })
key("A", 8.55, { hip = { -.65, 1.52, -8.8 }, rot = { 348, -13, -3 }, chest = { -4, -16, 0 }, gun = { "c", .5, .2, 1.05, 30, 2, 0, snap = true } })
hit("A", 8.56, { gun = V(-.12, 0, .06), tilt = V(0, 9, 6), chest = V(0, 4, 0) })
key("A", 8.75, { hip = { -.6, 1.46, -10.7 }, rot = { 334, -12, -6 }, chest = { -4, -26, 0 }, gun = { "c", .85, .15, .72, 42, 80, -20 } })
key("A", 8.93, { hip = { -.5, 1.72, -12.05 }, rot = { 380, -15, 4 }, chest = { -5, 16, 0 }, gun = { "c", .72, .62, 1.12, -4, 176, 0 }, snap = true })
key("A", 9.0, { hip = { -.48, 1.72, -12.15 }, rot = { 383, -15, 4 }, chest = { -5, 20, 0 }, gun = { "c", .68, .62, 1.14, -4, 179, 0 } })
key("A", 9.2, { hip = { -.4, 1.62, -12.3 }, rot = { 398, -9, 6 }, chest = { -6, 30, 4 }, gun = { "c", .25, .25, 1, 14, 158, 0 } })
steps("A", "LF", { { 8.46, 9.04, -1.25, -9.6, 372 }, { 9.28, 9.72, -1.15, -12.1, 392 } })
steps("A", "RF", { { 8.86, 9.36, .15, -12.7, 372 }, { 9.52, 9.86, .95, -12.0, 350, toe = -45 } })

---------------------------------------------------------------- 9.2 - 10.6 the AK comes round; under it, then shoulder first into his ribs
key("A", 9.4, { hip = { -.2, 1.35, -12.35 }, rot = { 382, -16, 6 }, chest = { -16, 10, 6 }, gun = { "c", .4, -.1, .8, 44, 60, 0 } })
key("A", 9.6, { hip = { .15, .92, -12.4 }, rot = { 366, -34, -4 }, chest = { -40, 0, -4 }, gun = { "c", .42, -.2, .7, 30, 62, 0 }, nod = { 4, 0, 0, .6 } })
key("A", 9.76, { hip = { .45, .98, -12.75 }, rot = { 372, -38, -14 }, chest = { -26, 6, -6 }, nod = { 0, 0, 0, 1 } })
key("A", 9.98, { hip = { -.05, 1.3, -14.1, snap = true }, rot = { 366, -44, -4 }, chest = { -10, -14, 0 }, gun = { "c", .55, -.4, .6, 30, 58, 0 }, nod = { -4, 24, 0, 0 } })
key("A", 10.32, { hip = { -.25, 1.38, -16.7 }, rot = { 364, -42, -2 }, chest = { -8, -8, 0 }, nod = { -4, 26, 0, 0 } })
key("A", 10.52, { hip = { -.3, 1.5, -16.5 }, rot = { 358, -26, 0 }, chest = { -8, -2, 0 }, gun = { "c", .5, -.25, .85, 40, 60, 0 }, nod = { 0, 0, 0, .8 } })
hit("A", 9.99, { chest = V(8, 0, 0), head = V(8, 0, 0) })
steps("A", "LF", { { 9.88, 10.04, -.8, -14.0, 368, toe = -40 }, { 10.2, 10.74, -.9, -16.8, 368 } })
steps("A", "RF", { { 10.04, 10.2, .25, -15.0, 360, toe = -44 }, { 10.36, 10.84, .35, -15.3, 344 } })

---------------------------------------------------------------- 10.6 - 11.6 both hands on one rifle: they wrench each other half round
local CENTRE = V(-.3, 0, -17.25)
local function ring(angle, out, right) -- a spot on the circle they turn on, seen from the fighter standing there
	local a = rad(angle)
	return CENTRE.X + sin(a) * out + cos(a) * right, CENTRE.Z + cos(a) * out - sin(a) * right
end
for _, r in {
	{ 10.7, 0, 1.42, 1.62, -12, 4, 40, 58 }, { 10.88, 22, 1.3, 1.5, -20, -9, 54, 44 }, { 11.06, 62, 1.42, 1.66, -9, 8, 62, 64 },
	{ 11.24, 108, 1.28, 1.5, -19, -8, 50, 40 }, { 11.42, 150, 1.4, 1.62, -12, 8, 58, 60 }, { 11.6, 176, 1.36, 1.66, -10, 0, 48, 50 },
} do
	local x, z = ring(r[2], r[3], 0)
	key("A", r[1], { hip = { x, r[4], z }, rot = { 360 + r[2], r[5], r[6] }, chest = { -6, -r[6] * 1.3, r[6] * .8 }, gun = { "c", .42, -.02 + r[6] * .012, .92, r[7], r[8], r[6] }, nod = { 0, 0, -r[6], .8 } })
	local i, j = ring(r[2] + 180, r[3], 0)
	key("B", r[1] + .03, { hip = { i, 3.2 - r[4], j }, rot = { -180 + r[2], -r[5] * .3 - 10, r[6] }, chest = { -10, r[6] * 1.4 + 14, r[6] * .8 }, gun = { "c", 1.15, -.45, .45, 14 - r[6], -62, 0 }, nod = { 0, 0, -r[6], .8 } })
end
local function shuffle(who, foot, right, list)
	local t = {}
	for _, s in list do
		local angle = s[3] + (if who == "B" then 180 else 0)
		local x, z = ring(angle, s[4], right)
		table.insert(t, { s[1], s[2], x, z, (if who == "A" then 360 else -360) + angle - right * 14 })
	end
	steps(who, foot, t)
end
shuffle("A", "LF", -.6, { { 10.88, 11.08, 48, 1.1 }, { 11.2, 11.38, 118, 1.15 }, { 11.5, 11.9, 178, 1.2 } })
shuffle("A", "RF", .6, { { 10.98, 11.2, 66, 1.8 }, { 11.32, 11.5, 142, 1.8 }, { 11.64, 11.9, 180, 1.95 } })

---------------------------------------------------------------- 11.8 - 13.0 kicked off his feet: flies, hits flat, rolls over the shoulders and up
key("A", 11.84, { hip = { -.3, 1.72, -18.85 }, rot = { 540, -10, 0 }, chest = { -4, 0, 0 }, gun = { "c", .45, .1, 1.0, 40, 50, 0 } })
key("A", 11.92, { hip = { -.3, 1.8, -19.35 }, rot = { 540, -30, 0 }, chest = { -40, 0, 0 }, gun = { "c", .55, .3, 1.2, 20, 45, 0 }, LH = { "c", -1.3, .35, 1.2 }, nod = { -18, 0, 0, 0 } })
key("A", 12.12, { hip = { -.3, 2.05, -22.0 }, rot = { 540, 14, 3 }, chest = { -36, 0, 0 }, gun = { "c", .9, .25, 1.05, 16, 20, 0 }, LH = { "c", -1.5, .3, 1.05 }, nod = { -14, 0, 0, 0 } })
key("A", 12.36, { hip = { -.3, .66, -24.9 }, rot = { 540, 82, 2 }, chest = { -16, 0, 0 }, gun = { "c", 1.0, 0, .85, 34, 30, 0 }, LH = { "c", -1.7, -.2, .3 }, nod = { -30, 0, 0, 0 } })
hit("A", 12.37, { chest = V(-12, 0, 0), head = V(16, 0, 0), gun = V(0, .15, .1) })
key("A", 12.52, { hip = { -.3, 1.3, -26.2 }, rot = { 540, 142, 4 }, chest = { -40, 0, 0 }, gun = { "c", .5, -.25, .8, 30, 58, 0 }, LH = { "c", -1.2, -.5, .9 }, nod = { -42, 0, 0, 0 } })
key("A", 12.66, { hip = { -.3, 2.85, -27.3 }, rot = { 540, 214, 4 }, chest = { -44, 0, 0 }, nod = { -42, 0, 0, 0 } })
key("A", 12.8, { hip = { -.3, 1.75, -28.3 }, rot = { 540, 300, 0 }, chest = { -36, 0, 0 }, nod = { -20, 0, 0, .3 }, LH = { "c", -1.1, -.6, 1.0 } })
key("A", 12.94, { hip = { -.25, .98, -28.9 }, rot = { 537, 340, 0 }, chest = { -26, 0, 0 }, gun = { "c", .55, 0, .85, 10, 28, 0 }, LH = { "w", .95, .3, -28.0 }, nod = { 6, 0, 0, 1 } })
key("A", 13.06, { hip = { .1, .96, -29.3 }, rot = { 530, 338, 6 }, chest = { -22, 0, 4 }, gun = { "c", .6, .15, .9, 6, 14, 0 }, LH = { "w", 1.05, .3, -28.6 } })
key("A", 11.93, { LF = { "p", -.42, -1.6, .75, toe = -30 }, RF = { "p", .42, -1.55, .8, toe = -30 } })
key("A", 12.12, { LF = { "p", -.5, -1.3, 1.1, toe = -10 }, RF = { "p", .5, -1.1, 1.2, toe = -10 } })
key("A", 12.36, { LF = { "p", -.55, -1.25, 1.15, toe = -20 }, RF = { "p", .5, -1.45, .7, toe = -20 } })
key("A", 12.56, { LF = { "p", -.4, -.9, 1.1, toe = -30 }, RF = { "p", .45, -1.2, 1.05, toe = -30 } })
key("A", 12.72, { LF = { "p", -.4, -.95, 1.0, toe = -20 }, RF = { "p", .45, -1.05, .85, toe = -30 } })
for _, f in { { "LF", 12.88, .45, -28.1, 525 }, { "LF", 13.05, .6, -28.6, 520 }, { "RF", 12.9, -.85, -29.1, 555 }, { "RF", 13.06, -.75, -29.7, 560 } } do key("A", f[2], { [f[1]] = { "f", f[3], f[4], yaw = f[5], toe = if f[1] == "RF" then -30 else 0 } }) end

---------------------------------------------------------------- 13.1 - 14.2 straight out of the roll into a sideways dive, firing all the way
key("A", 13.17, { hip = { 1.1, 1.42, -29.2, air = true }, rot = { 522, 350, 28 }, chest = { -8, 0, 10 }, gun = AIM(0, 4), LH = { "c", -1.1, .2, 1.2 } })
key("A", 13.3, { LH = HOLD() })
key("A", 13.4, { rot = { 516, 356, 62 }, chest = { -2, 0, 10 } })
key("A", 13.68, { hip = { 6.7, 1.3, -28.6 }, rot = { 512, 358, 72 }, chest = { -4, 0, 2 }, gun = AIM(0, 4, .45) })
key("A", 13.95, { hip = { 8.3, 1.08, -28.4 }, rot = { 510, 358, 60 }, chest = { -14, 0, -10 } })
key("A", 14.2, { hip = { 8.75, .98, -28.35, stop = true }, rot = { 510, 362, 50 }, chest = { -18, 0, -16 }, gun = AIM(0, -12, .45) })
hit("A", 13.69, { chest = V(0, 0, 11), head = V(0, 0, 14), gun = V(.1, -.12, 0), tilt = V(-8, 0, 8) })
key("A", 13.12, { LF = { "f", .75, -28.7, yaw = 520, toe = -20 } })
key("A", 13.16, { RF = { "f", -.7, -29.75, yaw = 560, toe = -50 } })
key("A", 13.32, { LF = { "p", -.45, -1.35, .55, toe = -40 } })
key("A", 13.3, { RF = { "p", .5, -1.8, -.25, toe = -55 } })
key("A", 13.7, { LF = { "p", -.45, -1.5, .6, toe = -30 }, RF = { "p", .5, -1.65, -.4, toe = -50 } })
key("A", 14.15, { LF = { "p", -.45, -1.25, 1.1, toe = -20 }, RF = { "p", .4, -1.4, .75, toe = -30 } })

---------------------------------------------------------------- 14.2 - 15.2 breath. the sights slide off the man and onto the drum
local DRUM = { "w", -3.7, 1.7, -11 }
key("A", 14.45, { hip = { 8.75, .94, -28.35 }, rot = { 510, 378, 42 }, chest = { -22, 0, -18 }, gun = AIM(0, -14, .45), gaze = { "oh", 0, 0, 0 }, nod = { 0, 0, -10 } })
key("A", 14.62, { gaze = { "w", -3.7, 2, -11 }, gun = AIM(0, -14, .45) })
key("A", 14.8, { hip = { 8.75, .92, -28.35, stop = true }, rot = { 510, 382, 40 }, chest = { -24, 0, -20 }, gun = { "a", .45, .4, .82, 0, 0, -12, at = DRUM }, gaze = { "w", -3.7, 2, -11 }, nod = { 2, 0, -12 } })
key("A", 15.12, { gun = { "a", .45, .4, .82, 0, 0, -12, at = DRUM }, rot = { 510, 382, 40 }, chest = { -24, 0, -20 }, gaze = { "w", -3.7, 2, -11 } })

---------------------------------------------------------------- 15.2 - 18 the drums go. covers up, looks, gets to his feet
key("A", 15.3, { hip = { 8.85, .92, -28.5 }, rot = { 516, 382, 46 }, chest = { -40, 10, -4 }, gun = { "c", .5, -.1, .75, 20, 48, 0 }, nod = { -26, 14, 10, 0 } })
key("A", 15.12, { LH = HOLD() })
key("A", 15.32, { LH = { "c", -.1, 1.35, 1.0 } })
key("A", 15.65, { hip = { 8.95, .92, -28.6, stop = true }, rot = { 516, 384, 46 }, chest = { -44, 12, -4 }, nod = { -28, 14, 10, 0 }, LH = { "c", -.05, 1.4, 1.0 } })
key("A", 16.0, { rot = { 512, 366, 42 }, chest = { -26, 4, -10 }, nod = { 0, 0, -6, 1 }, gaze = { "oh", 0, 0, 0 }, LH = { "c", -.6, .5, 1.1 }, gun = { "c", .55, -.15, .8, 10, 30, 0 } })
key("A", 16.25, { hip = { 8.6, 1.02, -28.3 }, rot = { 508, 340, 36 }, chest = { -18, -4, -10 }, LH = { "w", 9.9, .3, -27.6 } })
key("A", 16.5, { hip = { 8.2, 1.18, -28.0 }, rot = { 510, 334, 8 }, chest = { -14, 4, 0 }, LH = { "w", 9.7, .5, -27.5 } })
key("A", 16.72, { LH = { "p", -.7, .05, .95 } }) -- pushes off his own knee
key("A", 16.95, { hip = { 7.9, 1.6, -27.6 }, rot = { 514, 340, 4 }, chest = { -12, -4, 0 }, LH = { "p", -.8, .1, .85 }, gun = { "c", .6, -.3, .75, -20, 24, 0 } })
key("A", 17.3, { hip = { 7.75, 1.86, -27.4 }, rot = { 516, 354, 0 }, chest = { -6, 0, 0 }, LH = HOLD(), gun = LOW() })
key("A", 17.8, { hip = { 7.7, 1.9, -27.35, stop = true }, rot = { 518, 358, 1 }, chest = { -4, -4, 0 }, gaze = { "oh", 0, 0, 0 }, nod = { -4, 0, 4 } })
key("A", 14.7, { LF = { "p", -.45, -1.0, 1.25, toe = -10 }, RF = { "p", .4, -1.25, 1.1, toe = -10 } })
key("A", 15.35, { LF = { "p", -.45, -.95, 1.2, toe = -20 }, RF = { "p", .45, -1.15, 1.0, toe = -30 } })
key("A", 15.95, { LF = { "p", -.45, -1.05, 1.2, toe = -20 }, RF = { "p", .4, -1.2, .85, toe = -40 } })
steps("A", "LF", { { 16.28, 18.2, 8.2, -26.85, 505 } })
key("A", 16.3, { RF = { "f", 8.35, -29.25, yaw = 512, toe = -62 } })
key("A", 16.72, { RF = { "f", 8.35, -29.25, yaw = 512, toe = -62 } })
steps("A", "RF", { { 17.02, 18.2, 7.05, -27.75, 530 } })

---------------------------------------------------------------- B, the lookout ----------------------------------------------------------------
-- waits behind his crates, leans out, commits
key("B", 0, { hip = { -9.4, 1.8, -28 }, rot = { 176, -3, 0 }, chest = { -6, 10, 0 }, gun = LOW(), gaze = { "w", -9, 2, -10 }, nod = { 0, 0, 0 }, LH = HOLD() })
key("B", 1.0, { hip = { -9.3, 1.76, -28 }, rot = { 170, -5, -3 }, chest = { -8, 4, -4 }, gaze = { "oh", 0, 0, 0 } })
key("B", 1.35, { hip = { -8.9, 1.68, -27.9 }, rot = { 160, -8, -6 }, chest = { -8, 0, 4 }, gun = { "c", .55, -.05, .85, -14, 22, 0 } })
key("B", 1.72, { hip = { -6.7, 1.62, -27.4 }, rot = { 156, -8, 3 }, chest = { -8, 6, 0 }, gun = AIM(4), LH = HOLD() })
key("B", 1.98, { hip = { -6.0, 1.58, -27.1, stop = true }, rot = { 157, -10, 0 }, chest = { -6, 6, 0 }, gun = AIM() })
key("B", 2.6, { hip = { -5.8, 1.62, -26.8 }, rot = { 158, -9, 0 }, chest = { -6, 6, 0 } })
key("B", 3.6, { hip = { -5.4, 1.66, -24.6 }, rot = { 156, -8, 0 }, chest = { -7, 8, 0 } })
key("B", 4.6, { hip = { -4.9, 1.6, -22.8 }, rot = { 158, -8, 0 }, chest = { -6, 6, 0 }, gun = AIM() })
-- answered from the slide: ducks off the line, comes back angrier
key("B", 4.86, { hip = { -4.1, 1.2, -22.7 }, rot = { 170, -24, 10 }, chest = { -26, 4, 6 }, gun = { "c", .5, .1, .75, 20, 34, 0 }, nod = { -20, 0, 10 } })
key("B", 5.15, { hip = { -3.4, 1.34, -22.3 }, rot = { 166, -16, 2 }, chest = { -14, 6, 0 }, nod = { 0, 0, 0 }, gun = { "c", .6, .25, .82, 2, 12, 0 } })
key("B", 5.5, { hip = { -3.0, 1.6, -21 }, rot = { 158, -9, 0 }, chest = { -7, 6, 0 }, gun = { "a", .62, .4, .82, 0, 0, 0, at = { "w", 0, 2.4, 1.4 } }, gaze = { "w", 0, 2.6, 2 } })
key("B", 6.4, { hip = { -1.9, 1.62, -17 }, rot = { 157, -8, 0 }, chest = { -7, 7, 0 } })
key("B", 7.2, { hip = { -1.1, 1.64, -13.9 }, rot = { 156, -8, 0 }, chest = { -6, 6, 0 }, gun = { "a", .62, .4, .82, 0, 0, 0, at = { "w", 0, 2.6, 1.4 } }, gaze = { "w", 0, 2.8, 2 } })
key("B", 7.62, { hip = { -.95, 1.62, -13.5 }, rot = { 162, -4, 0 }, chest = { 0, 4, 0 }, gaze = { "oh", 0, 0, 0 }, gun = AIM(0, 0) })
key("B", 7.84, { hip = { -.95, 1.5, -13.9 }, rot = { 164, 8, 0 }, chest = { 4, 2, 0 }, nod = { 4, 0, 0 } }) -- did not expect him from above
key("B", 8.3, { hip = { -.85, 1.56, -14.5 }, rot = { 160, -4, 0 }, chest = { -4, 4, 0 }, gun = AIM(0, 0), nod = { 0, 0, 0 } })
steps("B", "LF", { { -.2, 1.24, -8.85, -27.5, 172 } })
steps("B", "RF", { { -.2, 1.5, -9.95, -28.4, 150 } })
gait("B", 1.4, 1.9, { step = .25, first = "LF", width = .5 })
gait("B", 2.62, 4.55, { step = .39, first = "LF", width = .5 })
gait("B", 4.76, 7.3, { step = .37, first = "RF", width = .5 })
gait("B", 7.72, 8.2, { step = .24, first = "RF", width = .5 })
-- barrel slapped away, stock in the jaw: the head goes, the body has to follow, all the way round
key("B", 8.54, { gun = AIM(0, 0), LH = HOLD(), chest = { -4, 4, 0 } })
key("B", 8.62, { hip = { -.75, 1.6, -14.75 }, rot = { 172, 4, 4 }, chest = { 4, 26, 6 }, gun = { "c", .75, .45, .95, 34, 58, 10 }, LH = { "g", -.3, -.2, .8 } })
key("B", 8.8, { LH = { "c", -1.35, .55, .8 }, gun = { "c", .8, .4, .85, 40, 62, 10 } })
key("B", 8.94, { hip = { -.75, 1.7, -14.85 }, rot = { 170, 6, 2 }, chest = { 6, 24, 0 }, nod = { 0, 0, 0, 1 }, LH = { "c", -1.3, .35, .9 } })
key("B", 9.02, { rot = { 160, 8, -8 }, chest = { 8, 6, -8 }, nod = { 12, -46, -16, .1 } })
key("B", 9.2, { hip = { -.95, 1.55, -15.5 }, rot = { 88, -6, -10 }, chest = { -20, -10, -6 }, nod = { -14, -34, -8, 0 }, gun = { "c", .95, -.45, .6, -26, 12, 0 }, LH = { "c", -1.5, -.1, .55 } })
key("B", 9.38, { hip = { -1.05, 1.42, -16.2 }, rot = { -22, -14, -4 }, chest = { -26, 22, 0 }, nod = { -10, 0, 0, 0 }, gun = { "c", .75, -.1, .85, 4, 50, 0 }, LH = { "c", -.9, -.3, .9 } })
key("B", 9.52, { hip = { -.95, 1.52, -16.15 }, rot = { -118, -10, 0 }, chest = { -12, 30, 0 }, nod = { 0, -34, 0, .4 }, gun = { "c", .8, .35, 1.1, 2, 34, 60 }, LH = { "c", -1.4, .2, .5 } })
key("B", 9.66, { hip = { -.75, 1.62, -15.95 }, rot = { -186, -10, 0 }, chest = { -8, -8, 0 }, nod = { 0, 0, 0, 1 }, gun = { "c", 1.15, .5, 1.15, 0, -30, 80 }, LH = { "c", -1.6, .1, -.2 } })
key("B", 9.82, { hip = { -.6, 1.56, -15.85 }, rot = { -216, -12, 4 }, chest = { -12, -28, 4 }, gun = { "c", 1.35, .1, .7, -14, -70, 50 }, LH = { "c", -1.4, -.2, .5 } })
steps("B", "LF", { { 8.4, 8.98, -.25, -13.9, 168 }, { 9.14, 9.34, -1.75, -15.8, 20 }, { 9.5, 9.98, -.3, -15.3, -176 } })
steps("B", "RF", { { 8.66, 9.16, -1.35, -15.6, 130 }, { 9.32, 9.62, -1.35, -16.9, -100}, { 9.78, 9.98, -1.1, -15.0, -214 } })
-- folded over a shoulder and driven back, heels dragging, until he digs in
key("B", 9.98, { hip = { -.45, 1.62, -16.0 }, rot = { -196, -8, 0 }, chest = { -20, -10, 0 }, gun = { "c", 1.2, .2, .7, -8, -30, 20 } })
key("B", 10.08, { hip = { -.4, 1.82, -16.5 }, rot = { -186, -14, 0 }, chest = { -56, 0, 0 }, nod = { -10, 0, 0, 0 }, gun = { "c", 1.15, .5, 1.0, -6, 10, 0 }, LH = { "c", -1.2, .6, 1.2 } })
key("B", 10.32, { hip = { -.35, 1.7, -18.7 }, rot = { -182, -10, 0 }, chest = { -44, 0, 0 }, nod = { -4, 0, 0, .3 }, LH = { "oc", -.8, .2, -.75 } })
key("B", 10.5, { hip = { -.3, 1.5, -18.95 }, rot = { -180, -20, 0 }, chest = { -20, 4, 0 }, nod = { 0, 0, 0, .8 }, gun = { "c", 1.1, -.4, .5, 0, -50, 0 }, LH = { "c", -.7, .1, 1.35 } })
key("B", 10.66, { LH = { "G", 0, .4, 1.6 } })
key("B", 11.58, { LH = { "G", 0, .4, 1.6 } })
hit("B", 10.0, { head = V(-22, 0, 0) })
key("B", 10.1, { LF = { "p", -.4, -1.7, .75, toe = 10 }, RF = { "p", .4, -1.65, .9, toe = 10 } })
key("B", 10.28, { LF = { "p", -.4, -1.6, 1.0, toe = 20 }, RF = { "p", .45, -1.6, .85, toe = 20 } })
steps("B", "LF", { { 10.42, 10.76, .35, -18.6, -190 } })
steps("B", "RF", { { 10.36, 10.86, -.95, -19.5, -200 } })
shuffle("B", "LF", -.6, { { 10.9, 11.1, 50, 1.15 }, { 11.22, 11.4, 120, 1.15 }, { 11.54, 12.22, 178, 1.15 } })
shuffle("B", "RF", .6, { { 11.0, 11.2, 72, 1.8 }, { 11.34, 11.58, 150, 1.75 } })
-- rips the grip down and puts a boot in his stomach
key("B", 11.72, { hip = { -.35, 1.84, -15.9 }, rot = { 0, 14, 4 }, chest = { -20, 16, 0 }, LH = { "G", 0, .3, 1.6 }, RF = { "p", .4, -.7, 1.15, toe = 0 }, gun = { "c", 1.3, -.3, .1, 10, -80, 0 }, nod = { 0, 0, 0, 1 } })
key("B", 11.84, { hip = { -.3, 1.92, -16.2 }, rot = { 14, 34, 8 }, chest = { -18, 10, 0 }, gun = { "c", 1.4, .1, -.1, 20, -110, 0 }, RF = { "oc", 0, -.95, .75, toe = 50 }, LH = { "c", -1.4, .2, .3 }, snap = true })
key("B", 11.93, { hip = { -.3, 1.92, -16.35 }, rot = { 16, 34, 8 }, chest = { -18, 10, 0 }, RF = { "p", .35, -1.0, 1.42, toe = 50 }, LH = { "c", -1.5, .1, .1 } })
key("B", 12.08, { RF = { "p", .4, -1.25, 1.25, toe = 0 }, hip = { -.25, 1.8, -16.9 }, rot = { 6, 2, 2 }, chest = { -16, 0, 0 } })
steps("B", "RF", { { 12.24, 12.56, .35, -18.2, -10 }, { 12.76, 13.42, .2, -15.7, -40 } })
steps("B", "LF", { { 12.4, 13.52, -.95, -17.4, 4 } })
key("B", 12.3, { hip = { -.2, 1.48, -17.3 }, rot = { -4, -16, -3 }, chest = { -14, -4, 0 }, gun = { "c", .8, -.2, .7, -20, 0, 0 }, LH = { "c", -1.2, -.2, .8 } })
key("B", 12.52, { hip = { -.25, 1.62, -16.7 }, rot = { -18, -8, 0 }, chest = { -8, 4, 0 }, gun = { "c", .62, .15, .85, -6, 14, 0 }, LH = HOLD() })
key("B", 12.68, { hip = { -.3, 1.62, -16.6 }, rot = { -22, -9, 0 }, chest = { -6, 6, 0 }, gun = AIM() })
key("B", 13.28, { hip = { -.3, 1.62, -16.5 }, rot = { -26, -8, 0 }, chest = { -6, 4, 0 }, gun = AIM(), LH = HOLD() })
-- hit high, then low: he backs into the drums and catches himself on one
key("B", 13.42, { hip = { -.35, 1.6, -16.1 }, rot = { -4, 6, 4 }, chest = { 6, 34, 8 }, gun = { "c", .9, .2, .85, 10, 20, 0 }, LH = { "c", -1.5, .35, .2 }, nod = { 12, 14, 8, .2 } })
key("B", 13.64, { hip = { -.55, 1.34, -14.9 }, rot = { 4, -8, 10 }, chest = { -26, 20, 4 }, gun = { "c", 1.05, -.45, .5, -34, -4, 0 }, LH = { "c", -1.0, -.6, .7 }, nod = { -14, 0, 0, .2 } })
key("B", 13.9, { hip = { -.95, 1.46, -13.4 }, rot = { -6, -10, 10 }, chest = { -22, 8, 8 }, LH = { "c", -1.7, .1, .1 }, nod = { -16, 6, 0, .3 } })
key("B", 14.14, { hip = { -1.35, 1.28, -12.5 }, rot = { -16, -10, 14 }, chest = { -26, 2, 6 }, LH = { "w", -3.0, 3.2, -11.7 }, gun = { "c", 1.05, -.5, .55, -30, 0, 0 } })
key("B", 14.42, { hip = { -1.3, 1.36, -12.55, stop = true }, rot = { -22, -10, 10 }, chest = { -26, 0, 4 }, nod = { -22, 4, 6, .3 }, gun = { "c", 1.0, -.5, .55, -28, 0, 0 } })
key("B", 14.72, { rot = { -30, -8, 8 }, chest = { -12, -2, 2 }, nod = { 0, 0, 5, 1 }, gun = { "c", .95, -.1, .8, -10, 0, 0 } })
key("B", 15.14, { hip = { -1.25, 1.46, -12.6 }, rot = { -34, -6, 6 }, chest = { -6, -6, 0 }, gun = { "a", .85, .35, 1.15, -3, 0, 12 }, LH = { "w", -3.0, 3.2, -11.7 }, nod = { 0, 0, 5, 1 } })
hit("B", 13.38, { chest = V(6, 16, 0), head = V(8, 10, 0), gun = V(0, .15, .2) })
hit("B", 13.58, { chest = V(-14, -6, 0), head = V(-12, 0, 0) })
hit("B", 14.13, { chest = V(-8, 0, 6), head = V(-10, 0, 6) })
steps("B", "RF", { { 13.56, 13.78, .3, -14.0, -20 }, { 13.94, 15.18, -.35, -11.9, -44 } })
steps("B", "LF", { { 13.68, 13.96, -1.55, -14.3, 14 }, { 14.1, 15.2, -1.9, -13.4, 0 } })
-- the blast takes him from behind
key("B", 15.18, { hip = { -1.2, 1.5, -12.65 }, rot = { -34, -6, 6 }, chest = { -4, -4, 0 } })
key("B", 15.3, { hip = { -.1, 2.7, -13.9, air = false }, rot = { -30, -26, 0 }, chest = { 24, 0, 0 }, nod = { 24, 0, 0, 0 }, gun = { "c", 1.3, .3, .3, 10, -30, 0 }, LH = { "c", -1.6, .4, -.3 }, LF = { "p", -.55, -1.5, -.75, toe = -50 }, RF = { "p", .5, -1.35, -1.0, toe = -50 } })
key("B", 15.55, { hip = { 2.0, 4.7, -16.0 }, rot = { -20, -112, 14 }, chest = { 10, 10, 0 }, nod = { 10, 0, 0, 0 }, gun = { "c", 1.2, .7, .7, 30, -10, 0 }, LH = { "c", -1.45, .75, .5 }, LF = { "p", -.6, -1.55, -.2, toe = -40 }, RF = { "p", .55, -1.2, .5, toe = -40 } })
key("B", 15.74, { hip = { 3.7, 3.0, -17.7 }, rot = { -12, -196, 10 }, chest = { -30, 8, 0 }, nod = { -30, 0, 0, 0 } })
key("B", 15.86, { hip = { 4.6, .8, -18.7 }, rot = { -6, -262, 6 }, chest = { -26, 6, 0 }, nod = { -30, 0, 0, 0 }, gun = { "c", 1.35, .2, .6, 20, 0, 0 }, LH = { "c", -1.7, .1, .5 }, LF = { "p", -.6, -1.4, .9, toe = -30 }, RF = { "p", .6, -1.1, 1.1, toe = -30 } })
key("B", 15.98, { hip = { 5.3, 1.02, -19.4 }, rot = { 2, -274, 10 }, chest = { -10, 4, 0 }, LF = { "p", -.6, -1.65, .5, toe = -30 }, RF = { "p", .6, -1.4, .7, toe = -30 } })
key("B", 16.16, { hip = { 6.0, .52, -20.1 }, rot = { 8, -271, 4 }, chest = { -2, 4, 0 }, gun = { "c", 1.4, -.1, .5, 40, 10, 0 }, LH = { "c", -1.9, .1, .6, pole = V(0, -1, -.8) }, nod = { -14, 14, 0, 0 }, LF = { "p", -.7, -1.7, .1, toe = -30 }, RF = { "p", .55, -1.35, .75, toe = -30 } })
key("B", 16.5, { hip = { 6.4, .62, -20.5, stop = true }, rot = { 10, -270, 2 }, chest = { 0, 2, 0 }, gun = { "c", 1.55, 0, .75, 60, 0, 0 }, LH = { "c", -1.95, .1, .45, pole = V(0, -1, -.8) }, nod = { -14, 26, 0, 0 }, LF = { "p", -.75, -1.75, -.15, toe = -40 }, RF = { "p", .55, -1.5, .4, toe = -40 } })
hit("B", 15.87, { chest = V(-14, 0, 0), head = V(-18, 0, 0), gun = V(0, .2, .2) })

---------------------------------------------------------------- shots. kind tells the Director where the round goes
local cues = {}
local function burst(hero, t, count, gap, kind)
	for i = 1, count do
		local at = t + (i - 1) * gap
		table.insert(cues, { hero = hero, time = at, kind = kind, index = i })
		local s = if i % 2 == 0 then 1 else -1
		local k = if kind == "fuel" then 1.7 else 1
		hit(if hero then "A" else "B", at, { gun = V(0, .02, .1 * k), tilt = V(1.5 * k, .4 * s, -.6 * s), chest = V(1.1 * k, -.6, 0), head = V(-.7, 0, .5 * s) })
	end
end
burst(false, 2.02, 4, .1, "chase")
burst(false, 2.78, 6, .11, "chase")
burst(false, 3.62, 7, .11, "chase")
burst(true, 4.68, 5, .1, "reply")
burst(false, 5.72, 4, .11, "crate")
burst(false, 6.46, 5, .11, "crate")
burst(false, 7.76, 5, .1, "chase")
burst(false, 8.44, 6, .08, "wild")
burst(true, 11.04, 4, .07, "wild")
burst(false, 12.74, 6, .09, "chase")
burst(true, 13.2, 6, .09, "body")
burst(false, 13.4, 2, .1, "wild")
burst(true, 14.96, 1, 0, "fuel")
M.cues = cues
M.BOOM = 15.2
M.MAG = { out = 5.98, drop = 6.1, fresh = 6.24, home = 6.47 }
M.DRUMS = { V(-3.7, 0, -11), V(-6.1, 0, -10.6), V(-4.9, 0, -8.5) }
M.CRATES = { { 0, 0, 1.4, 0, .7 }, { -2.85, 0, 1.4, 4, .7 }, { 2.85, 0, 1.4, -3, .7 }, { -11.4, 0, -24.4, 0, 1 }, { -15.6, 0, -24.4, 6, 1 }, { -13.2, 4, -24.4, 14, 1 } }

---------------------------------------------------------------- film time. {from, to, speed}: action seconds and how fast they play
local START = .3
local RAMPS = { { 7.62, 7.84, .5 }, { 8.92, 9.0, .35 }, { 9.54, 9.7, .55 }, { 11.84, 11.92, .4 }, { 13.2, 13.56, .52 }, { 15.0, 15.18, .34 }, { 15.26, 15.56, .7 } }
local film = { [0] = START }
do
	local a, step = START, 1 / 240
	for i = 1, M.END * 240 do
		local speed = 1
		for _, r in RAMPS do
			local w = math.clamp((a - r[1] + .06) / .06, 0, 1) * math.clamp((r[2] + .1 - a) / .1, 0, 1)
			speed = math.min(speed, 1 + (r[3] - 1) * w * w * (3 - 2 * w))
		end
		a += step * speed
		film[i] = a
	end
end
function M.clock(t)
	local f = math.clamp(t * 240, 0, #film - .001)
	local i = math.floor(f)
	return math.min(film[i] + (film[i + 1] - film[i]) * (f - i), M.LENGTH - .02)
end
function M.filmTime(a) -- the other way round
	local lo, hi = 0, #film
	while hi - lo > 1 do
		local m = (lo + hi) // 2
		if film[m] <= a then lo = m else hi = m end
	end
	return lo / 240
end

---------------------------------------------------------------- playback
function M.steady(who, t) -- where a fighter is without the bounce of the steps, for the camera
	local p = V()
	for i = -4, 4 do p += E.pose(who, math.max(0, t + i * .035)).Position end
	return p / 9
end
E.effort.A = function(t) return if t < 2 then .1 elseif t < 5.7 then .5 else 1 end
E.effort.B = function(t) return if t < 2 then .2 elseif t < 9 then .4 elseif t < 15.2 then 1 else .15 end
E.bake(M.LENGTH)
local function root(who) return function(t) return E.pose(who, t).Position end end
M.lead, M.sentry = root("A"), root("B")
function M.performer(m, gun, hero, origin)
	local who = if hero then "A" else "B"
	local joints = {}
	for _, j in m:GetDescendants() do
		if j:IsA("AnimationConstraint") and j.Attachment1 then
			j.IsKinematic = true
			joints[j.Attachment1.Parent.Name] = j
		end
	end
	local held, link
	if hero then
		held = gun.Mag:Clone()
		held:ClearAllChildren()
		held.Name, held.Transparency, held.Parent = "HandMagazine", 1, gun
		link = Instance.new("Weld")
		link.Part0, link.Part1, link.C0, link.Parent = m.LeftHand, held, CF(.1, -.45, -.1) * CFrame.Angles(rad(100), 0, 0), held
	end
	return function(t)
		local base, pose = E.pose(who, t)
		m.HumanoidRootPart.CFrame = base + origin
		for part, j in joints do j.Transform = pose[part] or CFrame.identity end
		if hero then
			local g = M.MAG
			gun.Mag.LocalTransparencyModifier = if t > g.out and t < g.home then 1 else 0
			held.Transparency = if (t > g.out and t < g.drop) or (t > g.fresh and t < g.home) then 0 else 1
		end
	end
end
M.engine = E
return M
]====])
put(moves, "Engine", "ModuleScript", [====[
-- TrailerFloor motion engine: two block R15s on one clock. Units are seconds and studs, y = 0 is the floor.
-- Body parts are keyed on their own tracks and pass THROUGH the keys (cubic, matched speed), so nothing stops
-- on a pose unless a key says so. Feet are locked to the floor, hands follow the rifles, and weight (lag of
-- chest, head and gun behind the hips, recoil, being hit) is simulated on top.
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local rad, deg, sin, cos, pi, clamp = math.rad, math.deg, math.sin, math.cos, math.pi, math.clamp
local ZERO, ID = Vector3.zero, CFrame.identity
local KNEE, SHIN, ANKLE = .8217, .9261, .252 -- block R15 bones; hips stand 2 studs up
local UPPER, FORE, PALM = .7284, .7595, .275
local HANDGRIP = CF(0, -.15, 0) * A(-pi / 2, 0, 0) -- RightGripAttachment
local FPS = 60

local E = {}
local function euler(yaw, pitch, roll) return A(0, rad(yaw or 0), 0) * A(rad(pitch or 0), 0, 0) * A(0, 0, rad(roll or 0)) end
E.euler = euler

---------------------------------------------------------------- tracks
local TRACKS = { "hip", "rot", "chest", "nod", "gaze", "gun", "LH", "LF", "RF" }
local K, gaits, hits = {}, { A = {}, B = {} }, {}
for _, who in { "A", "B" } do K[who] = {} for _, n in TRACKS do K[who][n] = {} end end
E.keys, E.hits = K, hits
-- One pose. flags in a value or in the pose: stop = come to rest here, snap = accelerate into it (a hit),
-- air = free fall from this key to the next one (hip only).
function E.key(who, t, p)
	for name, v in p do
		if type(v) ~= "table" then continue end
		v.t = t
		v.stop, v.snap = v.stop or p.stop, v.snap or p.snap
		table.insert(K[who][name], v)
	end
end
-- limit a slope so that a track never swings past a key
local function slope(d0, d1, h0, h1)
	if d0 * d1 <= 0 then return 0 end
	local m = (h1 * d0 + h0 * d1) / (h0 + h1)
	local lim = 2.6 * math.min(math.abs(d0), math.abs(d1))
	return clamp(m, -lim, lim)
end
local function herm(p, q, m, n, h, u)
	local u2, u3 = u * u, u * u * u
	return p * (2 * u3 - 3 * u2 + 1) + q * (3 * u2 - 2 * u3) + m * (h * (u3 - 2 * u2 + u)) + n * (h * (u3 - u2))
end
local function find(keys, t)
	local lo, hi = 1, #keys
	if t <= keys[1].t then return 0 end
	if t >= keys[hi].t then return hi end
	while hi - lo > 1 do
		local m = (lo + hi) // 2
		if keys[m].t <= t then lo = m else hi = m end
	end
	return lo
end
local GRAVITY = 52
local function prepare(keys, n)
	table.sort(keys, function(a, b) return a.t < b.t end)
	for i, k in keys do
		k.i, k.o = {}, {}
		for c = 1, n do
			k[c] = k[c] or 0
		end
	end
	for i, k in keys do
		local a, b = keys[i - 1], keys[i + 1]
		for c = 1, n do
			local d0 = a and (k[c] - a[c]) / (k.t - a.t) or 0
			local d1 = b and (b[c] - k[c]) / (b.t - k.t) or 0
			local m = if a and b then slope(d0, d1, k.t - a.t, b.t - k.t) else 0
			if k.stop then m = 0 end
			k.i[c], k.o[c] = m, m
			if k.snap then k.i[c], k.o[c] = 2.1 * d0, .25 * d1 end
		end
	end
	for i, k in keys do
		local b = keys[i + 1]
		if k.air and b then
			local h = b.t - k.t
			local d = (b[2] - k[2]) / h
			k.o[2], b.i[2] = d + GRAVITY * h / 2, d - GRAVITY * h / 2
		end
	end
end
local function sample(keys, t, n)
	local r = table.create(n, 0)
	if #keys == 0 then return r end
	local i = find(keys, t)
	if i == 0 or i == #keys then
		local k = keys[math.max(i, 1)]
		for c = 1, n do r[c] = k[c] end
		return r
	end
	local a, b = keys[i], keys[i + 1]
	local h = b.t - a.t
	local u = (t - a.t) / h
	for c = 1, n do r[c] = herm(a[c], b[c], a.o[c], b.i[c], h, u) end
	return r
end

-- limb and gun tracks: every key lives in its own space, so evaluate the neighbours where they are right now
local function vslope(p0, p1, p2, h0, h1)
	local d0, d1 = (p1 - p0) / h0, (p2 - p1) / h1
	return V(slope(d0.X, d1.X, h0, h1), slope(d0.Y, d1.Y, h0, h1), slope(d0.Z, d1.Z, h0, h1))
end
local function spatial(keys, t, place)
	local i = find(keys, t)
	if i == 0 or i == #keys then
		local k = keys[math.max(i, 1)]
		return place(k), k, k, 0
	end
	local a, b = keys[i], keys[i + 1]
	local h = b.t - a.t
	local u = (t - a.t) / h
	local p, q = place(a), place(b)
	local m, n = ZERO, ZERO
	if keys[i - 1] and not a.stop then
		if a.snap then m = (q - p) / h * .25 else m = vslope(place(keys[i - 1]), p, q, a.t - keys[i - 1].t, h) end
	end
	if b.snap then n = (q - p) / h * 2.1
	elseif keys[i + 2] and not b.stop then n = vslope(p, q, place(keys[i + 2]), h, keys[i + 2].t - b.t) end
	local s = if b.snap then u * u * (1.1 - .1 * u) else u * u * (3 - 2 * u)
	return herm(p, q, m, n, h, u), a, b, s
end
local function log(cf)
	local axis, angle = cf:ToAxisAngle()
	return axis * angle
end
local function exp(v)
	return if v.Magnitude < 1e-6 then ID else CFrame.fromAxisAngle(v.Unit, v.Magnitude)
end
local function spin(keys, t, place) -- same idea for the gun's rotation, in the tangent space of the earlier key
	local i = find(keys, t)
	if i == 0 or i == #keys then return place(keys[math.max(i, 1)]).Rotation end
	local a, b = keys[i], keys[i + 1]
	local h = b.t - a.t
	local base = place(a).Rotation
	local inv = base:Inverse()
	local q = log(inv * place(b).Rotation)
	local m, n = ZERO, ZERO
	if keys[i - 1] and not a.stop then
		if a.snap then m = q / h * .25 else m = vslope(log(inv * place(keys[i - 1]).Rotation), ZERO, q, a.t - keys[i - 1].t, h) end
	end
	if b.snap then n = q / h * 2.1
	elseif keys[i + 2] and not b.stop then n = vslope(ZERO, q, log(inv * place(keys[i + 2]).Rotation), h, keys[i + 2].t - b.t) end
	return base * exp(herm(ZERO, q, m, n, h, (t - a.t) / h))
end

---------------------------------------------------------------- feet
local function hipAt(who, t)
	local h = sample(K[who].hip, t, 3)
	return V(h[1], h[2], h[3])
end
local SIDE = { LF = -1, RF = 1 }
local OTHER = { LF = "RF", RF = "LF", A = "B", B = "A" }
-- planted foot: heel first, flat, then peel off over the toe
local function plant(who, foot, t0, t1, x, z, yaw, heel, toe)
	local d = t1 - t0
	for _, k in { { t0, heel or 8 }, { t0 + math.min(.07, d * .25), 0 }, { t1 - math.min(.12, d * .4), 0 }, { t1, toe or -28 } } do
		table.insert(K[who][foot], { "f", x, z, yaw = yaw, toe = k[2], t = k[1] })
	end
end
-- hand-placed footwork: {t0, t1, x, z, yaw, drag = true}. The swings between the plants are added here.
function E.steps(who, foot, list)
	for i, p in list do
		plant(who, foot, p[1], p[2], p[3], p[4], p[5], p.heel, if p.drag then 0 else p.toe)
		local q = list[i + 1]
		if q and q[1] - p[2] > .04 and not p.free then
			local a, b = V(p[3], 0, p[4]), V(q[3], 0, q[4])
			local lift = if p.drag then .02 else .22 + .1 * (b - a).Magnitude
			local m = a:Lerp(b, .5)
			table.insert(K[who][foot], { "w", m.X, ANKLE + lift, m.Z, yaw = (p[5] + q[5]) / 2, toe = if p.drag then 0 else -14, t = (p[2] + q[1]) / 2 })
		end
	end
end
-- walking and running: feet land where the hips will be, timed by the cadence, whichever way the body faces
function E.gait(who, t0, t1, o) table.insert(gaits[who], { t0 = t0, t1 = t1, step = o.step, run = o.run or 0, first = o.first or "RF", width = o.width or .42, amp = o.amp or 1 }) end
local function buildGait(who, g)
	local n = math.max(1, math.round((g.t1 - g.t0) / g.step))
	local step = (g.t1 - g.t0) / n
	g.step = step
	local contact = step * (if g.run > .5 then .66 else 1.22)
	local foot, last = g.first, {}
	for i = 0, n do
		local land = g.t0 + i * step
		local lift = land + contact
		local mid = land + contact * .5
		local p = hipAt(who, mid)
		local yaw = sample(K[who].rot, mid, 3)[1]
		local side = SIDE[foot]
		local at = p + A(0, rad(yaw), 0) * V(side * g.width, 0, 0)
		if last[foot] then
			local from = last[foot]
			local d = land - from.t
			if g.run > .5 then
				for _, k in { { .3, 1.12, -.95, -58 }, { .62, 1.12, .5, -30 }, { .87, .62, 1.05, -8 } } do
					table.insert(K[who][foot], { "h", side * .3, k[2], k[3], toe = k[4], t = from.t + d * k[1] })
				end
			else
				local a, b = from.p, V(at.X, 0, at.Z)
				local reach = clamp((b - a).Magnitude * .1, .08, .4)
				for _, k in { { .36, .3, .3 + reach, -32 }, { .74, .76, .16 + reach * .5, 6 } } do
					local m = a:Lerp(b, k[2])
					table.insert(K[who][foot], { "w", m.X, ANKLE + k[3], m.Z, yaw = yaw, toe = k[4], t = from.t + d * k[1] })
				end
			end
		end
		plant(who, foot, land, lift, at.X, at.Z, yaw + side * -7, if g.run > .5 then 4 else 13, if g.run > .5 then -42 else -30)
		last[foot] = { t = lift, p = V(at.X, 0, at.Z) }
		foot = OTHER[foot]
	end
end
-- hips and shoulders answer the legs: down on the landing, up in the push, shoulders against the hips
local function sway(who, t)
	local y, yaw, roll, w = 0, 0, 0, 0
	for _, g in gaits[who] do
		local f = clamp((t - g.t0 + .1) / .22, 0, 1) * clamp((g.t1 + .12 - t) / .22, 0, 1) * g.amp
		if f > 0 then
			local phase = (t - g.t0) / g.step -- whole numbers are landings
			local s = SIDE[g.first]
			y -= f * (.045 + .1 * g.run) * cos(2 * pi * (phase - .28))
			local c = cos(pi * phase) * s -- +1 while the right leg is the front one
			yaw += f * c * (5 + 8 * g.run)
			roll += f * sin(pi * phase) * s * (1.6 + 1.8 * g.run)
			w = math.max(w, f)
		end
	end
	return y, yaw, roll, w
end

---------------------------------------------------------------- bones
local function frame(y, x)
	x = (x - y * x:Dot(y)).Unit
	return CFrame.fromMatrix(ZERO, x, y, x:Cross(y))
end
local function limb(from, to, a, b, sign, pole)
	local d = to - from
	local len = math.max(d.Magnitude, .001)
	local flat = a.Y * a.Y + b.Y * b.Y
	local angle = math.acos(clamp((len * len - a.X * a.X - flat) / (2 * a.Y * b.Y), -.88, .9995))
	local over = len - math.sqrt(a.X * a.X + flat + 2 * a.Y * b.Y * .9995)
	d = d.Unit
	angle *= sign
	local v = a + A(angle, 0, 0) * b
	local hinge = if sign > 0 then pole:Cross(d) else d:Cross(pole)
	if hinge.Magnitude < 1e-3 then hinge = V(1, 0, 0) end
	local upper = frame(d, hinge.Unit) * frame(v.Unit, V(1, 0, 0)):Inverse()
	return upper, upper * A(angle, 0, 0), over
end

---------------------------------------------------------------- weight: damped springs on chest, head and gun
local function spring() return { p = ZERO, v = ZERO } end
local function pull(s, goal, w, z, dt)
	s.v += (w * w * (goal - s.p) - 2 * z * w * s.v) * dt
	s.p += s.v * dt
end
local function limit(v, m) return if v.Magnitude > m then v.Unit * m else v end
-- a blow or a kick of the rifle. chest/head = degrees {pitch, yaw, roll}, gun = studs {x, y, back}
function E.hit(who, t, v) table.insert(hits, { who = who, t = t, chest = v.chest, head = v.head, gun = v.gun, tilt = v.tilt }) end

local effort = { A = function() return .5 end, B = function() return .5 end }
E.effort = effort
local AIM = { "oc", 0, .1, 0 }
local HOLD = { "g", -.23, -.02, .89 }
local GAZE = { "oh", 0, 0, 0 }

function E.bake(length)
	for _, who in { "A", "B" } do
		local k = K[who]
		prepare(k.hip, 3) prepare(k.rot, 3) prepare(k.chest, 3)
		if #k.nod == 0 then k.nod[1] = { 0, 0, 0, 1, t = 0 } end
		for _, n in k.nod do n[4] = n[4] or 1 end
		prepare(k.nod, 4)
		for _, g in gaits[who] do buildGait(who, g) end
		if #k.LH == 0 then k.LH[1] = { "g", -.23, -.02, .89, t = 0 } end
		if #k.gaze == 0 then k.gaze[1] = { "oh", 0, 0, 0, t = 0 } end
		for _, n in { "gaze", "gun", "LH", "LF", "RF" } do table.sort(k[n], function(a, b) return a.t < b.t end) end
	end
	table.sort(hits, function(a, b) return a.t < b.t end)
	local soft = {}
	for _, who in { "A", "B" } do soft[who] = { chest = spring(), head = spring(), gun = spring(), tilt = spring(), look = V(0, 0, 0), next = 1 } end
	local frames, report = {}, { over = {} }
	local dt = 1 / FPS
	for f = 0, math.ceil(length * FPS) do
		local t = f / FPS
		local S = {}
		-- bodies
		for _, who in { "A", "B" } do
			local k, s = K[who], soft[who]
			local hip = hipAt(who, t)
			local acc = (hipAt(who, t + .035) - 2 * hip + hipAt(who, t - .035)) / (.035 * .035)
			local r = sample(k.rot, t, 3)
			local bob, syaw, sroll = sway(who, t)
			local push = euler(r[1]):Inverse() * acc
			local lag = limit(V(-push.Z * .05 - math.max(push.Y, 0) * .05, 0, push.X * .05), 11)
			for _ = 1, 2 do
				pull(s.chest, lag, 15, .5, dt / 2)
				pull(s.head, lag * .8, 19, .42, dt / 2)
				pull(s.gun, limit(-push * .0011, .13), 21, .45, dt / 2)
				pull(s.tilt, ZERO, 24, .55, dt / 2)
			end
			for _, h in hits do
				if h.who == who and h.t > t - dt and h.t <= t then
					if h.chest then s.chest.v += h.chest * 15 * 1.7 end
					if h.head then s.head.v += h.head * 19 * 1.6 end
					if h.gun then s.gun.v += h.gun * 21 * 1.6 end
					if h.tilt then s.tilt.v += h.tilt * 24 * 1.8 end
				end
			end
			local pelvis = CF(hip + V(0, bob, 0)) * euler(r[1] + syaw, r[2], r[3] + sroll)
			local c = sample(k.chest, t - .025, 3)
			local e = effort[who](t)
			local breath = sin(t * (3.6 + 3.4 * e)) * (.7 + 1.5 * e)
			local q = s.chest.p
			local chest = pelvis * CF(0, .4, 0) * euler(c[2] - syaw * 1.75 + q.Y, c[1] + breath + q.X, c[3] - sroll * 1.5 + q.Z) * CF(0, .8, 0)
			S[who] = { t = t, yaw = r[1], hip = hip, pelvis = pelvis, chest = chest, neck = chest * CF(0, .8, 0), e = e, breath = breath }
			S[who].head = S[who].neck * CF(0, .586, 0)
		end
		local function space(who, k)
			local me, op, n = S[who], S[OTHER[who]], k[1]
			if n == "c" then return me.chest elseif n == "p" then return me.pelvis
			elseif n == "h" then return CF(me.hip.X, 0, me.hip.Z) * A(0, rad(me.yaw), 0)
			elseif n == "g" then return me.gun or me.chest elseif n == "G" then return op.gun or op.chest
			elseif n == "oc" then return op.chest elseif n == "op" then return op.pelvis elseif n == "oh" then return op.head end
			return ID
		end
		local function point(who, k)
			if k[1] == "w" then return V(k[2], k[3], k[4]) end
			if k[1] == "f" then
				local p = rad(k.toe or 0)
				local edge = V(0, 0, if p < 0 then -.5 else .5)
				return V(k[2], 0, k[3]) + A(0, rad(k.yaw or 0), 0) * (edge + A(p, 0, 0) * (V(0, ANKLE, 0) - edge))
			end
			return space(who, k) * V(k[2], k[3], -k[4])
		end
		-- heads: eyes first, the neck eased behind them
		for _, who in { "A", "B" } do
			local me, s = S[who], soft[who]
			local n = sample(K[who].nod, t, 4)
			local target = spatial(K[who].gaze, t + .05, function(k) return point(who, k) end)
			local d = me.neck:PointToObjectSpace(target) - V(0, .5, 0)
			local yaw = deg(math.atan2(-d.X, -d.Z))
			local pitch = deg(math.atan2(d.Y, math.max(.5, V(d.X, 0, d.Z).Magnitude)))
			local w = n[4] * clamp((165 - math.abs(yaw)) / 50, 0, 1)
			local want = V(clamp(pitch, -42, 48) * w + n[1], clamp(yaw, -68, 68) * w + n[2], n[3])
			s.look = if f == 0 then want else s.look + (want - s.look) * (1 - math.exp(-17 * dt))
			local q = s.look + s.head.p
			me.head = me.neck * euler(q.Y, q.X - me.breath * .5, q.Z) * CF(0, .586, 0)
		end
		-- rifles and the hand that owns them
		for _, who in { "A", "B" } do
			local me, s = S[who], soft[who]
			local function hold(k)
				if k[1] == "a" then
					local from = me.chest * V(k[2], k[3], -k[4])
					local to = point(who, k.at or AIM) - V(0, .5, 0)
					return CFrame.lookAt(from, to) * euler(k[6], k[5], k[7])
				end
				local b = if k[1] == "w" then CF(k[2], k[3], k[4]) else space(who, k) * CF(k[2], k[3], -k[4])
				return b * euler(k[6], k[5], k[7])
			end
			local at = spatial(K[who].gun, t - .015, function(k) return hold(k).Position end)
			local turn = spin(K[who].gun, t - .015, hold)
			local g, q = s.gun.p, s.tilt.p
			local gun = CF(at + me.chest.Rotation * V(g.X, g.Y, 0) - turn.LookVector * g.Z) * turn * euler(q.Y, q.X, q.Z)
			-- a five stud rifle would stab the floor in every low pose: tip the muzzle up just enough
			local look, floorAt = gun.LookVector, (.2 - gun.Y) / 3.95
			if look.Y < floorAt and floorAt < .9 then
				local flat = V(look.X, 0, look.Z)
				if flat.Magnitude > .05 then
					local up = math.asin(clamp(floorAt, -.98, .98)) - math.asin(clamp(look.Y, -1, 1))
					gun = CF(gun.Position) * CFrame.fromAxisAngle(flat.Unit:Cross(V(0, 1, 0)), up) * gun.Rotation
				end
			end
			local hand = gun * HANDGRIP:Inverse()
			local shoulder = me.chest * V(1, .563, 0)
			local up, low, over = limb(shoulder, hand * V(0, .125, 0), V(.5, -UPPER, 0), V(0, -FORE, 0), 1, me.chest:VectorToWorldSpace(V(.8, -1, .3)))
			local elbow = shoulder + up * V(.5, -UPPER, 0)
			local wrist = elbow + low * V(0, -FORE, 0)
			me.RightUpperArm, me.RightLowerArm = CF(shoulder) * up * CF(.5, -.3943, 0), CF(elbow) * low * CF(0, -.2586, 0)
			me.RightHand = CF(wrist) * hand.Rotation * CF(0, -.125, 0)
			me.gun = me.RightHand * HANDGRIP
			if over > .12 then table.insert(report.over, string.format("%.2f %s.gun +%.2f", t, who, over)) end
		end
		-- the free hand and the legs
		for _, who in { "A", "B" } do
			local me, k = S[who], K[who]
			local place = function(key) return point(who, key) end
			local tip, a, b, u = spatial(k.LH, t, place)
			local rest = V(-.6, -1, .25)
			local pole = me.chest:VectorToWorldSpace((a.pole or rest):Lerp(b.pole or rest, u))
			local shoulder = me.chest * V(-1, .563, 0)
			local up, low, over = limb(shoulder, tip, V(-.5, -UPPER, 0), V(0, -FORE - PALM, 0), 1, pole)
			local elbow = shoulder + up * V(-.5, -UPPER, 0)
			me.LeftUpperArm, me.LeftLowerArm = CF(shoulder) * up * CF(-.5, -.3943, 0), CF(elbow) * low * CF(0, -.2586, 0)
			me.LeftHand = CF(elbow) * low * CF(0, -FORE - .125, 0)
			if over > .25 then table.insert(report.over, string.format("%.2f %s.LH +%.2f", t, who, over)) end
			for foot, side in SIDE do
				local ankle, p, q, w = spatial(k[foot], t, place)
				local function knee(key)
					if key.pole then return me.pelvis:VectorToWorldSpace(key.pole) end
					if key[1] == "f" or key[1] == "w" then return A(0, rad((key.yaw or me.yaw) * .5 + me.yaw * .5), 0) * V(side * .16, .3, -1) end
					return me.pelvis:VectorToWorldSpace(V(side * .14, .25, -1))
				end
				local bend = knee(p):Lerp(knee(q), w)
				local hip = me.pelvis * V(side * .5, 0, 0)
				local lift = 0
				local thigh, shin, far = limb(hip, ankle, V(0, -KNEE, 0), V(0, -SHIN, 0), -1, bend)
				for _ = 1, 3 do -- the square shin rolls up on its edge instead of sinking into the floor
					local need = .05 * math.abs(shin.YVector.Y) + .42 * (math.abs(shin.ZVector.Y) + math.abs(shin.XVector.Y))
					if ankle.Y >= need then break end
					lift = need - ankle.Y
					ankle = V(ankle.X, need, ankle.Z)
					thigh, shin, far = limb(hip, ankle, V(0, -KNEE, 0), V(0, -SHIN, 0), -1, bend)
				end
				if far > .15 then table.insert(report.over, string.format("%.2f %s.%s +%.2f", t, who, foot, far)) end
				local kneeAt = hip + thigh * V(0, -KNEE, 0)
				local function sole(key)
					if key[1] == "f" or key[1] == "w" then return A(0, rad(key.yaw or me.yaw), 0) * A(rad((key.toe or 0) - 55 * lift), 0, 0) end
					return shin * A(rad(key.toe or -18), 0, 0)
				end
				local n = if side < 0 then "Left" else "Right"
				me[n .. "UpperLeg"], me[n .. "LowerLeg"] = CF(hip) * thigh * CF(0, -.4208, 0), CF(kneeAt) * shin * CF(0, -.379, 0)
				me[n .. "Foot"] = CF(kneeAt + shin * V(0, -SHIN, 0)) * sole(p):Lerp(sole(q), w) * CF(0, -.1019, 0)
			end
			me.LowerTorso, me.UpperTorso, me.Head = me.pelvis * CF(0, .2, 0), me.chest, me.head
		end
		frames[f] = S
	end
	E.frames, E.report = frames, report
	return frames
end

E.PARENT = {
	UpperTorso = "LowerTorso", Head = "UpperTorso", LeftUpperArm = "UpperTorso", LeftLowerArm = "LeftUpperArm", LeftHand = "LeftLowerArm",
	RightUpperArm = "UpperTorso", RightLowerArm = "RightUpperArm", RightHand = "RightLowerArm", LeftUpperLeg = "LowerTorso", LeftLowerLeg = "LeftUpperLeg",
	LeftFoot = "LeftLowerLeg", RightUpperLeg = "LowerTorso", RightLowerLeg = "RightUpperLeg", RightFoot = "RightLowerLeg",
}
-- root and joint rotations for one fighter at any time, blended between baked frames
function E.pose(who, t)
	local f = clamp(t * FPS, 0, #E.frames - .001)
	local i = math.floor(f)
	local a, b, u = E.frames[i][who], E.frames[i + 1][who], f - i
	local joints = {}
	for part, parent in E.PARENT do
		joints[part] = (a[parent].Rotation:Inverse() * a[part].Rotation):Lerp(b[parent].Rotation:Inverse() * b[part].Rotation, u)
	end
	return a.pelvis:Lerp(b.pelvis, u) * CF(0, 1, 0), joints
end
return E
]====])
put(director, "Camera", "ModuleScript", [====[
-- The camera operator. Works in action time like the fight, so a slowed moment slows the camera move too.
-- He stays on the +X side of the two fighters: the runner always travels left to right until the kick throws him back.
local V = Vector3.new
local function ease(x) x = math.clamp(x, 0, 1) return x * x * (3 - 2 * x) end
local C = {}
-- { from, to, stand on, offset start > end, look at, offset start > end, lens start > end, tilt start > end }
-- marks: a = runner, b = lookout, m = halfway between them, o = the stage
local SHOTS = {
	{ 0, 1.72, "a", V(4.6, -2.2, -5.2), V(3.4, .75, -5.6), "a", V(0, -1.5, 0), V(0, .95, -.3), 42, 32, -3, 1 },        -- boots, then the face as he hears it
	{ 1.72, 2.08, "b", V(5.2, -.2, 6.8), V(4.4, -.1, 6.2), "b", V(.2, .75, .9), V(.1, .8, 1.1), 38, 34, 3, 0 },        -- the lookout commits
	{ 2.08, 3.32, "a", V(4.8, -1, -7.4), V(6, -1.8, -6), "a", V(-.4, 0, -.4), V(0, .1, -.6), 42, 46, 4, -4 },     -- ducks, launches
	{ 3.32, 4.38, "a", V(7.6, .4, 1.6), V(7, -1.5, -2.8), "a", V(0, .1, -1.3), V(0, -.2, -1.6), 46, 41, -3, 2 },     -- side by side with the sprint
	{ 4.38, 5.74, "a", V(7.4, -.9, -4.6), V(6.2, .5, 2.4), "a", V(0, .1, -1.4), V(0, .45, 0), 46, 42, 4, -2 },         -- slide, crash, turn
	{ 5.74, 7.4, "a", V(4.3, .7, 5.2), V(3.5, 1.1, 4.4), "a", V(0, .5, .4), V(0, .6, .1), 38, 36, 1, -2 },           -- behind the crate
	{ 7.4, 8.12, "o", V(4.6, 1.3, -4), V(4.4, .9, -7.4), "a", V(.2, .1, 0), V(0, -.2, .3), 48, 50, -5, 3 },           -- over the top, at the lens
	{ 8.12, 9.12, "m", V(9.4, .5, 1.6), V(6.6, .5, .8), "m", V(0, .5, 0), V(0, .8, .1), 44, 40, 2, -4 },               -- parry, stock
	{ 9.12, 9.94, "m", V(6.6, -1.3, 4.2), V(6.2, -1.6, 2.4), "m", V(0, .3, 0), V(0, .1, 0), 48, 44, 5, -3 },           -- under the swing
	{ 9.94, 10.66, "m", V(8.4, -1, -3.4), V(8, -.6, -1.8), "m", V(0, 0, 0), V(0, .3, 0), 46, 42, -3, 2 },              -- driven back
	{ 10.66, 11.66, "m", V(0, .9, 6.6), V(0, -.2, 6.8), "m", V(0, .6, 0), V(0, .5, 0), 42, 42, 3, -3, orbit = { -52, 98 } }, -- circling with them
	{ 11.66, 12.46, "m", V(9, -1.2, -1.2), V(9.6, -1, -3), "m", V(0, .3, -.4), V(0, -.1, -2), 42, 52, 0, -4 },         -- the boot
	{ 12.46, 13.12, "b", V(4.2, .8, 4.2), V(3.6, .7, 3.2), "a", V(0, .5, 1.6), V(0, .5, 1), 42, 36, 2, 0 },          -- over his shoulder
	{ 13.12, 13.86, "a", V(2.6, -1.2, 8.6), V(-.4, -1.3, 8), "a", V(.6, .1, 0), V(-.4, .1, 0), 44, 46, -5, 4 },        -- the dive
	{ 13.86, 14.5, "b", V(5.6, .1, -6.4), V(4.6, .4, -6), "b", V(-.8, .3, 0), V(-.8, .4, 0), 42, 38, 3, 0 },           -- into the drums
	{ 14.5, 15.2, "a", V(2.2, 1.9, 5.4), V(1.2, 1.8, 5), "a", V(-.3, .75, .3), V(-.3, 1.3, .3), 37, 33, 0, -2 },       -- breath, sights
	{ 15.2, 16.12, "o", V(8.6, 1.9, -34.6), V(8.9, 1.5, -33.8), "o", V(3.6, 2.9, -20), V(5.6, 2, -20), 50, 47, 3, -1 },-- behind him as it goes up
	{ 16.12, 99, "o", V(2.6, 2.1, -16.6), V(3.4, 2.4, -18.4), "a", V(-.6, -.5, 0), V(-.3, .1, 0), 36, 31, 1, 0 },     -- past the fallen man, he stands
}
C.LAST = 17.75
function C.view(t, a, b)
	local m = { a = a, b = b, m = (a + b) / 2, o = Vector3.zero }
	for _, s in SHOTS do
		if t < s[2] then
			local u = math.clamp((t - s[1]) / (math.min(s[2], C.LAST) - s[1]), 0, 1)
			u = u * .55 + ease(u) * .45
			local off = s[4]:Lerp(s[5], u)
			if s.orbit then off = CFrame.Angles(0, math.rad(s.orbit[1] + (s.orbit[2] - s.orbit[1]) * u), 0) * off end
			local pos = m[s[3]] + off
			return V(pos.X, math.max(pos.Y, .45), pos.Z), m[s[6]] + s[7]:Lerp(s[8], u), s[9] + (s[10] - s[9]) * u, s[11] + (s[12] - s[11]) * u, s
		end
	end
end
return C
]====])
floor:SetAttribute("Duration", 22)
if take then History:FinishRecording(take, Enum.FinishRecordingOperation.Commit) end
return "TrailerFloor scripts installed"
