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
