# python compare_places.py PLACE_ID : what the open place has, against notes of another place made with the same query (main_now.json = {script path: 'hash length class'},
# main_clips.json = {clip: [.., .., AssetId]}, need_all.json = clips in the pack). Names are those of the shooter example: change them for another game
import os,sys,json
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from studio import Studio
s=Studio(os.environ["STUDIO"])
r=s.lua(f'''assert(game.PlaceId == {sys.argv[1]}, "another place")
local o = {{}}
for _, s in {{ "ReplicatedStorage", "ServerScriptService", "StarterPlayer", "StarterGui", "ReplicatedFirst", "ServerStorage" }} do
	for _, d in game:GetService(s):GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			local t, h = d.Source:gsub("\\r\\n", "\\n"), 5381
			for i = 1, #t do h = (h * 33 + t:byte(i)) % 4294967296 end
			o[d:GetFullName()] = ("%08x %d %s"):format(h, #t, d.ClassName)
		end
	end
	task.wait()
end
local c = {{}} for _, x in game.ReplicatedStorage.MovementClips:GetChildren() do c[x.Name] = x:GetAttribute("AssetId") or "" end
local m = {{}} local f = game.ServerStorage:FindFirstChild("Mobs") if f then for _, x in f:GetChildren() do table.insert(m, x.Name) end table.sort(m) end
return game:GetService("HttpService"):JSONEncode({{ o, c, m }})''',"Edit",55); s.close()
b,c,mobs=json.loads(r); a=json.load(open("main_now.json")); mc=json.load(open("main_clips.json"))
print("mobs:"," ".join(mobs) or "no Mobs folder"); print("clips",len(c),"missing",len([k for k in mc if k not in c]),"other id",[k for k in mc if k in c and c[k]!=mc[k][2]],"only here",[k for k in c if k not in mc])
need=set(json.load(open("need_all.json"))); print("missing clips not in the pack:",[k for k in mc if k not in c and k not in need])
for k in sorted(set(a)|set(b)):
    if k.startswith("#"): continue
    x,y=a.get(k),b.get(k)
    if x!=y: print("DIFF " if x and y else "MAIN " if x else "HERE ",k.replace("ReplicatedStorage.Saltline.","RS.").replace("StarterPlayer.StarterPlayerScripts.","SPS."),"|",(x or "-")[:15],"|",(y or "-")[:15])
print("same",sum(1 for k in a if a.get(k)==b.get(k)))
