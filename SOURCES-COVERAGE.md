# Where every lesson came from

Written on 2026-12-28. The sources are on the owner's PC and named here without their full paths. **Read** = read in full. **Searched** = looked through for corrections, faults and decisions. **Copied** = the code itself is in this repository, with ids and names replaced.

## 1. The skill and the agent that existed before

| Source | How | Went to |
|---|---|---|
| Old skill `SKILL.md` | Read | `SKILL.md`, `principles.md`, `rig-and-joints.md` |
| its `references/locomotion.md` | Read | `locomotion.md`, `keyframing-in-code.md`, `playback-on-player.md` |
| `references/fights.md` | Read, adapted | `fights.md` |
| `references/weapons.md` | Read, adapted | `weapon-fights.md` |
| `references/effects.md` | Read, adapted | `effects.md` |
| `references/assets.md` | Read, adapted (asset ids left out) | `meshes.md` |
| `references/studio.md` | Read | `studio-pitfalls.md`, `floor-and-approval.md`, `keyframing-in-code.md` (Clip Editor) |
| its `scripts/`, `assets/`, `assets/mesh_fx/`, `assets/weapon_fight/` | Read, copied | same folders here |
| Agent files `roblox-animator`, `team-animator`, `team-cinematic` | Read | `SKILL.md` (workflow, boundaries), `floor-and-approval.md`, `cinematics.md` |

The old skill has no licence note and no text by others. Its particle texture ids came from a gallery with unknown authors and were taken out.

## 2. The shooter project

| Source | How | Went to |
|---|---|---|
| `ANIMATION_CHECKLIST.md` | Read | all topics; `open-items.md` |
| `TEAM.md` | Read | `studio-pitfalls.md`, `floor-and-approval.md` |
| `GROUP_MOVE.md`, `GROUP_ASSETS.md` | Read | `upload-group-package.md` |
| `WEAPONS.md`, `PERFORMANCE_PLAN.md` | Read for animation | `weapon-holds-and-grips.md`, `performance.md` |
| `TRAILER_GUIDE.md`, `ZOMBIE_PLAN.md` | Searched | nothing about how to animate; `cinematics.md` |
| `Audit/` Animation, Enemies, Bots, Avatar, Problems, Guns and weapons, Places | Read | `enemies-and-ragdolls.md`, `playback-on-player.md`, `performance.md`, `open-items.md`, `examples/README.md` |
| `Audit/` Trailer, Scripts, VFX, Team, Sound and music | Searched for animation | `examples/README.md` |
| `animation/2_clips.luau` | Comments all read, many parts line by line; copied (state 2026-12-28, 13:09) | `keyframing-in-code.md`, `locomotion.md`, `weapon-holds-and-grips.md`, `draws-reloads-melee.md`, `prone-crawl-swim.md`, `walls.md` |
| `animation/` other builders, floors, `look_*`, `wire_*`, `short_draws`, `aid.part`, `wall_hold*`, `gun_wall` | Read or read in parts, copied | `walls.md`, `ik-and-measuring.md`, `floor-and-approval.md`, `studio-pitfalls.md`, `draws-reloads-melee.md` |
| `animation/install_aid.py`, `insert_aid.py`, `install_draws.py` | Headers read, copied | `porting-between-places.md`, `performance.md` |
| `animation/upload_clips.py`, `light_clips.luau`, `package_swap.luau`, `get_clips.py`, `port/tools/grant.py` | Read, copied, settings moved to the environment | `upload-group-package.md`, `performance.md`, `scripts/clips/` |
| `animation/PACKAGE.md`, `HANDOFF_lighter_clips.md`, `index.md` files | Read | `upload-group-package.md`, `performance.md` |
| `animation/live/` | Newest player script, `GunAim`, `SaltlineKit`, `DeflectFX` read in the parts used, copied. Older copies and the per-place folders listed only | `playback-on-player.md`, `prone-crawl-swim.md`, `walls.md` |
| `animation/port/`, `port/tools/` | Read, copied | `porting-between-places.md`, `play-testing.md`, `scripts/studio_tools/` |
| `animation/backup/` | Listed only | nothing: older versions of the same files |
| `animation/published/` (ids, exported clips) | Not copied on purpose | `upload-group-package.md` says what to keep |
| `enemies/` tools, 16 `Moves`, `Figures`, checkers, `Ragdolls`, installers | Tools, headers, comments and checks read; copied | `enemies-and-ragdolls.md` |
| `enemies/` client and server scripts of the game, acid, gas and blood effects | Read for the look only, not copied: not animation | `effects.md` (style), `enemies-and-ragdolls.md` |
| `enemies/places/`, `staged/`, `live/` | Listed; one file copied | nothing: other versions |
| `guns/GunParts.luau`, `bots/SaltlineBots.luau` | Animation parts read, copied | `draws-reloads-melee.md`, `playback-on-player.md` |
| `effects/` | `aid_props`, `aid_show`, `death_effect` copied; others are effects without animation | `effects.md` |
| `trailer/` `HANDOFF.md`, engine, choreography, cast, director, camera, `cuts/` stage scripts, `cuts/scenes/` | Read (stage scripts in parts), copied | `cinematics.md` |
| `trailer/cuts/` edit, sound, picture sheets, camera views, `previous/`, `rough_cut/` | Listed; not copied: editing, not movement | nothing |
| `avatar/bake_run.py`, `render_run.py`, `cuts/scuttler_*.py` | Read, copied | `blender-pipeline.md` |
| Newest working files of the wall and lying holds (search, playtests), temporary folder | Read, copied | `ik-and-measuring.md`, `play-testing.md`, `walls.md` |

