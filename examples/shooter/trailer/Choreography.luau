-- CROSSING FIRE | one unbroken fight for two block R15s: ambush, sprint, slide, reload, vault, close combat, dive, last shot.
-- Times here are ACTION time. RAMPS slows the film down around the big moments; clock() turns film time into action time.
-- A = the runner (M4A1), starts at the far end facing -Z. B = the lookout (AK47), faces him. Yaw grows to the left.
--   hip {x, y, z} world     rot {yaw, pitch, roll}: pitch - leans forward, roll + leans left     chest {pitch, yaw, roll} on the hips
--   gaze {space, x, y, forward} what the eyes follow     nod {pitch, yaw, roll, weight} on top of the gaze
--   gun {space, x, y, forward, pitch, yaw, roll}: "a" aims from the chest, "c" is carried by the chest, "w" is fixed in the world
--   LH LF RF {space, x, y, forward}: c chest, p hips, w world, g own rifle, G the other rifle, oc op oh the opponent's body
local E = require(script:WaitForChild("Engine"))
local V, CF = Vector3.new, CFrame.new
local sin, cos, rad = math.sin, math.cos, math.rad
local key, steps, gait, hit = E.key, E.steps, E.gait, E.hit
local M = { LENGTH = 18.2, END = 22 }

local function HOLD() return { "g", -.23, -.02, .89 } end -- support hand under the rifle
local function AIM(yaw, roll, x) return { "a", x or .62, .4, .82, 0, yaw or 0, roll or 0 } end
local function LOW() return { "c", .36, -.3, .8, -32, 26, 6 } end
local function PORT() return { "c", .45, -.22, .85, 26, 52, 4 } end

---------------------------------------------------------------- 0.0 - 2.4 walks in, hears it, ducks the first burst
key("A", 0, { hip = { -2.2, 1.84, 58 }, rot = { 3, -2, 0 }, chest = { -5, -6, 0 }, gun = LOW(), gaze = { "w", -16, 3.5, 40 }, nod = { -4, 0, 2 }, LH = HOLD() })
key("A", .7, { hip = { -2.05, 1.84, 54.6 }, rot = { 1, -3, 1 }, chest = { -6, 4, -1 }, gaze = { "w", -13, 3.8, 36 }, gun = { "c", .5, -.34, .8, -36, 26, 6 } })
key("A", 1.1, { gaze = { "w", 9, 3.2, 38 } })
key("A", 1.35, { hip = { -2.1, 1.82, 51.6 }, rot = { -3, -3, -1 }, chest = { -5, -4, 1 }, gaze = { "w", 10, 3.2, 34 } })
key("A", 1.62, { gaze = { "oh", 0, 0, 0 }, nod = { 3, 0, -4 } }) -- the eyes catch him first
key("A", 1.74, { hip = { -2.15, 1.82, 50.5 }, rot = { -8, -5, 0 }, chest = { 2, -2, 0 }, gun = { "c", .52, -.22, .82, -26, 24, 4 } })
key("A", 1.98, { hip = { -2.2, 1.8, 50.35, stop = true }, rot = { -14, -7, 1 }, chest = { -5, 2, 0 }, gun = { "c", .56, .12, .84, -10, 14, 0 }, nod = { 0, 0, 0 } })
key("A", 2.1, { gun = { "c", .5, .05, .7, 8, 30, 10 }, nod = { -26, -8, 14 }, chest = { -26, -10, 8 }, gaze = { "w", 1, 0, 44 } })
key("A", 2.26, { hip = { -2.95, 1.12, 50 }, rot = { 6, -26, 14 }, chest = { -24, -4, 9 }, gun = PORT(), nod = { -20, 0, 6 }, gaze = { "w", -6, 1, 40 } })
key("A", 2.48, { hip = { -4.4, 1.5, 48 }, rot = { 27, -34, 15 }, chest = { -10, 6, 4 }, nod = { 2, 0, 0 }, gaze = { "w", -7, 2.4, 34 } })
steps("A", "RF", { { 1.86, 2.36, -1.5, 50.7, -30 } })
steps("A", "LF", { { 2.12, 2.46, -3.6, 49.3, 8 } })

---------------------------------------------------------------- 2.5 - 4.4 flat-out sprint, weaving between the bursts
key("A", 2.95, { hip = { -5.7, 1.84, 40.6 }, rot = { 4, -21, 3 }, chest = { -5, 0, 0 }, gaze = { "oh", 0, 0, 0 }, gun = { "c", .42, -.18, .86, 30, 54, 2 } })
key("A", 3.2, { nod = { -4, 0, -5 }, chest = { -8, -6, -3 } })
key("A", 3.42, { hip = { -4.8, 1.82, 32.2 }, rot = { -15, -20, -10 }, chest = { -7, 2, 0 }, gaze = { "w", 1, 2.4, 14 } })
key("A", 3.66, { chest = { -22, 8, -6 }, nod = { -14, 0, -8 }, gun = { "c", .42, -.1, .76, 38, 50, 8 } }) -- one goes past his ear
key("A", 3.86, { hip = { -2.2, 1.78, 24.4 }, rot = { -18, -23, -7 }, chest = { -9, -2, 0 }, nod = { 0, 0, 0 }, gaze = { "w", .5, 1.5, 4 } })
key("A", 4.2, { hip = { .1, 1.72, 17.6 }, rot = { -12, -17, 0 }, chest = { -8, 2, 0 }, gun = { "c", .5, -.05, .84, 14, 36, 0 }, gaze = { "oh", 0, 0, 0 } })
gait("A", -.48, 1.5, { step = .495, first = "LF", width = .4 })
gait("A", 2.56, 4.2, { step = .235, run = 1, first = "RF", width = .34 })

