-- SALTLINE guns and walls: a long gun held out in front goes through a wall you stand close to. So there it comes down across the body and can't be
-- fired until there is room again (the clips <Family>Low, LowWalk and LowCrouch). Bullets are not touched: while it is down there are none.
-- check(): is there a wall between the shoulder and the muzzle of your own gun, held the way you want to hold it? MovementAnimations asks every
-- frame, SaltlineClient doesn't shoot while `shut`.
-- blocked(): the same question for a shot that somebody says they fired. SaltlineServer asks before it lets one go off.
-- on(), chest() and off(): right against a wall even the lowered gun has no room, and the arms never have. Then the body that you see steps back from
-- the wall by what is missing and turns its chest. Only how it looks, on every screen the same: where somebody stands and walks does not change.
-- Lying down the body never turns: the gun comes to lie across in front of it, "-" (the clips <Family>ProneLow, CrawlLow and <Gun>ProneLowReload). At a
-- wall that runs at an angle on the left, chest() turns the gun along it, in both hands. Right beside a wall on the left there is more room straight ahead:
-- there it stays that way, also while they crawl (<Family>CrawlAhead) and reload. check() takes the hold that needs the least room.
-- along(): reloading on their feet they need the room in front, so there the whole body turns along the wall, no further than it takes.
-- MovementAnimations faces that way as long as it says so.
-- across(): is somebody's gun lying across now? The server lets no shot go off then.
-- moved(): the step back, for the server, so that a hit counts where the body is seen.
local Players = game:GetService("Players")
local root = script.Parent

local GunWall = {
	down = false, -- your own gun has no room the way you hold it: it comes down
	shut = false, -- not even held up to fire: no shots. On stairs or behind something low the gun is down, but a shot brings it up
	side = nil :: string?, -- lying down or reloading: "Prone", "Crawl", "ProneReload" or "Reload" (MovementAnimations); with the gun across "ProneLow", "CrawlLow" or "ProneLowReload", crawling with it straight ahead "CrawlAhead" (check)
	low = nil :: string?, -- and it is in this lowered hold: "Low", "LowWalk" or "LowCrouch" (MovementAnimations)
	rest = false, -- or carried as always, standing or walking, not aimed (MovementAnimations)
}
local NEAR, FAR = 0.3, 0.75 -- studs in front of the muzzle: a wall this close lowers the gun, and it comes up again when there is this much room
local AHEAD = 0.16 -- seconds of walking it looks ahead, so that the gun is down when you get there
local STAY = 0.2 -- seconds without a wall before it comes up, so that posts and corners don't make it wave
local FLAT = 0.5 -- a surface that looks up more than this is ground or a slope, not a wall
local ROOM = 0.12 -- studs between the wall and what is closest to it
local MOST_BACK, MOST_TURN = 1.4, math.rad(50) -- how far the body steps back and turns its chest at most
local QUICK = 45 -- the step back follows this fast: a 45th of a second behind, and it looks that far ahead
local SEEN = 150 -- studs from the camera: further away nobody sees it

---------------------------------------------------------------- how the long guns are held
-- Where the right hand has the grip, seen from the middle of the body (HumanoidRootPart), in each hold of animation/2_clips.luau. Aim and Prone: the
-- barrel points where they look. The three Low ones are measured in play, where the body stands a little further back than on the floor figures
local function at(x: number, y: number, z: number, yaw: number, pitch: number): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(pitch), 0, 0)
end
type Holds = { [string]: CFrame }
local HOLDS: { [string]: Holds } = {
	Rifle = { Idle = at(0.65, -0.46, -0.77, 9, -25), Walk = at(0.71, -0.75, -0.79, 15, -17), Crouch = at(0.80, -0.70, -0.96, 0, 4), Aim = at(0.80, 0.03, -1.00, 0, 0), Prone = at(0.70, -2.32, -1.41, 0, 0),
		Low = at(0.40, -0.20, -0.53, 81, -44), LowWalk = at(0.36, -0.42, -0.77, 86, -43), LowCrouch = at(0.54, -0.82, -0.78, 79, -30) },
	Smg = { Idle = at(0.64, -0.34, -1.05, 19, -14), Walk = at(0.69, -0.65, -1.04, 23, -9), Crouch = at(0.80, -0.69, -1.12, 0, 4), Aim = at(0.80, 0.03, -1.16, 0, 0), Prone = at(0.52, -2.14, -1.56, 0, 0),
		Low = at(0.06, -0.18, -0.62, 78, -44), LowWalk = at(0.10, -0.30, -0.85, 79, -43), LowCrouch = at(0.04, -0.68, -0.90, 78, -30) },
	Sniper = { Idle = at(0.70, -0.51, -0.70, 39, 26), Walk = at(0.76, -0.70, -0.71, 46, 21), Crouch = at(0.80, -0.68, -0.96, 0, 4), Aim = at(0.80, 0.05, -1.00, 0, 0), Prone = at(0.66, -2.33, -1.41, 0, 0),
		Low = at(0.51, -0.19, -0.55, 87, -31), LowWalk = at(0.53, -0.22, -0.75, 85, -29), LowCrouch = at(0.51, -0.71, -0.76, 84, -16) },
	Shotgun = { Idle = at(0.65, -0.04, -0.72, 55, -26), Walk = at(0.71, -0.23, -0.74, 59, -21), Crouch = at(1.18, -1.19, -0.36, 5, -8), Aim = at(1.20, -0.37, -0.50, 3, 0), Prone = at(0.28, -2.01, -1.07, 0, 0),
		Low = at(0.37, -0.04, -0.62, 86, -40), LowWalk = at(0.29, -0.37, -0.73, 88, -35), LowCrouch = at(0.22, -0.88, -0.79, 83, -26) },
	Lmg = { Idle = at(0.54, -0.48, -0.81, 13, -16), Walk = at(0.72, -0.82, -0.90, 17, -11), Crouch = at(1.10, -1.62, -0.32, 4, -6), Aim = at(1.14, -1.06, -0.62, 3, 0), Prone = at(0.70, -2.32, -1.41, 0, 0),
		Low = at(0.42, -0.24, -0.59, 84, -40), LowWalk = at(0.46, -0.33, -0.77, 86, -39), LowCrouch = at(0.43, -0.74, -0.71, 85, -26) },
}
local FAMILY = { M4A1 = "Rifle", AK47 = "Rifle", SCARL = "Rifle", AUG = "Rifle", MP5 = "Smg", P90 = "Smg", Vector = "Smg", Uzi = "Smg", AWM = "Sniper", SVD = "Sniper", BarrettM82 = "Sniper",
	Remington870 = "Shotgun", DoubleBarrel = "Shotgun", M249 = "Lmg" }
require(root:WaitForChild("NewGuns")).fill(FAMILY, true) -- the newer ones are held like their Like
local HEIGHTS = { 0.9, -0.2, -1.6 } -- the shoulder of somebody who stands, crouches or lies
local FRONT: { [string]: { Vector3 } } = { -- how far the arms, the hands and the stock come out in the lowered holds, all families
	Low = { Vector3.new(-0.4, 0, -1.35), Vector3.new(0.85, 0, -1.4), Vector3.new(1.9, 0, -0.7) },
	LowWalk = { Vector3.new(-0.4, 0, -1.6), Vector3.new(1.15, 0, -1.5), Vector3.new(1.9, 0, -0.95) },
	LowCrouch = { Vector3.new(-0.4, 0, -1.7), Vector3.new(1.1, 0, -1.55), Vector3.new(2.1, 0, -0.9) },
}

function GunWall.long(tool: Instance?): boolean return tool ~= nil and FAMILY[tool.Name] ~= nil end
-- The end of the barrel as the right hand sees it. Nil for anything but a long gun
local function barrel(tool: Tool?): (Holds?, Vector3?)
	local holds = tool and HOLDS[FAMILY[tool.Name]]
	local muzzle = holds and (tool :: Tool):FindFirstChild("Muzzle", true)
	if not holds or not muzzle or not muzzle:IsA("Attachment") then return nil, nil end
	return holds, (tool :: Tool).Grip:PointToObjectSpace(muzzle.Position)
