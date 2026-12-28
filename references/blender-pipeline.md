# Animation made in Blender

The clips here are written in Luau. Blender was planned for another game and used once to test a run (`examples/blender/bake_run.py`). Use it when somebody wants to pose by hand, for creatures with their own rig, or for renders.

## What comes over and what does not

| Comes over | Does not |
|---|---|
| Bone or part keyframes: turn and place | Geometry nodes, shaders, particles, cloth, modifiers, constraints that are not baked |
| Mesh with skin weights | Lights, world, render look |

## Steps [docs, and tried up to the re-import]

1. Export the R15 rig from Studio. Keep the hierarchy and **the names of all 16 bones** untouched. Apply all transforms before you animate.
2. Control bones for IK (hands, feet, chain length 2) with `Deform` switched off, so they are not exported.
3. 30 frames a second, on the spot (no travel in the root), last frame equal to the first for a loop.
4. Export FBX: scale `FBX Unit Scale`, forward `-Z`, up `Y`, **Add Leaf Bones off**, `Only Deform Bones` on, `Bake Animation` and `Key All Bones` on, `NLA Strips` and `All Actions` off, `Simplify` 0.
5. Studio: Clip Editor > Import > From FBX.
6. Clean: for upper-body clips delete the tracks of the lower body (they are zero-turn keys that would freeze the legs). Set loop and priority. **Markers do not come over**: the importer takes bone keys only, so add `Release` and the hits by hand at the same frame.
7. Publishing is the owner's click.

The re-import into Blender showed no drift. Whether it looks right in a game was not tried. [untested]

## Straight from Blender without FBX

`bake_run.py` steps through the frames of a finished .blend, turns the world matrix of every body part from Blender's axes (Z up) into Roblox's (Y up), and writes the part `CFrame`s per frame as a Luau table. A Luau script can then make a KeyframeSequence of it: each joint's pose is the child seen from its parent. The script stops when a part is not at scale 1 and prints how far the last frame is from the first. It was written for a six-part body; for R15 fill its table with the 15 parts and their rest places. This avoids the importer, and the numbers go through the same checks as the other clips. [code, not tried on R15]

`render_run.py` renders the same frames as a strip of pictures: cheap to look at while Studio is busy.

`scuttler_blend.py` builds a model of a game creature in Blender from its exported shape: every moving part on its own bone, six feet with IK handles, poses and moves as actions, with checks for gaps and parts in each other. `scuttler_model.py` reads the shape and the moves from the place.

## Numbers from that other game's plan

Walk 7.0 to 7.2 studs/s, 20 frames (0.667 s), each foot down 52% of the time (2.43 studs back), 3.5 degrees lean, 38 degrees of arm swing. Run 16 studs/s, 18 frames (0.6 s), foot down 24% (2.30 studs back), 18 degrees lean. The planted foot goes back at exactly the ground speed, so `AdjustSpeed(speed / authored)` keeps it from sliding. Idle 2 s. Melee swing 0.6 s. Bow draw 0.8 s. Knife leaves the hand at 0.233 s, spear at 0.300 s. Wolf: idle 2.0, walk 1.0, run 0.6, attack 0.7 s. Judge from behind and behind-right when the camera is over the shoulder: the weapon arm a little raised and away from the hip, so the weapon can be read, elbows tucked in. Next in line there were strafe and backpedal for walking while aiming.

## A plugin for animating

A paid animation plugin from the store was tried for an agent in Edit: its windows were switched off and its launcher could not be seen or clicked in a capture, so nothing could be done with it. Plugins with only a window are for people. Look at the scripts of a place before and after a plugin runs.

## Rules

- Never save over the user's .blend or change their open scene. Work on a copy.
- No add-ons without asking.
- Blender scale and Studio scale differ: check a known length after import.
