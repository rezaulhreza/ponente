"""Villas, hillside village and lighthouse with real openings, shutters and tiled roofs."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from common import *
reset(); R=Road(); rnd=random.Random(21)
PL=[mat('stucco_white',(.80,.74,.64)),mat('stucco_ochre',(.74,.53,.30)),mat('stucco_rose',(.70,.44,.33)),mat('stucco_cream',(.82,.70,.50))]
ROOF=mat('roof_tiles',(.55,.25,.14)); STONE=mat('stone_wall',(.62,.52,.38)); COPE=mat('stone_cope',(.66,.58,.46)); GLASS=mat('window_glass',(.03,.04,.05),.08); LIT=mat('window_lit',(1,.7,.35),.4,0,(1,.62,.28)); WOOD=mat('wood',(.22,.12,.06),.7)
SH=[mat('shutter_green',(.10,.20,.14),.6),mat('shutter_blue',(.13,.24,.33),.6),mat('shutter_brown',(.24,.13,.07),.6)]; WHITE=mat('white_paint',(.8,.8,.78),.5); RED=mat('chevron_red',(.6,.04,.03),.45); METAL=mat('dark_metal',(.05,.05,.055),.4,.6)
up=np.array([0,1.,0])
def wall(g,o,u,L,y0,y1,ops,m,sh):
    """wall from o along unit u; openings (centre,width,sill,head,kind)"""
    n=np.cross(u,up)*-1; us=sorted({0,L}|{c-w/2 for c,w,*_ in ops}|{c+w/2 for c,w,*_ in ops}); vs=sorted({y0,y1}|{a for _,_,a,_,_ in ops}|{b for _,_,_,b,_ in ops})
    P=lambda a,b,d=0:o+u*a+up*b-n*d
    def f(q,uv,mm):
        nn=np.cross(q[1]-q[0],q[2]-q[0]); return q,uv,mm
    for a,b in zip(us,us[1:]):
        for c,d in zip(vs,vs[1:]):
            if any(x-w/2-1e-6<=a and b<=x+w/2+1e-6 and s-1e-6<=c and d<=h+1e-6 for x,w,s,h,_ in ops): continue
            q=[P(a,c),P(b,c),P(b,d),P(a,d)]; q=q if np.dot(np.cross(q[1]-q[0],q[2]-q[0]),n)>0 else q[::-1]; g.face(q,[(float(np.dot(p,u)),float(p[1])) for p in q],m)
    for x,w,s,h,k in ops:
        r=.18; a,b=x-w/2,x+w/2
        for q in ([P(a,s),P(a,h),P(a,h,r),P(a,s,r)],[P(b,s),P(b,s,r),P(b,h,r),P(b,h)],[P(a,h),P(b,h),P(b,h,r),P(a,h,r)],[P(a,s),P(a,s,r),P(b,s,r),P(b,s)]): g.face(q,[(0,0),(1,0),(1,.2),(0,.2)],m); g.face(q[::-1],[(0,0),(1,0),(1,.2),(0,.2)],m)
        q=[P(a,s,r),P(b,s,r),P(b,h,r),P(a,h,r)]; q=q if np.dot(np.cross(q[1]-q[0],q[2]-q[0]),n)>0 else q[::-1]; g.face(q,[(0,0),(1,0),(1,1),(0,1)],WOOD if k=='door' else (LIT if rnd.random()<.22 else GLASS))
        ax=(u,up,n)
        if k!='door':
            g.box(P(x,(s+h)/2,r-.03),ax,(.05,h-s,.05),WHITE); g.box(P(x,s+(h-s)*.55,r-.03),ax,(w,.05,.05),WHITE); g.box(P(x,s-.04,-.05),ax,(w+.24,.08,.18),COPE)
            for sd in (-1,1):
                g.box(P(x+sd*(w/2+w/4+.02),(s+h)/2,-.03),ax,(w/2,h-s,.05),sh)
                for kk in range(3): g.box(P(x+sd*(w/2+w/4+.02),s+(h-s)*(.2+.3*kk),-.065),ax,(w/2-.08,.05,.03),sh)
        else: g.box(P(x,h+.1,-.03),ax,(w+.4,.2,.12),COPE)
def roof(g,c,ax,w,d,h,y,ov=.5,hip=False):
    r,_,f=ax; w2,d2=w/2+ov,d/2+ov; rise=w2*.42; P=lambda x,yy,z:c+r*x+up*(y+yy)+f*z; th=.16; hz=d2-w2*.9 if hip else d2
    for sd in (-1,1):
        a,b,c_,e=P(sd*w2,0,-d2),P(sd*w2,0,d2),P(0,rise,hz),P(0,rise,-hz); sl=math.hypot(w2,rise)
        for q,uv in (([a,b,c_,e],[(-d2,0),(d2,0),(hz,sl),(-hz,sl)]),):
            nn=np.cross(q[1]-q[0],q[2]-q[0]); q,uv=(q,uv) if nn[1]>0 else (q[::-1],uv[::-1]); g.face(q,uv,ROOF); g.face([p-up*th for p in q][::-1],uv[::-1],WOOD)
        g.box((a+b)/2-up*.08,(r,up,f),(.10,.18,2*d2),COPE); L=d2*2
        for t in np.arange(-d2+.12,d2,.24): g.box(P(sd*(w2-.02),.03,t),(r,up,f),(.22,.09,.15),ROOF)   # eave tiles in silhouette
        if hip:
            q=[P(-w2,0,sd*d2),P(w2,0,sd*d2),P(0,rise,sd*hz)]; nn=np.cross(q[1]-q[0],q[2]-q[0]); q=q if nn[1]>0 else q[::-1]; g.face(q,[(-w2,0),(w2,0),(0,sl)],ROOF)
        else: g.box(P(sd*w2*.5,rise*.5-.09,d2),(np.array(r*sd*-w2+up*rise)/sl,np.array(up*w2+r*sd*rise)/sl,f),(sl,.2,.08),COPE); g.box(P(sd*w2*.5,rise*.5-.09,-d2),(np.array(r*sd*-w2+up*rise)/sl,np.array(up*w2+r*sd*rise)/sl,f),(sl,.2,.08),COPE)
    for t in np.arange(-hz+.2,hz,.42): g.box(P(0,rise+.03,t),(r,up,f),(.26,.13,.38),ROOF)
    return rise
def block(g,c,ax,w,d,fl,m,sh,door=True,hip=False,base=3.):
    r,_,f=ax; H=fl*3.05+.3; y=c[1]
    for (o,u,L,front) in ((c-r*w/2+f*d/2,r,w,True),(c+r*w/2-f*d/2,-r,w,False),(c+r*w/2+f*d/2,-f,d,False),(c-r*w/2-f*d/2,f,d,False)):
        o=np.array([o[0],0,o[2]]); ops=[]; n=max(1,int(L/2.9))
        for k in range(fl):
            for i in range(n):
                x=(i+.5)*L/n
                if front and door and k==0 and i==n//2: ops.append((x,1.25,y+.15,y+2.45,'door'))
                elif rnd.random()<.88: ops.append((x,1.0,y+k*3.05+1.05,y+k*3.05+2.5,'win'))
        wall(g,o,u,L,y-.0,y+H,ops,m,sh)
    g.box(c+up*(-base/2+.35),ax,(w+.24,base+.7,d+.24),STONE,skip=(3,)); 
    if fl>1: g.box(c+up*3.2,ax,(w+.1,.14,d+.1),COPE)
    rise=roof(g,c,ax,w,d,H,H,hip=hip)
    if not hip:
        for sd in (-1,1):
            q=[c+r*-w/2+f*sd*d/2+up*H,c+r*w/2+f*sd*d/2+up*H,c+f*sd*d/2+up*(H+rise*w/(w+1))]; nn=np.cross(q[1]-q[0],q[2]-q[0]); q=q if np.dot(nn,f*sd)>0 else q[::-1]; g.face(q,[(float(np.dot(p,r)),float(p[1])) for p in q],m)
    cx=c+r*w*.22+f*d*.2*rnd.choice((-1,1)); g.box(cx+up*(H+rise*.7+.4),ax,(.6,1.7,.6),m); g.box(cx+up*(H+rise*.7+1.3),ax,(.76,.12,.76),COPE)
def house(name,x,z,yaw,style):
    g=Geo(name); r=np.array([math.cos(yaw),0,math.sin(yaw)]); f=np.array([-math.sin(yaw),0,math.cos(yaw)]); ax=(r,up,f)
    w,d=rnd.uniform(7.5,10),rnd.uniform(8,12); hs=[R.ground(x+a*r[0]*w/2+b*f[0]*d/2,z+a*r[2]*w/2+b*f[2]*d/2) for a in (-1,1) for b in (-1,1)]; y=max(hs)*.6+min(hs)*.4+.4; base=y-min(hs)+1.6
    m,sh=rnd.choice(PL),rnd.choice(SH); fl=rnd.choice((1,2,2,2,3) if style=='village' else (1,2,2)); c=np.array([x,y,z]); block(g,c,ax,w,d,fl,m,sh,hip=rnd.random()<.35,base=base)
    if rnd.random()<.7 or style=='villa':
        w2,d2=rnd.uniform(4.5,6),rnd.uniform(5.5,8); block(g,c+r*(w/2+w2/2-.3)+f*rnd.uniform(-1.5,1.5),ax,w2,d2,max(1,fl-1),m,sh,door=False,base=base)
    if style=='villa':   # terrace with pergola facing downhill
        tc=c+f*(d/2+3)-up*.1; g.box(tc-up*(base/2),ax,(w+1,base+.1,6),STONE)
        for i in range(4):
            for zz in (-2.4,2.4): g.box(tc+r*(-w/2+.5+i*(w-1)/3)+f*zz+up*1.3,ax,(.3,2.6,.3),m)
        for i in range(12): g.box(tc+r*(-w/2+.3+i*(w-.6)/11)+up*2.68,ax,(.1,.14,5.8),WOOD)
        for zz in (-2.4,2.4): g.box(tc+f*zz+up*2.55,ax,(w,.18,.14),WOOD)
    g.build(); return [x,z,max(w,d)*.75+4]
rp=R.a[:,[0,2]]; H=[]; L=R.info['length']
def ok(x,z,dmin,dmax,sep,sl):
    d=np.hypot(rp[:,0]-x,rp[:,1]-z).min()
    if not dmin<d<dmax: return False
    if any(math.hypot(x-a,z-b)<sep for a,b,_ in H): return False
    hh=[R.ground(x+a,z+b) for a in (-7,0,7) for b in (-7,0,7)]; return min(hh)>9 and max(hh)-min(hh)<sl
def place(cnt,cx,cz,rad,dmin,dmax,sep,sl,style):
    k=0; t=0
    while k<cnt and t<6000:
        t+=1; x,z=cx+rnd.gauss(0,rad),cz+rnd.gauss(0,rad)
        if not ok(x,z,dmin,dmax,sep,sl): continue
        gx=R.ground(x+6,z)-R.ground(x-6,z); gz=R.ground(x,z+6)-R.ground(x,z-6); yaw=math.atan2(gx,-gz)+rnd.uniform(-.12,.12)      # front faces downhill
        H.append(house(f'house_{len(H)}',x,z,yaw,style)); k+=1
    print(style,k,'of',cnt)
def rd(s,l): p=R.pos(s,l); return p[0],p[2]
place(15,*rd(3960,-75),48,17,190,14.5,8.5,'village'); place(4,*rd(1330,45),45,20,120,28,8,'villa'); place(3,*rd(3050,-60),60,20,130,30,8,'villa'); place(4,*rd(250,75),70,24,160,32,8,'villa'); place(3,*rd(4300,-70),50,20,120,30,8,'villa')
# chapel bell tower gives the village a landmark
x,z=rd(3985,-46); y=R.ground(x,z); g=Geo('campanile'); ax=(np.array([1.,0,0]),up,np.array([0,0,1.])); c=np.array([x,y,z]); g.box(c+up*7,ax,(3.6,18,3.6),STONE)
for q in (4.,10.,15.8): g.box(c+up*q,ax,(4.,.28,4.),COPE)
for sx in (-1,1):
    for sz in (-1,1): g.box(c+np.array([sx*1.4,17.6,sz*1.4]),ax,(.8,3.4,.8),STONE)
g.box(c+up*19.4,ax,(4.2,.3,4.2),COPE); tip=c+up*22.6
for a,b in (((-1,-1),(1,-1)),((1,-1),(1,1)),((1,1),(-1,1)),((-1,1),(-1,-1))):
    q=[c+np.array([a[0]*2,19.55,a[1]*2]),c+np.array([b[0]*2,19.55,b[1]*2]),tip]; n=np.cross(q[1]-q[0],q[2]-q[0]); g.face(q if n[1]>0 else q[::-1],[(0,0),(4,0),(2,3.5)],ROOF)
g.build(); H.append([x,z,6])
# lighthouse on the western headland
g=Geo('lighthouse'); best=max(((x,z) for x in range(-770,-690,6) for z in range(-290,-150,6) if R.ground(x,z)>14),key=lambda p:-p[0]*.6+R.ground(*p)); x,z=best; y=R.ground(x,z); c=np.array([x,y,z]); n=24
prof=[(4.6,-3,STONE),(4.6,1.2,STONE),(4.8,1.2,COPE),(4.8,1.6,COPE),(3.3,1.6,WHITE),(3.02,7,WHITE),(3.02,7,RED),(2.72,12,RED),(2.72,12,WHITE),(2.42,17,WHITE),(3.3,17.7,COPE),(3.3,18,COPE),(1.7,18,WHITE),(1.7,19,WHITE),(1.6,19,GLASS),(1.6,21.4,GLASS),(1.95,21.4,METAL),(1.5,22.2,METAL),(.6,22.9,METAL),(.12,23.2,METAL),(.05,24.6,METAL)]
for (r0,y0,_),(r1,y1,m) in zip(prof,prof[1:]):
    for i in range(n):
        a,b=2*math.pi*i/n,2*math.pi*(i+1)/n; p=lambda r_,t,yy:c+np.array([r_*math.cos(t),yy,r_*math.sin(t)]); q=[p(r0,a,y0),p(r1,a,y1),p(r1,b,y1),p(r0,b,y0)]; g.face(q,[(a*3,y0),(a*3,y1),(b*3,y1),(b*3,y0)],m,True)
for i in range(n): a=2*math.pi*i/n; q=c+np.array([3.15*math.cos(a),18.5,3.15*math.sin(a)]); g.box(q,(np.array([1.,0,0]),up,np.array([0,0,1.])),(.05,1.,.05),METAL); 
for yy in (18.55,19.0):
    for i in range(n): a,b=2*math.pi*i/n,2*math.pi*(i+1)/n; p=c+np.array([3.15*math.cos(a),yy,3.15*math.sin(a)]); q=c+np.array([3.15*math.cos(b),yy,3.15*math.sin(b)]); f=q-p; l=np.linalg.norm(f); f/=l; g.box((p+q)/2,(np.cross(up,f),up,f),(.04,.04,l),METAL)
g.box(c+up*20.2,(np.array([1.,0,0]),up,np.array([0,0,1.])),(.9,1.2,.9),LIT); o=g.build(); H.append([x,z,8]); H.append(house('keeper',x+17,z+8,-.6,'villa'))
json.dump(H,open(ROOT+'/world/houses.json','w')); export('village')
