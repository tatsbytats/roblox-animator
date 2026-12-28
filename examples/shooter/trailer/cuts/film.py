"""film.py  scene NAME            acts out scenes/NAME.luau (--CAST on the server side, --ACT on the client side) and keeps the capture in the running film place
         still VIEW t [t...]     pictures of views/VIEW.luau at those seconds -> TEMP/gf/s_VIEW.jpg
         rec VIEW[,VIEW] [tries]        records it -> the OUT folder .json .jpg (new takes only of film-place views)
         run FILE [Client|Server|Edit]
         check SCENE [from to]   looks for jumps, gaps, clipping and sliding feet in a capture
         clean SCENE[,SCENE] [tries]   acts a scene until the check finds nobody inside anybody or anything
         icon VIEW t [t...]      square pictures with dust and muzzle fire in them -> TEMP/gf/icon/
         errors                  what the place complained about
FILM PLACE only: film_studio.py finds the Studio whose place is not on Roblox and touches no other."""
import sys,os,io,json,base64,time,shutil
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
from film_studio import Studio
from take import decode,sheet,OUT
TMP=os.environ["TEMP"]+"/gf"
PRE="local C=_G.C local V,CF,look=Vector3.new,CFrame.new,CFrame.lookAt local rad,sin,cos,abs,pi,exp=math.rad,math.sin,math.cos,math.abs,math.pi,math.exp local ease,lin,G=C.ease,C.lin,C.ground local at,soft,mix,num=C.at,C.soft,C.mix,C.num\n"
# fit(name,T,o): camera for a square picture. o: yaw (0 dead ahead of it, 90 its right side, 180 behind), up (degrees), fov, fill (part of the square it takes), low (least height over the ground), roll, only (parts that must be in it), dx dy (where its middle sits, -1..1), keep (parts left out of the measure)
PRE+="""
for _,x in workspace.CineLamp:GetChildren() do if x.Name:sub(1,4)=="Icon" then x:Destroy() end end
-- lit(name,T,{{yaw,up,away,colour,brightness,angle}...}): lamps round it, as in a photo studio. Gone with the next view
local function lit(name,T,list) local b=C.at(name,"Body",T) local f=(b.LookVector*V(1,0,1)).Unit local r=f:Cross(Vector3.yAxis) for i,l in list do local p=workspace.CineLamp:FindFirstChild("Icon"..i) if not p then p=Instance.new("Part") p.Name,p.Anchored,p.CanCollide,p.CanQuery,p.CanTouch,p.CastShadow,p.Transparency,p.Size="Icon"..i,true,false,false,false,false,1,Vector3.one*.2 local s=Instance.new("SpotLight",p) s.Face,s.Shadows,s.Range=Enum.NormalId.Front,i==1,60 p.Parent=workspace.CineLamp end
	local y,u=rad(l[1]),rad(l[2]) p.CFrame=look(b.Position+((f*cos(y)+r*sin(y))*cos(u)+Vector3.yAxis*sin(u))*l[3],b.Position) local s=p.SpotLight s.Color,s.Brightness,s.Angle=Color3.fromRGB(l[4][1],l[4][2],l[4][3]),l[5],l[6] or 70 end end
local function fit(name,T,o) local b=C.at(name,C.find(name,"Body") and "Body" or "UpperTorso",T) local f=((o.face and C.off_:VectorToWorldSpace(o.face) or b.LookVector)*V(1,0,1)).Unit local r=f:Cross(Vector3.yAxis) local y,u=rad(o.yaw or 0),rad(o.up or 5)
	local dir=(f*cos(y)+r*sin(y))*cos(u)+Vector3.yAxis*sin(u) local fov,fill=o.fov or 45,o.fill or .88 local tan=math.tan(rad(fov/2)) local pts={}
	for _,q in C.now.rows do if q.e.name==name and q.c.Transparency<.9 and (not o.only or table.find(o.only,q.c.Name)) and not (o.keep and table.find(o.keep,q.c.Name)) then local c,h=C.at(name,q.c.Name,T),q.c.Size/2 for sx=-1,1,2 do for sy=-1,1,2 do for sz=-1,1,2 do pts[#pts+1]=c*V(h.X*sx,h.Y*sy,h.Z*sz) end end end end end
	local mid=Vector3.zero for _,p in pts do mid+=p end mid/=#pts local d,aim,cf=o.dist or 16,mid,nil
	for _=1,70 do local p=aim+dir*d if o.low then p=V(p.X,math.max(p.Y,G(p.X,p.Z,p.Y+6)+o.low),p.Z) end cf=look(p,aim)*CFrame.Angles(0,0,rad(o.roll or 0)) local a1,a2,b1,b2=9,-9,9,-9
		for _,q in pts do local l=cf:PointToObjectSpace(q) local z=math.max(-l.Z,1.5) local x,w=l.X/z/tan,l.Y/z/tan a1,a2,b1,b2=math.min(a1,x),math.max(a2,x),math.min(b1,w),math.max(b2,w) end
		local far=(aim-cf.Position).Magnitude aim+=(cf.RightVector*((a1+a2)/2-(o.dx or 0))+cf.UpVector*((b1+b2)/2-(o.dy or 0)))*far*tan*.35
		if not o.dist then d=math.clamp(d*(1+(math.max(a2-a1,b2-b1)/2/fill-1)*.3),o.near or 7,60) end end
	return cf,fov end\n"""
