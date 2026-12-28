import os,sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../../../scripts"))
from studio import Studio
S=os.path.dirname(os.path.abspath(__file__)).replace("\\","/")+"/"; rd=lambda n: open(S+n,encoding="utf-8").read()
s=Studio(os.environ["STUDIO"]); w=sys.argv[1]
print(s.lua(rd("me_server.luau"),"Server",25) if w=="server" else s.lua(rd("me_head.luau")+rd(f"me_{w}.luau"),"Client",58)); s.close()
