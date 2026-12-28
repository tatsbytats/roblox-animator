# What is in the examples

Read them, take parts, do not run a whole installer: they were written for one game and look for its scripts and models. All of them refuse when `game.PlaceId` is another one.

## shooter/animation

| File | What it is |
|---|---|
| `2_clips.luau` | the source of every player clip: solvers, holds, walks, draws, reloads, swings, lying, swimming, wall holds, the baker |
| `aid.part.luau`, `wall_hold.part.luau` | sections that were built apart and then put into `2_clips.luau` |
| `gun_wall.luau` | module `GunWall`: long guns at walls (newest copy, still being tested when it was taken) |
| `wall_hold_check.luau`, `pose_search/` | measures a gun hold with the real gun shape; searches for the numbers of a hold |
| `7_melee_floor.luau`, `5_test_floor.luau`, `SaltlineFloors.server.luau`, `melee_floor_bullets.client.luau` | test floors |
| `build_melee_floor.py`, `build_wall_hold.py` | builds the floor and bakes only named clips |
| `wire_*.py`, `install_*.py`, `insert_aid.py`, `port_place.py` | safe edits of live scripts, copying to other places |
| `look_*.py` | pictures of poses, some without the Studio window |
| `short_draws.py` | how the 14 short draws were written into the source |
| `play_test/`, `port/tools/` | playtests that measure |
| `live/` | player script, aim, weapon kit, bullet cuts, as they ran in the game |
| `4_player.luau`, `player.client.luau` | **older** than `live/MovementAnimations.luau`. Running the first one takes newer moves out |
| `0_weapons`, `1_room`, `3_showcase`, `showcase.client`, `6_force_r15` | the first showroom and a switch to R15; no longer used |

`install_aid.py` and `install_draws.py` put full clips into a place. Not for a place that has light ones.

## shooter/enemies

`<Kind>Moves.luau` the movement, `<Kind>Figures.luau` what the floor and the checkers play, `MobTools`, `BugTools`, `BugMoves` shared parts, `SaltlineMobs.client.luau` the loop that calls them, `Ragdolls.luau` death, `check_*`, `pose_*`, `look_*`, `draw_mob.py` checkers, `install_*` installers.

## shooter/trailer

`Engine.luau` and `Choreography.luau`: a film fight with its own movement engine. `cuts/`: actors with the game's own clips, written down and played again; `cuts/scenes/` what they do.

## The rest

| Folder | What it is |
|---|---|
| `shooter/guns` | `GunParts.luau`: slides, bolts, magazines, shells in time with the clips |
| `shooter/bots` | bots that use the players' clips |
| `shooter/effects` | props of the first-aid clips, death effect |
| `simple_player` | the smallest clip player, from another game |
| `training` | older fight scenes, study of the 12 principles. Old engines: take the beats |
| `blender` | frames from Blender to Roblox, renders, a creature with bones and moves |

`<skill>` in comments means the folder of this skill.
