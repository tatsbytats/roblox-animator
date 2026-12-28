# Draws, firing, reloads, melee, first aid, throwing

## Contents
Rules for every one-shot, draws, the draw of each weapon, melee swings, cutting bullets, firing, reloads, moving gun parts, first aid, throwing.

Holds come first (`weapon-holds-and-grips.md`). Every one-shot starts and ends in the hold of its set, or it pops.

## Rules for every one-shot clip

- Priority `Action4`, not looped, upper body only when the legs must go on walking (leave the leg tracks out, do not key them at zero).
- The hit, the magazine click, the release: put a named marker in the clip at that time, and use the same number in the sound and effect scripts. One clock, never a second timer.
- Snap into a hit, then hold it. Nobody sees a strike that has no held frame.
- First frame matters: the game starts a draw with fade 0, so frame 0 has to be the grab pose already, not the idle. [code]
- Fists travel on curves of keys seen from the chest; the elbow follows from a pole. A blade that turns more than 180 degrees between two keys goes the wrong way round: add a key.
- Script a list of times as a table once (`{ time, value }`), also for hips, chest and feet. The body moves before the hands.

## Draws

The user's words: "more simple, lesser time of acting and also cool". The first set took up to 2 s each and was rejected. Now all 14 melee draws are 0.5 to 0.93 s, one single idea each. [code]

How the player script treats them: [code]
- A draw plays only while the player is calm: standing still, no aim, no block, no hit, no healing. Moving stops it with a fade of 0.12 s.
- Changing weapon stops the old one with a fade of 0.05 s.
- Open request (2026-12-28): the same draw clips also while running, unchanged. Not built in the copy in this repository.

Where they start: where the game shows the weapon being worn. Melee weapons are worn on the **left hip or thigh**. Three draws are made for that; eleven older ones still start at the right hip or the back and wait for the same change (`open-items.md`). Read the worn position from the game's own table before you write the first key, and show the worn weapon on the floor figure, so that the hand visibly reaches it.

The body that reaches the left thigh with the right hand [measured]: hips 0.52 to 0.60 studs down, pelvis pitch -3 and yaw 8, chest pitch -32 with yaw 42 and roll 14, head back up 8 and yaw -28, fist at (-0.78, 0.90, -0.62) in the chest's frame. Without the chest twist the arm is too short.

| Weapon | Its one move |
|---|---|
| Combat Knife | ripped off the left thigh, thrown up spinning to the right of the head (at least 0.6 studs clear of it), caught in the reverse grip |
| Butterfly Knife | snatched closed, thrown up with a flick, fans open in the air, caught open |
| Katana | left hand on the sheath, one flat cut out of it; ends like a T: sword arm out to the side, tip a little forward. The empty sheath stays on the hip |
| Karambit | one turn round the finger |
| Baton | off the belt, whipped open with one flick down beside him |
| Tomahawk | tossed once round in the fingers, caught while he sinks into the guard |
| Crowbar | one short arc, smacked into the left palm |
| Shovel | both hands on it and one short thrust straight ahead |
| Bat | one lazy arc and dropped on the shoulder, where it bounces once |
| Fire axe | torn off the back, slapped into the left hand |
| Sledgehammer | dragged round with the whole back and dropped in front, the head thuds down |
| Machete | ripped off, one hack across that ends where the guard begins |
| Kukri | up over the shoulder, one short chop that stops dead at the belly |

