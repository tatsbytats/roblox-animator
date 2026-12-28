# Walk, run, crouch, idle, jump, land, slide, dive

## Contents
The gait table, target numbers, runs, walks, directions and crouch, idle, air, slide and dive, fixes by complaint.

Signs and lengths are in `rig-and-joints.md`.

## The gait table

`gait{}` in `assets/locomotion_clips.luau` builds a cycle from one table. Phase runs 0 to 1, starting at left-foot contact.

| Field | Meaning |
|---|---|
| `T`, `speed`, `duty` | cycle seconds, studs/s it is made for, share of the cycle each foot is down |
| `f0` | how far ahead of the hip the foot lands |
| `stancePitch` | foot roll while planted, heel to toe |
| `swing` | `{phase, forward, height, foot pitch}` keys for the foot in the air |
| `bob` | hip height, repeats twice per cycle |
| `arm`, `elbow`, `wrist` | arm swing curves |
| `lead` | moves arms and torso twist against the legs; use it to fix tempo |
| `lean` | pelvis, chest, head pitch; the head counters the lean so the eyes stay forward |
| `width`, `sway`, `hipRoll` | stance width and hip movement |
| `jolt`, `dip`, `uneven` | landing throws the chest, shoulder drops over the planted foot, left step heavier than the right |

The planted foot is driven by the ground speed, so it cannot slide on the authored rig. Planted-foot travel = speed x contact time: at 16 studs/s a foot can stay down only about 0.13 s, so a run needs time in the air. The player script scales playback to the real speed.

## Target numbers [measured]

| | Walk (study) | Shooter walk | Light run | War run (shooter) |
|---|---|---|---|---|
| Cycle | 0.76 s at 6 studs/s | 14/30 s, played for 16.5, feet go back at 12.5 | 0.40 s at 22 | 13/30 s at 22, duty 0.225 |
| Lean, pelvis and chest together | about 5 degrees | about 5 | about 30 | 24 + 20, head 32 back up |
| Knee lift (thigh from straight down) | - | low, through about 0.37 to 0.64 high | about 70 | about 70 |
| Arms against the opposite leg | aim for 0 | loose | 0.00 of a cycle, keep within 0.05 | 0.21 `lead` |
| Airborne | 0 | 0 | a third or more | about half |

`scripts/check_gait.luau` prints tempo, lift, slip, lean and air time for any clip, also for a reference clip somebody likes. Building a run from a measured reference clip worked; describing the style in words went wrong twice.

## Runs

- **Arms peak when the legs are widest**, not at foot contact. One run was 0.24 of a cycle late and everybody called it off tempo; the reference was at 0.03.
- Long back leg: after push-off the foot travels back **and up**. Back alone runs out of leg length.
- Knee lift peaks near 70 degrees. 90 reads as high-knees and was rejected; one draft had 109.
- Fold the passing foot about 0.7 studs below the hip, or the thigh whips round.
- A run foot that reaches too far ahead snaps the knee (38 degrees in one frame). Pull it back before contact.
- Give the widest pose air time: raise the hips while the legs are apart.
- Power comes from square hips, wide feet, locked wrists, a hunched chest and heavy landings. Rejected: arms trailing behind (ninja), loose wrists, hip sway.
- War run arms: backswing -58, not -84, or the elbow comes above the head. Smooth the swing keys, one version jolted 67 degrees in a frame.
- With a gun: small and medium guns one-handed beside the shoulder, the other arm pumps; heavy guns two-handed across the chest, muzzle high on the left, clear of the knees, thumping down on each landing. Every run uses the same stride, length and speed so they swap in the middle of a step.
- Katana: both hands (0.63 apart) at the right shoulder. Bat run = the crowbar's run. Hammer hauled at the right side, head behind.

## Walks

"Normal but realistic, not bouncy", never sneaking. What made the walk bounce: these legs cannot keep up with 17 studs/s without leaving the floor. The answer was to let the foot slip a little (feet 12.5 for a body at 16.5) and flatten the bob (`level = 0.35`). Heel down, body passes over a nearly straight leg, off the toes, next foot swings low.

