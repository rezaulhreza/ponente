"""Trees, shrubs and grass from atlas cards. Colour: R occlusion, G wind weight, B variation."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from common import *
reset(); LEAF=mat('foliage',(.2,.3,.1)); BARK=mat('bark',(.25,.17,.11)); LEAF.use_backface_culling=False
class Plant:
    def __init__(s,n): s.n=n; s.v=[];s.f=[];s.uv=[];s.nr=[];s.c=[];s.m=[]
    def tube(s,pts,rad,sides,vs=.6):
        pts=[np.asarray(p,float) for p in pts]; base=len(s.v); L=0
        for i,p in enumerate(pts):
            t=pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]; t/=np.linalg.norm(t); a=np.cross(t,[.3,.1,1.]); a/=np.linalg.norm(a); b=np.cross(t,a); L+=0 if i==0 else np.linalg.norm(p-pts[i-1])
            for k in range(sides+1):
                th=2*math.pi*k/sides; n=a*math.cos(th)+b*math.sin(th); s.v.append(p+n*rad[i]); s.nr.append(n); s.uv.append((k/sides*max(1,round(rad[0]*2*math.pi/.8)),L*vs)); s.c.append((.75,min(1,max(0,(p[1]-3)/12))*.35,.5,1))
        for i in range(len(pts)-1):
            for k in range(sides): q=base+i*(sides+1)+k; s.f.append((q,q+1,q+sides+2,q+sides+1)); s.m.append(1)
    def card(s,c,nrm,upv,w,h,tile,sph,ao,wind,rv,blend=.75,flip=False,bend=0.,base=False):
        nrm=np.asarray(nrm,float); nrm/=np.linalg.norm(nrm); r=np.cross(upv,nrm); r/=max(np.linalg.norm(r),1e-6); u=np.cross(nrm,r); tx,ty=tile%4,tile//4; e=.006; b=len(s.v)
        for i in (0,1,2):
            for j in (0,1):
                p=c+r*(i-1)*w/2+u*((j if base else j-.5)*h)-nrm*(bend*w*abs(i-1)); n=np.asarray(sph(p),float); n=n/np.linalg.norm(n)*blend+nrm*(1-blend)*(1 if np.dot(nrm,n)>0 else -1); n/=np.linalg.norm(n); fx=i/2 if not flip else 1-i/2
                s.v.append(p); s.nr.append(n); s.uv.append(((tx+e+fx*(1-2*e))/4,1-(ty+1-e-j*(1-2*e))/4)); s.c.append((ao(p),wind if not base else wind*j,rv,1))
        s.f+=[(b,b+2,b+3,b+1),(b+2,b+4,b+5,b+3)]; s.m+=[0,0]
    def build(s):
        me=bpy.data.meshes.new(s.n); me.from_pydata([g2b(p) for p in s.v],[],s.f); me.materials.append(LEAF); me.materials.append(BARK); me.polygons.foreach_set('material_index',s.m); me.polygons.foreach_set('use_smooth',[True]*len(s.f))
        uv=me.uv_layers.new(name='UVMap'); li=np.zeros(len(me.loops),np.int32); me.loops.foreach_get('vertex_index',li); uv.data.foreach_set('uv',np.array(s.uv,np.float32)[li].ravel())
        ca=me.color_attributes.new('Color','FLOAT_COLOR','POINT'); ca.data.foreach_set('color',np.array(s.c,np.float32).ravel()); me.color_attributes.active_color=ca
        me.normals_split_custom_set_from_vertices([g2b(n) for n in s.nr]); o=bpy.data.objects.new(s.n,me); bpy.context.scene.collection.objects.link(o); print(s.n,sum(len(f)-2 for f in s.f))
def rv3(r): a=r.normal(size=3); return a/np.linalg.norm(a)
def pine(v,lod):
    r=np.random.default_rng(100+v); p=Plant(f'pine{v}_LOD{lod}'); H=[11.5,13.5,9.8][v]; R=[4.6,4.2,5.0][v]; lean=r.uniform(-1,1,2)*[.9,1.3,1.6][v]; fk=H*[.62,.66,.52][v]
    top=np.array([lean[0],H-1.1,lean[1]]); sp=lambda t:np.array([lean[0]*t**1.6,(H-1.1)*t,lean[1]*t**1.6])+np.array([.18*math.sin(t*5+v),0,.18*math.cos(t*4)])*min(1,t*3)
    ns=[9,5,3][lod]; p.tube([sp(t)-np.array([0,.3*(t==0),0]) for t in np.linspace(0,1,ns)],[.36*(1-.72*t)+.10*(t==0) for t in np.linspace(0,1,ns)],[9,5,3][lod])
    nb=9
    for i in range(nb):
        a=2*math.pi*i/nb+r.uniform(-.3,.3); t=r.uniform(fk/H,.95); e=np.array([lean[0]+math.cos(a)*R*.72*r.uniform(.7,1.05),H-1.3+r.uniform(-.5,.3),lean[1]+math.sin(a)*R*.72]); b=sp(t)
        if lod==0: m=(b+e)/2+np.array([0,-.45,0]); p.tube([b,(b+m)/2+np.array([0,-.12,0]),m,e],[.13,.10,.075,.03],5)
        elif lod==1 and i%2==0: p.tube([b,e],[.11,.03],3)
    n=[78,34,11][lod]; sz=[2.7,3.7,5.6][lod]; cc=np.array([lean[0],H-2.0,lean[1]]); g=2.399963
    sph=lambda q:np.array([(q[0]-cc[0])/R*1.1,.55+max(0,(q[1]-cc[1]))*.35,(q[2]-cc[2])/R*1.1])
    ao=lambda q:float(np.clip(.38+.62*(q[1]-(H-2.8))/2.6,.3,1))
    for i in range(n):
        u=(i+.5)/n; rad=R*math.sqrt(u)*.93; a=i*g+r.uniform(-.25,.25); y=H-2.35+2.0*math.sqrt(max(0,1-u))+.35*math.sin(a*3+v)+r.uniform(-.35,.3); c=np.array([lean[0]+rad*math.cos(a),y,lean[1]+rad*math.sin(a)])
        o=np.array([math.cos(a)*(.35+u*.9),1.15-.55*u,math.sin(a)*(.35+u*.9)])+r.normal(size=3)*.22; k=sz*r.uniform(.8,1.15)*(1.05-.25*u)
        p.card(c,o,rv3(r),k,k,int(r.integers(0,2)),sph,ao,.6,r.random(),.8,r.random()<.5,.12)
        if lod<2 and i%(1 if lod==0 else 2)==0: o2=np.array([math.cos(a+1.4),.25,math.sin(a+1.4)])+r.normal(size=3)*.2; p.card(c-np.array([0,.25,0]),o2,np.array([0,1.,0]),k*.95,k*.62,int(r.integers(0,2)),sph,ao,.6,r.random(),.85,r.random()<.5,.1)
    p.build()
def oak(v,lod):
    r=np.random.default_rng(200+v); p=Plant(f'oak{v}_LOD{lod}'); H=[7.2,6.0][v]; bl=[(np.array([r.uniform(-1.9,1.9),H*.62+r.uniform(-.8,1.0),r.uniform(-1.9,1.9)]),r.uniform(1.35,1.95)) for _ in range(6)]+[(np.array([0,H*.72,0]),2.1)]
    ns=[6,4,2][lod]; tw=lambda t:np.array([.35*math.sin(t*3+v),t*H*.5,.3*math.cos(t*2.6)-.3]); p.tube([tw(t)-np.array([0,.3*(t==0),0]) for t in np.linspace(0,1,ns)],[.34-.14*t+.12*(t==0) for t in np.linspace(0,1,ns)],[9,5,3][lod])
    if lod<2:
        for c,q in bl: b=tw(.72); p.tube([b,(b+c)/2+r.normal(size=3)*.2,c],[.14,.09,.03],[5,3][lod])
    n=[15,6,2][lod]; sz=[1.75,2.6,4.1][lod]; cen=np.array([0,H*.55,0]); sph=lambda q:(q-cen)*np.array([1,1.1,1])+np.array([0,.6,0]); ao=lambda q:float(np.clip(.3+.7*(q[1]-H*.32)/(H*.55),.28,1))
    for c,q in bl:
        for i in range(n):
            d=rv3(r); d[1]=abs(d[1])*.9-.25; d/=np.linalg.norm(d); o=c+d*q*[.82,.72,.35][lod]*np.array([1,.8,1]); k=sz*r.uniform(.8,1.2); p.card(o,d+r.normal(size=3)*.35,rv3(r),k,k,int(r.integers(2,4)),sph,ao,.45,r.random(),.8,r.random()<.5,.14)
    p.build()
def cypress(v,lod):
    r=np.random.default_rng(300+v); p=Plant(f'cypress{v}_LOD{lod}'); H=[10.5,8.6][v]; R=[1.0,1.15][v]; p.tube([(0,-.3,0),(0,H*.5,0),(0,H*.9,0)] if lod<2 else [(0,-.3,0),(0,1.5,0)],[.2,.12,.03] if lod<2 else [.2,.15],[7,4,3][lod])
    n=[74,30,10][lod]; pr=lambda t:R*min(1,(t+.02)*7)**.6*(1-t)**.52*1.15; sph=lambda q:np.array([q[0],.35,q[2]]); ao=lambda q:float(np.clip(.5+.5*math.hypot(q[0],q[2])/R,.4,1)*np.clip(.55+q[1]/4,.5,1))
    for i in range(n):
        t=(i+.5)/n; a=i*2.399963; rad=pr(t)*.62; c=np.array([rad*math.cos(a),.35+t*(H-1.2),rad*math.sin(a)]); k=[1.75,2.4,3.3][lod]*r.uniform(.85,1.15)*(1-.45*t); p.card(c,np.array([math.cos(a),.12,math.sin(a)])+r.normal(size=3)*.18,np.array([r.uniform(-.1,.1),1,r.uniform(-.1,.1)]),k*.85,k*1.5,4+int(r.integers(0,2)),sph,ao,.35,r.random(),.8,r.random()<.5,.22)
    p.build()
SZ={6:(2.4,2.4),7:(1.75,1.75),8:(2.3,2.3),9:(2.9,2.9),10:(2.0,2.0),11:(1.5,1.5),12:(1.0,1.0),15:(.8,.8)}
def shrub(v,tiles,lod):
    r=np.random.default_rng(400+v); p=Plant(f'shrub{v}_LOD{lod}'); sph=lambda q:np.array([q[0]*.9,.9+q[1]*.3,q[2]*.9]); 
    for j,tl in enumerate(tiles):
        w,h=SZ[tl]; off=np.array([r.uniform(-.35,.35)*j,0,r.uniform(-.35,.35)*j]); ao=lambda q:float(np.clip(.38+q[1]/h*.8,.35,1)); k=[3,2][lod]
        for i in range(k): a=math.pi*i/k+j*.5; p.card(off+np.array([0,-.06,0]),np.array([math.cos(a),0,math.sin(a)]),np.array([0,1.,0]),w,h*.92,tl,sph,ao,.5,r.random(),.85,i%2==1,.1,True)
    p.build()
def grass(v,tl,w,h,k):
    r=np.random.default_rng(500+v); p=Plant(f'grass{v}_LOD0'); sph=lambda q:np.array([q[0]*.25,1,q[2]*.25]); ao=lambda q:float(np.clip(.45+q[1]/h,.45,1))
    for i in range(k): a=math.pi*i/k; p.card(np.array([r.uniform(-.08,.08),-.03,r.uniform(-.08,.08)]),np.array([math.cos(a),0,math.sin(a)]),np.array([0,1.,0]),w,h,tl,sph,ao,1.,r.random(),.92,i%2==1,.08,True)
    p.build()
for l in range(3):
    for v in range(3): pine(v,l)
    for v in range(2): oak(v,l); cypress(v,l)
for l in range(2): shrub(0,(6,12),l); shrub(1,(7,),l); shrub(2,(9,15),l); shrub(3,(10,11),l); shrub(4,(12,15),l); shrub(5,(8,12),l)
grass(0,13,.95,.62,3); grass(1,14,.95,.85,2)
if True:
    bpy.ops.wm.save_as_mainfile(filepath=f'{ROOT}/art/foliage.blend',compress=True)
    bpy.ops.export_scene.gltf(filepath=f'{ROOT}/assets/models/foliage.glb',export_format='GLB',export_yup=True,export_vertex_color='ACTIVE',export_all_vertex_colors=True,export_normals=True)
    print('EXPORTED foliage',tris())
