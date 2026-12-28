"""Drive Roblox Studio from the command line through the user's own Studio MCP server (%LOCALAPPDATA%/Roblox/mcp.bat).

  studio.py state                                   place name and Edit/Play mode
  studio.py run FILE.luau [Edit|Client|Server]      run a script and print what it returns
  studio.py shot OUT.png X,Y,Z LX,LY,LZ             one picture in Edit, camera at X,Y,Z looking at LX,LY,LZ
  studio.py film OUT.png SCENE T1,T2,...            pose a fight_engine scene at those clip times and photograph it
        [--vfx] [--angle DEG] [--cols N]            --vfx also plays the effects due then; T:AGE freezes them AGE seconds in
  Add --studio ID when several places are open.

Refuses to touch anything while the user is in Play. film puts every part back where it was.
Needs Python 3.9+; film and shot also need Pillow."""
import base64, io, json, math, os, queue, subprocess, sys, threading, time

sys.stdout.reconfigure(encoding="utf-8")


class Studio:
    def __init__(self, studio_id=None):
        cwd = os.path.join(os.environ["LOCALAPPDATA"], "Roblox")
        if not os.path.exists(os.path.join(cwd, "mcp.bat")):
            sys.exit("No %LOCALAPPDATA%\\Roblox\\mcp.bat: turn on the MCP server in Studio's Assistant settings first.")
        pipe = subprocess.PIPE
        self.p = subprocess.Popen(["cmd.exe", "/c", ".\\mcp.bat"], cwd=cwd, stdin=pipe, stdout=pipe, stderr=subprocess.DEVNULL)
        self.q, self.n = queue.Queue(), 0
        threading.Thread(target=lambda: [self.q.put(l) for l in self.p.stdout], daemon=True).start()
        # This older protocol version is deliberate: the server has refused newer ones.
        self.req("initialize", {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "local-client", "version": "1"}}, 40)
        self.send({"jsonrpc": "2.0", "method": "notifications/initialized"})
        self.id = studio_id or self.find()

    def send(self, m):
        self.p.stdin.write((json.dumps(m) + "\n").encode()); self.p.stdin.flush()

    def req(self, method, params, timeout=60):
        self.n += 1; me = self.n
        self.send({"jsonrpc": "2.0", "id": me, "method": method, "params": params})
        end = time.time() + timeout
        while True:
            try: m = json.loads(self.q.get(timeout=max(.1, end - time.time())))
            except queue.Empty: raise SystemExit(f"Studio did not answer {method} within {timeout}s")
            if m.get("id") == me and "method" not in m:
                if "error" in m: raise SystemExit(f"MCP error: {m['error']}")
                return m["result"]

    def find(self):
        text = self.req("tools/call", {"name": "list_roblox_studios", "arguments": {}})["content"][0]["text"]
        try: data = json.loads(text)
        except ValueError: raise SystemExit("Could not read the list of open places:\n" + text)
        places = data if isinstance(data, list) else next((v for v in data.values() if isinstance(v, list)), [])
        if len(places) != 1:
            raise SystemExit(f"{len(places)} places open; pick one with --studio ID:\n" + text)
        self.place = places[0]
        return places[0]["id"]

    def call(self, tool, timeout=60, **a):
        return self.req("tools/call", {"name": tool, "arguments": dict(a, studio_id=self.id)}, timeout)["content"]

    def lua(self, code, dm="Edit", timeout=60):
        return "\n".join(c["text"] for c in self.call("execute_luau", timeout, code=code, datamodel_type=dm) if c["type"] == "text")

    def mode(self):
        return self.call("get_studio_state")[0]["text"].splitlines()[0]

    def need_edit(self):
        if "Edit" not in self.mode(): sys.exit("The user is in Play. Nothing was touched; wait for them to stop.")

    def picture(self, cam, look):
        from PIL import Image
        for c in self.call("screen_capture", capture_id="r15", datamodel_type="Edit", camera_position=cam, look_at_position=look):
            if c["type"] != "image": continue
            im = Image.open(io.BytesIO(base64.b64decode(c["data"]))).convert("RGB")
            w, h = im.size
            if len(im.crop((0, 0, int(w * .85), h)).getcolors(1 << 24)) < 50:  # no sky, no floor: only the empty panel
                raise SystemExit("Studio is not drawing its 3D view (window minimised or covered, or another tab in front). Ask the user to bring it to the front.")
            return im
        raise SystemExit("Studio returned no picture.")

    def close(self):
        try: self.p.stdin.close(); self.p.wait(3)
        except Exception: self.p.kill()