---------------------------------------------------------------- 4.4 - 5.6 drops into the slide, fires over his boots, boots meet the crate
key("A", 4.4, { hip = { .75, 1.3, 13.9 }, rot = { -14, 12, 8 }, chest = { -14, -6, 0 }, gun = { "c", .6, .15, .88, 4, 16, -4 }, LF = { "p", -.4, -1.05, .1, toe = -30 }, RF = { "p", .4, -1.3, 1.15, toe = 4 } })
key("A", 4.58, { hip = { .95, .74, 10.6 }, rot = { -24, 42, 12 }, chest = { -10, -4, -6 }, gun = AIM(0, -10), LF = { "p", -.6, -.78, .34, toe = -30, pole = V(-.9, .2, -1) }, RF = { "p", .42, -1.36, .98, toe = 0 } })
key("A", 4.95, { hip = { .95, .62, 6.4 }, rot = { -26, 46, 14 }, chest = { -16, 0, -8 }, gun = AIM(0, -12), LF = { "p", -.62, -.76, .32, toe = -30, pole = V(-.9, .2, -1) }, RF = { "p", .42, -1.4, .94, toe = 0 } })
key("A", 5.2, { hip = { .85, .7, 4.55 }, rot = { -14, 28, 10 }, chest = { -26, 2, -4 }, gun = { "c", .55, .1, .82, 8, 22, -4 }, RF = { "w", 1.0, .72, 3.1, yaw = -5, toe = 40 }, LF = { "p", -.55, -.8, .7, toe = -20, pole = V(-.9, .3, -1) }, gaze = { "w", .5, 2.6, 1 } })
key("A", 5.38, { hip = { .7, 1.0, 4.0 }, rot = { 30, -6, 4 }, chest = { -26, 10, 0 }, gun = PORT(), nod = { -8, 0, 0 } })
hit("A", 5.22, { chest = V(-12, 0, 0), head = V(-10, 0, 0), gun = V(0, -.1, -.1) })
-- the rest of the speed turns him round and puts his back against the crate
key("A", 5.6, { hip = { .45, 1.12, 3.62 }, rot = { 118, -8, 0 }, chest = { -14, 14, 0 }, gaze = { "w", -4, 2, 9 }, gun = PORT() })
key("A", 5.76, { hip = { .3, .98, 3.42, stop = true }, rot = { 176, 7, 0 }, chest = { 3, 2, 0 }, nod = { 8, 0, 0 } })
key("A", 6.02, { hip = { .25, .66, 3.6 }, rot = { 184, 15, 2 }, chest = { -14, 2, -2 }, gun = { "c", .5, -.1, .85, 26, 38, -14 }, gaze = { "g", 0, .1, 1.3 }, nod = { 0, 0, 0 } })
hit("A", 5.74, { chest = V(9, 0, 0), head = V(13, 0, 0), gun = V(0, .1, .12) })
steps("A", "LF", { { 5.42, 5.6, -.5, 4.6, 60 }, { 5.74, 6.98, .95, 5.1, 176 } })
steps("A", "RF", { { 5.6, 5.8, .35, 4.9, 150 }, { 5.94, 7.0, -.55, 5.45, 192 } })

---------------------------------------------------------------- 6.0 - 7.0 reload with bullets chewing the crate behind his head
key("A", 5.86, { LH = HOLD() })
key("A", 5.98, { LH = { "g", 0, -.62, 1.34 } })
key("A", 6.1, { LH = { "c", -.75, -1.05, .75 } }) -- old magazine is dropped, not placed
key("A", 6.22, { LH = { "p", -1.05, .15, .3 } })
key("A", 6.38, { LH = { "g", -.15, -1.1, 1.3 } })
key("A", 6.47, { LH = { "g", 0, -.55, 1.32, snap = true } })
key("A", 6.55, { LH = { "g", -.2, -.2, 1.0 } })
key("A", 6.65, { LH = { "g", -.18, .62, .72 } })
key("A", 6.74, { LH = { "g", -.2, .6, .22 } })
key("A", 6.9, { LH = HOLD() })
hit("A", 6.47, { gun = V(0, .09, 0), tilt = V(5, 0, -7) })
hit("A", 6.75, { gun = V(0, 0, .08), tilt = V(3, 0, 5) })
key("A", 6.3, { hip = { .25, .64, 3.62 }, rot = { 185, 13, 0 }, chest = { -20, -3, 3 }, gun = { "c", .48, 0, .85, 34, 34, -20 }, gaze = { "g", 0, 0, 1.3 } })
key("A", 6.6, { chest = { -12, 5, 0 }, gun = { "c", .5, -.05, .85, 24, 36, 4 }, gaze = { "g", 0, .4, 1 } })
hit("A", 5.95, { head = V(-9, 6, 5), chest = V(-7, 0, 3) })
hit("A", 6.56, { head = V(-12, -5, -6), chest = V(-9, 0, -4) })
key("A", 6.76, { hip = { .25, .68, 3.62 }, rot = { 188, 10, 0 }, gaze = { "w", 6, 2.8, 1 } }) -- looks back over the shoulder, decides
key("A", 6.95, { hip = { .22, .8, 3.8 }, rot = { 198, -4, 0 }, chest = { -20, 14, 0 }, gun = PORT(), gaze = { "w", 1, 2.6, 0 } })

---------------------------------------------------------------- 7.0 - 8.0 rolls off the crate, plants a hand and goes over it
key("A", 7.14, { hip = { .1, 1.25, 4.6 }, rot = { 268, -22, 6 }, chest = { -16, 10, 0 }, gaze = { "w", -1, 2.6, 1 } })
key("A", 7.3, { hip = { -.2, 1.22, 5.35 }, rot = { 338, -28, 0 }, chest = { -18, 6, 0 }, gun = { "c", .55, -.1, .8, 34, 40, 0 }, LH = HOLD() })
key("A", 7.46, { hip = { -.3, 1.66, 4.5, air = false }, rot = { 356, -30, 4 }, chest = { -10, -4, 0 }, gun = { "c", .7, .05, .8, 38, 30, 0 }, LH = { "c", -1.2, .3, 1.1, pole = V(-1, -.3, .5) } })
key("A", 7.6, { hip = { -.25, 3.0, 2.8 }, rot = { 350, -44, 34 }, chest = { 4, -8, 4 }, LH = { "w", -1.55, 3.02, 1.55, pole = V(-1, .3, .6) }, gun = { "c", .8, .1, .85, 30, 22, 0 } })
key("A", 7.72, { hip = { .1, 3.95, 1.0 }, rot = { 342, -34, 62 }, chest = { 6, -4, -8 }, LH = { "w", -1.55, 3.02, 1.5, pole = V(-1, .3, .6) }, gaze = { "oh", 0, 0, 0 } })
key("A", 7.86, { hip = { -.2, 3.25, -1.0 }, rot = { 354, -18, 26 }, chest = { -8, 0, 0 }, LH = { "c", -1.5, .1, .5, pole = V(-1, .1, .6) }, gun = { "c", .8, -.05, .85, 22, 30, 0 } })
key("A", 8.05, { hip = { -.45, 1.5, -3.1 }, rot = { 360, -24, 0 }, chest = { -20, 0, 0 }, LH = { "c", -1.35, -.2, .5 }, gun = { "c", .6, -.2, .8, 16, 42, 0 } })
key("A", 8.2, { LH = HOLD() })
steps("A", "LF", { { 7.16, 7.5, -.75, 4.3, 340, toe = -45 } })
steps("A", "RF", { { 7.16, 7.4, .4, 5.9, 330, toe = -40 } })
key("A", 7.62, { LF = { "p", -.3, -1.45, -.45, toe = -50 }, RF = { "p", .5, -1.5, -.3, toe = -50 } })
key("A", 7.76, { LF = { "p", -.1, -1.25, .35, toe = -40 }, RF = { "p", .55, -1.4, .75, toe = -30 } })
key("A", 7.92, { LF = { "p", -.2, -1.15, .1, toe = -30 }, RF = { "p", .4, -1.5, .75, toe = -10 } })
hit("A", 8.07, { chest = V(-7, 0, 0), head = V(-9, 0, 0), gun = V(0, -.12, 0) })
gait("A", 8.05, 8.4, { step = .175, run = 1, first = "RF", width = .34 })

