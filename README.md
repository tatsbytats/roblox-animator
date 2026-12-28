# roblox-animator

A Claude skill for animating characters, weapons and enemies in Roblox Studio with code. Start at `SKILL.md`.

| Folder | What it is |
|---|---|
| `references/` | the knowledge, one file per topic |
| `scripts/` | tools to use as they are: Studio driver, fight tool, clip upload, permissions, light copies, playtest helpers |
| `assets/` | templates to copy into a project: locomotion, player script, fight engines, mesh effects |
| `examples/` | the project code the lessons come from, to read and take parts from |
| `SOURCES-COVERAGE.md` | every source that was read and where its lessons went |

## Install

Copy the folder to `~/.claude/skills/roblox-animator` (or a project's `.claude/skills/`).

Needs Python 3.9 or newer on Windows, Roblox Studio with its MCP server turned on, and Pillow for the tools that make pictures. `assets/mesh_fx/rupture.py` and `tear.py` need numpy (Blender's own Python has it).

## Placeholders

Real ids were taken out. These numbers are fake; put your own in.

| Placeholder | Meaning |
|---|---|
| `1000001`, `1000005` | place ids: the main place, the film place |
| `rbxassetid://0`, `tex = 0` | an animation, picture or texture id |
| env `STUDIO`, `PLACE_ID`, `UNIVERSE_ID`, `GROUP_ID`, `IDS_JSON`, `SCR`, `OUT` | read by the Python tools. `SCR` is a folder for temporary files, `OUT` one for results |

Every script that writes checks `game.PlaceId` first, so with a fake id it refuses instead of writing into the wrong place.

## What the examples are

`examples/shooter` keeps the folder layout of the game it comes from, so relative paths still work. Script names that start with `Saltline` belong to that game. Clips are described in code; no animation files, sounds, models, meshes or pictures are included. Several scripts expect the game's own weapon models and modules (`Arsenal`, `Config`, `Slide`, `Roll`, `NewGuns`), which are not here.

`examples/simple_player` is a small clip player from another game. `examples/training` holds the older fight scenes and the study of the 12 principles. Take the poses and beats from them, and the engine from `assets/`.
