# python install_draws.py PLACE_ID  (env STUDIO)  : the 14 short melee draws into a place: the clips and the edits of wire_draws.py on top of the
# place's own live scripts. Run install_aid.py first. Run again it changes only what is not in yet. The scripts as they were go to live/draws_PLACE/.
import os, sys, base64
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
import wire_draws
place = sys.argv[1]; s = Studio(os.environ["STUDIO"]); keep = f"live/draws_{place}"; os.makedirs(keep, exist_ok=True)
def go(code, t=50):
    r = s.lua(f"assert(game.PlaceId == {place}, 'another place')\n" + code, "Edit", t).strip()
    if not r.startswith("ok"): sys.exit("STOPPED: " + r[:900])
    return r[2:].lstrip(" ")
def h(t):
    x = 5381
    for c in t.encode(): x = (x * 33 + c) % 4294967296
    return x
HASH = 'local function hash(t) t = t:gsub("\\r\\n", "\\n") local x = 5381 for i = 1, #t do x = (x * 33 + t:byte(i)) % 4294967296 end return x end\n'
WHERE = {"MovementAnimations": "game.StarterPlayer.StarterCharacterScripts", "SaltlineSounds": "game.StarterPlayer.StarterPlayerScripts", "SaltlineKit": "game.StarterPlayer.StarterPlayerScripts"}
CLIPS = "Breakwater Katana Machete Kukri Butterfly Knife Karambit Tomahawk Baton Bat Crowbar Axe Shovel Blunt".split()
rows, text = [], {}
for n, w in WHERE.items():
    if n in os.environ.get("SKIP", "").split(","): print(n, "left for later"); continue
    have = go(f'return "ok " .. #{w}["{n}"].Source'); size = int(have); src = b""
    for i in range(1, size + 1, 60000): src += base64.b64decode(go(f'return "ok " .. buffer.tostring(game:GetService("EncodingService"):Base64Encode(buffer.fromstring({w}["{n}"].Source:sub({i}, {i + 59999}))))'))
    src = src.decode().replace("\r\n", "\n"); open(f"{keep}/{n}.luau", "w", encoding="utf-8", newline="").write(src)
    if n == "SaltlineSounds" and "CombatKnife = {" not in src: print(n, "older: one DrawBlade sound as any melee weapon comes out, nothing to move"); continue
    new = wire_draws.wire(n, src)
    print(n, size, "edits" if new else "in already")
    if new: text[n] = new; rows.append((n, w, "", h(src), h(new)))
go("local f = game.ServerStorage:FindFirstChild('DrawDraft') if f then f:Destroy() end f = Instance.new('Folder') f.Name, f.Archivable, f.Parent = 'DrawDraft', false, game.ServerStorage return 'ok'")
def send(name, data):
    b = base64.b64encode(data).decode()
    for i in range(0, len(b), 90000): go(f"local v = Instance.new('StringValue') v.Name = '{name}_{i // 90000:03d}' v.Value = '{b[i:i + 90000]}' v.Parent = game.ServerStorage.DrawDraft return 'ok'")
send("clips", open("port/clips_draws.bin", "rb").read())
for n, t in text.items(): send(n, t.encode())
ALL = ", ".join(f'{{ "{n}", {w}, "{c}", {a}, {b} }}' for n, w, c, a, b in rows)
print(go(HASH + "local ALL = { " + ALL + """ }
local E, SE, CH, box = game:GetService("EncodingService"), game:GetService("ScriptEditorService"), game:GetService("ChangeHistoryService"), game.ServerStorage.DrawDraft
local function joined(name)
	local parts = {} for _, v in box:GetChildren() do if v.Name:match("^(.*)_%d+$") == name then table.insert(parts, v) end end
	table.sort(parts, function(a, b) return a.Name < b.Name end)
	local t = {} for _, v in parts do table.insert(t, v.Value) end
	return E:Base64Decode(buffer.fromstring(table.concat(t)))
end
local text, live = {}, game.ReplicatedStorage.MovementClips
local clips = game:GetService("SerializationService"):DeserializeInstancesAsync(E:DecompressBuffer(joined("clips"), Enum.CompressionAlgorithm.Zstd))
for _, r in ALL do
	local d = r[2]:FindFirstChild(r[1])
	if d and r[3] == "" and hash(d.Source) ~= r[4] then box:Destroy() return r[1] .. " was changed by somebody else: nothing put in" end
	text[r[1]] = buffer.tostring(joined(r[1]))
	if hash(text[r[1]]) ~= r[5] then box:Destroy() return r[1] .. " arrived broken: nothing put in" end
end
box:Destroy()
local rec = CH:TryBeginRecording("Short melee draws")
for _, c in clips do local was = live:FindFirstChild(c.Name) if was then was:Destroy() end c.Parent = live end
for _, r in ALL do
	local d = r[2]:FindFirstChild(r[1])
	if d then SE:UpdateSourceAsync(d, function() return text[r[1]] end) else d = Instance.new(r[3]) d.Name, d.Source, d.Parent = r[1], text[r[1]], r[2] end
end
if rec then CH:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
local bad = {} for _, r in ALL do if hash(r[2][r[1]].Source) ~= r[5] then table.insert(bad, r[1]) end end
local ids = {} for _, n in { """ + ", ".join(f'"{c}Draw"' for c in CLIPS) + """ } do if not live[n]:GetAttribute("AssetId") then table.insert(ids, n) end end
return "ok " .. #ALL .. " scripts in, wrong: " .. table.concat(bad, ", ") .. " | draws without an id: " .. #ids .. " | clips now " .. #live:GetChildren()"""))
s.close()
