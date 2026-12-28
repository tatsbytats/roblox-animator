-- measured in Edit on a copy that is thrown away again: every figure, 60 times a second, for its whole round
local area = workspace.AnimationFloor
local top = area.Floor.Position + Vector3.new(0, area.Floor.Size.Y / 2, 0)
local box = Instance.new("Folder")
local function mod(n, s) local f, e = loadstring(s) assert(f, n .. ": " .. tostring(e)) local m = Instance.new("ModuleScript") m.Name, m.Source, m.Parent = n, s, box return m end
mod("MobTools", MOBTOOLS)
local Moves, Figures = require(mod("Moves", MOVES)), require(mod("Figures", FIGURES))
assert(loadstring(RAGDOLLS), "ragdolls")
local lib = Instance.new("Folder")
for _, x in game.ReplicatedStorage.Saltline:GetChildren() do if x:IsA("ModuleScript") then x:Clone().Parent = lib end end
local rules = require(lib.Config)
local footing = RaycastParams.new()
footing.FilterType, footing.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { area.Floor }
local gasses, clouds = 0, 0
Moves.setup({ footing = footing, puff = function() end, gas = function() gasses += 1 end })
local mob = game.ServerStorage.Mobs.Puffer
local out, DT = {}, 1 / (HZ or 60)
local WING = { WingR_1 = true, WingR_2 = true, WingL_1 = true, WingL_2 = true }
for _, def in Figures.LIST do
	if ONLY and not ONLY:find(def.Name) then continue end
	local m = mob:Clone()
	for _, d in m:GetDescendants() do if d:IsA("Humanoid") or d:IsA("LuaSourceContainer") then d:Destroy() end end
	local f = Figures.new(m, def, top, rules)
	gasses, clouds = 0, 0
	local r, last, bad, most, mostAt, low, lowAt, off, offAt = f.r, {}, 0, 0, "", 99, "", 0, ""
	local line, took, near, nearAt = {}, 0, 99, ""
	for i = 1, (LONG or 21) * (HZ or 60) do
		local got = Figures.tick(f, DT)
		if got == "dies" then f.into = 0 elseif got == "booms" then table.insert(line, ("  boom %.1f s after it went mad, %.0f studs from home, high %.1f, wide %.2f"):format(f.since, (f.pos - f.home).Magnitude, f.pos.Y - top.Y, m.Body.Size.X / Moves.full(m.Body).X)) f.into, f.mad, f.charging, f.since = 0, nil, nil, nil f.r.busy = nil end
		local s = os.clock()
		Moves.step(r, DT)
		took += os.clock() - s
		local at = {}
		local function where(name)
			if name == "Root" then return CFrame.identity end
			if not at[name] then local j = r.joints[name] at[name] = where(j.Part0.Name) * j.C0 * j.Transform * j.C1:Inverse() end
			return at[name]
		end
		for name, j in r.joints do
			local c = j.Transform
			if c ~= c or c.Position.Magnitude > 20 then bad += 1 end
			if last[name] and i > 30 and not WING[name] then
				local _, a = (last[name]:Inverse() * c):ToAxisAngle()
				a = math.deg(math.abs(a))
				if a > 34 then table.insert(line, ("  %.2f %s %.0f deg"):format(f.into, name, a)) end
				if a > most then most, mostAt = a, ("%s at %.2f"):format(name, f.into) end
			end
			last[name] = c
			if i > 30 then
				local w = r.base.CFrame * where(name)
				local h = j.Parent.Size
				local y = w.Position.Y - top.Y - (math.abs(w.RightVector.Y) * h.X + math.abs(w.UpVector.Y) * h.Y + math.abs(w.LookVector.Y) * h.Z) / 2
				if y < low then low, lowAt = y, ("%s at %.2f"):format(name, f.into) end
			end
		end
		local o = r.joints.Body.Transform.Position.Magnitude
		if o > off then off, offAt = o, ("%.2f"):format(f.into) end
		if f.cloud then f.cloud = nil clouds += 1 end
		local tip = r.base.CFrame * where("Body") * CFrame.new(0, -1.5, -3.6)
		local w = m.Body.Size / Moves.full(m.Body)
		if w.X > (r.wideMost or 0) then r.wideMost = w.X end if w.X < (r.wideLeast or 9) then r.wideLeast = w.X end
		if r.spot and i > 30 then local d = (tip.Position - r.spot - Vector3.new(0, 2.5, 0)).Magnitude if d < near then near, nearAt = d, ("%.2f"):format(f.into) end end
		if TRACE and f.into >= TRACE[1] and f.into < TRACE[2] and i % TRACE[3] == 0 and i > 60 then
			local p, a = r.hull.at, r.tail.at
			local h, w2 = r.neck.at, m.Body.Size / Moves.full(m.Body)
			table.insert(line, ("%.2f %s body x%.0f y%.0f z%.0f up%.1f back%.1f wide %.2f high %.2f tail %.0f %.0f head %.0f %.0f mood %s speed %.0f power %.1f"):format(f.into, tostring(r.busy), p.x, p.y, p.z, p.up, p.back, w2.X, w2.Y, a.x, a.z, h.x, h.y, tostring(r.mood), f.vel.Magnitude, r.power))
		end
	end
	table.insert(out, ("%-7s bad %d  jump %.0f deg (%s)  lowest %.2f (%s)  moved off %.2f (%s)%s  wide %.2f-%.2f gas %d clouds %d  %.3f ms"):format(def.Name, bad, most, mostAt, low, lowAt, off, offAt, near < 99 and ("  belly to you %.2f (%s)"):format(near, nearAt) or "", r.wideLeast, r.wideMost, gasses, clouds, took / ((LONG or 21) * (HZ or 60)) * 1000))
	for i, l in line do if i <= 60 then table.insert(out, "   " .. l) end end
	m:Destroy()
	task.wait()
end
box:Destroy()
return table.concat(out, "\n")
