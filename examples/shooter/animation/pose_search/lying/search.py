# python search.py Rifle Smg ... : looks for the lying hold with the gun across and prints the best numbers. Run it from this folder, Studio in Edit, env STUDIO. Reads only.
import sys
from run import go
S="{ x = 0.45, y = 0.8, z = -1.62, yaw = 90, pitch = 0, roll = 0, cx = 0, back = 0.15, turn = 0, slide = 0, ex = 1, ey = -0.8, ez = -0.3, lx = -1, ly = -0.8, lz = 0 }"
J={"Rifle":'"Rifle", { "M4A1", "AK47", "SCARL" }, %s, { front = 1.85 }, 1100, 11',
"Smg":'"Smg", { "MP5" }, %s, { front = 1.85 }, 1500, 12',
"Sniper":'"Sniper", { "AWM", "BarrettM82", "SVD" }, %s, { front = 1.85 }, 1100, 13',
"Shotgun":'"Shotgun", { "Remington870", "DoubleBarrel" }, %s, { front = 1.85 }, 1200, 14',
"Lmg":'"Lmg", { "M249" }, %s, { front = 1.85 }, 1500, 15'}
if __name__=="__main__":
  for n in sys.argv[1:]: print(go(["hold.luau","search.luau"],{"--[[ARGS]]nil":J[n]%S}),flush=True)
