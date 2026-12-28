-- FILM PLACE, client side, in Play, after stage_client2: the photo studio for cut-outs and wide plates.
-- The posed doubles are lifted into the empty sky (C.off_) and turned until the sun stands at the same side of the camera in every picture. Black or white behind them.
local C=_G.C local V,CF=Vector3.new,CFrame.new local rad,sin,cos=math.rad,math.sin,math.cos
local Light=game.Lighting
local lampAt=workspace.CineLamp for _,x in lampAt:GetChildren() do if x.Name=="Back" or x.Name=="Floor" or x.Name:sub(1,3)=="Rim" then x:Destroy() end end
local rgb=Color3.fromRGB
C.moods.studio={[Light]={ClockTime=15.1,Brightness=2.45,Ambient=rgb(34,38,58),OutdoorAmbient=rgb(58,64,92),ColorShift_Top=rgb(255,226,190),EnvironmentDiffuseScale=.2},[Light:FindFirstChildOfClass("Atmosphere")]={Density=0,Offset=0,Glare=0,Haze=0},[Light:FindFirstChild("Grade")]={Brightness=-.01,Contrast=.12,Saturation=.12,TintColor=rgb(255,255,255)},[Light:FindFirstChildOfClass("BloomEffect")]={Intensity=0},[Light:FindFirstChildOfClass("SunRaysEffect")]={Enabled=false}}
local back=Instance.new("Part") back.Name="Back" back.Anchored,back.CanCollide,back.CanQuery,back.CanTouch,back.CastShadow=true,false,false,false,false back.Material=Enum.Material.Neon
local floor=back:Clone() floor.Name="Floor"
function C.back(k) local c=k and Color3.new(k,k,k) back.Color,floor.Color=c or back.Color,c or floor.Color back.Parent=k and lampAt or nil if not k then floor.Parent=nil end end
-- the camera for one tile of a big picture: cf the big camera, tx ty the tangents of its half width and height, the tile from (x0,y0) to (x1,y1) in -1..1. Returns the 9 numbers of the turn and the half height tangent
function C.tile(cf,tx,ty,x0,y0,x1,y1)
	local function d(x,y) return V(x*tx,y*ty,-1) end
	local turn=CFrame.lookAt(Vector3.zero,d((x0+x1)/2,(y0+y1)/2)) local th=0
	for _,q in {d(x0,y0),d(x1,y0),d(x0,y1),d(x1,y1)} do local l=turn:PointToObjectSpace(q) th=math.max(th,math.abs(l.Y/l.Z),math.abs(l.X/l.Z)*9/16) end
	th*=1.012 local c=cf*turn local fov=math.deg(math.atan(th))*2 C.view=function() return c,fov end
	local _,_,_,a,b,c1,d1,e,f,g,h,i=turn:GetComponents() return ("%.9f "):rep(10):format(a,b,c1,d1,e,f,g,h,i,th)
end
local rims={} local function rim(i) local p=rims[i] if not p then p=Instance.new("Part") p.Name,p.Anchored,p.CanCollide,p.CanQuery,p.CanTouch,p.CastShadow,p.Transparency,p.Size="Rim"..i,true,false,false,false,false,1,Vector3.one*.2 local s=Instance.new("SpotLight",p) s.Face,s.Shadows,s.Range=Enum.NormalId.Front,false,60 rims[i]=p end p.Parent=lampAt return p end
-- light round the camera's own axes: the sun from the right and above (it is moved there by turning everything), a cold edge from behind left, a softer warm one from behind right, a little fill from in front
function C.lights(cf,mid,size,o) o=o or {} for _,p in rims do p.Parent=nil end
	local to=(cf.Position-mid)*V(1,0,1) to=to.Unit local right=V(-to.Z,0,to.X) right=right:Dot(cf.RightVector)>0 and right or -right
	local n=0 local function put(yaw,up,away,col,b,angle,at) n+=1 local p=rim(n) local y,u=rad(-yaw),rad(up) local pos=mid+((to*cos(y)+right*sin(y))*cos(u)+Vector3.yAxis*sin(u))*away p.CFrame=CFrame.lookAt(pos,at or mid) local s=p.SpotLight s.Color,s.Brightness,s.Angle=col,b,angle or 90 end
	local away=math.max(size*.9,9) if away>46 then away=46 end local k=(o.rim or 1.25)*(away/12)^1.15
	local cool,warm=o.cool or rgb(168,214,255),o.warm or rgb(255,150,70)
	if size<26 then put(142,18,away,cool,9*k) put(158,58,away,cool,6*k) put(-150,12,away,warm,(o.warmth or .45)*9*k) put(18,6,away,rgb(224,226,240),(o.fill or .55)*k)
	else for _,h in {-.35,.05,.45} do put(138,h*55+8,away,cool,8*k,110,mid+V(0,size*h*.5,0)) end put(165,62,away,cool,7*k,110) put(-148,14,away,warm,(o.warmth or .45)*8*k,110) put(14,-4,away,rgb(224,226,240),(o.fill or .55)*1.4*k,110) end
