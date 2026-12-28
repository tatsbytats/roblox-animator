-- SALTLINE mob poses: how the Lugworm bends (the Roller: RollerMoves). The screens and the server both use this. The server keeps its
-- own copy in the same pose, so a shot hits what it looks to hit: no core while the Lugworm's jaws are shut.
local Poses = {}
local rad, clamp = math.rad, math.clamp

local function smooth(u)
	u = clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end
local function toward(now, goal, dt, pace) return now + (goal - now) * (1 - math.exp(-pace * dt)) end
local function bend(joints, name, x, y, z)
	local j = joints[name]
	if j then j.Transform = CFrame.fromEulerAnglesYXZ(rad(x), rad(y or 0), rad(z or 0)) end
end
Poses.smooth = smooth

-- A blow after this many seconds of warning. up: 0 to 1 while it draws back. down: 1 when it lands, back to 0 after staying a while
function Poses.blow(t, wind, stay)
	local fall = clamp((t - wind + 0.1) / 0.12, 0, 1)
	return smooth(t / (wind * 0.7)) * (1 - fall), fall ^ 1.5 * (1 - smooth((t - wind - stay) / 0.5))
end

---------------------------------------------------------------- the Lugworm
Poses.NEAR, Poses.FAR = 10.7, 15 -- studs ahead of it that its bite can come down
Poses.DEEP = 24 -- studs it is down while it is under the sand
function Poses.newWorm() return { out = 0, low = 0, top = 0, jaw = 0, whirl = 0 } end
-- out: whether it is up. far: how far ahead it bites. busy: false once the attack is over or broken off. stun: 0 to 1.
-- down: degrees from its head down to what its laser burns
function Poses.stepWorm(s, dt, out, act, t, attack, far, busy, stun, down)
	local pace = dt / (out and 0.42 or 0.6)
	s.out = clamp(s.out + (out and pace or -pace), 0, 1)
	local low, top, jaw = 0, 0, 0
	local wind = attack and attack.Wind or 0
	s.whirl = 0
	if act == "Bite" and (busy or t > wind) then
		local up, down = Poses.blow(t, wind, 0.5)
		local u = clamp((far - Poses.NEAR) / (Poses.FAR - Poses.NEAR), 0, 1)
		low, top, jaw = 5 * up - (22 + 6 * u) * down, 6 * up + 17 * u * down, 46 * up + 34 * down
	elseif act == "Whirl" and (busy or t > wind) then
		-- it winds itself up, then whips round once with its whole length
		local up, down = Poses.blow(t, wind, 0.25)
		low, top, jaw = 4 * up - 15 * down, 7 * up - 7 * down, 10 * up
		s.whirl = -50 * up + 360 * smooth((t - wind + 0.15) / 0.5)
	elseif act == "Laser" and busy then
		-- it leans over, opens up and points its mouth at the spot
		local ready = smooth(t / (wind * 0.8))
		low, top, jaw = -6 * ready, (24 - clamp(down or 20, -15, 75)) / 4 * ready, 46 * ready
	elseif act == "Breach" and t > wind then
		jaw = 46 * (1 - smooth((t - wind - 0.5) / 0.4))
	end
	low, top, jaw = low - 9 * stun, top - 4 * stun, math.max(jaw, 34 * stun) -- stunned it hangs there with its mouth open
	s.low, s.top, s.jaw = toward(s.low, low, dt, 26), toward(s.top, top, dt, 26), toward(s.jaw, jaw, dt, 22)
end
-- extra (screens only): body, how the whole of it lies. x(i), y(i), z(i): degrees for each of its eight joints
function Poses.Lugworm(joints, s, extra)
	local j, under = joints.Body, 1 - s.out
	if not j then return end
	-- it screws itself up out of the sand
	j.Transform = CFrame.new(0, -Poses.DEEP * under ^ 1.4, 0) * (extra and extra.body or CFrame.identity) * CFrame.Angles(0, rad(260 * under + s.whirl), 0)
	for i = 1, 8 do
		local x = (i <= 4 and s.low or s.top)
		if extra then bend(joints, i < 8 and "Seg" .. i or "Head", x + extra.x(i), extra.y(i), extra.z(i)) else bend(joints, i < 8 and "Seg" .. i or "Head", x) end
	end
	for k = 1, 4 do bend(joints, "Jaw" .. k, s.jaw + (extra and extra.jaw or 0)) end
end
return Poses