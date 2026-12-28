"""Effects for @NAME@. In this folder:
    python "@SKILL@/scripts/fight.py" frames @NAME@.luau @NAME@_frames.json
    python @NAME@_fx.py
    python "@SKILL@/scripts/studio.py" run @NAME@_vfx.luau      (Edit, after the fight is built)
A long example with ultimates, seals, a moon and screen tones: @SKILL@/assets/mesh_fx/final_battle_fx.py"""
import sys
sys.path.insert(0, "@SKILL@/assets/mesh_fx")
from gcue import *
f = Fight("@NAME@_frames.json")
# the dash
p = f(.63)["aHip"]; ring(.65, p, .8, .3); twister(.66, p, .6, .26, up=way(-1, .1)); ghosts("A", "gold", .77, .83, .90); streak(.72, p, f(.97)["aHip"])
# steel on the shaft: sparks to both sides, one short flash of light
q = f.tip(1.0, 2.6); f.slash(1.0, 1.35); burst(1.0, q, way(-.4, .5, 1), 1.5, .24); burst(1.0, q, way(.4, .3, -1), 1.1, .2, "magic"); light(1.0, q, 22, .7); shake(1.0, q, .2)
# the staff's answer
f.slash(1.43, 1.2, .2, "magic", "B")
# rising cut
q = f(1.70)["bChest"]; f.slash(1.70, 1.45); burst(1.70, q, way(.3, 1), 1.4, .22); flash(1.70); light(1.70, q, 18, .5); shake(1.70, q, .2)
# finisher: everything at once, bigger than all before
gather(2.0, 1.0, .33, "gold", f(2.2)["aGrip"])
q = f(2.33)["bChest"]; f.slash(2.33, 1.9, .28); line(2.33, q, way(1, .12, .5), 2.4, .34, thick=1.1); burst(2.34, q, way(1, .3), 2.2, .28); flash(2.33, "B", .1); light(2.33, q, 28, .9); shake(2.33, q, .5)
tone(2.33, .12, "#fff3d0", -.7, .5, 0, 0, .06); ring(2.33, f(2.33)["aHip"], 1.3, .4)
streak(2.50, f(2.50)["bHip"], f(2.80)["bHip"], "gold", .8, .32)
slam(2.83, f(2.83)["bHip"], .9, stones=6)
write("@NAME@Scene", "@NAME@_vfx.luau")