end

---------------------------------------------------------------- what is a wall
local params = RaycastParams.new()
params.FilterType, params.IgnoreWater, params.RespectCanCollide = Enum.RaycastFilterType.Exclude, true, true
local listed = -1
local function wall(from: Vector3, way: Vector3): RaycastResult?
	if os.clock() - listed > 0.5 then -- nobody alive is a wall, and nothing small that lies about
		listed = os.clock()
		local skip: { Instance } = {}
		for _, p in Players:GetPlayers() do if p.Character then table.insert(skip, p.Character) end end
		for _, name in { "Bots", "Drones", "Cells", "Charges" } do
			local folder = workspace:FindFirstChild(name)
			if folder then table.insert(skip, folder) end
		end
		params.FilterDescendantsInstances = skip
	end
	local hit = workspace:Raycast(from, way, params)
	if not hit or hit.Normal.Y > FLAT then return nil end
	local model = hit.Instance:FindFirstAncestorOfClass("Model")
	return if model and model:FindFirstChildOfClass("Humanoid") then nil else hit
end

---------------------------------------------------------------- the walls around somebody
type Plane = { Out: Vector3, At: number } -- a wall around somebody: where away from it is, and how far along that it stands
type Around = { At: number, Planes: { Plane } }

local function yawOf(way: Vector3): number return math.atan2(-way.X, -way.Z) end
local function wrap(a: number): number return (a + math.pi) % (2 * math.pi) - math.pi end
-- The walls around somebody, a few times a second. low: lying down
local arounds: { [Instance]: Around } = setmetatable({}, { __mode = "k" }) :: any
local function around(body: BasePart, low: boolean, every: number): { Plane }
	local known = arounds[body]
	if known and os.clock() - known.At < every then return known.Planes end
	local from, planes = body.Position - Vector3.new(0, if low then 1.7 else 0.4, 0), {}
	for i = 0, 11 do
		local hit = wall(from, CFrame.Angles(0, math.rad(i * 30), 0) * Vector3.new(0, 0, -11))
		local out = if hit then hit.Normal * Vector3.new(1, 0, 1) else Vector3.zero
		if not hit or out.Magnitude < 0.1 then continue end
		out = out.Unit
		local at, new = hit.Position:Dot(out), true
		for _, p in planes do
			if p.Out:Dot(out) > 0.97 then -- the same wall, or one behind it
				new = false
				p.At = math.max(p.At, at)
			end
		end
		if new then table.insert(planes, { Out = out, At = at }) end
	end
	arounds[body] = { At = os.clock(), Planes = planes }
	return planes
end

---------------------------------------------------------------- your own gun
local last, held = -1, nil :: string? -- when there was a wall, and the hold that was asked for
local ACROSS: { [string]: string } = { Prone = "ProneLow", Crawl = "CrawlLow", ProneReload = "ProneLowReload" } -- lying down: each hold, and the one with the gun across
local tipsOf: (Tool, string, number?) -> { Vector3 }
local needs: (BasePart, Tool, string, number) -> number
local ahead = -1 -- when the barrel of somebody who crawls last had to stay straight ahead
-- how: the hold you want, "Idle", "Walk", "Crouch", "Aim" or "Prone". Nil: the hands do something else. lower: studs the eyes are below standing
-- height. look: where the barrel points in Aim and Prone. place: where the body is and faces, or would face if it weren't turned along a wall. fires: lying
-- down, the gun is wanted to aim or shoot
function GunWall.check(body: BasePart, place: CFrame, tool: Tool?, how: string?, lower: number, look: Vector3, fires: boolean?): boolean
	local holds, muzzle = nil, nil
	if how then holds, muzzle = barrel(tool) end
	if not how or not holds or not muzzle then
		GunWall.down, GunWall.shut, last, held = false, false, -1, nil
		return false
	end
	-- Is there something between the shoulder and the muzzle, or less than this much in front of it?
	local function shut(hold: string, more: number, coming: boolean, turn: number?): (boolean, Vector3?)
		local at, from, to, place = holds[hold], nil, nil, if turn then place * CFrame.Angles(0, turn, 0) else place
		if hold == "Aim" or hold == "Prone" then
			local way = if hold == "Prone" then (place.LookVector + Vector3.yAxis * math.clamp(look.Y, 0, 0.5)).Unit else look -- lying down it only points up
			from = place * Vector3.new(at.X, at.Y + muzzle.Y - (if hold == "Aim" then lower else 0), 0)
			to = from + way * -(at.Z + muzzle.Z)
		else
			from, to = place * Vector3.new(at.X, 0.45 - lower, 0), place * (at * muzzle)
		end
		local way = to - from
		if coming then more = math.max(more, NEAR + math.clamp(body.AssemblyLinearVelocity:Dot(way.Unit), 0, 25) * AHEAD) end
		local hit = wall(from, way + way.Unit * more)
		if not hit then return false end
		-- Along a wall an aimed barrel may touch it a little: the step back of on() takes it out. Lying down that is all there is, so there it may be more
		local graze, most = if hold == "Prone" then 0.55 else 0.35, if hold == "Prone" then 0.8 else 0.5
		return not ((hold == "Aim" or hold == "Prone") and -way.Unit:Dot(hit.Normal) < graze and (hit.Position - to):Dot(hit.Normal) < most), hit.Normal
	end
	local side, wish = if how == "Prone" then GunWall.side else nil, if fires then "Aim" else how
	local raised = wish == "Aim" and held ~= "Aim" -- it comes up to fire
	held = wish
	local more = if GunWall.down and not raised then FAR else NEAR
	local no, out = shut(how, more, true)
	if no and out and (how == "Idle" or how == "Walk") and -place.LookVector:Dot(out) < 0.35 and not shut("Aim", more, false) then -- beside a wall: on() turns the chest, and so the barrel, away from it
		for i = 1, 5 do no = no and shut(how, more, true, -MOST_TURN * i / 5) end
	end
	local swings, straight = false, os.clock() - ahead < STAY
	if not fires and (side == "Crawl" or side == "ProneReload") then -- in these the barrel goes to the left as well
		local from, speed, far = body.Position - Vector3.yAxis * 1.7, body.AssemblyLinearVelocity, if straight then FAR else more
		for _, tip in tipsOf(tool :: Tool, side) do
			local way = place:VectorToWorldSpace(tip)
			if wall(from, way + way.Unit * (far + math.clamp(speed:Dot(way.Unit), 0, 25) * AHEAD)) then swings = true break end
		end
	end
	if side and (no or swings) then -- lying down: straight ahead or across, whatever has more room
		local plain, yaw = if side == "Crawl" then "CrawlAhead" else side, yawOf(place.LookVector)
		local miss = needs(body, tool :: Tool, plain, yaw)
		if miss > 0.05 or not no then no = miss > needs(body, tool :: Tool, ACROSS[side], yaw) + (if GunWall.down then -0.2 else 0.1) end -- else: something narrow in front of it
	end
	if swings then ahead, straight = os.clock(), true end
	if no then
		GunWall.down, last = true, os.clock()
	elseif raised or os.clock() - last > STAY then
		GunWall.down = false
	end
	GunWall.shut = GunWall.down and (how == "Aim" or how == "Prone" or shut("Aim", NEAR, false))
	if GunWall.down and side then
		GunWall.side = ACROSS[side] or side
	elseif side == "Crawl" and straight then
		GunWall.side = "CrawlAhead"
	end
	return GunWall.down
end

