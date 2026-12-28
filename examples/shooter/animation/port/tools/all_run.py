import os,sys,time
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../../../scripts"))
from studio import Studio
S=os.path.dirname(os.path.abspath(__file__)).replace("\\","/")+"/"
s=Studio(os.environ["STUDIO"])
if sys.argv[1]=="go":
    for _ in range(15):
        r=s.lua('repeat task.wait() until game:IsLoaded() and game.Players.LocalPlayer and game.Players.LocalPlayer.Character return "ready " .. game.PlaceId',"Client",20)
        if r.startswith("ready"): break
        time.sleep(1)
    print(r); print(s.lua(open(S+"all_client.luau",encoding="utf-8").read(),"Client",20)); print(s.lua(open(S+"all_server.luau",encoding="utf-8").read(),"Server",30))
else:
    print("SERVER"); print(s.lua('local v = game.ReplicatedStorage:FindFirstChild("AllLog") return v and v.Value or "none"',"Server",20))
    print("CLIENT"); print(s.lua('local v = game.ReplicatedStorage:FindFirstChild("AllSeen") return v and v.Value or "none"',"Client",20))
s.close()
