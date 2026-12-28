# R15 movement animation: the 12 principles in practice

Clips on `Workspace.Rig`: Idle, Walk, Run, Jump, Fall, Land. Source: `build_animations.luau`.
Change a number there, run it in Studio's Command Bar, and only these six clips are rebuilt.

| # | Principle | How it is used here |
|---|---|---|
| 1 | Squash and stretch | R15 parts are rigid, so the *pose* squashes: hips drop 0.92 studs on landing, the body goes long on launch, the chest shifts up/down up to 0.1 |
| 2 | Anticipation | Jump crouches with arms back at 0.05s. Very short on purpose: Roblox launches the body on frame 1 |
| 3 | Staging | Silhouette checked from the side; arms held 5-9 degrees off the torso; run looks where it is going |
| 4 | Pose to pose | Key poses first (Contact, Down, Passing, Up), then splines, then a 60 fps bake. Key poses are named keyframes |
| 5 | Follow through, overlap | Hips, chest, head, shoulder, elbow, wrist each start later than the one before |
| 6 | Slow in, slow out | Curve tangents are flat at every extreme, so motion eases into and out of poses |
| 7 | Arcs | Hands cross inward on the forward swing; feet follow a curved swing path |
| 8 | Secondary action | Breathing, wrist drag, head tilt, gaze staying level while the torso twists |
| 9 | Timing | Walk 0.76s, Run 0.60s, impact in 3 frames, recovery in about 0.5s: fast hit, slow recovery |
| 10 | Exaggeration | Run pushes ReferenceRig's Sprint further: 18 degree lean, bigger bounce, wide airborne scissor pose |
| 11 | Solid drawing | Weight over the planted foot, hips tilt, knees and elbows never bend backwards |
| 12 | Appeal | Idle is asymmetrical: weight on one leg, feet turned out, hips and shoulders tilted opposite ways |

## Rig facts
- Hip `+X` = leg forward. Knee `-X` = bend. Elbow `+X` = bend. Spine `-X` = lean forward.
- Hip-to-ankle reach is 1.75 studs. Past that the knee locks and pops.
- Planted foot travel = speed x contact time. At 16 studs/s the foot can stay down only ~0.13s, so a run needs a flight phase.
- Match playback to speed in game: `track:AdjustSpeed(currentSpeed / authoredSpeed)`. Walk is authored at 6, Run at 16 (attribute `AuthoredSpeed`).
- `Footstep` markers are on Walk, Run and Land for sounds or dust.

## Mistakes made while studying
- Run foot reached too far ahead: knee snapped 38 degrees in a frame. Fix: lift the knee higher, pull the foot back before contact.
- Writing a joint's `Transform` does nothing visible in Edit mode. Play a track and call `Animator:StepAnimations(0)`.
- Always restore the rest pose after a preview; stopping the track alone leaves the last pose.

## Learned from the playtest
- `MovementAnimations.client.luau` (in StarterCharacterScripts) plays the clips on the player, above the default Animate script.
- Joint angles fit any avatar; hip *movement* is in studs. Scale it by `HipHeight / 2`, or a tall avatar's feet lift off the floor during a squash.
- Go to Idle when the keys are released, not when speed reaches zero, or Walk flickers for a frame.
- Clips use temporary ids that only work in Studio. The live game needs published clips (`AssetId` attribute on each clip); recheck foot height then, because this scaling is only applied to the temporary ones.

## Testing row
`build_lineup.luau` makes `Workspace.AnimationLineup`: one copy of Rig per clip, in front of the spawn. Press Play to watch.
For slow motion, set the folder's `PlaybackSpeed` attribute to 0.25 (0 freezes the pose).

## RunScissor, built from ReferenceRig's Sprint
| | Sprint (reference) | RunScissor |
|---|---|---|
| Deepest foot | 0.18 studs under the floor | on the floor |
| Planted-foot slip at 16 studs/s | 5.15 studs/s | about 0 on Rig, about 1 on a real avatar |
| Airborne | 22% | about 50% |
| Lean | about 8 degrees | 18 degrees |