---------------------------------------------------------------- a shot somebody fired
-- True if a wall stands between their shoulder and where the shot starts. Nobody but the player knows how low they are, so it has to be there for
-- somebody standing, crouching and lying. late: seconds their own screen is ahead of this one
function GunWall.blocked(body: BasePart, tool: Tool, start: Vector3, late: number): boolean
	if not GunWall.long(tool) then return false end
	for _, on in { 0, late } do
		local place = body.CFrame + body.AssemblyLinearVelocity * on
		for _, y in HEIGHTS do
			local from = place * Vector3.new(0.8, y, 0)
			if not wall(from, start - from) then return false end
		end
	end
	return true
end

---------------------------------------------------------------- right against the wall
-- The wall in front, for a body that holds a gun low. Out: away from the wall. Turn: how far the chest has to turn. Points: what sticks out most
type Near = { Out: Vector3, Gap: number, Turn: number, Points: { Vector3 } }
-- The muzzle, and the front of the arms and the stock
local function outline(tool: Tool?, hold: string): { Vector3 }?
	local holds, muzzle = barrel(tool)
	return if holds and muzzle then { holds[hold] * muzzle, unpack(FRONT[hold]) } else nil
end
-- Studs that are missing between the wall and all of that when the chest is turned this much
local function missing(body: BasePart, near: Near, turn: number, faces: CFrame?): number
	local turned = (faces or body.CFrame.Rotation) * CFrame.Angles(0, turn, 0)
	local most = 0
	for i, p in near.Points do most = math.max(most, (turned * p):Dot(-near.Out) + (if i == 1 then 0.25 else 0)) end -- a barrel with what is on it is that thick
	return most + ROOM - near.Gap
end
-- coming: seconds it looks ahead, for a body that walks into the wall
local function room(body: BasePart, points: { Vector3 }, coming: number): Near?
	local face = body.CFrame.LookVector * Vector3.new(1, 0, 1)
	if face.Magnitude < 0.1 then return nil end
	local from = body.Position - Vector3.new(0, 0.4, 0)
	local hit = wall(from, face.Unit * 12) -- that far, because the wall may be at an angle and the barrel long
	local out, on = if hit then hit.Normal * Vector3.new(1, 0, 1) else Vector3.zero, if hit then hit.Position else Vector3.zero
	if out.Magnitude < 0.1 then -- or one beside them
		local best = 6
		for _, p in around(body, false, 0.1) do
			local gap = from:Dot(p.Out) - p.At
			if gap < best and face.Unit:Dot(p.Out) < 0.3 then best, out, on = gap, p.Out, p.Out * p.At end
		end
		if best == 6 then return nil end
	end
	out = out.Unit
	local near = { Out = out, Gap = (from - on):Dot(out) - math.clamp(-body.AssemblyLinearVelocity:Dot(out), 0, 30) * coming, Turn = 0, Points = points }
	local square = math.clamp(math.atan2(face:Cross(-out).Y, face:Dot(-out)), -MOST_TURN, MOST_TURN) -- this much turned, the gun lies along the wall
	for i = 0, 5 do -- no further than it takes
		near.Turn = square * i / 5
		if missing(body, near, near.Turn) <= 0 then break end
	end
	return near
end
-- The step back in the world, with the chest turned this much
local function step(body: BasePart, near: Near, turn: number): Vector3
	local back = math.clamp(missing(body, near, turn), 0, MOST_BACK)
	if back == 0 then return Vector3.zero end
	local behind = wall(body.Position - Vector3.new(0, 0.4, 0), near.Out * (back + 0.7)) -- not into the wall behind
	if behind then back = math.clamp(behind.Distance - 0.7, 0, back) end
	return near.Out * back
end

---------------------------------------------------------------- lying down and reloading
-- How far everything reaches from the middle of the body. Arms: arms, body and the back of the gun, for a wall at -180, -165 ... 165 degrees from straight
-- ahead, to the right is more. Swing: where the right hand is, and between which angles to the left the barrel goes. All measured in play.
-- With the gun across it is the ends of the gun (SLANTS), and Leant: Arms with the gun turned along a wall. Those are measured on the clips
type Side = { Arms: { number }, Leant: { number }?, Swing: { [string]: { number } } }
local LYING = { 3.0, 3.0, 2.8, 2.6, 2.4, 2.1, 1.9, 1.6, 1.8, 2.1, 2.5, 2.6, 2.6, 2.5, 2.3, 2.1, 2.0, 2.0, 1.8, 2.1, 2.4, 2.6, 2.8, 3.0 }
local SIDES: { [string]: Side } = {
	Reload = { Arms = { 1.5, 1.2, 1.1, 1.3, 1.6, 2.0, 2.1, 2.3, 2.5, 2.9, 3.2, 3.2, 3.2, 3.0, 2.7, 2.3, 2.2, 2.2, 2.2, 2.2, 2.2, 2.1, 2.0, 1.8 },
		Swing = { Rifle = { 0.7, -0.8, 6, 24, 42 }, Smg = { 0.4, -1.0, 12, 30 }, Sniper = { 0.7, -0.8, 12, 26, 40 }, Shotgun = { 0.4, -0.6, 15, 33, 50 }, Lmg = { 1.0, -1.0, 12, 26, 40 } } },
	ProneReload = { Arms = { 3.0, 3.0, 2.8, 2.6, 2.4, 2.1, 1.9, 2.3, 2.6, 3.1, 3.4, 3.5, 3.3, 3.1, 2.8, 2.8, 2.6, 2.6, 2.5, 2.3, 2.4, 2.6, 2.8, 3.0 },
		Swing = { Rifle = { 0.4, -1.4, -3, 7, 17 }, Smg = { 0.7, -1.6, 3, 30, 58 }, Sniper = { 0.7, -1.2, 3, 18 }, Shotgun = { 0.1, -1.0, -6, 6, 19 }, Lmg = { 1.0, -1.2, 9, 24 } } },
	Prone = { Arms = LYING, Swing = { Rifle = { 0.4, -1.4, 0 }, Smg = { 0.6, -1.6, 0 }, Sniper = { 0.35, -1.4, 0 }, Shotgun = { 0.0, -1.1, 0 }, Lmg = { 0.4, -1.4, 0 } } },
	Crawl = { Arms = LYING, Swing = { Rifle = { 0.7, -1.4, 48, 68 }, Smg = { 0.7, -1.4, 48, 68 }, Sniper = { 0.7, -1.4, 48, 68 }, Shotgun = { 0.7, -1.4, 52, 72 }, Lmg = { 0.7, -1.4, 48, 68 } } },
	CrawlAhead = { Arms = LYING, Swing = { Rifle = { 0.4, -1.4, 0, 5 }, Smg = { 0.6, -1.4, 0, 5 }, Sniper = { 0.35, -1.4, 0, 5 }, Shotgun = { 0.4, -1.0, 0, 5 }, Lmg = { 0.55, -1.1, 0, 5 } } },
	ProneLow = { Arms = { 3.6, 3.5, 3.6, 3.6, 3.4, 2.9, 2.3, 2.2, 2.2, 2.3, 2.2, 2.0, 1.8, 2.0, 2.0, 2.0, 2.2, 2.2, 2.2, 2.0, 2.3, 2.9, 3.3, 3.6 },
		Leant = { 3.6, 3.5, 3.6, 3.6, 3.4, 2.9, 2.3, 2.2, 2.2, 2.0, 1.8, 1.9, 2.0, 2.1, 2.1, 2.1, 2.1, 1.9, 1.7, 1.5, 2.3, 2.9, 3.3, 3.6 }, Swing = {} },
	CrawlLow = { Arms = { 3.6, 3.7, 3.8, 3.7, 3.3, 2.8, 2.6, 2.7, 2.7, 2.5, 2.4, 2.2, 2.0, 2.1, 2.1, 2.1, 2.2, 2.2, 2.1, 2.1, 2.7, 3.2, 3.5, 3.6 },
		Leant = { 3.6, 3.7, 3.8, 3.7, 3.3, 3.0, 3.0, 2.9, 2.6, 2.3, 2.1, 2.0, 2.2, 2.3, 2.3, 2.3, 2.1, 1.8, 1.6, 2.1, 2.7, 3.2, 3.5, 3.6 }, Swing = {} },
	ProneLowReload = { Arms = { 3.6, 3.5, 3.6, 3.6, 3.4, 2.9, 2.3, 2.3, 2.3, 2.4, 2.3, 2.1, 2.1, 2.3, 2.3, 2.3, 2.2, 2.3, 2.2, 2.0, 2.3, 2.9, 3.3, 3.6 },
		Leant = { 3.6, 3.5, 3.6, 3.6, 3.4, 2.9, 2.5, 2.5, 2.4, 2.3, 2.1, 2.1, 2.2, 2.2, 2.2, 2.1, 2.1, 2.0, 1.7, 1.5, 2.3, 2.9, 3.3, 3.6 }, Swing = {} },
}
local MOST_SIDE, MOST_LOW = 1.8, 2.1 -- studs the body steps back at most in these; with the gun across, or straight ahead beside a wall
local THICK = 0.25 -- a barrel with what is on it
local HALF = Vector3.new(0.94, 0, 0.475) -- of what keeps a body out of a wall (HumanoidRootPart): turned sideways it stands further away

