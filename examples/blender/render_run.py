"""blender -b Avatar_Run.blend --python render_run.py -- <out folder>   four run frames, quick renderer"""
import bpy, sys
from mathutils import Vector
sc = bpy.context.scene; c = bpy.data.objects.new("RunCam", bpy.data.cameras.new("RunCam")); sc.collection.objects.link(c); c.data.lens = 60
p, t = Vector((-9, 10, 4.2)), Vector((0, 0, 2.5)); c.location = p; c.rotation_euler = (t - p).to_track_quat('-Z', 'Y').to_euler(); sc.camera = c
sc.render.engine = 'BLENDER_WORKBENCH'; d = sc.display.shading; d.light = 'STUDIO'; d.color_type = 'TEXTURE'; d.show_cavity = True
sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = 400, 450, 100
for f in (0, 4, 8, 12): sc.frame_set(f); sc.render.filepath = f"{sys.argv[-1]}/run_{f}.png"; bpy.ops.render.render(write_still=True)
