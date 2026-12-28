# Rig, joints and Transform

## Contents
Two kinds of joints, forward kinematics, signs, lengths, order of a frame, grips, R6 avatars, other rigs.

## Two kinds of joints

Newer avatars have `AnimationConstraint` joints instead of `Motor6D`. Read the rig before writing joint code and support both. [code]

| | parent part | child part | first offset | second offset |
|---|---|---|---|---|
| `AnimationConstraint` | `Attachment0.Parent` | `Attachment1.Parent` | `Attachment0.CFrame` | `Attachment1.CFrame:Inverse()` |
| `Motor6D` | `Part0` | `Part1` | `C0` | `C1:Inverse()` |

`IsA("Motor6D")` as the only test skips every joint of a new avatar without an error. Both have a `Transform` that an Animator writes each frame. An `AnimationConstraint` with `IsKinematic` moves its parts directly, which is what a cinematic rig with an anchored root wants. [Play]

## Forward kinematics

Where a part is, worked out from the joints and not from last frame's `CFrame`:

```lua
World[child] = World[parent] * first * Transform * second
```

Start at the root part's `CFrame` and walk LowerTorso, UpperTorso, limb. All checks and all aim code use this. In `PreSimulation` the parts still stand where they were last frame, so reading `Part.CFrame` there is one frame late. [measured]

Writing a joint by hand resets nothing by itself: the joints snap back later, up to 12 studs off. To put a rig back to rest, step a clip whose poses are all identity. [measured]

## Signs

| Joint | Positive X |
|---|---|
| Hip | leg forward |
| Knee | straightens, so **negative X bends** |
| Elbow | bends |
| Waist, neck | leans back, so **negative X leans forward or looks down** |
| Foot pitch | toe up |

Yaw positive turns left (as Roblox: `yaw = atan2(-dir.X, -dir.Z)`). Roll negative drops the right side. The kit composes `R(x, y, z) = Angles(0,0,z) * Angles(0,y,0) * Angles(x,0,0)` in degrees. Another order gives other poses for the same numbers, so never mix kits.

Units: studs, seconds, degrees. `f` = forward, `y` = height above the ground.

## Lengths on the plain blocky rig (HipHeight 2) [measured]

| | studs |
|---|---|
| Hip joint height, hip to middle | 2.0, 0.5 |
| Thigh, shin, ankle above sole, half a foot | 0.82, 0.93, 0.25, 0.5 |
| Hip to ankle, most | 1.75. Past it the knee locks and pops |
| Root part centre, waist above the hip joint, chest centre above the waist | y 3.0, 0.4, 0.8 |
| Shoulders, seen from the chest frame at the waist | (+-1.0, 1.363, 0) |
| Shoulder to elbow | (0.5, -0.728, 0) outward and down |
| Elbow to wrist, wrist to palm | 0.76, 0.28 |
| Shoulder to wrist, most; shoulder to hand target that still looks relaxed | 1.57 to 1.60; stay under 1.66 to the grip |
| Chest box | 2 x 1.6 x 1, front face z -0.5 |
| Head centre in the chest frame | y about 2.2 |
| Limbs | 1 stud wide, so two limbs need 1 stud between centres |

A real avatar differs. One had HipHeight 2.64 (1.32 times) and feet 1.27 long. Angles fit every avatar, positions in studs do not: scale hip travel by `HipHeight / 2` and fit hands to the gun again on the avatar (`playback-on-player.md`).

## Where the joints get their value in a frame [code]

`RenderStep` (camera, root yaw, shooting) -> `PreAnimation` (choose tracks and weights) -> the engine writes `Transform` -> `PreSimulation` (corrections: hip scale, gun fit, aim, wall step) -> physics moves the parts -> `PreRender` (effects at the muzzle).

- Corrections belong in `PreSimulation`, after the engine has posed the body and before physics uses it.
- Order inside it matters. The shooter does: undo last frame's wall step, scale the hips, wall step, aim the gun, other players' guns, chest away from the wall. Aim comes after everything that moves the gun.
- `Transform` does not replicate. Every screen poses everybody by itself; other players only see the replicated track. Anything done by script (aim turn, weapon turn, wall step, props) has to run on every client for every character.
- The server never poses joints. A muzzle position read on the server is the rest pose.

## Hands and weapons

- A tool is welded by `RightGrip` between the hand's `RightGripAttachment` and the handle. The offset `CFrame.new(0,-0.15,0) * Angles(-90 degrees,0,0)` is only right for the blocky body; on an avatar read the attachment. [measured]
- Weapon frame in the hand used by the kit: shaft along `(0, 0.766, -0.643)`, edge along `(0, -0.643, -0.766)`, which is a tool held turned 50 degrees. A claw or ring knife hangs upside down with the ring 0.6 above the hand centre.
- A weapon that turns inside the hand (spinning knife, bolt pulled by the right hand while the rifle stays) is an extra pose named `Handle` under `RightHand`, with `HandleA` and `HandleB` for folding parts. The Animator ignores it on a normal character; a script reads it and turns the real weld. Take these poses out before uploading, keep them in the local copy.
- Long weapon props in fight scenes: `+Y` along the blade, `-X` the cutting edge, pivot where the right hand holds, fixed by a `Motor6D` named `SwordGrip` to a small `SwordRoot` part so the clip can move it.

## R6 avatars

Clips for R15 do nothing on R6. The game forces R15 and keeps a server script as a safety net that respawns anybody who still arrives as R6 with `LoadCharacterWithAvatarRulesAsync` (`examples/shooter/animation/6_force_r15.server.luau`). [Play]

## Anchored rigs in scenes

Keep both roots anchored where they are and put all travel into `LowerTorso`. Nothing fights physics and two clips stay in step. On the player do the opposite: the clip stays in place and a `LinearVelocity` or the Humanoid moves the body.
