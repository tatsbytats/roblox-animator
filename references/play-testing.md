# Playtests that measure

## Contents
Whose Play it is, starting it, moving the avatar, giving weapons, measuring, map places, faults of the test itself, reporting.

## Whose Play it is

- Never start, stop or steer a Play the user is in. If he is playing, wait (`scripts/studio_tools/wait_edit.py`, `wait_quiet.py`) or measure without touching.
- His keys move the same avatar as your script. `idle.py` counts keys, mouse and walking for 8 s before you begin; every measuring script counts them **during** the test as well, and throws the run away when there were any.
- Never lock his camera, hide menus, or freeze time.
- Stop only the Play you started.
- The rule can be different per project. Ask once, write it down.

## Starting

- `start_stop_play` answers "hasn't finished yet" and nothing happens: an open dialog in Studio (for example Assistant Settings) blocks it. That window is the user's: ask him to close it. `StudioTestService:ExecutePlayModeAsync` and `EndTest` are another way in.
- Right after the start the client is "not reachable". Wait until it answers before you begin.
- Play uses the **real save** of the signed-in account. Do not buy, sell or finish anything in a test.
- Check `game.PlaceId` in the running client. A map place sends a player without a match ticket back to the lobby, so its Play suddenly runs the main place. `held_play.py` puts in a temporary Studio-only script that marks the player as already leaving, and takes it out again.
- Python stopped by a time limit leaves the Luau in Studio running. Split long tests (under 60 s per call) and give every loop its own end.

## Moving the avatar

- Keep the character off the user's things: a floor of your own, far away, that the test removes.
- `humanoid:Move()` after the control script, or the controls overwrite it: `RunService:BindToRenderStep("TestMove", 150, ...)`. Input is 100, the camera 200. [code]
- Buttons through the Input Action System: `InputBinding`s of type Scriptable can be fired (`...Fire.Touch:Fire()`). A binding that is not Scriptable cannot; add one of your own of that type for the test and remove it.
- Know the times of the game: a short press of the crouch key (0.06 s) crouches, a long one (0.42 s) lies down.
- Waiting: poses fade in over 0.1 to 0.3 s. Measure after 0.5 s.

## Weapons and targets

- A gun given by a server test script needs the attributes the game sets itself (ammo and so on), or it silently does not fire.
- A plate that notes where it was hit turns "looks right" into a number.
- Stand-ins of enemies: clone, anchor the root, let the client pose it, then compare the muzzle's `LookVector` with the direction of the shot.
- Effects only show within some distance of the camera: stand near.

## Measuring

- Read from **instances**: part places, track weights, attributes, `StateChanged` counts. `require` from a tool gives another copy of the module, with other values.
- Every frame for some seconds in `RunService.PreSimulation` or `PostSimulation`, then report the worst and the average.
- For jumps in the pose: the angle each joint turns between two frames.
- For "does the gun point there": the angle between the barrel and the line to the target, frame by frame, not at one moment.
- For sliding: place of the root while nothing is pressed for 5 s.
- Swimming tests in the middle of a deep pool, going round.
- Errors: read the client's and the server's log at the end (`stop.py` prints the client's).

`examples/shooter/animation/play_test/` is a complete one: `t_server.luau` builds a ground, a wall, a door and stairs far away and hands out guns; `head.luau` has the helpers (move, turn the view, take a gun, lie down, watch some seconds, worst gap between any visible part and the wall, errors, keys pressed by the user); `a1.luau` asks one question: two rifles at eight wall angles; `go.py` runs them.

## When the result is bad, suspect the test first

Real cases: the user's keys, a second copy of a module, a pool that was too small, a gun without ammunition, the avatar stuck on a plate, an old version in Play because the place was edited after the start (edits show at the **next** Play), a clip that had not loaded yet. Run it twice before you change the game.

## What was never tested here

Phones, a real second player, a real match, bots with new clips, the live game. Say so every time.

## Reporting

Three different things: **measured** (a number), **posed in Edit** (a picture), **seen in Play**. And always what was not tested.