end
-- a cut-out of `name` at second T. o: like fit's (yaw, up, fov, fill, only, keep, low, roll) and sun (degrees left of the camera, -44: from the right), ground (a floor of the backdrop's colour that hides what is under the earth), rim, fill2, warmth, turn=function
function C.pose(name,T,o,fit)
	C.studio=true C.off_=CFrame.identity local with={[name]=true} for _,n in o.with or {} do with[n]=true end for _,q in C.now.rows do if not with[q.e.name] then q.hide=true end end
	local b=C.at(name,C.find(name,"Body") and "Body" or "UpperTorso",T)
	local c0=fit(name,T,o) local at=b.Position local to=(c0.Position-at)*V(1,0,1) to=to.Unit
	local sun=Light:GetSunDirection() local s=math.atan2(sun.X,sun.Z) local now=math.atan2(to.X,to.Z) -- the camera's side of it, seen from above
	local want=s+rad(o.sun or -44) -- sun this far to the camera's left
	C.off_=CF(at+V(0,1200,0))*CFrame.Angles(0,want-now,0)*CF(-at)
	C.show(T) if o.turn then o.turn(T) end
	local cf,fov=fit(name,T,o) local lo,hi=V(1e9,1e9,1e9),V(-1e9,-1e9,-1e9)
	for _,q in C.now.rows do if q.e.name==name and q.c.Transparency<.9 and q.c.Position.Y>-900 then lo,hi=lo:Min(q.c.Position),hi:Max(q.c.Position) end end
	local mid=(lo+hi)/2 local size=(hi-lo).Magnitude
	C.lights(cf,mid,size,{rim=o.rim,fill=o.fill2,warmth=o.warmth,cool=o.cool,warm=o.warm})
	local far=(cf.Position-mid).Magnitude+size back.Size=V(2000,2000,1) back.CFrame=CFrame.lookAt(cf.Position+cf.LookVector*(far+20),cf.Position)
	if o.ground then local g=C.off_*V(at.X,C.ground(at.X,at.Z,at.Y+30)+(o.ground==true and 0 or o.ground),at.Z) floor.Size=V(600,1,600) floor.CFrame=CF(g-V(0,.5,0)) floor.Parent=lampAt else floor.Parent=nil end
	return cf,fov
