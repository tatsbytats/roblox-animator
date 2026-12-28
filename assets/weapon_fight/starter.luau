---- SETTINGS
local SCENE, CLIP = "@NAME@Scene", "@NAME@"     -- Workspace.<SCENE>, ReplicatedStorage.<SCENE>Clips. A new name for every new fight
local NAME = { A = "Swordsman", B = "Mage" }
local HOME = { A = -9, B = 9 }                  -- where each rig's root stands on the fight line. 26 each side for a final battle
local T = 5                                     -- length in seconds
local CENTER = CFrame.new(-10, 0, -260) * CFrame.Angles(0, -math.pi / 2, 0) -- stage origin on the floor; +s runs to world +X. Pick a free spot
local TEMPLATE = nil                            -- R15 rig to clone; nil = AnimationLineup.Rig_Idle, else the first R15 rig in Workspace
local LOOK = { A = Color3.fromRGB(166, 163, 158), B = Color3.fromRGB(150, 210, 255) } -- hero gray, enemy light blue
-- weapon models stand in Workspace or ReplicatedStorage, pivot at the right hand, blade or shaft along +Y, cutting edge along -X. nil = bare hands
--   part = its name in hits, tip = studs from the hand to the point, edge = how far the edge sticks out (nil = no edge), at + size = box for the checker
local WEAPON = {
	A = { model = "Hornetsong", part = "Blade", tip = 4.7, edge = 0.1, at = CFrame.new(0.2, 2.64, 0), size = Vector3.new(0.5, 4.1, 0.14) },
	B = { model = "Tidemoon", part = "Staff", tip = 3.33, at = CFrame.new(0, 0.45, 0), size = Vector3.new(0.3, 6.2, 0.3) },
}

