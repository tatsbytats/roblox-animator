-- Studio only. Keep the real actors and the arena out of the shoot.
if not game:GetService("RunService"):IsStudio() then return end
local store = game:GetService("ServerStorage")
local pack = Instance.new("Folder")
pack.Name = "TrailerCast"
local function copy(model, name)
	local m = model:Clone()
	for _, v in m:GetDescendants() do
		if v:IsA("LuaSourceContainer") or v:IsA("Sound") or v:IsA("BillboardGui") or v:IsA("SurfaceGui") then
			v:Destroy()
		end
	end
	m.Name, m.Parent = name, pack
end
-- Use a clean snapshot of the selected block R15, even if the reference is moved.
copy(store:WaitForChild("TrailerRig"), "Rig")
local map = workspace.Map.MapModels
for zone, names in {
	Works = {"Factory","Truck2","Tank5","PumpHouse","Container3","Barrier","Lamp18","Stores"},
	Station = {"Mast","Crate","Dish3","Barracks"},
	Harbour = {"Crane","Warehouse","PortOffice"},
	Pit = {"Drill","Refinery"},
} do
	for _, name in names do
		local prop = map[zone]:FindFirstChild(name)
		if prop then copy(prop, name) end
	end
end
pack.Parent = game:GetService("ReplicatedStorage")