# Stepping an Animator in Edit moves the parts for real, even on an anchored rig. Two things make it reversible:
# after every step put only the root back (the joints carry the rest along), and at the end step a clip whose poses
# are all identity. Resetting joint Transforms or part CFrames by hand does not work: the joints snap back.
SETUP = '''local scene = workspace:FindFirstChild("%(scene)s") if not scene then return "ERROR no Workspace.%(scene)s" end
local rs, short = game.ReplicatedStorage, ("%(scene)s"):gsub("Scene$", "")
local clips = rs:FindFirstChild("%(scene)sClips") or rs:FindFirstChild(short .. "Clips") if not clips then return "ERROR no ReplicatedStorage.%(scene)sClips" end
local names = { scene:GetAttribute("RigA") or "Attacker", scene:GetAttribute("RigB") or "Victim" }
for _, n in names do if #scene[n].Humanoid.Animator:GetPlayingAnimationTracks() > 0 then
	return "ERROR a track is already playing on " .. n .. ": the Animation Editor is probably open on it. Ask the user to close it." end end
for _, n in names do local r = scene[n]
	r.HumanoidRootPart:SetAttribute("__FilmRest", r.HumanoidRootPart.CFrame)
	local a = Instance.new("Animation") a.AnimationId = game:GetService("AnimationClipProvider"):RegisterAnimationClip(clips[n])
	local t = r.Humanoid.Animator:LoadAnimation(a) local c = os.clock()
	while t.Length == 0 and os.clock() - c < 5 do task.wait() end
	if t.Length == 0 then return "ERROR clip did not load for " .. n end
	t:Play(0) t:AdjustSpeed(0) end
return "ok"'''
POSE = '''local scene = workspace["%(scene)s"] local hips = {}
for _, n in { scene:GetAttribute("RigA") or "Attacker", scene:GetAttribute("RigB") or "Victim" } do local r = scene[n] local an = r.Humanoid.Animator
	local t = an:GetPlayingAnimationTracks()[1] t.TimePosition = math.min(%(t)f, t.Length - 0.02) an:StepAnimations(0)
	r.HumanoidRootPart.CFrame = r.HumanoidRootPart:GetAttribute("__FilmRest")
	table.insert(hips, r.LowerTorso.Position) end
local m = (hips[1] + hips[2]) / 2 return m.X .. "," .. m.Y .. "," .. m.Z .. "," .. (hips[1] - hips[2]).Magnitude'''
FX = '''local short = ("%(scene)s"):gsub("Scene$", "")
local src = game.ReplicatedStorage:FindFirstChild("%(scene)sVFX") or game.ReplicatedStorage:FindFirstChild(short .. "VFX") if not src then return "ERROR no %(scene)sVFX" end
local c = src:Clone() c.Name = "__FXPreview" c:FindFirstChildWhichIsA("Script"):Destroy() c.Parent = game.ReplicatedStorage
local Fx = require(c:FindFirstChildWhichIsA("ModuleScript")) local fx = Fx.new(workspace["%(scene)s"]) fx.sustain(%(t)f) local n = 0
for _, e in Fx.EVENTS do if e.t > %(t)f - 0.12 and e.t <= %(t)f + 0.02 then fx.burst(e.fx, fx.frame(e), e.scale) n += 1 end end
local w = os.clock() while os.clock() - w < %(age)f do task.wait() end
for _, g in { fx.host, workspace["%(scene)s"] } do for _, d in g:GetDescendants() do if d:IsA("ParticleEmitter") then d.TimeScale = 0 end end end
return n .. " fx"'''
FXOFF = '''for _, d in workspace["%(scene)s"]:GetDescendants() do if d.Name:sub(1, 3) == "FX_" then d:Destroy() end end
for _, h in workspace:GetChildren() do if h.Name:sub(-6) == "FXHost" then h:Destroy() end end
local c = game.ReplicatedStorage:FindFirstChild("__FXPreview") if c then c:Destroy() end return "ok"'''
RESTORE = '''local scene = workspace["%(scene)s"] local worst = 0
for _, n in { scene:GetAttribute("RigA") or "Attacker", scene:GetAttribute("RigB") or "Victim" } do local r = scene[n] local an, root = r.Humanoid.Animator, r.HumanoidRootPart
	local home = root:GetAttribute("__FilmRest") if not home then continue end
	for _, t in an:GetPlayingAnimationTracks() do t:Stop(0) end
	local js, kids = {}, {}
	for _, j in r:GetDescendants() do local a, b, c0, c1
		if j:IsA("AnimationConstraint") then a, b, c0, c1 = j.Attachment0.Parent, j.Attachment1.Parent, j.Attachment0.CFrame, j.Attachment1.CFrame
		elseif j:IsA("Motor6D") then a, b, c0, c1 = j.Part0, j.Part1, j.C0, j.C1 end
		if a then table.insert(js, { a, b, c0 * c1:Inverse() }) kids[a.Name] = kids[a.Name] or {} table.insert(kids[a.Name], b.Name) end end
	local seq = Instance.new("KeyframeSequence") seq.Loop = true
	for _, time in { 0, 1 } do local kf = Instance.new("Keyframe") kf.Time = time
		local function add(name, parent) local p = Instance.new("Pose") p.Name, p.Weight, p.Parent = name, 1, parent for _, k in kids[name] or {} do add(k, p) end end
		add("HumanoidRootPart", kf) kf.Parent = seq end
	local a = Instance.new("Animation") a.AnimationId = game:GetService("AnimationClipProvider"):RegisterAnimationClip(seq)
	local t = an:LoadAnimation(a) local c = os.clock() while t.Length == 0 and os.clock() - c < 5 do task.wait() end
	t.Priority = Enum.AnimationPriority.Action4 t:Play(0) t:AdjustSpeed(0) an:StepAnimations(0) root.CFrame = home
	t:Stop(0) task.wait(0.2) an:StepAnimations(0) root.CFrame = home
	worst = math.max(worst, (root.Position - home.Position).Magnitude)
	for _, j in js do worst = math.max(worst, ((j[1].CFrame * j[3]).Position - j[2].Position).Magnitude) end
	root:SetAttribute("__FilmRest", nil) end
return string.format("rigs restored, worst part offset %%.4f studs%%s", worst, if worst > 0.01 then " - NOT CLEAN: run the build script again" else "")'''