A thrown weapon: write the pose `Handle` (the weapon's turn in the hand) into the clip so the weapon leaves the fist and comes back, one steady spin from the opening hand to the closing hand. Check that the path stays clear of the head and that the spin ends in the grip, not near it. A butterfly knife opens round its hinge: turn the free half about the hinge point, not about its middle (`flip` in `examples/shooter/animation/2_clips.luau`).

Guns: handguns come out of the holster on the right thigh (grip locked, ripped straight up, muzzle snaps level at the ribs, second hand joins). Pump and double barrel end their draw with their own move (pump racked, barrels snapped shut). A gun draw takes about a third of a second.

After changing a draw's length, the draw sounds have to be moved to the new times. It is easy to forget, because they live in another script.

## Melee swings

- The hit lands 0.10 to 0.167 s after the click. Light blades faster (butterfly 0.067 s, one attack every 0.2 s), heavy ones slower (kukri 0.133 s, every 0.42 s). Damage timing is the server's: read it, do not invent it.
- Four attacks per weapon, each one starting where the last ended, so clicking fast looks like one flow. Different directions, not four times the same swing.
- Every weapon is its own character: baton quickest and precise, tomahawk slow and brutal with the whole body in every chop, bat with a swagger, sledgehammer heaved off the floor first, shovel swung flat, chopped and thrust like a spear, axe with the left hand sliding down the shaft for each blow, machete short hacks.
- Edge first: the cutting edge faces the way the weapon moves during the hit window. A script can set it: between the two hit keys take the edge from the direction of travel (`edges` in `2_clips.luau`).
- Weight: hips drop into the hit, shoulders lead, weapon follows, small overshoot, then the hold. A blow with only the arm in it is the most common fault.
- While moving, only arms and chest play the swing. Standing, the whole body.
- **No hit sound**: the user wants only the swing heard.
- The user tests melee himself. Check for script errors and numbers, do not film it.

## Cutting bullets with a sword (guard)

- One cut per bullet. Four cuts that chain: high left to low right, low right to low left, low left to high right, high right to high left; plus a heavy cut for big rounds and one for a broken guard.
- The cut is chosen and started about 0.03 s before the bullet arrives (`BULLET_LEAD`). [code]
- Shots 0.12 to 0.2 s apart have to flow into each other: start the next cut from the end of the last one, never from the guard.
- Rejected: spinning the sword in front, and bullets that bounce away. The model was a film scene of a swordsman cutting bullets.
- Other screens read which cut is playing from the replicated track. No extra remote is needed.

## Firing

- One clip per family, made for the **heaviest** kick. The game plays it weaker for lighter guns (`KICK` in `GunParts.luau`: Desert Eagle 1, Python 0.9, M1911 0.75, Glock 0.6). A track's weight can only make a pose weaker, not stronger. [code]
- A shot is fists back and up, elbows give, shoulders rock back, **eyes stay on the target**, then a slower return.
- Shotguns and the machine gun fire from the hip. The gun is thrown back along the hip, the muzzle climbs, the upper body catches itself.
- Bolt rifles: after the shot the right hand works the bolt while the rifle stays in the shoulder. The rifle is welded to that hand, so the clip carries the pose `Handle`, the turn that keeps the rifle still while the hand moves. The player script applies it to the weld.
- A pump is heard 0.28 s after the shot; the hand has to be there then.
- Bullets start at the muzzle and fly straight along the barrel. If they do not land on the crosshair, turn the gun, never bend the bullet.

## Reloads

One clock for every magazine reload, as shares of the length, so any reload time can be played by changing the speed: [code]

| Share | What happens |
|---|---|
| 0.20 | magazine out |
| 0.71 | new magazine in |
| 0.85 | bolt, slide or charging handle |

| Gun | Its own way |
|---|---|
| M4 | slaps the bolt release |
| AK | right hand pulls the bolt |
| SCAR, AUG, MP5 | left hand pulls the handle |
| P90 | magazine from above |
| Uzi | magazine through the grip |
| Pistols | up beside the face, slide ripped back over the top |
| Revolver | the left hand pushes the cylinder out, muzzle up and a slap on the rod drops the cases, muzzle down for six new rounds |
| Pump | shells one by one |
| Double barrel | breaks 62 degrees open, both shells at once |
| Machine gun | cover open, box changed, cover slammed, handle |

- Each reload needs a standing, a lying and (long guns) a lying-across version, with the same clock.
- The left hand goes to the magazine, to the pouch, back. The magazine is a part the script hides and shows at the same shares.
- The new magazine must be in the hand for the whole way from the pouch, or it looks like a trick.

## Moving gun parts

`examples/shooter/guns/GunParts.luau` moves trigger, slide, bolt, pump, magazine, shells, cylinder, cover and bipod from the same shares. It is a script, not tracks in the clip, so one clip serves several guns. Fold the bipod when the gun does not lie on the ground.

## First aid

Upper body only, over standing, walking, crouching, lying or floating legs. The fists land on the sounds. [code]

| | Length | Beats |
|---|---|---|
| Bandage | 2.5 s | roll from the right hip 0, winding 0.75 and 1.45, tape 2.15 |
| Medkit | 5.5 s | zip 0, wipe 1.32 and 2.09, spray 2.86, winding 4.51, tape 5.17 |

- Winding: both fists go round each other on small ellipses (`wound(a)` in `aid.part.luau`). One still arm and one circling hand looks fake.
- Start the winding slowly: at full speed at once a joint turned more than 76 degrees in a frame.
- Lying: the same paths carried down to the floor in front (`low(v)`); the medkit's lid needs room to open upward.
- Props (`effects/aid_props.luau`) use the same times. The weapon is put away before and drawn again after.

## Throwing

`ThrowAim` holds the wind-up as long as the button is down, `Throw` lets go at 0.1333 s (marker `Release`). Upper body only, left hand throws, right hand keeps the weapon low. The thing leaves the hand at the marker, not at the click. Nobody throws or swings lying down: the game takes them to a crouch first.

**Who says when it leaves the hand.** The server must not wait for a marker in the player's animation: a changed client could throw at once, and a clip without an id has no marker. In another game the server waits a fixed release time per item (0.233 s knife, 0.300 s spear), then checks again that the same person is alive and still holds the thing. Measured 0.246 and 0.317 s with the scheduler's delay. [Play] The clip is made to fit that number.