-- The gun across in front of somebody lying. Of: where the clips hold it, x, y above the ground, z, yaw, pitch and roll. To: where it goes to lie along a
-- wall that is up to 45 degrees to the left of straight ahead. Straight across, a long barrel would go into such a wall further than the body can step back.
-- Twist: degrees the chest goes with it, the hips and the head do not. Slide: how far the left hand slides towards the muzzle. R, L: which way the elbows point
type Slant = { Of: { number }, To: { number }, Twist: number, Slide: number, R: Vector3, L: Vector3 }
local SLANTS: { [string]: Slant } = {
	Rifle = { Of = { 0.617, 0.77, -1.148, 87.8, 0, -32.4 }, To = { 0.245, 0.69, -1.295, 119.4, -8, -50.4 }, Twist = 4.1, Slide = 0.2, R = Vector3.new(1.43, 0.45, -0.36), L = Vector3.new(-1.47, -0.74, 0.92) },
	Smg = { Of = { 0.684, 0.8, -1.15, 89.6, 1, -40 }, To = { 0.19, 0.781, -1.107, 114.4, -0.6, -54.5 }, Twist = 6.6, Slide = 0.2, R = Vector3.new(1.18, 0.78, -0.05), L = Vector3.new(-1.03, -0.09, 1.13) },
	Sniper = { Of = { 0.474, 0.636, -1.301, 90.4, -1, -6.5 }, To = { 0.055, 0.602, -1.554, 127.5, -3.9, -20.5 }, Twist = 15, Slide = 0.16, R = Vector3.new(0.76, 0.73, -0.26), L = Vector3.new(-0.76, -0.64, 1.20) },
	Shotgun = { Of = { 0.58, 0.705, -1.353, 88.7, 0.2, -0.5 }, To = { -0.177, 0.55, -1.189, 124, -7.7, -18.5 }, Twist = 8.6, Slide = 0.14, R = Vector3.new(0.14, -0.32, -0.60), L = Vector3.new(-0.62, 0.12, 1.13) },
	Lmg = { Of = { 0.597, 0.744, -1.214, 89.3, -0.8, -24.3 }, To = { -0.23, 0.628, -1.246, 124.9, -0.7, -40 }, Twist = 12, Slide = 0.11, R = Vector3.new(0.03, -0.64, -1.05), L = Vector3.new(-1.50, -0.26, 1.20) },
}
local PALM = 0.12 -- the hand holds the grip this far below the middle of it; the shotguns right there
-- Where the gun is, so far leant (0 to 1), seen from the middle of the body. floor: how far that middle is above the ground
local function lying(slant: Slant, k: number, floor: number): CFrame
	local v = {}
	for i, a in slant.Of do v[i] = a + (slant.To[i] - a) * k end
	return CFrame.new(v[1], v[2] - floor, v[3]) * CFrame.Angles(0, math.rad(v[4]), 0) * CFrame.Angles(math.rad(v[5]), 0, 0) * CFrame.Angles(0, 0, math.rad(v[6]))
end
local stocks: { [Tool]: number } = setmetatable({}, { __mode = "k" }) :: any
local function stockOf(tool: Tool): number -- how far the gun goes behind the hand
	local known = stocks[tool]
	if known then return known end
	local handle, most = tool:FindFirstChild("Handle") :: BasePart?, 0
	if not handle then return 0 end
	for _, part in tool:GetDescendants() do
		if not part:IsA("BasePart") or part.Transparency > 0.98 then continue end
		local cf, half = tool.Grip:ToObjectSpace(handle.CFrame:ToObjectSpace(part.CFrame)), part.Size / 2
		most = math.max(most, cf.Position.Z + math.abs(cf.RightVector.Z) * half.X + math.abs(cf.UpVector.Z) * half.Y + math.abs(cf.LookVector.Z) * half.Z)
	end
	stocks[tool] = most
	return most
end
-- The ends of the barrel in that hold, seen from the middle of the body; lying across, both ends of the gun
function tipsOf(tool: Tool, side: string, k: number?): { Vector3 }
	local _, muzzle = barrel(tool)
	local family = FAMILY[tool.Name]
	if SIDES[side].Leant then
		local gun = lying(SLANTS[family], k or 0, 0) * CFrame.new(0, if family == "Shotgun" then 0 else -PALM, 0)
		return { gun * (muzzle :: Vector3), gun * Vector3.new(0, 0, stockOf(tool)) }
	end
	local swing, tips = SIDES[side].Swing[family], {}
	for i = 3, #swing do
		table.insert(tips, Vector3.new(swing[1], 0, swing[2]) + CFrame.Angles(0, math.rad(swing[i]), 0) * Vector3.new(0, 0, (muzzle :: Vector3).Z))
	end
	return tips
end
-- How far it all reaches towards a wall that is this much to the right of straight ahead
local function reaches(side: string, tips: { Vector3 }, right: number, k: number?): number
	local at = (math.deg(right) + 180) % 360 / 15
	local i = math.floor(at)
	local function of(arms: { number }): number return arms[i % 24 + 1] + (arms[(i + 1) % 24 + 1] - arms[i % 24 + 1]) * (at - i) end
	local leant, far = SIDES[side].Leant, of(SIDES[side].Arms)
	if leant and k then far += (of(leant) - far) * k end
	local way = Vector3.new(math.sin(right), 0, -math.cos(right))
	for _, tip in tips do far = math.max(far, tip:Dot(way) + (if leant then 0.12 else THICK)) end
	return far
end
-- Studs that are missing for a body that faces that way, from all walls together: in a corner it has to step back from both
local function tight(body: BasePart, planes: { Plane }, side: string, tips: { Vector3 }, yaw: number): number
	local all = 0
	for _, p in planes do
		local right = wrap(yaw - yawOf(-p.Out))
		local least = math.abs(math.sin(right)) * HALF.X + math.abs(math.cos(right)) * HALF.Z
		local comes = body.AssemblyLinearVelocity:Dot(p.Out) < -1 -- walks into it: soon it is as close as it gets
		local gap = if comes then least else math.max(body.Position:Dot(p.Out) - p.At, least)
		local miss = math.max(reaches(side, tips, right) + ROOM - gap, 0)
		all += miss * miss
	end
	return math.sqrt(all)
end

