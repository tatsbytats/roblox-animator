# Copies a live script of the main place to a file, exactly. python pull.py "game.ServerScriptService.X" live/X.luau
import os,sys,base64
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
s=Studio(os.environ["STUDIO"])
for path,out in zip(sys.argv[1::2],sys.argv[2::2]):
    parts=[];i=1
    while True:
        r=s.lua('assert(game.PlaceId==1000001) local E=game:GetService("EncodingService") local t=(%s).Source return "OK:"..#t..":"..buffer.tostring(E:Base64Encode(buffer.fromstring(t:sub(%d,%d))))'%(path,i,i+14999),"Edit",30)
        if not r.startswith("OK:"): sys.exit(path+": "+r[:300])
        _,n,b=r.split(":",2); parts.append(base64.b64decode(b)); i+=15000
        if i>int(n): break
    b=b"".join(parts); assert len(b)==int(n)
    open(out,"w",encoding="utf-8",newline="").write(b.decode()); print(out,len(b))
s.close()