With a weapon the strides stay the same and only a `hold(b, p, heave, beat)` function moves the hands. `heave` is the weapon's weight: it sinks after a landing and the muzzle dips later than the hands.

## Directions and crouch

- Four direction clips (forward, back, left, right) with the same length and foot order, mixed by the walking direction for diagonals. They carry **legs and hips only**; the gun pose plays below them.
- Side steps: feet 0.24 apart in depth so the legs do not cross.
- Crouch: 16/30 s at 8 studs/s, hips -0.36 (not -0.56, that looked like a duck walk), a little lean.
- Strafe and backpedal need their own clips when the camera locks the body to the aim.

## Idle

4 s loop, two breaths per weight shift, asymmetrical, feet flat and turned out. Hips lead the shift, chest and head follow 0.3 to 0.9 rad later. With a weapon the breath moves the hands and the weapon follows late.

## Jump, fall, land

- Roblox launches the body on the first frame of a jump, so anticipation fits in about 0.05 s.
- Jump ends on Fall's first pose and Land starts from it. Keep the shared pose or the joins jump.
- In a game, mix `Rise` and `Fall` by vertical speed: `rise = clamp((vy + 20) / 40, 0, 1)`, then `Land` only when standing still after more than 0.25 s in the air. [Play]
- Land: impact in 3 frames, hips drop about 0.9, overshoot, settle over 0.5 s.
- **The weapon arm keeps its idle hold through the whole jump.** The first version swept it back and over the shoulder; mixed by the game it turned 120 to 175 degrees and looked like an arm spinning behind the back.
- Guns share one legs-in-the-air pose. A real take-off, fall and landing for guns and empty hands is still open (`open-items.md`).

## Slide and dive [code]

- One-shots with a `travel` curve (`{time, studs}`). The clip stays in place; a script moves the body with a `LinearVelocity` in the plane and plays the clip at the matching rate (`Slide`, `Roll` modules of the shooter). Slide 1.2 s and 17.6 studs, dive 1.33 s and 18.8 studs.
- `fit` keeps the lowest point on the ground while the body lies or rolls; feet are free legs in the middle and planted targets at both ends.
- Both ease from and to the first idle pose (0.06 s in, 0.22 s out).
- Slide: hips thrown under, on one hip, lead leg out, hand on the floor, pop up. Not a stiff "T": bend the arm, turn the chest, look where he goes.
- A slide leaves the hands free: when he fires, reloads, swings or throws, a second clip with only hips and legs (`SlideLegs`) takes over at the same time position, and the whole-body track runs on at weight 0.001 to keep the clock. [code]
- Dive: deep coil, body flat in the air, **hands meet the floor first**, roll over the shoulders, out onto the feet. It is a dive, not a flying thrust with the weapon.
- Leaving early: after 0.92 s in the slide and 1.08 s in the dive, walking on ends the clip.
- Combat roll and dash were made and then taken out of the game by the user ("too much control"). The clips are leftovers.

## Fixes by complaint

| The user says | Usual cause | Fix |
|---|---|---|
| "off tempo", "ugly" | arms timed to foot contact | shift `lead` until the tempo gap is 0 |
| "knees too high" | swing foot too high in front | lower the `swing` keys between phase 0.6 and 0.9 |
| "extend the back leg" | foot turns forward right after push-off | let it travel back and up |
| "weak", "soft" | hip sway, loose wrists, trailing arms | `sway` and `hipRoll` near 0, `wrist` 3 or 4, wider `width` |
| "floaty" | no compression after contact | deeper `bob` key just after contact, quicker rise |
| "bouncy" | legs too short for the speed | let the feet slip, flatten the bob |
| "gliding" | nothing holds its place on the ground | plant hands, knees or feet at ground speed |
| knee snaps in one frame | foot past the leg's length | shorten `f0`, fold the foot closer |
| thigh whips round | foot passes too near the hip | keep 0.7 below the hip |
| arm behind the back in a jump | rise and fall with their own arm poses | keep the idle hold |
