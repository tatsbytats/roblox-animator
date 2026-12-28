# Enemies, creatures and limp bodies

## Contents
Why no clips, the motion module, the shared tools, legs that stand on the ground, attacks, guns, update rate, faults that stop everything, how to work with the user, death as a ragdoll, blood and acid, the checkers.

Examples: `examples/shooter/enemies/` (16 enemies). Start with `MobTools.luau`, `BugTools.luau`, then the `<Kind>Moves.luau` closest to what you need.

## Why no clips

Mobs have odd bodies, stand on slopes, and aim guns at moving people. So a script poses them on every screen:

- **The server owns** place, speed, damage and timing. **The client owns** how it looks. Nothing in a motion module may change the fight.
- One module per kind: `<Kind>Moves.step(r, dt)` writes only joint `Transform`s. `r` is what the client keeps per mob (speed `r.flow`, `r.aim`, `r.kick`, attack clock, goal).
- Same module on the floor figures, in the checkers and in the game, so what was approved is what runs. A worm that is hit where it is seen runs its module on the server too.
- `Figures` modules play its attacks one after the other for the floor and the checkers.

## Shared tools [code]

| Tool | Does |
|---|---|
| `MobTools.bend(joint, x, y, z)` | a joint turn in degrees. +x lifts an arm outward and points a gun up. A tail with +x curls down |
| `toward(now, goal, dt, pace)` | follows, the same at any frame rate |
| `smooth(u)` | eases 0 to 1 |
| `spring(s, goal, dt, pace, soft)` | weight: starts slowly, overshoots, settles. `soft` 0.6 swings a while, 1.25 hardly |
| `point(r, name, ...)` | turns a gun or head to the goal, with limits, behind a little |
| `onto(r, name, muzzle, spot, much)` | the last degrees, after everything else has moved, so the barrel is exactly on the line of the shot |
| `BugTools.legs / walk / scurry / place` | six feet on real spots on the ground |

Never write a joint without checking it is there. Models stream in piece by piece: set `ModelStreamingMode = Atomic` on mobs, and still guard.

## Legs that stand on the ground

1. Every foot keeps a real spot in the world until it is its turn.
2. It steps when it is too far out of place: aims as far **ahead** as it will be behind at the end, looks with a ray for something to stand on, goes round walls, picks another spot if that is too steep or high, lifts over what is between.
3. Three at a time (two groups), never exactly together, or it looks like a machine.
4. Two-bone solve per leg. Cap how fast a foot can swing and how far it may be dragged, or the leg turns over its hip in a sharp turn. Knees turn gradually.
5. The **body follows the feet**: tilt and height from the plane through them, plus a spring so it feels each foot land.
6. Keep the tilt small (about 7 degrees at most): the server counts hits as if the body stood upright.
7. Body starts nose up, stops nose down, leans into turns, gets low to run.

Walking first, and until it is right nothing else. A walk that is only a loop is seen at once.

## Attacks

- Ready, strike, recover: stop the body, take a stance, hit, and let the recoil go through the **whole body**, not only the gun.
- Lasers and big guns charge first (light, tremble, a gathering sound). Flyers draw back before they dive. Claws come as combos of three with a small dash.
- Something idle that belongs to this creature: hones its blades, cracks its tail, looks round, scratches. It finds you with a reaction of its own.
- Badly hurt it moves differently (one lame wing, a limp).
- Attacks look one step ahead for walls. Clamp tail and limbs above the ground.
- Heavy walks slowly and fully; heavy that dashes, charges first.

## Guns and shots

A bullet leaves the muzzle and flies straight along the barrel, for enemies too. The turn of the gun is an animation problem: `onto()` closes the last degrees in the frame of the shot. An enemy that is far away or not in view is updated rarely, so **pose it in the frame it fires**, whatever its turn is, or the shot leaves from an old pose. [measured with `check_barrel.py`]

## Update rate [code]

| Distance | Every |
|---|---|
| under 90 studs | frame |
| under 180 | 1/30 s |
| beyond | 1/20 s |
| behind you or off the screen | 1/10 s |

A big one counts as a third of its distance. Battery saver has its own shorter table.

## Faults that stopped everything

- One loop moves all mobs and has no `pcall`: a single error in one module freezes every enemy. Set every field before it is read; test with a fresh mob, a dying one, one that streams out.
- Two features used the same field name on `r` (`shell`, `leg.high`) and one crab folded up. Prefix new fields.
- A joint was moved in the model but the parts kept their stored places: lights floated 1.5 studs above the body when it entered the world. When you move a joint, move the parts too (`fix_worm_lights.luau`).
- `r.stopped` and stun must still settle the body, not freeze it.

## Working with the user on enemies

One enemy at a time: show it on the floor, get the yes, then the next. Words that came back often: dynamic, not stiff, tilt with the ground, body reacts to the legs. Tests on enemies are his too.

## Death: a limp body, no animation

`examples/shooter/enemies/Ragdolls.luau`. The user asked for limp bodies pushed by bullets, heavy as metal, and light on the game.

- Every screen makes its **own copy** of the body; nothing goes over the network. The server's model is gone at once.
- `MOST` 6 at a time (2 with battery saver), lie 6 s, fade 0.7 s, only within 220 studs (bosses 420). [code]
- One table per kind: `Chain` (the parts that can bend; all others stay fixed to theirs), `Bend` and `Twist` limits, `Stiff`, `Firm` (joints that give less), `Weigh` (how much hits push), `Lift` (how much of a grenade it feels).
- Bullets shove the part that was hit. A grenade heaves it about half a stud. Nothing flies. Push in proportion to mass.
- A death of its own per kind: fans fight for 1.5 s and one gives up first; legs try to hold it and slide away; a gas bag swells and bursts; a mine blinks and goes off; a worm falls out of its hole and slides back; a torn wing comes down by itself like paper (at most about 13 degrees a frame).
- Material without bounce and with high friction, so it grinds to a stop.

Players do not become ragdolls here; they have a break-up effect (`effects/death_effect.luau`).

## Blood and acid

See `effects.md`: small dark green drops for living enemies, acid as a torn see-through comet.

## Checkers

| Tool | Does |
|---|---|
| `check_<enemy>.py` | poses hidden copies in Edit through every figure and prints lowest point, fastest joint, parts in the ground |
| `pose_<enemy>.py OUT.png "Toss:1.0,1.6"` | pictures of frozen copies on a plate in the sky, removed after |
| `draw_mob.py`, `fetch_shape.py` | draws an enemy without the Studio window, so somebody can go on playing |
| `check_barrel.py` | degrees between barrel and shot, before and after |
| `check_ragdoll.py`, `check_feather.py` | dry run of a death |
| `look_mob.py` | the model as built |
| `sync_live.py`, `compare_live.py`, `pull.py` | is the file here still what the place runs |

They all put up copies and take them down in a `finally`. After a stop in the middle, look for leftovers.