---------------------------------------------------------------- 8.4 - 9.1 knocks the AK aside, steps through, stock to the jaw
key("A", 8.3, { hip = { -.6, 1.66, -5.9 }, rot = { 366, -24, 3 }, chest = { -6, 14, 0 }, gun = { "c", .25, -.35, .85, 28, 66, 0 } })
key("A", 8.55, { hip = { -.65, 1.52, -8.8 }, rot = { 348, -13, -3 }, chest = { -4, -16, 0 }, gun = { "c", .5, .2, 1.05, 30, 2, 0, snap = true } })
hit("A", 8.56, { gun = V(-.12, 0, .06), tilt = V(0, 9, 6), chest = V(0, 4, 0) })
key("A", 8.75, { hip = { -.6, 1.46, -10.7 }, rot = { 334, -12, -6 }, chest = { -4, -26, 0 }, gun = { "c", .85, .15, .72, 42, 80, -20 } })
key("A", 8.93, { hip = { -.5, 1.72, -12.05 }, rot = { 380, -15, 4 }, chest = { -5, 16, 0 }, gun = { "c", .72, .62, 1.12, -4, 176, 0 }, snap = true })
key("A", 9.0, { hip = { -.48, 1.72, -12.15 }, rot = { 383, -15, 4 }, chest = { -5, 20, 0 }, gun = { "c", .68, .62, 1.14, -4, 179, 0 } })
key("A", 9.2, { hip = { -.4, 1.62, -12.3 }, rot = { 398, -9, 6 }, chest = { -6, 30, 4 }, gun = { "c", .25, .25, 1, 14, 158, 0 } })
steps("A", "LF", { { 8.46, 9.04, -1.25, -9.6, 372 }, { 9.28, 9.72, -1.15, -12.1, 392 } })
steps("A", "RF", { { 8.86, 9.36, .15, -12.7, 372 }, { 9.52, 9.86, .95, -12.0, 350, toe = -45 } })

---------------------------------------------------------------- 9.2 - 10.6 the AK comes round; under it, then shoulder first into his ribs
key("A", 9.4, { hip = { -.2, 1.35, -12.35 }, rot = { 382, -16, 6 }, chest = { -16, 10, 6 }, gun = { "c", .4, -.1, .8, 44, 60, 0 } })
key("A", 9.6, { hip = { .15, .92, -12.4 }, rot = { 366, -34, -4 }, chest = { -40, 0, -4 }, gun = { "c", .42, -.2, .7, 30, 62, 0 }, nod = { 4, 0, 0, .6 } })
key("A", 9.76, { hip = { .45, .98, -12.75 }, rot = { 372, -38, -14 }, chest = { -26, 6, -6 }, nod = { 0, 0, 0, 1 } })
key("A", 9.98, { hip = { -.05, 1.3, -14.1, snap = true }, rot = { 366, -44, -4 }, chest = { -10, -14, 0 }, gun = { "c", .55, -.4, .6, 30, 58, 0 }, nod = { -4, 24, 0, 0 } })
key("A", 10.32, { hip = { -.25, 1.38, -16.7 }, rot = { 364, -42, -2 }, chest = { -8, -8, 0 }, nod = { -4, 26, 0, 0 } })
key("A", 10.52, { hip = { -.3, 1.5, -16.5 }, rot = { 358, -26, 0 }, chest = { -8, -2, 0 }, gun = { "c", .5, -.25, .85, 40, 60, 0 }, nod = { 0, 0, 0, .8 } })
hit("A", 9.99, { chest = V(8, 0, 0), head = V(8, 0, 0) })
steps("A", "LF", { { 9.88, 10.04, -.8, -14.0, 368, toe = -40 }, { 10.2, 10.74, -.9, -16.8, 368 } })
steps("A", "RF", { { 10.04, 10.2, .25, -15.0, 360, toe = -44 }, { 10.36, 10.84, .35, -15.3, 344 } })

---------------------------------------------------------------- 10.6 - 11.6 both hands on one rifle: they wrench each other half round
local CENTRE = V(-.3, 0, -17.25)
local function ring(angle, out, right) -- a spot on the circle they turn on, seen from the fighter standing there
	local a = rad(angle)
	return CENTRE.X + sin(a) * out + cos(a) * right, CENTRE.Z + cos(a) * out - sin(a) * right
end
for _, r in {
	{ 10.7, 0, 1.42, 1.62, -12, 4, 40, 58 }, { 10.88, 22, 1.3, 1.5, -20, -9, 54, 44 }, { 11.06, 62, 1.42, 1.66, -9, 8, 62, 64 },
	{ 11.24, 108, 1.28, 1.5, -19, -8, 50, 40 }, { 11.42, 150, 1.4, 1.62, -12, 8, 58, 60 }, { 11.6, 176, 1.36, 1.66, -10, 0, 48, 50 },
} do
	local x, z = ring(r[2], r[3], 0)
	key("A", r[1], { hip = { x, r[4], z }, rot = { 360 + r[2], r[5], r[6] }, chest = { -6, -r[6] * 1.3, r[6] * .8 }, gun = { "c", .42, -.02 + r[6] * .012, .92, r[7], r[8], r[6] }, nod = { 0, 0, -r[6], .8 } })
	local i, j = ring(r[2] + 180, r[3], 0)
	key("B", r[1] + .03, { hip = { i, 3.2 - r[4], j }, rot = { -180 + r[2], -r[5] * .3 - 10, r[6] }, chest = { -10, r[6] * 1.4 + 14, r[6] * .8 }, gun = { "c", 1.15, -.45, .45, 14 - r[6], -62, 0 }, nod = { 0, 0, -r[6], .8 } })
end
local function shuffle(who, foot, right, list)
	local t = {}
	for _, s in list do
		local angle = s[3] + (if who == "B" then 180 else 0)
		local x, z = ring(angle, s[4], right)
		table.insert(t, { s[1], s[2], x, z, (if who == "A" then 360 else -360) + angle - right * 14 })
	end
	steps(who, foot, t)
