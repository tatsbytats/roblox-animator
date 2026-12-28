# python search.py Rifle SmgK ... : looks for the low hold of a gun family (K = kneeling) and prints the best numbers. Run it from this folder, Studio in Edit, env STUDIO. Reads only.
import os,sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../../../scripts"))
from studio import Studio
P=os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../2_clips.luau")
rd=lambda p: open(p,encoding="utf-8").read().replace("\r\n","\n")
head=rd(P).split("---------------------------------------------------------------- bake")[0]+"\n"+rd("lib.luau")+"\n"+rd("hold.luau")
S="{ x = 0.95, y = 3.05, z = -0.62, yaw = 66, pitch = -42, roll = 0, cx = -4, cy = -14, py = 0, slide = 0, ex = 0.75, ez = 0.15, lx = -0.8, ly = -0.4, lz = 0.2, ey = -0.8, df = -0.12, dy = -0.18 }"
K="{ x = 0.95, y = 2.3, z = -0.62, yaw = 66, pitch = -28, roll = 0, cx = -4, cy = -20, py = 0, slide = 0, ex = 0.75, ez = 0.15, lx = -0.8, ly = -0.4, lz = 0.2, ey = -0.8, df = -0.12, dy = -0.96 }"
JOBS={
 "Rifle":('"Rifle", { "SCARL", "AK47", "AUG" }, false, '+S+', { front = 3.5, pitch = -45, cy = -14, cx = -4 }, 900, 11'),
 "Smg":('"Smg", { "MP5", "Vector", "P90" }, false, '+S+', { front = 9, pitch = -45, cy = -14, cx = -4 }, 1300, 33'),
 "Sniper":('"Sniper", { "AWM", "BarrettM82" }, false, '+S.replace("-42","-30").replace("66","76")+', { front = 3.0, pitch = -34, cy = -12, cx = -3, low = 0.3 }, 1200, 13'),
 "Shotgun":('"Shotgun", { "Remington870", "DoubleBarrel" }, false, '+S+', { front = 3.5, pitch = -42, cy = -14, cx = -4 }, 1200, 14'),
 "Lmg":('"Lmg", { "M249" }, false, '+S+', { front = 3.5, pitch = -40, cy = -14, cx = -4 }, 1800, 15'),
 "RifleK":('"Rifle", { "M4A1", "AK47" }, true, '+K+', { front = 3.5, pitch = -32, cy = -18, cx = -5, low = 0.25 }, 1100, 16'),
 "ShotgunK":('"Shotgun", { "Remington870" }, true, '+K+', { front = 3.5, pitch = -30, cy = -18, cx = -5, low = 0.25 }, 1800, 17'),
 "SmgK":('"Smg", { "MP5", "Vector", "P90" }, true, '+K+', { front = 6, pitch = -34, cy = -18, cx = -5, low = 0.25 }, 1000, 21'),
 "SniperK":('"Sniper", { "AWM", "BarrettM82" }, true, '+K.replace("-28","-18").replace("66","78")+', { front = 3.5, pitch = -19, pw = 5, cy = -16, cx = -4, low = 0.2 }, 1300, 22'),
 "LmgK":('"Lmg", { "M249" }, true, '+K+', { front = 3.5, pitch = -30, cy = -18, cx = -5, low = 0.25 }, 1800, 23'),
}
s=Studio(os.environ.get("STUDIO")); s.need_edit()
for n in sys.argv[1:]:
    print(s.lua(head+"\n"+rd("search.luau").replace("--[[ARGS]]nil",JOBS[n]),"Edit",290),flush=True)
s.close()
