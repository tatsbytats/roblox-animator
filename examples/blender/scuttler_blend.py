"""blender -b -P scuttler_blend.py -- FOLDER [--shots DIR]
Builds FOLDER/Scuttler.blend from scuttler_shape.json: the game's own Scuttler, every moving part on its own bone, six feet to drag (IK), four poses as actions.
If scuttler_moves.json is there too, the moves the game gave it become actions as well. --shots: a 1024 still of every pose. Prints CHECK lines: gaps at the joints, feet through the ground, parts through each other."""
import bpy, json, math, os, sys, time
from mathutils import Matrix, Vector, Quaternion
from mathutils.bvhtree import BVHTree
arg = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SHOTS = arg.pop(arg.index("--shots") + 1) if "--shots" in arg else None
arg = [a for a in arg if a != "--shots"]; D = arg[0]
shape = json.load(open(os.path.join(D, "scuttler_shape.json"))); mv = os.path.join(D, "scuttler_moves.json"); moves = json.load(open(mv)) if os.path.exists(mv) else {}
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; sc.render.fps = 30; sc.unit_settings.system = "NONE"          # 1 unit = 1 stud
A = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1))); Ai = A.inverted()          # Roblox is y up and looks along -z; Blender is z up. It looks along +y here
def B(c): return A @ Matrix(((c[3], c[4], c[5], c[0]), (c[6], c[7], c[8], c[1]), (c[9], c[10], c[11], c[2]), (0, 0, 0, 1))) @ Ai
P = {p["name"]: p for p in shape["parts"]}; base = shape["base"]; meshed = [n for n in P if "v" in P[n]]
J = {j["b"]: j for j in shape["joints"] if j.get("c0") and j["b"] != base}                                # what turns on what
weld = {}                                                                                               # a part that is only glued on rides on the bone of the part it is glued to
for j in shape["joints"]:
    if not j.get("c0") and j.get("a") and j.get("b"): n, on = (j["b"], j["a"]) if j["b"] not in J and j["b"] != base else (j["a"], j["b"]); weld[n] = on
def bone_of(n):
    while n in weld and n not in J: n = weld[n]
    return "Root" if n == base else n
rest = {n: B(p["at"]) for n, p in P.items()}
local = {n: [A.to_3x3() @ Vector(v) for v in P[n]["v"]] for n in meshed}
low = min((rest[n] @ v).z for n in meshed for v in local[n]); rest = {n: Matrix.Translation((0, 0, -low)) @ m for n, m in rest.items()}          # stands on z = 0
def joint(n): return (rest[J[n]["a"]] @ B(J[n]["c0"])).translation
def lowest(n):
    w = [rest[n] @ v for v in local[n]]; m = min(v.z for v in w); w = [v for v in w if v.z < m + .03]; return sum(w, Vector()) / len(w)
LEGS = [n[5:] for n in P if n.startswith("Thigh")]; tip = {l: lowest("Shin" + l) for l in LEGS}          # R_1 .. L_3, 1 is the front

# ---- paint
def srgb(x): return x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4
mats = {}
def material(c, neon):
    k = "%s_%02X%02X%02X" % ("Glow" if neon else "Paint", *[round(min(max(x, 0), 1) * 255) for x in c])
    if k not in mats:
        m = bpy.data.materials.new(k); m.use_nodes = True; b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"); col = (*[srgb(x) for x in c], 1)
        b.inputs["Base Color"].default_value = col; b.inputs["Roughness"].default_value = .55; m.diffuse_color = col
        if neon: b.inputs["Emission Color"].default_value = col; b.inputs["Emission Strength"].default_value = 1.5
        mats[k] = m
    return mats[k]

# ---- the rig: a bone per moving part with its head on the game's joint, and handles for the feet
def collection(name, hide=False):
    c = bpy.data.collections.new(name); sc.collection.children.link(c)
    if hide: c.hide_render = True; bpy.context.view_layer.layer_collection.children[name].exclude = True
    return c
