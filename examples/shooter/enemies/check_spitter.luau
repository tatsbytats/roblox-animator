-- measured in Edit on a copy that is thrown away again: every figure, 60 times a second, for its whole round
local area = workspace.AnimationFloor
local top = area.Floor.Position + Vector3.new(0, area.Floor.Size.Y / 2, 0)
local box = Instance.new("Folder")
local function mod(n, s) local f, e = loadstring(s) assert(f, n .. ": " .. tostring(e)) local m = Instance.new("ModuleScript") m.Name, m.Source, m.Parent = n, s, box return m end
mod("MobTools", MOBTOOLS) mod("BugTools", BUGTOOLS)
local B = require(box.BugTools) local place = B.place function B.place(leg, pose, spot, ...) leg.spot = spot return place(leg, pose, spot, ...) end
local Moves, Figures = require(mod("Moves", MOVES)), require(mod("Figures", FIGURES))
assert(loadstring(RAGDOLLS), "ragdolls")
local lib = Instance.new("Folder")
for _, x in game.ReplicatedStorage.Saltline:GetChildren() do if x:IsA("ModuleScript") then x:Clone().Parent = lib end end
local rules = require(lib.Config)
local footing = RaycastParams.new()
footing.FilterType, footing.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { area.Floor }
local puffs = 0
Moves.setup({ footing = footing, puff = function() puffs += 1 end })
-- points of its shape, seen from each part
local mob, AS, shape = game.ServerStorage.Mobs.Spitter, game:GetService("AssetService"), {}
for _, p in mob:GetDescendants() do
	if p:IsA("MeshPart") and (p.Name == "Head" or p.Name:find("Jaw") or p.Name == "Body" or p.Name == "Abdomen" or p.Name == "Core") then
		local e, k, l = AS:CreateEditableMeshAsync(p.MeshContent), p.Size / p.MeshSize, {}
		for i, id in e:GetVertices() do if i % 3 == 0 then table.insert(l, e:GetPosition(id) * k) end end
		shape[p.Name] = l
		e:Destroy()
	end
end
local out, DT = {}, 1 / 60
for _, def in Figures.LIST do
	if ONLY and not ONLY:find(def.Name) then continue end
	local m = mob:Clone()
	for _, d in m:GetDescendants() do if d:IsA("Humanoid") or d:IsA("LuaSourceContainer") then d:Destroy() end end
	local f = Figures.new(m, def, top, rules)
	local r, last, bad, most, mostAt, low, lowAt, miss, missAt, slide, slides = f.r, {}, 0, 0, "", 99, "", 0, "", 0, 0
	local spots, line, took = {}, {}, 0
	puffs = 0
	for i = 1, (LONG or 21) * 60 do
		if Figures.tick(f, DT) == "dies" then f.into = 0 end
		local s = os.clock()
		Moves.step(r, DT)
		took += os.clock() - s
		local at = {}
		local function where(name)
			if name == "HumanoidRootPart" then return CFrame.identity end
			if not at[name] then local j = r.joints[name] at[name] = where(j.Part0.Name) * j.C0 * j.Transform * j.C1:Inverse() end
			return at[name]
		end
		for name, j in r.joints do
			local c = j.Transform
			if c ~= c or c.Position.Magnitude > 20 then bad += 1 end
			if last[name] and i > 30 then
				local _, a = (last[name]:Inverse() * c):ToAxisAngle()
				a = math.deg(math.abs(a))
				if a > 30 then table.insert(line, ("  %.2f %s %.0f deg"):format(f.into, name, a)) end
				if a > most then most, mostAt = a, ("%s at %.2f"):format(name, f.into) end
			end
			last[name] = c
		end
		if i % 2 == 0 and i > 30 then for name, l in shape do
			local c = where(name)
			for _, p in l do local y = (c * p).Y - r.floor if y < low then low, lowAt = y, ("%s at %.2f"):format(name, f.into) end end
		end end
		-- does the end of each leg get to its spot, and does a foot that is down stay there
		for k, leg in r.legs do
			local up = where(leg.thigh.Parent.Name)
			local pose = r.joints.Body.C0 * r.joints.Body.Transform * r.joints.Body.C0:Inverse()
			local far = ((pose * leg.frame).Position - leg.spot).Magnitude - (leg.a + leg.b)
			local down = leg.spot.Y - r.floor < 0.05
			if down and far > miss and i > 30 then miss, missAt = far, ("row %d at %.2f"):format(leg.row, f.into) end
			local w = r.base.CFrame * leg.spot
			if down and spots[k] and i > 60 and (r.gallop or 0) > 0.95 then
				local d = ((w - spots[k]) * Vector3.new(1, 0, 1)).Magnitude * 60
				slide += d slides += 1
			end
			spots[k] = down and w or nil
		end
		if TRACE and f.into >= TRACE[1] and f.into < TRACE[2] and i % TRACE[3] == 0 and i > 60 then
			local tip = where("Head") * shape.Head[1]
			local horn = Vector3.new(0, 0, 0)
			for _, p in shape.Head do local w = where("Head") * p if w.Z < horn.Z then horn = w end end
			table.insert(line, ("%.2f body x%.0f y%.1f z%.1f horn %.1f,%.1f gallop%.1f fast%.0f stun%.1f"):format(f.into, r.trunk.at.x, r.trunk.at.up, r.trunk.at.back, horn.Y - r.floor, horn.Z, r.gallop or 0, r.swift.Magnitude, r.stun))
		end
	end
	table.insert(out, ("%-7s bad %d  jump %.0f deg (%s)  lowest %.2f (%s)  foot short %.2f (%s)%s  puffs %d  %.3f ms"):format(def.Name, bad, most, mostAt, low, lowAt, miss, missAt, slides > 0 and ("  gallop slide %.1f studs/s"):format(slide / slides) or "", puffs, took / ((LONG or 21) * 60) * 1000))
	for _, l in line do table.insert(out, "   " .. l) end
	m:Destroy()
	task.wait()
end
box:Destroy()
return table.concat(out, "\n")
