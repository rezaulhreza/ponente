"""Prepare the Ferrari 458 Italia for the game: named material slots, separate wheels and steering wheel,
ambient occlusion baked into vertex colours, number plate. Reads local/f458/source.glb, writes assets/car/f458/car.glb."""
import bpy, bmesh, os, sys, json, math, time
import numpy as np
from mathutils import Matrix, Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import ROOT, reset
OUT = ROOT + '/assets/car/f458'; T = time.time(); reset(); bpy.ops.import_scene.gltf(filepath=ROOT + '/local/f458/source.glb'); O = bpy.data.objects
W = {o.name: o.matrix_world.copy() for o in O}; P = {o.name: (o.parent.name if o.parent else '') for o in O}
def tris(o): return sum(len(p.vertices) - 2 for p in o.data.polygons)
def slot(o, name):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name); o.data.materials.clear(); o.data.materials.append(m); o.data.polygons.foreach_set('material_index', [0] * len(o.data.polygons))
def bake(o): o.data.transform(W[o.name]); o.parent = None; o.matrix_world = Matrix.Identity(4)
def join(l, name, piv=None):
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in l]; bpy.context.view_layer.objects.active = l[0]
    if len(l) > 1: bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active; o.name = name; o.data.name = name
    if piv is not None: o.data.transform(Matrix.Translation(-piv)); o.matrix_world = Matrix.Translation(piv)
    return o
base = lambda n: n.split('.')[0]
for o in O:
    if o.type == 'MESH':
        o.data = o.data.copy()
        while len(o.data.uv_layers) < 1: o.data.uv_layers.new(name='UVMap')
        for i, u in enumerate(o.data.uv_layers): u.name = 'UVMap' if i == 0 else 'UV%d' % i
info = {}; done = []
WM = {'tire': 'Tyre', 'brake': 'Disc', 'centre': 'Badge', 'nuts': 'Nuts', 'wheel': 'Rim', 'rim_': 'RimFace'}
for tag in ('fl', 'fr', 'rl', 'rr'):
    hub = W['wheel_' + tag].translation.copy(); parts = []; discs = []
    for o in [q for q in O if q.type == 'MESH' and P.get(q.name) == 'wheel_' + tag]:
        k = next(v for a, v in WM.items() if o.name.startswith(a)); bake(o); slot(o, k); (discs if k == 'Disc' else parts).append(o)
    w = join(parts, 'Wheel_' + tag.upper(), hub); d = join(discs, 'Brake_' + tag.upper(), hub); done += [w, d]
    r = max(math.hypot(v.co.y, v.co.z) for v in w.data.vertices); info[tag] = dict(hub=[round(v, 4) for v in (hub.x, hub.z, -hub.y)], r=round(r, 4), tris=tris(w) + tris(d))
SM = {'steering_carbon': 'Carbon', 'steering_centre': 'Badge', 'steering_column': 'Plastic', 'steering_leather': 'Leather', 'steering_metal': 'Metal', 'steering_red_lights': 'Button', 'steering_trim': 'Stitch'}
hub = W['steering_wheel'].translation.copy(); st = [q for q in O if q.type == 'MESH' and P.get(q.name) == 'steering_wheel']
rim = next(q for q in st if q.name.startswith('steering_leather')); v = np.array([W[rim.name] @ q.co for q in rim.data.vertices]); c = v.mean(0); n = np.linalg.svd(v - c, full_matrices=False)[2][2]; n = n if n[1] < 0 else -n   # towards the driver (Blender -Y is backwards)
info['steer'] = dict(pos=[round(float(q), 4) for q in (hub.x, hub.z, -hub.y)], axis=[round(float(q), 4) for q in (n[0], n[2], -n[1])], rim=[round(float(q), 3) for q in (c[0], c[2], -c[1])])
for o in st: bake(o); slot(o, SM[base(o.name)])
col = [o for o in st if base(o.name) == 'steering_column']; done.append(join([o for o in st if o not in col], 'SteeringWheel', hub)); done.append(join(col, 'Column'))
MM = {'trim': ('Interior', 'Stitch'), 'lights_red': ('Lamps', 'Tail'), 'plastic_gray': ('Body', 'Grey'), 'metal': ('Body', 'Metal'), 'lights': ('Lamps', 'Projector'), 'leds': ('Lamps', 'Led'), 'leather': ('Interior', 'Leather'),
      'interior_light': ('Body', 'Black'), 'grills': ('Body', 'Grille'), 'glass': ('Glass', 'Glass'), 'chrome': ('Body', 'Chrome'), 'carpet': ('Interior', 'Carpet'), 'carbon_fibre_trim': ('Interior', 'Carbon'), 'carbon fibre': ('Interior', 'Carbon'),
      'brakes': ('Lamps', 'Brakelight'), 'interior_dark': ('Body', 'Dark'), 'body': ('Body', 'Paint'), 'blue': ('Interior', 'Blue'), 'wipers': ('Body', 'Rubber'), 'yellow_trim': ('Body', 'Badge')}
G = {}
for o in [q for q in O if q.type == 'MESH' and P.get(q.name) == 'main']:
    g, m = MM[base(o.name)]; bake(o); slot(o, m); G.setdefault(g, []).append(o)
for g, l in G.items(): o = join(l, g); done.append(o); info[g] = dict(tris=tris(o), mats=[m.name for m in o.data.materials])
for o in list(O):
    if o.type == 'EMPTY': bpy.data.objects.remove(o)
# ambient occlusion into vertex colours; wheels are baked in place so the arches shade them, glass is left out
sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 48; sc.cycles.device = 'CPU'; sc.world = bpy.data.worlds.new('w'); sc.world.light_settings.distance = 0.75; sc.render.bake.target = 'VERTEX_COLORS'
for o in done:
    if o.name in ('Glass',): o.hide_render = True; continue
    a = o.data.color_attributes.new('Color', 'BYTE_COLOR', 'CORNER'); o.data.color_attributes.active_color = a
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.bake(type='AO')
print('BAKED %.0fs' % (time.time() - T))
me = bpy.data.meshes.new('Plate'); bm = bmesh.new(); body = O['Body']; info['rear'] = round(min(q.co.y for q in body.data.vertices), 3)
bm.to_mesh(me); bm.free()
bpy.data.meshes.remove(me); os.makedirs(OUT, exist_ok=True); bpy.ops.outliner.orphans_purge(do_recursive=True); bpy.ops.wm.save_as_mainfile(filepath=ROOT + '/art/f458.blend', compress=True)
bpy.ops.export_scene.gltf(filepath=OUT + '/car.glb', export_format='GLB', export_image_format='NONE', export_yup=True, export_apply=True, export_tangents=False, export_animations=False, export_vertex_color='ACTIVE', export_all_vertex_colors=False)
print('CAR', json.dumps(info))
