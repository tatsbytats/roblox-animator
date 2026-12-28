-- SALTLINE DiverMoves: how the Diver moves on your screen.
-- step(r, dt): r is what SaltlineMobs keeps of each mob. Only the joints: its walk, speed, damage and timing are the server's.
-- Shot dead its knees buckle, then the whole suit comes down (Ragdolls).
local T = require(script.Parent:WaitForChild("MobTools"))
local M = {}
local bend, toward, smooth, point = T.bend, T.toward, T.smooth, T.point
local rad, sin, clamp = math.rad, math.sin, math.clamp
local LEVEL = Vector3.new(1, 0, 1)
local SMALL_TRY = { { 0, 0 }, { 0.9, 0 }, { -0.8, 0 }, { 0, 1 }, { 0, -1 }, { 0.9, 1 }, { 0.9, -1 } }
local footing, refresh, puff, sound = nil, function() end, function(_, _) end, function(_, _, _) end
function M.setup(lent) footing, refresh, puff, sound = lent.footing, lent.refresh or refresh, lent.puff or puff, lent.sound or sound end
local function weigh(s, goal, dt, pace) T.spring(s, goal, dt, pace, 1.25) end
local function hinge(r, name)
	local j = r.joints[name]
	local under = CFrame.identity
	if j.Part0 ~= r.base then under = hinge(r, j.Part0.Name) * r.joints[j.Part0.Name].C1:Inverse() end
	return under * j.C0
end
local function bearing(r, name)
	local j = r.joints[name]
	if not j or not r.goal then return 0, 0 end
	r.pivots[name] = r.pivots[name] or hinge(r, name)
	local d = (r.base.CFrame * r.pivots[name]):PointToObjectSpace(r.goal)
	return d.Magnitude < 3 and 0 or math.deg(math.atan2(-d.X, -d.Z)), d.Magnitude < 3 and 0 or math.deg(math.asin(d.Y / d.Magnitude))
end
-- The anchor. coil: 0 to 1, dragged back low behind it, the whole body wound up. up: over its head. hit: brought down in front, and stuck there.
-- flip: 0 with the ring first, as it carries it, 1 with the hooks first. tug: it wrenches it out of the ground again, twice
local function slash(r)
	if r.act ~= "Anchor" then return 0, 0, 0, 0, 0 end
	local t, wind = r.t - r.actAt, r.mob.Attacks.Anchor.Wind
	if r.busy ~= "Anchor" and t < wind then return 0, 0, 0, 0, 0 end -- it was broken off
	local fall = clamp((t - wind + 0.08) / 0.17, 0, 1)
	local back = smooth((t - wind - 0.72) / 0.5)
	r.slashing = fall > 0 and fall < 1
	local rise = smooth((t - wind * 0.42) / (wind * 0.42))
	local coil = smooth(t / (wind * 0.36)) * (1 - rise)
	local pull = t - wind - 0.38
	local tug = pull > 0 and pull < 0.62 and (sin(pull / 0.62 * math.pi * 2 - math.pi / 2) * 0.5 + 0.5) * (pull < 0.31 and 0.55 or 1) or 0
	return rise * (1 - fall ^ 1.6), fall ^ 1.6 * (1 - back), smooth(t / (wind * 0.6)) * (1 - back), coil, tug
end

-- Two short, heavy legs. A foot stays where it stands, flat on the slope, its heel comes up behind, and the hips sink as far as the lower
-- foot needs. When it charges it runs: both feet leave the ground between steps
local CLIMB, DROP = 2.6, 2.8 -- studs a foot can go up or down
local TOE, HEEL, ANKLE = Vector3.new(0, 0, -1.25), Vector3.new(0, 0, 0.65), Vector3.new(0, 0.5, 0) -- from the spot under the ankle
local function diverLegs(r)
	local legs = {}
	for _, side in { "R", "L" } do
		local thigh, shin, foot = r.joints["UpperLeg" .. side], r.joints["LowerLeg" .. side], r.joints["Foot" .. side]
		if not thigh or not shin or not foot then return nil end
		local hip, knee, ankle = hinge(r, "UpperLeg" .. side), hinge(r, "LowerLeg" .. side).Position, hinge(r, "Foot" .. side).Position
		local a, b, s = knee - hip.Position, ankle - knee, side == "R" and 1 or -1
		table.insert(legs, {
			thigh = thigh, shin = shin, foot = foot, frame = hip, s = s, side = a.X + b.X, high = 0, pitch = 0, air = 0, look = 0,
			la = math.sqrt(a.Y ^ 2 + a.Z ^ 2), lb = math.sqrt(b.Y ^ 2 + b.Z ^ 2), wide = ankle.X + 0.24 * s, slim = ankle.X - 0.1 * s, ta = math.atan2(-a.Z, -a.Y), tb = math.atan2(-b.Z, -b.Y),
			home = Vector3.new(ankle.X + 0.24 * s, -r.base.Size.Y / 2 - 2.5, 0.05 + 0.14 * s),
		})
	end
	return legs