end
shuffle("A", "LF", -.6, { { 10.88, 11.08, 48, 1.1 }, { 11.2, 11.38, 118, 1.15 }, { 11.5, 11.9, 178, 1.2 } })
shuffle("A", "RF", .6, { { 10.98, 11.2, 66, 1.8 }, { 11.32, 11.5, 142, 1.8 }, { 11.64, 11.9, 180, 1.95 } })

---------------------------------------------------------------- 11.8 - 13.0 kicked off his feet: flies, hits flat, rolls over the shoulders and up
key("A", 11.84, { hip = { -.3, 1.72, -18.85 }, rot = { 540, -10, 0 }, chest = { -4, 0, 0 }, gun = { "c", .45, .1, 1.0, 40, 50, 0 } })
key("A", 11.92, { hip = { -.3, 1.8, -19.35 }, rot = { 540, -30, 0 }, chest = { -40, 0, 0 }, gun = { "c", .55, .3, 1.2, 20, 45, 0 }, LH = { "c", -1.3, .35, 1.2 }, nod = { -18, 0, 0, 0 } })
key("A", 12.12, { hip = { -.3, 2.05, -22.0 }, rot = { 540, 14, 3 }, chest = { -36, 0, 0 }, gun = { "c", .9, .25, 1.05, 16, 20, 0 }, LH = { "c", -1.5, .3, 1.05 }, nod = { -14, 0, 0, 0 } })
key("A", 12.36, { hip = { -.3, .66, -24.9 }, rot = { 540, 82, 2 }, chest = { -16, 0, 0 }, gun = { "c", 1.0, 0, .85, 34, 30, 0 }, LH = { "c", -1.7, -.2, .3 }, nod = { -30, 0, 0, 0 } })
hit("A", 12.37, { chest = V(-12, 0, 0), head = V(16, 0, 0), gun = V(0, .15, .1) })
key("A", 12.52, { hip = { -.3, 1.3, -26.2 }, rot = { 540, 142, 4 }, chest = { -40, 0, 0 }, gun = { "c", .5, -.25, .8, 30, 58, 0 }, LH = { "c", -1.2, -.5, .9 }, nod = { -42, 0, 0, 0 } })
key("A", 12.66, { hip = { -.3, 2.85, -27.3 }, rot = { 540, 214, 4 }, chest = { -44, 0, 0 }, nod = { -42, 0, 0, 0 } })
key("A", 12.8, { hip = { -.3, 1.75, -28.3 }, rot = { 540, 300, 0 }, chest = { -36, 0, 0 }, nod = { -20, 0, 0, .3 }, LH = { "c", -1.1, -.6, 1.0 } })
key("A", 12.94, { hip = { -.25, .98, -28.9 }, rot = { 537, 340, 0 }, chest = { -26, 0, 0 }, gun = { "c", .55, 0, .85, 10, 28, 0 }, LH = { "w", .95, .3, -28.0 }, nod = { 6, 0, 0, 1 } })
key("A", 13.06, { hip = { .1, .96, -29.3 }, rot = { 530, 338, 6 }, chest = { -22, 0, 4 }, gun = { "c", .6, .15, .9, 6, 14, 0 }, LH = { "w", 1.05, .3, -28.6 } })
key("A", 11.93, { LF = { "p", -.42, -1.6, .75, toe = -30 }, RF = { "p", .42, -1.55, .8, toe = -30 } })
key("A", 12.12, { LF = { "p", -.5, -1.3, 1.1, toe = -10 }, RF = { "p", .5, -1.1, 1.2, toe = -10 } })
key("A", 12.36, { LF = { "p", -.55, -1.25, 1.15, toe = -20 }, RF = { "p", .5, -1.45, .7, toe = -20 } })
key("A", 12.56, { LF = { "p", -.4, -.9, 1.1, toe = -30 }, RF = { "p", .45, -1.2, 1.05, toe = -30 } })
key("A", 12.72, { LF = { "p", -.4, -.95, 1.0, toe = -20 }, RF = { "p", .45, -1.05, .85, toe = -30 } })
for _, f in { { "LF", 12.88, .45, -28.1, 525 }, { "LF", 13.05, .6, -28.6, 520 }, { "RF", 12.9, -.85, -29.1, 555 }, { "RF", 13.06, -.75, -29.7, 560 } } do key("A", f[2], { [f[1]] = { "f", f[3], f[4], yaw = f[5], toe = if f[1] == "RF" then -30 else 0 } }) end

---------------------------------------------------------------- 13.1 - 14.2 straight out of the roll into a sideways dive, firing all the way
key("A", 13.17, { hip = { 1.1, 1.42, -29.2, air = true }, rot = { 522, 350, 28 }, chest = { -8, 0, 10 }, gun = AIM(0, 4), LH = { "c", -1.1, .2, 1.2 } })
key("A", 13.3, { LH = HOLD() })
key("A", 13.4, { rot = { 516, 356, 62 }, chest = { -2, 0, 10 } })
key("A", 13.68, { hip = { 6.7, 1.3, -28.6 }, rot = { 512, 358, 72 }, chest = { -4, 0, 2 }, gun = AIM(0, 4, .45) })
key("A", 13.95, { hip = { 8.3, 1.08, -28.4 }, rot = { 510, 358, 60 }, chest = { -14, 0, -10 } })
key("A", 14.2, { hip = { 8.75, .98, -28.35, stop = true }, rot = { 510, 362, 50 }, chest = { -18, 0, -16 }, gun = AIM(0, -12, .45) })
hit("A", 13.69, { chest = V(0, 0, 11), head = V(0, 0, 14), gun = V(.1, -.12, 0), tilt = V(-8, 0, 8) })
key("A", 13.12, { LF = { "f", .75, -28.7, yaw = 520, toe = -20 } })
key("A", 13.16, { RF = { "f", -.7, -29.75, yaw = 560, toe = -50 } })
key("A", 13.32, { LF = { "p", -.45, -1.35, .55, toe = -40 } })
key("A", 13.3, { RF = { "p", .5, -1.8, -.25, toe = -55 } })
key("A", 13.7, { LF = { "p", -.45, -1.5, .6, toe = -30 }, RF = { "p", .5, -1.65, -.4, toe = -50 } })
key("A", 14.15, { LF = { "p", -.45, -1.25, 1.1, toe = -20 }, RF = { "p", .4, -1.4, .75, toe = -30 } })

