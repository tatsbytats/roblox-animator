# python get_clips.py NAMES.json OUT.bin : the clips of the open place as they are, packed. env STUDIO = Studio id, PLACE_ID = the place you mean
import os,sys,json,base64
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from studio import Studio
names=json.load(open(sys.argv[1])); s=Studio(os.environ["STUDIO"])
n=int(s.lua('''assert(game.PlaceId == %s)
local E, all = game:GetService("EncodingService"), {}
for _, n in { %s } do table.insert(all, game.ReplicatedStorage.MovementClips[n]) end
local b = E:CompressBuffer(game:GetService("SerializationService"):SerializeInstancesAsync(all), Enum.CompressionAlgorithm.Zstd, 9)
_G.ClipPack = buffer.tostring(E:Base64Encode(b))
local f = game.ServerStorage:FindFirstChild("ClipPack") if f then f:Destroy() end
f = Instance.new("Folder") f.Name = "ClipPack" f.Archivable = false
for i = 1, #_G.ClipPack, 90000 do local v = Instance.new("StringValue") v.Name = tostring(#f:GetChildren()) v.Value = _G.ClipPack:sub(i, i + 89999) v.Parent = f end
f.Parent = game.ServerStorage
return tostring(#f:GetChildren())''' % (os.environ["PLACE_ID"], ", ".join('"%s"'%n for n in names)),"Edit",55).strip())
t="".join(s.lua(f'return game.ServerStorage.ClipPack["{i}"].Value',"Edit",30).strip() for i in range(n))
s.lua('game.ServerStorage.ClipPack:Destroy() _G.ClipPack = nil return "gone"',"Edit",15); s.close()
b=base64.b64decode(t,validate=True); open(sys.argv[2],"wb").write(b); print(len(names),"clips",len(b),"bytes in",n,"parts")
