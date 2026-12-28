-- Once, in Edit of the FILM PLACE only (place id 0): opens the copies of the game's scripts for filming. The game's own scripts are never touched.
assert(game.PlaceId==0 and workspace:GetAttribute("FilmPlace"),"film place only")
local SSS,SP,RS=game.ServerScriptService,game.StarterPlayer.StarterPlayerScripts,game.ReplicatedStorage
local function set(s,a,b) local src=s.Source if src:find(b,1,true) then return "already" end local i,j=src:find(a,1,true) assert(i,"not found in "..s.Name) s.Source=src:sub(1,i-1)..b..src:sub(j+1) return "ok" end
local o={}
-- the brain of the enemies: lets the stage make one and hear its thoughts
local r=SSS.SaltlineRoam
if not r.Source:find("Roam.film=",1,true) then
	local src=r.Source local at=src:match(".*()\nreturn Roam") r.Source=src:sub(1,at).."spots = setmetatable({}, {__index=function() return {} end})\nRoam.film={spawn=spawnMob,think=think,hatch=hatch,mobs=mobs}"..src:sub(at)
end
-- what enemies fire: can also be played again from a recording
local fx=RS:FindFirstChild("CineFX") or Instance.new("BindableEvent") fx.Name="CineFX" fx.Parent=RS
o[#o+1]=set(SP.SaltlineMobShots,'RS:WaitForChild("Saltline"):WaitForChild("Remotes"):WaitForChild("Effect").OnClientEvent:Connect(function(kind, ...)\n\tif on[kind] then on[kind](...) end\nend)',
	'local function got(kind, ...)\n\tif on[kind] then on[kind](...) end\nend\nRS:WaitForChild("Saltline"):WaitForChild("Remotes"):WaitForChild("Effect").OnClientEvent:Connect(got)\nRS:WaitForChild("CineFX").Event:Connect(got)')
game.StarterGui.ScreenOrientation=Enum.ScreenOrientation.LandscapeSensor
return table.concat(o," ").." roam "..tostring(r.Source:find("Roam.film=",1,true)~=nil)
