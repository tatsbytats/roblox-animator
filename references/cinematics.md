# Acting for cutscenes and trailers

Files: `examples/shooter/trailer/Engine.luau` (movement engine), `Choreography.luau` (one fight in it), `Cast`, `Director`, `Camera`, `Install`, and `cuts/` (scenes acted by the game's own clips and filmed).

## Why the first film looked stiff

It crossfaded the game's own clips. Clips made for playing start and stop in the same hold, so every action came to a halt before the next. A film needs movement that goes **through** its poses.

The engine that replaced it [code]:

- Each body part has its own track (`hip`, `rot`, `chest`, `nod`, `gaze`, `gun`, `LH`, `LF`, `RF`) with keys at its own times. Overlap comes by itself.
- Keys are passed at matched speed (cubic with limited slopes). A key only stops when it says `stop`; `snap` speeds up into it (a hit); `air` is free fall to the next key.
- Targets live in a space, worked out anew each frame: `c` own chest, `p` own hips, `h` under the hips, `g` own gun, `G` the other's gun, `oc`, `op`, `oh` the other's chest, hips, head, `w` the stage, `f` a planted foot.
- Feet are locked while planted: heel, flat, peel over the toe. `E.gait` places walking feet where the hips will be.
- Weight is simulated on top: damped springs on chest, head and gun; hits and recoil are impulses (`E.hit`).
- Eyes lead, the neck follows, the chest comes last.
- Baked at 60 frames a second, played on anchored roots. The muzzle never goes under the floor.
- Slow motion is a curve of film time over story time, not a change of playback speed in the middle of a clip.

## Rules for a scene

1. One idea per shot. Write it as a sentence before you pose anything.
2. Start before the first frame and end after the last: nobody begins or stops moving on a cut.
3. The next move starts out of the last one's pose. "Natural, go with the flow like a movie scene."
4. Actors here are plain blocky rigs. Hero grey, enemy light blue. No body through a body or the map.
5. Enemies move by **the game's own movement code**. Never slide a model along by setting its CFrame 30 times a second: its legs run on the spot and it jerks.
6. Bodies near the camera are thicker than the clips were made for: a gun may need to sit a little further out.
7. The player's own eyes as camera: hide head and chest, keep arms, legs and gun, and only part of the head's bobbing.

## Acting with the game's own clips, and filming it

`cuts/stage_client2.luau`: actors walk by physics and are animated by the game's own rules. A take is **written down 60 times a second** while it really happens, then played again with doubles at a fixed frame rate, so the recording loses no movement and every camera sees the same action.

Before a take is used, a check looks through it for: a part that jumps, two parts that no longer touch at their joint, bodies in the map, in each other or under the ground, feet that slide while they stand. Act it again until the check is clean.

`HOP` in that check meant the PC was out of memory: the body stood for some frames while the legs jerked. Restart Play, act again.

## Things to know

- Do it in a place of its own without saving, matches or data stores. Nothing is changed in Edit; it all lives inside Play.
- The game's scripts may wait for folders that place does not have (`WaitForChild("Bots")`) and hang silently.
- Limp bodies only appear within 220 studs of the camera.
- Studio's `generate_animation` was looked at and not used: it publishes drafts by itself and cannot do two people who touch.
- Effects in real time, sound cut to the picture.
- Music and sounds need rights. Check before a video goes out.

## A cutscene inside the game, with the player's own character

From an intro film of another game (about 60 s, on the player's screen only, nothing sent to the server). [code]

```lua
local was = character.Archivable
character.Archivable = true
local hero = character:Clone()
character.Archivable = was
-- take out scripts, tools, sounds, name tags; no collision, no queries
local humanoid = hero:FindFirstChildOfClass("Humanoid")
humanoid.EvaluateStateMachine = false       -- no falling, no getting up
hero.HumanoidRootPart.Anchored = true
hero.Parent = stage                         -- a local folder, destroyed at the end
-- the movement this avatar really uses:
local run = character.Animate.run:FindFirstChildOfClass("Animation").AnimationId
```

- Height of the root over the ground for R15: `HipHeight + root.Size.Y / 2`; R6: 3.
- Play its tracks at priority `Action`, move the root each frame in `RunService.PreRender`, and set the track speed to the speed it moves at.
- Everything that is changed (camera, field of view, menus, prompts, input contexts) is noted first and put back by **one** function that runs at the end, on skip and on any error. It must be safe to call twice.
- The world loads around the character, not around the camera: `player:RequestStreamAroundAsync(shotPosition)` before each shot.
- Lock the input again every frame: a respawn switches it back on.
- Wait until the loading screen has given the camera back.

## An advert or showcase

Asked for once: made animation mixed with real play, little text, no voice, fun to watch, crisp full-screen recording, admin tags hidden, an honest last line ("coming soon" while the game is not open).
