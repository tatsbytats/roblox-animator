-- SALTLINE mobs: moves the parts of the drones and of free roam's mobs on this screen: fans, spikes, arms, legs and guns.
-- Only for the eyes. Where a drone is and what a shot hits is decided on the server, so nothing here changes the fight.
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local folder = workspace:WaitForChild("Drones")
local remotes = RS:WaitForChild("Saltline"):WaitForChild("Remotes")
local Config = require(RS.Saltline:WaitForChild("Config"))
local Sounds = require(RS.Saltline:WaitForChild("Sounds"))
local FAR, FAR_BIG = 320, 800 -- studs from the camera: further away nothing moves
-- Far away a mob moves in steps: { nearer than this many studs, seconds between two steps }. For a big one it counts as a third as far. Saver: with BATTERY
-- SAVER on. Unseen: behind you or beside the screen
local STEPS = { Full = { { 90, 0 }, { 180, 1 / 30 }, { math.huge, 1 / 20 } }, Saver = { { 45, 0 }, { 110, 1 / 30 }, { math.huge, 1 / 15 } }, Unseen = 1 / 10 }

local sin, clamp, rad = math.sin, math.clamp, math.rad
-- Degrees round the hinge of a part. +x lifts an arm outward and points a gun up
local function bend(joint, x, y, z)
	if joint then joint.Transform = CFrame.fromEulerAnglesYXZ(rad(x), rad(y or 0), rad(z or 0)) end
end
local function lean(joint, r, most, bob)
	if not joint then return end
	local v = r.flow
	joint.Transform = CFrame.new(0, sin(r.t * 1.4) * bob, 0) * CFrame.fromEulerAnglesYXZ(rad(clamp(v.Z * 0.45, -most, most)), 0, rad(clamp(-v.X * 0.45, -most, most)))
end
-- How much an arm that points this way trails behind the flight
local function drag(r, way, much) return clamp(-r.flow:Dot(way) * much, -8, 18) end

-- r.t: seconds. r.flow: speed as the drone sees it, smoothed. r.aim: 0 to 1 while it takes aim. r.kick: 1 at the shot, then back to 0
local moves = {}
function moves.Urchin(r, dt)
	lean(r.joints.Body, r, 5, 0.15)
	r.spin = (r.spin + dt * (40 + 420 * r.aim)) % 360
	bend(r.joints.Belt, 0, r.spin)
end
function moves.Lantern(r)
	local j = r.joints
	lean(j.Body, r, 2.5, 0.3)
	bend(j.GunR, -8 * r.aim + 9 * r.kick)
	bend(j.GunL, -8 * r.aim + 9 * r.kick)
	for k = 1, 6 do
		local way, at = r.ways["Arm" .. k], r.t * 0.9 + k * 1.05
		local pull = way and drag(r, way, 0.8) or 0
		bend(j["Arm" .. k], 5 * sin(at) + pull + 16 * r.aim)
		bend(j["Mid" .. k], 6 * sin(at - 0.8) + pull * 0.6 - 10 * r.aim)
		bend(j["Tip" .. k], 8 * sin(at - 1.6) + pull * 0.6 - 8 * r.aim)
	end
end

---------------------------------------------------------------- walking
-- A number on its way to where it should be. pace: higher is quicker
local function toward(now, goal, dt, pace) return now + (goal - now) * (1 - math.exp(-pace * dt)) end
local function hinge(r, name)
	local j = r.joints[name]
	local under = CFrame.identity
	if j.Part0 ~= r.base then under = hinge(r, j.Part0.Name) * r.joints[j.Part0.Name].C1:Inverse() end
	return under * j.C0
end
local LEVEL = Vector3.new(1, 0, 1)
local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Include
ground.FilterDescendantsInstances = { workspace.Terrain, workspace:WaitForChild("Map", 10) }

-- Dust where a heavy foot comes down
local puffs, nextPuff = {}, 0
for i = 1, 8 do
	local at = Instance.new("Attachment")
	at.Name, at.Parent = "FootDust", workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Enabled = "rbxasset://textures/particles/smoke_main.dds", false
	e.Color, e.LightInfluence = ColorSequence.new(Color3.fromRGB(206, 188, 150)), 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 6) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime, e.Speed, e.Drag = NumberRange.new(0.7, 1.3), NumberRange.new(5, 11), 4
	e.SpreadAngle, e.Rotation, e.RotSpeed = Vector2.new(75, 75), NumberRange.new(0, 360), NumberRange.new(-40, 40)
	e.Parent = at
	puffs[i] = { at = at, emitter = e }
end
local function puff(where, count)
	nextPuff = nextPuff % #puffs + 1
	puffs[nextPuff].at.WorldPosition = where
	puffs[nextPuff].emitter:Emit(count)
end

-- Everything there is to know about a leg: where its hip, knee and tip are, and which way it points
local function legsOf(r)
	local legs = {}
	for _, side in { "R", "L" } do
		for k = 1, 3 do
			local id = side .. "_" .. k
			local thigh, shin, foot = r.joints["Thigh" .. id], r.joints["Shin" .. id], r.joints["Foot" .. id]
			if not thigh or not shin then return nil end
			local hip, knee = hinge(r, "Thigh" .. id).Position, hinge(r, "Shin" .. id).Position
			local last = foot or shin
			local from = hinge(r, last.Parent.Name)
			local tip = from.Position + ((from * last.C1:Inverse()).Position - from.Position) * 2
			local way, arm = ((tip - hip) * LEVEL).Unit, knee - hip
			table.insert(legs, {
				first = k == 1, thigh = thigh, shin = shin, foot = foot, tip = tip, out = way, ahead = Vector3.yAxis:Cross(way),
				reach = ((tip - hip) * LEVEL).Magnitude, drop = knee.Y - tip.Y, len = arm.Magnitude, up = math.asin(arm.Y / arm.Magnitude),
				turn = (k + (side == "R" and 0 or 1)) % 2 * 0.5, high = 0, want = 0, planted = true,
			})
		end
	end
	return legs
end
-- 0 to 1 as it goes down, with a small bounce at the end
local function tumble(t)
	return t < 0.62 and (t / 0.62) ^ 2 or 1 - 0.1 * sin(clamp((t - 0.62) / 0.38, 0, 1) * math.pi)
end
-- Where it is in this attack. up: 0 to 1 while it winds up, gone in a blink when the blow comes. hit: 1 right after the blow, then back to 0
local function phase(r, name)
	if r.act ~= name then return 0, 0 end
	local t, wind = r.t - r.actAt, r.mob.Attacks[name].Wind
	if t < wind then return 1 - (1 - math.min(1, t / (wind * 0.8))) ^ 2, 0 end
	local after = t - wind
	return math.max(0, 1 - after / 0.09), after < 0.09 and after / 0.09 or math.max(0, 1 - (after - 0.09) / 0.5) ^ 1.5
end
local function smooth(u)
	u = clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end
-- r.goal: the spot in the world the guns point at: whoever it fights, or while it fires, where its rounds really go
-- Where that is, seen from a joint of the body as it stands: degrees to the left, degrees up
local function bearing(r, name)
	local j = r.joints[name]
	if not j or not r.goal then return 0, 0 end
	r.pivots[name] = r.pivots[name] or hinge(r, name)
	local d = (r.base.CFrame * r.pivots[name]):PointToObjectSpace(r.goal)
	return d.Magnitude < 3 and 0 or math.deg(math.atan2(-d.X, -d.Z)), d.Magnitude < 3 and 0 or math.deg(math.asin(d.Y / d.Magnitude))
end
-- Turns a gun (or a head) on its joint until it points at the goal. much: 0 leaves it as it rests (x up, y left), 1 is right on it.
-- most: { degrees to either side, up, down }. back: studs the shot knocks it back
local function point(r, name, dt, much, most, x, y, back)
	local j = r.joints[name]
	if not j then return end
	local s = r.sights[name]
	if not s then
		-- a barrel above the hinge has to look down a little more
		local tip = j.Part1:FindFirstChild("Muzzle")
		s = { x = 0, y = 0, high = tip and j.C1:PointToObjectSpace(tip.Position).Y or 0 }
		r.sights[name] = s
	end
	if r.goal and much > 0.01 then
		local d = (j.Part0.CFrame * j.C0):PointToObjectSpace(r.goal)
		local far = d.Magnitude
		if far > 3 then
			local up = math.deg(math.asin(clamp(d.Y / far, -1, 1)) - math.asin(clamp(s.high / far, -0.5, 0.5)))
			local left = clamp(math.deg(math.atan2(-d.X, -d.Z)), -most[1], most[1])
			x += (clamp(up, -most[3], most[2]) - x) * much
			y += ((left - y + 180) % 360 - 180) * much
		end
	end
	local pace = r.t - r.roundAt < 0.3 and 30 or 14 -- quicker while it fires, so the barrel is where the rounds are
	s.x = toward(s.x, x, dt, pace)
	s.y = (s.y + ((y - s.y + 180) % 360 - 180) * (1 - math.exp(-pace * dt)) + 180) % 360 - 180
	j.Transform = CFrame.fromEulerAnglesYXZ(rad(s.x), rad(s.y), 0) * CFrame.new(0, 0, back or 0)
end
-- The Keeper's big claw. r.arm: how it is bent now. x: shoulder up, y: shoulder left, s: studs stretched out, f: elbow up,
-- c and w: wrist up and left, p: how far the pincer is open (0 as built, 50 wide open, -24 shut)
local function clawTo(r, dt, goal, pace, quick)
	local arm = r.arm
	for name, now in arm do arm[name] = toward(now, goal[name] or 0, dt, name == "p" and quick or pace) end
	local j = r.joints
	bend(j.ArmR, arm.x, arm.y)
	if j.ForeR then j.ForeR.Transform = CFrame.new(0, 0, -arm.s * 0.45) * CFrame.Angles(rad(arm.f), 0, 0) end
	if j.ClawR then j.ClawR.Transform = CFrame.new(0, 0, -arm.s * 0.55) * CFrame.fromEulerAnglesYXZ(rad(arm.c), rad(arm.w), 0) end
	bend(j.PincerR, 0, arm.p)
