# Playing clips on the player

`assets/player_movement.client.luau` is the small version (idle, walk, run, jump, land). `examples/simple_player/AvatarClips.luau` is the smallest: optional clips by id with a weapon hold on top; an empty id leaves the normal avatar movement alone, and a respawn or a failed load does no harm. `examples/shooter/animation/live/MovementAnimations.luau` is the full one. Everything here was read in that script [code] and seen in playtests [Play] unless tagged otherwise.

## Layers

| Priority | What |
|---|---|
| `Idle` / `Movement` | plain idle |
| `Action` | weapon pose, whole body (idle, walk hold, aim, crouch hold, prone) |
| `Action2` | legs and hips: four directions, crouch walk, air, `TreadLegs` |
| `Action3` | run, whole body |
| `Action4` | reload, first aid, throw, draw, slide, dive, swings, cuts |

- A whole-body idle under an arms clip of the **same** priority mixes half and half. The lower one needs a lower priority.
- Same priority and total weight above 1 is averaged; so the weights of a mix must add up to 1 (`1 / (|x| + |y|)` for the four directions).
- `...Up` clips (arms and chest only) play over moving legs. If the player walks off in the middle of a swing, stop the whole-body clip and start the `Up` one at the same `TimePosition`.
- The default `Animate` script stays: it covers climbing, sitting and emotes. These clips outrank it. While climbing or sitting, let go of the arms.

## Loading

- One clip per frame, or the respawn stutters. Load the common set first, the rest in a separate thread; until a set is ready its weapon uses another set.
- `clips:WaitForChild(name)` waits forever for a clip that is not there. Install clips first, scripts second, in every place.
- A track has `Length == 0` for the first frames (about 0.03 s). Guard every division by it: `if rate ~= rate then rate = 0 end`, or NaN stays in the phase for good.
- A clip without `AssetId` gets a temporary id from `AnimationClipProvider:RegisterAnimationClip`. That works **only in Studio**. In a live game warn and keep the default animations.
- Read `Cut` markers and `Handle` poses from the local copy, before or while loading.
- 550 or more tracks on one Animator worked. Loading a weapon's clips when it is first held is an idea to save memory. [untested]

## Mixing

- `blend(name, weight, fade, phase)` talks to the engine only when the weight changed by 0.04 or more. Under 0.02 counts as 0.
- Fades: legs 0.12, holds 0.18, crouch and prone changes 0.28, aim up 0.1, runs 0.15.
- **All cycles share one phase**, computed before the poses each frame, and start at it. Then changing direction, speed or weapon never crosses the feet. Playback speed = phase rate x clip length.
- Crawling backwards plays the crawl backwards.
- "Moving" is `MoveDirection > 0.1` **and** speed above 0.75. Released keys go straight to idle, or the walk flickers for a frame.
- Aim: three clips (level, up, down) for +-50 degrees, mixed by the camera's pitch. Lying: level and up for 30 degrees.
- Weapon families: one generic name (`GunIdle`) maps to the clip of the family (`RifleIdle`). `hold()` blends the right one in and all others out.

## Talking to other scripts

Attributes on the character: `FaceYaw` (where the body faces while running, sliding, diving), `Busy`, `Sliding`, `StanceSpeed`, `Stance` ("Crouch", "Prone"), `Lower` (studs the eyes are down), `Swing` and `Throwing` (set by the weapon script), `BladePosed`, `BladeGrip`, `HandsFull`. On the gun: `Shot`, `Reloading`. An attribute's changed signal is deferred: it does not run on the same line.

## Timing against gameplay

- Damage of a melee hit lands when the key goes down. So the blade must be through the target within 0.16 s; slower wind-ups are played faster until the `Cut` marker and then at normal speed.
- Combo: a swing within 0.5 s after the weapon is ready plays the next slash.
- Reload speed = clip length / the gun's reload time. Lying down or getting up in the middle carries on in the other clip at the same position.
- A shot plays the fire clip with a weight per gun (`KICK`), alternating between two tracks of the same clip so a new shot can fade in while the last one settles.
- The gun stays up 0.6 s after a shot.
- First aid: `Length / Time`; the last pose is held until the server clears the attribute. Joins at the right moment if the hands were busy.

## Fitting real avatars

- `fitHips` in `PreSimulation`: `Transform = rotation + position * (HipHeight / 2)`, once per engine write (compare with what you wrote, far characters skip frames), for **every** character on the screen, bots too.
- `fitHand`: the left hand was 1.26 studs beside the gun on an avatar. The script finds where the clip puts that hand on the block body as seen from the gun and bends the real arm there: 0.01 left. [measured]
- A real body's walk, run, crouch and crawl speeds scale with the legs too.
- `AssetId` clips got the same correction, since it is applied on the joints and not in the clip.

## Pointing the gun

Bullets start at the muzzle and fly along the barrel. The gun turns to the target, the bullet never bends.

- `GunAim.step` turns the waist by the few degrees that are missing. It takes the point on the barrel's line that is as far from the waist as the target and turns that onto the target: exact in one step. The first version iterated and went wrong at 8 studs.
- Most 35 degrees (walking with a rifle, looking straight down needs 28; a cap of 25 was too low). Beyond that the shot goes where the barrel points.
- A shot waits until the barrel is within 2 degrees, but at most 0.3 s. No waiting while climbing, sitting or swimming.
- Leg clips swing the hips 10 to 19 degrees, so the correction is needed even with a perfect aim clip.
- Leave the kick alone for 0.25 s after a shot, or the correction eats the recoil.
- **Other players:** their correction is not sent. Work it out from the shots they fire: sideways all the time, up and down once per shot. While they aim without firing the gun is not corrected.
- Do not keep characters in a weak table: it forgets them. Use a normal one and clean it.

## Weapons that turn in the hand

`Handle` poses in the clip -> script -> the weld (`BladeGrip` attribute). Other screens read the same poses from the track that is playing (looked up by `AssetId`, refreshed every 0.08 to 0.15 s). When a clip is cut short, ease the weapon back instead of jumping. Stop writing the weld once it is within 0.004: in water every write matters (`prone-crawl-swim.md`).

## Props in the hands

Magazine: at `MagOut` clone the gun's magazine, weld it to the left hand at its present offset, hide the gun's own with `LocalTransparencyModifier`; at `MagIn` undo it. Bandage and medkit: a script draws the props from the same clock as the clip and puts the weapon away meanwhile. Props are local to each screen.

## Bots

Bots use the same clips, the same mix and `fitHips`. They shoot from the muzzle at an aim point with lead and drop in it. Wire them after approval, never test them with new clips unless asked, and say so.
