# archive.py ZIP [NameA,NameB] : full clips of MovementClips in the open place -> NAME.rbxm in the zip (added or replaced). The places only hold the light ones,
# so this zip is where the full animations are kept. Every file is read back and compared with the live clip before it is taken.
import os,sys,base64,json,time,zlib,zipfile
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from studio import Studio
t0=time.time(); s=Studio(os.environ["STUDIO"]); want=sys.argv[2].split(",") if len(sys.argv)>2 else []
print(s.lua('''local want = { %s }
local E, SS, l = game:GetService("EncodingService"), game:GetService("SerializationService"), {}
for _, c in game.ReplicatedStorage.MovementClips:GetChildren() do if c:IsA("KeyframeSequence") and not c:GetAttribute("Light") and (#want == 0 or table.find(want, c.Name)) then table.insert(l, c) end end
table.sort(l, function(a, b) return a.Name < b.Name end)
local function print1(c) -- everything that is in a clip, as one number and a count
	local x, n = 0, 0
	local function add(v) x = (x * 31 + math.floor(v * 100000 + 0.5)) %% 9007199254 end
	local function text(t) for i = 1, #t do x = (x * 31 + t:byte(i)) %% 9007199254 end end
	local function go(d)
		n += 1 text(d.ClassName) text(d.Name)
		if d:IsA("Pose") then for _, v in { d.CFrame:GetComponents() } do add(v) end add(d.Weight) add(d.EasingStyle.Value) add(d.EasingDirection.Value)
		elseif d:IsA("Keyframe") then add(d.Time) elseif d:IsA("KeyframeMarker") then text(d.Value) end
		for _, k in d:GetChildren() do go(k) end
	end
	go(c) add(c.Priority.Value) add(c.Loop and 1 or 0)
	local at = {} for k, v in c:GetAttributes() do table.insert(at, k .. tostring(v)) end table.sort(at) text(table.concat(at, "|"))
	return x, n
end
local parts, index, bad, total, t = {}, {}, {}, 0, os.clock()
for i, c in l do
	local b = SS:SerializeInstancesAsync({ c })
	local back = SS:DeserializeInstancesAsync(b)[1]
	local x, n = print1(c) local y, m = print1(back) back:Destroy()
	if x ~= y or n ~= m then table.insert(bad, c.Name) end
	total += n
	local a, s2 = 1, 0 for k = 0, buffer.len(b) - 1 do a = (a + buffer.readu8(b, k)) %% 65521 s2 = (s2 + a) %% 65521 end
	local text = buffer.tostring(E:Base64Encode(b)) table.insert(parts, text) table.insert(index, { c.Name, #text, s2 * 65536 + a, n })
	if os.clock() - t > 0.4 then task.wait() t = os.clock() end
end
_G.ArcText, _G.ArcIndex = table.concat(parts), game:GetService("HttpService"):JSONEncode(index)
return ("%%d clips, %%d objects, read back different: %%s, text %%d, index %%d"):format(#l, total, #bad == 0 and "none" or table.concat(bad, " "), #_G.ArcText, #_G.ArcIndex)''' % ",".join(f'"{n}"' for n in want),"Edit",90))
def get(v):
    n=int(s.lua(f"return #_G.{v}","Edit",20)); return "".join(s.lua(f"return _G.{v}:sub({i},{i+99999})","Edit",20) for i in range(1,n+1,100000))
index,text=json.loads(get("ArcIndex")),get("ArcText"); s.lua("_G.ArcText, _G.ArcIndex = nil, nil return 1","Edit",10); s.close()
old={}
if os.path.exists(sys.argv[1]):
    with zipfile.ZipFile(sys.argv[1]) as z: old={n:z.read(n) for n in z.namelist()}
at=0; wrong=[]
for name,n,ad,_ in index:
    b=base64.b64decode(text[at:at+n]); at+=n
    if zlib.adler32(b)!=ad: wrong.append(name)
    else: old[name+".rbxm"]=b
assert at==len(text) and not wrong,(at,len(text),wrong)
with zipfile.ZipFile(sys.argv[1]+".new","w",zipfile.ZIP_DEFLATED) as z:
    for n in sorted(old): z.writestr(n,old[n])
os.replace(sys.argv[1]+".new",sys.argv[1]); print(len(old),"files in",sys.argv[1],os.path.getsize(sys.argv[1])//1024,"KB,",round(time.time()-t0),"s")