parts, extra = collection("Scuttler"), collection("Handle shapes", True)
arm = bpy.data.objects.new("Scuttler", bpy.data.armatures.new("ScuttlerRig")); parts.objects.link(arm); bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode="EDIT")
E = arm.data.edit_bones; turning = [n for n in P if n in J]
def bone(name, head, tail, parent=None, side=None):
    b = E.new(name); b.head, b.tail = head, tail; b.parent = E[parent] if parent else None
    b.align_roll(side.cross(b.tail - b.head) if side else Vector((0, 0, 1))); return b
bone("Root", Vector(), Vector((0, 1.5, 0)))
todo = list(turning); pole = {}
while todo:
    for n in list(todo):
        if J[n]["a"] in todo: continue
        at = joint(n); to = rest[n].translation; way = to - at; side = None
        if n.startswith("Thigh"): l = n[5:]; end = joint("Shin" + l); side = (tip[l] - at).cross(end - at).normalized()
        elif n.startswith("Shin"): l = n[4:]; end = tip[l]; hip = joint("Thigh" + l); side = (end - hip).cross(at - hip).normalized()
        elif n.startswith("Arm"): end = joint(next(k for k in J if J[k]["a"] == n))
        else: end = at + (way * 1.9 if way.length > .15 else Vector((0, .6, 0)))
        bone(n, at, end, bone_of(J[n]["a"]), side); todo.remove(n)
for l in LEGS:
    hip, knee = joint("Thigh" + l), joint("Shin" + l); d = (tip[l] - hip).normalized(); out = (knee - hip) - d * (knee - hip).dot(d); pole[l] = knee + out.normalized() * 2.5
    bone("Foot" + l, tip[l], tip[l] + Vector((0, .6, 0)), "Root"); bone("Knee" + l, pole[l], pole[l] + Vector((0, .4, 0)), "Body")
bpy.ops.object.mode_set(mode="OBJECT"); bones = arm.data.bones; pb = arm.pose.bones; R0 = {b.name: b.matrix_local.copy() for b in bones}
def ring(name, r, flat):
    me = bpy.data.meshes.new(name); v, e = [], []
    for k in range(1 if flat else 3):
        for i in range(24): a = math.tau * i / 24; c, s = r * math.cos(a), r * math.sin(a); v.append([(c, s, 0), (c, 0, s), (0, c, s)][k]); e.append((k * 24 + i, k * 24 + (i + 1) % 24))
    me.from_pydata(v, e, []); o = bpy.data.objects.new(name, me); extra.objects.link(o); return o
ball, dot, floor = ring("Shape_Foot", .55, False), ring("Shape_Knee", .2, False), ring("Shape_Root", 5, True)
group = {k: arm.data.collections.new(k) for k in ("Parts", "Feet", "Knee aims")}
for b in pb:
    b.rotation_mode = "QUATERNION"; n = b.name; foot, aim = n.startswith("Foot"), n.startswith("Knee")
    group["Feet" if foot else "Knee aims" if aim else "Parts"].assign(b.bone); b.color.palette = "THEME09" if foot else "THEME04" if aim else "THEME01" if n == "Root" else "DEFAULT"
    b.bone.use_deform = not (foot or aim or n == "Root")
    if n not in ("Root", "Body") and not foot and not aim: b.lock_location = (True,) * 3                    # so no part can be pulled off by hand
    if foot or aim or n == "Root": b.custom_shape = ball if foot else dot if aim else floor; b.use_custom_shape_bone_size = False
def angle(l):          # the turn at which the knee aim leaves the leg as it was built
    t, s = bones["Thigh" + l], bones["Shin" + l]; ax = t.tail_local - t.head_local; n = (s.tail_local - t.head_local).cross(pole[l] - t.head_local).cross(ax); x = t.matrix_local.col[0].to_3d()
    a = x.angle(n); return -a if x.cross(n).angle(ax) < 1 else a
