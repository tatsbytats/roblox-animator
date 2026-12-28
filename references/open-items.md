# Unfinished and unknown (state 2026-12-28)

Check the project's own checklist first; this list ages.

## Asked for, not done

| What | Notes |
|---|---|
| Jump for guns and empty hands | take-off, fall, landing. All 18 guns share one air pose and have no landing; empty hands use Roblox's default. Melee has its own set |
| Crawl that does not glide | new crawl clips for empty hands, guns and 14 melee weapons in which a hand, elbow or knee holds its place on the ground. Floor first |
| Draws while running | the same clips, asked on 2026-12-28 |
| Eleven melee draws from the left hip | they still start right or on the back |
| Flinch when hit | nothing exists |
| Baseball bat | redo all moves except the idle |
| Sledgehammer | he named it with the bat, but not what is wrong. Ask |
| Wall hold, lying at a wall, the sliding fix | in one place of four |
| Crawling with a wall close on the left | new clips `<Family>CrawlAhead`, in work by another session when this was written |
| Lugworm lights | fixed in one place, three to go |
| Light clips | three places of four |
| Shared package | has to be made again for the group that owns the game |
| Phones: stick runs by itself, a walk button that can be hidden | a reminder, no order to build |

## Known faults left in

- The barrel touches the wall for a moment when a reload, a draw or a slide begins next to it (`walls.md`).
- A second long gun on the back reaches into a wall on the left.
- Two clips in one place (`Vault`, `Climb`) were made elsewhere and have no source here.

## Nobody has tried

- Updating a clip under its old id, and `&version=N`.
- Phones, a real second player, a real match, bots with the newest clips.
- Blender clips inside a game.
- `IKControl` for hands on doors, ladders and vehicles.
- Loading a weapon's clips only when it is first held.
- Animation Graphs (`AnimationTrack:SetParameter`) and the Character Controller Library, which Roblox now lists as good practice. The mixing here is done with weights by hand. Look at them before a new project starts. [docs]
- The tools in `scripts/clips/` in the form they have here (settings from the environment). The originals ran.
