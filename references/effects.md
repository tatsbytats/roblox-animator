# Effects timed to animation

Two systems. **Mesh flipbooks** (`assets/mesh_fx/`) are the user's favourite and the default for weapon and magic fights: sharp shapes, rune circles, solid beams. **Particles** (`assets/fight_vfx.luau`) suit plain fist fights with dust and sparks; the next sections are about them.

## Mesh effects, step by step

1. The packs `Glint` and `Arcana` must be Folders in ReplicatedStorage. If they are missing, see `meshes.md`.
2. `fight.py frames Duel.luau Duel_frames.json` writes where every hand, blade and chest is.
3. Edit `Duel_fx.py`, run it, then `studio.py run Duel_vfx.luau`. That builds `ReplicatedStorage.DuelSceneVFX`. Repeat all three after any change to the fight.
4. `fight.py fxtest DuelScene` plays every frame and reports errors and the slowest frame (under 13 ms for 716 cues is what the final battle reached).
5. `fight.py view ...` and look.

`gcue.py` has the building blocks: `f.slash` (rides the weapon's real swing), `slash`, `line`, `burst`, `ring`, `streak`, `slam`, `blink`, `orb`, `beam`, `spire`, `twister`, `gather`, `ghosts`, `flash`, `light`, `rocks`, `lift`, `crack`, `blast`, `fang` (flying crescent), `aura`, `wings`, `seal` (magic circle), `crest` (the swordsman's circle), `shake`, `tone`. `final_battle_fx.py` shows all of them in use, act by act.

| Mesh | What it is |
|---|---|
| Glint: Slash Line Ring Burst Twister Gather Orb Sigil Beam Spire | 12 poses each, everyday hits and spells |
| Arcana: SealRim SealRunes SealWeb SealEye SealCrown SealGlow, CrestComb CrestBlades CrestSting | layers of the two magic circles, 6 poses that draw themselves |
| Arcana: Fang Aura Blast Wing Crack MoonL MoonR | the big moments |

Colours are `gold` (swordsman), `magic` (violet blue, mage), `moon`, `blue` (plain enemy), in `PALETTE` of `effects_engine.luau`. New shapes: add a function and a line in `SPEC` or `ARC` in `glint.py` or `arcana.py`, then upload. Switches on the scene: `Effects`, `CameraShake`, `ScreenTone`.

What the user said about effects: make them larger and quicker; "simple but cool"; no texture sheets unless asked, they draw those themselves. Shown the same battle with a torn, busy pack, they chose this clean version.

## Torn ink: large and intense

The user's newest wish (2026-12-23, from two pictures): cyan and crimson paint, ragged black edges, plates that break off. Offer it when they ask for intense, large or anime-like effects. Packs `Rupture` (TearShell, TearHeart, TearShard, TearChip: cone blast along +Z, about 10 studs at size 1) and `InkOrb` (InkFlame, InkBall: flat, always turned to the camera).

