"""scuttler_model.py shape            the Scuttler of the film place -> the OUT folder and scuttler_shape.json (its meshes, joints and rest pose)
   scuttler_model.py moves SCENE:FROM:TO[:NAME]...   how the game moved it in these acted scenes -> scuttler_moves.json (30 a second), for the Blender file
FILM PLACE only, reads only."""
import sys,os,json,base64
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,os.path.join(HERE,"../shooter/trailer/cuts"))
from film_studio import Studio
OUT=os.environ["OUT"]  # a folder for the model files
s=Studio()
def long(code,dm,t=120):
    """a long text back in pieces"""
    n=int(s.lua(code+"\n_G.long=r return #r",dm,t)); o=""
    while len(o)<n: o+=s.lua(f"return _G.long:sub({len(o)+1},{len(o)+60000})",dm,60)
    assert len(o)==n,(len(o),n); s.lua("_G.long=nil return 1",dm); return o
if sys.argv[1]=="shape":
    b=long('''local m=game.ServerStorage.Mobs.Grunt:Clone() m.Name="Scuttler"
local E=game:GetService("EncodingService") local r=buffer.tostring(E:Base64Encode(game:GetService("SerializationService"):SerializeInstancesAsync({m}))) m:Destroy()''',"Edit")
    open(OUT+r"\Scuttler.rbxm","wb").write(base64.b64decode(b)); print("rbxm",len(b)*3//4)
    j=long('''local H=game:GetService("HttpService") local m=game.ServerStorage.Mobs.Grunt local base=m.PrimaryPart local o={base=base.Name,size={base.Size.X,base.Size.Y,base.Size.Z},parts={},joints={}}
local function r3(x) return math.round(x*1000)/1000 end local function cf(c) local t={c:GetComponents()} for i,x in t do t[i]=math.round(x*100000)/100000 end return t end
for _,p in m:GetDescendants() do
 if p:IsA("BasePart") then local q={name=p.Name,class=p.ClassName,at=cf(base.CFrame:ToObjectSpace(p.CFrame)),size={p.Size.X,p.Size.Y,p.Size.Z},color={p.Color.R,p.Color.G,p.Color.B},material=p.Material.Name,transparency=p.Transparency}
  if p:IsA("MeshPart") then local e=game:GetService("AssetService"):CreateEditableMeshAsync(p.MeshContent) local k,id=p.Size/p.MeshSize,{} q.v,q.f,q.c={},{},{} q.texture=p.TextureID
   for i,x in e:GetVertices() do local a=e:GetPosition(x)*k id[x]=i-1 q.v[i]={r3(a.X),r3(a.Y),r3(a.Z)} end
   for i,x in e:GetFaces() do local a=e:GetFaceVertices(x) q.f[i]={id[a[1]],id[a[2]],id[a[3]]} local c=Color3.new(1,1,1) local g=e:GetFaceColors(x) if g and g[1] and g[1]~=0 then c=e:GetColor(g[1]) or c end q.c[i]={r3(c.R),r3(c.G),r3(c.B)} end e:Destroy() end
  o.parts[#o.parts+1]=q
 elseif p:IsA("JointInstance") or p:IsA("WeldConstraint") then o.joints[#o.joints+1]={name=p.Name,class=p.ClassName,a=p.Part0 and p.Part0.Name,b=p.Part1 and p.Part1.Name,c0=p:IsA("JointInstance") and cf(p.C0) or nil,c1=p:IsA("JointInstance") and cf(p.C1) or nil} end end
local r=H:JSONEncode(o)''',"Edit")
    open(OUT+r"\scuttler_shape.json","w").write(j); d=json.loads(j); print(len(d["parts"]),"parts",len(d["joints"]),"joints",sum(len(p.get("f",[])) for p in d["parts"]),"triangles"); print([(p["name"],p["class"],p["material"],p.get("texture")) for p in d["parts"]])
else:
    o={}
    for a in sys.argv[2:]:
        n,f,t,*who=a.split(":"); who=who[0] if who else "scut"
        o[n]=json.loads(long(f'''local tk=_G.C.takes["{n}"] local e for _,x in tk.list do if x.name=="{who}" then e=x end end local o={{}} local tm=tk.times
for p,d in e.parts do local l={{}} local k=1 for t={f},{t},1/30 do while tm[k+1] and tm[k+1]<=t do k+=1 end local a,b=d.cf[k],d.cf[k+1] local c=a and (b and a:Lerp(b,math.clamp((t-tm[k])/(tm[k+1]-tm[k]),0,1)) or a) if c then local q={{c:GetComponents()}} for i,x in q do q[i]=math.round(x*10000)/10000 end l[#l+1]=q end end o[p.Name]=l end
local r=game:GetService("HttpService"):JSONEncode(o)''',"Client"))
        print(n,len(o[n]),"parts",{len(v) for v in o[n].values()},"frames")
    json.dump(o,open(OUT+r"\scuttler_moves.json","w"))
s.close()