---------------------------------------------------------------- 14.2 - 15.2 breath. the sights slide off the man and onto the drum
local DRUM = { "w", -3.7, 1.7, -11 }
key("A", 14.45, { hip = { 8.75, .94, -28.35 }, rot = { 510, 378, 42 }, chest = { -22, 0, -18 }, gun = AIM(0, -14, .45), gaze = { "oh", 0, 0, 0 }, nod = { 0, 0, -10 } })
key("A", 14.62, { gaze = { "w", -3.7, 2, -11 }, gun = AIM(0, -14, .45) })
key("A", 14.8, { hip = { 8.75, .92, -28.35, stop = true }, rot = { 510, 382, 40 }, chest = { -24, 0, -20 }, gun = { "a", .45, .4, .82, 0, 0, -12, at = DRUM }, gaze = { "w", -3.7, 2, -11 }, nod = { 2, 0, -12 } })
key("A", 15.12, { gun = { "a", .45, .4, .82, 0, 0, -12, at = DRUM }, rot = { 510, 382, 40 }, chest = { -24, 0, -20 }, gaze = { "w", -3.7, 2, -11 } })

---------------------------------------------------------------- 15.2 - 18 the drums go. covers up, looks, gets to his feet
key("A", 15.3, { hip = { 8.85, .92, -28.5 }, rot = { 516, 382, 46 }, chest = { -40, 10, -4 }, gun = { "c", .5, -.1, .75, 20, 48, 0 }, nod = { -26, 14, 10, 0 } })
key("A", 15.12, { LH = HOLD() })
key("A", 15.32, { LH = { "c", -.1, 1.35, 1.0 } })
key("A", 15.65, { hip = { 8.95, .92, -28.6, stop = true }, rot = { 516, 384, 46 }, chest = { -44, 12, -4 }, nod = { -28, 14, 10, 0 }, LH = { "c", -.05, 1.4, 1.0 } })
key("A", 16.0, { rot = { 512, 366, 42 }, chest = { -26, 4, -10 }, nod = { 0, 0, -6, 1 }, gaze = { "oh", 0, 0, 0 }, LH = { "c", -.6, .5, 1.1 }, gun = { "c", .55, -.15, .8, 10, 30, 0 } })
key("A", 16.25, { hip = { 8.6, 1.02, -28.3 }, rot = { 508, 340, 36 }, chest = { -18, -4, -10 }, LH = { "w", 9.9, .3, -27.6 } })
key("A", 16.5, { hip = { 8.2, 1.18, -28.0 }, rot = { 510, 334, 8 }, chest = { -14, 4, 0 }, LH = { "w", 9.7, .5, -27.5 } })
key("A", 16.72, { LH = { "p", -.7, .05, .95 } }) -- pushes off his own knee
key("A", 16.95, { hip = { 7.9, 1.6, -27.6 }, rot = { 514, 340, 4 }, chest = { -12, -4, 0 }, LH = { "p", -.8, .1, .85 }, gun = { "c", .6, -.3, .75, -20, 24, 0 } })
key("A", 17.3, { hip = { 7.75, 1.86, -27.4 }, rot = { 516, 354, 0 }, chest = { -6, 0, 0 }, LH = HOLD(), gun = LOW() })
key("A", 17.8, { hip = { 7.7, 1.9, -27.35, stop = true }, rot = { 518, 358, 1 }, chest = { -4, -4, 0 }, gaze = { "oh", 0, 0, 0 }, nod = { -4, 0, 4 } })
key("A", 14.7, { LF = { "p", -.45, -1.0, 1.25, toe = -10 }, RF = { "p", .4, -1.25, 1.1, toe = -10 } })
key("A", 15.35, { LF = { "p", -.45, -.95, 1.2, toe = -20 }, RF = { "p", .45, -1.15, 1.0, toe = -30 } })
key("A", 15.95, { LF = { "p", -.45, -1.05, 1.2, toe = -20 }, RF = { "p", .4, -1.2, .85, toe = -40 } })
steps("A", "LF", { { 16.28, 18.2, 8.2, -26.85, 505 } })
key("A", 16.3, { RF = { "f", 8.35, -29.25, yaw = 512, toe = -62 } })
key("A", 16.72, { RF = { "f", 8.35, -29.25, yaw = 512, toe = -62 } })
steps("A", "RF", { { 17.02, 18.2, 7.05, -27.75, 530 } })

