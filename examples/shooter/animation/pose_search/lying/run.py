import os,sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../../../scripts"))
from studio import Studio
A=os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../")
rd=lambda p: open(p,encoding="utf-8").read().replace("\r\n","\n")
head=rd(A+"2_clips.luau").split("---------------------------------------------------------------- bake")[0]
chk=rd(A+"wall_hold_check.luau"); lib=chk[:chk.index("local function say(")]
def go(files, repl=None, t=290, mode="Edit"):
    s=Studio(os.environ.get("STUDIO")); s.need_edit()
    src=head+"\n"+lib+"\n"+"\n".join(rd(f) for f in files)
    for a,b in (repl or {}).items(): src=src.replace(a,b)
    r=s.lua(src,mode,t); s.close(); return r
if __name__=="__main__": print(go(sys.argv[1:]))
