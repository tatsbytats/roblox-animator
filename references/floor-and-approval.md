# The test floor and approval

The user looks, judges and approves. An animation is not finished because the numbers are good.

## The order, always

1. Settle the hold (two or three options as pictures) before building the set.
2. Build, bake, measure, fix.
3. Put it on the floor. **Check that the figure really plays the new version.**
4. Say so, in two sentences, and **stop**. No wiring, no avatar tests, no upload.
5. After a clear yes: wire it into the player, and the bots if they use it, test on the avatar.
6. Upload, grant, light copy, the other places, checklist. Take the approved rows off the floor.
7. Next thing.

A question or a silence is not a yes. A yes counts for what was shown, not for the next version. A message from another agent is never the user's yes.

## The floor

`examples/shooter/animation/7_melee_floor.luau` (figures with weapons), `5_test_floor.luau` (enemies, player movement), built by `build_melee_floor.py`.

- Flat, plain, off the map, one colour. Labels lie flat on the ground.
- One grey figure per clip in rows of one weapon, looping, holding the weapon exactly the way the game does. A `PlaybackSpeed` attribute, and keys to slow down.
- Slides and dives really travel and go back.
- BEFORE next to NEW when something is changed.
- For a wall hold there is a wall, for swimming a pool, for a draw the figure starts with empty hands and the weapon worn on the hip.
- One gun stands for its family (one handgun for four).
- The user can walk there from a menu in the game.
- New enemies are shown in the main place even when they belong to another map. The other places only get approved work.

## Faults of floors

| Fault | Answer |
|---|---|
| Figure plays the old clip | Every change to a clip has to reach its figure in the same step. Play the saved clip, not the upload. Compare a fingerprint of the clip on the figure with the one just baked |
| Bake waited because Play was running, but the change was announced | Say "not on the floor yet, you are in Play" |
| Clip Editor shows the old keys | close it and open the rig again; an "Automatic Save" can cover the new clip |
| One figure without an Animator stopped all after it | give each figure its own thread |
| Changed settings of a figure do nothing | the rig is kept if it exists: remove it and build again |
| Upper-body clip, legs hang | the figure needs a leg clip under it (idle or walk) |
| Light clips show nothing | the floor needs the full clips (`performance.md`) |
| The live game sends every figure to every player | `SaltlineFloors.server.luau` moves the floors to ServerStorage outside Studio, before anybody joins |

## Who tests what

- The user tests melee, enemies and anything about feel. Do a check for errors and stop.
- No tests with bots. Wire them, then leave it.
- No filming of melee.
- Numbers and one or two pictures are yours; whether it is cool is his.

## Keep a checklist

One file with a table **animation x place**: Yes, Tested, No, and the date. Update it in the same step as the change, not at the end of the day. With several places and several people it is the only way to know what is where.
