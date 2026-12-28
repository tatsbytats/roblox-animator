# How weapons are held

Settle the hold first and show it. A whole set (12 to 25 clips) was built on a wrong hold once and thrown away.

## Order for a new weapon

1. Look at how the weapon is worn on the body (belt, thigh, back) and how it is really held (pictures).
2. Pose two or three holds, show them as pictures A, B, C.
3. Measure where the real grip is on the mesh.
4. Build idle, then everything else from that hold: walk, run, crouch, rise, fall, land, slide, dive, prone, crawl, tread, swim, attacks and their `Up` versions, draw, flourish.
5. Check every clip with the numbers in `ik-and-measuring.md`.

## Hands on the real grip

- The palm closes around the **gun's own pistol grip**, measured per gun on the mesh against the `RightHand` box. Offsets live in one table per gun (`Arsenal.OWN` in the shooter); the palm offset was -0.12 for guns except shotguns.
- Clip positions are then positions of the gun, not of the palm.
- Left hand: magazine, fore-end, foregrip or stock, different per gun (`FOREGRIP` table for AUG, P90, Vector, Uzi). In shared clips a script moves the left hand to the right place.
- The left palm belongs **to the gun**, but its wrist need not be rigid. Forcing the exact hand direction gave a 165 degree wrist.
- The floor figure needs the same offsets as the game. Its builder must load a fresh clone of the module, or it uses a cached one.

## Guns by family

| Family | Idle and walk | Aim | Run | Prone |
|---|---|---|---|---|
| Handguns (4, one shared set) | both hands, low before the right hip, muzzle down, head a little bowed | both fists punched out | both fists low at the right hip, swinging with the shoulders | on the elbows |
| Shotguns | low across the body, muzzle at the floor on the left | **from the hip**, stock under the elbow and past the body | clutched across the chest, muzzle high left | gun on its side for the double barrel |
| Snipers | across the body, muzzle high left, stock by the right hip | side-on, cheek on the stock | two-handed | bipod down, prone hold |
| Rifles | low ready, stock already in the shoulder, muzzle down | a lift from there | two-handed | on the elbows |
| SMGs | tighter, close to the chest, muzzle just under the eyes | shoulder | muzzle up | canted, or the long magazine stands in the ground |
| M249 | carried low, body leaning against the weight | **from the hip** | heavy, two-handed | bipod, left hand on the stock |

- **A stock must never come out of the back.** That is why shotguns and the M249 fire from the hip and why snipers stand side-on. Measure the stock's outline against chest **and** hips in every clip, also aiming up and down; more than 0.08 to 0.10 inside is visible.
- Every long gun keeps both hands in the slide and the dive. In the slide the body is turned 32 to 34 degrees so the muzzle stays level along the way. In the dive the gun is gathered to the chest, punched ahead in flight, then swings flat across the chest **before** the hands land.
- Handguns dive like empty hands. All handguns share one set: change the shared clips, never one gun.

## Melee by weapon

| Weapon | Hold |
|---|---|
| Combat knife | **reverse grip, low in front of the right thigh**, back of the hand forward, blade out of the bottom of the fist, down and outward. A fists-up forward grip was rejected |
| Karambit | upside down, ring round the finger, fist near the chin, forearm upright |
| Butterfly knife | forward grip at the waist, point at the enemy, free hand up |
| Kukri | low and crouched, chopping blade at the enemy |
| Katana | two hands in front |
| Sword (Breakwater) | side-on, blade low and out to the right |
| Fire axe | across the body, both hands |
| Sledgehammer | head hanging low in front, too heavy to hold up; every blow heaves it off the floor first |
| Bat | on the shoulder ("cooler") |
| Machete | across the chest, edge out |
| Tomahawk, crowbar, shovel, baton | one hand, own ready pose each |

- Heavy weapons in the slide and dive: the hand slides to the middle of the shaft (a `Handle` pose), so the head does not hit the floor.
- **Melee slides:** weapon hand tucked in at the chest just in front of the ribs, the other hand on the floor. One shared position for every weapon.
- **Long melee dives** with the weapon at the left hip like in a sheath, drawn again on the way up. Short knives keep their own dives.
- **Jumps** keep the idle hold.

## Elbows

- Low hold: elbows back beside the ribs, gun close to the body. Elbows pointing out gave jumps of 39 to 55 degrees a frame.
- Reaching up or ahead the elbows hang; low in front of the hip they point back.

## Where it is worn

The game hangs every melee weapon on the **left** hip or left thigh. The draw has to start there (`draws-reloads-melee.md`). Read the worn position from the game's table before posing.
