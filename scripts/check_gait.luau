-- Measures a walk or run clip. Read-only: it does the kinematics itself and changes nothing. Edit the three lines below.
local CLIP = game.ReplicatedStorage.MovementClips.Run       -- a KeyframeSequence
local RIG = workspace.AnimationLineup.Rig_Run               -- any R15 rig standing in its rest pose, for bone lengths
local SPEED = CLIP:GetAttribute("AuthoredSpeed") or 16      -- ground speed in studs/s the clip was made for

local joints, order = {}, { "LowerTorso", "UpperTorso", "Head" }
for _, s in { "Left", "Right" } do for _, n in { "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot" } do table.insert(order, s .. n) end end
for _, j in RIG:GetDescendants() do
	if j:IsA("AnimationConstraint") then joints[j.Attachment1.Parent.Name] = { j.Attachment0.Parent.Name, j.Attachment0.CFrame, j.Attachment1.CFrame }
	elseif j:IsA("Motor6D") then joints[j.Part1.Name] = { j.Part0.Name, j.C0, j.C1 } end
end
local keys = CLIP:GetKeyframes()
table.sort(keys, function(a, b) return a.Time < b.Time end)
local T, P, W = keys[#keys].Time, {}, {}
for i, k in keys do
	P[i], W[i] = {}, { HumanoidRootPart = CFrame.new(0, RIG.Humanoid.HipHeight + 1, 0) }
	for _, p in k:GetDescendants() do if p:IsA("Pose") then P[i][p.Name] = p.CFrame end end
	for _, n in order do local j = joints[n] W[i][n] = W[i][j[1]] * j[2] * (P[i][n] or CFrame.identity) * j[3]:Inverse() end
end
local out = { string.format("%s: %.2f s, %d keys, at %.0f studs/s", CLIP.Name, T, #keys, SPEED) }

-- feet: height of the sole, sliding while down, share of the cycle in the air
local half = RIG.LeftFoot.Size / 2
local function low(cf) return cf.Y - math.abs(cf.RightVector.Y) * half.X - math.abs(cf.UpVector.Y) * half.Y - math.abs(cf.LookVector.Y) * half.Z end
local lowest, slide, air = math.huge, 0, 0
for i = 1, #keys do
	local down = false
	for _, n in { "LeftFoot", "RightFoot" } do
		local y = low(W[i][n]) lowest = math.min(lowest, y)
		if y < 0.05 then down = true end
		-- slip: only sole points that touch the floor in both frames count, so a rolling or lifting foot is not blamed
		if i > 1 then
			local dt = keys[i].Time - keys[i-1].Time
			for _, z in { -half.Z, 0, half.Z } do
				local now, before = W[i][n] * Vector3.new(0, -half.Y, z), W[i-1][n] * Vector3.new(0, -half.Y, z)
				if now.Y < 0.012 and before.Y < 0.012 then slide = math.max(slide, math.abs((now.Z - before.Z) / dt - SPEED)) end
			end
		end
	end
	if i < #keys and not down then air += (keys[i+1].Time - keys[i].Time) / T end
end
table.insert(out, string.format("lowest sole %.2f studs (below about -0.1 sinks into the floor) | worst planted-foot slip %.1f studs/s | airborne %.0f%% of the cycle", lowest, slide, air * 100))

-- tempo: when each limb is furthest forward (first harmonic), as a fraction of the cycle
local phase, lift, back = {}, 0, 0
for _, n in { "LeftUpperLeg", "RightUpperLeg", "LeftUpperArm", "RightUpperArm" } do
	local c, s = 0, 0
	for i = 1, #keys - 1 do
		local d = -W[i][n].UpVector local angle, ph = math.atan2(-d.Z, -d.Y), 2 * math.pi * keys[i].Time / T
		c += angle * math.cos(ph) s += angle * math.sin(ph)
		if n:find("Leg") then lift, back = math.max(lift, math.deg(angle)), math.min(back, math.deg(angle)) end
	end
	phase[n] = (math.atan2(s, c) / (2 * math.pi)) % 1
end
local function gap(a, b) return (phase[a] - phase[b] + 0.5) % 1 - 0.5 end
table.insert(out, string.format("arm against opposite leg: R %+.2f, L %+.2f of a cycle (0 = on the beat, beyond 0.05 looks off-tempo)", gap("RightUpperArm", "LeftUpperLeg"), gap("LeftUpperArm", "RightUpperLeg")))
table.insert(out, string.format("thigh swing: %.0f deg forward (about 70 for a run, 90 is high-knees), %.0f deg back", lift, -back))

-- joints: sudden changes, wrong-way bends, loop seam
local pop, where, bad, seam = 0, "", 0, 0
local function turn(a, b) local _, x = (a.Rotation:Inverse() * b.Rotation):ToAxisAngle() return math.deg(math.abs(x)) end
for i = 1, #keys do
	for _, s in { "Left", "Right" } do
		if math.deg((P[i][s .. "LowerLeg"]:ToEulerAnglesXYZ())) > 1 then bad += 1 end
		if math.deg((P[i][s .. "LowerArm"]:ToEulerAnglesXYZ())) < -1 then bad += 1 end
	end
	if i > 1 and i < #keys then for _, n in order do
		local d = math.abs(turn(P[i][n], P[i+1][n]) - turn(P[i-1][n], P[i][n]))
		if d > pop then pop, where = d, string.format("%s at %.2f s", n, keys[i].Time) end
	end end
end
for _, n in order do seam = math.max(seam, (W[1][n].Position - W[#keys][n].Position).Magnitude) end
table.insert(out, string.format("biggest jolt between frames %.0f deg (%s) | backwards knees or elbows on %d frames | loop seam %.3f studs", pop, where, bad, seam))
return table.concat(out, "\n")
