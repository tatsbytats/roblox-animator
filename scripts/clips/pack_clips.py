# pack_clips.py OUT.bin NameA,NameB : clips of MovementClips in the open place -> a file that install_*.py puts into another place
import os,sys,base64
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from studio import Studio
s=Studio(os.environ["STUDIO"]); names=",".join(f'"{n}"' for n in sys.argv[2].split(","))
MAKE='''local E, l = game:GetService("EncodingService"), {}
for _, n in { %s } do local c = game.ReplicatedStorage.MovementClips[n] assert(c:GetAttribute("AssetId"), n) table.insert(l, c) end
local b = E:CompressBuffer(game:GetService("SerializationService"):SerializeInstancesAsync(l), Enum.CompressionAlgorithm.Zstd)
local t = buffer.tostring(E:Base64Encode(b))
'''%names
n=int(s.lua(MAKE+"return #t","Edit",40)); t=""
for i in range(1,n+1,80000): t+=s.lua(MAKE+f"return t:sub({i},{i+79999})","Edit",40)
assert len(t)==n,(len(t),n); open(sys.argv[1],"wb").write(base64.b64decode(t)); print(sys.argv[1],n); s.close()
