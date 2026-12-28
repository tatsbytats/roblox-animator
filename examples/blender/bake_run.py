"""blender -b Avatar_Run.blend --python bake_run.py   writes export/run_frames.lua: part CFrames per frame in Roblox space"""
import bpy, os
from mathutils import Matrix
H = os.path.dirname(os.path.abspath(__file__)); sc = bpy.context.scene
C = Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, -1, 0, 0), (0, 0, 0, 1)))       # Blender world -> Roblox world
mid = {"Torso": (0, 3, 0), "Head": (0, 4.5, 0), "Left Arm": (-1.5, 3, 0), "Right Arm": (1.5, 3, 0), "Left Leg": (-.5, 1, 0), "Right Leg": (.5, 1, 0)}
L = []; first = None; worst = 0
for f in range(18):
    sc.frame_set(f); dg = bpy.context.evaluated_depsgraph_get(); row = []; flat = []
    for n, m in mid.items():
        M = C @ bpy.data.objects[n + "_MBlocky"].evaluated_get(dg).matrix_world @ Matrix.Translation(m)
        s = M.to_scale(); assert max(abs(v - 1) for v in s) < .01, (f, n, s)
        v = [M[0][3], M[1][3], M[2][3]] + [M[i][j] for i in range(3) for j in range(3)]; flat += v
        row.append('["%s"]={%s}' % (n, ",".join("%.4f" % x for x in v)))
    L.append("{" + ",".join(row) + "}")
    if f == 0: first = flat
    if f in (16, 17): print("LOOP", f, "max difference from frame 0:", round(max(abs(a - b) for a, b in zip(flat, first)), 4))
open(H + "/export/run_frames.lua", "w").write("{" + ",\n".join(L) + "}")
