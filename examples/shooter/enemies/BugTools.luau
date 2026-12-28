-- SALTLINE BugTools: the legs of the forest's walkers. Every foot stands on a real spot on the ground and stays there until it is its turn to
-- step, three at a time; the knees follow. Shared by their motion modules. Angles are degrees, places are seen from the root unless said otherwise.
local B = {}
local sin, clamp, rad = math.sin, math.clamp, math.rad
local LEVEL = Vector3.new(1, 0, 1)
local lent = { puff = function(_, _) end, sound = function(_, _, _) end, refresh = function() end, footing = nil }
function B.setup(what) for name, value in what do lent[name] = value end end
-- The ground under a spot (in the world), or nil
function B.ground(at, up, down)
	if not lent.footing then return nil end
	local hit = workspace:Raycast(at + Vector3.new(0, up, 0), Vector3.new(0, -up - down, 0), lent.footing)
	return hit and hit.Position
end
-- Where a joint sits while nothing is bent
local function hinge(r, name)
	local j = r.joints[name]
	if j.Part0 == r.base then return j.C0 end
	local up = r.joints[j.Part0.Name]
	return hinge(r, up.Parent.Name) * up.C1:Inverse() * j.C0
end
-- Red: across the plane a leg bends in. Blue: back along the bone
local function basis(across, way) return CFrame.fromMatrix(Vector3.zero, across, (-way):Cross(across), -way) end
-- A limb of two bones, from how it is built. tip: where it ends, or floor: how high the ground is that it stands on
local function limb(r, upper, lower, tip, floor)
	local thigh, shin = r.joints[upper], r.joints[lower]
	local frame, bow = hinge(r, upper), hinge(r, lower)
	local hip, knee = frame.Position, bow.Position
	if not tip then
		tip = knee + ((bow * shin.C1:Inverse()).Position - knee) * 2
		tip = Vector3.new(tip.X, floor, tip.Z)
	end
	local way = (tip - hip).Unit
	local pole = (knee - hip) - way * (knee - hip):Dot(way)
	pole = pole.Unit
	local across = way:Cross(pole)
	return {
		thigh = thigh, shin = shin, frame = frame, pole = pole, tip = tip, a = (knee - hip).Magnitude, b = (tip - knee).Magnitude,
		upper = basis(across, (knee - hip).Unit):Inverse() * frame.Rotation, lower = basis(across, (tip - knee).Unit):Inverse() * bow.Rotation,
		rel = frame.Rotation:Inverse() * bow.Rotation, look = 0,
	}
end
-- The arm of that side (1 right, -1 left), if it has any. tip: where its blade ends
function B.arm(r, side, tip)
	local s = side == 1 and "R" or "L"
	return r.joints[`Arm{s}`] and r.joints[`Blade{s}`] and limb(r, `Arm{s}`, `Blade{s}`, tip) or nil
end
-- floor: how high the ground is
function B.legs(r, floor)
	local list, span = {}, 0
	for s, side in { "R", "L" } do
		for k = 1, 3 do
			if not r.joints[`Thigh{side}_{k}`] or not r.joints[`Shin{side}_{k}`] then continue end
			local leg = limb(r, `Thigh{side}_{k}`, `Shin{side}_{k}`, nil, floor)
			leg.row, leg.side, leg.group = k, side == "R" and 1 or -1, (k + s) % 2 + 1
			table.insert(list, leg)
			span = math.max(span, leg.tip.Magnitude)
		end
	end
	return list, span
end
-- Where a foot stands, seen from the root. most: studs it may be off its place; further than that it is dragged along, or the leg would turn over its hip.
-- fast: studs a second it can swing, so nothing jerks in a sharp turn
function B.spot(r, leg, dt, most, fast)
	local spot = r.base.CFrame:PointToObjectSpace(leg.at)
	local off = (spot - leg.tip) * LEVEL
	if off.Magnitude > most then spot -= off * (1 - most / off.Magnitude) end
	local way = leg.seen and spot - leg.seen or Vector3.zero
	if way.Magnitude > fast * dt then spot = leg.seen + way.Unit * fast * dt end
	leg.seen = spot
	return spot
