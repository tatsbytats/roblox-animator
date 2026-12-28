# Fist fights between two rigs

Two complete older scenes to read for poses and beats: `examples/training/movement_study/fight_choreography.luau` and `beatdown_choreography.luau` (one-sided). Their engines are older than `assets/fight_engine.luau`: take the beats, not the code.

## How the engine works

`assets/fight_engine.luau` holds both fighters on one timeline and solves both together, so a fist can be aimed at the opponent's chest and will follow it. The comment block at the top explains the stage, the tracks and the target spaces. Everything between "CHOREOGRAPHY" and "check" is the demo: a coil, a dash, a gut punch with hit-stop, a knockback. Replace it.

Useful calls:

- `pose(who, t, ease, {...})` keys any mix of tracks at one time. Tracks you leave out keep blending between their own keys.
- `step(who, foot, t0, t1, from, to, x)` moves a planted foot with a lift. Feet that move without a step look like skating.
- `dash(who, t0, t1, from, to, x)` is the flat-out dash between a coil and a brake. `x` curves it sideways, to pass the opponent.
- `barrage({{t, "Left"|"Right", low}, ...})` is a run of fast punches from A, with B's reactions.
- `fold(who, t, ease, body, chest)` wraps a fighter round a body hit.
- `table.insert(hits, {t, "A", "RightHand", "UpperTorso"})` registers a hit so the checker measures it.

## Recipes

**Dash (about 0.3 s for 11 studs).** Coil 0.1 s or longer with the hips 0.8 down and the body pitched about -45. Explode with ease `i`: body laid out near -65, arms swept back, legs trailing. Arrive in the hit pose or in a hard brake, feet planted ahead of the hips.

**Heavy hit.**
1. Arrive with ease `i` or `l`, limb target on the opponent (`oC`, `oH`).
2. Hold 0.1 to 0.2 s: the same target, bodies drifting only a few tenths of a stud.
3. The victim reacts one or two frames after contact, ease `o`.
4. Release: the victim travels, the attacker follows through past the target.

**Barrage.** One hit every 0.08 to 0.1 s, alternating sides, both moving forward while the victim steps back. Speed the rhythm up slightly toward the end.

**Launcher and air combo.** Send the victim up, let them hang near the top, dash up to them, light hits, then one heavy downward hit.

**Slam.** Fast fall, a flat contact frame, a small bounce, a second landing, a skid. The bounce carries the weight.

**Showing dominance.** Give the attacker stillness: relaxed arms, slow steps, waiting while the victim struggles up. Contrast does more than extra hits.

**Structure.** Threat, first hit, barrage, big hit, chase, air, slam, pause, finisher, aftermath. The pause before the finisher matters; without it an 11 s fight blurs together.

A one-sided fight can cut hard back to the start. An even fight should return to its opening pose so that it loops.

## Reading the checker

Set `CHECK_ONLY = true`. Nothing in the place changes.

| Line | Good | If not |
|---|---|---|
| `HIT` depth | 0 to 0.5 | negative misses: move the attacker's `s` or the target's forward value; above 0.8 sinks in |
| `OVERLAP` | short, only around hits | shift bodies apart, or sideways with `side` |
| `BELOW FLOOR` | none, or a slight dip during a slam | raise `y`, or use `g` targets for the feet |
| `FAST FLIPS` | only in intended spins or dash starts | add a `pole` so elbows and knees keep their side |
| `OVERREACH` | none | the target is farther than the limb: move the body closer |
| `LOOP SEAM` | near 0 for a loop | match the last pose to the first |

## Lessons that cost time

- Aim limbs at the opponent, never at fixed coordinates, or every retiming breaks the hits.
- Knee direction must come from the planted foot's facing, not from the hips. In a deep lean the hips point at the floor and the knees flip. The engine does this for `g` targets.
- Full spins need ease `h` on the reset key (see `spin`), or the fighter unwinds back through the turn.
- Bake at 30 keys a second, with an extra in-between where a strike is too fast for a straight blend. The engine does this.
- Two animation tracks drift apart. The scene's client script keeps B on A's clock.
- Keep both roots anchored where they are and animate travel in the LowerTorso. Nothing fights physics and the clips stay in sync.

## Tracks and target spaces

The engine keys every body part as a track, each with its own ease. A limb target is given in a space, and the space decides what the hand or foot follows. The full list is the comment at the top of each engine file. The ones used most:

| Space | The limb goes to |
|---|---|
| `g` | a spot planted on the ground (the knee looks where the foot looks) |
| `c`, `p` | a place seen from the own chest or hips |
| `oC`, `oH`, `oP` | the opponent's chest, head or hips; it follows them when they move |
| `w` | a fixed place on the stage |
| `f` | planted round a point on the stage (weapon engine) |
| `h` | the left hand on the weapon's handle, `gap` studs behind the right (weapon engine) |
| `q` | the handle of the weapon in its sheath (weapon engine) |
| `d` | the blade dragged on the floor (weapon engine) |

The trailer engine has other letters (`cinematics.md`).

## What makes it read as a fight

- Two or three words per beat ("coil, dash, gut punch") before any number. If the beat has no word it has no reason.
- The victim's body acts as much as the attacker's: fold round a body hit, snap the head on a head hit, step to keep balance, look at the attacker again.
- Different heights and distances from beat to beat. Six hits at the same height look like one hit.
- Same tempo all the way is what makes a long fight dull. Fast, fast, fast, stop.
- Test **every** frame once before showing it, not only the stills you chose. Errors hide in one frame.

## Weapons, magic, big stages

Use the weapon engine instead: `weapon-fights.md`.
