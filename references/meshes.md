# Weapons, effect meshes and uploading a model

The owner has a set of finished models from the training place (katana with sheath, crescent staff, two greatswords, spiked cleaver) and effect packs (`Glint`, `Arcana`, `Rupture`, `InkOrb`, and a hand-made six-part pack). Their asset ids are private and not in this repository. Ask for the ids, or build the effect packs again: `glint.py`, `arcana.py` and `rupture.py` in `assets/mesh_fx/` make the .glb and its layout file from code.

Look at the place before you trust any list of what is in it. The user moves and deletes things.

## Making a weapon

1. Model it with the `lowpoly-blender` skill, one script per weapon. If the user gives a .blend, only read it. Do not save over it or change their open scene.
2. Orientation: blade or shaft along +Y, cutting edge along -X, origin where the right hand holds it. Sizes that worked in studs from the hand: katana 4.7 to the tip, staff 3.3 up and 2.75 down.
3. Export with white vertex colours and one mesh per colour, and set `Color` in Studio. Vertex colours multiply with `Color` and come out dark.
4. Original designs. A photo or character the user names is a direction for shape and mood, not a thing to copy exactly.
5. Shape before size: a weapon that is right in Blender can look small in a hand. Pose the hand on it in the game scale before finishing details.

## Uploading

Only when the user's request includes it, and only from folders the user has shared for uploads in Studio. If the tool says a folder is not shared, ask the user to share it. Do not copy the file somewhere else to get round it.

1. `open_cloud_invoke`: POST `/assets/v1/assets`, body `{"request": {"assetType": "Model", "displayName": NAME, "creationContext": {"creator": {"userId": THE OWNER'S ID}}}}`, the .glb as `fileContent`, scopes `asset:read` and `asset:write`. The creator's id is `game.CreatorId`. A new version of an existing asset is PATCH `/assets/v1/assets/{id}`.
2. Poll `/assets/v1/operations/{id}` until it is done and gives the asset id.
3. `insert_asset` in Edit into ReplicatedStorage and name it.
4. The importer moves the pivot and may turn the model half round, so nothing is where Blender had it. For effect packs `fight.py fixpack Glint Glint.json` finds the turn by comparing with the layout, sorts the poses, sets the material, and changes nothing if it cannot align them. For a weapon set the pivot at the hand and check the axes against the convention above, with a picture.

Layouts and .glb files come from `python <skill>/assets/mesh_fx/glint.py OUTFOLDER` and `arcana.py OUTFOLDER` (seconds, needs Pillow). The numbers in a layout only fit the .glb of the same run.

A model that belongs to somebody else cannot be read as `EditableMesh`, and its geometry must not be copied. Checks that need its shape can cast rays at it instead (`ik-and-measuring.md`).