end
-- Bends a leg until its foot is on that spot. pose: where the body has gone. knee: which way the knee points, if not as it is built
function B.place(leg, pose, spot, knee_)
	local hip = pose * leg.frame
	local to = spot - hip.Position
	local far = clamp(to.Magnitude, math.abs(leg.a - leg.b) + 0.05, leg.a + leg.b - 0.02)
	local way = to.Magnitude > 0.01 and to.Unit or -Vector3.yAxis
	local pole = pose:VectorToWorldSpace(knee_ or leg.pole)
	pole -= way * pole:Dot(way)
	pole = pole.Magnitude > 0.05 and pole.Unit or way:Cross(Vector3.xAxis).Unit
	local along = (leg.a ^ 2 - leg.b ^ 2 + far ^ 2) / (2 * far)
	local knee = way * along + pole * math.sqrt(math.max(0, leg.a ^ 2 - along ^ 2))
	local across = way:Cross(pole)
	local upper = basis(across, knee.Unit) * leg.upper
	local lower = basis(across, (way * far - knee).Unit) * leg.lower
	leg.thigh.Transform, leg.shin.Transform = hip.Rotation:Inverse() * upper, (upper * leg.rel):Inverse() * lower
end
-- Moves the feet. v: its speed. w: step: how high a foot is lifted, long: how far it goes, quick and slow: seconds a step takes, climb: studs it can go
-- up or down, sound and loud, dust. Returns how far the ground tips it: degrees up in front, degrees to the left, studs up
function B.walk(r, dt, w, v)
	local base, near, across = r.base.CFrame, r.near, r.span
	if near then lent.refresh() end
	local fast = math.max(v.Magnitude, math.abs(r.turn) * across)
	local time = clamp(w.long / math.max(fast, 0.1), w.quick, w.slow)
	local function ground(at) return near and B.ground(at, w.climb, w.climb) or at end
	local least = { 9, 9 } -- how far the feet of each group are that are in the air
	for _, leg in r.legs do
		local home = base * leg.tip
		if not leg.at or ((leg.at - home) * LEVEL).Magnitude > across * 1.6 + 2 then leg.at, leg.u = ground(home), nil end
		if leg.u then least[leg.group] = math.min(least[leg.group], leg.u) end
	end
	-- the other three go once these are nearly down
	for _, g in r.group == 1 and { 2, 1 } or { 1, 2 } do
		if least[g] < 9 or least[3 - g] < 0.82 then continue end
		local go = false
		for _, leg in r.legs do
			if leg.group == g then
				leg.off = ((base * leg.tip - leg.at) * LEVEL).Magnitude
				if leg.off > (fast > 1 and 0.12 or 0.2) * across then go = true end
			end
		end
		if go then
			r.group = g
			for _, leg in r.legs do if leg.group == g and leg.off > 0.05 * across then leg.u, leg.from, leg.to, leg.look = 0, leg.at, nil, 0 end end
			break
		end
	end
	for _, leg in r.legs do
		if not leg.u then continue end
		leg.u += dt / time
		local u = math.min(1, leg.u)
		if not leg.to or u < 0.8 and r.t > leg.look then
			leg.look = r.t + 0.05
			local go = (v + Vector3.new(0, r.turn, 0):Cross(leg.tip)) * LEVEL * time
			local ahead = go * 0.5
			if ahead.Magnitude > across * 0.6 then ahead = ahead.Unit * across * 0.6 end
			local new = ground(base * (leg.tip + go * (1 - u) + ahead))
			leg.to = leg.to and leg.to:Lerp(new, 0.6) or new
		end
		leg.at = leg.from:Lerp(leg.to, u * u * (3 - 2 * u)) + Vector3.new(0, w.step * sin(math.pi * u) * clamp(0.4 + fast / (w.long * 4), 0.4, 1), 0)
		if leg.u >= 1 then
			leg.at, leg.u = leg.to, nil
			if near and fast > 1 then
				if w.sound then lent.sound(w.sound, leg.at, w.loud * clamp(fast / (w.long * 5), 0.5, 1.2)) end
				if w.dust then lent.puff(leg.at + Vector3.new(0, 0.3, 0), w.dust) end
			end
		end
	end
	if not near then return 0, 0, 0 end
	local front, back, right, left, up, n = 0, 0, 0, 0, 0, 0
	for _, leg in r.legs do
		if leg.u then continue end
		local y = clamp(base:PointToObjectSpace(leg.at).Y - r.floor, -w.climb, w.climb)
		up, n = up + y, n + 1
		front, right = front - y * leg.tip.Z, right + y * leg.tip.X
		back, left = back + leg.tip.Z ^ 2, left + leg.tip.X ^ 2
	end
	if n == 0 then return r.hill or 0, r.side or 0, r.rise or 0 end
	return clamp(math.deg(math.atan(front / math.max(back, 0.1))), -26, 26), clamp(math.deg(math.atan(right / math.max(left, 0.1))), -26, 26), up / n