end
-- The ground at a spot: where, and which way it faces
local function floorOf(at)
	local hit = workspace:Raycast(at + Vector3.new(0, CLIMB, 0), Vector3.new(0, -CLIMB - DROP, 0), footing)
	if hit and hit.Normal.Y > 0.6 then return hit.Position, hit.Normal end
	return nil, nil
end
-- A foot in the world: standing on a spot, turned that way, flat on that ground, then tipped over its toes (pitch < 0) or its heel
local function footAt(at, face, normal, pitch)
	local look = face - normal * face:Dot(normal)
	local pin = pitch < 0 and TOE or HEEL
	return CFrame.lookAt(at, at + (look.Magnitude > 0.05 and look or face), normal) * CFrame.new(pin) * CFrame.Angles(rad(pitch), 0, 0) * CFrame.new(-pin)
end
-- Bends the leg so the ankle gets there. pose: where the hips have gone. sole: the foot, seen from the base
local function standOn(leg, pose, sole, limp)
	local frame = pose * leg.frame
	local t = frame:PointToObjectSpace(sole * ANKLE)
	local down = -math.sqrt(math.max(0.04, t.X ^ 2 + t.Y ^ 2 - leg.side ^ 2))
	local roll = clamp((math.atan2(t.Y, t.X) - math.atan2(down, leg.side) + math.pi) % (2 * math.pi) - math.pi, -0.9, 0.9)
	local far = clamp(math.sqrt(down ^ 2 + t.Z ^ 2), 0.7, leg.la + leg.lb - 0.01)
	local to = math.atan2(-t.Z, -down)
	local thigh = to + math.acos(clamp((leg.la ^ 2 + far ^ 2 - leg.lb ^ 2) / (2 * leg.la * far), -1, 1))
	local shin = math.atan2(far * sin(to) - leg.la * sin(thigh), far * math.cos(to) - leg.la * math.cos(thigh))
	local a, b = CFrame.Angles(0, 0, roll) * CFrame.Angles(thigh - leg.ta, 0, 0), CFrame.Angles((shin - leg.tb) - (thigh - leg.ta), 0, 0)
	local c = (frame.Rotation * a * b):Inverse() * sole.Rotation
	if limp > 0 then
		-- going down: nothing holds it any more
		a, b, c = a:Lerp(CFrame.Angles(rad(10 + 6 * leg.s), 0, rad(5 * leg.s)), limp), b:Lerp(CFrame.Angles(rad(-24 - 8 * leg.s), 0, 0), limp), c:Lerp(CFrame.Angles(rad(-28), 0, 0), limp)
	end
	leg.thigh.Transform, leg.shin.Transform, leg.foot.Transform = a, b, c
end
-- What it is about to walk into, and what the anchor hangs over
local function look(r)
	local base = r.base.CFrame
	local floor = -r.base.Size.Y / 2 - 2.5
	r.loft = workspace:Raycast(base.Position, Vector3.new(0, floor - 0.9, 0), footing) == nil
	-- how the ground runs: degrees up ahead of it
	local a, b = floorOf(base * Vector3.new(0, floor, -1.6)), floorOf(base * Vector3.new(0, floor, 1.6))
	r.hill = a and b and clamp(math.deg(math.atan((a.Y - b.Y) / 3.2)), -35, 35) or 0
	local gun = 0
	local wall = workspace:Raycast(base * Vector3.new(2.1, -0.6, -1), base.LookVector * 7.5, footing)
	if wall then gun = 62 * clamp(1.25 - wall.Distance / 7.5, 0, 1) end
	-- and over whatever lies under it, a little ahead of time
	for _, z in { -4, -6, -8 } do
		local hit = workspace:Raycast(base * Vector3.new(2.1, 2, z), Vector3.new(0, floor - 2, 0), footing)
		if hit then gun = math.max(gun, 1.35 * math.deg(math.atan(math.max(0, base:PointToObjectSpace(hit.Position).Y - floor) / (-z - 1)))) end
	end
	r.overR = math.min(gun, 62)
	local up = 0
	for _, z in { -5.5, -3.2, -1.2, 0.8, 2.6 } do
		local hit = workspace:Raycast(base * Vector3.new(-2.8, 1, z), Vector3.new(0, floor - 1, 0), footing)
		if hit then up = math.max(up, base:PointToObjectSpace(hit.Position).Y - floor) end
	end
	r.overL = clamp(up, 0, 2.2)
