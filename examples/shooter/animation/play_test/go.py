# Run from this folder, in a Play that you started. First t_server.luau on the Server (studio.py run t_server.luau Server), then: python go.py a1.luau
import os,sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../../scripts"))
from studio import Studio
s=Studio(os.environ.get("STUDIO"))
print(s.lua(open("head.luau",encoding="utf-8").read()+"\n"+open(sys.argv[1],encoding="utf-8").read(),"Client",290)); s.close()
