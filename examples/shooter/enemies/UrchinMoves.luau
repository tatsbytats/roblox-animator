-- SALTLINE UrchinMoves: how the Urchin moves on your screen: a sea mine that flies. Its heavy belt whirls round it like a flywheel and holds it upright.
-- step(r, dt): r is what SaltlineMobs keeps of each mob. Only the joints: its flight, speed, damage and timing are the server's.
-- Shot down it drops like the lump of iron it is, and blinks until it blows up (Ragdolls).
local T = require(script.Parent:WaitForChild("MobTools"))
local M = {}
local toward, smooth, point = T.toward, T.smooth, T.point
local rad, sin, cos, clamp = math.rad, math.sin, math.cos, math.clamp
function M.setup() end

function M.step(r, dt)
	local j, n = r.joints, r.stun
	if not j.Body or r.down then return end
	if not r.ball then -- (not r.shell: SaltlineMobs sets that when a mob throws something)
		r.ball = T.zero("x", "z", "y", "side", "up", "back")
		r.belt, r.whirl, r.tumble, r.shots, r.struck = 0, 70, 0, 0, 0
		r.wind, r.pull = Vector3.zero, Vector3.zero
	end
	local shell, now, t, base = r.ball, r.t, r.t - r.actAt, r.base.CFrame

	---- how it is pulled along
	local wind = base:VectorToWorldSpace(r.flow)
	local pull = (wind - r.wind) / math.max(dt, 1 / 240)
	r.wind = wind
	if pull.Magnitude > 60 then pull = pull.Unit * 60 end
	r.pull = r.pull:Lerp(pull, 1 - math.exp(-8 * dt))
	local v, a = r.flow, base:VectorToObjectSpace(r.pull)

	---- the ram: it hauls itself back and up, its belt screaming, shaking all over. Then it comes at you head over heels like a saw
	local ram = r.mob.Attacks.Ram
	local rams, late = r.busy == "Ram", t >= ram.Wind
	r.up, r.stab = toward(r.up or 0, rams and not late and 1 or 0, dt, late and 18 or 6), toward(r.stab or 0, rams and late and 1 or 0, dt, 16)
	local up, stab = r.up, r.stab
	local tight = rams and not late and clamp(t / ram.Wind, 0, 1) or 0
	if rams and late then
		r.tumble -= 1250 * dt
		r.rammed = true
	elseif r.tumble < 0 then
		-- it goes on until it is the right way up again, slower and slower
		local rest = r.tumble % 360
		r.tumble = rest < 2 and 0 or -(360 - rest) - math.min(rest, math.max(rest * 6, 90) * dt)
		if r.tumble <= -359 then r.tumble = 0 end
	end
	if r.rammed and not rams then -- it bounces off
		r.rammed = nil
		shell.v.up += 13
		shell.v.back += 9
		shell.v.z += 160 * (math.random() < 0.5 and -1 or 1)
	end

	---- the mines: it sits back and holds its breath, then coughs them out one by one, each one knocking it back
	local a2 = r.mob.Attacks.Mines
	local lobs = r.busy == "Mines"
	r.lob = toward(r.lob or 0, lobs and 1 or 0, dt, 7)
	if lobs then
		if r.shotsOf ~= r.actAt then r.shotsOf, r.shots = r.actAt, 0 end
		if r.shots < a2.Count and t > a2.Wind + r.shots * a2.Every then
			r.shots += 1
			shell.v.back += 17
			shell.v.x += 210
			shell.v.up -= 6
			shell.v.z += 70 * (r.shots % 2 * 2 - 1)
			r.cough = 1
		end
	end
	local swell = lobs and smooth(t / a2.Wind) * (r.shots == 0 and 1 or 0) or 0
	r.cough = toward(r.cough or 0, 0, dt, 9)

	---- hits: heavy as it is, it only rolls aside, and its belt stutters
	if r.hurt > r.struck + 0.3 then
		local to = math.random() < 0.5 and -1 or 1
		shell.v.z += 105 * to
		shell.v.x += 45
		shell.v.back += 5
		shell.v.up -= 3
		r.whirl *= 0.5
	end
	r.struck = r.hurt

	---- the belt. The slower it goes, the more the ball under it wanders, as a top does before it falls over
	local pace = 75 + 5 * v.Magnitude + 2300 * math.max(up * tight ^ 0.6, stab) - 620 * r.lob * (1 - n)
	if n > 0.2 then pace = sin(now * 9) > 0.35 and 260 or 15 end
	r.whirl = toward(r.whirl, pace, dt, n > 0.2 and 7 or rams and 6 or 2.2)
	r.belt = (r.belt + r.whirl * dt) % 360

	---- the ball
	local calm = (1 - n) * (1 - up) * (1 - stab)
	local shake = 2.2 * tight ^ 2 + 1.4 * swell ^ 2
	local wander, round = 2.6 * calm + 15 * n, now * (1.5 + 3.6 * n) + r.seed
	T.spring(shell, {
		x = clamp(1.5 * v.Z + 0.65 * a.Z, -26, 24) * (1 - stab) + wander * sin(round) + 24 * up + 15 * swell - 5 * r.lob + 9 * n,
		z = clamp(-1.5 * v.X - 0.65 * a.X + 7 * r.turn, -26, 26) * (1 - stab) + wander * cos(round),
		y = 5 * sin(now * 0.5 + r.seed) * calm,
		side = 0.3 * sin(now * 0.7 + r.seed) * calm,
		up = 0.45 * sin(now * 1.25 + r.seed) * (1 - n) - 0.016 * a.Y + 1.5 * up + 1.5 * stab - 1 * n - 0.5 * swell,
		back = 2.5 * up + 1.1 * swell,
	}, dt, 6.5 + 5 * math.max(stab, r.lob), 0.8)
	local q = shell.at
	j.Body.Transform = CFrame.new(q.side + 0.05 * shake * sin(now * 83), q.up + 0.05 * shake * sin(now * 71), q.back)
		* CFrame.fromEulerAnglesYXZ(rad(q.x + shake * sin(now * 59)), rad(q.y), rad(q.z + shake * sin(now * 67))) * CFrame.Angles(rad(r.tumble), 0, 0)
	if j.Belt then j.Belt.Transform = CFrame.Angles(rad(1.6 * sin(now * 2.1) * calm + 3 * n * sin(now * 5)), 0, 0) * CFrame.Angles(0, rad(r.belt), 0) end

	---- its eye follows you, looks about when there is nobody, squeezes shut before it spits and is punched in by every mine
	if now > (r.lookAt or 0) then r.lookAt, r.lookX, r.lookY = now + 0.8 + 1.5 * math.random(), (math.random() * 2 - 1) * 8, (math.random() * 2 - 1) * 13 end
	local free = calm * (1 - r.track)
	point(r, "Eye", dt, r.track * calm, { 14, 11, 11 }, (r.lookX or 0) * free - 8 * n, (r.lookY or 0) * free, -0.22 * swell + 0.42 * r.cough + 0.3 * math.max(up, stab))
	-- the core on top heaves like something alive, and ducks into the shell when it rams
	if j.Core then j.Core.Transform = CFrame.new(0, 0.09 * sin(now * 2.6) * (1 - stab) - 0.55 * math.max(up, stab) + 0.25 * swell - 0.3 * r.cough, 0) end
end
return M
