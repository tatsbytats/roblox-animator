# python install_place.py PLACE_ID PULLED_DIR NEW_DIR CLIPS.bin EXPECTED.json [clips|scripts]  (env STUDIO = that place's Studio)
# Puts the scripts of port_place.py, the shared enemy modules and the clips into another place. Writes nothing if a script changed since it was pulled.
import os, sys, json, base64
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
place, old, new, pack, want, part = sys.argv[1:7]
s = Studio(os.environ["STUDIO"])
def go(code, t=55):
    r = s.lua(f"assert(game.PlaceId == {place}, 'another place')\n" + code, "Edit", t).strip()
    if not r.startswith("ok"): sys.exit("STOPPED: " + r[:900])
    return r
def h(t):
    x = 5381
    for c in t.encode(): x = (x * 33 + c) % 4294967296
    return x
def rd(p): return open(p, encoding="utf-8", newline="").read().replace("\r\n", "\n")
HASH = 'local function hash(t) t = t:gsub("\\r\\n", "\\n") local x = 5381 for i = 1, #t do x = (x * 33 + t:byte(i)) % 4294967296 end return x end\n'
def send(box, name, data):
    b = base64.b64encode(data).decode()
    for i in range(0, len(b), 90000):
        go(f"local v = Instance.new('StringValue') v.Name = '{name}_{i // 90000:03d}' v.Value = '{b[i:i + 90000]}' v.Parent = game.ServerStorage.{box} return 'ok'")
def box(n): go(f"local f = game.ServerStorage:FindFirstChild('{n}') if f then f:Destroy() end f = Instance.new('Folder') f.Name, f.Archivable, f.Parent = '{n}', false, game.ServerStorage return 'ok'")
JOIN = '''local E = game:GetService("EncodingService")
local function joined(box, name)
	local parts = {} for _, v in box:GetChildren() do if v.Name:match("^(.*)_%d+$") == name then table.insert(parts, v) end end
	table.sort(parts, function(a, b) return a.Name < b.Name end)
	local t = {} for _, v in parts do table.insert(t, v.Value) end
	return E:Base64Decode(buffer.fromstring(table.concat(t)))
end
'''
if part == "clips":
    box("ClipDraft"); send("ClipDraft", "clips", open(pack, "rb").read())
    exp = json.load(open(want)); names = json.load(open(pack.replace("clips_", "need_").replace(".bin", ".json")))
    print(go(JOIN + '''local box, live, CH = game.ServerStorage.ClipDraft, game.ReplicatedStorage.MovementClips, game:GetService("ChangeHistoryService")
local all = game:GetService("SerializationService"):DeserializeInstancesAsync(E:DecompressBuffer(joined(box, "clips"), Enum.CompressionAlgorithm.Zstd))
box:Destroy()
local rec, put, skip, real = CH:TryBeginRecording("Our clips"), 0, 0, {}
for _, c in all do
	local was = live:FindFirstChild(c.Name)
	if was then -- there already: only when a pose really is another one
		local a, b, most = was:GetDescendants(), c:GetDescendants(), 0
		if #a ~= #b then most = 99 else
			for i, x in a do local y = b[i] if x:IsA("Pose") and y:IsA("Pose") and x.Name == y.Name then local d = x.CFrame:ToObjectSpace(y.CFrame) local _, g = d:ToAxisAngle() most = math.max(most, d.Position.Magnitude, math.abs(g), math.abs(x.Weight - y.Weight)) elseif x.Name ~= y.Name then most = 98 end end
		end
		if most < 0.001 and was:GetAttribute("AssetId") == c:GetAttribute("AssetId") then skip += 1 continue end
		table.insert(real, c.Name .. (" %.4f"):format(most))
		was:Destroy()
	end
	c.Parent = live put += 1
end
if rec then CH:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
return ("ok put %d, the same already %d, really different: %s, now %d clips"):format(put, skip, table.concat(real, ", "), #live:GetChildren())'''))
else:
    E = "../enemies/"
    L, P, V = "game.ReplicatedStorage.Saltline", "game.StarterPlayer.StarterPlayerScripts", "game.ServerScriptService"
    where = {"Ragdolls": L, "Config": L, "Sounds": L, "SaltlineMobs": P, "SaltlineMobShots": P, "SaltlineKit": P, "SaltlineClient": P, "SaltlineMobFights": V, "SaltlineRoam": V, "SaltlineServer": V, "MovementAnimations": "game.StarterPlayer.StarterCharacterScripts"}
    mods = ["BugTools", "AcidFX", "GasFX", "DeflectFX"] + [n + "Moves" for n in ("Nipper", "Scyther", "Leaper", "Spitter", "Ramhorn", "Buzzer", "Puffer", "Gloomwing", "Broodmaw")]
    box("PortDraft"); rows = []
    main = json.load(open(want))   # what the main place holds: name -> "hash length class"
    for n in mods:
        t = rd(f"{os.path.dirname(old)}/ma/{n}.luau") if n == "DeflectFX" else rd(f"{E}{n}.luau")
        assert int(main["ReplicatedStorage.Saltline." + n].split()[0], 16) == h(t), n + " on disk is not what the main place has"
        send("PortDraft", n, t.encode()); rows.append(f'{{ "{n}", {L}, 0, {h(t)} }}')
    for n, w in where.items():
        a, b = rd(f"{old}/{n}.luau"), rd(f"{new}/{n}.luau")
        if a != b: send("PortDraft", n, b.encode()); rows.append(f'{{ "{n}", {w}, {h(a)}, {h(b)} }}')
    print(go(HASH + JOIN + "local ALL = { " + ", ".join(rows) + ''' }
local box, SE, CH = game.ServerStorage.PortDraft, game:GetService("ScriptEditorService"), game:GetService("ChangeHistoryService")
local text = {}
for _, r in ALL do
	local d = r[2]:FindFirstChild(r[1])
	if d and hash(d.Source) ~= r[3] and hash(d.Source) ~= r[4] then box:Destroy() return r[1] .. " was changed by somebody else: nothing put in" end
	if not d and r[3] ~= 0 then box:Destroy() return r[1] .. " is missing: nothing put in" end
	text[r[1]] = buffer.tostring(joined(box, r[1]))
	if hash(text[r[1]]) ~= r[4] then box:Destroy() return r[1] .. " arrived broken: nothing put in" end
end
box:Destroy()
local rec = CH:TryBeginRecording("Our animations from the main place")
for _, r in ALL do
	local d = r[2]:FindFirstChild(r[1])
	if d then SE:UpdateSourceAsync(d, function() return text[r[1]] end)
	else d = Instance.new("ModuleScript") d.Name, d.Source, d.Parent = r[1], text[r[1]], r[2] end
end
if rec then CH:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
local bad = {} for _, r in ALL do if hash(r[2][r[1]].Source) ~= r[4] then table.insert(bad, r[1]) end end
return "ok " .. #ALL .. " scripts in, wrong: " .. table.concat(bad, ", ")'''))
s.close()
