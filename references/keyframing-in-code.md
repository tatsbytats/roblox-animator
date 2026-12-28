# Clips written in Luau

Sources to read beside this: `assets/locomotion_clips.luau` (small and complete) and `examples/shooter/animation/2_clips.luau` (the grown kit with every gun and melee weapon).

## The chain

numbers at key times -> smooth curves -> a pose per frame (angles for the body, IK for feet and hands) -> `KeyframeSequence` at 30 keys a second -> measurements printed -> saved on the floor figure and in `ReplicatedStorage.MovementClips`.

## Curves [code]

- `curve(keys, period)` is a Hermite spline through `{time, value}`. Its tangent is the harmonic mean of the two slopes and 0 where the direction changes. That gives slow in and slow out at every extreme and never overshoots a key. With `period` it loops.
- `path(keys)` does the same for a `Vector3`, `channels(keys)` for a table of named curves.
- For a pose that must be **passed through** at speed (a hand on its way, not stopping), flat tangents make it stutter. Cinematic tracks therefore have matched speeds at each key and explicit flags for a stop, a snap and being in the air.
- `lerpPose(a, b, k)` with `ease(k) = k*k*(3-2k)` mixes two finished poses joint by joint. It is the safest way home from a difficult pose.

## The body

`pose(b)` takes hip offset, `pelvis`, `chest`, `head` angles, arm angles and two feet (`x, f, y, pitch, yaw`), and solves the legs. Feet are targets, never angles, so a planted foot cannot slide by accident.

- `planted(f, pitch)` rolls the sole heel, flat, toe over a point that stays on the ground.
- `solveLeg` takes the knee's plane from the **foot's yaw**. From the hips it flips in a deep lean, because the hips then point at the floor.
- A leg that leaves the ground and comes back (`Lk`, `Rk` from 0 = foot target to 1 = free leg from angles) is blended on the solved joints. Solve the target leg from a copy of the pose at the hip height you want. If the result feeds back into its own hip height, one frame spikes.
- `lowest(p)` runs forward kinematics over all parts and gives the lowest point. Tumbling clips (slide, dive, landing) lift the whole body by it, always **up** when something is under the floor, and only sink when asked to (`fit`).

`gait{}` builds a walk or run from one table (see `locomotion.md`), `action(a)` a one-shot with a travel curve, `moveBody` the four-direction walk with a gun, `pronePose` the lying body.

## Hands on a weapon

- `gunPose(b, gun, reachFor)`: say where the **gun** is (from the hips or from the chest), both arms are solved to it. `reachFor(gun)` says where the left hand goes if not on the magazine.
- `solveArm(chest, side, wrist, pole)`: bends the elbow for the distance, points the arm, swings the elbow toward `pole`. A pole nearly in line with the arm flips the elbow; then use a pole with its own three numbers.
- The palm sits 0.28 below the wrist along the hand. Solve the wrist from the palm in a few rounds.
- `bladePose(b, at, dir, left)`: fist at a place seen from the chest, blade along a direction. `knifePose` for a reverse grip, with a straight wrist.
- `heftPose(b, at, dir, edge, hold, give)` for the heavier weapons: `at` the right fist, `dir` where the weapon points, `edge` where the cutting side faces, `hold` how far down the handle the left hand is (negative = up the shaft), `give` how far the wrist may bend (72 degrees normally, a flat backhand cut needed 125).
- `strike(w, row)` builds a swing or a draw from `{ name, T, back, cut, keys, G, D, hit, options }`. Options: `free` (left hand not on the weapon), `hold`, `grab` (left hand comes on along a curve), `twirl`, `keep` (the arm goes home by joint mixing, not by solving again).
- `edges(D, hit, last)` keeps the edge facing the way the weapon travels.

## Baking

- 30 keys a second, so one key is one frame of the Clip Editor. Slow breathing loops can use 10. Fights add an in-between where a straight blend would cut through something.
- `PoseEasingStyle.Linear`: the curve is already in the keys.
- `HumanoidRootPart` pose has `Weight = 0`.
- Legs-only and arms-only clips give the other half `Weight = 0`, or leave it out. A static 0 degree track in the other half would override the clip below.
- The last key of a loop equals the first.
- `Loop` and `Priority` are saved in the clip.
- Names for key poses help the user in the editor. Markers: `Footstep`, `Cut`, `MagOut`, `MagIn`, `Bolt`, `Shell`, `Pump`, `Open`, `Hulls`, `Shut`, `Release`, `SlideStart`, `SlideEnd`, `Launch`, `HandsDown`, `FeetDown`.

Attributes the scripts read:

| Attribute | Meaning |
|---|---|
| `MovementStudy` | made by the script, may be replaced |
| `Fingerprint` | hash of the poses. If it no longer fits, the user edited the clip by hand: keep it |
| `AuthoredSpeed` | studs a second the cycle was made for |
| `Travel`, `TravelDistance` | how the body should move while the clip plays, and how far |
| `AssetId` | the uploaded id |
| `SpinAxis`, `SpinTime` | a weapon that turns all the time |
| `Light` | only ids, marks and weapon turns are left in this copy (`performance.md`) |

`GetKeyframes()` is not sorted by time. Sort before you use it. [measured]

## Rebuilding without breaking things

- Switches at the top: `ONLY = { Name = true }` builds only that clip, `FLOOR_ONLY` renews only the copies on the figures, `EVEN_OPEN` also replaces one the Clip Editor has open.
- Build the floor figures first, then bake. Bake in batches of 45 clips at most, or the call times out.
- A changed clip keeps its old `AssetId`, so the game goes on playing the old upload. Take the id away and upload it again. Put the ids of unchanged clips back after a rebuild.
- A light copy looks "edited by hand" to the baker and is left alone. Put the full copy back first.
- Bake skips a rig whose clip is playing or open in the Clip Editor.
- Luau allows 200 local variables in a function. A long file ends with "Out of local registers" or "Failed to parse command code". Wrap sections in `;(function() ... end)()` or in a table.
- A very large file is sent as base64 text in pieces and loaded with `loadstring`.
- `math.sin(x) ^ 0.9` of a value just below 0 is NaN and the whole figure disappears. Clamp with `math.max(0, ...)`.
- `cond and nil or y` always gives `y`. Use `if ... then ... else`.

## Searching for numbers

When a hold has many limits at once (both hands reach, nothing in the body, little sticks out in front), write the limits as a cost and let a script try thousands of random sets, then refine around the best. That is how the wall holds and several draws got their numbers. Look at the winner: a cost function finds holes in itself.

## The Clip Editor

`ServerStorage.RBX_ANIMSAVES` holds one `ObjectValue` per rig: its `Value` is the rig, its children are the clips. The rig holds an `ObjectValue` `AnimSaves` pointing back. Scripts set this up, so the user can select a figure and choose Load.

- **"Automatic Save" can hold an old clip that covers the new one.** After each change check it, and delete it only after keeping the user's edit as `<Clip>_YourEdit` in a backup folder.
- The editor goes on showing the old clip until it is closed and opened again. Tell the user.
- Rigs with the same name take each other's slot. Give every figure its own name, and link again after removing a copied scene.
- Delete slots whose rig is gone.
- The editor moves only what is in the clip. Gun parts moved by a script, and the legs under an arms-only clip, have to be added to the copy that is saved on the figure (`gunPoses` in the kit), never to the game's clip.
- The editor's window cannot be clicked or read from a script in the background.
- A rig out of place with a paused track whose id starts with `active://` is the editor's preview, not damage. Ask the user to close it. Never stop that track.