---------------------------------------------------------------- B, the lookout ----------------------------------------------------------------
-- waits behind his crates, leans out, commits
key("B", 0, { hip = { -9.4, 1.8, -28 }, rot = { 176, -3, 0 }, chest = { -6, 10, 0 }, gun = LOW(), gaze = { "w", -9, 2, -10 }, nod = { 0, 0, 0 }, LH = HOLD() })
key("B", 1.0, { hip = { -9.3, 1.76, -28 }, rot = { 170, -5, -3 }, chest = { -8, 4, -4 }, gaze = { "oh", 0, 0, 0 } })
key("B", 1.35, { hip = { -8.9, 1.68, -27.9 }, rot = { 160, -8, -6 }, chest = { -8, 0, 4 }, gun = { "c", .55, -.05, .85, -14, 22, 0 } })
key("B", 1.72, { hip = { -6.7, 1.62, -27.4 }, rot = { 156, -8, 3 }, chest = { -8, 6, 0 }, gun = AIM(4), LH = HOLD() })
key("B", 1.98, { hip = { -6.0, 1.58, -27.1, stop = true }, rot = { 157, -10, 0 }, chest = { -6, 6, 0 }, gun = AIM() })
key("B", 2.6, { hip = { -5.8, 1.62, -26.8 }, rot = { 158, -9, 0 }, chest = { -6, 6, 0 } })
key("B", 3.6, { hip = { -5.4, 1.66, -24.6 }, rot = { 156, -8, 0 }, chest = { -7, 8, 0 } })
key("B", 4.6, { hip = { -4.9, 1.6, -22.8 }, rot = { 158, -8, 0 }, chest = { -6, 6, 0 }, gun = AIM() })
-- answered from the slide: ducks off the line, comes back angrier
key("B", 4.86, { hip = { -4.1, 1.2, -22.7 }, rot = { 170, -24, 10 }, chest = { -26, 4, 6 }, gun = { "c", .5, .1, .75, 20, 34, 0 }, nod = { -20, 0, 10 } })
key("B", 5.15, { hip = { -3.4, 1.34, -22.3 }, rot = { 166, -16, 2 }, chest = { -14, 6, 0 }, nod = { 0, 0, 0 }, gun = { "c", .6, .25, .82, 2, 12, 0 } })
key("B", 5.5, { hip = { -3.0, 1.6, -21 }, rot = { 158, -9, 0 }, chest = { -7, 6, 0 }, gun = { "a", .62, .4, .82, 0, 0, 0, at = { "w", 0, 2.4, 1.4 } }, gaze = { "w", 0, 2.6, 2 } })
key("B", 6.4, { hip = { -1.9, 1.62, -17 }, rot = { 157, -8, 0 }, chest = { -7, 7, 0 } })
key("B", 7.2, { hip = { -1.1, 1.64, -13.9 }, rot = { 156, -8, 0 }, chest = { -6, 6, 0 }, gun = { "a", .62, .4, .82, 0, 0, 0, at = { "w", 0, 2.6, 1.4 } }, gaze = { "w", 0, 2.8, 2 } })
key("B", 7.62, { hip = { -.95, 1.62, -13.5 }, rot = { 162, -4, 0 }, chest = { 0, 4, 0 }, gaze = { "oh", 0, 0, 0 }, gun = AIM(0, 0) })
key("B", 7.84, { hip = { -.95, 1.5, -13.9 }, rot = { 164, 8, 0 }, chest = { 4, 2, 0 }, nod = { 4, 0, 0 } }) -- did not expect him from above
key("B", 8.3, { hip = { -.85, 1.56, -14.5 }, rot = { 160, -4, 0 }, chest = { -4, 4, 0 }, gun = AIM(0, 0), nod = { 0, 0, 0 } })
steps("B", "LF", { { -.2, 1.24, -8.85, -27.5, 172 } })
steps("B", "RF", { { -.2, 1.5, -9.95, -28.4, 150 } })
gait("B", 1.4, 1.9, { step = .25, first = "LF", width = .5 })
gait("B", 2.62, 4.55, { step = .39, first = "LF", width = .5 })
gait("B", 4.76, 7.3, { step = .37, first = "RF", width = .5 })
gait("B", 7.72, 8.2, { step = .24, first = "RF", width = .5 })
-- barrel slapped away, stock in the jaw: the head goes, the body has to follow, all the way round
key("B", 8.54, { gun = AIM(0, 0), LH = HOLD(), chest = { -4, 4, 0 } })
key("B", 8.62, { hip = { -.75, 1.6, -14.75 }, rot = { 172, 4, 4 }, chest = { 4, 26, 6 }, gun = { "c", .75, .45, .95, 34, 58, 10 }, LH = { "g", -.3, -.2, .8 } })
key("B", 8.8, { LH = { "c", -1.35, .55, .8 }, gun = { "c", .8, .4, .85, 40, 62, 10 } })
key("B", 8.94, { hip = { -.75, 1.7, -14.85 }, rot = { 170, 6, 2 }, chest = { 6, 24, 0 }, nod = { 0, 0, 0, 1 }, LH = { "c", -1.3, .35, .9 } })
key("B", 9.02, { rot = { 160, 8, -8 }, chest = { 8, 6, -8 }, nod = { 12, -46, -16, .1 } })
key("B", 9.2, { hip = { -.95, 1.55, -15.5 }, rot = { 88, -6, -10 }, chest = { -20, -10, -6 }, nod = { -14, -34, -8, 0 }, gun = { "c", .95, -.45, .6, -26, 12, 0 }, LH = { "c", -1.5, -.1, .55 } })
key("B", 9.38, { hip = { -1.05, 1.42, -16.2 }, rot = { -22, -14, -4 }, chest = { -26, 22, 0 }, nod = { -10, 0, 0, 0 }, gun = { "c", .75, -.1, .85, 4, 50, 0 }, LH = { "c", -.9, -.3, .9 } })
key("B", 9.52, { hip = { -.95, 1.52, -16.15 }, rot = { -118, -10, 0 }, chest = { -12, 30, 0 }, nod = { 0, -34, 0, .4 }, gun = { "c", .8, .35, 1.1, 2, 34, 60 }, LH = { "c", -1.4, .2, .5 } })
key("B", 9.66, { hip = { -.75, 1.62, -15.95 }, rot = { -186, -10, 0 }, chest = { -8, -8, 0 }, nod = { 0, 0, 0, 1 }, gun = { "c", 1.15, .5, 1.15, 0, -30, 80 }, LH = { "c", -1.6, .1, -.2 } })
key("B", 9.82, { hip = { -.6, 1.56, -15.85 }, rot = { -216, -12, 4 }, chest = { -12, -28, 4 }, gun = { "c", 1.35, .1, .7, -14, -70, 50 }, LH = { "c", -1.4, -.2, .5 } })
steps("B", "LF", { { 8.4, 8.98, -.25, -13.9, 168 }, { 9.14, 9.34, -1.75, -15.8, 20 }, { 9.5, 9.98, -.3, -15.3, -176 } })
steps("B", "RF", { { 8.66, 9.16, -1.35, -15.6, 130 }, { 9.32, 9.62, -1.35, -16.9, -100}, { 9.78, 9.98, -1.1, -15.0, -214 } })
-- folded over a shoulder and driven back, heels dragging, until he digs in
key("B", 9.98, { hip = { -.45, 1.62, -16.0 }, rot = { -196, -8, 0 }, chest = { -20, -10, 0 }, gun = { "c", 1.2, .2, .7, -8, -30, 20 } })
key("B", 10.08, { hip = { -.4, 1.82, -16.5 }, rot = { -186, -14, 0 }, chest = { -56, 0, 0 }, nod = { -10, 0, 0, 0 }, gun = { "c", 1.15, .5, 1.0, -6, 10, 0 }, LH = { "c", -1.2, .6, 1.2 } })
key("B", 10.32, { hip = { -.35, 1.7, -18.7 }, rot = { -182, -10, 0 }, chest = { -44, 0, 0 }, nod = { -4, 0, 0, .3 }, LH = { "oc", -.8, .2, -.75 } })
key("B", 10.5, { hip = { -.3, 1.5, -18.95 }, rot = { -180, -20, 0 }, chest = { -20, 4, 0 }, nod = { 0, 0, 0, .8 }, gun = { "c", 1.1, -.4, .5, 0, -50, 0 }, LH = { "c", -.7, .1, 1.35 } })
key("B", 10.66, { LH = { "G", 0, .4, 1.6 } })
key("B", 11.58, { LH = { "G", 0, .4, 1.6 } })
hit("B", 10.0, { head = V(-22, 0, 0) })
key("B", 10.1, { LF = { "p", -.4, -1.7, .75, toe = 10 }, RF = { "p", .4, -1.65, .9, toe = 10 } })
key("B", 10.28, { LF = { "p", -.4, -1.6, 1.0, toe = 20 }, RF = { "p", .45, -1.6, .85, toe = 20 } })
steps("B", "LF", { { 10.42, 10.76, .35, -18.6, -190 } })
steps("B", "RF", { { 10.36, 10.86, -.95, -19.5, -200 } })
shuffle("B", "LF", -.6, { { 10.9, 11.1, 50, 1.15 }, { 11.22, 11.4, 120, 1.15 }, { 11.54, 12.22, 178, 1.15 } })
shuffle("B", "RF", .6, { { 11.0, 11.2, 72, 1.8 }, { 11.34, 11.58, 150, 1.75 } })
-- rips the grip down and puts a boot in his stomach
key("B", 11.72, { hip = { -.35, 1.84, -15.9 }, rot = { 0, 14, 4 }, chest = { -20, 16, 0 }, LH = { "G", 0, .3, 1.6 }, RF = { "p", .4, -.7, 1.15, toe = 0 }, gun = { "c", 1.3, -.3, .1, 10, -80, 0 }, nod = { 0, 0, 0, 1 } })
key("B", 11.84, { hip = { -.3, 1.92, -16.2 }, rot = { 14, 34, 8 }, chest = { -18, 10, 0 }, gun = { "c", 1.4, .1, -.1, 20, -110, 0 }, RF = { "oc", 0, -.95, .75, toe = 50 }, LH = { "c", -1.4, .2, .3 }, snap = true })
key("B", 11.93, { hip = { -.3, 1.92, -16.35 }, rot = { 16, 34, 8 }, chest = { -18, 10, 0 }, RF = { "p", .35, -1.0, 1.42, toe = 50 }, LH = { "c", -1.5, .1, .1 } })
key("B", 12.08, { RF = { "p", .4, -1.25, 1.25, toe = 0 }, hip = { -.25, 1.8, -16.9 }, rot = { 6, 2, 2 }, chest = { -16, 0, 0 } })
steps("B", "RF", { { 12.24, 12.56, .35, -18.2, -10 }, { 12.76, 13.42, .2, -15.7, -40 } })
steps("B", "LF", { { 12.4, 13.52, -.95, -17.4, 4 } })
key("B", 12.3, { hip = { -.2, 1.48, -17.3 }, rot = { -4, -16, -3 }, chest = { -14, -4, 0 }, gun = { "c", .8, -.2, .7, -20, 0, 0 }, LH = { "c", -1.2, -.2, .8 } })
key("B", 12.52, { hip = { -.25, 1.62, -16.7 }, rot = { -18, -8, 0 }, chest = { -8, 4, 0 }, gun = { "c", .62, .15, .85, -6, 14, 0 }, LH = HOLD() })
key("B", 12.68, { hip = { -.3, 1.62, -16.6 }, rot = { -22, -9, 0 }, chest = { -6, 6, 0 }, gun = AIM() })
key("B", 13.28, { hip = { -.3, 1.62, -16.5 }, rot = { -26, -8, 0 }, chest = { -6, 4, 0 }, gun = AIM(), LH = HOLD() })
-- hit high, then low: he backs into the drums and catches himself on one
key("B", 13.42, { hip = { -.35, 1.6, -16.1 }, rot = { -4, 6, 4 }, chest = { 6, 34, 8 }, gun = { "c", .9, .2, .85, 10, 20, 0 }, LH = { "c", -1.5, .35, .2 }, nod = { 12, 14, 8, .2 } })
key("B", 13.64, { hip = { -.55, 1.34, -14.9 }, rot = { 4, -8, 10 }, chest = { -26, 20, 4 }, gun = { "c", 1.05, -.45, .5, -34, -4, 0 }, LH = { "c", -1.0, -.6, .7 }, nod = { -14, 0, 0, .2 } })
key("B", 13.9, { hip = { -.95, 1.46, -13.4 }, rot = { -6, -10, 10 }, chest = { -22, 8, 8 }, LH = { "c", -1.7, .1, .1 }, nod = { -16, 6, 0, .3 } })
key("B", 14.14, { hip = { -1.35, 1.28, -12.5 }, rot = { -16, -10, 14 }, chest = { -26, 2, 6 }, LH = { "w", -3.0, 3.2, -11.7 }, gun = { "c", 1.05, -.5, .55, -30, 0, 0 } })
key("B", 14.42, { hip = { -1.3, 1.36, -12.55, stop = true }, rot = { -22, -10, 10 }, chest = { -26, 0, 4 }, nod = { -22, 4, 6, .3 }, gun = { "c", 1.0, -.5, .55, -28, 0, 0 } })
key("B", 14.72, { rot = { -30, -8, 8 }, chest = { -12, -2, 2 }, nod = { 0, 0, 5, 1 }, gun = { "c", .95, -.1, .8, -10, 0, 0 } })
key("B", 15.14, { hip = { -1.25, 1.46, -12.6 }, rot = { -34, -6, 6 }, chest = { -6, -6, 0 }, gun = { "a", .85, .35, 1.15, -3, 0, 12 }, LH = { "w", -3.0, 3.2, -11.7 }, nod = { 0, 0, 5, 1 } })
hit("B", 13.38, { chest = V(6, 16, 0), head = V(8, 10, 0), gun = V(0, .15, .2) })
hit("B", 13.58, { chest = V(-14, -6, 0), head = V(-12, 0, 0) })
hit("B", 14.13, { chest = V(-8, 0, 6), head = V(-10, 0, 6) })
steps("B", "RF", { { 13.56, 13.78, .3, -14.0, -20 }, { 13.94, 15.18, -.35, -11.9, -44 } })
steps("B", "LF", { { 13.68, 13.96, -1.55, -14.3, 14 }, { 14.1, 15.2, -1.9, -13.4, 0 } })
-- the blast takes him from behind
key("B", 15.18, { hip = { -1.2, 1.5, -12.65 }, rot = { -34, -6, 6 }, chest = { -4, -4, 0 } })
key("B", 15.3, { hip = { -.1, 2.7, -13.9, air = false }, rot = { -30, -26, 0 }, chest = { 24, 0, 0 }, nod = { 24, 0, 0, 0 }, gun = { "c", 1.3, .3, .3, 10, -30, 0 }, LH = { "c", -1.6, .4, -.3 }, LF = { "p", -.55, -1.5, -.75, toe = -50 }, RF = { "p", .5, -1.35, -1.0, toe = -50 } })
key("B", 15.55, { hip = { 2.0, 4.7, -16.0 }, rot = { -20, -112, 14 }, chest = { 10, 10, 0 }, nod = { 10, 0, 0, 0 }, gun = { "c", 1.2, .7, .7, 30, -10, 0 }, LH = { "c", -1.45, .75, .5 }, LF = { "p", -.6, -1.55, -.2, toe = -40 }, RF = { "p", .55, -1.2, .5, toe = -40 } })
key("B", 15.74, { hip = { 3.7, 3.0, -17.7 }, rot = { -12, -196, 10 }, chest = { -30, 8, 0 }, nod = { -30, 0, 0, 0 } })
key("B", 15.86, { hip = { 4.6, .8, -18.7 }, rot = { -6, -262, 6 }, chest = { -26, 6, 0 }, nod = { -30, 0, 0, 0 }, gun = { "c", 1.35, .2, .6, 20, 0, 0 }, LH = { "c", -1.7, .1, .5 }, LF = { "p", -.6, -1.4, .9, toe = -30 }, RF = { "p", .6, -1.1, 1.1, toe = -30 } })
key("B", 15.98, { hip = { 5.3, 1.02, -19.4 }, rot = { 2, -274, 10 }, chest = { -10, 4, 0 }, LF = { "p", -.6, -1.65, .5, toe = -30 }, RF = { "p", .6, -1.4, .7, toe = -30 } })
key("B", 16.16, { hip = { 6.0, .52, -20.1 }, rot = { 8, -271, 4 }, chest = { -2, 4, 0 }, gun = { "c", 1.4, -.1, .5, 40, 10, 0 }, LH = { "c", -1.9, .1, .6, pole = V(0, -1, -.8) }, nod = { -14, 14, 0, 0 }, LF = { "p", -.7, -1.7, .1, toe = -30 }, RF = { "p", .55, -1.35, .75, toe = -30 } })
key("B", 16.5, { hip = { 6.4, .62, -20.5, stop = true }, rot = { 10, -270, 2 }, chest = { 0, 2, 0 }, gun = { "c", 1.55, 0, .75, 60, 0, 0 }, LH = { "c", -1.95, .1, .45, pole = V(0, -1, -.8) }, nod = { -14, 26, 0, 0 }, LF = { "p", -.75, -1.75, -.15, toe = -40 }, RF = { "p", .55, -1.5, .4, toe = -40 } })
hit("B", 15.87, { chest = V(-14, 0, 0), head = V(-18, 0, 0), gun = V(0, .2, .2) })

