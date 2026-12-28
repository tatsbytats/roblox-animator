# python draw_run.py go | read    (env STUDIO): the draw test in a Play that I started
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../../../scripts"))
from studio import Studio
N = sys.argv[2] if len(sys.argv) > 2 else ""
D = os.path.dirname(os.path.abspath(__file__)); s = Studio(os.environ["STUDIO"])
if sys.argv[1] == "go":
    print(s.lua(open(D + "/draw_server%s.luau" % N, encoding="utf-8").read(), "Server", 30))
    print(s.lua("task.wait(4) return 1", "Client", 10)); print(s.lua(open(D + "/draw_client%s.luau" % N, encoding="utf-8").read(), "Client", 30))
else: print(s.lua('return workspace:FindFirstChild("DrawLog") and workspace.DrawLog.Value or "none"', "Client", 15))
s.close()