-- Beside a wall on the left the lowered gun points into it, and the chest doesn't turn far enough to bring it along the wall. How far the body has to turn to it
local function toWall(body: BasePart, tool: Tool, wish: number): number?
	local points, worst = outline(tool, GunWall.low :: string), nil
	for _, p in around(body, false, 0.1) do
		local left = wrap(yawOf(-p.Out) - wish)
		local gap = body.Position:Dot(p.Out) - p.At
		if not points or left < MOST_TURN or left > 1.75 or gap > 6 or worst and gap > worst then continue end
		worst = gap
	end
	if not worst then return nil end
	local best: number? = nil
	for _, p in around(body, false, 0.1) do
		local gap = body.Position:Dot(p.Out) - p.At
		if gap ~= worst then continue end
		local near = { Out = p.Out, Gap = gap, Turn = 0, Points = points :: { Vector3 } }
		for i = 0, 6 do
			local yaw = wish + math.rad(i * 10)
			local turn = math.clamp(wrap(yawOf(-p.Out) - yaw), -MOST_TURN, MOST_TURN)
			best = yaw
			if missing(body, near, turn, CFrame.Angles(0, yaw, 0)) < 1 or turn < MOST_TURN then break end
		end
	end
	return if best and best > wish + 0.01 then best else nil
end

-- Your own body: which way it faces because of a wall, whether it still has to, and which way round it gets there (1 left, -1 right, 0 the short way)
local turned: { Yaw: number, On: boolean, At: number, Way: number, Left: number?, Since: number? }? = nil
-- How deep the barrel goes into a wall on the way from here to there. now, by: the way the body faces and how far it turns. from, to: the barrel, seen
-- from the body
local function sweep(body: BasePart, planes: { Plane }, tool: Tool, side: string, now: number, by: number, from: number, to: number): number
	local swing, most = SIDES[side].Swing[FAMILY[tool.Name]], 0
	local _, muzzle = barrel(tool)
	for i = 1, 4 do
		local yaw = now + by * i / 4
		local tip = CFrame.Angles(0, yaw, 0) * Vector3.new(swing[1], 0, swing[2]) + CFrame.Angles(0, yaw + from + (to - from) * i / 4, 0) * Vector3.new(0, 0, (muzzle :: Vector3).Z)
		for _, p in planes do most = math.max(most, -tip:Dot(p.Out) + THICK - (body.Position:Dot(p.Out) - p.At)) end
	end
	return most
end
-- Which way round, and what that costs: turning, and a barrel that goes deeper than the step back makes up for. The last one is only for the barrel
local function wayTo(body: BasePart, planes: { Plane }, tool: Tool, side: string, now: number, goal: number, to: number, from: number?): (number, number, number)
	local short = wrap(goal - now)
	if math.abs(short) < 0.3 then return 0, 0, 0 end
	local muzzle, hand = tool:FindFirstChild("Muzzle", true), body.Parent and (body.Parent :: Instance):FindFirstChild("RightHand")
	local start = from or if muzzle and hand then wrap(yawOf((muzzle :: Attachment).WorldPosition - (hand :: BasePart).Position) - yawOf(body.CFrame.LookVector)) else 0
	local long = short - math.sign(short) * 2 * math.pi
	local a = 120 * math.max(sweep(body, planes, tool, side, now, short, start, to) - 1.2, 0)
	local b = 120 * math.max(sweep(body, planes, tool, side, now, long, start, to) - 1.2, 0)
	if b + 35 * math.abs(long) < a + 35 * math.abs(short) then return math.sign(long), b + 35 * math.abs(long), b end
	return math.sign(short), a + 35 * math.abs(short), a
