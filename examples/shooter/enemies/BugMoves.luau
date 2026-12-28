-- SALTLINE bugs (this player's screen): how the forest's nine creatures move. SaltlineMobs calls BugMoves.step for each of them every frame.
-- Only for the eyes: where they are and what they hit is decided on the server.
-- Legs: every foot stands on a real spot on the ground and stays there until it is its turn to step, three at a time. The rest is poses, in
-- degrees: { x, y, z } for a joint, +x lifts it. What is there for a right part (R) goes for the left one too, turned round, unless that has
-- its own. Body also takes studs: { x, y, z, up, back }.
--   wind: while it draws back. hit: at the blow, then it fades. on: from the end of the warning until the attack is over. kick: at each shot
local Bugs = {}
local help -- what SaltlineMobs lends: bend, toward, hinge, heave, puff, phase, bearing, glow, plunge, stand, refresh, sounds

local sin, clamp, rad = math.sin, math.clamp, math.rad
local LEVEL = Vector3.new(1, 0, 1)

local function legs(x, y) return { ThighR_1 = { x }, ShinR_1 = { y }, ThighR_2 = { x }, ShinR_2 = { y }, ThighR_3 = { x }, ShinR_3 = { y } } end
local function with(a, b)
	local both = table.clone(a)
	for k, v in b do both[k] = v end
	return both
end
local SPEW = { Neck = { 8 }, Head = { 6 }, Jaw = { -26 }, JawR = { 0, -30 }, FangR = { 0, -18 }, ArmR = { 18 }, BladeR = { 52 }, Tail1 = { 6 }, Tail2 = { 6 }, Tail3 = { 7 }, Tail4 = { 8 } }
local BREATH = { Neck = { -4 }, Head = { 12 }, Jaw = { -24 }, JawR = { 0, -24 }, ArmR = { 14 }, BladeR = { 26 } }
local SPIT = { Head = { 20 }, JawR = { 0, -30 }, FangR = { 0, -20 }, Abdomen = { 12 } }
local LEAP = { ThighR_3 = { -52 }, ShinR_3 = { 62 }, ThighR_1 = { 22 }, ShinR_1 = { -30 }, ThighR_2 = { 16 }, ShinR_2 = { -30 }, WingR = { 24 }, FanR = { 14 }, Abdomen = { -10 }, Body = { 14 } }

-- walk: step: how high a foot is lifted, long: how far it goes, quick and slow: seconds a step takes, climb: studs it can go up or down.
-- step sound: its name and how loud. flat: it falls on its belly, the others on their back. tail: what hangs behind it, front to back
-- wings: { how fast it beats, how far each pair goes }. low: how high its middle lies once it is down
local KINDS = {
	Nipper = { walk = { step = 0.6, long = 1.7, quick = 0.085, slow = 0.2, climb = 2.4, sound = "StepClaw", loud = 0.7 }, tail = { "Abdomen" }, acts = {
		Bite = { wind = { JawR = { 0, -34 }, Head = { 14 }, Abdomen = { -10 }, ThighR_1 = { 26 }, ShinR_1 = { 6 }, Body = { 7, 0, 0, 0.1, 0.4 } }, hit = { JawR = { 0, 8 }, Head = { -14 }, Abdomen = { 6 }, Body = { -8, 0, 0, -0.1, -1 } } },
	} },
	Scyther = { walk = { step = 1.1, long = 3.2, quick = 0.12, slow = 0.3, climb = 3.4, sound = "StepClaw", loud = 1.3 }, tail = { "Abdomen" }, acts = {
		Slash = { wind = { ArmR = { 24 }, BladeR = { 58 }, Head = { 10 }, JawR = { 0, -28 }, Abdomen = { -8 }, Body = { 7, 0, 0, 0.2, 0.7 } }, hit = { ArmR = { -16 }, BladeR = { -26 }, Head = { -8 }, JawR = { 0, -10 }, Body = { -9, 0, 0, -0.3, -1.3 } } },
		Cleave = { wind = { ArmR = { 40 }, BladeR = { 72 }, Head = { 14 }, JawR = { 0, -30 }, Abdomen = { -10 }, Body = { 13, 0, 0, 0.5, 1 } }, hit = { ArmR = { -26 }, BladeR = { -22 }, Head = { -10 }, Body = { -13, 0, 0, -0.8, -1.8 } } },
		Pounce = { wind = { ArmR = { 16 }, BladeR = { 34 }, JawR = { 0, -24 }, Body = { 6, 0, 0, -1.3, 0.6 } }, on = { ArmR = { 30 }, BladeR = { 66 }, JawR = { 0, -28 }, ThighR_1 = { 18 }, ShinR_1 = { -28 }, ThighR_2 = { -34 }, ShinR_2 = { 46 }, Body = { 9 } } },
	} },
	Leaper = { walk = { step = 0.8, long = 2.3, quick = 0.1, slow = 0.26, climb = 3, sound = "StepClaw", loud = 0.9 }, tail = { "Abdomen" }, acts = {
		Leap = { wind = { Head = { 8 }, Abdomen = { 8 }, Body = { 9, 0, 0, -1.3, 0.5 } }, on = LEAP },
		Spit = { wind = with(SPIT, { Body = { 4, 0, 0, 0, 0.3 } }), on = { Head = { 9 }, JawR = { 0, -28 }, Abdomen = { 5 } }, kick = { Head = { -12 }, Abdomen = { -12 }, Body = { -3, 0, 0, 0, 0.4 } } },
		Kick = { wind = { ThighR_1 = { 32 }, ShinR_1 = { 22 }, WingR = { 10 }, FanR = { 6 }, Body = { 15, 0, 0, 0.3, 0.7 } }, hit = { ThighR_1 = { -6 }, ShinR_1 = { -4 }, Head = { -8 }, Body = { -9, 0, 0, -0.2, -1.2 } } },
	} },
	Spitter = { walk = { step = 0.9, long = 2.8, quick = 0.14, slow = 0.36, climb = 3.4, sound = "StepClaw", loud = 1.5 }, tail = { "Abdomen" }, acts = {
		Volley = { wind = with(SPIT, { Body = { 6, 0, 0, 0, 0.6 } }), on = { Head = { 9 }, JawR = { 0, -30 }, FangR = { 0, -20 }, Abdomen = { 4 } }, kick = { Head = { -14 }, Abdomen = { -14 }, Body = { -4, 0, 0, -0.1, 0.7 } } },
		Spray = { wind = with(SPIT, { Body = { 8, 0, 0, 0.1, 0.7 } }), on = { Head = { 4 }, JawR = { 0, -34 }, FangR = { 0, -22 }, Abdomen = { -12 }, Body = { -4, 0, 0, -0.2, -0.3 } } },
		Bite = { wind = with(SPIT, { Body = { 6, 0, 0, 0, 0.8 } }), hit = { Head = { -12 }, JawR = { 0, 8 }, FangR = { 0, 10 }, Body = { -7, 0, 0, -0.2, -1.6 } } },
	} },
	Ramhorn = { walk = { step = 1.2, long = 4.4, quick = 0.15, slow = 0.44, climb = 4, sound = "StepHeavy", loud = 1.2, dust = 3 }, flat = true, tail = { "Abdomen" }, acts = {
		Charge = { wind = { Head = { -14 }, Abdomen = { 6 }, Body = { -4, 0, 0, -0.4, 1.4 } }, on = { Head = { -15 }, JawR = { 0, -16 }, Body = { -3, 0, 0, 0, 0 } } },
		Toss = { wind = { Head = { -20 }, JawR = { 0, -18 }, Body = { -6, 0, 0, -0.6, 1 } }, hit = { Head = { 26 }, ThighR_1 = { 12 }, ShinR_1 = { -12 }, Abdomen = { -8 }, Body = { 9, 0, 0, 0.5, -2 } } },
		Stomp = { wind = { ThighR_1 = { 30 }, ShinR_1 = { -18 }, Head = { 10 }, Body = { 14, 0, 0, 1.4, 1 } }, hit = { Head = { -10 }, Abdomen = { 5 }, Body = { -5, 0, 0, -0.8, -0.5 } } },
	} },
	Broodmaw = { walk = { step = 5, long = 13, quick = 0.4, slow = 0.95, climb = 12, sound = "StepGiant", loud = 1, dust = 12 }, flat = true, sway = 0.6, tail = { "Tail1", "Tail2", "Tail3", "Tail4" }, acts = {
		Stomp = { wind = { ThighR_1 = { 20 }, ShinR_1 = { 16 }, ArmR = { 12 }, BladeR = { 20 }, BladeL = { -20 }, Neck = { -8, 8 }, Head = { -6, 10 }, Tail1 = { 0, -8 }, Tail2 = { 0, -8 }, Tail3 = { 0, -9 }, Tail4 = { 0, -10 }, Jaw = { -10 }, Body = { 6, 0, 0, 2.4, 1 } }, hit = { Neck = { 6 }, Body = { -3, 0, 0, -3, 0 } } },
		Blades = { wind = { ArmR = { 34 }, BladeR = { 64 }, Neck = { 9 }, Head = { 6 }, Jaw = { -16 }, JawR = { 0, -20 }, Body = { 5, 0, 0, 1, 3 } }, hit = { ArmR = { -30 }, BladeR = { -30 }, Neck = { -8 }, Head = { 9 }, Jaw = { -12 }, Body = { -7, 0, 0, -2.4, -6 } } },
		Spew = { wind = with(SPEW, { Neck = { 16 }, Body = { 4, 0, 0, 0.6, 2 } }), on = with(SPEW, { Neck = { -8 }, Head = { 2 }, Body = { -2, 0, 0, -1, -1.5 } }) },
		Volley = { wind = with(SPEW, { Neck = { 14 }, Body = { 4, 0, 0, 0.6, 1.5 } }), on = SPEW, kick = { Neck = { -7 }, Head = { -6 }, Body = { 1.5, 0, 0, -0.5, 1.4 } } },
	} },
	Buzzer = { wings = { 70, 34, 26 }, low = 1.3, tail = { "Abd1", "Abd2", "Abd3" }, shoot = "Squirt", acts = {
		Squirt = { wind = { Abd1 = { -10 }, Abd2 = { -12 }, Abd3 = { -14 }, Head = { 10 }, Body = { 8 } }, on = { Abd1 = { -10 }, Abd2 = { -12 }, Abd3 = { -14 }, Head = { 10 }, Body = { 8 } }, kick = { Abd2 = { 8 }, Abd3 = { 12 }, Body = { 5, 0, 0, 0.1, 0.4 } } },
		Sting = { wind = with(legs(14, -8), { Abd1 = { 6 }, Abd2 = { 8 }, Abd3 = { 8 }, Body = { 20, 0, 0, 1, 1 } }), on = with(legs(18, 16), { Abd1 = { -20 }, Abd2 = { -24 }, Abd3 = { -26 }, JawR = { 0, -26 }, Body = { 6 } }) },
	} },
	Puffer = { wings = { 40, 26, 20 }, low = 3.3, tail = { "Tail" }, acts = {
		Vent = { wind = with(legs(22, 6), { Head = { 12 }, JawR = { 0, -26 }, Tail = { 14 }, Body = { 0, 0, 0, 0.6 } }), hit = with(legs(-8, -6), { Tail = { -22 }, Head = { -10 }, Body = { 0, 0, 0, -0.8 } }) },
		Bump = { wind = with(legs(16, 4), { Tail = { -14 }, Body = { 16, 0, 0, 1, 1 } }), on = with(legs(-10, -10), { Tail = { 12 }, Body = { -18 } }) },
	} },
	Gloomwing = { wings = { 9, 30, 24 }, low = 3.6, big = true, tail = { "Abd1", "Abd2", "Abd3", "Abd4" }, shoot = "Volley", acts = {
		Breath = { wind = with(BREATH, { Neck = { 10 }, Head = { 16 }, Body = { 8, 0, 0, 0.6, 1 } }), on = with(BREATH, { Body = { -5, 0, 0, 0, 0.6 } }) },
		Volley = { wind = with(BREATH, { Neck = { 8 }, Body = { 7, 0, 0, 0.5, 0.8 } }), on = BREATH, kick = { Neck = { -9 }, Head = { -8 }, Body = { 3, 0, 0, 0.1, 0.9 } } },
		Blades = { wind = with(legs(10, 8), { ArmR = { 30 }, BladeR = { 60 }, Neck = { 6 }, Head = { 8 }, Jaw = { -14 }, Body = { 16, 0, 0, 1.4, 1.4 } }),
			on = with(legs(16, 10), { Neck = { -10 }, Head = { 14 }, Jaw = { -24 }, JawR = { 0, -24 }, ArmR = { 22 }, BladeR = { 46 }, Abd1 = { -8 }, Abd2 = { -8 }, Abd3 = { -10 }, Abd4 = { -10 }, Body = { -14 } }), hit = { ArmR = { -14 }, BladeR = { -16 } } },
	} },
}

---------------------------------------------------------------- legs
-- Red: across the plane a leg bends in. Blue: back along the bone
local function basis(across, way) return CFrame.fromMatrix(Vector3.zero, across, (-way):Cross(across), -way) end
local function legsOf(r)
	local list = {}
	for s, side in { "R", "L" } do
		for k = 1, 3 do
			local thigh, shin = r.joints[`Thigh{side}_{k}`], r.joints[`Shin{side}_{k}`]
			if not thigh or not shin then continue end
			local frame, bow = help.hinge(r, `Thigh{side}_{k}`), help.hinge(r, `Shin{side}_{k}`)
			local hip, knee = frame.Position, bow.Position
			local tip = knee + ((bow * shin.C1:Inverse()).Position - knee) * 2
			tip = Vector3.new(tip.X, r.floor, tip.Z)
			local way = (tip - hip).Unit
			local pole = (knee - hip) - way * (knee - hip):Dot(way)
			pole = pole.Unit
			local across = way:Cross(pole)
			table.insert(list, {
				name = `{side}_{k}`, ownThigh = `Thigh{side}_{k}`, ownShin = `Shin{side}_{k}`, rightThigh = `ThighR_{k}`, rightShin = `ShinR_{k}`, thigh = thigh, shin = shin, frame = frame, pole = pole, tip = tip, a = (knee - hip).Magnitude, b = (tip - knee).Magnitude,
				upper = basis(across, (knee - hip).Unit):Inverse() * frame.Rotation, lower = basis(across, (tip - knee).Unit):Inverse() * bow.Rotation,
				rel = frame.Rotation:Inverse() * bow.Rotation, group = (k + s) % 2 + 1, look = 0, reach = ((tip - hip) * LEVEL).Magnitude,
			})
		end
	end
	return list
end
-- Bends a leg until its foot is on that spot (seen from the root). pose: where the body has gone. loose: 0 to 1, how much of it is the pose x, y instead
local function place(leg, pose, spot, loose, x, y)
	local hip = pose * leg.frame
	local to = spot - hip.Position
	local far = clamp(to.Magnitude, math.abs(leg.a - leg.b) + 0.05, leg.a + leg.b - 0.02)
	local way = to.Unit
	local pole = pose:VectorToWorldSpace(leg.pole)
	pole -= way * pole:Dot(way)
	pole = pole.Magnitude > 0.05 and pole.Unit or way:Cross(Vector3.xAxis).Unit
	local along = (leg.a ^ 2 - leg.b ^ 2 + far ^ 2) / (2 * far)
	local knee = way * along + pole * math.sqrt(math.max(0, leg.a ^ 2 - along ^ 2))
	local across = way:Cross(pole)
	local upper = basis(across, knee.Unit) * leg.upper
	local lower = basis(across, (way * far - knee).Unit) * leg.lower
	local a, b = hip.Rotation:Inverse() * upper, (upper * leg.rel):Inverse() * lower
	if loose > 0.001 then a, b = a:Lerp(CFrame.Angles(rad(x), 0, 0), loose), b:Lerp(CFrame.Angles(rad(y), 0, 0), loose) end
	leg.thigh.Transform, leg.shin.Transform = a, b
end
local function smooth(u) return u * u * (3 - 2 * u) end
-- Moves the feet. v: its speed, seen from itself. Returns how far the ground tips it: degrees up in front, degrees to the left, studs up
local function walk(r, dt, w, v)
	local base, near = r.base.CFrame, r.near
	if near then help.refresh() end
	local across = r.span or 1
	local fast = math.max(v.Magnitude, math.abs(r.turn) * across)
	local time = clamp(w.long / math.max(fast, 0.1), w.quick, w.slow)
	local function ground(at) return near and help.stand(at, w.climb, w.climb) or at end
	local least = { 9, 9 } -- how far the feet of each group are that are in the air
	for _, leg in r.legs do
		local home = base * leg.tip
		if not leg.at or ((leg.at - home) * LEVEL).Magnitude > across * 1.6 + 2 then leg.at, leg.u = ground(home), nil end
		if leg.u then least[leg.group] = math.min(least[leg.group], leg.u) end
	end
	-- the other three go once these are nearly down
	if not r.down then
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
		leg.at = leg.from:Lerp(leg.to, smooth(u)) + Vector3.new(0, w.step * sin(math.pi * u) * clamp(0.4 + fast / (w.long * 4), 0.4, 1), 0)
		if leg.u >= 1 then
			leg.at, leg.u = leg.to, nil
			if near and fast > 1 then
				help.sounds.at(w.sound, leg.at, w.loud * clamp(fast / (w.long * 5), 0.5, 1.2))
				if w.dust then help.puff(leg.at + Vector3.new(0, 0.3, 0), w.dust) end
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

---------------------------------------------------------------- poses
local function add(sum, pose, much)
	if not pose or much < 0.002 then return end
	for name, p in pose do
		local s = sum[name]
		if not s then
			s = { 0, 0, 0, 0, 0 }
			sum[name] = s
		end
		for i, value in p do s[i] += value * much end
	end
end
-- What the name of a joint says. leg: it is a thigh or a shin. right: the part on the right that a left one follows. Looked up once for each name,
-- because this runs for every joint in every frame
local KIN = {}
local function kin(name)
	local k = KIN[name]
	if not k then
		k = { leg = (name:find("^Thigh") or name:find("^Shin")) ~= nil, right = name:match("L$") and name:sub(1, -2) .. "R" or name:find("L_", 1, true) and (name:gsub("L_", "R_")) or nil }
		KIN[name] = k
	end
	return k
end
-- The joints a pose is about, and which way round
local function apply(r, sum)
	for name, j in r.joints do
		local k = kin(name)
		if name == "Body" or r.legs and k.leg then continue end
		local own = sum[name]
		local other = k.right and sum[k.right]
		local x, y, z = 0, 0, 0
		if own then x, y, z = own[1], own[2], own[3] end
		-- a left part follows the right one, unless its own pose says otherwise
		if other and not (own and own.alone) then x, y, z = x + other[1], y - other[2], z - other[3] end
		j.Transform = CFrame.fromEulerAnglesYXZ(rad(x), rad(y), rad(z))
	end
end
local function snap(at) return math.max(0, sin(at)) ^ 10 end

function Bugs.step(r, dt)
	local bug, j = KINDS[r.base.Parent and r.base.Parent.Name or ""], r.joints
	if not bug or not j.Body then return end
	local base, t, d, n = r.base.CFrame, r.t, r.fallen, r.stun
	if not r.body then
		r.body = { at = { x = 0, z = 0, up = 0, back = 0 }, v = { x = 0, z = 0, up = 0, back = 0 } }
		r.swift, r.beat, r.on, r.held, r.air = Vector3.zero, r.seed, 0, 0, 0
		local part = j.Body.Part1
		local high = (j.Body.C1:Inverse()).Position.Y -- the middle of the body part, seen from its joint
		r.top, r.under = part.Size.Y / 2 + high, part.Size.Y / 2 - high
		if bug.walk then
			r.floor = -r.base.Size.Y / 2 - r.base.Parent.Humanoid.HipHeight
			r.legs = legsOf(r)
			for _, leg in r.legs do r.span = math.max(r.span or 0, leg.tip.Magnitude) end
			r.hill, r.side, r.rise = 0, 0, 0
		end
	end
	local live = (1 - d) * (1 - n)
	local step = r.mark and base.Position - r.mark or Vector3.zero
	r.mark = base.Position
	if step.Magnitude < 12 then r.swift = r.swift:Lerp(base:VectorToObjectSpace(step / dt), 1 - math.exp(-14 * dt)) end
	local v = r.swift * LEVEL
	local jerk = (r.swift - r.flow) * LEVEL
	local size = bug.walk and r.span or bug.low * 1.6

	---- what it is doing
	local sum = {}
	local act = r.act and bug.acts[r.act]
	local acting = act and r.mob and r.mob.Attacks[r.act] ~= nil
	local up, hit = 0, 0
	if acting then up, hit = help.phase(r, r.act) end
	local late = acting and r.busy == r.act and r.t - r.actAt >= r.mob.Attacks[r.act].Wind
	r.on = help.toward(r.on, late and not r.down and 1 or 0, dt, 12)
	if acting then
		up *= r.down and 0 or 1
		add(sum, act.wind, up * live)
		add(sum, act.on, r.on * live)
		if act.hit then add(sum, act.hit, hit * live * (r.busy == r.act and 1 or math.min(1, hit * 1.2))) end
		add(sum, act.kick, r.kick * live)
	elseif not r.mob and bug.shoot then -- Lantern Hunt: it takes aim and shoots
		add(sum, bug.acts[bug.shoot].wind, r.aim)
		add(sum, bug.acts[bug.shoot].kick, r.kick * 1.4)
	end
	if r.act == "Charge" and up > 0.05 then add(sum, { ThighR_1 = { 16 * (0.5 + 0.5 * sin(t * 12)) }, ThighL_1 = { 0 } }, up * live) end -- it paws the ground

	---- what it always does
	local calm = live * (1 - math.max(up, hit, r.on) * 0.7)
	local sway = bug.sway or 1
	local lag = clamp(-r.turn * 5, -16, 16)
	for i, name in bug.tail do
		add(sum, { [name] = { (3 * sin(t * 1.7 - i * 0.8 + r.seed) - clamp(jerk.Z * 0.5, -8, 8)) * sway, (3.5 * sin(t * 1.1 - i * 0.9 + r.seed) + lag / #bug.tail * 1.6) * sway, 0 } }, live)
	end
	local left, high = help.bearing(r, "Head")
	local look = r.track * live
	left, high = clamp(left, -48, 48) * look + (1 - r.track) * 13 * sin(t * 0.6 + r.seed) * sin(t * 0.23) * live, clamp(high, -24, 24) * look
	if j.Neck then
		add(sum, { Neck = { 0.45 * high + 2 * sin(t * 1.2 + r.seed) * calm, 0.45 * left }, Head = { 0.45 * high - 1.5 * sin(t * 1.2 + r.seed - 0.6) * calm, 0.45 * left } }, 1)
	else
		add(sum, { Head = { 0.7 * high + 2 * sin(t * 1.4 + r.seed) * calm, 0.7 * left } }, 1)
	end
	add(sum, { JawR = { 0, -12 * snap(t * 1.7 + r.seed) } }, calm)
	if j.Jaw then add(sum, { Jaw = { -5 * snap(t * 0.9 + r.seed) } }, calm) end
	if j.ArmR then add(sum, { ArmR = { 2.5 * sin(t * 1.3 + r.seed) }, BladeR = { 3.5 * sin(t * 1.3 + r.seed - 0.7) } }, calm * sway) end
	-- the more the orb has taken, the wilder it swings
	local orb = r.base.Parent:GetAttribute("Orb")
	if orb and j.Core then
		local w = 1 - orb
		add(sum, { Core = { (1.5 + 7 * w) * sin(t * (2 + 9 * w)), 0, (1.5 + 7 * w) * sin(t * (1.6 + 7.3 * w) + 1) } }, live)
	end
	-- stunned or dead it hangs its head, and everything twitches
	add(sum, { Head = { -16 }, Neck = { -8 }, JawR = { 0, -18 }, Jaw = { -14 }, ArmR = { -14 }, BladeR = { -20 } }, math.max(n * (1 + 0.25 * sin(t * 9)), d))

	---- wings
	if bug.wings then
		local work = (bug.big and 1 + clamp(r.flow.Y * 0.05 + v.Magnitude * 0.02, -0.3, 0.6) or 1) * (1 - 0.5 * n)
		r.beat += dt * bug.wings[1] * work * (1 - d)
		local much = (1 - 0.45 * n) * (1 - d) * (bug.big and 1 - 0.5 * r.on * (r.act == "Blades" and 1 or 0) or 1)
		add(sum, { WingR_1 = { 6 + bug.wings[2] * sin(r.beat) }, WingR_2 = { 4 + bug.wings[3] * sin(r.beat - 0.8) } }, much)
		add(sum, { WingR_1 = { -26 }, WingR_2 = { -20 } }, d)
	elseif j.WingR then
		local open = sum.WingR and clamp(sum.WingR[1] / 24, 0, 1) or 0
		add(sum, { WingR = { 14 * sin(t * 64) }, FanR = { 20 * sin(t * 64 - 0.9) } }, open)
	end
	if not bug.walk then
		-- its legs hang and trail behind
		local back = clamp(-v.Z * 0.5, -6, 14)
		for k = 1, 3 do add(sum, { [`ThighR_{k}`] = { 4 * sin(t * 1.9 + k * 1.3 + r.seed) - back * 0.5 }, [`ShinR_{k}`] = { 6 * sin(t * 1.9 + k * 1.3 + r.seed - 0.8) - back } }, live) end
	end
	if d > 0 then
		-- on its back the legs curl up, with a last twitch
		local twitch = 7 * sin(t * 21) * clamp(1 - (r.t - r.down) / 1.6, 0, 1)
		for k = 1, 3 do add(sum, { [`ThighR_{k}`] = { 22 + twitch }, [`ShinR_{k}`] = { -44 - twitch } }, d) end
	end

	---- the body
	local b = sum.Body or { 0, 0, 0, 0, 0 }
	local transform
	if bug.walk then
		local w = bug.walk
		local acts = acting and r.mob.Attacks[r.act].Kind == "Leap" and late
		local off = acts and (r.t - r.actAt < r.mob.Attacks[r.act].Wind + 0.15 or not r.near or help.stand(base * Vector3.new(0, r.floor, 0), 0.5, 1.2) == nil)
		if off then
			r.air = help.toward(r.air, 1, dt, 18)
			for _, leg in r.legs do leg.at = nil end
		else
			if r.air > 0.6 then -- it lands
				r.air = 0.6
				r.body.v.up -= size * 2.4
				help.puff(base * Vector3.new(0, r.floor + 0.4, 0), 6)
			end
			r.air = help.toward(r.air, 0, dt, 16)
			local hill, side, rise = walk(r, dt, w, v)
			r.hill, r.side, r.rise = help.toward(r.hill, hill, dt, 8), help.toward(r.side, side, dt, 8), help.toward(r.rise, rise, dt, 9)
		end
		local go = clamp(v.Magnitude / (w.long * 4), 0, 1)
		help.heave(r.body, {
			x = clamp(-1.2 * jerk.Z, -9, 9) - 2.5 * go, z = clamp(1.1 * jerk.X, -7, 7),
			up = size * (0.02 * sin(t * 2 + r.seed) * (1 - go) + 0.025 * go * sin(t * 2 * math.pi / math.max(0.12, 2 * clamp(w.long / math.max(v.Magnitude, 0.1), w.quick, w.slow)))) * live, back = 0,
		}, dt, 11)
		local q = r.body.at
		local pivot = j.Body.C0.Position.Y - r.floor -- how high the joint of the body is above the ground
		local sunk = n * pivot * 0.3
		if bug.flat then
			sunk += d * math.max(0, pivot - r.under * 0.8)
			transform = CFrame.new(0, q.up + b[4] + r.rise * (1 - d) - sunk, q.back + b[5])
				* CFrame.fromEulerAnglesYXZ(rad(q.x + b[1] + r.hill * (1 - r.air) - 5 * d + 3 * r.hurt), rad(b[2]), rad(q.z + b[3] + r.side * (1 - r.air) + 11 * d + 5 * n * sin(t * 7)))
		else
			local over = smooth(clamp(d, 0, 1))
			local lift = d > 0 and (r.top * 0.92 - pivot) * over + sin(math.pi * clamp(d, 0, 1)) * pivot * 0.7 * (r.t - r.down < 0.5 and 1 or 0) or 0
			transform = CFrame.new(0, q.up + b[4] + r.rise * (1 - over) - sunk + lift, q.back + b[5])
				* CFrame.fromEulerAnglesYXZ(rad(q.x + b[1] + r.hill * (1 - r.air) + 4 * r.hurt), rad(b[2] + 50 * over), rad(q.z + b[3] + r.side * (1 - r.air) + 6 * n * sin(t * 8) + 176 * over))
		end
		j.Body.Transform = transform
		local pose = j.Body.C0 * transform * j.Body.C0:Inverse()
		for _, leg in r.legs do
			local a, c = sum[leg.ownThigh] or sum[leg.rightThigh], sum[leg.ownShin] or sum[leg.rightShin]
			local raised = math.max((act and act.wind and act.wind[leg.rightThigh] and up or 0), (act and act.hit and act.hit[leg.rightThigh] and hit * 0.7 or 0)) * live
			if r.act == "Charge" and leg.name == "R_1" then raised = up * live end
			local curled = bug.flat and d * 0.35 or d
			local spot = leg.at and base:PointToObjectSpace(leg.at) or leg.tip
			place(leg, pose, spot, clamp(math.max(raised, r.air, curled), 0, 1), a and a[1] or 0, c and c[1] or 0)
		end
	else
		local flap = bug.big and sin(r.beat - 0.4) or 0
		help.heave(r.body, {
			-- nose down when it goes forward, up when it brakes
			x = (clamp(1.1 * v.Z + 0.8 * jerk.Z, -26, 22) + 2.5 * sin(t * 1.3 + r.seed)) * live, z = (clamp(-1.1 * v.X - 0.8 * jerk.X + 5 * r.turn, -28, 28) + 3 * sin(t * 0.9 + r.seed)) * live,
			up = (bug.low * 0.16 * sin(t * 2.1 + r.seed) - 0.5 * flap) * live - 1.4 * n, back = 0.3 * sin(t * 1.1 + r.seed) * live,
		}, dt, 8)
		local q = r.body.at
		local over = smooth(clamp(d, 0, 1))
		transform = help.plunge(r, bug.low) * CFrame.new(0, q.up + b[4], q.back + b[5])
			* CFrame.fromEulerAnglesYXZ(rad(q.x + b[1] + 7 * r.hurt), rad(b[2] + 200 * over), rad(q.z + b[3] + 12 * n * sin(t * 6) + 172 * over))
		j.Body.Transform = transform
	end
	apply(r, sum)
	help.glow(r)
end
-- An egg: it flies out of her in a bow, lies there, and shakes more and more until it hatches
function Bugs.egg(r, dt)
	local model, shell = r.base.Parent, r.joints.Shell
	if not model or not shell then return end
	local now, laid, hatch, from, t = workspace:GetServerTimeNow(), model:GetAttribute("Laid"), model:GetAttribute("Hatch"), model:GetAttribute("From"), r.t
	if not laid or not hatch then return end
	local u, late = clamp((now - laid) / 0.8, 0, 1), clamp((now - laid) / (hatch - laid), 0, 1)
	local off, spin = Vector3.zero, 0
	if u < 1 and from then
		off = r.base.CFrame:PointToObjectSpace(from) * (1 - u) + Vector3.new(0, 14 * u * (1 - u), 0)
		spin = 300 * (1 - u)
	elseif not r.lies then
		r.lies = t
		if now - laid < 1.5 then
			help.sounds.at("Squelch", r.base, 0.7, 1.4)
			help.puff(r.base.Position - Vector3.new(0, 1.8, 0), 5)
		end
	end
	local much = u < 1 and 0 or (3 + 15 * late ^ 2) * math.max(0, sin(t * (2 + 5 * late))) ^ 2 + 9 * r.hurt
	local flat = r.lies and 12 * math.exp(-7 * (t - r.lies)) * sin((t - r.lies) * 22) or 0
	shell.Transform = CFrame.new(off) * CFrame.fromEulerAnglesYXZ(rad(spin + much * sin(t * 31 + r.seed) + flat), rad(r.seed * 60), rad(much * sin(t * 27)))
	r.tint = r.tint or shell.Part1.Color
	shell.Part1.Color = r.tint:Lerp(Color3.new(1, 0.85, 0.5), late * (0.35 + 0.35 * sin(t * (4 + 14 * late))))
end
Bugs.Walkers = { "Nipper", "Scyther", "Leaper", "Spitter", "Ramhorn", "Broodmaw" }
Bugs.Flyers = { "Buzzer", "Puffer", "Gloomwing" }
function Bugs.setup(lent) help = lent end
return Bugs