end
-- Moves the feet. v: its speed, seen from itself. run: 0 walking, 1 at full charge
local function trudge(r, dt, v, run)
	local base, legs, near = r.base.CFrame, r.legs, r.near
	if near then refresh() end
	local check = near and (r.t > (r.feelAt or 0) or math.abs(r.swift.Y) > 12) -- at once when it jumps or falls
	if check then
		r.feelAt = r.t + 0.1
		local was = r.loft
		look(r)
		if was and not r.loft then
			-- it lands with all its weight
			r.body.v.up -= 13
			for _, leg in legs do leg.at, leg.u, leg.face = floorOf(base * leg.home) or base * leg.home, nil, base.LookVector end
			puff(base * Vector3.new(0, -4.5, 0), 10)
		end
	elseif not near then
		r.loft, r.hill, r.overR, r.overL = false, 0, 0, 0
	end
	local pace = v.Magnitude
	-- standing its feet are apart, walking they go almost one in front of the other
	local line = clamp(pace / 3, 0, 1)
	for _, leg in legs do leg.home = Vector3.new(leg.wide + (leg.slim - leg.wide) * line, leg.home.Y, (0.05 + 0.14 * leg.s) * (1 - line)) end
	local fast = math.max(pace, math.abs(r.turn) * 2.2)
	-- shorter steps to the side: its legs would cross
	local aside = pace > 0.5 and math.abs(v.X) / pace or 0
	local time = clamp((2.55 - 0.8 * aside + 2.35 * run) / math.max(fast, 0.1), 0.25, 0.5)
	local early = 1 - 0.3 * run -- running, the next foot leaves before this one is down
	local ready = true
	for _, leg in legs do
		local home = base * leg.home
		if not leg.at or ((leg.at - home) * LEVEL).Magnitude > 6 then
			local at, normal = nil, nil
			if near then at, normal = floorOf(home) end
			leg.at, leg.normal, leg.face, leg.u, leg.firm = at or home, normal or Vector3.yAxis, base.LookVector, nil, at ~= nil
		end
		if r.loft then
			local hang = base * (leg.home + Vector3.new(0, 0.35, 0.5 * leg.s) - v * 0.04)
			leg.at, leg.u, leg.air, leg.pitch = leg.at:Lerp(hang, 1 - math.exp(-14 * dt)), nil, 0, toward(leg.pitch, -28, dt, 10)
			leg.face, leg.normal = base.LookVector, Vector3.yAxis
		elseif check and not leg.u then
			local under = floorOf(leg.at)
			leg.lost = (not under and leg.firm) or (under ~= nil and math.abs(under.Y - leg.at.Y) > 0.3)
		end
		if leg.u and leg.u < early then ready = false end
	end
	-- a leg that is left far behind when it sets off doesn't wait for the other one
	for i, leg in legs do
		local other = legs[3 - i]
		if not leg.u and other.u and other.u > 0.4 and ((base * leg.home - leg.at) * LEVEL).Magnitude > 2 then ready = true end
	end
	if ready and not r.loft and not r.down then
		local way = pace > 0.5 and base:VectorToWorldSpace(v).Unit or Vector3.zero
		for try = 1, 2 do
			local leg = legs[(r.lastStep == 1) == (try == 1) and 2 or 1]
			if leg.u then continue end
			local off = (base * leg.home - leg.at) * LEVEL
			local late = pace > 1.5 and off:Dot(way) or off.Magnitude
			local twist = math.deg(math.acos(clamp((leg.face * LEVEL).Unit:Dot((base.LookVector * LEVEL).Unit), -1, 1)))
			if leg.lost or late > 0.3 or off.Magnitude > 1.7 or twist > 24 then
				r.lastStep = leg == legs[1] and 1 or 2
				leg.u, leg.from, leg.to, leg.time, leg.high = 0, leg.at, nil, clamp(0.6 - 0.12 * off.Magnitude, 0.24, 0.56), 0
				leg.heel, leg.faced, leg.stood = leg.pitch, leg.face, leg.normal
				break
			end
		end
	end
	for _, leg in legs do
		if leg.u then
			leg.time = math.min(leg.time, time)
			leg.u += dt / leg.time
			local u = clamp(leg.u, 0, 1)
			if not leg.to or u < 0.88 and r.t > leg.look then
				leg.look = r.t + 0.04
				local go = (v + Vector3.new(0, r.turn, 0):Cross(leg.home)) * LEVEL
				local reachAhead = math.min(go.Magnitude * (2 * early - 1) * leg.time * 0.5, 1.7 - 0.75 * aside)
				local want = base * (leg.home + go * (1 - u) * leg.time + (go.Magnitude > 0.1 and go.Unit * reachAhead or Vector3.zero))
				leg.goalHigh, leg.goal = 0, nil
				if near then
					local way = (want - leg.from) * LEVEL
					if way.Magnitude > 0.2 then
						-- a wall in the way: the toes stop in front of it
						local wall = workspace:Raycast(leg.from * LEVEL + Vector3.new(0, want.Y + CLIMB, 0), way + way.Unit * 1.3, footing)
						if wall then want -= way.Unit * clamp(way.Magnitude + 1.4 - wall.Distance, 0, way.Magnitude) end
					end
					local out, ahead = base.RightVector * leg.s, base.LookVector
					for _, o in SMALL_TRY do
						leg.goal, leg.goalNormal = floorOf(want + out * o[1] * 0.7 + ahead * o[2] * 0.8)
						if leg.goal then break end
					end
					leg.firm = leg.goal ~= nil
					leg.goal = leg.goal or want
					for i = 1, 3 do
						local mid = leg.from:Lerp(leg.goal, i / 4)
						local hit = workspace:Raycast(mid + Vector3.new(0, CLIMB, 0), Vector3.new(0, -CLIMB, 0), footing)
						if hit then leg.goalHigh = math.max(leg.goalHigh, hit.Position.Y - mid.Y) end
					end
				else
					leg.goal = want
				end
				leg.goalNormal = leg.firm and leg.goalNormal or Vector3.yAxis
				leg.to = leg.to or leg.goal
			end
			leg.to = leg.to:Lerp(leg.goal, 1 - math.exp(-26 * dt))
			leg.high = toward(leg.high, leg.goalHigh, dt, 30)
			local arc = u < 0.55 and smooth(u / 0.55) or 1 - ((u - 0.55) / 0.45) ^ 2.6
			local flat = leg.from:Lerp(leg.to, smooth(clamp((u - 0.1) / 0.8, 0, 1)))
			local level = leg.from.Y + (leg.to.Y - leg.from.Y) * smooth(clamp(u / 0.6, 0, 1))
			local much = clamp(fast / 6, 0.45, 1)
			leg.at = Vector3.new(flat.X, level + arc * ((0.34 + 0.3 * run) * much + leg.high), flat.Z)
			leg.air = arc
			leg.face = leg.faced:Lerp(base.LookVector, smooth(u)).Unit
			leg.normal = leg.stood:Lerp(leg.goalNormal, smooth(u)).Unit
			-- off the toes, knee through, down on the heel
			leg.pitch = u < 0.3 and leg.heel + (-30 * much - 32 * run - leg.heel) * smooth(u / 0.3) or (-30 * much - 32 * run) + (30 * much + 32 * run + 15 * much * (1 - run) - 8 * run) * smooth((u - 0.3) / 0.6)
			if leg.u >= 1 then
				leg.at, leg.u, leg.air, leg.lost, leg.normal = leg.goal, nil, 0, false, leg.goalNormal
				-- the whole suit comes down on it
				local push = clamp(fast / 8, 0.35, 1.5)
				local soft = 0.28 + 0.72 * run -- walking it just walks, dashing every stride hits
				r.body.v.up -= 3.4 * push * soft
				r.body.v.back += 4 * push * soft * (1 - run) - 7 * run -- a step in the dash throws it on
				r.body.v.x -= 26 * push * soft * (1 - run)
				-- and everything that hangs on the suit goes on down
				r.suit.v.nod -= 46 * push * soft
				r.suit.v.gun -= 75 * push * soft
				r.suit.v.anchor -= 60 * push * soft
				if near and fast > 5 then puff(leg.at + Vector3.new(0, 0.2, 0), run > 0.4 and 7 or 2) end
				if near and fast > 1 then sound("StepHeavy", leg.at, clamp(push, 0.5, 1.3)) end
			end
		elseif not r.loft then
			-- standing: the heel comes up when the leg is far behind it
			local behind = (base:PointToObjectSpace(leg.at).Z - leg.home.Z) * clamp(-v.Z / 4, 0, 1)
			local heel = -clamp((behind - 0.3) * 34, 0, 46)
			leg.pitch = heel < -1 and math.min(heel, leg.pitch) or toward(leg.pitch, heel, dt, 26)
		end
	end
