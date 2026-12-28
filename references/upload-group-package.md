# Uploading, permissions, group games, packages

## Contents
Before you upload, upload, grant, change an uploaded clip, a game that moves to a group, shared package, what to keep on disk.

## Before you upload

Uploading, granting and publishing need the user's yes. A standing yes counts only for what it was given for (here: character animations of one game). **A permission given to a game cannot be taken back.** Packages and models are not covered by a yes for animations.

A clip without an upload plays only in Studio: `KeyframeSequenceProvider:RegisterKeyframeSequence` / `AnimationClipProvider:RegisterAnimationClip` ids are temporary. In the live game every player animation needs an uploaded id **owned by the game's owner, or allowed for the game**. [docs]

Upload last, after approval. Every upload of a draft is rubbish that stays in the account.

## Upload [code, used for about 590 clips]

`scripts/clips/upload_clips.py "NameA,NameB"` with env `STUDIO`, `PLACE_ID`, `GROUP_ID`:

```lua
local result, id = AssetService:CreateAssetAsync(clip, Enum.AssetType.Animation, {
	Name = name, Description = "Player animation",
	CreatorId = GROUP, CreatorType = Enum.AssetCreatorType.Group }) -- leave both out for a user's own game
```

- Take the weapon turns (`Handle` poses) out of the copy that goes up. They are not body parts; the game reads them from its own copy.
- Start one every 0.4 s, each in a thread of its own, and wait for all with a time limit.
- Write the id into the attribute `AssetId` and into a file. The file is the only list you have later.
- Check first that `game.CreatorId` is the owner you expect. A place that was open during a move to a group shows the old owner: open it again.
- Uploading animations cost nothing. [docs]

The version in this repository reads its settings from the environment. The original, with fixed numbers, worked; this version was not run. [untested]

## Allow it for the game [code, used]

`scripts/clips/grant.py IDS.json`: PATCH `/asset-permissions-api/v1/assets/permissions` through Studio's `open_cloud_invoke`, scope `asset-permissions:write`, body with `subjectType` `Universe`, `subjectId`, `action` `Use` and at most **50** assets. Count `successAssetIds` in the answer: a request can succeed for half of them. Giving the same one twice does nothing.

Clips owned by the game's own group or user do not need it. Clips owned by another account do.

Afterwards the **user** publishes each place. Until then the live game plays the old ones.

## Changing a clip that is up

The baker keeps the old `AssetId` on a changed clip, so the game would go on playing the old movement. Two ways:

1. Take the id away, upload as a new asset, write the new id into every place. Always works. Used all the time.
2. Update under the same id: `AssetService:CreatePlatformContentAsync(clip, Enum.AssetType.Animation, { UpdateTarget = ... })` or Open Cloud's Update Asset. Every place has it at once, also live, so only after approval. [untested]

From 31 March 2027 at the earliest, an id without a version plays the version it had on that date. Newer uploads under the same id then need `&version=N` in the id (DevForum 4977769). [docs]

## A game that moves to a group

- The game id and place ids stay. The game goes private and its servers close during the move; 30 days before it can move again. It cannot go back. [docs]
- **Assets do not move.** Animations stay with the account that uploaded them. They go on playing when the game had permission **before** the move (staff answer, DevForum 3852101). Here all were granted first, and the lobby's animations loaded after the move. [Play]
- New uploads go to the group (`CreatorId`, `CreatorType`). 15 clips were uploaded that way and play. [Play]
- Packages owned by a user may have to be made again.
- Check all places afterwards: animations, sounds, effects, saves, teleports.

Read: create.roblox.com/docs/en-us/projects/game-ownership-transfer, DevForum 3299360, 3852101, 4977769, 4918444, 4723570, 4316500.

## One package for all places

`ReplicatedStorage.MovementClips` was made into a package (`CreateAssetAsync(folder, Enum.AssetType.Model, { IsPackage = true })`), so a change would go to all places. State: worked in two of four places, then put on hold because the game moved to a group and a package cannot change its owner. It has to be made again for the group.

- Never rename or move the folder, never delete its `PackageLink`: scripts read that path.
- A script that counts the folder's children must skip `PackageLink`.
- `package_swap.luau` compares every clip with the package's before it swaps.
- Update All is reported to freeze Studio with Team Create on (DevForum 4918444, 4723570). Use Get Latest Package, one place at a time.
- If one place has clips the package lacks, publish the package **before** anybody presses Get Latest there. Otherwise those clips vanish and the player script waits for them for ever.
- Scripts are not in the package. A new kind of animation still needs its script in each place.

## Keep on disk

The source (`2_clips.luau`), all full clips exported (`scripts/clips/archive.py`), and the list of ids. With these three everything can be uploaded again for another owner. Clips somebody made by hand in Studio have no source: export those most of all.