---- MOVES
-- P(who, t, ease, {s, y, x}, {pitch, yaw, roll}, arms, legs, extra); look(who, t) faces the other fighter; cut / strike(t, part) = a hit to measure
local THROUGH = { "oC", 0.3, 0.1, -0.3, 1, 0, 0 }  -- blade straight at the other's chest, edge toward A's right (cutL). Edge -1 for cutR
-- threat
P("A", 0, nil, { -9, -0.4 }, { -8, 16 }, "guard", "R") look("A", 0)
P("B", 0, nil, { 9, -0.3 }, { -4, 14 }, "ready", "L") look("B", 0)
-- coil, then in
P("A", 0.50, "s", { -9.5, -1.05 }, { -34, 34 }, "windR", "R", { head = { 1, 14 } })
P("A", 0.63, "l", { -9.6, -1.1 }, { -36, 36 }, "windR", "R", { head = { 1, 14 } })
P("A", 0.77, "i", { -5.0, -0.5 }, { -52, 10 }, "windR", "leap", { head = { 1, 20 } })
P("A", 0.90, "l", { 0.6, -0.5 }, { -34, 26 }, "windR", "run1", { head = { 1, 14 } })
P("B", 0.83, "s", { 8.6, -0.5 }, { -6, 10 }, "ready", "L")
-- 1.00 steel on the shaft, both held
P("A", 1.00, "i", { 2.6, -0.7 }, { -18, 20 }, "cutR", "R", { BL = { "oC", 0.1, 0.35, 0, -1, 0, 0.15 } })
P("B", 1.00, "l", { 8.1, -0.5 }, { -4, 6 }, "block", "L")
cut(1.00, "Staff")
P("A", 1.13, "l", { 2.8, -0.75 }, { -20, 16 }, "cutR", "R", { BL = { "oC", 0.1, 0.35, 0, -1, 0, 0.15 } })
P("B", 1.13, "l", { 8.3, -0.6 }, { 0, 6 }, "block", "L")
-- 1.43 the answer goes over his head
P("B", 1.27, "o", { 8.4, -0.4 }, { 4, 40 }, "swing", "L")
P("B", 1.43, "i", { 7.6, -0.5 }, { -14, -26 }, "hit", "R")
P("B", 1.57, "o", { 7.6, -0.4 }, { -8, -44 }, "hit", "R", { BL = S(-0.8, 0.3, 0.5) })
P("A", 1.27, "o", { 2.0, -0.8 }, { -14, 34 }, "windL", "L")
local COCK = { RH = { "c", 1.35, -0.1, 0.4 }, LH = { "c", -0.9, -0.1, 0.9 }, BL = { "w", 0.93, 0.05, -0.35, 0.3, 0.35, 0.88 } }
P("A", 1.43, "o", { 2.4, -1.25, 0.8 }, { -44, 26 }, COCK, "L", { head = { 1, 24 } })
P("A", 1.60, "s", { 2.6, -1.25, 0.4 }, { -40, 32 }, COCK, "L", { head = { 1, 20 } })
-- 1.70 rising cut, off the floor
P("A", 1.70, "i", { 2.7, -0.4 }, { -14, -10 }, "rise", "R", { BL = { "oC", 0, -0.2, 0, -0.85, 0.5, 0 } })
P("B", 1.70, "l", { 7.6, -0.4 }, { -6, 0 }, "hurt", "L")
cut(1.70)
P("A", 1.77, "o", { 2.9, 0 }, { 6, -22 }, "high", "R", { BL = { "w", -0.45, 0.88, 0.1, -0.88, -0.45, 0 } })
P("B", 1.80, "o", { 8.3, 1.5 }, { 30, 0 }, "hurt", "limp", { chest = { 26 }, head = { 0, 40 } })
P("B", 2.10, "s", { 8.9, 1.9 }, { 34, 0 }, "hurt", "limp", { chest = { 20 }, head = { 0, 30 } })
-- 2.10 the whole body winds up, 2.33 finisher, held for four frames
P("A", 2.10, "s", { 3.6, -0.9 }, { -26, 44 }, "windL", "L", { head = { 1, 16 } })
P("A", 2.20, "l", { 3.7, -0.95 }, { -28, 46 }, "windL", "L", { head = { 1, 16 } })
P("A", 2.33, "i", { 5.0, 0.7 }, { -24, -14 }, "cutL", "split", { BL = THROUGH })
P("B", 2.33, "l", { 9.1, 1.6 }, { 26, 0 }, "hurt", "limp", { head = { 0, 20 } })
cut(2.33)
P("A", 2.47, "l", { 5.2, 0.6 }, { -26, -18 }, "cutL", "split", { BL = THROUGH })
P("B", 2.47, "l", { 9.3, 1.6 }, { 20, 0 }, "hurt", "limp", { chest = { -10 }, head = { 0, 10 } })
-- gone: folds round the cut, hits the floor, bounces, lies still
P("A", 2.57, "o", { 5.6, -0.7 }, { -26, -50 }, "endL", "R")
P("B", 2.57, "o", { 13, 2.2 }, { -40, 0, 8 }, { RH = { "c", 1.1, 0.4, 1.4 }, LH = { "c", -1.0, 0.3, 1.5 }, BL = S(0.4, 0.5, 0.75) }, { LF = { "p", -0.5, -1.3, 1.4 }, RF = { "p", 0.5, -1.1, 1.5 } }, { chest = { -40 }, head = { 0, -20 } })
P("B", 2.83, "i", { 20, -1.4 }, { 86, 0 }, FLAT, { LF = { "p", -0.6, -1.4, 1.1 }, RF = { "p", 0.6, -1.3, 1.2 } }, { chest = { 0 }, head = { 0 }, BL = { "c", 1, 0.1, 0, 0, 0, 1 } })
P("B", 2.97, "o", { 21.4, -0.5 }, { 94, 0 }, FLAT, "flat", { chest = { 10 }, head = { 0, 10 }, BL = { "c", 1, 0.1, 0, 0, 0, 1 } })
P("B", 3.13, "i", { 22.4, -1.45 }, { 89, 0 }, FLAT, "flat", { chest = { 0 }, head = { 0 }, BL = { "c", 1, 0.1, 0, 0, 0, 1 } })
P("B", 5.00, "s", { 22.6, -1.45 }, { 89, 0 }, FLAT, "flat", { chest = { 0 }, head = { 0 }, BL = { "c", 1, 0.1, 0, 0, 0, 1 } })
-- stillness afterwards shows who won
P("A", 3.20, "s", { 5.8, -0.9 }, { -26, -46 }, "endL", "R")
P("A", 4.10, "s", { 5.8, -0.1 }, { 2, 10 }, "trail", "N", { head = { 0.6, 0 } })
P("A", 5.00, "s", { 5.8, -0.05 }, { 3, 12 }, "trail", "N", { head = { 0.6, 0 } })

MARKS = { { 1.00, "Block", "Clash" }, { 1.70, "Hit", "Rise" }, { 2.33, "Finisher", "" }, { 2.83, "Slam", "" } }