arm["Feet hold"] = 1.0; arm.id_properties_ui("Feet hold").update(min=0.0, max=1.0, description="1: the legs follow the Foot handles. 0: turn Thigh and Shin by hand")
for l in LEGS:
    c = pb["Shin" + l].constraints.new("IK"); c.name = "Foot"; c.target = c.pole_target = arm; c.subtarget, c.pole_subtarget = "Foot" + l, "Knee" + l; c.chain_count = 2; c.use_stretch = False; c.pole_angle = angle(l); c.iterations = 200
    dr = c.driver_add("influence").driver; dr.type = "AVERAGE"; v = dr.variables.new(); v.targets[0].id = arm; v.targets[0].data_path = '["Feet hold"]'

# ---- the parts
for n in meshed:
    p = P[n]; me = bpy.data.meshes.new(n); f = [list(t) for t in p["f"]]
    if sum(local[n][a].dot(local[n][b].cross(local[n][c])) for a, b, c in f) < 0: f = [t[::-1] for t in f]
    me.from_pydata([tuple(v) for v in local[n]], [], f); white = all(min(c) > .985 for c in p["c"]); neon = p["material"] == "Neon"; slot = {}
    for poly, c in zip(me.polygons, p["c"]):
        m = material(p["color"] if white else [x * y for x, y in zip(c, p["color"])], neon)
        if m.name not in slot: slot[m.name] = len(slot); me.materials.append(m)
        poly.material_index = slot[m.name]; poly.use_smooth = False
    me.validate(); o = bpy.data.objects.new(n, me); parts.objects.link(o); o.parent = arm; o.matrix_world = rest[n]; o.lock_location = o.lock_rotation = o.lock_scale = (True,) * 3
    o.vertex_groups.new(name=bone_of(n)).add(range(len(me.vertices)), 1, "REPLACE"); o.modifiers.new("Rig", "ARMATURE").object = arm
view = bpy.context.view_layer

# ---- poses. Turns are (nose up, to its left, onto its right side) in degrees; feet are how far a foot stands from where it was built
def turn(t): x, z, y = [math.radians(a) for a in t]; return Matrix.Rotation(z, 3, "Z") @ Matrix.Rotation(x, 3, "X") @ Matrix.Rotation(y, 3, "Y")
def action(name): act = bpy.data.actions.new(name); arm.animation_data_create(); arm.animation_data.action = act; act.use_fake_user = True; return act
def key(f, names=None):
    for b in pb:
        if names is None or b.name in names: b.keyframe_insert("location", frame=f, group=b.name); b.keyframe_insert("rotation_quaternion", frame=f, group=b.name)
def clear():
    for b in pb: b.matrix_basis = Matrix()
def both(d):          # R as given, L its mirror
    return {**{k + "R": v for k, v in d.items()}, **{k + "L": (v[0], -v[1], -v[2]) for k, v in d.items()}}
WIDE = {"1": (.35, .45), "2": (.35, 0), "3": (.35, -.45)}          # the game stands it this much wider than it was built
def stand(more={}):
    o = {}
    for l in LEGS: s = 1 if l[0] == "R" else -1; w = WIDE[l[-1]]; m = more.get(l, more.get(l[-1], (0, 0, 0))); o[l] = Vector((s * (w[0] + m[0]), w[1] + m[1], m[2]))
    return o
