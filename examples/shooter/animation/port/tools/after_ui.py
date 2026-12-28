# after_ui.py PLACE_ID OLD_KIT.luau SECONDS : waits until another session has put its SaltlineKit into the open place, adds the draws' part on top, then waits for a quiet Studio
import os,sys,time,subprocess
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../../../scripts"))
from studio import Studio
place,old,end=sys.argv[1],open(sys.argv[2],encoding="utf-8").read().replace("\r\n","\n"),time.time()+int(sys.argv[3])
def h(t):
    x=5381
    for c in t.encode(): x=(x*33+c)%4294967296
    return x
Q='local t = game.StarterPlayer.StarterPlayerScripts.SaltlineKit.Source:gsub("\\r\\n", "\\n") local x = 5381 for i = 1, #t do x = (x * 33 + t:byte(i)) % 4294967296 end return game.PlaceId .. " " .. x'
was,seen=h(old),None
while time.time()<end:
    try:
        s=Studio(os.environ["STUDIO"]); r=s.lua(Q,"Edit",15).split(); s.close()
        if len(r)==2 and r[0]==place and int(r[1])!=was:
            if seen==r[1]: break      # the same twice, 15 s apart: it is finished
            seen=r[1]
    except (SystemExit,Exception) as e: print("busy:",str(e)[:80],flush=True)
    time.sleep(15)
else: sys.exit("the other session has not written SaltlineKit yet")
print("their SaltlineKit is in, adding mine",flush=True)
print(subprocess.run([sys.executable,"install_draws.py",place],capture_output=True,text=True).stdout,flush=True)
print(subprocess.run([sys.executable,"port/tools/wait_quiet.py",str(int(end-time.time()))],capture_output=True,text=True).stdout)
