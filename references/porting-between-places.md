# The same work in another place

A game can have several places with **their own copies** of the scripts and clips. Nothing arrives by itself. Approval in one place is followed by the others, one after the other.

## The order

1. Only the target place open (`studio-pitfalls.md`, one Studio at a time).
2. **Compare**: which clips and scripts it has, by hash (`scripts/clips/compare_places.py`, `same.py`, `clipcmp.py`). Copies differ: other people changed them for that map.
3. **Clips first.** `pack_clips.py OUT.bin NAMES` writes them to a file (`SerializationService` + Zstd + base64), the installer puts them in. Same `AssetId`s: the uploads are shared by all places of a game.
4. **Scripts second**, as small edits on that place's own version. Never the whole script of the main place, or the map's own changes are gone. Whole files only for modules nobody else touches, after a comparison.
5. Every edit has to fit exactly once. One does not: nothing is written, look why.
6. Test in Play in that place (`play-testing.md`, map places).
7. The checklist table, in the same step. The user saves and publishes.

`examples/shooter/animation/port_place.py` makes the new scripts from two folders of pulled ones (main place, this place), `install_place.py` puts scripts, shared modules and clips in and refuses if a script changed since it was pulled. `wire_*.py` are the small version for one feature.

## What went wrong before

- One place fell behind by nine enemies and three features, because nobody kept a table.
- A script that waited for a clip the place did not have. Nobody could move.
- An installer from last week put full clips into a place with light ones.
- A module changed for one map (settings, sounds) overwritten by the main place's.
- Test helpers left in a place: `left.py` looks for them.
- The backup of a place opened by accident instead of the place. Work on copies of backups only.

## Which things differ per place

Settings, sounds, enemies, the lobby, admin menus, and script versions. Alike everywhere: clips, their ids, the movement script after a port, gun part scripts, enemy modules.

A shared package for the clips would spare step 3. See `upload-group-package.md` for its state.
