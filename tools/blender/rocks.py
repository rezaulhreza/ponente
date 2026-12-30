"""Reduces scanned rocks to game budgets. blender -b -P rocks.py -- <models dir>"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from common import *
src=sys.argv[sys.argv.index('--')+1]; reset(); y=0
for name,goal,tag in (('boulder_01',3600,'rock0'),('namaqualand_boulder_03',3200,'rock1'),('coast_rocks_05',7000,'rock2'),('rock_face_01',6500,'cliff0'),('rock_face_02',6500,'cliff1'),('namaqualand_cliff_02',15000,'cliff2')):
    before=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f'{src}/{name}/{name}.gltf'); new=[o for o in bpy.data.objects if o not in before and o.type=='MESH']; o=new[0]
    bpy.context.view_layer.objects.active=o; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.ops.object.transform_apply(location=True,rotation=True,scale=True); o.data.calc_loop_triangles(); t=len(o.data.loop_triangles)
    m=o.modifiers.new('dec','DECIMATE'); m.ratio=min(1,goal/t); bpy.ops.object.modifier_apply(modifier='dec'); o.name=tag; o.data.name=tag; o.data.materials[0].name=tag
    d=[max(v.co[i] for v in o.data.vertices)-min(v.co[i] for v in o.data.vertices) for i in range(3)]; print(tag,t,'->',len(o.data.polygons),'size',[round(q,1) for q in d])
export('rocks')
