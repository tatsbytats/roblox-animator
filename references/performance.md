# Animations and performance

## Light copies of the clips

Every player loaded the whole library: 571 KeyframeSequences, 495,226 objects. On each respawn the script read all of them and the game stood still for half a second. The movement itself comes from the uploads; the copies are only read for ids, speeds, markers and weapon turns.

`scripts/clips/light_clips.luau` replaces every uploaded clip by a light copy with only that, still a KeyframeSequence with the same name at the same path. No script has to change. The full ones move to `ServerStorage.MovementClipsFull`, which players never load.

| [measured, Studio on one PC] | Before | After |
|---|---|---|
| Clip objects a player loads | 495,226 | 12,961 |
| Reading all clips once | 1,112 ms | 7 ms |
| Longest frame on respawn, 3 tries | 575, 672, 498 ms | 107, 104, 60 ms |

Not measured: a phone, the live game.

Working with them:

- It compares everything the scripts read before it swaps, and changes nothing if one clip differs.
- A clip without an `AssetId` is a draft and stays whole.
- New clip: build, upload, archive, **then** light.
- Editing: delete the light copy, put the full one back, edit, upload, light again. The baker takes a light copy for one edited by hand.
- Test floors play whole clips and need the full ones.
- Old installers put full clips in. Do not run them on a place that is light.
- **The order of children matters** when a script takes the first `Handle` it finds. A copy that sorts differently changes what the player sees.

## Tracks

- `Animator:LoadAnimation` once per clip per character, then keep the track. Forum posts name a limit of 256 tracks on one Animator; here more than 550 were loaded and played. [Play] Load what is needed now and the rest bit by bit in a thread (the `loader` in `MovementAnimations.luau`).
- Do not call `Play` every frame. Change weights only when they change by more than about 0.04. [code]
- Tracks at weight 0 should be stopped, not left running.

## Bots and other people

- Bots are animated by a server script from the same clips, so their tracks are sent to everybody. Give them no more layers than they need.
- Procedural work on other people's bodies (gun aim, step back from walls, hips on slopes) stops beyond a distance (150 studs for the wall step). [code]

## Enemies

- Update rate by distance and view (`enemies-and-ragdolls.md`).
- Limp bodies: at most 6, gone after some seconds, and asleep when still.
- Rays are the cost of legs on real ground: cast for the foot that is about to step, not for all.

## Heavy scripts in Edit

A loop over thousands of poses freezes Studio. `task.wait()` whenever more than about 0.25 s have gone by.

## Rule

The user allows moving, merging and lightening. **Removing something needs a yes.**