- `gcue.py`: `tear(t, at, out, size, color, heart)`, `inkorb(...)` for bolts, `inkaura(...)` for a flame standing behind a body. Add the packs with `gcue.PACKS = "Glint Arcana Rupture InkOrb"`.
- `intense_battle_fx.py` turns an existing cue list into this style: it enlarges each mesh by its kind and opens a cone at every heavy contact. Copy it for another fight.
- Two colours per blast, shell in the hitter's colour and pieces in the other one. Put the tip 1 to 2 studs behind the body that is hit, so the pose stays visible.
- Scaling a white-cored ball or beam up gives a white blob that hides the moment. Make balls smaller and give both a coloured core (`goldfire`, `magicfire`); let the torn cone carry the size.
- `write(..., palette={...})` recolours one scene only.
- Light and dark strokes are vertex colours that multiply with `Color` on Neon. These meshes need `DoubleSided` on; `fixpack` does it.
- One slow frame in `fxtest` may be Studio itself. Run it twice: a real cost stays at the same clip time.
- New shapes: `rupture.py OUTFOLDER` with a Python that has numpy (Blender's own does). Keep every mesh under 20,000 triangles; the script warns.

## The user's own texture sheets

When they supply flipbook sheets, show each on an oriented card and pick the frame from the clip time, not with a ParticleEmitter, so slow motion and seeking stay exact. Worked example: `examples/training/cleaver/cleaver_vfx.luau`. Large, but never over the pose.

## Particle effects

`assets/fight_vfx.luau` builds `ReplicatedStorage.<SCENE>VFX`: emitter templates, a `TimedEffects` module with the timing tables, and a client script that follows the attacker's animation clock. Set `SCENE`, then edit the tables.

| Table | Purpose |
|---|---|
| `EVENTS` | one-shots: `t`, `fx`, `scale`, and either `limb` + `on` (contact point) or `at` + `dir` (from the hips; `floor` for ground effects) |
| `WINDOWS` | sustained emitters on body parts between two times: dash aura, charge, tumble smoke, skid dust |
| `TRAILS` | ribbons on the torso in dashes and on the striking limb |
| `AFTERIMAGES` | times to leave a fading ghost of the attacker |

Templates: `HitLight`, `HitHeavy`, `Finisher`, `Slam`, `Land`, `DashBurst`, `DashAura`, `Charge`, `ChargeCore`, `Tumble`, `Skid`.

## Keeping the bodies readable

The first version of these effects was a white ball that hid both fighters. What fixed it:

- Put the big glow behind the bodies (`ZOffset` about -2) and only a small core in front.
- Emitter `Brightness` 1.2 to 1.6, tinted gold. At 3 or 4, with several additive layers, everything turns white.
- Give bright layers a black twin (`LightEmission` 0). The contrast reads as impact better than more light does.
- Match size to the hit: barrage hits small, heavy hits large, the finisher once.
- Afterimages keep the fighter's own colours at about 0.6 transparency. Neon copies merge into a yellow smear.
- A flash light of brightness 3 is plenty; 8 washes out the floor.

## Shape and timing

- An impact is a flash (0.12 to 0.17 s), then fast debris (0.25 to 0.45 s), then slower rings, then floor marks and smoke that linger.
- Grow fast and finish slowly: most of the size in the first tenth of the life.
- Reach of a particle is roughly Speed / (Drag x 0.69).
- `VelocityPerpendicular` cards need a tiny speed (0.01) to know which way to face.
- Fire an effect up to 0.03 s before the contact frame, since it takes a frame or two to become visible.

## Driving from the clock

Follow `track.TimePosition` rather than separate timers. Then looping, slow motion and seeking stay right. On a loop, clear leftovers. After a hitch, drop the missed events instead of firing them all together. Scale emitter `TimeScale` with playback speed.

## Checking

`python scripts/studio.py film sheet.png <SCENE> 0.78:0.08,1.03:0.07 --vfx --angle 12` poses the rigs, plays the effects due at each time, freezes them at the given age, takes the picture and cleans up. The tool throws away the first shots because textures draw blank the first time.

`ContentProvider:PreloadAsync` reported failure for textures that rendered perfectly well. Trust a picture, not that status.

The texture ids that came with these files were recorded from an effects gallery that does not name its authors, so they were taken out of this repository (every id is 0). Put in textures you have the right to use before you build the particle effects.

## Mesh flipbooks (one mesh per pose)

- A mesh that is parented only when its pose comes up appears some frames late, so whole poses go missing. Create every mesh once, parented, tiny and hidden inside the floor, then move and resize it into view. Set `RenderFidelity` to Precise in Edit mode.
- Pick the pose from the clip time and place all effects as a pure function of that time. Scrubbing and slow motion then stay exact.
- The slash mesh starts about 0.09 s before contact and is cut by the clip time, so its bright front is on the blade in the contact frame.
- Size of a flat card: what you want to see in studs divided by the share of the picture that is really drawn. Most sheets leave a wide empty border.
- Hide afterimages for their first 0.04 s, or they cover the fighter with their dark colour. Leave them out of stills: a jump in time puts them on top of the body.
- Vertex colours in an uploaded GLB multiply with `Color` and come out darker (gold turns red). Export props with white vertex colours and one mesh per colour, then set `Color` in Studio.
- Clean look the user asked for ("simple but cool"): dark ink, one colour, white-hot core, a faint see-through halo, and lots of empty air. One slash and one contact star per hit; floor rings, rocks and crossing cuts only on the big moments. Give each fighter one colour.
- An outline that shows from every side: turn the ink, edge and halo meshes inside out, make them slightly fatter than the core, and leave `DoubleSided` off.
- Aim a flat streak with two directions that are square to each other. If the second is not square to the first, a diagonal cut snaps level or upright, and only a filmed frame shows it.
- Give crossing cuts directions in the plane the viewer sees. Cuts that point at the camera all look like the same level line.
- Beams: scale width and length separately and grow the length over the first 0.1 s. A blocked beam is one beam to the blade plus two thinner ones that leave it.
- Count how many copies of each pose are on screen together and create exactly that many beforehand.

## Magic circles and ultimates
- Build a circle from separate flat layers (rim, rune band, star web, emblem, outer crown), each about 0.05-0.1 x size above the last. Turn neighbouring layers in opposite directions at different speeds, and draw them on one after another over 0.15-0.4 s. One flat texture spinning looks cheap.
- Line weight decides whether a circle looks drawn or printed: thick outer rim, medium inner figure, thin runes, about 3 : 2 : 1.
- Give each spell its own use of the same layers: large behind the caster, tilted in front as a shield, a row for lances, stacked overhead for a beam, flat under the whole stage for the ultimate.
- An ultimate needs a wind-up of several seconds (world darkens, stones lift, circles stack), a freeze (0.5-0.7 s, colour gone, nothing moves) right after the decisive cut, then the result. The freeze sells the size more than larger effects do.
- Keep rocks and debris outside the fallen fighter's silhouette, or the ending hides the loser.
- Film a large stage with one camera per moment, aimed at a stage point, not one fixed camera. Close-ups from 45-60 degrees show circles that are edge-on from the side.
- Screen tone and camera shake belong on the client only, fade with distance, and need an off switch.
- Impact effects above about 0.85 scale turn a weapon white if they sit on it. Move them past the contact point or make them smaller.
- Level slashes seen from the side are thin lines. Tilt them about 30 degrees.
- Large areas of ink read as black holes. For big shapes use a deep version of the colour instead of black.
- Coloured point lights hardly show in a bright place. Do not rely on them for mood; use `tone`.
- An effect in empty air at the climax looks like a mistake. Put it on the body that is hit.
- A comparison of two effect packs: build a second scene with another name, set the `Rival` attribute on both to the other's name so that only the nearer one shakes and tints the screen, and remove the loser when the user has chosen.

## Effects of the shooter that depend on an animation

- **Every effect is timed from the clip or from the same clock as the clip**, never from a second timer: aid props (`examples/shooter/effects/aid_props.luau`), melee swing trails, bullet-cutting arcs (`examples/shooter/animation/live/DeflectFX.luau`), muzzle flashes at the real `Muzzle` attachment.
- Bullet cut: one cut per bullet, a curved see-through fan with round edges along the blade's path, curved sparks, the two bullet halves flying on. No spinning guard, no bouncing bullet, no ball of light. The other players' screens read which cut plays from the playing track, so nothing extra is sent.
- Blood of living enemies: a few small dark green drops, no puddle, smoke or shards.
- Fire and smoke: many soft particle layers. Black smoke on the ground, mesh smoke and flipbook smoke were all rejected.
- Acid: a torn, see-through green comet with a tail, not a round ball, not glowing; a low smooth splash; a still puddle with light smoke; a spray is one unbroken jet.
- Energy effects: one hue in four shades (light, middle, deep, dark) with hard steps between them. One flat glow looks cheap.
- Death effect of players: `examples/shooter/effects/death_effect.luau`.

Effects without any animation belong to a VFX skill, not to this one.
