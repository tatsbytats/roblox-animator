# Guns that go through walls

A long barrel sticks through a wall as soon as somebody stands close. The solution that was approved is an animation plus a check, in `examples/shooter/animation/gun_wall.luau` (module `GunWall`). Installers: `wire_walls.py`, then `wire_across.py`.

## Standing, walking, crouched, sliding

- The gun comes down to a **low ready**: muzzle down to the left across the body like `/`, stock up at the right shoulder. Tried and refused: straight down, and muzzle up.
- Clips per family: `<Family>Low` (standing), `LowWalk` (legs of the walk below), `LowCrouch`. Families: rifle, SMG, sniper, shotgun, machine gun. [code]
- While it is down, it cannot fire. The client does not shoot, and the **server refuses** too, or a changed client could shoot through walls.

| Constant | Value | Why |
|---|---|---|
| `NEAR` / `FAR` | 0.3 / 0.75 studs in front of the muzzle | lowers at the first, comes up at the second, so it does not flicker |
| `AHEAD` | 0.16 s | looks ahead by walking speed, so the gun is down on arrival |
| `STAY` | 0.2 s | posts and corners do not make it wave |
| `FLAT` | normal Y over 0.5 | ground and slopes are not walls |
| `ROOM` | 0.12 studs | space left between wall and arms |
| `MOST_BACK`, `MOST_TURN` | 1.4 studs, 50 degrees | how far the seen body steps back and turns its chest |

How the check works [code]: a ray from the shoulder to the muzzle **of the hold the player wants**, not of the hold he is in, or it would come up and down for ever. Rays ignore everybody alive and `CanCollide = false` things (`RespectCanCollide`).

**The step back.** Right at a wall even the lowered gun and the elbows have no room. Then only the *seen* body moves back by what is missing (root joint) and the chest turns; the real position does not change. All screens calculate the same step, and the server adds it when it counts hits (`moved()`), so people are hit where they are seen.

## Reloading on the feet

There is no lowered reload. The whole body turns along the wall, no further than needed, and turns back afterwards (`along()`). The reload sweeps to the left, so the wall should end up on the right side.

## Lying down

1. First version: the whole body turned along the wall. **The user refused it.**
2. Approved: the body keeps looking ahead and the gun lies **flat across under the chin**, `-`, both hands on it. Clips `<Family>ProneLow`, `<Family>CrawlLow`, `<Gun>ProneLowReload`.
3. In work on 2026-12-28 by another session: `<Family>CrawlAhead`, crawling with the gun straight ahead when a wall is close on the left and there is no room across.

State when this was written: version 2 was baked and connected in the main place, its playtests were still running, the 24 clips had no upload yet. Read the project's checklist for the result.

Room a lying body needs from its middle to the wall: `|sin a| * 0.94 + cos a * 2.05` studs, `a` = angle between where he looks and the wall. A shot **along** a wall stays possible: a ray that only grazes it does not lower the gun.

At a wall that runs at an angle on the left the script leans the gun along it in both hands (`leanArms`): the chest goes with it a little, and a hand slides along the gun when the arm is too short. Only the **palm** goes to the gun; the hand keeps its turn on the forearm. With the hand fixed to the gun its wrist turned up to 165 degrees. [measured]

## Order inside one frame [code]

In `RunService.PreSimulation`, after the Animator has written its poses:

`stepHull` (lying collision) → `GunWall.off()` (take last frame's step back off) → fit the hips to the ground → `GunWall.on(dt)` (step back) → `GunAim.step` (turn the gun to the crosshair) → `GunAim.others` → `GunWall.chest()`.

If the aim runs before the step back, shots leave from the wrong place.

## Finding the poses

The numbers of the low holds were not guessed. A search tries thousands of small changes of the gun's place, the elbows, the chest and the hips, and keeps the pose that reaches least far forward, keeps both hands on the gun, bends the wrists least and has no part inside another. `wall_hold_check.luau` measures the result over the whole clip with the real shape of each gun (`ik-and-measuring.md`).

## Other screens and the server

They do not know the pose, only which tracks play. `lowered()` and `across()` recognise a clip by its uploaded id, so this part can only be tested **after** the upload. In Studio your own avatar plays clips without an id, by name. The replicated animation and the shot do not arrive at the same moment: check that an honest shot right after the gun comes up is not refused.

## What is left [measured]

- The barrel can touch the wall for about 0.1 s when a reload starts or ends, longer with a sniper; about 0.33 s during a draw; about 0.5 s in a slide into a wall.
- Crawling through a gap of 4 studs.
- The longest sniper at a wall at about 55 to 60 degrees on the left, or in a left corner, needs up to 1.8 studs of step back.
- One long magazine goes 0.12 studs into the ground when the gun lies across.
- A second long gun on the back reaches up to about a stud into a wall on the left.
- In the example game it is in one place of four.
