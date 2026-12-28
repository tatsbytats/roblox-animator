# Lying, crawling, swimming

## Contents
Lying with a gun, lying with a melee weapon, crawling, the body that slides over the ground, swimming.

## Lying with a gun

- On the belly, up on the elbows, body slightly at an angle behind the gun, legs apart and flat, heels down. Head back so the eyes look ahead.
- Elbows on the ground, stock in the shoulder, barrel level. The gun is held by the grip, not by the magazine.
- `pronePose{}` and `proneGun()` in `2_clips.luau` build it: legs, hip turn, breath, look, and both arms solved to the gun with an elbow direction each. [code]
- Aim up is a second clip with the chest raised, mixed with the level one by how far up they look. Lying down the barrel only goes up, not down.
- Long guns need the reload brought down to the shoulders (`<Gun>ProneReload`).
- With a wall in front: `walls.md`. The body does not turn; the gun goes flat across.

## Lying with a melee weapon

The weapon lies **across** in front of him. It never points ahead. The user corrected this twice.

| Weapon | Hold |
|---|---|
| Bat, crowbar, shovel, baton | one hand near each end |
| Sledgehammer, fire axe | same, the left hand right under the head |
| Blades | right fist on the handle, blade lying across in front of him with the edge ahead, just ahead of the free hand. No hand on the blade |
| Tomahawk | one hand right under its head |
| Combat Knife | reverse grip, laid back along the forearm |
| Karambit | up on the elbow, the claw hanging beside the chin; in the crawl it claws its way ahead |

## Crawling

- Low crawl, one knee drawn up at a time, elbows walk. With a blade: right arm and left knee together, then the other pair. Speed 4 studs/s. [code]
- The planted fist, elbow or knee must go **back at the speed of the ground** while it carries weight, then lift, then reach. If nothing holds its place on the ground, the crawl looks like gliding. This fault is still in the approved clips and the user sees it (`open-items.md`). Check it with the same foot-slip measurement as a walk.
- With something long held at both ends, each end goes with its own arm.
- The hips stay low and roll to the side of the raised knee. The body snakes a little (yaw a few degrees), not up and down.

## The body that slid by itself

Players slid over the ground while lying still. Not the animation: `UpperTorso` and `LowerTorso` collide, the lying pose presses them into the ground, and physics pushes the character out sideways. [measured]

| Case | Studs per second |
|---|---|
| Lying still | 0.2 |
| Aiming | 1.2 |
| On a slope | up to 2.2 |
| After the fix | 0.00 |

The fix [code]: while lying, `CanCollide` off on both torso parts (checked again every step before the simulation), and an invisible box `LyingHull` of 1.5 x 0.6 x 2.2 studs, massless, without friction, welded above the ground to keep the body out of walls. It comes out in front over 0.3 s, so it is not born inside a wall. On death or respawn turn collision back on. `stepHull` in `examples/shooter/animation/live/MovementAnimations.luau`.

The same can happen with any pose that puts the torso near the ground: slides, dives, knock-downs.

## Swimming

- Only a handgun or a melee weapon can be out in the water. A long gun is put away on the way in and comes back on land; the server refuses its shots.
- The water surface is at the collar bones (3.3 studs above the feet), the body tipped 13 degrees when floating, flat when swimming.
- Clips per set: `Swim` and `Tread` (floating). `TreadLegs` moves only the legs, under aiming, blocking and reloading.
- Weapon in both hands on a shaft: breaststroke. A blade: front crawl with one arm. Handgun: the right hand stays above the water with the gun. Empty hands: front crawl.
- One stroke phase for the whole set, so changing weapon in mid stroke does not jump.
- Front crawl: hand in ahead, down and back under him, out at the hip, over the water with a high elbow. He rolls to the hand that goes in. Breaststroke: pulled in to the chest while the legs draw up, then the kick shoots it ahead and he glides.
- Floating: legs turning like a mixer, the free hand draws a flat eight just under the surface, a slow bob, a look to each side.

**Moving a weld throws the Humanoid out of the water** [measured]: moving any part of a held weapon (the shaft in the fist, a slide, a magazine) makes the Humanoid "get up", fall and swim again, about 0.1 s each time. Two answers, both used: stop writing the weld when it is already there (`FuzzyEq` with 0.004), and `stayAfloat`: `GettingUp` is switched off while the voxel at the chest is more than 0.4 water, and the state counts as swimming for 0.2 s longer.

Test in the middle of a deep pool. Near the edge the Humanoid climbs out and every result is about climbing.
