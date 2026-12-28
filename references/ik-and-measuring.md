# Arms that reach, wrists that flip, things that clip

## Contents
Two-bone solve, wrist flips, what to measure and the limits, clipping tests, searching for a pose, checking before showing.

## Two-bone solve

`solveArm(chest, side, target, pole)` in `2_clips.luau`, `limb()` in the trailer engine, `BugTools` for enemies: shoulder, target, two bone lengths, and a **pole** that says where the elbow points. It returns upper and lower part; the hand's turn is its own step.

- Solve to the **wrist**, not to the fist. The fist hangs off the forearm, so solve, look where the grip landed, move the target by the miss, solve again: 5 to 8 rounds bring it under 0.03 studs. [code]
- The left hand on a gun: take the gun's place in the world, go to the spot on the fore-end, solve the left arm to it. It then follows every sway without extra keys.
- Clamp the distance: shoulder to grip at most 1.60 to 1.66 studs on a block R15, never under 1.0. Outside that the elbow snaps straight or folds through itself.
- A pole nearly in line with the arm makes the elbow jump from one side to the other. Give each clip its own pole, well off the line of the arm.
- Knees: pole from the **planted foot's** direction, not from the hips.
- `IKControl` exists and is fine for a hand on a door at run time. It was not used for clips here: a baked solve is the same on every device and can be measured. [untested here]

## Wrist and elbow flips

A joint that turns up to 180 degrees between two frames is the most common hidden fault. In a still it cannot be seen.

| Cause | Answer |
|---|---|
| Arm folded too tight | move the hand further from the shoulder |
| Target out of reach | bring the chest to it |
| Pole crosses the arm | another pole, or two keys for the pole |
| Path goes over the head | round the side |
| Blade turns more than 180 degrees between keys | one more key in the middle |
| Forearm and hand both want the turn | **roll the forearm first, then bend the wrist** with what is left |

When nothing else helps: solve both end poses and `Lerp` the joints directly between them for those frames, instead of solving in between. Or let a small random search find a target path with the lowest peak.

## What to measure, and the limits [measured on this rig]

| What | Good |
|---|---|
| Lowest point of any part | 0 to -0.1 studs; lying: elbows touch, nothing under -0.15 |
| Fastest joint per 1/30 s | aim for under about 60 degrees. A short blow or a hand snatching a bolt goes higher: approved reloads reach 97. The fight checker reports a flip from 135 |
| Grip miss, both hands | under 0.03 studs |
| Wrist bend | under 60 degrees, 72 at most in a blow |
| Reach shoulder to grip | 1.0 to 1.66 studs |
| Planted foot slip | under 0.05 studs per frame |
| Leg stretch | hip to ankle under the sum of the bones |
| Weapon tip | above ground at all times unless it drags |
| Stock inside chest or hip | under 0.08 to 0.10 studs |
| Loop seam | near 0 for all joints |

`scripts/check_gait.luau` does walks and runs. `2_clips.luau` prints its own table while it bakes. The fight checker is described in `fights.md`.

## Does it clip

- Bounding boxes lie. A rifle's box is mostly air. Test **part in part**: points on one part, moved into the other part's space, depth = the smallest distance to a side.
- For the real shape of a gun: a grid of rays from both sides (every 0.1 studs) gives a cloud of surface points; each point is then tested against the boxes of the body for every frame. `wall_hold_check.luau` does it for every long gun, all frames. This also works for meshes whose data may not be read.
- Limbs of the same body overlap a little at every joint. Leave neighbours out, or every pose fails.
- A judge outside the game has to apply the `Handle` pose too, or the rifle seems to follow the hand that works the bolt.
- A stock must never come out of the back. That was a real complaint, from a shouldered shotgun.
- Look from behind and from above too. The front picture hides most of it.

## Searching for a pose

For holds with many conditions (wall holds, lying across) a search beats a person: start from a pose that is roughly right, change about a third of the numbers a little at random, keep the change when the cost is lower (early on sometimes also when it is higher, so that it gets out of a dead end), and make the steps smaller. Five starts of 1,100 to 1,500 tries each gave the lying holds. [code] The cost adds up: how far a hand misses its grip (weight 45), parts inside each other (12 to 24 per stud over a small allowance), reach to the front, anything under the ground, a wrist bent over 35 degrees, elbows that hang in the air, a gun too high in front of the face, joints that react wildly to a small sway, and a small pull back to the tidy pose. The working files are in `examples/shooter/animation/pose_search/`. Write the winning numbers into the clip source as a table, and then **look at it**: a search finds poses that are legal and ugly.

## Before you show it

1. Numbers from the table above, over all frames.
2. Pictures from the front, the side, behind and the player's camera.
3. The same on the avatar with its own size, after approval. A body of another height puts hands beside the grip; the game scales by the real rig.