end
-- Which way to face, or nil: as always. wish: the way they want to face. now: the way they do. Both in radians around the Y axis
-- The second one: how quickly
function GunWall.along(body: BasePart, tool: Tool?, wish: number, now: number): (number?, number?)
	local side, was = if GunWall.side == "Reload" then "Reload" else nil, turned
	local long = select(2, barrel(tool)) ~= nil
	if side and tool and long and (not was or not was.On or os.clock() - was.At > 0.1) then
		local tips, from = tipsOf(tool, side), body.Position - Vector3.yAxis * 0.4
		local place, more = CFrame.Angles(0, wish, 0), if was and was.On then FAR else ROOM
		local speed = body.AssemblyLinearVelocity
		local hits = false
		for _, tip in tips do
			local way = place * tip
			if wall(from, way + way.Unit * (THICK + more + math.clamp(speed:Dot(way.Unit), 0, 25) * AHEAD)) then hits = true break end
		end
		if hits then
			local planes, best, least, round = around(body, false, 0.1), wish, math.huge, 0
			local swing = SIDES[side].Swing[FAMILY[tool.Name]]
			local to = math.rad((swing[3] + swing[#swing]) / 2)
			local ends = 0.3 -- where the barrel points afterwards, when the body faces that way again
			if GunWall.low then
				local near = room(body, outline(tool, GunWall.low) :: { Vector3 }, 0)
				ends = 1.4 + if near then math.clamp(wrap(yawOf(-near.Out) - wish), -MOST_TURN, MOST_TURN) else 0
			end
			for i = -18, 17 do -- as little as it takes. A stud of stepping back is worth 45 degrees
				local yaw = wish + math.rad(i * 10)
				local miss = tight(body, planes, side, tips, yaw)
				local way, cost = wayTo(body, planes, tool, side, now, yaw, to)
				cost += math.abs(i * 10) + 45 * miss + 600 * math.max(miss - 1.5, 0) + 40 * (if was and was.On then math.abs(wrap(yaw - was.Yaw)) else 0)
				cost += select(3, wayTo(body, planes, tool, side, yaw, wish, ends, to)) -- and back again
				if cost < least then best, least, round = yaw, cost, way end
			end
			local since = os.clock()
			if was and was.On then
				local far = math.abs(wrap(best - was.Yaw))
				if far > 0.8 and since - (was.Since or 0) < 0.7 and math.abs(wrap(was.Yaw - wish)) > 0.3 then best, far = was.Yaw, 0 end -- in a corner nothing is good for long: not back and forth
				if far < 0.3 then round = was.Way end
				if far <= 0.8 then since = was.Since or since end
			end
			was = { Yaw = best, On = true, At = os.clock(), Way = round, Since = since }
		elseif was and was.On then
			was.On, was.Way = false, wayTo(body, around(body, false, 0.1), tool, side, now, wish, 0)
		end
	elseif not side then
		local low = if GunWall.low and tool and long then toWall(body, tool, wish) else nil
		if low then
			was = { Yaw = low, On = true, At = os.clock(), Way = if was then was.Way else 0 }
		elseif was and was.On and GunWall.low and os.clock() - (was.Left or os.clock()) < 0.3 then
			was.Left = was.Left or os.clock() -- first the gun comes down, then the body turns back
		elseif was and was.On then
			was.On, was.Way = false, 0
			if tool and long then was.Way = wayTo(body, around(body, false, 0.1), tool, "Reload", now, wish, if GunWall.low then 1.4 else 0.4) end
		end
	end
	turned = was
	if not was then return nil, nil end
	local quick = if side or not GunWall.low then 20 else 6
	local goal = if was.On then was.Yaw else wish
	local short = wrap(goal - now)
	if math.abs(short) < 0.3 then was.Way = 0 end
	if not was.On and math.abs(short) < 0.12 then
		turned = nil
		return nil, nil
	end
	if was.Way ~= 0 then return now + was.Way * math.min((short * was.Way) % (2 * math.pi), if quick == 6 then 0.45 else 1.2), quick end
	return now + (if quick == 6 then math.clamp(short, -0.45, 0.45) else short), quick
end
-- How close somebody lying is to a wall that is this much to the right of straight ahead, or will be in a moment if they crawl on
local function gapTo(body: BasePart, p: Plane, right: number, soon: number): number
	local gap, comes = body.Position:Dot(p.Out) - p.At, math.clamp(-body.AssemblyLinearVelocity:Dot(p.Out), 0, 25)
	return math.max(gap - comes * soon, math.min(gap, math.abs(math.sin(right)) * 0.75 + math.abs(math.cos(right)) * 2))
end
-- Lying down: the studs that are missing for this hold, from all walls together. Somebody who crawls at a wall is there soon: that counts
function needs(body: BasePart, tool: Tool, side: string, yaw: number): number
	local planes, least = around(body, true, 0.1), math.huge
	for k = 0, if SIDES[side].Leant then 1 else 0, 0.25 do
		local tips, all = tipsOf(tool, side, k), 0
		for _, p in planes do
			local right = wrap(yaw - yawOf(-p.Out))
			if math.abs(right) > 1.92 then continue end -- the feet may lie at a wall
			local miss = math.max(reaches(side, tips, right, k) + ROOM - gapTo(body, p, right, 1.2), 0)
			all += miss * miss
		end
		least = math.min(least, math.sqrt(all) + 0.1 * k)
	end
	return least
end
-- The gun across: how far it leans along a wall on the left, 0 to 1, so that the step back is the smallest. was: how far it does now
local function leanOf(body: BasePart, tool: Tool, side: string, yaw: number, planes: { Plane }, was: number): number
	if not SIDES[side].Leant then return 0 end
	local best, least = 0, math.huge
	for i = 0, 4 do
		local k, all = i / 4, 0
		local tips = tipsOf(tool, side, k)
		for _, p in planes do
			local right = wrap(yaw - yawOf(-p.Out))
			local miss = if math.abs(right) > 1.92 then 0 else math.max(reaches(side, tips, right, k) + ROOM - gapTo(body, p, right, 0.3), 0)
			all += miss * miss
		end
		local cost = math.sqrt(all) + 0.15 * k + 0.15 * math.abs(k - was)
		if cost < least then best, least = k, cost end
	end
	return best
end
-- The step back in these, in the world. yaw: the way they face or are about to. k: how far the gun leans
local function sideStep(body: BasePart, tool: Tool, side: string, yaw: number, k: number): Vector3
	local tips, back, limit = tipsOf(tool, side, k), Vector3.zero, if side ~= "Reload" then MOST_LOW else MOST_SIDE
	for _ = 1, 2 do -- the tightest wall, and then another one beside it
		local worst, most = nil, 0
		for _, p in around(body, side ~= "Reload", 0.1) do
			local right = wrap(yaw - yawOf(-p.Out))
			if side ~= "Reload" and math.abs(right) > 1.92 then continue end -- the feet may lie at a wall
			local miss = reaches(side, tips, right, k) + ROOM - ((body.Position + back):Dot(p.Out) - p.At)
			if miss > most and (miss < MOST_SIDE + 0.3 or side ~= "Reload") then worst, most = p, miss end -- more: the gun points at it, and the body is still turning
		end
		if not worst then break end
		back += worst.Out * math.min(most, limit)
	end
	if back.Magnitude < 0.01 then return Vector3.zero end
	local behind = wall(body.Position - Vector3.new(0, 0.4, 0), back + back.Unit * 0.7)
	return if behind then back.Unit * math.clamp(behind.Distance - 0.7, 0, back.Magnitude) else back
end

type Joint = { Of: any, Set: CFrame?, Was: CFrame }
type Seen = { Hips: Joint, Chest: Joint, Head: Joint, Arms: { Joint }, Lean: number, Leans: number, Back: Vector3, Turn: number, Down: number, At: number, Low: string?, Points: { Vector3 }?, Parts: { BasePart }, Of: Tool?, Listed: number, Goal: Vector3, Twist: number, Next: number }
local seen: { [Model]: Seen } = {}
local LOW: { [string]: string }? = nil -- the uploaded clips of the lowered holds, of lying down, of the reloads and of a gun carried as always ("Rest"), and which each one is
local function lowered(character: Instance): string? -- how somebody else's gun is down: their screen plays the clip, and everybody gets to see it
	if not LOW then
		local ids: { [string]: string } = {}
		local clips = game:GetService("ReplicatedStorage"):FindFirstChild("MovementClips")
		if not clips then return nil end
		for family in HOLDS do
			for _, name in { "Low", "LowWalk", "LowCrouch", "Idle", "Walk" } do
				local clip = clips:FindFirstChild(family .. name)
				local id = clip and clip:GetAttribute("AssetId")
				if id then ids[id] = if FRONT[name] then name else "Rest" end
			end
		end
		for _, clip in clips:GetChildren() do
			local id, side = clip:GetAttribute("AssetId"), nil
			for _, name in { "Prone", "ProneUp", "Crawl", "Reload", "ProneReload", "ProneLow", "CrawlLow", "CrawlAhead", "ProneLowReload" } do -- the last that fits
				if clip.Name:sub(-#name) == name then side = if name == "ProneUp" then "Prone" else name end
			end
			if id and side then ids[id] = side end
		end
		LOW = ids
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	local best, most: string? = 0.3, nil
	for _, track in if animator then animator:GetPlayingAnimationTracks() else {} do
		local hold = track.Animation and (LOW :: any)[track.Animation.AnimationId]
		local weight = track.WeightTarget + (if hold == "Reload" or hold == "ProneReload" or hold == "ProneLowReload" then 1 else 0) -- a reload plays over the rest
		if hold and weight > best then best, most = weight, hold end
	end
	return most
end
-- What of a body and its gun can go into a wall: the arms, the chest, the head and the bigger parts of the gun
local LIMBS = { "LeftHand", "RightHand", "LeftLowerArm", "RightLowerArm", "LeftUpperArm", "RightUpperArm", "UpperTorso", "Head" }
local function partsOf(character: Instance, tool: Tool): { BasePart }
	local list: { BasePart } = {}
	for _, part in tool:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 0.98 and part.Size.Magnitude > 0.4 then table.insert(list, part) end
	end
	table.sort(list, function(a, b) return a.Size.Magnitude > b.Size.Magnitude end)
	for i = #list, 9, -1 do list[i] = nil end
	local tip = tool:FindFirstChild("MuzzleDevice", true) -- small, but the end of a long barrel
	if tip and tip:IsA("BasePart") and tip.Transparency < 0.98 and not table.find(list, tip) then table.insert(list, tip) end
	for _, name in LIMBS do
		local limb = character:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then table.insert(list, limb) end
	end
	return list
end
-- And how far that goes into a wall, where it really is, if the body stood where the game has it: without the step of the last frame
local function deep(body: BasePart, s: Seen, p: Plane): number
	local gap = body.Position:Dot(p.Out) - p.At - math.clamp(-body.AssemblyLinearVelocity:Dot(p.Out), 0, 30) / QUICK - ROOM
	local most = -100
	for _, part in s.Parts do
		local at, out, size = part.Position - s.Back - body.Position, part.CFrame:VectorToObjectSpace(p.Out), part.Size
		local reach = (math.abs(out.X) * size.X + math.abs(out.Y) * size.Y + math.abs(out.Z) * size.Z) / 2 - at:Dot(p.Out)
		if reach - gap <= most then continue end
		if reach > gap and not wall(body.Position + Vector3.yAxis * at.Y, at * Vector3.new(1, 0, 1) - p.Out * (reach + at:Dot(p.Out) + ROOM)) then continue end -- the wall ends before
		most = reach - gap
	end
	return most
end
-- The step that takes all of it out of the walls
local function clear(body: BasePart, s: Seen, back: Vector3, planes: { Plane }): Vector3
	local far, lies = {}, s.Down > 0.95 and s.Low ~= nil and s.Low ~= "Reload" and SIDES[s.Low] ~= nil -- lies: lying down, and the gun stays the way it is
	local limit = if lies then MOST_LOW else MOST_SIDE
	for i, p in planes do
		far[i] = if body.Position:Dot(p.Out) - p.At > 6 then -100 else deep(body, s, p)
		if lies then far[i] = math.min(far[i], limit) end
	end
	for _ = 1, 2 do
		local worst, most = nil, 0.01
		for i, p in planes do
			local miss = far[i] - back:Dot(p.Out)
			if miss > most and far[i] < limit + 0.4 then worst, most = p, miss end -- more: it only sweeps past
		end
		if not worst then break end
		for i, p in planes do -- between two walls: in the middle
			if p.Out:Dot(worst.Out) < -0.5 then most = math.min(most, math.max((most - far[i] + back:Dot(p.Out)) / 2, 0)) end
		end
		back += worst.Out * most
	end
	return if back.Magnitude > limit then back.Unit * limit else back
end
-- Takes last frame's step off again where the engine has not posed the body anew. First thing after the engine (RunService.PreSimulation)
function GunWall.off()
	for _, s in seen do
		for _, joint in { s.Hips, s.Chest, s.Head, unpack(s.Arms) } do
			if joint.Set and joint.Of.Transform == joint.Set then joint.Of.Transform = joint.Was end
			joint.Set = nil
		end
	end
end
local function put(joint: Joint, to: CFrame)
	if not joint.Set then joint.Was = joint.Of.Transform end
	joint.Of.Transform = to * joint.Of.Transform
	joint.Set = joint.Of.Transform
end
-- A joint: what holds it, and what hangs on it
local function ends(joint: any): (CFrame, CFrame)
	if joint:IsA("AnimationConstraint") then return joint.Attachment0.CFrame, joint.Attachment1.CFrame:Inverse() end
	return joint.C0, joint.C1:Inverse()
end
--LEAN BEGIN
type Links = { { CFrame } } -- of the left arm and then of the right one: shoulder, elbow, wrist, and what ends() says about each
local function handOf(at: Links, turns: { CFrame }, first: number): CFrame -- as the chest sees it
	return at[first][1] * turns[first] * at[first][2] * at[first + 1][1] * turns[first + 1] * at[first + 1][2] * at[first + 2][1] * turns[first + 2] * at[first + 2][2]
end
-- One arm: the hand goes there, as the chest sees it, and the elbow to that side. keep: that hand stays as it is on its arm, and this point of it goes there
local function armTo(at: Links, turns: { CFrame }, first: number, hand: CFrame, elbow: Vector3, keep: Vector3?)
	local a, b, c = at[first], at[first + 1], at[first + 2]
	local upper, fore, to = (a[2] * b[1]).Position, (b[2] * c[1]).Position, hand * c[2]:Inverse()
	if keep then fore, to = b[2] * c[1] * turns[first + 2] * c[2] * keep, hand * CFrame.new(keep) end
	local goal = a[1]:PointToObjectSpace(to.Position)
	local y, z = upper.Y * fore.Y + upper.Z * fore.Z, upper.Z * fore.Y - upper.Y * fore.Z
	local want = (goal.Magnitude ^ 2 - upper.Magnitude ^ 2 - fore.Magnitude ^ 2) / 2 - upper.X * fore.X
	local bent = CFrame.Angles(math.clamp(math.atan2(z, y) + math.acos(math.clamp(want / math.sqrt(y * y + z * z), -1, 1)), 0, 2.6), 0, 0)
	local function frame(along: Vector3, side: Vector3): CFrame return CFrame.fromMatrix(Vector3.zero, along.Unit, (side - along.Unit * side:Dot(along.Unit)).Unit) end
	turns[first] = frame(goal, a[1]:VectorToObjectSpace(elbow)) * frame(upper + bent * fore, upper):Inverse()
	turns[first + 1] = bent
	if not keep then turns[first + 2] = (a[1] * turns[first] * a[2] * b[1] * bent * b[2] * c[1]).Rotation:Inverse() * to.Rotation end
end
-- Both arms with the gun leant so far along a wall. chest, new: the chest seen from the middle of the body, before and after its twist. grip: the gun in
-- the right hand. turns: of the six joints, changed in place
local function leanArms(at: Links, turns: { CFrame }, chest: CFrame, new: CFrame, grip: CFrame, palm: Vector3, slant: Slant, k: number, floor: number)
	local right, left = chest * handOf(at, turns, 4), chest * handOf(at, turns, 1)
	local gun, move = right * grip, lying(slant, k, floor) * lying(slant, 0, floor):Inverse()
	-- a left hand that is away from the gun, at the magazine pouch, stays there
	local seen = gun:PointToObjectSpace(left * palm)
	local near = math.clamp((1.6 - (seen - Vector3.new(0, 0.2, math.clamp(seen.Z, -1.9, 0.6))).Magnitude) / 0.5, 0, 1)
	near = near * near * (3 - 2 * near)
	local function elbowOf(first: number, side: Vector3, share: number): Vector3
		return new:VectorToObjectSpace((chest:VectorToWorldSpace(at[first][1]:VectorToWorldSpace(turns[first] * (at[first][2] * at[first + 1][1]).Position))):Lerp(side, share))
	end
	local r, l = elbowOf(4, slant.R, k), elbowOf(1, slant.L, k * near)
	local barrel = (move * gun).LookVector
	local held = left:Lerp(move * left + barrel * slant.Slide * k, near)
	-- further than the arm reaches, or nearer than it bends: the hand slides along the gun
	local from, upper, fore = held * palm - new * at[1][1].Position, (at[1][2] * at[2][1]).Position.Magnitude, (at[2][2] * at[3][1] * turns[3] * at[3][2] * palm).Magnitude
	local far = math.clamp(from.Magnitude, math.sqrt(upper ^ 2 + fore ^ 2 - 1.6 * upper * fore), (upper + fore) * 0.985)
	if near > 0 and far ~= from.Magnitude then
		local along = from:Dot(barrel)
		local root = math.sqrt(math.max(far ^ 2 - from.Magnitude ^ 2 + along ^ 2, 0))
		held += barrel * math.clamp(root - along, -0.7, 0.7) * near
	end
	armTo(at, turns, 4, new:Inverse() * move * right, r)
	armTo(at, turns, 1, new:Inverse() * held, l, palm)
end
--LEAN END
-- The gun leans along the wall: the chest goes with it a little, and both hands keep it
local arms: ((Instance) -> any)? = nil
local function lean(character: Model, s: Seen)
	arms = arms or (require(root:WaitForChild("GunParts")) :: any).arms
	local tool, hand, body = character:FindFirstChildOfClass("Tool"), character:FindFirstChild("RightHand"), character:FindFirstChildOfClass("Humanoid")
	local slant, grip = tool and SLANTS[FAMILY[tool.Name]], hand and hand:FindFirstChild("RightGrip")
	local own = if slant and grip and body then (arms :: any)(character) else nil
	if not own then return end
	local turns = {}
	for i, joint in own.Joints do turns[i] = joint.Transform end
	local a, b = ends(s.Hips.Of)
	local c, d = ends(s.Chest.Of)
	local waist = a * (if s.Hips.Set then s.Hips.Was else s.Hips.Of.Transform) * b * c -- without the step back
	local chest = waist * s.Chest.Of.Transform * d
	local out = (chest * handOf(own.At, turns, 4) * (grip :: Weld).C0).LookVector.X -- on its way there or back it leans less
	local k = s.Lean * math.clamp((-out - 0.5) / 0.35, 0, 1)
	if k < 0.01 then return end
	put(s.Chest, CFrame.fromAxisAngle(waist:VectorToObjectSpace(Vector3.yAxis), math.rad((slant :: Slant).Twist * k)))
	local new = waist * s.Chest.Of.Transform * d
	put(s.Head, new.Rotation:Inverse() * chest.Rotation) -- the eyes stay on where they look
	local floor = (body :: Humanoid).HipHeight + (character :: any).HumanoidRootPart.Size.Y / 2
	leanArms(own.At, turns, chest, new, (grip :: Weld).C0, own.Palm, slant :: Slant, k, floor)
	for i, joint in own.Joints do
		local mine = s.Arms[i]
		if not mine or mine.Of ~= joint then
			mine = { Of = joint, Was = CFrame.identity }
			s.Arms[i] = mine
		end
		if not mine.Set then mine.Was = joint.Transform end
		joint.Transform = turns[i]
		mine.Set = joint.Transform
	end
end
-- After the hips are fitted and before the guns are turned to the crosshair (GunAim), so that a shot from there goes where it should
function GunWall.on(dt: number)
	local eye = workspace.CurrentCamera.CFrame.Position
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local body = character and character:FindFirstChild("HumanoidRootPart")
		local tool = character and character:FindFirstChildOfClass("Tool")
		if not character or not body then continue end
		local s = seen[character]
		local may = select(2, barrel(tool)) ~= nil and not character:GetAttribute("HandsFull") and (body.Position - eye).Magnitude < SEEN
		if not may and not s then continue end
		if not s then
			local joints = {}
			for i, name in { "LowerTorso", "UpperTorso", "Head" } do
				local limb = character:FindFirstChild(name)
				local joint = limb and limb:FindFirstChild(({ "Root", "Waist", "Neck" })[i])
				if joint and (joint:IsA("AnimationConstraint") or joint:IsA("Motor6D")) then table.insert(joints, { Of = joint, Was = CFrame.identity }) end
			end
			if #joints < 3 then continue end
			s = { Hips = joints[1], Chest = joints[2], Head = joints[3], Arms = {}, Lean = 0, Leans = 0, Back = Vector3.zero, Turn = 0, Down = 0, At = -1, Parts = {}, Listed = -1, Goal = Vector3.zero, Twist = 0, Next = 0 } :: Seen
			seen[character] = s
		end
		local mine = player == Players.LocalPlayer
		if mine then
			s.Low = GunWall.side or GunWall.low or if GunWall.rest then "Rest" else nil
		elseif os.clock() - s.At > 0.12 then
			s.At, s.Low = os.clock(), if may then lowered(character) else nil
		end
		-- Down: how far the gun has come down, 0 to 1. The step itself has to keep up with somebody who walks into the wall
		local side = if s.Low and SIDES[s.Low] then s.Low else nil
		local want = if may and s.Low and FRONT[s.Low] then outline(tool, s.Low) else nil
		s.Down += ((if want or may and side then 1 else 0) - s.Down) * (1 - math.exp(-14 * dt))
		if want and s.Down > 0.95 then -- where the muzzle really is, without the step and the turn of the last frame: legs, bodies and guns differ
			local muzzle = (tool :: any):FindFirstChild("Muzzle", true)
			want[1] = CFrame.Angles(0, -s.Turn, 0) * body.CFrame:PointToObjectSpace(muzzle.WorldPosition - s.Back)
		end
		if want and s.Points then -- from one hold to the next
			for i, p in s.Points do s.Points[i] = p:Lerp(want[i], 1 - math.exp(-12 * dt)) end
		else
			s.Points = want or s.Points
		end
		if mine or os.clock() > s.Next then -- for the others 20 times a second is enough
			s.Next = os.clock() + 0.05
			local near = if may and not side and s.Points and s.Down > 0.01 then room(body, s.Points, 1 / QUICK) else nil
			local planes = if may then around(body, side ~= nil and side ~= "Reload", if mine then 0.1 else 0.2) else {}
			s.Leans = if may and side then leanOf(body, tool :: Tool, side, yawOf(body.CFrame.LookVector), planes, s.Leans) else 0
			if may and #planes > 0 and (s.Of ~= tool or os.clock() - s.Listed > 1) then
				s.Of, s.Listed, s.Parts = tool, os.clock(), partsOf(character, tool :: Tool)
			end
			local turn = if near then near.Turn * s.Down else 0
			if may and s.Low == "Rest" and #planes > 0 then -- carried as always, it points to the left: into a wall there. The chest turns it away
				local muzzle, least = (tool :: any):FindFirstChild("Muzzle", true), math.huge
				local tip = CFrame.Angles(0, -s.Turn, 0) * body.CFrame:PointToObjectSpace(muzzle.WorldPosition - s.Back)
				for i = 0, 5 do
					local at, miss = body.CFrame:VectorToWorldSpace(CFrame.Angles(0, -MOST_TURN * i / 5, 0) * tip), 0
					for _, p in planes do
						local gap = body.Position:Dot(p.Out) - p.At
						if gap < 5 and body.CFrame.RightVector:Dot(p.Out) > 0.7 and body.CFrame.LookVector:Dot(p.Out) > -0.36 then miss = math.max(miss, THICK - at:Dot(p.Out) - gap) end
					end
					if miss < least - 0.01 then turn, least = -MOST_TURN * i / 5, miss end
					if miss == 0 then break end
				end
			end
			local back = if near then step(body, near, s.Turn) * s.Down else Vector3.zero
			if may and side then
				local yaw = if mine and turned and turned.On then turned.Yaw else yawOf(body.CFrame.LookVector)
				back = sideStep(body, tool :: Tool, side, yaw, s.Lean) * s.Down
			end
			if #planes > 0 and (mine or (body.Position - eye).Magnitude < 70) then back = clear(body, s, back, planes) end
			s.Goal, s.Twist = back, turn
		end
		local back, turn = s.Goal, s.Twist
		s.Turn += (turn - s.Turn) * (1 - math.exp(-(if s.Low ~= nil or not mine then (if mine and turned then 35 elseif math.abs(turn) < math.abs(s.Turn) then 8 else 20) else 45) * dt)) -- quickly out of the way of an aimed gun
		s.Lean += (s.Leans - s.Lean) * (1 - math.exp(-10 * dt))
		s.Back = s.Back:Lerp(back, 1 - math.exp(-(if back.Magnitude > s.Back.Magnitude then QUICK else 5) * dt))
		local moved = s.Back.Magnitude > 0.005
		if moved then put(s.Hips, CFrame.new(body.CFrame:VectorToObjectSpace(s.Back))) end
		if not may and not moved and math.abs(s.Turn) < 0.005 and s.Down < 0.01 then seen[character] = nil end
	end
	for character in seen do
		if not character.Parent then seen[character] = nil end
	end
end

-- And the last thing: the chest. A gun that is aimed never has it turned
function GunWall.chest()
	for character, s in seen do
		if s.Lean > 0.01 then lean(character, s) end
		if math.abs(s.Turn) < 0.005 then continue end
		put(s.Chest, CFrame.Angles(0, s.Turn, 0))
		put(s.Head, CFrame.Angles(0, -s.Turn, 0)) -- the eyes stay on where they look
	end
end

-- Does somebody's gun lie across now, as far as this screen knows? Then no shot can come from it
function GunWall.across(character: Instance): boolean
	local hold = lowered(character)
	return hold == "ProneLow" or hold == "CrawlLow" or hold == "ProneLowReload"
end
-- How far somebody's body is seen from where the game has them. Kept for a moment: a bullet asks many times on its way
local kept: { [Instance]: { At: number, Back: Vector3 } } = setmetatable({}, { __mode = "k" }) :: any
function GunWall.moved(character: Instance, body: BasePart): Vector3
	local tool = character:FindFirstChildOfClass("Tool")
	if not tool or not select(2, barrel(tool)) then return Vector3.zero end
	local k = kept[character]
	if not k or os.clock() - k.At > 0.1 then
		local hold = lowered(character)
		local points = if hold and FRONT[hold] then outline(tool, hold) else nil
		local near = if points then room(body, points, 0) else nil
		k = { At = os.clock(), Back = if near then step(body, near, near.Turn) elseif hold and SIDES[hold] then sideStep(body, tool, hold, yawOf(body.CFrame.LookVector), leanOf(body, tool, hold, yawOf(body.CFrame.LookVector), around(body, hold ~= "Reload", 0.1), 0)) else Vector3.zero }
		kept[character] = k
	end
	return k.Back
end
return GunWall