POSES = {
    "Stand": dict(body=(0, 0, 0), lean=(1, 0, 0), turns={**both({"Arm": (4, -6, 0), "Claw": (2, 2, 0), "Pincer": (0, 14, 0)}), "Turret": (2, 10, 0)}, feet=stand()),
    "Lunge": dict(body=(0, 2.1, -.3), lean=(-7, 5, 3), turns={"ArmR": (10, 14, 0), "ClawR": (2, 4, 0), "PincerR": (0, 34, 0), "ArmL": (36, 2, 0), "ClawL": (12, 20, 0), "PincerL": (0, -40, 0), "Turret": (7, -5, 0)}, feet=stand({"R_1": (.3, 1.7, 0), "L_1": (.7, .5, 0), "R_2": (.3, .6, 0), "L_2": (.3, 1.2, 0), "R_3": (-.1, -.6, 0), "L_3": (-.1, .2, 0)})),
    "Claws up": dict(body=(0, -.8, .3), lean=(12, 0, 0), turns={**both({"Arm": (44, -6, 0), "Claw": (18, -20, 0), "Pincer": (0, 44, 0)}), "Turret": (-7, 0, 0)}, feet=stand({"1": (.9, -.9, 0), "2": (.4, -.5, 0), "3": (.2, -.6, 0)})),
    "Leap": dict(body=(0, 1.0, 4.4), lean=(17, 0, 6), turns={**both({"Arm": (18, 0, 0), "Claw": (4, -4, 0), "Pincer": (0, 42, 0)}), "Turret": (-13, 0, 0)}, feet=stand({"1": (1.0, -.2, 3.9), "2": (.5, -.4, 2.9), "R_3": (-1.2, -1.3, 2.9), "L_3": (-1.3, -1.0, 3.4)})),
}
for name, q in POSES.items():
    action(name); clear(); arm["Feet hold"] = 1.0
    b = pb["Body"]; M = R0["Body"].to_3x3(); b.matrix_basis = Matrix.Translation(M.inverted() @ Vector(q["body"])) @ (M.inverted() @ turn(q["lean"]) @ M).to_4x4()
    for n, t in q["turns"].items(): M = R0[n].to_3x3(); pb[n].rotation_quaternion = (M.inverted() @ turn(t) @ M).to_quaternion()
    for l, v in q["feet"].items(): pb["Foot" + l].location = R0["Foot" + l].to_3x3().inverted() @ v
    key(1); arm.keyframe_insert('["Feet hold"]', frame=1)
# ---- the moves the game gave it: every part as it was, the Foot handles go along so the feet can be taken over
order = ["Root"] + [b.name for b in bones if b.name in J]
for name, was in moves.items():
    was = {n: [B(c) for c in v] for n, v in was.items() if v and n in rest}; N = min(len(v) for v in was.values()); lead = base if base in was else "Body"
    if base not in was: was[base] = [m @ rest["Body"].inverted() @ rest[base] for m in was["Body"]]
    a = was[base][0]; y = a.to_3x3() @ Vector((0, 1, 0)); org = Matrix.Translation(rest[base].translation) @ Matrix.Rotation(math.atan2(y.x, y.y), 4, "Z") @ Matrix.Translation(-a.translation)
    action(name); clear(); arm["Feet hold"] = 0.0; arm.keyframe_insert('["Feet hold"]', frame=1); last = {}
    for f in range(N):
        W = {"Root": R0["Root"]}
        for n in order:
            if n != "Root": W[n] = org @ was[n][f] @ rest[n].inverted() @ R0[n] if n in was else W[bones[n].parent.name] @ R0[bones[n].parent.name].inverted() @ R0[n]
        for l in LEGS: W["Foot" + l] = Matrix.Translation((W["Shin" + l] @ R0["Shin" + l].inverted() @ tip[l]) - tip[l]) @ R0["Foot" + l]
        for n, m in W.items():
            up = bones[n].parent; k = R0[n].inverted() @ (R0[up.name] @ W[up.name].inverted() @ m if up else m); t, r, _ = k.decompose()
            if n in last: r.make_compatible(last[n])
            last[n] = r; pb[n].location, pb[n].rotation_quaternion = t, r
        key(f + 1, W)
    key(1, ["Knee" + l for l in LEGS]); print("MOVE", name, N, "frames")

# ---- light, camera, save
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN")); sun.data.energy = 3.2; sun.data.angle = .02; sun.rotation_euler = (math.radians(-48), math.radians(12), math.radians(-25)); sc.collection.objects.link(sun)
w = bpy.data.worlds.new("Sky"); sc.world = w; w.use_nodes = True; bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND"); bg.inputs[0].default_value = (.42, .58, .85, 1); bg.inputs[1].default_value = .7
cam = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera")); sc.collection.objects.link(cam); cam.data.lens = 50; sc.camera = cam
def look(at, frm): cam.location = frm; cam.rotation_euler = (Vector(at) - Vector(frm)).to_track_quat("-Z", "Y").to_euler()
look((0, 1, 3.4), (13, 22, 7)); sc.render.resolution_x = sc.render.resolution_y = 1024; sc.view_settings.view_transform = "Standard"
for e in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
    try: sc.render.engine = e; break
    except TypeError: pass
