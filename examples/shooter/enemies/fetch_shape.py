# Reads an enemy's meshes from the place in pieces (a big one doesn't fit in one answer) into the cache draw_mob.py uses. python fetch_shape.py KIND
import os, sys, json
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
KIND = sys.argv[1]; SCR = os.environ["SCR"]
s = Studio(os.environ.get("STUDIO"))
names = json.loads(s.lua(f'local o = {{}} for _, d in game.ServerStorage.Mobs.{KIND}:GetDescendants() do if d:IsA("MeshPart") then table.insert(o, d.Name) end end return game:GetService("HttpService"):JSONEncode(o)', "Edit", 30))
shape = {}
for n in names:
    text, at = "", 1
    while True:
        r = s.lua(f'''local p = game.ServerStorage.Mobs.{KIND}:FindFirstChild("{n}", true)
local e = game:GetService("AssetService"):CreateEditableMeshAsync(p.MeshContent)
local k, v, id, f, c = p.Size / p.MeshSize, {{}}, {{}}, {{}}, {{}}
for i, x in e:GetVertices() do local a = e:GetPosition(x) * k id[x] = i - 1 table.insert(v, {{ ("%.2f"):format(a.X), ("%.2f"):format(a.Y), ("%.2f"):format(a.Z) }}) end
for _, x in e:GetFaces() do local a = e:GetFaceVertices(x) table.insert(f, {{ id[a[1]], id[a[2]], id[a[3]] }})
	local col = Color3.new(1, 1, 1) local ids = e:GetFaceColors(x) if ids and ids[1] and ids[1] ~= 0 then col = e:GetColor(ids[1]) or col end
	table.insert(c, col:ToHex()) end
e:Destroy()
local t = game:GetService("HttpService"):JSONEncode({{ v = v, f = f, c = c, neon = p.Material == Enum.Material.Neon, col = {{ p.Color.R * 255, p.Color.G * 255, p.Color.B * 255 }} }})
return #t .. "|" .. t:sub({at}, {at + 89999})''', "Edit", 40)
        full, part = r.split("|", 1); text += part; at += 90000
        if at > int(full): break
    d = json.loads(text)
    d["v"] = [[float(x) for x in p] for p in d["v"]]; d["c"] = [[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in d["c"]]
    shape[n] = d
s.close(); json.dump(shape, open(f"{SCR}/{KIND}_shape.json", "w")); print(len(shape), "meshes,", sum(len(d["f"]) for d in shape.values()), "faces")