---------------------------------------------------------------- shots. kind tells the Director where the round goes
local cues = {}
local function burst(hero, t, count, gap, kind)
	for i = 1, count do
		local at = t + (i - 1) * gap
		table.insert(cues, { hero = hero, time = at, kind = kind, index = i })
		local s = if i % 2 == 0 then 1 else -1
		local k = if kind == "fuel" then 1.7 else 1
		hit(if hero then "A" else "B", at, { gun = V(0, .02, .1 * k), tilt = V(1.5 * k, .4 * s, -.6 * s), chest = V(1.1 * k, -.6, 0), head = V(-.7, 0, .5 * s) })
	end
end
burst(false, 2.02, 4, .1, "chase")
burst(false, 2.78, 6, .11, "chase")
burst(false, 3.62, 7, .11, "chase")
burst(true, 4.68, 5, .1, "reply")
burst(false, 5.72, 4, .11, "crate")
burst(false, 6.46, 5, .11, "crate")
burst(false, 7.76, 5, .1, "chase")
burst(false, 8.44, 6, .08, "wild")
burst(true, 11.04, 4, .07, "wild")
burst(false, 12.74, 6, .09, "chase")
burst(true, 13.2, 6, .09, "body")
burst(false, 13.4, 2, .1, "wild")
burst(true, 14.96, 1, 0, "fuel")
M.cues = cues
M.BOOM = 15.2
M.MAG = { out = 5.98, drop = 6.1, fresh = 6.24, home = 6.47 }
M.DRUMS = { V(-3.7, 0, -11), V(-6.1, 0, -10.6), V(-4.9, 0, -8.5) }
M.CRATES = { { 0, 0, 1.4, 0, .7 }, { -2.85, 0, 1.4, 4, .7 }, { 2.85, 0, 1.4, -3, .7 }, { -11.4, 0, -24.4, 0, 1 }, { -15.6, 0, -24.4, 6, 1 }, { -13.2, 4, -24.4, 14, 1 } }

