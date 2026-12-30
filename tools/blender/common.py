import bpy, os, sys, json, math, random
import numpy as np
from mathutils import Vector
ROOT=os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..'))
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
def g2b(p): return (p[0],-p[2],p[1])           # Godot (x,y,z) -> Blender (x,-z,y)
_m={}
def mat(name,col=(.6,.6,.6),rough=.8,metal=0.,emit=None):
    if name in bpy.data.materials: return bpy.data.materials[name]
    m=bpy.data.materials.new(name); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=(*col,1); b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
    if emit: b.inputs['Emission Color'].default_value=(*emit,1); b.inputs['Emission Strength'].default_value=1
    return m
class Geo:
    """polygon soup with per-corner uv, one material slot list; coordinates are Godot space, metres"""
    def __init__(s,name): s.name=name; s.v=[]; s.f=[]; s.uv=[]; s.m=[]; s.sm=[]; s.mats=[]
    def slot(s,m):
        if m not in s.mats: s.mats.append(m)
        return s.mats.index(m)
    def face(s,pts,uvs,m,smooth=False):
        i=len(s.v); s.v+=[g2b(p) for p in pts]; s.f.append(tuple(range(i,i+len(pts)))); s.uv+=list(uvs); s.m.append(s.slot(m)); s.sm.append(smooth)
    def box(s,c,ax,size,m,uvs=1.,skip=()):
        """oriented box: centre, (right,up,fwd) unit axes, full size"""
        r,u,f=[np.asarray(a,float) for a in ax]; c=np.asarray(c,float); hx,hy,hz=[q/2 for q in size]
        for k,(n,a,b,hn,ha,hb) in enumerate(((r,f,u,hx,hz,hy),(-r,-f,u,hx,hz,hy),(u,r,f,hy,hx,hz),(-u,r,-f,hy,hx,hz),(f,-r,u,hz,hx,hy),(-f,r,u,hz,hx,hy))):
            if k in skip: continue
            o=c+n*hn; q=[o-a*ha-b*hb,o+a*ha-b*hb,o+a*ha+b*hb,o-a*ha+b*hb]
            if np.dot(np.cross(q[1]-q[0],q[2]-q[0]),n)<0: q=q[::-1]
            bu=float(np.dot(c,a)); bv=float(np.dot(c,b)); s.face(q,[((np.dot(p-o,a)+bu)*uvs,(np.dot(p-o,b)+bv)*uvs) for p in q],m)
    def build(s,merge=0.0005,bevel=0,parent=None):
        me=bpy.data.meshes.new(s.name); me.from_pydata(s.v,[],s.f); uv=me.uv_layers.new(name='UVMap'); uv.data.foreach_set('uv',np.array(s.uv,np.float32).ravel())
        for m in s.mats: me.materials.append(m)
        me.polygons.foreach_set('material_index',s.m); me.polygons.foreach_set('use_smooth',s.sm); me.validate()
        o=bpy.data.objects.new(s.name,me); bpy.context.scene.collection.objects.link(o)
        if merge:
            import bmesh; bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=merge); bm.to_mesh(me); bm.free()
        if bevel:
            b=o.modifiers.new('bevel','BEVEL'); b.width=bevel; b.segments=1; b.limit_method='ANGLE'; b.harden_normals=False
        return o
class Road:
    def __init__(s):
        s.info=json.load(open(ROOT+'/world/world.json')); a=np.fromfile(ROOT+'/world/road.bin','<f4').reshape(-1,s.info['cols']).astype(float)
        s.a=a; s.n=len(a); s.ds=s.info['ds']; s.W=s.info['width']
        h=np.fromfile(ROOT+'/world/height.bin','<f4').reshape(2049,2049); s.h=h
    def at(s,m):
        q=(m/s.ds)%s.n; i=int(q); f=q-i; r=s.a[i]*(1-f)+s.a[(i+1)%s.n]*f; t=np.array([r[3],r[4]]); t/=np.linalg.norm(t); return r,t
    def pos(s,m,lat,dy=0.,bank=True):
        r,t=s.at(m); return np.array([r[0]-t[1]*lat,r[1]-(r[6]*np.clip(lat,-7,7) if bank else 0)+dy,r[2]+t[0]*lat])
    def axes(s,m):
        r,t=s.at(m); return (np.array([-t[1],0,t[0]]),np.array([0,1.,0]),np.array([t[0],0,t[1]]))
    def ground(s,x,z):
        x=min(max(x+1024,0),2047.9); z=min(max(z+1024,0),2047.9); i,j=int(z),int(x); a,b=z-i,x-j; h=s.h
        return float((h[i,j]*(1-b)+h[i,j+1]*b)*(1-a)+(h[i+1,j]*(1-b)+h[i+1,j+1]*b)*a)
def sweep(g,road,ms,prof,m,closed=False,smooth_prof=False,bank=True,flip=False,uoff=0.,caps=False,vs=1.):
    """extrude an open/closed (lat,dy) profile along road metres ms. Left-to-right profile faces up."""
    pts=list(prof)+([prof[0]] if closed else []); L=[0]
    for a,b in zip(pts,pts[1:]): L.append(L[-1]+math.hypot(b[0]-a[0],b[1]-a[1]))
    P=[[road.pos(q,p[0],p[1],bank) for p in pts] for q in ms]
    for i in range(len(ms)-1):
        for j in range(len(pts)-1):
            q=[P[i][j],P[i][j+1],P[i+1][j+1],P[i+1][j]]; u=[(ms[i]+uoff,L[j]*vs),(ms[i]+uoff,L[j+1]*vs),(ms[i+1]+uoff,L[j+1]*vs),(ms[i+1]+uoff,L[j]*vs)]
            if flip: q=q[::-1]; u=u[::-1]
            g.face(q,u,m,smooth_prof)
    if caps:
        for k,rv in ((0,False),(-1,True)):
            q=P[k][:-1] if closed else P[k]; q=q[::-1] if rv!=flip else q; g.face(q,[(p[0]*.7+p[2]*.7,p[1]) for p in q],m)
def smooth_by_angle(o,ang=35):
    bpy.context.view_layer.objects.active=o; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.ops.object.shade_auto_smooth(angle=math.radians(ang)) if False else None
    me=o.data; me.shade_smooth(); 
    import bmesh; bm=bmesh.new(); bm.from_mesh(me)
    for e in bm.edges: e.smooth=not(len(e.link_faces)==2 and e.calc_face_angle(0)>math.radians(ang))
    bm.to_mesh(me); bm.free()
def tris(): 
    dg=bpy.context.evaluated_depsgraph_get(); t=0
    for o in bpy.data.objects:
        if o.type=='MESH': m=o.evaluated_get(dg).to_mesh(); m.calc_loop_triangles(); t+=len(m.loop_triangles)
    return t
def export(name,blend=True):
    if blend: bpy.ops.wm.save_as_mainfile(filepath=f'{ROOT}/art/{name}.blend',compress=True)
    bpy.ops.export_scene.gltf(filepath=f'{ROOT}/assets/models/{name}.glb',export_format='GLB',export_apply=True,export_yup=True,export_tangents=False,export_image_format='AUTO')
    print('EXPORTED',name,'tris',tris(),'bytes',os.path.getsize(f'{ROOT}/assets/models/{name}.glb'))
