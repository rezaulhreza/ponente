"""Turn the CC BY CarConcept model into the game car.
Straightens the wheels, separates calipers and steering wheel, joins static parts, removes trademarks.
Output: assets/car/car.glb (forward -Z in Godot, origin on the ground between the axles), assets/car/*.png, art/car.blend"""
import bpy, os, sys, math, io, json, struct
import numpy as np
from mathutils import Matrix, Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import ROOT, reset
SRC = ROOT + '/art/source/car_concept.glb'; OUT = ROOT + '/assets/car'
reset(); bpy.ops.import_scene.gltf(filepath=SRC)
O = bpy.data.objects
for o in list(O):
    if o.type == 'MESH' and o.data.users > 1: o.data = o.data.copy()
W = {o.name: o.matrix_world.copy() for o in O}
turn = Matrix.Rotation(math.pi, 4, 'Z')           # model faces +Z in glTF, the game drives towards -Z
def world(o): return W[o.name]
def bake(o, m):
    """write matrix m into the mesh and clear the object transform"""
    o.parent = None; o.data.transform(m)
    if m.determinant() < 0: o.data.flip_normals()
    o.matrix_world = Matrix.Identity(4)
def join(objs, name, pivot=None):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join(); o = bpy.context.view_layer.objects.active; o.name = name; o.data.name = name
    if pivot is not None: o.data.transform(Matrix.Translation(-pivot)); o.matrix_world = Matrix.Translation(pivot)
    return o
def tris(o): return sum(len(p.vertices) - 2 for p in o.data.polygons)
meshes = [o for o in O if o.type == 'MESH']
for o in list(meshes):                             # trademarked parts
    if o.name.startswith(('InteriorSteeringEmblem', 'License Plate')): meshes.remove(o); bpy.data.objects.remove(o)
for o in meshes:                                   # two named UV sets everywhere so that joins keep both
    u = o.data.uv_layers
    while len(u) < 2: u.new(name='tmp%d' % len(u))
    u[0].name = 'UVMap'; u[1].name = 'AO'
info = {}
# wheels: undo the display pose, spin axis = X
wheels = {'FL': 'WheelFrontL', 'FR': 'WheelFrontR', 'RL': 'WheelRearL', 'RR': 'WheelRearR'}
upright = Matrix.Rotation(-math.pi / 2, 4, 'X').inverted()
for tag, nm in wheels.items():
    base = W[nm]; hub = turn @ base.translation; spin = []; cal = None
    for o in [m for m in meshes if m.parent and m.parent.name == nm]:
        rel = base.inverted() @ world(o); meshes.remove(o); bake(o, turn @ Matrix.Rotation(math.pi / 2, 4, 'X') @ rel)
        if 'BrakePad' in o.name: cal = o
        else: spin.append(o)
    w = join(spin, 'Wheel_' + tag); w.matrix_world = Matrix.Translation(hub)
    c = np.array([v.co for v in cal.data.vertices]).mean(0); a = math.atan2(c[2], c[1]); want = math.radians(158 if tag[0] == 'F' else 22)   # behind the front discs, ahead of the rear ones
    cal.data.transform(Matrix.Rotation(want - a, 4, 'X')); cal.name = 'Caliper_' + tag; cal.data.name = cal.name; cal.matrix_world = Matrix.Translation(hub)
    r = max(math.hypot(v.co.y, v.co.z) for v in w.data.vertices); wd = [v.co.x for v in w.data.vertices]
    info[tag] = dict(hub=[round(hub.x, 4), round(hub.z, 4), round(-hub.y, 4)], radius=round(r, 4), width=round(max(wd) - min(wd), 4), tris=tris(w))
# steering wheel: remove the display turn, keep the column tilt
cyl = W['InteriorSteeringCylinder']; hub0 = W['InteriorSteeringWheel01'].translation.copy(); ax = (hub0 - cyl.translation).normalized()
R = cyl.to_3x3() @ Matrix.Rotation(-math.pi / 2, 3, 'X').inverted(); q = R.to_quaternion(); d = Vector((q.x, q.y, q.z)); p = d.dot(ax) * ax
from mathutils import Quaternion
twist = Quaternion((q.w, p.x, p.y, p.z)).normalized()
fix = Matrix.Translation(hub0) @ twist.inverted().to_matrix().to_4x4() @ Matrix.Translation(-hub0)
sw = [m for m in meshes if m.name.startswith(('InteriorSteeringWheel', 'InteriorSteeringCylinder'))]
for o in sw: meshes.remove(o); bake(o, turn @ fix @ world(o))
s = join(sw, 'SteeringWheel', turn @ hub0); axw = (turn.to_3x3() @ ax); info['steer'] = dict(pos=[round(v, 4) for v in (s.location.x, s.location.z, -s.location.y)], axis=[round(v, 4) for v in (axw.x, axw.z, -axw.y)], twist=round(math.degrees(twist.angle), 1))
# wipers are 24k triangles of rubber detail: keep the shape only
for o in meshes:
    if o.name.startswith('BodyWindshieldWipers') and tris(o) > 5000:
        m = o.modifiers.new('d', 'DECIMATE'); m.ratio = 0.07; bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier='d')
groups = {'Glass': [], 'Dash': [], 'Lights': [], 'Interior': [], 'Body': []}
for o in meshes:
    n = o.name; mats = {m.name for m in o.data.materials if m}
    g = 'Glass' if mats == {'Glass'} else 'Dash' if 'Dashboard' in mats else 'Lights' if mats & {'Headlight', 'Brakelight', 'Signallight'} else 'Interior' if n.startswith('Interior') else 'Body'
    groups[g].append(o)
for g, l in groups.items():
    for o in l: bake(o, turn @ world(o))
    o = join(l, g); v = np.array([q.co for q in o.data.vertices]); info[g] = dict(tris=tris(o), lo=np.round(v.min(0), 3).tolist(), hi=np.round(v.max(0), 3).tolist(), mats=[m.name for m in o.data.materials])
# number plate with the game's own name (blank recess on the source car)
import bmesh
me = bpy.data.meshes.new('Plate'); bm = bmesh.new(); z0, z1, y = 0.262, 0.372, -1.925; vs = [bm.verts.new(c) for c in ((-.26, y, z0), (.26, y, z0), (.26, y, z1), (-.26, y, z1))]; f = bm.faces.new(vs); uv = bm.loops.layers.uv.new('UVMap')
for l, t in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))): l[uv].uv = t
bm.to_mesh(me); bm.free(); pl = bpy.data.objects.new('Plate', me); bpy.context.scene.collection.objects.link(pl); me.materials.append(bpy.data.materials.new('Plate'))
for o in list(O):
    if o.type == 'EMPTY': bpy.data.objects.remove(o)
for m in bpy.data.materials:                       # the game supplies its own materials, only the slot names matter
    m.use_nodes = True
    for n in list(m.node_tree.nodes):
        if n.type == 'TEX_IMAGE': m.node_tree.nodes.remove(n)
for m in list(bpy.data.materials):
    if m.users == 0 or m.name.endswith(('Pearl', 'Graphite')): bpy.data.materials.remove(m)
os.makedirs(OUT, exist_ok=True)
bpy.ops.outliner.orphans_purge(do_recursive=True); bpy.ops.wm.save_as_mainfile(filepath=ROOT + '/art/car.blend', compress=True)
bpy.ops.export_scene.gltf(filepath=OUT + '/car.glb', export_format='GLB', export_image_format='NONE', export_yup=True, export_apply=True, export_tangents=True, export_animations=False)
print('CAR', json.dumps(info))
