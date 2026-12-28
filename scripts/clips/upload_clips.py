# python upload_clips.py "NameA,NameB"  : uploads clips of ReplicatedStorage.MovementClips for the GROUP that owns the game, links them (AssetId attribute), notes the ids in IDS_JSON
# env: STUDIO (Studio id), PLACE_ID, GROUP_ID, IDS_JSON (default asset_ids.json). For a game owned by a user, leave CreatorId and CreatorType out.
# After it: run grant.py, then the user publishes. Uploading needs the user's yes. Start with one clip and check that it plays.
import os, sys, json
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from studio import Studio
names = sys.argv[1].split(",")
s = Studio(os.environ["STUDIO"])
print(s.lua('''assert(game.PlaceId == @PLACE@)
local AS, o, live = game:GetService("AssetService"), {}, game.ReplicatedStorage.MovementClips
local GROUP = @GROUP@
assert(game.CreatorType == Enum.CreatorType.Group and game.CreatorId == GROUP, "Studio does not show the group as the owner: open the place again")
local function plain(c) local k = c:Clone() for _, d in k:GetDescendants() do if d.Name == "Handle" then d:Destroy() end end return k end
local left, bad = 0, 0
for _, n in {%s} do
	local c = live[n]
	if c:GetAttribute("AssetId") then table.insert(o, n .. " already has one") continue end
	left += 1
	task.spawn(function()
		local ok, res, id = pcall(function() return AS:CreateAssetAsync(plain(c), Enum.AssetType.Animation, { Name = "Game " .. c.Name, Description = "Player animation", CreatorId = GROUP, CreatorType = Enum.AssetCreatorType.Group }) end)
		if ok and res == Enum.CreateAssetResult.Success then c:SetAttribute("AssetId", "rbxassetid://" .. id) else bad += 1 table.insert(o, c.Name .. " " .. tostring(res) .. " " .. tostring(id)) end
		left -= 1
	end)
	task.wait(0.4)
end
local t = os.clock() while left > 0 and os.clock() - t < 80 do task.wait(0.5) end
table.insert(o, "left " .. left .. " failed " .. bad) return table.concat(o, "\\n")'''.replace("@PLACE@", os.environ["PLACE_ID"]).replace("@GROUP@", os.environ["GROUP_ID"]) % ",".join('"%s"' % n for n in names), "Edit", 110))
j = s.lua('local o = {} for _, c in game.ReplicatedStorage.MovementClips:GetChildren() do if c:IsA("PackageLink") then continue end o[c.Name] = c:GetAttribute("AssetId") or "" end return game:GetService("HttpService"):JSONEncode(o)', "Edit", 30)
ids = json.loads(j[j.index("{"):j.rindex("}") + 1]); print("clips", len(ids), "without an id", [k for k, v in ids.items() if not v])
P = os.environ.get("IDS_JSON", "asset_ids.json"); old = json.load(open(P)) if os.path.exists(P) else {}
for k, v in ids.items():
    if v: old[k] = v
json.dump(dict(sorted(old.items())), open(P, "w"), indent=1)
print("ASSETS", json.dumps([int(ids[n].split("//")[1]) for n in names if ids[n]])); s.close()
