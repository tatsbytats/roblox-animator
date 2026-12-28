# python install_aid.py PLACE_ID  (env STUDIO)  : bandage and medkit into a place: the four clips, AidProps, SaltlineAidShow and the edits of wire_aid.py
# on top of the place's own live scripts. Run again it changes only what is not in yet. The scripts as they were go to live/aid_PLACE/.
import os, sys, base64
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
import wire_aid
place = sys.argv[1]; s = Studio(os.environ["STUDIO"]); keep = f"live/aid_{place}"; os.makedirs(keep, exist_ok=True)
def go(code, t=50):
    r = s.lua(f"assert(game.PlaceId == {place}, 'another place')\n" + code, "Edit", t).strip()
    if not r.startswith("ok"): sys.exit("STOPPED: " + r[:900])
    return r[2:].lstrip(" ")
def h(t):
    x = 5381
    for c in t.encode(): x = (x * 33 + c) % 4294967296
    return x
HASH = 'local function hash(t) t = t:gsub("\\r\\n", "\\n") local x = 5381 for i = 1, #t do x = (x * 33 + t:byte(i)) % 4294967296 end return x end\n'
WHERE = {"MovementAnimations": "game.StarterPlayer.StarterCharacterScripts", "SaltlineGear": "game.StarterPlayer.StarterPlayerScripts", "SaltlineBots": "game.ServerScriptService"}
rows, text = [], {}
for n, w in WHERE.items():
    have = go(f'return "ok " .. #{w}["{n}"].Source'); size = int(have); src = b""
    for i in range(1, size + 1, 60000): src += base64.b64decode(go(f'return "ok " .. buffer.tostring(game:GetService("EncodingService"):Base64Encode(buffer.fromstring({w}["{n}"].Source:sub({i}, {i + 59999}))))'))
    src = src.decode().replace("\r\n", "\n"); open(f"{keep}/{n}.luau", "w", encoding="utf-8", newline="").write(src)
    new = wire_aid.wire(n, src)
    print(n, size, "edits" if new else "in already")
    if new: text[n] = new; rows.append((n, w, "", h(src), h(new)))
for n, w, c, f in (("AidProps", "game.ReplicatedStorage.Saltline", "ModuleScript", "../effects/aid_props.luau"), ("SaltlineAidShow", "game.StarterPlayer.StarterPlayerScripts", "LocalScript", "../effects/aid_show.client.luau")):
    text[n] = open(f, encoding="utf-8", newline="").read().replace("\r\n", "\n"); rows.append((n, w, c, 0, h(text[n])))
go("local f = game.ServerStorage:FindFirstChild('AidDraft') if f then f:Destroy() end f = Instance.new('Folder') f.Name, f.Archivable, f.Parent = 'AidDraft', false, game.ServerStorage return 'ok'")
def send(name, data):
    b = base64.b64encode(data).decode()
    for i in range(0, len(b), 90000): go(f"local v = Instance.new('StringValue') v.Name = '{name}_{i // 90000:03d}' v.Value = '{b[i:i + 90000]}' v.Parent = game.ServerStorage.AidDraft return 'ok'")
send("clips", open("port/clips_aid.bin", "rb").read())
for n, t in text.items(): send(n, t.encode())
ALL = ", ".join(f'{{ "{n}", {w}, "{c}", {a}, {b} }}' for n, w, c, a, b in rows)
print(go(HASH + "local ALL = { " + ALL + """ }
local E, SE, CH, box = game:GetService("EncodingService"), game:GetService("ScriptEditorService"), game:GetService("ChangeHistoryService"), game.ServerStorage.AidDraft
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
local rec = CH:TryBeginRecording("Bandage and medkit")
for _, c in clips do local was = live:FindFirstChild(c.Name) if was then was:Destroy() end c.Parent = live end
for _, r in ALL do
	local d = r[2]:FindFirstChild(r[1])
	if d then SE:UpdateSourceAsync(d, function() return text[r[1]] end) else d = Instance.new(r[3]) d.Name, d.Source, d.Parent = r[1], text[r[1]], r[2] end
end
if rec then CH:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
local bad = {} for _, r in ALL do if hash(r[2][r[1]].Source) ~= r[5] then table.insert(bad, r[1]) end end
local ids = {} for _, n in { "Bandage", "BandageProne", "Medkit", "MedkitProne" } do table.insert(ids, n .. " " .. tostring(live[n]:GetAttribute("AssetId"))) end
return "ok " .. #ALL .. " scripts in, wrong: " .. table.concat(bad, ", ") .. " | " .. table.concat(ids, ", ") .. " | clips now " .. #live:GetChildren()"""))
s.close()