end
-- How the shoulder has to turn to bring the claw to the spot it is going for: degrees up, degrees left, studs further out than it hangs
local function reach(r, lift)
	local j, claw = r.joints.ArmR, r.joints.ClawR
	local grip = claw and claw.Part1:FindFirstChild("Grip")
	if not j or not grip or not r.spot then return 0, 0, 0 end
	if not r.rest then
		local g = hinge(r, "ArmR"):PointToObjectSpace((hinge(r, "ClawR") * claw.C1:Inverse() * grip.CFrame).Position)
		r.rest = { long = g.Magnitude, up = math.asin(g.Y / g.Magnitude), left = math.atan2(-g.X, -g.Z) }
	end
	local d = (j.Part0.CFrame * j.C0):PointToObjectSpace(r.spot + Vector3.new(0, lift, 0))
	return math.deg(math.asin(clamp(d.Y / d.Magnitude, -1, 1)) - r.rest.up), clamp(math.deg(math.atan2(-d.X, -d.Z) - r.rest.left), -50, 50), clamp(d.Magnitude - r.rest.long, -4, 6)
end
local function clawMove(r, dt, idle)
	local t = r.t - r.actAt
	if r.fallen == 0 and r.stun < 0.3 and r.spot then
		if r.act == "Slam" then
			-- a shut fist goes up and smashes down on the spot
			local wind = r.mob.Attacks.Slam.Wind
			local up, left, far = reach(r, 1.5)
			if t < wind - 0.1 then clawTo(r, dt, { x = 40, y = left * 0.7, f = 36, c = 14, p = -22 }, 6, 10) return end
			if t < wind + 0.5 then clawTo(r, dt, { x = up, y = left, s = far, p = -22 }, 34, 34) return end
		elseif r.act == "Clamp" then
			local wind = r.mob.Attacks.Clamp.Wind
			local up, left, far = reach(r, 3)
			local got = r.gripAt and r.gripAt >= r.actAt
			if t < wind - 0.2 then clawTo(r, dt, { x = up + 30, y = left - 8, s = -4, c = -10, w = -14, p = 52 }, 6, 9) return end
			if t < wind then clawTo(r, dt, { x = up, y = left, s = far, w = -6, p = 52 }, 24, 20) return end
			if got and r.crushAt and r.crushAt >= r.gripAt then
				-- high up with them, and down into the ground
				local c = r.t - r.crushAt
				if c < r.crushFor - 0.13 then clawTo(r, dt, { x = 36, y = left * 0.8, f = 26, c = 10, w = -6, p = -10 }, 9, 30) return end
				if c < r.crushFor + 0.5 then
					up, left, far = reach(r, 1.5)
					clawTo(r, dt, { x = up, y = left, s = far, w = -6, p = c < r.crushFor + 0.15 and -10 or 45 }, 34, 16)
					return
				end
			elseif got and not r.letAt then
				-- up with them, and a squeeze now and then
				local g = r.t - r.gripAt
				local squeeze = math.max(0, sin(g / r.gripFor * math.pi * 6)) ^ 2
				clawTo(r, dt, { x = up + 24 + 2 * squeeze, y = left + 3 * sin(g * 9), s = far * 0.5, c = 8, w = -6, p = -5 - 7 * squeeze }, 7, 30)
				return
			end
			if got and r.letAt and r.t - r.letAt < 0.35 and not (r.crushAt and r.crushAt >= r.gripAt) then clawTo(r, dt, { x = up + 36, y = left, s = far, c = 24, p = 48 }, 20, 30) return end
			if not got and t < wind + 0.5 then clawTo(r, dt, { x = up, y = left, s = far, p = -24 }, 24, 40) return end
		end
	end
	clawTo(r, dt, idle, 7, 16)
end
local function snap(at) return math.max(0, sin(at)) ^ 10 end -- shut most of the time, then a quick bite

-- The crab: its turret looks about until it has somebody, then everything points at them
---------------------------------------------------------------- the Keeper's legs
-- Every foot stands on a real spot in the world and stays there until it is its turn to step. It looks where it will land, goes round
-- walls, picks another spot when the first is too steep or too high, and lifts over what is in between. The body follows the feet.
local STEP_UP, STEP_DOWN = 6.5, 6 -- studs a foot can go up or down
local footing = RaycastParams.new()
footing.FilterType, footing.RespectCanCollide = Enum.RaycastFilterType.Exclude, true -- everything solid, but no mobs and no players
local skipAt = -1
local function refresh()
	if os.clock() - skipAt < 1 then return end
	skipAt = os.clock()
	local skip = { folder, workspace.CurrentCamera }
	for _, p in Players:GetPlayers() do if p.Character then table.insert(skip, p.Character) end end
	footing.FilterDescendantsInstances = skip
end
local TRY = { { 0, 0 }, { 3, 0 }, { -2.5, 0 }, { 0, 3 }, { 0, -3 }, { 3, 3 }, { 3, -3 } } -- studs out and ahead of where it wants to stand
-- The ground there: its position, or nil when it is too high, too low or too steep to stand on
local function stand(at, up, down)
	up, down = up or STEP_UP, down or STEP_DOWN
	local hit = workspace:Raycast(at + Vector3.new(0, up, 0), Vector3.new(0, -up - down, 0), footing)
	return hit and hit.Normal.Y > 0.62 and hit.Position or nil
end
local function landing(leg, from, at, out, ahead)
	-- a wall in the way: it stands in front of it
	local over = Vector3.new(0, STEP_UP, 0)
	local way = (at - from) * LEVEL
	if way.Magnitude > 0.5 then
		local wall = workspace:Raycast(from * LEVEL + Vector3.new(0, at.Y, 0) + over, way, footing)
		if wall then at -= way.Unit * math.min(way.Magnitude, way.Magnitude - wall.Distance + 2.5) end
	end
	for _, o in TRY do
		local spot = stand(at + out * o[1] + ahead * o[2])
		if spot then return spot end
	end
	return at -- nothing to stand on: it reaches down as far as level ground would be
end
local function keeperLegs(r)
	local legs = legsOf(r)
	if not legs then return nil end
	for i, leg in legs do
		if not leg.foot then return nil end
		local name = leg.foot.Part1.Name:sub(5)
		local frame = hinge(r, "Thigh" .. name)
		local knee, ankle = hinge(r, "Shin" .. name).Position, hinge(r, "Foot" .. name).Position
		local mid = (hinge(r, "Foot" .. name) * leg.foot.C1:Inverse()).Position
		leg.tip = mid - Vector3.new(0, leg.foot.Part1.Size.Y / 2, 0)
		leg.frame = frame
		local a, b = frame:VectorToObjectSpace(knee - frame.Position), frame:VectorToObjectSpace(ankle - knee)
		leg.sole = frame:VectorToObjectSpace(leg.tip - ankle)
		leg.side = a.X + b.X + leg.sole.X
		leg.la, leg.lb = math.sqrt(a.Y ^ 2 + a.Z ^ 2), math.sqrt(b.Y ^ 2 + b.Z ^ 2)
		leg.ta, leg.tb = math.atan2(a.Y, -a.Z), math.atan2(b.Y, -b.Z)
		leg.group = leg.turn == 0 and 1 or 2
		leg.late = ({ 0.12, 0, 0.06 })[(i - 1) % 3 + 1] -- the three of a step don't land in the same instant
	end
	for _, leg in legs do leg.look = 0 end
	return legs
end
-- Bends hip, knee and ankle until the foot is on the spot. pose: where the body has gone, spot: seen from the base. The foot stays upright
local function reachFoot(leg, pose, spot, tilt)
	local frame = pose * leg.frame
	local t = frame:PointToObjectSpace(spot)
	local flat = math.max(1, math.sqrt(t.X ^ 2 + t.Z ^ 2))
	local yaw = math.atan2(-t.X, -t.Z) - math.asin(clamp(-leg.side / flat, -0.9, 0.9))
	local turn = CFrame.Angles(0, -yaw, 0)
	local up = turn * frame:VectorToObjectSpace(Vector3.yAxis)
	local foot = math.atan2(up.Z, up.Y) + tilt
	local q = turn * t - CFrame.Angles(foot, 0, 0) * leg.sole
	local far = clamp(math.sqrt(q.Y ^ 2 + q.Z ^ 2), math.abs(leg.la - leg.lb) + 0.5, leg.la + leg.lb - 0.05)
	local toward_ = math.atan2(q.Y, -q.Z)
	local thigh = toward_ + math.acos(clamp((leg.la ^ 2 + far ^ 2 - leg.lb ^ 2) / (2 * leg.la * far), -1, 1))
	local shin = math.atan2(far * sin(toward_) - leg.la * sin(thigh), far * math.cos(toward_) - leg.la * math.cos(thigh))
	local a, b = thigh - leg.ta, shin - leg.tb
	leg.thigh.Transform = CFrame.fromEulerAnglesYXZ(a, yaw, 0)
	leg.shin.Transform = CFrame.Angles(b - a, 0, 0)
	leg.foot.Transform = CFrame.Angles(foot - b, 0, 0)
end
-- What the rest of it could run into. Returns studs the hull has to rise, and degrees the claw and the cannon arm have to
local HULL = { Vector3.new(0, 0, -12), Vector3.new(6, 0, -4), Vector3.new(-6, 0, -4), Vector3.new(0, 0, 4), Vector3.new(6, 0, 12), Vector3.new(-6, 0, 12) }
local function feel(r)
	local base = r.base.CFrame
	local floor = -r.base.Size.Y / 2 - 7.3 -- where level ground is
	local up = 0
	for _, at in HULL do
		local hit = workspace:Raycast(base * (at + Vector3.new(0, 2, 0)), Vector3.new(0, floor - 2, 0), footing)
		if hit then up = math.max(up, base:PointToObjectSpace(hit.Position).Y - floor - 5.2) end
	end
	local arms = {}
	for i, x in { 11, -12 } do
		local from, high = base * Vector3.new(x, -1.5, -8), 0
		local wall = workspace:Raycast(from, base:VectorToWorldSpace(Vector3.new(0, 0, -27)), footing)
		if wall then high = 34 * clamp(1.25 - wall.Distance / 27, 0, 1) end
		for _, z in { -20, -28, -34 } do
			local hit = workspace:Raycast(base * Vector3.new(x, 9, z), Vector3.new(0, floor - 9, 0), footing)
			if hit then
				local top = base:PointToObjectSpace(hit.Position).Y - floor
				high = math.max(high, math.deg(math.atan((top + 1.5 - 5.5) / (-z - 8))))
			end
		end
		arms[i] = clamp(high, 0, 36)
	end
	return clamp(up, 0, 3.5), arms[1], arms[2]
