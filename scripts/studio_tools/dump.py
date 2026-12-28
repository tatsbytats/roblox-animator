# dump.py OUT PATH ...: writes live scripts to files, read only
import os,sys,base64
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from studio import Studio
s=Studio(os.environ["STUDIO"])
for i in range(1,len(sys.argv),2):
    out,path=sys.argv[i],sys.argv[i+1]; parts,k=[],1
    while True:
        r=s.lua('local E = game:GetService("EncodingService") local d = %s if not d then return "none" end local t = d.Source local p = t:sub(%d, %d) return "OK:" .. #t .. ":" .. buffer.tostring(E:Base64Encode(buffer.fromstring(p)))'%(path,k,k+14999),"Edit",30)
        if not r.startswith("OK:"): print(out,r[:200]); break
        _,n,b=r.split(":",2); parts.append(base64.b64decode(b)); k+=15000
        if k>int(n): open(out,"wb").write(b"".join(parts)); print(out,n); break
s.close()
