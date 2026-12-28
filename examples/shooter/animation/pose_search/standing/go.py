# Run it from this folder. python go.py PART.luau : runs the helpers of 2_clips.luau + lib + PART in Edit, prints what it returns
import os,sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../../../scripts"))
from studio import Studio
P=os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../2_clips.luau")
rd=lambda p: open(p,encoding="utf-8").read().replace("\r\n","\n")
src=rd(P); cut="---------------------------------------------------------------- bake"; assert src.count(cut)==1
head=src.split(cut)[0]
s=Studio(os.environ.get("STUDIO")); s.need_edit()
code=head
for f in sys.argv[1:]: code+="\n"+rd(f)
print(s.lua(code,"Edit",280)); s.close()