## 3. Memory notes

| Source | How | Went to |
|---|---|---|
| Shooter: grip and hold notes (knife reverse grip, hands on real grips, handguns share one set, shotguns hip fire, prone holds, wall low ready) | Read | `weapon-holds-and-grips.md`, `prone-crawl-swim.md`, `walls.md`, `user-style.md` |
| Shooter: draws from the left hip, slides at the chest, long dives sheathed, two-handed dives, jump keeps the hold | Read | `draws-reloads-melee.md`, `locomotion.md`, `user-style.md` |
| Shooter: user tests, no bot tests, floor approval, update floor figures, one enemy at a time, test in the main place | Read | `floor-and-approval.md`, `play-testing.md` |
| Shooter: enemy ragdoll, green blood, acid, bullets follow the barrel, sword cuts bullets, shade steps, fire and smoke | Read | `enemies-and-ragdolls.md`, `effects.md`, `draws-reloads-melee.md` |
| Shooter: uploading, group move, every place, one Studio, other sessions, playtest traps, Forest plays main | Read | `upload-group-package.md`, `porting-between-places.md`, `studio-pitfalls.md`, `play-testing.md` |
| Shooter: work left, lets start, phone auto-run, optimize without removing | Read | `open-items.md`, `performance.md` |
| Shooter: sounds, UI, thumbnails, team plan and others | Read, nothing about movement except pitch and timing | `user-style.md` |
| Training place: movement notes, Studio connection, admin teleport | Read | `locomotion.md`, `studio-pitfalls.md`, `floor-and-approval.md` |
| Survival game, crop game, horror game, 3D lowpoly, general notes | Searched for animation | `blender-pipeline.md`, `cinematics.md`, `meshes.md` |

## 4. Other projects

| Source | How | Went to |
|---|---|---|
| Training place: `12-principles-movement.md`, fight, sword, cleaver, katana and mage scenes | Read (scenes: beats and comments), copied | `principles.md`, `locomotion.md`, `fights.md`, `weapon-fights.md` |
| Training place: older versions of scenes, map scripts, weapon models | Listed only | nothing |
| Survival game: `ANIMATION_PLAN.md`, plugin check, change log, `AvatarClips.luau`, animator reports | Read; the script copied | `blender-pipeline.md`, `draws-reloads-melee.md`, `playback-on-player.md` |
| Crop game: intro film script | Read for the actors | `cinematics.md` |
| Effect practice place: three ability scripts that pose the player | Posing lines read | `weapon-fights.md` |

## 5. Session transcripts

| Source | How | Went to |
|---|---|---|
| 28 sessions of the shooter and the training place | All messages of the user read; "errors and fixes" and key concepts of the long animation sessions read; the rest searched | `user-style.md`, and the faults in every topic |
| Helper sessions on walls, lying and optimising | Two read, one skimmed | `walls.md`, `ik-and-measuring.md`, `performance.md` |
| Survival, crop and other Roblox sessions | Searched for animation | `blender-pipeline.md`, `cinematics.md` |

## 6. Gaps

- **Studio was not opened for this.** Nothing was run again. Numbers are from the notes, the code and earlier tests.
- Two clips (`Vault`, `Climb`) exist only in one place of the game. There is no source on disk, so nothing is here about them.
- The animations inside the places (586 clips and hand edits) were not read. The code that makes them is here.
- Game modules the examples need (`Arsenal`, `Config`, `Slide`, `Roll`, `NewGuns`, `Gear`) are not included. How far a slide or a roll carries the body is decided there.
- Work of 2026-12-28 on walls while lying was still going on in another session. `walls.md` says so. Its result is missing.
- Draws while running, the crawl that does not glide, jumps for guns and the flinch do not exist yet, so there is nothing to teach (`open-items.md`).
- Tools whose settings were moved to the environment (`upload_clips`, `grant`, `get_clips`, `package_swap`, `compare_places`, `pose_search`, `play_test/go.py`) pass a syntax check for Python but were not run in this form.
- Luau files were only changed in ids and names. There was no compiler to check them again.
- One long helper session about optimising was only skimmed for animation.
- Videos the user sent as references were not watched again. What was taken from them is in the notes.

## 7. Left out on purpose

Names, e-mail addresses, account, group, game, place, asset and Studio ids, local paths, the name of the game, texture ids of unknown authors, exported clips, sounds, models, meshes, pictures, place files, and everything that is somebody else's.

## 8. Script names

`Saltline...` in script names is the prefix that game uses for its scripts. It was kept, because the examples find each other by it.
