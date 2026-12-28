# Working in Studio without breaking anything

## Contents
Reaching Studio, one at a time, posing in Edit, scripts and their cache, changing live scripts, pictures, the Clip Editor, before you call it done.

## Reaching Studio

- Studio MCP tools, or `scripts/studio.py`, which talks to the same server with an older protocol version. It helps when the tools answer "protocol version not supported" (the other answer: `/mcp`, Reconnect), and one process can do many calls.
- `scripts/studio_tools/list.py` lists open places. **The Studio id changes when a place is opened again.** Look it up, do not store it.
- With several places open every script that writes begins with `assert(game.PlaceId == PLACE_ID)`.
- One call after another. Two at once to one Studio get mixed up.
- `execute_luau` returns the value of the script: use `return`; `print` shows nothing. The answer is cut at about 100,000 characters, so read long things in pieces and check the length. Now and then the first line is swallowed.
- Text in text: a `"\n"` inside a Luau string that is itself inside another string must be `\\n`. Send sources as base64.
- Some properties cannot be read from there (`Lighting.Technology`, `Workspace.ModelStreamingBehavior`, `StarterPlayer.AvatarJointUpgrade` and others). That is no sign that they are off.

## One Studio at a time

A PC with 16 GB cannot hold two big places (Studio takes 3 to 7 GB each). Finish one, carry the work over through files, then ask for the next. Signs of too little memory: frames stand still, bodies jerk, the capture is grey.

## Posing a rig in Edit

- Joints may be `AnimationConstraint`, not `Motor6D`. Read the rig first (`rig-and-joints.md`).
- Writing `Transform` shows nothing in Edit. Register the clip, load it, `Play(0)`, `AdjustSpeed(0)`, set `TimePosition`, `Animator:StepAnimations(0)`.
- Stepping moves the rig for real, even with an anchored root. Put the root's CFrame back after every step. At the end play a clip whose poses are all identity, or destroy the Animator and make a new one. Setting `Transform` back by hand looks right until the joints snap, up to 12 studs off.
- A rig out of place with a paused track `active://...` is the Clip Editor's preview. Do not touch it.
- `math.huge` in a CFrame, or NaN, makes the rig vanish. Look for a power of a negative number.

## Module scripts are cached

In Edit `require` gives the version from the first time, even after the source changed. Clone the module **next to its brothers** (a clone alone fails when it needs its parent), require the clone, destroy it. In Play, `require` from a tool gives a **separate copy** of the module: its variables are not the game's. Ask the game through attributes, or a small script inside it.

## Changing scripts that others change too

Several people and agents work on the same live scripts. A fix was overwritten once because the copy on disk was an hour old. Since then:

1. Read the **live** source right before you change it. Not the file from this morning.
2. Every edit is "this exact text to that text" and must fit **exactly once**.
3. All checks for all scripts first, then all writes. One check fails: nothing is written.
4. Compile the new text with `loadstring` before writing.
5. Write with `ScriptEditorService:UpdateSourceAsync` and return the new text only if the old one is still what you read.
6. Running it a second time changes nothing.
7. Keep the old version as a file. Undo does not bring back `UpdateSourceAsync`.
8. Say **which** check failed and stop. Do not force it.

`wire_walls.py`, `wire_across.py`, `wire_draws.py` are worked examples. Compare sources with line ends made equal; a hash like `h = (h*33 + byte) % 2^32` is enough.

Big new sources travel as base64 `StringValue`s in a folder with `Archivable = false`, are checked by hash, written, and the folder is removed.

While somebody plays, the Edit side can still be changed (it shows at the next Play), but `ChangeHistoryService:TryBeginRecording` gives nil then, so there is no undo.

**Clips first, scripts second.** A player script that does `WaitForChild` on a clip that is not there waits for ever and nobody can move properly.

## Small things that cost an hour

- Luau patterns have no `|`.
- `local a = b and nil or c` is always `c`.
- Attribute signals come later, not in the same line (deferred).
- `CanQuery = false` does nothing while `CanCollide` is true.
- A ray that starts inside a part does not hit it.
- `RemoteFunction:InvokeClient` without a handler never returns.
- In Python, `assert (cond, "text")` with the brackets is always true.
- Rigs far from the camera may not stream in: `ModelStreamingMode = Persistent` for display rigs.
- `EditableMesh` and `EditableImage` need a switch in Experience Settings > Security, and only read assets of the same owner.

## Pictures

- A minimised Studio draws grey. Behind other windows is fine.
- The first shots miss meshes and textures. Wait some 3 seconds, shoot, throw away, shoot again. The status from `ContentProvider:PreloadAsync` is not to be trusted; look at the picture.
- In Play the game's camera script wins. Bind yours with `BindToRenderStep` at a priority above the camera's (3000 works).
- A long lens (field of view 12) from far away shows poses without distortion.
- Before and after from the same camera, side by side.
- Never lock the user's camera, hide his menus or stop his time for a picture.
- Without the window: draw the pose from numbers. `look_draw.py`, `look_prone.py`, `draw_mob.py` do forward kinematics and paint boxes with Pillow, so somebody can go on playing.
- Studio's capture is at most 1920 x 1080.

## The Clip Editor

See the end of `keyframing-in-code.md`. The two that matter: it can show an old clip, and "Automatic Save" can cover a new one.

## Before you call it done

1. Studio is in Edit, no temporary things are left (`scripts/studio_tools/left.py`).
2. Rigs are at rest and stand where the script put them.
3. Generated scripts compile.
4. Files on disk are the same as what is in the place.
5. Say what was measured, what was filmed in Edit and what was seen in Play. Remind the user to save. Nothing here saves or publishes.
