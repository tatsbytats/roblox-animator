-- SALTLINE MobTools: what the enemies' motion modules share. Angles are degrees.
local T = {}
local rad, clamp, sin = math.rad, math.clamp, math.sin
function T.bend(joint, x, y, z) if joint then joint.Transform = CFrame.fromEulerAnglesYXZ(rad(x), rad(y or 0), rad(z or 0)) end end
function T.toward(now, goal, dt, pace) return now + (goal - now) * (1 - math.exp(-pace * dt)) end
function T.smooth(u) u = clamp(u, 0, 1) return u * u * (3 - 2 * u) end
-- Weight on a spring. s: { at = { name = number }, v = { ... } }. soft: 0.6 swings to and fro a while, 1.25 hardly
function T.spring(s, goal, dt, pace, soft)
	local n = math.max(1, math.ceil(dt * 120))
	local h = math.min(dt, 0.1) / n
	for name, now in s.at do
		local v = s.v[name]
		for _ = 1, n do
			v += ((goal[name] - now) * pace * pace - v * soft * pace) * h
			now += v * h
		end
		s.at[name], s.v[name] = now, v
	end
end
function T.zero(...)
	local s = { at = {}, v = {} }
	for _, name in { ... } do s.at[name], s.v[name] = 0, 0 end
	return s
end
-- Turns a gun (or a head) on its joint until it points at r.goal. much: 0 leaves it as it rests (x up, y left), 1 is right on it.
-- most: { degrees to either side, up, down }. back: studs the shot knocks it back
function T.point(r, name, dt, much, most, x, y, back)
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
	s.x = T.toward(s.x, x, dt, pace)
	s.y = (s.y + ((y - s.y + 180) % 360 - 180) * (1 - math.exp(-pace * dt)) + 180) % 360 - 180
	j.Transform = CFrame.fromEulerAnglesYXZ(rad(s.x), rad(s.y), 0) * CFrame.new(0, 0, back or 0)
end

-- A bullet flies straight out of the barrel, so the barrel has to be on the spot when it leaves. point() gets close, but it trails behind and the
-- recoil shakes it. This turns the gun the last few degrees, once everything else has moved. much: 1 is right on it
local MOST = 35 -- degrees: more than this would tear the gun off its mount
-- Where a part is with the joints as they are set now. The engine only moves it there after this
local function pose(r, part)
	if part == r.base then return part.CFrame end
	local j = r.joints[part.Name]
	return pose(r, j.Part0) * j.C0 * j.Transform * j.C1:Inverse()
end
function T.onto(r, name, muzzle, spot, much)
	local j = r.joints[name]
	if not j then return end
	-- everything as the hinge sees it
	local at = pose(r, j.Part0) * j.C0
	local barrel, to = at:ToObjectSpace(pose(r, muzzle.Parent) * muzzle.CFrame), at:PointToObjectSpace(spot)
	local from, way = barrel.Position, barrel.LookVector
	-- how far along the barrel something is that is as far from the hinge as the spot
	local along = from:Dot(way)
	local inside = along * along - from:Dot(from) + to:Dot(to)
	local reach = inside > 0 and math.sqrt(inside) - along or 0
	if reach < 1 then return end -- closer than the end of the barrel
	local now, goal = (from + way * reach).Unit, to.Unit
	local axis, turn = now:Cross(goal), now:Angle(goal)
	if turn < 1e-4 or turn > rad(MOST) then return end
	j.Transform = CFrame.fromAxisAngle(axis.Unit, turn * much) * j.Transform
end
return T
