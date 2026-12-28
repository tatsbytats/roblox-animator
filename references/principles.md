# The 12 principles on rigid parts

1. **Squash and stretch:** the pose does it, since parts cannot. Hips drop about 0.9 studs on a landing, the body goes long on launch, the chest shifts up and down by up to 0.1.
2. **Anticipation:** coil before every jump, dash and hit. 0.1 s or more before a big one. A jump has only 0.05 s, because Roblox launches the body on the first frame.
3. **Staging:** check the silhouette from the side and from behind, where the player's camera is. Keep arms 5 to 9 degrees off the body so there is air between them.
4. **Pose to pose:** name the key poses, spline between them, then bake.
5. **Follow through and overlap:** hips, chest, head, shoulder, elbow, wrist each start a little later than the one before. A weapon follows last.
6. **Slow in, slow out:** flat curves at extremes. Fast hits arrive accelerating, then stop.
7. **Arcs:** hands cross inward on the way forward, feet follow a curve, blades follow a circle and never a straight line between two keys.
8. **Secondary action:** breathing, wrist drag, a gaze that stays level while the body turns.
9. **Timing:** a hit takes 2 to 4 frames, its recovery half a second.
10. **Exaggeration:** push lean and stride past the reference, then check that it still reads.
11. **Solid drawing:** weight over the planted foot, no knees or elbows bending backwards, no wrist past what a wrist can do.
12. **Appeal:** an idle is not symmetrical. Weight on one leg, feet turned out, hips and shoulders tilted against each other.

## What makes it look strong

- **Fast in, stop, slow out.** Ease into a hit, hold both bodies almost still for 0.1 to 0.2 s, then release. Without the hold a hit is a touch.
- **The one who is hit does the acting.** Head and chest snap away, the limbs trail toward the attacker, then the whole body follows.
- **Hips lead** and the arms share the legs' beat. Arms peak when the legs are widest.
- **Contrast makes size.** A second of stillness before the big moment does more than another explosion.
- **Save the biggest for last.** Small hits in a run of blows, one long hold for the finisher.
- **Weight:** let a heavy thing sink a frame after the landing, let the muzzle dip after the hands, let the head arrive late. In a script use a damped spring for chest, head and gun.
- **Alive when standing:** slow breathing, the weapon follows late, the eyes go first and the neck after them, a small shift of weight. A body that is only shaken looks broken.
- **Effects cannot rescue a weak pose.** Fix the pose first.

## When something looks wrong

| It looks | Look at |
|---|---|
| ugly, off tempo | arms late against the legs (measure it) |
| weak, soft | hip sway, loose wrists, trailing arms, no hold on the hit |
| floaty | no compression after contact, too long in the air, body moving at a constant speed |
| stiff | everything starts and stops on the same frame; no overlap; upper body frozen over moving legs |
| robotic in a cutscene | in-game clips faded into each other. Make the move for its moment |
| gliding | planted feet or hands move over the ground |
| bouncy | legs too short for the speed. Let the foot slip a little instead of hopping |
| twitch in one frame | a joint turned more than about 60 degrees between two keys (see `ik-and-measuring.md`) |
| fake weight | heavy weapon follows the hand at once and stops at once |