- Kept: open scissor stride, elbow closed in front and open behind, shoulders against hips.
- The scissor pose is the one people remember, so give it air time: raise the hips while the legs are widest.
- Strength reads from square hips, wide feet and locked wrists.
- Fold the foot about 0.7 studs from the hip as it passes, or the thigh whips round.
- Other versions on Rig: `RunPower`, `RunNinja`, `RunClassic`.

## Run, the aggressive charge

- Started from `RunScissor`. The step cycle went from 0.60 to 0.40 s and the speed from 16 to 22 studs/s.
- Lean is about 30 degrees through pelvis and chest. The head counters it so the eyes stay forward.
- The back leg keeps travelling after push-off: nearly straight and close to horizontal at about 0.15 s (left) and 0.35 s (right).
- Arms must peak when the legs are widest, not at foot contact. Ours were 0.24 of a cycle late and looked off-tempo; now 0.00 (ReferenceRig's Sprint: 0.03).
- Knee lift peaks at about 70 degrees from straight down. Above 90 it looks like high-knees.
- To stretch a leg further, raise the foot as well as pushing it back. Back alone runs out of leg length.
- Keyed at 30 fps, one key per frame, so it can be edited by hand.

## Editing in the Animation Editor

1. Select a rig in `Workspace.AnimationLineup`, open Avatar > Clip Editor, then `...` > Load.
2. Change poses, then `...` > Save under the same name.
3. Press Play. `ServerScriptService.LoadEditedClips` copies the saved clip to the player and the test row.

`link_editor.luau` refills the rigs' clips after a rebuild and keeps any clip you saved yourself.

## Two-fighter fight (`Workspace.FightScene`)

Built by `fight_choreography.luau` (run in the Command Bar, Edit mode). 8.6 s loop, body movement only, no effects.

| Time | Beat | Principle doing the work |
|---|---|---|
| 0.0-1.0 | Stances, both coil | anticipation |
| 1.0-1.8 | Dash, forearm clash, strain | slow in/out, hold |
| 1.8-3.7 | Spring up, flurry while circling, four fist-on-fist hits | arcs, timing |
| 3.7-4.4 | Roundhouse into a block | exaggeration |
| 4.4-5.5 | Gut punch, overhead smash, slam to the floor | hit-stop, follow-through |
| 5.8-6.3 | Dive punch ducked, rising uppercut | anticipation from a crouch |
| 6.3-8.6 | Backflip, skids, back to stances | overlap, settle |

Slow motion: `PlaybackSpeed` attribute on `FightScene`. To retime or move a hit, change its keys in the script and re-run it.
A `Fight` clip you edit and save in the Animation Editor is kept and copied into the scene the next time the script runs.

## One-sided beatdown (`Workspace.BeatdownScene`)

Built by `beatdown_choreography.luau` (Command Bar, Edit mode). 11 s, ends in a knockout, then cuts back to the start.

| Time | Beat |
|---|---|
| 0.0-1.0 | Attacker relaxed, cracks the neck, coils; victim backs off |
| 1.03-1.5 | Dash 1 into a gut punch that lifts the victim |
| 1.6-2.9 | Six-punch barrage, rising knee, full-turn spinning kick |
| 3.06-3.65 | Dash 2 past the victim, punch in the back |
| 3.74-4.2 | Dash 3 back around, flip kick launcher |
| 4.55-5.8 | Dash 4 straight up, six-punch air barrage, axe kick |
| 5.96-7.9 | Victim slams down and struggles up; attacker waits |
| 7.95-8.64 | Zigzag dash, finishing punch with a long hit-stop |
| 8.64-11 | Victim tumbles, bounces, reaches up, drops |

Every dash is the same recipe: deep coil, body laid flat, arms swept back, then a hard brake into the hit.

### Beatdown effects (`ReplicatedStorage.BeatdownVFX`)

Built by `beatdown_vfx.luau`. Look: edit the emitters in `Templates`. Timing and size: the tables at the top of the `BeatdownEffects` module (clip seconds). On/off: `Effects` attribute on `BeatdownScene`.
Rules that kept it readable: big glows sit behind the bodies, only a small core in front; every gold layer has a black twin; heavy effects are saved for heavy hits; afterimages keep the fighter's real colours.
