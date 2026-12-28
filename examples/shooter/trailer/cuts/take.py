"""take.py TRIES SHOT...  runs shots/SHOT.luau in the running Play session, records it, reads the frame stamps.
Keeps the take with the fewest missing frames as SHOT.mp4 + .json in the OUT folder replacing the last take of that shot. Needs stage_server.luau and stage_client.luau loaded first."""
import sys,os,json,shutil,subprocess,time
sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../../scripts"))
from film_studio import Studio
sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),"..","..","sfx","deps"))
import numpy as np
HERE=os.path.dirname(os.path.abspath(__file__)); OUT=os.environ["OUT"]  # a folder for the takes
def decode(f):
    """[(video frame, pts, stamp)] for the frames inside the shot"""
    pr=subprocess.run(["ffprobe","-v","error","-select_streams","v","-show_entries","frame=pts_time","-of","csv=p=0",f],capture_output=True,text=True).stdout
    pts=[float(x.strip(", \r")) for x in pr.split() if x.strip(", \r")]
    raw=subprocess.run(["ffmpeg","-v","error","-threads","2","-i",f,"-fps_mode","passthrough","-vf","crop=208:12:0:ih-13","-pix_fmt","rgb24","-f","rawvideo","-"],capture_output=True).stdout
    a=np.frombuffer(raw,np.uint8).reshape(-1,12,208,3).astype(int)
    r=[]
    for i,im in enumerate(a):
        c=[im[4:9,16*k+5:16*k+11].mean((0,1)) for k in range(13)]
        if c[0][0]>150 and c[0][2]<110: r.append((i,pts[min(i,len(pts)-1)],sum((1<<k) for k in range(12) if c[k+1].mean()>127)))
    return r
PRE="local C=_G.C local V,CF,look=Vector3.new,CFrame.new,CFrame.lookAt local rad,sin,cos,abs,pi=math.rad,math.sin,math.cos,math.abs,math.pi local ease,lin,G=C.ease,C.lin,C.ground\n"
def take(name,phase=0.0,tries=1):
    s=Studio(); best=None
    try:
        cli=f"{HERE}/shots/{name}.luau"
        for k in range(tries):
            # a shot file has three parts: server (the cast), set-up on the client, and what is recorded
            srv,rest=open(cli,encoding="utf-8").read().split("--SETUP",1); setup,roll=rest.split("--ROLL",1)
            r=s.lua("local S=_G.S local V,CF=Vector3.new,CFrame.new local look=CFrame.lookAt\n"+srv+"\nreturn 'ok'","Server",60)
            s.lua(f"_G.C.phase={phase+.5*(k%2)} return 1","Client")
            r2=s.lua(PRE+setup+"\nreturn 'ok'","Client",60)
            if (r,r2)!=("ok","ok"): print("SET-UP:",r,r2); return None
            s.call("video_capture",60,is_start=True,datamodel_type="Client")
            log=s.lua(PRE+roll,"Client",90)
            t="\n".join(c.get("text","") for c in s.call("video_capture",120,is_start=False,datamodel_type="Client"))
            v=json.loads(t[t.index("{"):])["artifacts"]["video"]
            try: cues=json.loads(log)
            except Exception: cues=[]; print("ROLL:",log)
            d=decode(v); got=sorted({x[2] for x in d}); want=(got[-1]-got[0]+1) if got else 0
            print(f"try {k}: {len(d)} frames, {len(got)}/{want} stamps")
            if got and (best is None or len(got)/want>best[0]):
                best=(len(got)/want,); dst=f"{OUT}/{name}"
                shutil.copy(v,dst+".mp4"); json.dump(dict(frames=d,cues=cues),open(dst+".json","w"))
            shutil.rmtree(os.path.dirname(v),ignore_errors=True)   # the recorder's own copy, made by this script
            if best and best[0]>.97: break
        s.lua("local C=_G.C if C and C.after then C.after() C.after=nil end return 1","Client")
    finally: s.close()
    return best
def sheet(name,cols=4,rows=3,w=480):
    from PIL import Image
    d=json.load(open(f"{OUT}/{name}.json"))["frames"]; pick=[d[round(i*(len(d)-1)/(cols*rows-1))] for i in range(cols*rows)]
    sel="+".join(f"eq(n\\,{p[0]})" for p in pick)
    raw=subprocess.run(["ffmpeg","-v","error","-threads","2","-i",f"{OUT}/{name}.mp4","-fps_mode","passthrough","-vf",f"select='{sel}',scale={w}:-2","-pix_fmt","rgb24","-f","rawvideo","-"],capture_output=True).stdout
    h=len(raw)//3//w//len(set(p[0] for p in pick)); a=np.frombuffer(raw,np.uint8).reshape(-1,h,w,3)
    S=Image.new("RGB",(w*cols,h*rows))
    for i,im in enumerate(a): S.paste(Image.fromarray(im),(w*(i%cols),h*(i//cols)))
    S.save(f"{OUT}/{name}.jpg",quality=86); print(f"{OUT}/{name}.jpg","stamps",[p[2] for p in pick])
if __name__=="__main__":
    tries=int(sys.argv[1])
    for n in sys.argv[2:]:
        print("==",n)
        if take(n,0,tries): sheet(n)