SRV="local S=_G.S local V,CF,look=Vector3.new,CFrame.new,CFrame.lookAt local Z,X=Vector3.zAxis,Vector3.xAxis\n"
def rd(p): return open(f"{HERE}/{p}.luau",encoding="utf-8").read()
def grab(s):
    from PIL import Image
    for c in s.call("screen_capture",90,capture_id="cine",datamodel_type="Client"):
        if c["type"]=="image": return Image.open(io.BytesIO(base64.b64decode(c["data"]))).convert("RGB")
        t=c.get("text","")
    raise SystemExit("no picture: "+t[:300])
def scene(s,n):
    cast,act=rd("scenes/"+n).split("--ACT",1)
    print("cast:",s.lua(SRV+cast+"\nreturn 'ok'","Server",60)); time.sleep(1); print("act:",s.lua(PRE+act,"Client",120)); s.lua("_G.S.clear() return 1","Server",30)   # the living ones go, their doubles stay
def view(n): return PRE+"local o=(function() "+rd("views/"+n)+"\nend)()\n"
def still(s,n,ts):
    from PIL import Image
    im=[]
    for t in ts:
        r=s.lua(view(n)+f"return C.still(o,{t})","Client",60)
        if r!="still": print(t,r); return
        time.sleep(.25); im.append(grab(s))
    w=480 if len(im)>12 else 640 if len(im)>1 else 1280; c=4 if len(im)>12 else min(len(im),3 if len(im)!=4 else 2); th=[i.resize((w,round(i.height*w/i.width))) for i in im]; h=th[0].height
    S=Image.new("RGB",(w*c,h*-(-len(th)//c)))
    for k,i in enumerate(th): S.paste(i,(w*(k%c),h*(k//c)))
    S.save(f"{TMP}/s_{n}.jpg",quality=88); print(f"{TMP}/s_{n}.jpg",im[0].size)
def rec(s,n,tries=3):
    best=None
    for k in range(tries):
        s.lua(f"_G.C.phase={.5*(k%2)} return 1","Client"); time.sleep(4 if k else 1.5)   # smoke of the try before dies away
        s.call("video_capture",60,is_start=True,datamodel_type="Client")
        log=s.lua(view(n)+"return C.shot(o)","Client",120)
        t="\n".join(c.get("text","") for c in s.call("video_capture",180,is_start=False,datamodel_type="Client"))
        v=json.loads(t[t.index("{"):])["artifacts"]["video"]
        try: cues=json.loads(log)
        except Exception: cues=[]; print("LOG:",log[:600])
        d=decode(v); got=sorted({x[2] for x in d}); want=(got[-1]+1) if got else 0
        gap=max([b-a for a,b in zip(got,got[1:])] or [0])
        print(f"{n} try {k}: {len(d)} frames, {len(got)}/{want} stamps, longest gap {gap}")
        if got and (best is None or len(got)/want>best):
            best=len(got)/want; shutil.copy(v,f"{OUT}/{n}.mp4"); json.dump(dict(frames=d,cues=cues),open(f"{OUT}/{n}.json","w"))
        shutil.rmtree(os.path.dirname(v),ignore_errors=True)
        if best and best>.985: break
    if best: sheet(n)
ICON=os.environ.get("OUT","out")
def icon(s,n,ts):
    """square pictures of one view at these seconds -> TEMP/gf/icon/VIEW_SECOND.png, with dust and flashes standing still"""
    os.makedirs(TMP+"/icon",exist_ok=True)
    for t in ts:
        r=s.lua(view(n)+f"return C.icon(o,{t})","Client",60)
        if r!="still": print(n,t,r); return
        im=grab(s); h=im.height; w=min(im.width,h); im.crop(((im.width-w)//2,(h-w)//2,(im.width+w)//2,(h+w)//2)).save(f"{TMP}/icon/{n}_{t}.png"); print(n,t,im.size)
    s.lua("_G.C.thaw() return 1","Client")
def errors(s):
    q='''local o,l={},{} for _,m in game:GetService("LogService"):GetLogHistory() do if m.messageType==Enum.MessageType.MessageError or m.messageType==Enum.MessageType.MessageWarning then local t=m.message:sub(1,260) if not o[t] then l[#l+1]=t end o[t]=(o[t] or 0)+1 end end local r={} for _,t in l do r[#r+1]=o[t].."x "..t end return table.concat(r,"\\n")'''
    for dm in ("Server","Client"): print("==",dm,s.lua(q,dm,40)[:4000])
# HOP: a body that moves in jumps, some frames not at all: the PC was busy. The game's legs answer every hop with a jerk, so such a take is acted again
HOP="""local C=_G.C local o={} local tk=C.takes['%s'] for _,r in tk.rows do local n=r.c.Name if (n=="Body" and r.e.mob==true) or n=="LowerTorso" then local tm=tk.times local n,z,run,w=0,0,0,0 for i=12,#tm-3 do local a,b,c,d=r.d.cf[i-6],r.d.cf[i+3],r.d.cf[i-1],r.d.cf[i] if a and b and c and d and (b.Position-a.Position).Magnitude>1 then n+=1 if (d.Position-c.Position).Magnitude<.12*(b.Position-a.Position).Magnitude/9 then z+=1 run+=1 w=math.max(w,run) else run=0 end end end if n>5 and z/n>.05 then o[#o+1]=string.format("HOP %%s stands still in %%d%%%% of %%d moving frames, %%d on end",r.e.name,100*z/n,n,w) end end end return table.concat(o,"\\n")"""
def hops(s,n): return s.lua(HOP%n,"Client",60).strip()
if __name__=="__main__":
    s=Studio(); a=sys.argv[1:]
    try:
        if a[0]=="scene":
            for n in a[1:]: scene(s,n)
        elif a[0]=="still": still(s,a[1],[float(x) for x in a[2:]])
        elif a[0]=="icon": icon(s,a[1],[float(x) for x in a[2:]])
        elif a[0]=="rec": [rec(s,n,int(a[2]) if len(a)>2 else 3) for n in a[1].split(",")]
        elif a[0]=="run": print(s.lua((PRE if (a[2:] or ["Client"])[0]=="Client" else SRV if a[2]=="Server" else "")+open(a[1],encoding="utf-8").read(),(a[2:] or ["Client"])[0],200))
        elif a[0]=="check": print(s.lua(f"return _G.C.check('{a[1]}',{a[2] if len(a)>2 else 'nil'},{a[3] if len(a)>3 else 'nil'})","Client",200)[:6000]); print(hops(s,a[1]))
        elif a[0]=="clean":   # acts scenes until nobody goes through anybody or anything
            for n in a[1].split(","):
                for k in range(int(a[2]) if len(a)>2 else 4):
                    scene(s,n); r=s.lua(f"return _G.C.check('{n}')","Client",200); bad=[l for l in r.split("\n") if l.startswith(("BODY","GAP","MAP")) or "UNDER Hero" in l]+[l for l in hops(s,n).split("\n") if l]
                    print(n,"CLEAN" if not bad else "touches: "+" | ".join(bad)[:700])
                    if not bad: break
        elif a[0]=="errors": errors(s)
    finally: s.close()