---------------------------------------------------------------- film time. {from, to, speed}: action seconds and how fast they play
local START = .3
local RAMPS = { { 7.62, 7.84, .5 }, { 8.92, 9.0, .35 }, { 9.54, 9.7, .55 }, { 11.84, 11.92, .4 }, { 13.2, 13.56, .52 }, { 15.0, 15.18, .34 }, { 15.26, 15.56, .7 } }
local film = { [0] = START }
do
	local a, step = START, 1 / 240
	for i = 1, M.END * 240 do
		local speed = 1
		for _, r in RAMPS do
			local w = math.clamp((a - r[1] + .06) / .06, 0, 1) * math.clamp((r[2] + .1 - a) / .1, 0, 1)
			speed = math.min(speed, 1 + (r[3] - 1) * w * w * (3 - 2 * w))
		end
		a += step * speed
		film[i] = a
	end
end
function M.clock(t)
	local f = math.clamp(t * 240, 0, #film - .001)
	local i = math.floor(f)
	return math.min(film[i] + (film[i + 1] - film[i]) * (f - i), M.LENGTH - .02)
end
function M.filmTime(a) -- the other way round
	local lo, hi = 0, #film
	while hi - lo > 1 do
		local m = (lo + hi) // 2
		if film[m] <= a then lo = m else hi = m end
	end
	return lo / 240
end

---------------------------------------------------------------- playback
function M.steady(who, t) -- where a fighter is without the bounce of the steps, for the camera
	local p = V()
	for i = -4, 4 do p += E.pose(who, math.max(0, t + i * .035)).Position end
	return p / 9
end
E.effort.A = function(t) return if t < 2 then .1 elseif t < 5.7 then .5 else 1 end
E.effort.B = function(t) return if t < 2 then .2 elseif t < 9 then .4 elseif t < 15.2 then 1 else .15 end
E.bake(M.LENGTH)
local function root(who) return function(t) return E.pose(who, t).Position end end
M.lead, M.sentry = root("A"), root("B")
function M.performer(m, gun, hero, origin)
	local who = if hero then "A" else "B"
	local joints = {}
	for _, j in m:GetDescendants() do
		if j:IsA("AnimationConstraint") and j.Attachment1 then
			j.IsKinematic = true
			joints[j.Attachment1.Parent.Name] = j
		end
	end
	local held, link
	if hero then
		held = gun.Mag:Clone()
		held:ClearAllChildren()
		held.Name, held.Transparency, held.Parent = "HandMagazine", 1, gun
		link = Instance.new("Weld")
		link.Part0, link.Part1, link.C0, link.Parent = m.LeftHand, held, CF(.1, -.45, -.1) * CFrame.Angles(rad(100), 0, 0), held
	end
	return function(t)
		local base, pose = E.pose(who, t)
		m.HumanoidRootPart.CFrame = base + origin
		for part, j in joints do j.Transform = pose[part] or CFrame.identity end
		if hero then
			local g = M.MAG
			gun.Mag.LocalTransparencyModifier = if t > g.out and t < g.home then 1 else 0
			held.Transparency = if (t > g.out and t < g.drop) or (t > g.fresh and t < g.home) then 0 else 1
		end
	end
end
M.engine = E
return M