def film(st, out, scene, times, vfx, angle, cols):
    from PIL import Image, ImageDraw
    def go(template, **k):
        r = st.lua(template % dict(k, scene=scene))
        if r.startswith("ERROR") or "rror:" in r: raise SystemExit(r)
        return r
    st.need_edit()
    go(SETUP)
    shots = [tuple(float(x) for x in (t.split(":") + ["0.08"])[:2]) for t in times.split(",")]
    warm = 2 if vfx else 0  # textures are blank the first time they are drawn, so the first shots are thrown away
    ims = []
    try:
        for i, (t, age) in enumerate(shots[:1] * warm + shots):
            x, y, z, gap = map(float, go(POSE, t=t).strip().split(","))
            note = ""
            if vfx: note = go(FX, t=t, age=age).strip()
            d, a = (11 if vfx else 9) + gap * .75, math.radians(angle)
            im = st.picture([x + d * math.sin(a), y + 1.5, z + d * math.cos(a)], [x, y + .5, z])
            if vfx: go(FXOFF)
            if i < warm: continue
            w, h = im.size; k = min(w, int(h * 1.3))
            im = im.crop(((w - k) // 2, 0, (w - k) // 2 + k, h)).resize((468, 360))
            ImageDraw.Draw(im).text((6, 4), f"{t:.2f}s {note}", fill=(255, 255, 255))
            ims.append(im)
    finally:
        if vfx: st.lua(FXOFF % {"scene": scene})
        print(st.lua(RESTORE % {"scene": scene}).strip())
    sheet = Image.new("RGB", (468 * min(cols, len(ims)), 360 * (-(-len(ims) // cols))))
    for i, im in enumerate(ims): sheet.paste(im, ((i % cols) * 468, (i // cols) * 360))
    sheet.save(out); print(len(ims), "frames ->", out)


def main():
    a, o = sys.argv[1:], {"--studio": None, "--angle": "0", "--cols": "4"}
    for k in list(o):
        if k in a: i = a.index(k); o[k] = a[i + 1]; del a[i:i + 2]
    vfx = "--vfx" in a
    if vfx: a.remove("--vfx")
    if not a or a[0] not in ("state", "run", "shot", "film"): sys.exit(__doc__)
    st = Studio(o["--studio"])
    try:
        if a[0] == "state": print(getattr(st, "place", {}).get("name", st.id), "|", st.mode())
        elif a[0] == "run":
            dm = a[2] if len(a) > 2 else "Edit"
            if dm == "Edit": st.need_edit()
            print(st.lua(open(a[1], encoding="utf-8").read(), dm, 110))
        elif a[0] == "shot":
            st.need_edit(); st.picture(*[[float(v) for v in p.split(",")] for p in a[2:4]]).save(a[1]); print(a[1])
        else: film(st, a[1], a[2], a[3], vfx, float(o["--angle"]), int(o["--cols"]))
    finally: st.close()


if __name__ == "__main__": main()