end
function M.step(r, dt)
	local j, a, k, d, n = r.joints, r.aim, r.kick, 0, r.stun
	if not j.Body or r.down then return end
	local up, hit, flip, coil, tug = slash(r)
	up, hit, coil = up * (1 - n), hit * (1 - n), coil * (1 - n)
	a *= (1 - math.max(up, hit, coil)) * (1 - n)
	-- the harpoon: it digs in, holds its breath and leans into the gun. After the shot it wrestles the next one in
	local set, load_ = 0, 0
	if r.act == "Harpoon" then
		local t, wind = r.t - r.actAt, r.mob.Attacks.Harpoon.Wind
		set = r.busy == "Harpoon" and t < wind + 0.12 and smooth(t / (wind * 0.55)) * (1 - n) or 0
		local after = t - wind - 0.55
		if after > 0 and after < 1 then load_ = smooth(after / 0.22) * (1 - smooth((after - 0.65) / 0.35)) * (1 - n) end
	end
	r.set, r.load_ = toward(r.set or 0, set, dt, set > (r.set or 0) and 12 or 9), load_
	set = r.set
	local tense = set * clamp((r.t - r.actAt) / r.mob.Attacks.Harpoon.Wind, 0, 1) ^ 2 + 0.8 * up ^ 3
	if not r.body then
		r.body = { at = { x = 0, z = 0, up = 0, back = 0 }, v = { x = 0, z = 0, up = 0, back = 0 } }
		r.sway = { at = { side = 0, roll = 0 }, v = { side = 0, roll = 0 } }
		r.suit = { at = { nod = 0, gun = 0, anchor = 0, twist = 0 }, v = { nod = 0, gun = 0, anchor = 0, twist = 0 } }
		r.jar = { at = { x = 0, y = 0, z = 0, up = 0, back = 0, side = 0, gun = 0 }, v = { x = 0, y = 0, z = 0, up = 0, back = 0, side = 0, gun = 0 } }
		r.swift, r.liftR, r.liftL, r.hill, r.hips, r.slope, r.uneven = Vector3.zero, 0, 0, 0, 0, 0, 0
	end
	r.legs = r.legs or diverLegs(r)
	local at = r.base.CFrame
	local step = r.mark and at.Position - r.mark or Vector3.zero
	r.mark = at.Position
	if step.Magnitude < 8 then r.swift = r.swift:Lerp(at:VectorToObjectSpace(step / dt), 1 - math.exp(-12 * dt)) end
	local v = r.swift * LEVEL
	local jerk = (r.swift - r.flow) * LEVEL
	local go, run = clamp(v.Magnitude / 5, 0, 1), clamp((v.Magnitude - 8.2) / 3.2, 0, 1)
	if r.legs then trudge(r, dt, v, run) end
	-- The charge is a dash: it bursts off, lies flat on the air with the gun as a lance and the anchor streaming behind, and brakes hard
	if run > 0.3 and not r.dashing then
		r.dashing, r.dashAt = true, r.t
		r.body.v.back -= 16
		r.body.v.up -= 7
		r.body.v.x -= 330
		if r.near then puff(at * Vector3.new(0, -4.4, 1.5), 16) end
	elseif r.dashing and run < 0.25 then
		r.dashing, r.brakeAt = false, r.t
		if r.near then puff(at * Vector3.new(0, -4.4, -1.5), 14) end
	end
	r.dash = toward(r.dash or 0, r.dashing and not r.loft and 1 or 0, dt, r.dashing and 13 or 16)
	local brake = r.brakeAt and not r.dashing and r.t - r.brakeAt < 0.75 and smooth((r.t - r.brakeAt) / 0.1) * (1 - smooth((r.t - r.brakeAt - 0.22) / 0.5)) or 0
	local dash = r.dash * (1 - n)
	brake *= 1 - n
	-- Which foot carries it, how far apart they are and which one stands higher
	local lean, apart, uneven, both = 0, 0, 0, 0
	if r.legs then
		local R, L = r.legs[1], r.legs[2]
		lean = L.air - R.air -- the hips go over the foot that stands: 1 is to the right
		local pr, pl = at:PointToObjectSpace(R.at), at:PointToObjectSpace(L.at)
		apart = clamp(pl.Z - pr.Z, -3, 3) -- more than 0: the right one is ahead
		if not R.u and not L.u then r.levels = pr.Y - pl.Y end
		uneven = r.loft and 0 or clamp(math.deg(math.atan((r.levels or 0) / 2.4)), -30, 30)
		both = math.min(R.air, L.air)
	end
	r.uneven = toward(r.uneven, uneven, dt, 7)
	r.slope = toward(r.slope, r.hill, dt, 7)
	weigh(r.body, {
		-- it leans forward to get all that weight going, and more to charge. When it stops, the suit wants to go on
		x = clamp(-1.9 * jerk.Z, -13, 13) * (1 - math.max(dash, brake)) - 3.5 * go * (1 - dash) * clamp(-v.Z / 8, -0.5, 1) - 74 * dash + 26 * brake,
		z = clamp(1.4 * jerk.X, -9, 9),
		up = 0.12 * math.abs(lean) * go * (1 - 0.6 * run) + 0.4 * both * run - (r.loft and 0.1 or 0),
		back = 0,
	}, dt, 9.5)
	-- standing still it shifts its weight from one leg to the other now and then
	local rest = sin(r.t * 0.55 + r.seed) * (1 - go) * (1 - a) * (1 - math.max(up, hit))
	rest = clamp(rest * 1.8, -1, 1)
	weigh(r.sway, { side = 0.13 * lean * go * (1 - dash) + 0.2 * rest, roll = -1.4 * lean * go - 1.8 * rest }, dt, 15)
	weigh(r.suit, { nod = 0, gun = -4.5 * apart * go * (1 - dash), anchor = 9.5 * apart * go * (1 - dash), twist = -3.6 * apart * go * (1 - 0.3 * dash) }, dt, 8.5)
	-- Recoil. The harpoon throws it back off the shoulder that holds the gun. The anchor pulls it down with it, then it is jerked back up
	local jar = r.jar
	if r.shell then
		r.shell = nil
		local way = r.goal and at:PointToObjectSpace(r.goal) * LEVEL or Vector3.zero
		way = way.Magnitude > 1 and way.Unit or Vector3.new(0, 0, -1)
		jar.v.back -= way.Z * 33
		jar.v.side -= way.X * 33
		jar.v.x -= way.Z * 400
		jar.v.z += way.X * 330
		jar.v.y -= 440
		jar.v.up -= 13
		jar.v.gun += 1050
		if r.near and r.legs then for _, leg in r.legs do if leg.at then puff(leg.at + Vector3.new(0, 0.2, 0), 3) end end end
	end
	if r.act == "Anchor" and r.blowAt ~= r.actAt and r.t - r.actAt >= r.mob.Attacks.Anchor.Wind + 0.08 then
		r.blowAt = r.actAt
		if r.busy == "Anchor" and not r.down then
			jar.v.back += 31
			jar.v.x += 300
			jar.v.y += 210
			jar.v.up += 13
			if r.near then puff(at * Vector3.new(-0.6, -4.4, -5), 9) end
		end
	end
	if r.hurt > (r.struck or 0) + 0.3 and r.t - (r.struckAt or -9) > 0.16 then
		r.struckAt = r.t
		local to = math.random() < 0.5 and -1 or 1
		jar.v.back += 6
		jar.v.x += 85
		jar.v.z += 75 * to
		jar.v.y += 120 * to
		jar.v.up -= 4
		r.suit.v.nod -= 40
	end
	r.struck = r.hurt
	weigh(jar, { x = 0, y = 0, z = 0, up = 0, back = 0, side = 0, gun = 0 }, dt, 10)
	local b, q, w, c = r.body, jar.at, r.sway.at, r.suit.at
	local breath = sin(r.t * 1.5)
	r.heftAt = r.heftAt or r.t + 2
	if r.t > r.heftAt + 1.7 then r.heftAt = r.t + 4 + 5 * math.random() end
	local heft = r.t > r.heftAt and sin(clamp((r.t - r.heftAt) / 1.6, 0, 1) * math.pi) ^ 2 * (1 - go) * (1 - a) * (1 - n) * (1 - math.max(up, hit, coil)) or 0
	-- stunned it reels like a drunk in a suit too heavy for it
	local reel, reel2 = n * sin(r.t * 3.1), n * sin(r.t * 4.3 + 1)
	local shake = 0.9 * tense * sin(r.t * 71)
	local left, high = bearing(r, "Chest")
	left, high = clamp(left, -60, 60), clamp(high, -35, 40)

	-- The hips. First where they want to be, then as low as the legs need
	local wantUp = -0.2 - 0.02 * go - 0.04 * dash - 0.45 * brake - 0.16 * a - 0.42 * set - 0.12 * up - 0.5 * coil - 0.55 * hit + 0.16 * tug - 0.62 * n - 0.1 * heft + 0.03 * breath * (1 - go) + b.at.up + q.up
	local shift = Vector3.new(w.side + q.side - 0.3 * coil + 0.3 * reel - 0.12 * heft, 0, 0.5 * up + 0.35 * coil - 1.05 * hit + 0.45 * tug + 0.2 * set + 0.25 * n * reel2 + 0.55 * brake - 0.35 * dash + q.back + b.at.back)
	local turn = CFrame.fromEulerAnglesYXZ(rad(0.4 * b.at.x + 0.35 * q.x - 0.25 * r.slope + 5 * up - 9 * hit + 7 * tug - 4 * set - 8 * n + 4 * reel2), rad(clamp(2.6 * apart * go, -8, 8) - 9 * brake + 0.3 * q.y + 16 * coil + 7 * up - 11 * hit - 7 * set), rad(b.at.z + w.roll + 4 * coil + 6 * reel + 0.3 * r.uneven + 0.6 * q.z))
	local home = j.Body.C0
	local soles = {}
	if r.legs then
		local limit = 9
		local pose = home * CFrame.new(shift) * turn * home:Inverse()
		for i, leg in r.legs do
			soles[i] = at:ToObjectSpace(footAt(leg.at, leg.face, leg.normal, leg.pitch))
			local hip, ankle = (pose * leg.frame).Position, soles[i] * ANKLE
			local aside = ((ankle - hip) * LEVEL).Magnitude
			local most = leg.la + leg.lb - 0.02
			local room = ankle.Y + math.sqrt(math.max(0.3, most ^ 2 - aside ^ 2)) - hip.Y
			if not leg.u then limit = math.min(limit, room) else limit = math.min(limit, room + 0.5 * leg.air + 0.05) end
		end
		r.hips = toward(r.hips, clamp(limit - wantUp, -1.1, 0), dt, limit < wantUp + r.hips and 24 or 12)
		if r.loft then r.hips = toward(r.hips, 0, dt, 10) end
	end
	j.Body.Transform = CFrame.new(shift + Vector3.new(0, clamp(wantUp + r.hips, -1.7, 0.6), 0)) * turn
	if r.legs then
		local pose = home * j.Body.Transform * home:Inverse()
		for i, leg in r.legs do standOn(leg, pose, soles[i], 0) end
	end

	-- The chest turns against the hips and stays more upright than they do
	local free = (1 - a) * (1 - math.max(up, hit))
	bend(j.Chest, 0.6 * b.at.x + 0.5 * c.nod + 0.65 * q.x - 0.15 * r.slope - 2 * (1 - a) + 2 * a + 15 * up - 7 * coil - 19 * hit + 15 * tug - 6 * set - 19 * n + 5 * reel2 + 4 * heft - 7 * load_ + shake + 2 * breath * (1 - go),
		clamp(c.twist, -19, 19) * (1 - a) + (13 * dash - 16 * brake) * (1 - a) + 5 * sin(r.t * 0.5 + r.seed) * free * (1 - go) + 34 * up + 27 * coil - 40 * hit + 7 * heft + 9 * reel + 6 * load_ + 0.75 * a * left + 0.7 * q.y,
		-0.6 * b.at.z - 0.25 * w.roll - 0.2 * r.uneven + 0.4 * q.z + 5 * coil + 7 * n * sin(r.t * 3.1 - 0.6))
	point(r, "Helmet", dt, r.track * (1 - n) * (1 - 0.6 * load_), { 70, 35 + 20 * dash, 35 }, 2 * sin(r.t * 0.7) - 30 * n - 14 * load_ + 8 * hit - 0.75 * b.at.x + 0.9 * c.nod + 0.3 * r.slope, (26 * sin(r.t * 0.6 + r.seed) * (1 - 0.6 * go) + 20 * heft) * (1 - n) + 16 * n * sin(r.t * 3.1 - 1.2) - 20 * load_)
	-- The gun hangs low until it has somebody. Then chest, arm and gun turn to them together. It comes up in front of a wall
	r.liftR, r.liftL = toward(r.liftR, (r.overR or 0) * (1 - a), dt, 14), toward(r.liftL, r.overL or 0, dt, 18)
	local whip = clamp(-0.12 * (b.v.x + 0.5 * jar.v.x) - 1.5 * b.v.up, -13, 13)
	local low = math.max(0, -(wantUp + r.hips)) * 13 + math.max(0, -b.at.x) * 0.9 * (1 - dash) + 13 * hit 
	bend(j.UpperArmR, (0.5 * low - 2) * (1 - a) + 0.6 * c.gun * (1 - a) + 0.5 * q.gun + 0.25 * r.liftR + 0.2 * whip * (1 - a) - 14 * coil - 20 * up + 12 * hit + 8 * n + 5 * reel + 8 * load_ + (14 * dash + 16 * brake) * (1 - a))
	bend(j.LowerArmR, (0.5 * low - 6) * (1 - a) + 0.4 * q.gun + 0.5 * a * high + 0.75 * r.liftR + 0.7 * c.gun * (1 - a) + (0.98 * math.max(0, -b.at.x) * dash + 7 * go * (1 - dash)) * (1 - a) + 26 * up + 12 * n + 34 * load_ + 5 * load_ * sin(r.t * 19))
	point(r, "Gun", dt, a, { 40, 45, 45 }, -4 * (1 - a) + 0.2 * q.gun + 12 * n - 22 * load_ + shake, 0, 0.9 * k + 0.22 * set * (1 - k))
	-- The anchor drags at its arm: it swings late, and it is lifted clear of the ground.
	-- To strike it spins half round in the fist until the hooks are on top, goes up over its head and slashes down across the front
	local clear = clamp(((r.liftL + 0.55 - math.min(0, wantUp + r.hips)) * 38 * (1 - dash) + 4 * dash) * (1 - math.max(up, hit)) * (1 - 0.35 * a), 0, 92)
	bend(j.UpperArmL, (c.anchor + 2 * sin(r.t * 1.1) * (1 - go) + 0.4 * whip) * free + 26 * a + 122 * up - 46 * coil * (1 - up) + 48 * hit - 13 * tug - 26 * dash + 15 * brake + 0.38 * clear * (1 - 0.8 * coil) + 16 * heft - 26 * set + 8 * n * sin(r.t * 3.1 - 1), 0, -6 * a + 12 * up - 12 * coil - 14 * dash - 13 * set - 5 * n)
	bend(j.LowerArmL, 34 * a * (1 - 0.7 * set) + 25 * up + clear * (1 - 0.55 * coil) + 36 * heft + 16 * tug + 60 * brake)
	bend(j.HandL, (3 * sin(r.t * 1.2) * (1 - go) - 0.7 * c.anchor) * free + 14 * a + 30 * up + 72 * hit - 1.2 * clear - 0.6 * b.at.x * go * (1 - dash) - 20 * heft - 0.84 * b.at.x * math.min(1, dash + 1.6 * brake) - 90 * brake + 20 * tug, -180 * flip)
	if r.trail then r.trail.Enabled = r.slashing == true or dash > 0.55 end
end
return M