sc.eevee.taa_render_samples = 16; arm.data.display_type = "STICK"; arm.show_in_front = True; sc.frame_start = 1
def show(name): clear(); act = bpy.data.actions[name]; arm.animation_data.action = act; sc.frame_end = max(1, int(act.frame_range[1])); sc.frame_set(1); view.update()
show("Stand"); bpy.ops.object.select_all(action="DESELECT"); arm.select_set(True); view.objects.active = arm
out = os.path.join(D, "Scuttler.blend")
if os.path.exists(out): os.rename(out, out[:-6] + time.strftime("_before_%m%d_%H%M%S.blend"))          # never over a file somebody may have posed
bpy.ops.wm.save_as_mainfile(filepath=out, compress=True); print("SAVED", out, len(meshed), "parts", sum(len(P[n]["f"]) for n in meshed), "triangles", len(mats), "colours", len(bones), "bones", [a.name for a in bpy.data.actions])

# ---- checks, on the finished shapes
def tree(n, dg): o = bpy.data.objects[n].evaluated_get(dg); me = o.to_mesh(); v = [o.matrix_world @ x.co for x in me.vertices]; t = BVHTree.FromPolygons(v, [tuple(p.vertices) for p in me.polygons]); o.to_mesh_clear(); return v, t
def touching(ts):
    o = {}; ns = list(ts)
    for i, a in enumerate(ns):
        for b in ns[i + 1:]:
            k = len(ts[a][1].overlap(ts[b][1]))
            if k: o[(a, b)] = k
    return o
def near(a, b): a, b = bone_of(a), bone_of(b); return a == b or (a in J and bone_of(J[a]["a"]) == b) or (b in J and bone_of(J[b]["a"]) == a)
def state(): view.update(); dg = bpy.context.evaluated_depsgraph_get(); ts = {n: tree(n, dg) for n in meshed}; return dg, ts, touching(ts)
arm.animation_data.action = None; clear(); arm["Feet hold"] = 1.0; dg, ts, built = state()
print("CHECK as built: parts moved by the rig at rest", round(max((a - rest[n] @ b).length for n in meshed for a, b in zip(ts[n][0], local[n])), 5), "| already touching:", [f"{a}/{b}" for a, b in built if not near(a, b)])
for name in [*POSES, *moves]:
    show(name)
    for f in range(1, sc.frame_end + 1, max(1, sc.frame_end // 12)):
        sc.frame_set(f); dg, ts, now = state(); pose = arm.evaluated_get(dg).pose.bones; gap = 0
        def moved(n, p): return pose[bone_of(n)].matrix @ R0[bone_of(n)].inverted() @ p
        for n in J: gap = gap if J[n]["a"] == base else max(gap, (moved(J[n]["a"], joint(n)) - moved(n, joint(n))).length)
        miss = max((moved("Shin" + l, tip[l]) - pose["Foot" + l].head).length for l in LEGS)
        new = {f"{a}/{b}": k for (a, b), k in now.items() if not near(a, b) and (a, b) not in built}
        print(f"CHECK {name} {f}: widest gap at a joint {gap:.4f} | foot off its handle {miss:.4f} | lowest point {min(v.z for n in meshed for v in ts[n][0]):.3f} | newly through each other: {new or 'none'}")
if SHOTS:
    os.makedirs(SHOTS, exist_ok=True); g = bpy.data.meshes.new("Ground"); g.from_pydata([(-60, -60, 0), (60, -60, 0), (60, 60, 0), (-60, 60, 0)], [], [(0, 1, 2, 3)]); g.materials.append(material((.80, .72, .58), False)); sc.collection.objects.link(bpy.data.objects.new("Ground", g))
    for name in POSES:
        show(name); up = 2 if name == "Leap" else 0; look((0, 1, 3.4 + up), (13, 22, 7 + up * .5)); sc.render.filepath = os.path.join(SHOTS, "scuttler_" + name.lower().replace(" ", "_") + ".png"); bpy.ops.render.render(write_still=True); print("SHOT", sc.render.filepath)