end
-- Legs as lively as the Scuttler's. Three at a time but never quite together, off again as soon as they are a little out of place; snatched up,
-- held, stamped down, and the body feels every one of them. A foot looks for something to stand on, stops short of a wall and lifts over what
-- lies in between. w: lift: studs, long, quick, slow (a step takes long / speed seconds), out: how far out of place is too far, up, down: studs it
-- can go, jolt: how hard the body feels a foot, sound, loud. r.trunk: the body's spring.
-- Returns degrees up in front, degrees to the left, studs up, and which three are in the air (1 to -1)
local TRY = { { 0, 0 }, { 0.9, 0 }, { -0.8, 0 }, { 0, 1 }, { 0, -1 }, { 0.9, 1 }, { 0.9, -1 } } -- studs out and ahead
local LATE = { 0.14, 0, 0.07 }
local function stand(at, w)
	if not lent.footing then return nil end
	local hit = workspace:Raycast(at + Vector3.new(0, w.up, 0), Vector3.new(0, -w.up - w.down, 0), lent.footing)
	return hit and hit.Normal.Y > 0.62 and hit.Position or nil
end
local function snatch(u) u = clamp(u, 0, 1) return u * u * (3 - 2 * u) end
function B.scurry(r, dt, w, v)
	local base, near, legs = r.base.CFrame, r.near and lent.footing ~= nil, r.legs
	if near then lent.refresh() end
	local check = near and r.t > (r.feelAt or 0)
	if check then
		r.feelAt = r.t + 0.1
		r.loft = workspace:Raycast(base.Position, Vector3.new(0, r.floor - 1.6, 0), lent.footing) == nil
	elseif not near then
		r.loft = false
	end
	local fast = math.max(v.Magnitude, math.abs(r.turn) * r.span)
	local time = clamp(w.long / math.max(fast, 0.1), w.quick, w.slow)
	local busy = { false, false }
	for _, leg in legs do
		local home = base * leg.tip
		if not leg.at or ((leg.at - home) * LEVEL).Magnitude > r.span * 1.7 then leg.at, leg.u, leg.firm = near and stand(home, w) or home, nil, true end
		if r.loft then
			-- over nothing: they hang in and trail behind
			local hang = base * (leg.tip * Vector3.new(0.75, 1, 1) - v * 0.03)
			leg.at, leg.u, leg.air = leg.at:Lerp(hang, 1 - math.exp(-16 * dt)), nil, 0
		elseif check and not leg.u then
			local under = stand(leg.at, w)
			leg.lost = (not under and leg.firm) or (under ~= nil and math.abs(under.Y - leg.at.Y) > 0.25)
		end
		if leg.u then busy[leg.group] = true end
	end
	if not r.loft and not busy[1] and not busy[2] then
		local g = r.group == 1 and 2 or 1
		for _ = 1, 2 do
			local worst = 0
			for _, leg in legs do if leg.group == g then worst = math.max(worst, leg.lost and 9 or ((leg.at - base * leg.tip) * LEVEL).Magnitude) end end
			if worst > w.out then
				r.group = g
				for _, leg in legs do if leg.group == g then leg.u, leg.from, leg.to, leg.time, leg.high, leg.look = -LATE[leg.row], leg.at, nil, w.slow, 0, 0 end end
				break
			end
			g = 3 - g
		end
	end
	local lift = w.lift * (0.7 + 0.3 * clamp(fast / 14, 0, 1))
	local three, front, back, right, left, up = 0, 0, 0, 0, 0, 0
	for _, leg in legs do
		if leg.u then
			leg.time = math.min(leg.time, time)
			leg.u += dt / leg.time
			local u = clamp(leg.u, 0, 1)
			if not leg.to or u < 0.6 and r.t > leg.look then
				leg.look = r.t + 0.05
				-- as far ahead of its place as it will be behind when it goes up again
				local go = (v + Vector3.new(0, r.turn, 0):Cross(leg.tip)) * LEVEL
				local want = base * (leg.tip + go * ((1 - u) * leg.time + leg.time * 0.55))
				leg.goal, leg.goalHigh = want, 0
				if near then
					local out, ahead = base:VectorToWorldSpace(Vector3.new(leg.side, 0, 0)), base.LookVector
					local way = (want - leg.from) * LEVEL
					if way.Magnitude > 0.2 then
						local wall = workspace:Raycast(leg.from * LEVEL + Vector3.new(0, want.Y + w.up, 0), way, lent.footing)
						if wall then want -= way.Unit * math.min(way.Magnitude, way.Magnitude - wall.Distance + 0.6) end
					end
					leg.goal = nil
					for _, o in TRY do
						leg.goal = stand(want + out * o[1] + ahead * o[2], w)
						if leg.goal then break end
					end
					leg.firm, leg.goal = leg.goal ~= nil, leg.goal or want
					for i = 1, 3 do
						local mid = leg.from:Lerp(leg.goal, i / 4)
						local hit = workspace:Raycast(mid + Vector3.new(0, w.up, 0), Vector3.new(0, -w.up, 0), lent.footing)
						if hit then leg.goalHigh = math.max(leg.goalHigh, hit.Position.Y - mid.Y) end
					end
				end
				leg.to = leg.to or leg.goal
			end
			leg.to = leg.to:Lerp(leg.goal, 1 - math.exp(-30 * dt))
			leg.high += (leg.goalHigh - leg.high) * (1 - math.exp(-40 * dt))
			local arc = u < 0.35 and snatch(u / 0.35) or u < 0.5 and 1 or 1 - ((u - 0.5) / 0.5) ^ 2
			local flat = leg.from:Lerp(leg.to, snatch((u - 0.06) / 0.88))
			local level = leg.from.Y + (leg.to.Y - leg.from.Y) * snatch(u / 0.55)
			leg.at, leg.air = Vector3.new(flat.X, level + arc * (lift * (leg.much or 1) + leg.high), flat.Z), arc
			if leg.u >= 1 then
				leg.at, leg.u, leg.air, leg.lost = leg.goal, nil, 0, false
				r.trunk.v.up -= 0.8 * w.jolt
				r.trunk.v.z -= leg.side * 13 * w.jolt
				r.trunk.v.x += (leg.tip.Z < 0 and -1 or 1) * 7 * w.jolt
				if near and w.sound then lent.sound(w.sound, leg.at, w.loud) end
			end
		end
		local y = base:PointToObjectSpace(leg.u and leg.to and leg.from:Lerp(leg.to, clamp(leg.u, 0, 1)) or leg.at).Y - r.floor
		up += y / #legs
		front, right = front - y * leg.tip.Z, right + y * leg.tip.X
		back, left = back + leg.tip.Z ^ 2, left + leg.tip.X ^ 2
		three += (leg.air or 0) * (leg.group == 1 and 1 or -1) / 3
	end
	if not near or r.loft then return 0, 0, 0, three end
	return clamp(math.deg(math.atan(front / math.max(back, 0.1))) * 0.9, -20, 20), clamp(math.deg(math.atan(right / math.max(left, 0.1))) * 0.9, -20, 20), clamp(up, -1.2, 1.2), three
end
function B.puff(at, count) lent.puff(at, count) end
function B.turn(x, y, z) return CFrame.fromEulerAnglesYXZ(rad(x), rad(y or 0), rad(z or 0)) end
return B