end
-- Moves the feet. Returns how the ground lies under them: degrees nose up, degrees rolled left, studs higher; and the same three for
-- the weight that sags towards the legs in the air
local function tread(r, dt)
	local base, legs = r.base.CFrame, r.legs
	local v = r.flow * LEVEL
	local busy = { false, false }
	if r.near then refresh() end
	-- what a foot stands on may have gone, moved or come up: then it steps again
	local check = r.near and r.t > (r.feelAt or 0)
	if check then
		r.feelAt = r.t + 0.15
		r.hull, r.overR, r.overL = feel(r)
	end
	for _, leg in legs do
		local home = base * leg.tip
		if not leg.at or ((leg.at - home) * LEVEL).Magnitude > 30 then
			leg.at, leg.u = r.near and stand(home) or home, nil
		end
		if check and not leg.u then
			local under = stand(leg.at)
			leg.lost = (not under and leg.firm) or (under ~= nil and math.abs(under.Y - leg.at.Y) > 0.6)
		end
		if leg.u then busy[leg.group] = true end
	end
	-- One three at a time, and only when they are no longer where they should be
	if not busy[1] and not busy[2] and not r.down then
		local g = r.lastStep == 1 and 2 or 1
		for _ = 1, 2 do
			local worst = 0
			for _, leg in legs do if leg.group == g then worst = math.max(worst, leg.lost and 9 or ((leg.at - base * leg.tip) * LEVEL).Magnitude) end end
			if worst > 1.3 then
				r.lastStep = g
				for _, leg in legs do
					if leg.group == g then leg.u, leg.from, leg.to, leg.time, leg.high = -leg.late, leg.at, nil, 0.95, 0 end
				end
				break
			end
			g = 3 - g
		end
	end
	local fast = math.max(v.Magnitude, math.abs(r.turn) * 20)
	local time = r.brace and 0.38 or clamp(6 / math.max(fast, 0.1), 0.34, 0.95) -- the faster it goes, the quicker it steps
	local n, sy, sxx, szz, sxy, szy, sx, sz = 0, 0, 0, 0, 0, 0, 0, 0
	local sagX, sagZ, sagUp = 0, 0, 0
	for _, leg in legs do
		if leg.u then
			leg.time = math.min(leg.time, time)
			leg.u += dt / leg.time
			local u = clamp(leg.u, 0, 1)
			if not leg.to or u < 0.55 and r.t > leg.look then
				-- where it should come down: as far ahead of its place as it will be behind when it goes up again
				leg.look = r.t + 0.12
				local go = v + Vector3.new(0, r.turn, 0):Cross(leg.tip)
				local want = base * (leg.tip + go * LEVEL * ((1 - u) * leg.time + leg.time * 0.55))
				if r.near then
					local out, ahead = base:VectorToWorldSpace(leg.out), base:VectorToWorldSpace(leg.ahead)
					leg.goal = landing(leg, leg.from, want, out, ahead)
					-- what lies in between
					local high = 0
					for i = 1, 4 do
						local mid = leg.from:Lerp(leg.goal, i / 5)
						local hit = workspace:Raycast(mid + Vector3.new(0, STEP_UP + 2, 0), Vector3.new(0, -STEP_UP - 2, 0), footing)
						if hit then high = math.max(high, hit.Position.Y - mid.Y) end
					end
					leg.goalHigh = high
				else
					leg.goal, leg.goalHigh = want, 0
				end
				leg.to = leg.to or leg.goal
			end
			leg.to = leg.to:Lerp(leg.goal, 1 - math.exp(-14 * dt))
			leg.high = toward(leg.high, leg.goalHigh, dt, 16)
			local along = smooth(clamp((u - 0.12) / 0.76, 0, 1)) -- up first, then over, then down
			local rise = math.max(0, leg.to.Y - leg.from.Y)
			-- up quickly, held over the obstacle, then down hard
			local arc = u < 0.4 and smooth(u / 0.4) or u < 0.6 and 1 or 1 - ((u - 0.6) / 0.4) ^ 2
			local level = leg.from.Y + (leg.to.Y - leg.from.Y) * smooth(clamp((u - 0.05) / 0.5, 0, 1))
			local flat = leg.from:Lerp(leg.to, along)
			leg.at = Vector3.new(flat.X, level + arc * (2.6 + leg.high + rise * 0.25), flat.Z)
			leg.air = arc
			if leg.u >= 1 then
				leg.at, leg.u, leg.air, leg.lost = leg.goal, nil, 0, false
				leg.firm = r.near and stand(leg.at) ~= nil
				-- its weight comes down on this foot: the body feels it
				local push = clamp(leg.time > 0.8 and 1 or 1.4, 0, 1.4)
				if r.body then
					r.body.v.up -= 1.1 * push
					r.body.v.z += (leg.tip.X > 0 and -1 or 1) * 2.2 * push
					r.body.v.x += (leg.tip.Z < 0 and -1 or 1) * 1.6 * push
				end
				if r.near then
					puff(leg.at + Vector3.new(0, 0.4, 0), 7)
					Sounds.at("StepGiant", leg.at, push / 1.4)
				end
			end
		end
		-- a foot in the air counts for the height it is going to
		local y = base:PointToObjectSpace(leg.u and leg.to and leg.from:Lerp(leg.to, clamp(leg.u, 0, 1)) or leg.at).Y - leg.tip.Y
		local x, z = leg.tip.X, leg.tip.Z
		n += 1 sy += y sx += x sz += z sxx += x * x szz += z * z sxy += x * y szy += z * y
		local air = leg.air or 0
		sagZ += air * (x > 0 and -1 or 1)
		sagX += air * z / 14
		sagUp += air
	end
	-- the plane through the six feet (left and right are alike, so the two slopes don't mix)
	local mx, mz, my = sx / n, sz / n, sy / n
	local slopeX, slopeZ = (sxy - n * mx * my) / (sxx - n * mx * mx), (szy - n * mz * my) / (szz - n * mz * mz)
	-- no more than this: the server counts hits on the lamp and the eye as if it stood straight
	return clamp(math.deg(math.atan(-slopeZ)) * 0.8, -4.5, 4.5), clamp(math.deg(math.atan(slopeX)) * 0.8, -4.5, 4.5), clamp(my - slopeZ * mz * 0.5, -1.5, 1.5), sagX, sagZ, sagUp / 3
end

-- Follows a goal with weight: it starts slowly, goes a little too far and settles. pace: how stiff it is
local function heave(s, goal, dt, pace)
	local n = math.max(1, math.ceil(dt * 120))
	local h = math.min(dt, 0.1) / n
	for name, now in s.at do
		local v = s.v[name]
		for _ = 1, n do
			v += ((goal[name] - now) * pace * pace - v * 1.25 * pace) * h
			now += v * h
		end
		s.at[name], s.v[name] = now, v
	end
end
---------------------------------------------------------------- the Scuttler
-- Legs like the Keeper's, but small and quick: two bones, short steps, and it can leave the ground
local LOW, DEEP = 3, 3.2 -- studs a foot can go up or down
local SMALL_TRY = { { 0, 0 }, { 0.9, 0 }, { -0.8, 0 }, { 0, 1 }, { 0, -1 }, { 0.9, 1 }, { 0.9, -1 } }
local function smallLegs(r)
	local legs = legsOf(r)
	if not legs then return nil end
	for i, leg in legs do
		local part = leg.shin.Part1
		local name = part.Name:sub(5)
		local frame, knee = hinge(r, "Thigh" .. name), hinge(r, "Shin" .. name)
		-- the very end of the leg: down its middle to where the part ends
		local mid = (knee * leg.shin.C1:Inverse()).Position
		local way = mid - knee.Position
		leg.tip = knee.Position + way * ((knee.Position.Y - mid.Y + part.Size.Y / 2) / math.max(0.1, -way.Y))
		leg.frame = frame
		local a, b = frame:VectorToObjectSpace(knee.Position - frame.Position), frame:VectorToObjectSpace(leg.tip - knee.Position)
		leg.side = a.X + b.X
		leg.la, leg.lb = math.sqrt(a.Y ^ 2 + a.Z ^ 2), math.sqrt(b.Y ^ 2 + b.Z ^ 2)
		leg.ta, leg.tb = math.atan2(a.Y, -a.Z), math.atan2(b.Y, -b.Z)
		-- where it stands: a little wider than it was built, the front pair ahead and the back pair behind
		leg.home = leg.tip + leg.out * 0.35 + Vector3.new(0, 0, ({ -0.45, 0, 0.45 })[(i - 1) % 3 + 1])
		leg.home = Vector3.new(leg.home.X, -r.base.Size.Y / 2 - 2.1, leg.home.Z)
		leg.group = leg.turn == 0 and 1 or 2
		leg.late = ({ 0.14, 0, 0.07 })[(i - 1) % 3 + 1]
		leg.look, leg.air, leg.high = 0, 0, 0
	end
	return legs
end
local function reachTip(leg, pose, spot)
	local frame = pose * leg.frame
	local t = frame:PointToObjectSpace(spot)
	local flat = math.max(0.4, math.sqrt(t.X ^ 2 + t.Z ^ 2))
	local yaw = clamp(math.atan2(-t.X, -t.Z) - math.asin(clamp(-leg.side / flat, -0.9, 0.9)), -1.25, 1.25)
	local q = CFrame.Angles(0, -yaw, 0) * t
	local far = clamp(math.sqrt(q.Y ^ 2 + q.Z ^ 2), math.abs(leg.la - leg.lb) + 0.15, leg.la + leg.lb - 0.02)
	local to = math.atan2(q.Y, -q.Z)
	local thigh = to + math.acos(clamp((leg.la ^ 2 + far ^ 2 - leg.lb ^ 2) / (2 * leg.la * far), -1, 1))
	local shin = math.atan2(far * sin(to) - leg.la * sin(thigh), far * math.cos(to) - leg.la * math.cos(thigh))
	local a, b = thigh - leg.ta, shin - leg.tb
	leg.thigh.Transform = CFrame.fromEulerAnglesYXZ(a, yaw, 0)
	leg.shin.Transform = CFrame.Angles(b - a, 0, 0)
end
-- What is under its belly and in front of its claws. Also whether it stands on anything at all
local function sniff(r)
	local base = r.base.CFrame
	local floor = -r.base.Size.Y / 2 - 2.1
	local below = workspace:Raycast(base.Position, Vector3.new(0, floor - 1.6, 0), footing)
	r.loft = below == nil
	local up = 0
	for z = -2.6, 2.6, 2.6 do
		local hit = workspace:Raycast(base * Vector3.new(0, 1, z), Vector3.new(0, floor - 1, 0), footing)
		if hit then up = math.max(up, base:PointToObjectSpace(hit.Position).Y - floor - r.belly) end
	end
	r.hull = clamp(up, 0, 1.4)
	for side, x in { R = 2.6, L = -2.6 } do
		local high = 0
		local wall = workspace:Raycast(base * Vector3.new(x, -0.6, -2), base.LookVector * 7, footing)
		if wall and wall.Normal.Y < 0.62 then high = 50 * clamp(1.2 - wall.Distance / 7, 0, 1) end
		for _, z in { -5, -7.5 } do
			local hit = workspace:Raycast(base * Vector3.new(x, 2.5, z), Vector3.new(0, floor - 2.5, 0), footing)
			if hit then high = math.max(high, math.deg(math.atan((base:PointToObjectSpace(hit.Position).Y - floor - 0.7) / (-z - 2)))) end
		end
		r["over" .. side] = clamp(high, 0, 50)
	end
end
-- Moves the feet. v: its speed, seen from itself. Returns how the ground lies (degrees nose up, degrees rolled left, studs higher)
-- and which three are in the air: 1 to -1
local function scurry(r, dt, v)
	local base, legs = r.base.CFrame, r.legs
	local near = r.near
	if near then refresh() end
	local check = near and r.t > (r.feelAt or 0)
	if check then
		r.feelAt = r.t + 0.1
		local was = r.loft
		sniff(r)
		if was and not r.loft then
			-- down again: it catches itself with all six
			r.body.v.up -= 7
			for _, leg in legs do leg.at, leg.u, leg.firm = stand(base * leg.home, LOW, DEEP) or base * leg.home, nil, true end
			puff(base * Vector3.new(0, -3.5, 0), 5)
		end
	elseif not near then
		r.loft, r.hull, r.overR, r.overL = false, 0, 0, 0
	end
	local fast = math.max(v.Magnitude, math.abs(r.turn) * 4.5)
	local time = clamp(3.3 / math.max(fast, 0.1), 0.145, 0.3)
	local busy = { false, false }
	for _, leg in legs do
		local home = base * leg.home
		if not leg.at or ((leg.at - home) * LEVEL).Magnitude > 7 then leg.at, leg.u = near and stand(home, LOW, DEEP) or home, nil end
		if r.loft then
			-- in the air: the legs hang in and trail behind
			local hang = base * (leg.home - leg.out * 0.7 + Vector3.new(0, -0.3, 0) - v * 0.03)
			leg.at, leg.u, leg.air = leg.at:Lerp(hang, 1 - math.exp(-16 * dt)), nil, 0
		elseif check and not leg.u then
			local under = stand(leg.at, LOW, DEEP)
			leg.lost = (not under and leg.firm) or (under ~= nil and math.abs(under.Y - leg.at.Y) > 0.25)
		end
		if leg.u then busy[leg.group] = true end
	end
	if not r.loft and not r.down and not busy[1] and not busy[2] then
		local g = r.lastStep == 1 and 2 or 1
		for _ = 1, 2 do
			local worst = 0
			for _, leg in legs do if leg.group == g then worst = math.max(worst, leg.lost and 9 or ((leg.at - base * leg.home) * LEVEL).Magnitude) end end
			if worst > 0.45 then
				r.lastStep = g
				for _, leg in legs do if leg.group == g then leg.u, leg.from, leg.to, leg.time, leg.high = -leg.late, leg.at, nil, 0.3, 0 end end
				break
			end
			g = 3 - g
		end
	end
	local lift = 0.75 + 0.35 * clamp(fast / 20, 0, 1)
	local n, sy, sxx, szz, sxy, szy, sx, sz, three = 0, 0, 0, 0, 0, 0, 0, 0, 0
	for _, leg in legs do
		if leg.u then
			leg.time = math.min(leg.time, time)
			leg.u += dt / leg.time
			local u = clamp(leg.u, 0, 1)
			if not leg.to or u < 0.6 and r.t > leg.look then
				leg.look = r.t + 0.05
				local go = (v + Vector3.new(0, r.turn, 0):Cross(leg.home)) * LEVEL
				local want = base * (leg.home + go * ((1 - u) * leg.time + leg.time * 0.55))
				leg.goalHigh = 0
				if near then
					local out, ahead = base:VectorToWorldSpace(leg.out), base:VectorToWorldSpace(leg.ahead)
					-- a wall in the way: it stands in front of it
					local way = (want - leg.from) * LEVEL
					if way.Magnitude > 0.2 then
						local wall = workspace:Raycast(leg.from * LEVEL + Vector3.new(0, want.Y + LOW, 0), way, footing)
						if wall then want -= way.Unit * math.min(way.Magnitude, way.Magnitude - wall.Distance + 0.6) end
					end
					leg.goal = nil
					for _, o in SMALL_TRY do
						leg.goal = stand(want + out * o[1] + ahead * o[2], LOW, DEEP)
						if leg.goal then break end
					end
					leg.firm = leg.goal ~= nil
					leg.goal = leg.goal or want
					for i = 1, 3 do
						local mid = leg.from:Lerp(leg.goal, i / 4)
						local hit = workspace:Raycast(mid + Vector3.new(0, LOW, 0), Vector3.new(0, -LOW, 0), footing)
						if hit then leg.goalHigh = math.max(leg.goalHigh, hit.Position.Y - mid.Y) end
					end
				else
					leg.goal = want
				end
				leg.to = leg.to or leg.goal
			end
			leg.to = leg.to:Lerp(leg.goal, 1 - math.exp(-30 * dt))
			leg.high = toward(leg.high, leg.goalHigh, dt, 40)
			local arc = u < 0.35 and smooth(u / 0.35) or u < 0.5 and 1 or 1 - ((u - 0.5) / 0.5) ^ 2
			local flat = leg.from:Lerp(leg.to, smooth(clamp((u - 0.06) / 0.88, 0, 1)))
			local level = leg.from.Y + (leg.to.Y - leg.from.Y) * smooth(clamp(u / 0.55, 0, 1))
			leg.at = Vector3.new(flat.X, level + arc * (lift + leg.high), flat.Z)
			leg.air = arc
			if leg.u >= 1 then
				leg.at, leg.u, leg.air, leg.lost = leg.goal, nil, 0, false
				-- the body feels every foot that lands
				r.body.v.up -= 0.8
				r.body.v.z += (leg.home.X > 0 and -1 or 1) * 13
				r.body.v.x += (leg.home.Z < 0 and -1 or 1) * 6
				Sounds.at("StepClaw", leg.at)
			end
		end
		local y = base:PointToObjectSpace(leg.u and leg.to and leg.from:Lerp(leg.to, clamp(leg.u, 0, 1)) or leg.at).Y - leg.home.Y
		local x, z = leg.home.X, leg.home.Z
		n += 1 sy += y sx += x sz += z sxx += x * x szz += z * z sxy += x * y szy += z * y
		three += leg.air * (leg.group == 1 and 1 or -1) / 3
	end
	if r.loft then return 0, 0, 0, 0 end
	local mx, mz, my = sx / n, sz / n, sy / n
	local slopeX, slopeZ = (sxy - n * mx * my) / (sxx - n * mx * mx), (szy - n * mz * my) / (szz - n * mz * mz)
	-- no more than this: the server counts hits as if it stood straight
	return clamp(math.deg(math.atan(-slopeZ)) * 0.9, -17, 17), clamp(math.deg(math.atan(slopeX)) * 0.9, -17, 17), clamp(my, -1, 1), three
end
function moves.Grunt(r, dt)
	local j, a, k, d = r.joints, r.aim, r.kick, r.fallen
	local up, hit = phase(r, "Claws")
	a *= 1 - math.max(up, hit)
	if not j.Body then return end
	if not r.body then
		r.body = { at = { x = 0, z = 0, y = 0, up = 0 }, v = { x = 0, z = 0, y = 0, up = 0 } }
		r.land = { at = { x = 0, z = 0, up = 0 }, v = { x = 0, z = 0, up = 0 } }
		r.jar = { at = { x = 0, z = 0, y = 0, up = 0, back = 0, side = 0 }, v = { x = 0, z = 0, y = 0, up = 0, back = 0, side = 0 } }
		r.swift, r.liftR, r.liftL, r.hull = Vector3.zero, 0, 0, 0
		r.belly = (hinge(r, "Body") * j.Body.C1:Inverse()).Position.Y - j.Body.Part1.Size.Y / 2 + r.base.Size.Y / 2 + 2.1 - 0.15 -- how high it is off the ground
	end
	r.legs = r.legs or smallLegs(r)
	-- its speed now. r.flow comes after it, so the two are apart while it starts, stops or turns
	local at = r.base.CFrame
	local step = r.mark and at.Position - r.mark or Vector3.zero
	r.mark = at.Position
	if step.Magnitude < 8 then r.swift = r.swift:Lerp(at:VectorToObjectSpace(step / dt), 1 - math.exp(-14 * dt)) end
	local v = r.swift * LEVEL
	local jerk = (r.swift - r.flow) * LEVEL
	local go, run = clamp(v.Magnitude / 11, 0, 1), clamp((v.Magnitude - 13.5) / 7, 0, 1)
	local tx, tz, ty, three = 0, 0, 0, 0
	if r.legs then tx, tz, ty, three = scurry(r, dt, v) end
	heave(r.land, { x = tx, z = tz, up = math.max(ty, r.hull) }, dt, 13)
	-- It starts with its nose up, stops with its nose down, leans into turns and gets low to run
	heave(r.body, {
		x = clamp(-1.3 * jerk.Z, -11, 11) - 4 * run,
		z = clamp(1.1 * jerk.X, -9, 9) + clamp(r.turn * v.Magnitude * 0.12, -7, 7),
		y = 3 * three * go,
		up = -0.12 * go - 0.28 * run - (r.loft and 0.2 or 0),
	}, dt, 15)
	-- Recoil. Every round knocks it away from where the gun points, the first one hardest. A claw blow bounces it back off its front legs
	local jar = r.jar
	if r.rounds then
		local way = r.goal and at:PointToObjectSpace(r.goal) * LEVEL or Vector3.zero
		way = way.Magnitude > 1 and way.Unit or Vector3.new(0, 0, -1)
		r.burst = r.burstAt == r.actAt and r.burst + 1 or 1
		r.burstAt = r.actAt
		local hard = math.min(r.rounds, 2) * (r.burst == 1 and 2 or 1)
		jar.v.back -= way.Z * 15 * hard
		jar.v.side -= way.X * 15 * hard
		jar.v.x -= way.Z * 150 * hard
		jar.v.z += (way.X * 150 + (r.burst % 2 == 0 and 38 or -38)) * hard
		jar.v.y += (r.burst % 3 - 1) * 30 * hard
		jar.v.up -= 5 * hard
		r.rounds = nil
	end
	if r.act == "Claws" and r.blowAt ~= r.actAt and r.t - r.actAt >= r.mob.Attacks.Claws.Wind + 0.07 then
		r.blowAt = r.actAt
		if r.busy == "Claws" and not r.down then
			jar.v.back += 62
			jar.v.x += 520
			jar.v.up += 9
			if r.near and r.legs then
				for _, leg in r.legs do if leg.first and leg.at then puff(leg.at + Vector3.new(0, 0.2, 0), 2) end end
			end
		end
	end
	heave(jar, { x = 0, z = 0, y = 0, up = 0, back = 0, side = 0 }, dt, 18)
	local b, l, q = r.body, r.land.at, jar.at
	local sink = 2 * d + 0.6 * a + 0.5 * up - 0.12 * sin(r.t * 2) * (1 - go)
	-- it draws back, then throws itself forward with both claws
	local transform = CFrame.new(q.side, b.at.up + l.up + q.up - sink, 1.1 * up - 2.2 * hit + q.back)
		* CFrame.fromEulerAnglesYXZ(rad(b.at.x + l.x + q.x + 7 * r.hurt), rad(b.at.y + q.y), rad(b.at.z + l.z + q.z + 9 * d))
	j.Body.Transform = transform
	if r.legs then
		local pose = j.Body.C0 * transform * j.Body.C0:Inverse()
		for _, leg in r.legs do reachTip(leg, pose, at:PointToObjectSpace(leg.at)) end
	end
	point(r, "Turret", dt, r.track * (1 - d), { 180, 50, 24 }, -16 * d - 0.6 * b.at.x, 30 * sin(r.t * 0.7 + r.seed) * (1 - d) * (1 - 0.6 * go), 1.1 * k)
	-- the claws hang loose: they come after the body, and go up over what is in front of them
	r.liftR, r.liftL = toward(r.liftR, r.overR or 0, dt, 12), toward(r.liftL, r.overL or 0, dt, 12)
	local whip = clamp(-0.09 * (b.v.x + 0.8 * jar.v.x) - 1.6 * b.v.up, -16, 16)
	for s, side in { [1] = "R", [-1] = "L" } do
		local idle = sin(r.t * 1.3 + r.seed + s) * (1 - 0.7 * go)
		local over = r["lift" .. side] * (1 - d) * (1 - hit)
		local free = (1 - d) * (1 - math.max(up, hit))
		bend(j["Arm" .. side], 5 * idle + 28 * a - 6 * k - 22 * d + 48 * up - 8 * hit + over + (whip + 5 * three * s * go + 9 * run) * free, s * (11 * a - 34 * up + 12 * hit + 7 * run * free))
		bend(j["Claw" .. side], 4 * idle + 12 * a - 10 * d + 14 * up - 6 * hit - 0.35 * over + 0.5 * whip * free, s * (6 * idle - 24 * a - 20 * up + 26 * hit))
		bend(j["Pincer" .. side], 0, s * (32 * a - 8 * k + 44 * up - 14 * hit + 24 * snap(r.t * 1.9 + r.seed + s * 1.6) * (1 - a) * (1 - d)))
	end
end

---------------------------------------------------------------- the Diver
-- DiverMoves moves it. Shot down its knees give way, then it goes limp: Ragdolls
local Diver = require(RS.Saltline:WaitForChild("DiverMoves"))
Diver.setup({ footing = footing, refresh = refresh, puff = puff, sound = Sounds.at })
moves.Brute = Diver.step

-- How the Keeper dies, seconds after the last hit: thrown back, its front legs give way, then the rest comes down and rocks
local FALL = {
	{ 0, 0, 0, 0, 0 }, { 0.28, 7, -2, 1, 1.6 }, { 0.5, 6, -2, 0.8, 1.6 }, { 1.05, -11, 3, -3.4, -1.5 }, { 1.35, -9, 4, -3.2, -1.5 },
	{ 1.8, -2, 8, -6.4, -1 }, { 2.05, -3.4, 5.5, -5.7, -1 }, { 2.35, -2, 7, -6.4, -1 }, { 3.4, -2.4, 7.4, -6.6, -1 },
} -- seconds, nose up, roll to the left, up, back
local function falling(t)
	for i = 2, #FALL do
		local a, b = FALL[i - 1], FALL[i]
		if t < b[1] then
			local u = (t - a[1]) / (b[1] - a[1])
			u = b[4] < a[4] - 1 and u * u or smooth(u) -- it falls faster and faster
			return a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u, a[4] + (b[4] - a[4]) * u, a[5] + (b[5] - a[5]) * u
		end
	end
	local e = FALL[#FALL]
	return e[2], e[3], e[4], e[5]
end

-- The Keeper. What it shoots with is what comes up: the eye (jaws and claw open wide), the cannon (its barrels spin) or a missile rack.
-- The whole body works along: it draws back before a blow, throws its weight in, and every shot pushes it.
-- Shots count against where the server has it, standing straight. So while it lives it leans only a few degrees, or the eye and the lamp
-- would not be where they look to be
function moves.Boss(r, dt)
	local j, k, d, n = r.joints, r.kick, r.fallen, r.stun
	local eye, gun = r.guns.Muzzle or 0, r.guns.CannonMuzzle or 0
	local drawn, hit = phase(r, "Slam")
	local lifted, stomped = phase(r, "Stomp")
	local open, shut = phase(r, "Clamp")
	-- with somebody in its claw: up with them, then down into the ground
	local haul, crush = 0, 0
	if r.act == "Clamp" and r.crushAt and r.crushAt >= r.actAt then
		local c = r.t - r.crushAt - r.crushFor
		if c < -0.1 then haul = 1 elseif c < 0.6 then crush = 1 - math.max(0, c) / 0.6 end
	elseif r.act == "Clamp" and r.gripAt and r.gripAt >= r.actAt and not r.letAt then
		haul = 0.6
	end
	-- Missiles: it stops, digs its feet in and gets low, and both racks swing up and light up. Every volley knocks it back
	if not r.rack then
		r.rack = { at = { open = 0, R = 0, L = 0 }, v = { open = 0, R = 0, L = 0 } }
		r.jar = { at = { x = 0, z = 0, up = 0, back = 0 }, v = { x = 0, z = 0, up = 0, back = 0 } }
	end
	r.brace = r.busy == "Missiles" and not r.down
	heave(r.rack, { open = r.brace and r.t - r.actAt > 0.1 and 1 or 0, R = 0, L = 0 }, dt, r.brace and 13 or 7)
	local set, jar = r.rack.at.open, r.jar
	if r.volley then
		local both = (r.volley.RackMuzzleR and 0.5 or 0) + (r.volley.RackMuzzleL and 0.5 or 0)
		r.volleys = r.volleyAt == r.actAt and r.volleys + 1 or 1
		r.volleyAt = r.actAt
		local hard = both * (r.volleys == 1 and 1.35 or 1)
		jar.v.back += 46 * hard
		jar.v.up -= 24 * hard
		jar.v.x += 33 * hard
		jar.v.z += (r.volleys % 2 == 0 and 11 or -11) * hard
		-- with one rack left it is thrown round to that side
		if both < 1 then jar.v.z += (r.volley.RackMuzzleR and -16 or 16) end
		for side in { R = true, L = true } do if r.volley["RackMuzzle" .. side] then r.rack.v[side] += 40 end end
		if r.near and r.legs then
			for _, leg in r.legs do if leg.at and leg.tip.Z > 8 then puff(leg.at + Vector3.new(0, 0.4, 0), r.volleys == 1 and 9 or 4) end end
		end
		r.volley = nil
	end
	heave(jar, { x = 0, z = 0, up = 0, back = 0 }, dt, 12)
	r.legs = r.legs or keeperLegs(r)
	local tiltX, tiltZ, rise, sagX, sagZ, sagUp = 0, 0, 0, 0, 0, 0
	if r.legs then tiltX, tiltZ, rise, sagX, sagZ, sagUp = tread(r, dt) end
	local blow = math.max(hit, stomped, shut, crush)
	local calm = (1 - blow) * (1 - math.min(1, n))
	-- stopped short or pushed aside: the mass on top keeps going
	r.drift = (r.drift or r.flow):Lerp(r.flow, 1 - math.exp(-3 * dt))
	local jolt = r.flow - r.drift
	r.body = r.body or { at = { x = 0, y = 0, z = 0, up = 0, back = 0 }, v = { x = 0, y = 0, z = 0, up = 0, back = 0 } }
	heave(r.body, {
		-- nose up
		x = calm * (0.5 * sin(r.t * 1.1 - 0.6) + clamp(r.flow.Z * 0.14, -1.2, 1.2) - clamp(jolt.Z * 0.9, -3, 3)) + 0.5 * calm * sagX + 3 * lifted - 2.6 * stomped + 1.8 * drawn - 2.8 * hit + 1.2 * open - 2.4 * shut
			+ 2 * haul - 2.6 * crush - 1.2 * gun - 1.2 * eye * r.aim + 4.5 * k * eye - 1.4 * n + 1.3 * set,
		-- turned to the left: away with the big claw, then after it
		y = clamp(r.turn * 2.2, -1.8, 1.8) - 3.2 * drawn + 3.4 * hit - 2 * open + 2.4 * shut - 1.4 * haul + 2 * crush + 0.8 * gun + 1.2 * k * gun,
		-- rolled to the left: the side whose legs are in the air sags
		z = 0.55 * sagZ + calm * clamp(jolt.X * 0.8, -2.5, 2.5) + 0.35 * calm * sin(r.t * 0.7) + clamp(r.turn * 1.6, -1.2, 1.2) - 1.4 * drawn + 1.6 * hit - 1.2 * haul + 0.8 * gun + n * (1.6 + 0.9 * sin(r.t * 2.1)),
		up = 0.22 * calm * sin(r.t * 1.1) - 0.35 * sagUp + 0.5 * lifted - 1.7 * stomped + 0.4 * drawn - 1.2 * hit - 0.5 * open - 1.2 * shut
			+ 0.6 * haul - 1.4 * crush - 0.6 * gun - 0.7 * eye - 1.2 * set - n * (0.8 + 0.25 * sin(r.t * 3.3)),
		back = 0.7 * lifted - 0.5 * stomped + 1.1 * drawn - 1.9 * hit + 0.8 * open - 1.5 * shut + 0.5 * haul - 1 * crush + 0.9 * k * gun + 2 * k * eye,
	}, dt, blow > 0.05 and 26 or (k > 0.15 or r.busy) and 13 or 8)
	local dead = r.down and r.t - r.down
	r.liftR = toward(r.liftR or 0, d == 0 and r.overR or 0, dt, 5)
	r.liftL = toward(r.liftL or 0, d == 0 and r.overL or 0, dt, 5)
	rise = math.max(rise, dead and rise or r.hull or 0)
	-- the ground under its feet: slower, it is a house on legs
	r.land = r.land or { at = { x = tiltX, z = tiltZ, up = rise }, v = { x = 0, z = 0, up = 0 } }
	heave(r.land, { x = tiltX, z = tiltZ, up = rise }, dt, 4.5)
	local b = r.body.at
	local x, y, z, up, back = b.x + jar.at.x, b.y, b.z + jar.at.z, b.up + jar.at.up, b.back + jar.at.back
	if gun > 0.3 then -- the whole hull rattles while the cannon runs
		x += 0.45 * k * sin(r.t * 71)
		z += 0.6 * k * sin(r.t * 57)
	end
	if dead then
		local fx, fz, fu, fb = falling(dead)
		local left = math.max(0, 1 - dead / 0.25)
		x, y, z, up, back = x * left + fx, y * left, z * left + fz, up * left + fu, back * left + fb
	end
	if j.Body and r.legs then
		local land = r.land.at
		local lean = CFrame.new(0, up + land.up, back) * CFrame.Angles(rad(land.x), 0, rad(land.z)) * CFrame.fromEulerAnglesYXZ(rad(x), rad(y), rad(z))
		j.Body.Transform = lean
		local pose = j.Body.C0 * lean * j.Body.C0:Inverse()
		local slide = dead and 9 * clamp(-up / 6.4, 0, 1) or 0 -- its legs slide apart under it
		for _, leg in r.legs do
			local spot = r.base.CFrame:PointToObjectSpace(leg.at) + leg.out * slide
			local tilt = 0.35 * (leg.air or 0)
			if leg.first and lifted > 0 then -- the front pair comes up for a stomp
				spot += Vector3.new(0, 7.5, -2.5) * lifted
				tilt += 0.4 * lifted
			end
			reachFoot(leg, pose, spot, tilt)
		end
	end
	-- dust where its weight comes down
	if r.near and r.act and not dead then
		local wind = r.mob.Attacks[r.act] and r.mob.Attacks[r.act].Wind
		if r.act == "Stomp" and r.t - r.actAt >= wind + 0.06 and r.thud ~= r.actAt and r.legs then
			r.thud = r.actAt
			for _, leg in r.legs do if leg.first then puff(leg.at + Vector3.new(0, 0.5, 0), 26) end end
		end
	end
	if dead and r.near then
		for i, at in { 1.05, 1.8 } do
			if dead >= at and (r.crash or 0) < i then
				r.crash = i
				for a = 1, 4 do puff(r.base.CFrame * Vector3.new(a % 2 == 0 and 9 or -9, -r.base.Size.Y / 2 - 6.5, i == 1 and -14 or a > 2 and 12 or -8), 16) end
			end
		end
	end
	local slow, limp = sin(r.t * 0.8), n + d
	clawMove(r, dt, {
		x = 3 * slow + 24 * eye - 14 * limp + r.liftR + 20 * lifted - 12 * stomped - 9 * set + 2.6 * jar.at.x + (dead and 26 * math.max(0, 1 - dead / 0.7) + 34 * smooth((dead - 0.45) / 0.75) - 10 * smooth((dead - 1.3) / 0.6) or 6 * n), y = 8 * eye + 3 * sin(r.t * 0.5), f = 3 * sin(r.t * 0.8 - 0.7) + 16 * eye - 8 * limp,
		w = -14 * eye + 5 * slow, p = 24 * eye - 30 * k * eye - 22 * snap(r.t * 1.1) * (1 - eye) * (1 - n),
	})
	bend(j.ArmL, 2 * sin(r.t * 0.8 + 1) + 5 * gun - 14 * limp + r.liftL - 5 * set + 2.8 * jar.at.x + 9 * lifted - 7 * stomped + 5 * drawn - 5 * hit + (dead and 22 * math.max(0, 1 - dead / 0.7) + 36 * smooth((dead - 0.45) / 0.75) - 6 * smooth((dead - 1.3) / 0.6) or 6 * n), -6 * gun)
	-- the cannon arm follows whoever it fights: the forearm part of the way, the cannon the rest
	local left, high = bearing(r, "ForeL")
	local on = r.track * (1 - math.min(1, limp))
	r.foreX, r.foreY = toward(r.foreX, 0.35 * on * clamp(high, -40, 40), dt, 5), toward(r.foreY, 0.35 * on * clamp(left, -70, 70), dt, 5)
	bend(j.ForeL, 2 * slow - 6 * limp + r.foreX, r.foreY)
	point(r, "CannonL", dt, on, { 55, 45, 40 }, -6 * limp, 5 * sin(r.t * 0.6), 0.9 * k * gun)
	r.spin = (r.spin + dt * (900 * gun + 20)) % 360
	bend(j.Barrels, 0, 0, r.spin)
	for side, out in { R = -1, L = 1 } do
		local rackJoint = j["Rack" .. side]
		if rackJoint then
			local shake = r.brace and sin(r.t * 47 + out) * 0.5 * set or 0
			rackJoint.Transform = CFrame.fromEulerAnglesYXZ(rad(40 * set + shake + 5 * r.rack.at[side]), rad(9 * out * set), 0) * CFrame.new(0, 0, 1.5 * r.rack.at[side])
		end
	end
	local chew = 5 * math.max(0, sin(r.t * 2.3)) + 24 * eye + 20 * n + 22 * lifted + 14 * math.max(drawn, open) + (dead and 26 * math.max(0, 1 - dead / 1.2) or 0)
	bend(j.JawR, 10 * eye, -chew)
	bend(j.JawL, 10 * eye, chew)
	-- thin things trail behind the body
	local whip = clamp(-1.1 * (r.body.v.x + 0.6 * jar.v.x) - 1.4 * (r.body.v.up + 0.5 * jar.v.up), -22, 22)
	r.whip = toward(r.whip or 0, whip, dt, 12)
	bend(j.StalkR, -6 * slow - 34 * limp + r.whip, 14 * sin(r.t * 0.9))
	bend(j.StalkL, -6 * sin(r.t * 0.8 + 0.9) - 34 * limp + r.whip, 14 * sin(r.t * 0.9 + 1.4))
	bend(j.AnchorL, 7 * sin(r.t * 1.2) + clamp(r.flow.Z * 1.5, -14, 14) + r.whip, 0, -4 * b.z)
	r.lamp = ((r.lamp or 0) + dt * (30 + 260 * eye) * (1 - limp * 0.9)) % 360
	bend(j.Lamp, 0, r.lamp)
	-- the lighthouse breaks when it hits the ground and goes on leaning
	local broken = dead and clamp((dead - 1.7) / 0.35, 0, 1) ^ 2 * 9 + smooth((dead - 2.1) / 1.6) * 8 or 0
	bend(j.Tower, dead and -0.4 * broken or 0, 0, -broken)
	-- the weak points glow in and out, and flicker while it is stunned
	local glow = d > 0.05 and 0 or n > 0.3 and (math.random() < 0.5 and 1 or 0.2) or 0.5 + 0.5 * sin(r.t * 3)
	for part, color in r.glows do
		local lit = part.Name:sub(1, 4) == "Rack" and math.max(glow, 1.5 * clamp(set, 0, 1)) or glow
		part.Color = color:Lerp(Color3.new(1, 1, 1), lit * 0.55)
	end
	if (n > 0.3 or d > 0.05) and r.t > (r.smoke or 0) then
		r.smoke = r.t + 0.12
		puff(r.base.CFrame * Vector3.new(math.random(-9, 9), math.random(-2, 14), math.random(-14, 12)), 2)
	end
end

---------------------------------------------------------------- the Drifter
-- DrifterMoves moves it. Shot down, its fans fight on a moment, then it falls: Ragdolls
local Drifter = require(RS.Saltline:WaitForChild("DrifterMoves"))
Drifter.setup({ footing = footing, refresh = refresh })
moves.Drifter = Drifter.hunt -- the hunt's

---------------------------------------------------------------- free roam's flyers
-- They hang in the air like the hunt's do. Besides, their guns follow you, they come down on you, sag when stunned and fall when shot down
local air = {}
-- Down to the ground, once. low: how high its middle lies there
local function plunge(r, low)
	if not r.down then return CFrame.identity end
	if not r.drop then
		local hit = workspace:Raycast(r.base.Position, Vector3.new(0, -140, 0), ground)
		r.drop = math.max(0, (hit and hit.Distance or low) - low)
	end
	if r.fallen > 0.96 and not r.thud then
		r.thud = true
		puff(r.base.Position - Vector3.new(0, r.drop + low - 0.5, 0), r.mob.Big and 40 or 12)
	end
	return CFrame.new(r.base.CFrame:VectorToObjectSpace(Vector3.new(0, -r.drop * r.fallen, 0)))
end
-- Weak points glow in and out, flicker while it is stunned and go out with it
local function glow(r)
	local lit = r.down and 0 or r.stun > 0.3 and (math.random() < 0.5 and 1 or 0.2) or 0.5 + 0.5 * sin(r.t * 3)
	for part, color in r.glows do part.Color = r.down and color:Lerp(Color3.fromRGB(40, 50, 54), r.fallen) or color:Lerp(Color3.new(1, 1, 1), lit * 0.55) end
end
air.Drifter = Drifter.step
-- UrchinMoves moves it. Shot down it drops, blinks and blows up: Ragdolls
air.Urchin = require(RS.Saltline:WaitForChild("UrchinMoves")).step
-- LanternMoves moves it. Shot down it fights for its height a moment, then the bell comes down: Ragdolls
local Lantern = require(RS.Saltline:WaitForChild("LanternMoves"))
Lantern.setup({ puff = puff })
function air.Lantern(r, dt)
	Lantern.step(r, dt)
	glow(r)
	if r.stun > 0.3 and not r.down and r.t > (r.smoke or 0) then
		r.smoke = r.t + 0.14
		puff(r.joints.Body.Part1.Position + Vector3.new(math.random(-6, 6), math.random(-4, 6), math.random(-6, 6)), 2)
	end
end

-- TenderMoves moves it, and draws its repair beam. Shot down its fins fight on a moment, then it falls: Ragdolls
local Tender = require(RS.Saltline:WaitForChild("TenderMoves"))
function air.Tender(r, dt)
	Tender.step(r, dt)
	glow(r)
end

---------------------------------------------------------------- the Roller
-- RollerMoves moves it, on the server too. Dead it goes limp: Ragdolls
local Roller, Ragdolls = require(RS.Saltline:WaitForChild("RollerMoves")), require(RS.Saltline:WaitForChild("Ragdolls"))
local DamageFX = require(RS.Saltline:WaitForChild("DamageFX")) -- smoke and sparks of a hurt machine (SaltlineMobDamage watches their health)
Roller.setup({ puff = puff, ground = ground })
moves.Roller = Roller.step
Ragdolls.listen(remotes:WaitForChild("Effect"), Config)
Ragdolls.thud = puff -- the dust when something big comes down
function Ragdolls.fell(at, kind) -- the wreck of a machine hits the ground
	local size = kind.Size or 5
	Sounds.at(kind.Thud and "BodyHeavy" or size > 5 and "BodyMid" or "BodyLight", at, 1, math.clamp(1.2 - size * 0.03, 0.8, 1.1))
end
local BloodFX = require(RS.Saltline:WaitForChild("BloodFX"))
function Ragdolls.bleed(at, way, kind) if kind.Bleeds then BloodFX.hit(at, way, 1) end end

---------------------------------------------------------------- the Lugworm
-- WormMoves moves it, on the server too. Dead it goes limp, stuck in its hole: Ragdolls
local Worm = require(RS.Saltline:WaitForChild("WormMoves"))
Worm.setup({ puff = puff })
function moves.Lugworm(r, dt)
	local model = r.base.Parent
	if not model or r.down then return end
	r.out = model:GetAttribute("Out") == true
	r.strikes = r.spot and ((r.spot - r.base.Position) * LEVEL).Magnitude or 12
	local to = r.goal and r.goal - r.base.Position - Vector3.new(0, 14, 0)
	r.down_ = to and math.deg(math.atan2(-to.Y, (to * LEVEL).Magnitude))
	r.clock = workspace:GetServerTimeNow() % 86400
	Worm.step(r, dt)
	glow(r)
end

-- The forest's bugs: BugMoves moves them
local Bugs = require(RS.Saltline:WaitForChild("BugMoves"))
Bugs.setup({ bend = bend, toward = toward, hinge = hinge, heave = heave, puff = puff, phase = phase, bearing = bearing, glow = glow, plunge = plunge, stand = stand, refresh = refresh, sounds = Sounds })
for _, name in Bugs.Walkers do moves[name] = Bugs.step end
moves.Egg = Bugs.egg
for _, name in Bugs.Flyers do moves[name], air[name] = Bugs.step, Bugs.step end
-- NipperMoves moves the Nipper. Dead it goes limp: Ragdolls
local Nipper = require(RS.Saltline:WaitForChild("NipperMoves"))
Nipper.setup({ footing = footing, refresh = refresh, puff = puff, sound = Sounds.at })
function moves.Nipper(r, dt)
	Nipper.step(r, dt)
	glow(r)
end
-- ScytherMoves moves the Scyther. Dead it goes limp: Ragdolls
local Scyther = require(RS.Saltline:WaitForChild("ScytherMoves"))
function moves.Scyther(r, dt)
	Scyther.step(r, dt)
	glow(r)
end
-- LeaperMoves moves the Leaper. Dead it goes limp: Ragdolls. SaltlineMobShots shows its acid
local Leaper = require(RS.Saltline:WaitForChild("LeaperMoves"))
function moves.Leaper(r, dt)
	Leaper.step(r, dt)
	glow(r)
end
-- SpitterMoves moves the Spitter. Dead it goes limp: Ragdolls. Its acid is AcidFX too
local Spitter = require(RS.Saltline:WaitForChild("SpitterMoves"))
function moves.Spitter(r, dt)
	Spitter.step(r, dt)
	glow(r)
end

-- RamhornMoves moves the Ramhorn. Dead it goes limp: Ragdolls
local Ramhorn = require(RS.Saltline:WaitForChild("RamhornMoves"))
function moves.Ramhorn(r, dt)
	Ramhorn.step(r, dt)
	glow(r)
end
-- BuzzerMoves moves the Buzzer, in free roam and in the Hunt. Dead its wings give up and it goes limp: Ragdolls. Its acid is AcidFX too
local Buzzer = require(RS.Saltline:WaitForChild("BuzzerMoves"))
Buzzer.setup({ ground = ground, puff = puff })
function moves.Buzzer(r, dt)
	Buzzer.step(r, dt)
	glow(r)
end
air.Buzzer = moves.Buzzer
-- PufferMoves moves the Puffer, and GasFX draws its gas. Dead it swells, bursts and is an empty skin: Ragdolls. SaltlineMobShots shows the bursts
local Puffer, GasFX = require(RS.Saltline:WaitForChild("PufferMoves")), require(RS.Saltline:WaitForChild("GasFX"))
Puffer.setup({ ground = ground, puff = puff, gas = GasFX.puff })
function moves.Puffer(r, dt)
	Puffer.step(r, dt)
	glow(r)
end
air.Puffer = moves.Puffer
-- GloomwingMoves moves the Gloomwing, in free roam and in the Hunt. Dead one side of its wings gives up, it goes round and comes down: Ragdolls
local Gloomwing = require(RS.Saltline:WaitForChild("GloomwingMoves"))
Gloomwing.setup({ ground = ground, puff = puff })
function moves.Gloomwing(r, dt)
	Gloomwing.step(r, dt)
	glow(r)
end
air.Gloomwing = moves.Gloomwing
-- BroodmawMoves moves the Broodmaw and her eggs. Dead her legs give way and she comes down on her orb: Ragdolls. SaltlineMobShots shows the bursts
local Broodmaw = require(RS.Saltline:WaitForChild("BroodmawMoves"))
Broodmaw.setup({ sound = Sounds.at, splat = function(at) -- an egg slaps down
	Sounds.at("Squelch", at, 0.7, 1.4)
	require(RS.Saltline:WaitForChild("AcidFX")).burst(at, 2.4)
end })
function moves.Broodmaw(r, dt)
	Broodmaw.step(r, dt)
	glow(r)
end
function moves.Egg(r, dt) Broodmaw.egg(r, dt) end

-- A small diamond on each weak point, seen from the side it is on
-- side: for eyes that are one part but sit on both sides of a head: -1 or 1
local function tag(part, side)
	local bb = Instance.new("BillboardGui")
	bb.Name, bb.Size, bb.StudsOffset, bb.MaxDistance = "WeakPoint", UDim2.fromOffset(26, 26), Vector3.new(0, 0, part.Size.X / 2 + 1), 230
	bb.LightInfluence, bb.Adornee = 0, part
	if side then
		local at = Instance.new("Attachment")
		at.Name, at.Position, at.Parent = "WeakSide", Vector3.new(side * part.Size.X * 0.4, 0, 0), part
		bb.Adornee, bb.StudsOffset = at, Vector3.new(0, 0, 2)
	end
	local f = Instance.new("Frame")
	f.AnchorPoint, f.Position, f.Size, f.Rotation = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(14, 14), 45
	f.BackgroundColor3, f.BackgroundTransparency, f.BorderSizePixel = Color3.fromRGB(255, 190, 90), 0.75, 0
	local s = Instance.new("UIStroke")
	s.Color, s.Thickness, s.Parent = Color3.fromRGB(255, 190, 90), 2, f
	f.Parent = bb
	bb.Parent = part
	return bb
end

local rigs, fallen = {}, {}
local T = require(RS.Saltline:WaitForChild("MobTools"))
local MOUNT = { Barrels = "CannonL" } -- what turns a barrel, where that is not the part it is on (the Keeper's only spin)
-- The first of these that is there, however far away, has the shapes of its acid made. That takes some seconds, and it is long before it can spit
local ACID, acid = { Leaper = true, Spitter = true, Buzzer = true, Puffer = true, Gloomwing = true, Broodmaw = true }, false
local function add(model)
	if ACID[model.Name] and not acid then
		acid = true
		task.spawn(require(RS.Saltline:WaitForChild("AcidFX")).prepare)
	end
	local mob = Config.mobOf(model)
	local move = mob and air[model.Name] or moves[model.Name]
	local base = move and model:WaitForChild(mob and not mob.Body and "HumanoidRootPart" or "Root", 5)
	if not base or model.Parent ~= folder or rigs[model] then return end -- it can leave and come back meanwhile
	local r = { links = {}, made = {}, move = move, base = base, joints = {}, ways = {}, t = math.random() * 20, owed = math.random() / 15, spin = 0, flow = Vector3.zero, last = base.Position, aim = 0, kick = 0, aiming = false,
		mob = mob, far = mob and mob.Big and FAR_BIG or FAR, face = base.CFrame, turn = 0, step = math.random(), seed = math.random() * 6, probe = 0, actAt = 0, rear = 0, track = 0, foeAt = 0, roundAt = -9, foreX = 0, foreY = 0, sights = {}, pivots = {}, arm = { x = 0, y = 0, s = 0, f = 0, c = 0, w = 0, p = 0 }, fallen = 0, hurt = 0, stun = 0, guns = {}, glows = {}, fire = {} }
	local function take(d)
		if not d:IsA("Motor6D") or not d.Parent or r.joints[d.Parent.Name] then return end
		r.joints[d.Parent.Name] = d
		-- which way an arm hangs out from the middle, seen from the body
		if d.Parent.Name:sub(1, 3) == "Arm" then
			local at = d.C0.Position * Vector3.new(1, 0, 1)
			if at.Magnitude > 0.1 then r.ways[d.Parent.Name] = at.Unit end
		end
	end
	-- the threat line starts at the muzzle, so that goes along with the gun or the eye
	r.tip, r.muzzle = model:FindFirstChild(model.Name == "Drifter" and "Gun" or "Eye"), base:FindFirstChild("Muzzle")
	if r.tip and r.muzzle then r.reach = r.tip.CFrame:PointToObjectSpace(r.muzzle.WorldPosition) end
	table.insert(r.links, model.DescendantAdded:Connect(take))
	for _, d in model:GetDescendants() do take(d) end
	local anchor = model.Name == "Brute" and model:FindFirstChild("HandL")
	if anchor then
		-- the streak its hooks leave in the air
		local a, b, t = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Trail")
		a.Position, b.Position = Vector3.new(0, 0, anchor.Size.Z / 2), Vector3.new(0, 0, anchor.Size.Z * 0.12)
		t.Attachment0, t.Attachment1, t.Enabled, t.Lifetime, t.LightEmission, t.MinLength = a, b, false, 0.24, 0.7, 0.05
		t.Color = ColorSequence.new(Color3.fromRGB(255, 244, 214), Color3.fromRGB(255, 168, 70))
		t.Transparency = NumberSequence.new(0.25, 1)
		a.Parent, b.Parent, t.Parent = anchor, anchor, anchor
		r.trail, r.made = t, { a, b, t }
	end
	if mob then
		local health = model:GetAttribute("Health") or 0
		table.insert(r.links, model:GetAttributeChangedSignal("Health"):Connect(function()
			local new = model:GetAttribute("Health") or 0
			if new < health then r.hurt = 1 end
			health = new
		end))
		local tags = r.made
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				local weak = d.Name ~= "Head" and d:GetAttribute("Weak") -- (the Lugworm's head only counts while its mouth is open)
				if weak and mob.Gaze and d.Name == "Eye" then
					table.insert(tags, tag(d, -1))
					table.insert(tags, tag(d, 1))
				elseif weak then
					local t = tag(d)
					table.insert(tags, t)
					if mob.Brood then -- not while the orb is gone
						table.insert(r.links, model:GetAttributeChangedSignal("Bare"):Connect(function() t.Enabled = not model:GetAttribute("Bare") end))
						t.Enabled = not model:GetAttribute("Bare")
					end
				end
				if mob.Weak and (d.Name == "Core" or d.Name == "Eye" or d.Name:match("^Rack%u?Glow$")) then r.glows[d] = d.Color end
			end
		end
		local function fall()
			r.down = r.t
			for _, t in tags do if t:IsA("BillboardGui") then t:Destroy() end end
			if Ragdolls.KINDS[model.Name] and not fallen[model] then
				fallen[model] = true -- one body each, whatever happens
				task.delay(10, function() fallen[model] = nil end)
				local full = model:GetAttribute("MaxHealth") or mob.Health or 170
				if r.flash then Puffer.calm(r) end
				local cause = model:GetAttribute("Own") and { at = base.Position - Vector3.new(0, 3, 0), way = Vector3.yAxis, power = 1, boom = true, own = true } -- it blew itself up
					or Ragdolls.cause(base.Position + Vector3.new(0, Ragdolls.KINDS[model.Name].High or 0, 0), Ragdolls.sizeOf(model.Name), full)
				local body = Ragdolls.make(model, model.Name, base.CFrame:VectorToWorldSpace(r.flow), cause, full)
				if body and not mob.Flesh then DamageFX.wreck(model, body.model) end -- they go along with the wreck
			end
			if not mob.Flesh and not mob.Big and not Ragdolls.KINDS[model.Name] then task.delay(0.45, Sounds.at, "BodyMid", base.Position) end
			if not mob.Body then puff(base.Position - Vector3.new(0, base.Size.Y / 2, 0), mob.Big and 40 or 8) end
			-- it fades just before the server takes it away
			task.wait(mob.Big and 4.1 or 1.4)
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") and d.Transparency < 1 then TweenService:Create(d, TweenInfo.new(mob.Big and 0.8 or 0.5), { Transparency = 1 }):Play() end
			end
		end
		table.insert(r.links, model:GetAttributeChangedSignal("Down"):Connect(fall))
		if model:GetAttribute("Down") then task.spawn(fall) end -- it went down out of sight
	end
	rigs[model] = r
end
folder.ChildAdded:Connect(add)
-- Far away the small ones leave and later the same model comes back (streaming), so nothing of ours may stay on it
folder.ChildRemoved:Connect(function(model)
	local r = rigs[model]
	rigs[model] = nil
	if not r then return end
	if r.ray then r.ray.at:Destroy() end
	if r.flash then Puffer.calm(r) end
	for _, link in r.links do link:Disconnect() end
	for _, thing in r.made do thing:Destroy() end
	for part, color in r.glows do part.Color = color end
end)
for _, m in folder:GetChildren() do task.spawn(add, m) end

-- The server announces every shot: raise the guns with the threat line, kick back with the bolt
local shots = {}
remotes:WaitForChild("Effect").OnClientEvent:Connect(function(kind, id, muzzle, char, model)
	if kind == "Threat" then
		local r = typeof(muzzle) == "Instance" and rigs[muzzle:FindFirstAncestorOfClass("Model")]
		if r then
			r.aiming, shots[id], r.from = true, r, muzzle.Name
			if r.mob and typeof(char) == "Instance" then r.foe, r.foeAt = char, r.t end
		end
	elseif (kind == "Bolt" or kind == "ThreatEnd") and shots[id] then
		local r = shots[id]
		shots[id], r.aiming = nil, false
		if kind == "Bolt" then r.kick = 1 end
	elseif kind == "MobRing" and rigs[model] then
		rigs[model].spot = id -- where the claw comes down
	elseif kind == "MobGrip" and rigs[id] then
		local r = rigs[id]
		r.gripAt, r.gripFor, r.letAt = r.t, char, nil
	elseif kind == "MobCrush" and rigs[id] then
		rigs[id].crushAt, rigs[id].crushFor = rigs[id].t, char
	elseif kind == "MobLet" and rigs[id] then
		rigs[id].letAt = rigs[id].t
	elseif kind == "MobLaserAt" or kind == "MobSpewAt" then
		local r = typeof(id) == "Instance" and rigs[id:FindFirstAncestorOfClass("Model")]
		if r then r.goal, r.roundAt, r.foeAt = muzzle, r.t, r.t end -- muzzle is where it burns
	elseif kind == "MobRound" or kind == "MobShell" or kind == "MobMissile" or kind == "MobSpit" then
		local r = typeof(id) == "Instance" and rigs[id:FindFirstAncestorOfClass("Model")]
		if r then
			r.kick, r.foeAt = kind == "MobRound" and 0.45 or 1, r.t
			if kind == "MobMissile" then
				r.volley = r.volley or {}
				r.volley[id.Name] = true
			else
				-- muzzle is where it lands
				r.roundAt = r.t
				if kind == "MobRound" then r.rounds = (r.rounds or 0) + 1 else r.shell = true end
				r.goal = kind == "MobRound" and r.goal and r.goal:Lerp(muzzle, 0.6) or muzzle
				if kind ~= "MobSpit" and id.Parent ~= r.base then r.fire[MOUNT[id.Parent.Name] or id.Parent.Name] = { muzzle = id, to = muzzle } end
			end
		end
	end
end)

RunService.PreSimulation:Connect(function(frame)
	Ragdolls.step()
	Broodmaw.skins(frame) -- what hatched eggs leave behind
	if not next(rigs) then return end
	local cam = workspace.CurrentCamera.CFrame
	local eye, ahead = cam.Position, cam.LookVector
	local steps = Players.LocalPlayer:GetAttribute("Saver") and STEPS.Saver or STEPS.Full
	for _, r in rigs do
		local at = r.base.CFrame
		local away = (at.Position - eye).Magnitude
		if away > r.far then
			r.last, r.face, r.owed = at.Position, at, 0
			table.clear(r.fire)
			continue
		end
		-- r.owed: the seconds since it last moved
		r.owed += frame
		local big, every = r.mob ~= nil and r.mob.Big == true, 0
		for _, s in steps do
			if away < s[1] * (big and 3 or 1) then
				every = s[2]
				break
			end
		end
		if away > 40 and (at.Position - eye):Dot(ahead) < away * 0.35 - (big and 60 or 15) then every = STEPS.Unseen end
		-- one that has just fired moves now, however far off it is: the shot leaves along its barrel in this frame
		for _, f in r.fire do if not f.at then every = 0 end end
		if r.owed < every - 0.004 then continue end
		local dt = r.owed
		r.owed = 0
		local step, was = at.Position - r.last, r.face
		r.last, r.face = at.Position, at
		r.t += dt
		local v = step.Magnitude < 20 and at:VectorToObjectSpace(step / dt) or Vector3.zero -- a longer step is a jump to another place
		r.flow = r.flow:Lerp(v, 1 - math.exp(-4 * dt))
		local gun = nil
		if r.mob then
			local act = r.base.Parent and r.base.Parent:GetAttribute("Act")
			if act ~= r.busy then
				r.busy = act
				if act then r.act, r.actAt = act, r.t end
			end
			gun = act and r.mob.Attacks[act] and r.mob.Attacks[act].From
		end
		r.aim += (((r.aiming or gun) and 1 or 0) - r.aim) * (1 - math.exp(-5 * dt))
		r.kick *= math.exp(-7 * dt)
		if r.mob then
			local look = was:VectorToObjectSpace(at.LookVector)
			r.turn = toward(r.turn, clamp(math.atan2(-look.X, -look.Z) / dt, -8, 8), dt, 6)
			r.near = away < (r.mob.Big and 420 or 130)
			-- keeps its guns on them for a while after a shot
			local body = r.foe and r.t - r.foeAt < 6 and r.foe:FindFirstChild("HumanoidRootPart")
			if not body then r.foe = nil end
			if body and r.t - r.roundAt > 0.25 then r.goal = r.goal and r.track > 0.05 and r.goal:Lerp(body.Position, 1 - math.exp(-12 * dt)) or body.Position end
			r.track = toward(r.track, body and not r.down and r.stun < 0.3 and 1 or 0, dt, 6)
			r.hurt *= math.exp(-9 * dt)
			r.stun = toward(r.stun, r.base.Parent and r.base.Parent:GetAttribute("Stun") and 1 or 0, dt, 5)
			r.fallen = r.down and tumble(clamp((r.t - r.down) / (r.mob.Big and 1.7 or 0.75), 0, 1)) or 0
			for name, now in r.guns do r.guns[name] = toward(now, 0, dt, 4) end
			for _, name in gun or r.aiming and { r.from } or {} do r.guns[name] = toward(r.guns[name] or 0, 1, dt, 9) end
		end
		r.move(r, dt)
		-- the barrel is right on the line of its shot as that leaves (SaltlineMobShots draws it after this), then the recoil has it again
		for name, f in r.fire do
			f.at = f.at or r.t
			local much = math.exp(-12 * (r.t - f.at))
			if much < 0.05 or r.down or not f.muzzle:IsDescendantOf(folder) then r.fire[name] = nil else T.onto(r, name, f.muzzle, f.to, much) end
		end
		if r.reach then r.muzzle.Position = at:PointToObjectSpace(r.tip.CFrame * r.reach) end
	end
end)
