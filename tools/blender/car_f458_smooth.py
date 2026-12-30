"""Average the baked vertex occlusion of the 458 over welded neighbours, then export again. Run after car_f458.py."""
import bpy, os, sys, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')); bpy.ops.wm.open_mainfile(filepath=ROOT + '/art/f458.blend')
for o in bpy.data.objects:
    me = o.data; a = me.color_attributes.get('Color') if o.type == 'MESH' else None
    if a is None: continue
    n = len(me.loops); c = np.zeros(n * 4, np.float32); a.data.foreach_get('color', c); c = c.reshape(-1, 4)[:, 0]; li = np.zeros(n, np.int32); me.loops.foreach_get('vertex_index', li); v = np.zeros(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', v); v = v.reshape(-1, 3)
    _, w = np.unique(np.round(v / 0.0008).astype(np.int64), axis=0, return_inverse=True); w = w.ravel(); k = w.max() + 1; g = w[li]; cnt = np.bincount(g, minlength=k).astype(float); x = np.bincount(g, c, minlength=k) / np.maximum(cnt, 1)
    e = np.zeros(len(me.edges) * 2, np.int32); me.edges.foreach_get('vertices', e); e = w[e.reshape(-1, 2)]; e = e[e[:, 0] != e[:, 1]]; d = np.bincount(np.r_[e[:, 0], e[:, 1]], minlength=k)
    for _i in range(14): s = np.bincount(np.r_[e[:, 0], e[:, 1]], np.r_[x[e[:, 1]], x[e[:, 0]]], minlength=k); x = np.where(d > 0, 0.4 * x + 0.6 * s / np.maximum(d, 1), x)
    p = np.percentile(x[g], 88); x = 0.22 + 0.78 * np.clip(x / max(p, 1e-3), 0, 1) ** 0.6; y = np.clip(x, 0, 1)[g];     # shells lie close together in this model, so rescale to the open panels
    out = np.ones((n, 4), np.float32); out[:, :3] = y[:, None]; a.data.foreach_set('color', out.ravel()); print('AO', o.name, 'mean %.2f' % y.mean())
bpy.ops.wm.save_as_mainfile(filepath=ROOT + '/art/f458.blend', compress=True)
bpy.ops.export_scene.gltf(filepath=ROOT + '/assets/car/f458/car.glb', export_format='GLB', export_image_format='NONE', export_yup=True, export_apply=True, export_tangents=False, export_animations=False, export_vertex_color='ACTIVE', export_all_vertex_colors=False)
eye = Vector((-0.355, -0.26, 1.03))
for nm, (px, py) in {'dial': (483, 404), 'dial_l': (455, 404), 'dial_r': (512, 404), 'dial_t': (483, 376), 'scr_l': (400, 420), 'scr_l0': (380, 420), 'scr_r': (548, 420), 'scr_r1': (566, 420), 'scr_rt': (548, 404), 'scr_rb': (548, 436)}.items():
    f = np.tan(np.radians(64.5 / 2)); d = Vector(((px / 480 - 1) * 1.6 * f, 1, (1 - py / 300) * f)).normalized(); best = None
    for o in bpy.data.objects:
        if o.type != 'MESH' or o.name in ('Glass', 'SteeringWheel'): continue
        ok, p, nn, i = o.ray_cast(o.matrix_world.inverted() @ eye, d)
        if ok:
            q = o.matrix_world @ p; L = (q - eye).length
            if best is None or L < best[0]: best = (L, o.name, o.data.materials[o.data.polygons[i].material_index].name, [round(t, 3) for t in (q.x, q.z, -q.y)], [round(t, 2) for t in (nn.x, nn.z, -nn.y)])
    print('RAY', nm, best)
