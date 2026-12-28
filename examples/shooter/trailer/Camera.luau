-- The camera operator. Works in action time like the fight, so a slowed moment slows the camera move too.
-- He stays on the +X side of the two fighters: the runner always travels left to right until the kick throws him back.
local V = Vector3.new
local function ease(x) x = math.clamp(x, 0, 1) return x * x * (3 - 2 * x) end
local C = {}
-- { from, to, stand on, offset start > end, look at, offset start > end, lens start > end, tilt start > end }
-- marks: a = runner, b = lookout, m = halfway between them, o = the stage
local SHOTS = {
	{ 0, 1.72, "a", V(4.6, -2.2, -5.2), V(3.4, .75, -5.6), "a", V(0, -1.5, 0), V(0, .95, -.3), 42, 32, -3, 1 },        -- boots, then the face as he hears it
	{ 1.72, 2.08, "b", V(5.2, -.2, 6.8), V(4.4, -.1, 6.2), "b", V(.2, .75, .9), V(.1, .8, 1.1), 38, 34, 3, 0 },        -- the lookout commits
	{ 2.08, 3.32, "a", V(4.8, -1, -7.4), V(6, -1.8, -6), "a", V(-.4, 0, -.4), V(0, .1, -.6), 42, 46, 4, -4 },     -- ducks, launches
	{ 3.32, 4.38, "a", V(7.6, .4, 1.6), V(7, -1.5, -2.8), "a", V(0, .1, -1.3), V(0, -.2, -1.6), 46, 41, -3, 2 },     -- side by side with the sprint
	{ 4.38, 5.74, "a", V(7.4, -.9, -4.6), V(6.2, .5, 2.4), "a", V(0, .1, -1.4), V(0, .45, 0), 46, 42, 4, -2 },         -- slide, crash, turn
	{ 5.74, 7.4, "a", V(4.3, .7, 5.2), V(3.5, 1.1, 4.4), "a", V(0, .5, .4), V(0, .6, .1), 38, 36, 1, -2 },           -- behind the crate
	{ 7.4, 8.12, "o", V(4.6, 1.3, -4), V(4.4, .9, -7.4), "a", V(.2, .1, 0), V(0, -.2, .3), 48, 50, -5, 3 },           -- over the top, at the lens
	{ 8.12, 9.12, "m", V(9.4, .5, 1.6), V(6.6, .5, .8), "m", V(0, .5, 0), V(0, .8, .1), 44, 40, 2, -4 },               -- parry, stock
	{ 9.12, 9.94, "m", V(6.6, -1.3, 4.2), V(6.2, -1.6, 2.4), "m", V(0, .3, 0), V(0, .1, 0), 48, 44, 5, -3 },           -- under the swing
	{ 9.94, 10.66, "m", V(8.4, -1, -3.4), V(8, -.6, -1.8), "m", V(0, 0, 0), V(0, .3, 0), 46, 42, -3, 2 },              -- driven back
	{ 10.66, 11.66, "m", V(0, .9, 6.6), V(0, -.2, 6.8), "m", V(0, .6, 0), V(0, .5, 0), 42, 42, 3, -3, orbit = { -52, 98 } }, -- circling with them
	{ 11.66, 12.46, "m", V(9, -1.2, -1.2), V(9.6, -1, -3), "m", V(0, .3, -.4), V(0, -.1, -2), 42, 52, 0, -4 },         -- the boot
	{ 12.46, 13.12, "b", V(4.2, .8, 4.2), V(3.6, .7, 3.2), "a", V(0, .5, 1.6), V(0, .5, 1), 42, 36, 2, 0 },          -- over his shoulder
	{ 13.12, 13.86, "a", V(2.6, -1.2, 8.6), V(-.4, -1.3, 8), "a", V(.6, .1, 0), V(-.4, .1, 0), 44, 46, -5, 4 },        -- the dive
	{ 13.86, 14.5, "b", V(5.6, .1, -6.4), V(4.6, .4, -6), "b", V(-.8, .3, 0), V(-.8, .4, 0), 42, 38, 3, 0 },           -- into the drums
	{ 14.5, 15.2, "a", V(2.2, 1.9, 5.4), V(1.2, 1.8, 5), "a", V(-.3, .75, .3), V(-.3, 1.3, .3), 37, 33, 0, -2 },       -- breath, sights
	{ 15.2, 16.12, "o", V(8.6, 1.9, -34.6), V(8.9, 1.5, -33.8), "o", V(3.6, 2.9, -20), V(5.6, 2, -20), 50, 47, 3, -1 },-- behind him as it goes up
	{ 16.12, 99, "o", V(2.6, 2.1, -16.6), V(3.4, 2.4, -18.4), "a", V(-.6, -.5, 0), V(-.3, .1, 0), 36, 31, 1, 0 },     -- past the fallen man, he stands
}
C.LAST = 17.75
function C.view(t, a, b)
	local m = { a = a, b = b, m = (a + b) / 2, o = Vector3.zero }
	for _, s in SHOTS do
		if t < s[2] then
			local u = math.clamp((t - s[1]) / (math.min(s[2], C.LAST) - s[1]), 0, 1)
			u = u * .55 + ease(u) * .45
			local off = s[4]:Lerp(s[5], u)
			if s.orbit then off = CFrame.Angles(0, math.rad(s.orbit[1] + (s.orbit[2] - s.orbit[1]) * u), 0) * off end
			local pos = m[s[3]] + off
			return V(pos.X, math.max(pos.Y, .45), pos.Z), m[s[6]] + s[7]:Lerp(s[8], u), s[9] + (s[10] - s[9]) * u, s[11] + (s[12] - s[11]) * u, s
		end
	end
end
return C
