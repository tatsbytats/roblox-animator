# Weapon fights, casters and final battles

The weapon engine does everything the plain one does, plus weapons on their own joint, both hands on a handle, a sheath, thrown weapons, free turning on a wide stage, and a checker that measures blades. Use it for any fight with a weapon or magic, and for any fight on a large stage. Bare hands work too (`WEAPON.A = nil`).

- `assets/weapon_fight/starter.luau`: 5 s duel that passes the checker. Start here.
- `assets/weapon_fight/final_battle.luau`: 26 s sword against mage with two ultimates. The best source of poses and beats; read the act that resembles what you need.
- `assets/weapon_fight/engine.luau`: the engine. Its first lines explain tracks and target spaces, "pose library" lists the ready poses. Do not copy or edit it for one fight.

## Steps

```
python <skill>/scripts/fight.py new "<project>/duel" Duel      # Duel.luau + Duel_fx.py
python <skill>/scripts/fight.py check Duel.luau                # read-only, also while the user plays
python <skill>/scripts/fight.py build Duel.luau                # Edit only
python <skill>/scripts/fight.py view sheet.png 4 DuelScene 1.0/5/3.5/14 2.33/7/4/12/40
```

Change SETTINGS first (scene name, names, HOME, T, a free CENTER, weapons), then the MOVES beat by beat. Check after every beat. Effects come last (`effects.md`).

## Writing moves

`P(who, t, ease, {s, y, x}, {pitch, yaw, roll}, arms, legs, extra)` sets a whole body at one time. `arms` and `legs` name a pose from the library or are tables; `extra` overrides single parts. `look(who, t)` turns a fighter to the other, `aim(who, t, ds, dx)` along a direction, `run(...)` follows a curve. `cut(t, part)` and `strike(t, part)` register hits for the checker. `add(who, "spin", ...)` flips.

A strike is five keys: wind-up (`windR`), arrival with ease `i` (`cutR`, blade aimed with `BL = { "oC", ... }`), hold of 0.1 to 0.15 s, follow-through with ease `o` (`endR`), recovery. The library's `endR` is close to the next `windL`, so cuts chain without a reset.

- Distance between bodies: 4 to 5 studs for a sword cut that lands in the chest, 5 to 6 for weapon against weapon, or the blade passes through the shaft into the body.
- The blade turns the short way between two keys. More than 180 degrees apart, it goes the wrong way round: add a key in the middle.
- The edge vector is where the cutting edge looks. In the wind-up it looks forward, in the direction of the swing. `EDGE leads` near 1 is a clean cut, below 0.6 is a slap with the flat.
- Two long weapons need 5 to 6 studs between the bodies, or one of them passes through somebody.
- Overhead: blade back over the right shoulder, never straight up through the head.
- `math.sin(x) ^ 0.9` of a value just below 0 is NaN and the whole fighter vanishes. Clamp with `math.max(0, ...)`.

| Special | How |
|---|---|
| Two hands | `LH = { "h", gap }`, gap studs behind the right hand. Long shafts 1.0 to 1.25 |
| Sheath | `sheath` in WEAPON, `SHEATHED.A = { { from, to } }`, hand target `{ "q", d }` slides out by d. Draw, cut, hold, flick, sheathe with a click is a strong ending |
| Greatsword, thrown and caught weapon, spikes | poses in `examples/training/sword/cinderfang_choreography.luau` and `examples/training/cleaver/cleaver_choreography.luau`. Those files are older engines: take the beats, not the code |
| Weapon flies alone | `FREE.B = t` and a `fly` track `{ t, s, y, x, angle, ease }`. From that moment the weapon joint no longer follows the hand; catching it again is a key where hand and weapon meet |
| Teleport | ease `h` on the arriving key of body and `look`, blink effects at both places |

## Checker

| Line | Meaning |
|---|---|
| `HIT` depth | 0 to 0.7 for blades. Up to 1 is acceptable in a fast cut. Negative is a miss, except a parry between two thin weapons, where -0.4 is still contact |
| `EDGE` | above 0.6 |
| `BLADE IN OWN BODY` | under 0.5 for a frame or two during a swing is invisible. Longer, or in a held pose, fix it |
| `LEFT HAND OFF HANDLE` | none |
| `BELOW FLOOR` | up to 0.4 in fast steps is invisible |
| `OVERREACH` | feet in air poses do not matter; a planted foot or a weapon hand above 0.5 does |
| `FAST FLIPS` | fine at blinks, flips and dash starts |

## Caster against swordsman

- Give the caster ranges: bolts far away, a shield at mid range, floor spells that force a jump, a blink when cornered, then the staff itself.
- The swordsman answers every spell differently (outrun, cut, jump over, slide under), and the last spell is the one cut in half.
- A blade stops at the shield's surface. Work back from it: hand reach plus blade is about 5 studs.

## A long final battle

The user asked for "longer and dramatic, intense, both with ultimate skills, larger space, fast pace, more animation and skill". What was approved:

1. **Threat** (1 s): far apart, stillness, one coils.
2. **Range** (4 s): barrage, a run round it, shield, blinks. The stage is 50 studs long, and the fight uses its depth (x up to 15) and height.
3. **Clashes** (2 s): six collisions all over the field in 0.3 s steps, then a lock where neither gives.
4. **Turn** (4 s): one overpowers the other, then the reversal, ending with a throw across the stage.
5. **Ultimates** (5 s): the caster rises and builds for 4 s; the other answers with one stance, charge and one move.
6. **Freeze** (0.6 s) right after the deciding cut. Colour gone, nothing moves. Then the result.
7. **Last exchange** and finisher from the greatest height.
8. **Aftermath** (4 s): stillness, blade cleaned and sheathed, and the click releases the last cuts.

The same words from the user for an earlier version: "natural, go with the flow like a movie scene". Each beat starts in the pose the last one ended in.

Quiet moments make it dramatic. Fill the length with new situations, not more of the same hits. Every fighter needs a signature: a way of moving, one colour, one effect shape.

## More scenes to read

| Scene | File | Worth it for |
|---|---|---|
| Greatsword | `examples/training/sword/cinderfang_choreography.luau` | two-handed weight, thrown and caught blade |
| Spiked cleaver | `examples/training/cleaver/cleaver_choreography.luau` | brutal, heavy, spikes |
| Katana | `examples/training/katana/katana_choreography.luau` | draw cut, sheath, speed against stillness |
| Mage and swordsman | `examples/training/mage/mage_choreography.luau`, `final_choreo.luau` | caster poses, long battle |

`examples/training/mage/calc.py` works out distances of the staff and circles before anything is built, `wfilm.py` films a list of camera views in one go.

## Caster poses on a real player [code]

An ability script that has to pose a player without a clip can turn joints by hand: every frame in `RunService.PreSimulation` (after the Animator has written its poses) read each joint's `Transform` and `Lerp` it toward the wanted pose by a weight that goes 0 to 1 and back. Seen in the owner's own effect practice place. It is quick to write, plays only on the screen that runs it, and has to clean its weight up when the ability ends early. A clip is better for anything other players must see.

## Weapon conventions

Blade or shaft along +Y, edge along -X, origin at the right hand, checked with a picture after import (`meshes.md`). A weapon of a player Tool has its own `Grip`: see `weapon-holds-and-grips.md` before you reuse a pose from a fight scene on a player.