end
-- small staging on the doubles, in degrees, left is plus: the head (yaw, pitch), or all that is above the waist
function C.head(name,yaw,pitch) local h=C.find(name,"Head").c local neck=h.CFrame*CF(0,-h.Size.Y/2,0) for _,q in C.now.rows do if q.e.name==name and (q.c.Name=="Head" or q.c.Name=="ClassicHead") then q.c.CFrame=neck*CFrame.Angles(0,rad(yaw),0)*CFrame.Angles(rad(pitch or 0),0,0)*neck:Inverse()*q.c.CFrame end end end
function C.waist(name,yaw) local l=C.find(name,"LowerTorso").c local w=CF(l.Position)*CFrame.Angles(0,rad(yaw),0)*CF(-l.Position) for _,q in C.now.rows do local n=q.c.Name if q.e.name==name and not (n=="LowerTorso" or n:find("Leg") or n:find("Foot")) and q.c.Position.Y>-900 then q.c.CFrame=w*q.c.CFrame end end end
function C.day() C.studio=false C.off_=CFrame.identity C.back(nil) for _,p in rims do p.Parent=nil end end
-- a background: no figures at all, no backdrop, no lens effects that would differ from tile to tile
function C.empty(o,t) C.day() for _,x in workspace.CineDoubles:GetChildren() do x.Parent=nil end C.now={rows={},times={0,1}} C.mood(o.mood) for _,e in game.Lighting:GetChildren() do if e:IsA("BloomEffect") or e:IsA("SunRaysEffect") or e:IsA("DepthOfFieldEffect") then e.Enabled=false end end local g=game.Players.LocalPlayer:FindFirstChild("CineStamp",true) if g then g.Enabled=false end if o.before then o.before() end C.big={o.cam(t,t)} C.view=function() return C.big[1],C.big[2] end return "still" end
-- a view stands: everything still, the big camera kept for the tiles
function C.stand(o,t) C.thaw() if not o.take then return C.empty(o,t) end o.mood=o.mood or "studio" if o.fx then C.view=function() end local r=C.icon(o,t) C.big=C.lastView C.view=function() return C.big[1],C.big[2] end return r end
	C.use(o.take) C.unhide() C.mood(o.mood) if o.before then o.before() end local T=(o.from or 0)+t C.show(T) C.big={o.cam(t,T)} C.view=function() return C.big[1],C.big[2] end return "still" end
C.moods.night={[Light]={ClockTime=21.4,Brightness=3.6,Ambient=rgb(74,88,140),OutdoorAmbient=rgb(92,112,172),ColorShift_Top=rgb(110,146,230),EnvironmentDiffuseScale=.3},[Light:FindFirstChildOfClass("Atmosphere")]={Density=.44,Offset=.02,Color=rgb(82,120,150),Decay=rgb(24,42,74),Glare=0,Haze=2.4},[Light:FindFirstChild("Grade")]={Brightness=.02,Contrast=.3,Saturation=-.04,TintColor=rgb(226,236,255)}}
C.moods.sunset={[Light]={ClockTime=17.45,Brightness=2.8,Ambient=rgb(96,74,112),OutdoorAmbient=rgb(122,94,134),ColorShift_Top=rgb(255,164,92),EnvironmentDiffuseScale=.4},[Light:FindFirstChildOfClass("Atmosphere")]={Density=.32,Offset=.12,Color=rgb(255,178,128),Decay=rgb(132,70,96),Glare=.5,Haze=2},[Light:FindFirstChild("Grade")]={Contrast=.16,Saturation=.14,TintColor=rgb(255,240,226)}}
-- the light for wide pictures: a beam of 40 thin layers (no steps to be seen), wide studs across at its end, colour of its own
for _,x in lampAt:GetChildren() do if x.Name=="BigLamp" then x:Destroy() end end local wideAt=Instance.new("Folder") wideAt.Name="BigLamp" wideAt.Parent=lampAt local wb={}
for i=1,40 do local b=Instance.new("Beam") b.FaceCamera,b.Segments,b.LightEmission,b.LightInfluence=true,60,1,0 b.Attachment0,b.Attachment1=lampAt.Source:FindFirstChildOfClass("Attachment"),lampAt.Far:FindFirstChildOfClass("Attachment") b.Parent=wideAt wb[i]=b end
function C.big_lamp(from,to,k,long,wide,lit,rgb_,start) C.big_from=from C.lamp(from,to,k,long,lit) local c=ColorSequence.new(rgb_ or rgb(255,214,150)) for _,b in lampAt.Source:GetChildren() do if b:IsA("Beam") then b.Enabled=false end end
	for i,b in wb do local q=(i/40)^1.25 b.Enabled=true b.Color=c b.Width0,b.Width1=(start or 3)*q,wide*q local a=.1*k*(1-.75*i/40) b.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1-a*1.3),NumberSequenceKeypoint.new(.5,1-a*.6),NumberSequenceKeypoint.new(1,1)}) end end
local day0=C.day function C.day() day0() C.big_from=nil C.beam(false) end
function C.beam(on) for _,b in wb do b.Enabled=on end end
return "photo studio ready"
