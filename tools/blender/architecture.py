"""Bridges, tunnels, parapets, guard rails, road furniture. blender -b -P tools/blender/architecture.py"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from common import *
reset(); R=Road(); W=R.W; rnd=random.Random(5)
STONE=mat('stone_wall',(.62,.52,.38)); COPE=mat('stone_cope',(.66,.58,.46)); CONC=mat('concrete',(.55,.53,.5)); STEEL=mat('steel',(.55,.56,.57),.45,.9); POST=mat('steel_dark',(.3,.3,.31),.55,.8)
WHITE=mat('white_paint',(.8,.8,.78),.5); BLACK=mat('black_paint',(.03,.03,.03),.5); AMB=mat('reflector',(.9,.35,.05),.2); LAMP=mat('lamp',(1,.8,.5),.4,0,(1,.72,.38)); RUB=mat('dark_metal',(.05,.05,.055),.4,.6); RED=mat('chevron_red',(.6,.04,.03),.45)
up=np.array([0,1.,0])
def runs(col,val):
    v=R.a[:,col].round().astype(int)==val; out=[]; i=0; n=R.n
    while i<n:
        if v[i]:
            j=i
            while j<n and v[j]: j+=1
            out.append((i*R.ds,(j-1)*R.ds)); i=j
        else: i+=1
    return [r for r in out if r[1]-r[0]>=12]
# ---- stone parapets: rubble wall, individually laid coping stones, end piers
for side,col in ((-1,7),(1,8)):
    for ri,(a,b) in enumerate(runs(col,1)):
        for ci,s0 in enumerate(np.arange(a,b,64)):
            s1=min(s0+64,b)
            if s1-s0<3: continue
            g=Geo(f'parapet_{"L" if side<0 else "R"}_{ri}_{ci}'); lc=side*(W+1.62); ms=list(np.append(np.arange(s0,s1,2.),s1))
            sweep(g,R,ms,[(lc-.21,-.5),(lc-.19,.66)],STONE,flip=False); sweep(g,R,ms,[(lc+.19,.66),(lc+.23,-1.1)],STONE)
            q=s0
            while q<s1-.2:
                l=min(rnd.uniform(.62,1.05),s1-q); m=q+l/2; ax=R.axes(m); tilt=rnd.uniform(-.012,.012); f=ax[2]+up*tilt; f/=np.linalg.norm(f)
                rr,t=R.at(m); f=f+up*((R.at(m+1)[0][1]-R.at(m-1)[0][1])/2); f/=np.linalg.norm(f); u2=np.cross(f,ax[0]); u2=u2 if u2[1]>0 else -u2
                g.box(R.pos(m,lc+rnd.uniform(-.012,.012),.66+.065),(ax[0],u2,f),(.50+rnd.uniform(-.02,.03),.15+rnd.uniform(-.01,.02),l-.018),COPE,skip=(3,)); q+=l
            for e in ([s0] if s0==a else [])+([s1] if s1==b else []):
                ax=R.axes(e); g.box(R.pos(e,lc,.25),ax,(.62,1.5,.62),STONE); g.box(R.pos(e,lc,1.05),ax,(.74,.14,.74),COPE)
            g.build(bevel=0)
# ---- W-beam guard rail with C posts and amber reflectors
WB=[(0,.44),(.052,.47),(.052,.525),(.0,.56),(.0,.625),(.052,.66),(.052,.715),(0,.745)]
for side,col in ((-1,7),(1,8)):
    for ri,(a,b) in enumerate(runs(col,2)):
        for ci,s0 in enumerate(np.arange(a,b,64)):
            s1=min(s0+64,b)
            if s1-s0<3: continue
            g=Geo(f'rail_{"L" if side<0 else "R"}_{ri}_{ci}'); lc=side*(W+1.42); ms=list(np.append(np.arange(s0,s1,2.),s1))
            sweep(g,R,ms,[(lc-side*p[0],p[1]) for p in WB],STEEL,flip=side<0); sweep(g,R,ms,[(lc-side*p[0]+side*.006,p[1]) for p in WB],STEEL,flip=side>0)
            for m in np.arange(s0,s1-.5,4.):
                ax=R.axes(m); g.box(R.pos(m,lc+side*.10,.12),ax,(.12,1.3,.06),POST); g.box(R.pos(m,lc+side*.035,.6),ax,(.07,.2,.05),POST)
                if int(m/4)%3==0: g.box(R.pos(m,lc-side*.005,.592),ax,(.02,.05,.09),AMB)
            for e in ([s0] if s0==a else [])+([s1] if s1==b else []):   # turned-down terminal
                d=-1 if e==s0 else 1; p0=R.pos(e,lc,.6); p1=R.pos(e+d*3.2,lc+side*.35,-.15); f=p1-p0; L=np.linalg.norm(f); f/=L; r=R.axes(e)[0]; g.box((p0+p1)/2,(r,np.cross(f,r),f),(.05,.3,L),STEEL)
            g.build()
# ---- tunnels
def bore(k,r=W+1.0,sh=2.3,top=6.7,n=14,inset=0):
    """half section from kerb foot over the crown to the other foot"""
    a=[(-(W+.12),-.35),(-(W+.12),.17),(-(r-.05),.19),(-r,.19),(-(r+.12),sh)]
    arc=[(-(r+.12)*math.cos(t),sh+(top-sh)*math.sin(t)) for t in np.linspace(0,math.pi,n)[1:-1]]
    return a+arc+[(-x,y) for x,y in a[::-1]]
for ti,(a,b) in enumerate(R.info['tunnels']):
    sec=bore(0); L=b-a
    for ci,s0 in enumerate(np.arange(a,b,40)):
        s1=min(s0+40,b); g=Geo(f'tunnel_{ti}_{ci}'); ms=list(np.append(np.arange(s0,s1,4.),s1))
        if s1-s0<1: continue
        sweep(g,R,ms,sec[:4],CONC,flip=True,bank=False); sweep(g,R,ms,sec[-4:],CONC,flip=True,bank=False); sweep(g,R,ms,sec[3:-3],CONC,flip=True,smooth_prof=True,bank=False)
        for m in np.arange(s0+2,s1,8.):       # structural ribs
            rb=[(x*.985,.0+y*.985+.03) for x,y in sec[4:-4]]; P0=[R.pos(m-.22,*p,False) for p in rb]; P1=[R.pos(m+.22,*p,False) for p in rb]; O0=[R.pos(m-.22,*p,False) for p in sec[4:-4]]; O1=[R.pos(m+.22,*p,False) for p in sec[4:-4]]
            for i in range(len(rb)-1):
                g.face([P0[i],P1[i],P1[i+1],P0[i+1]],[(0,i),(.4,i),(.4,i+1),(0,i+1)],CONC,True); g.face([O0[i],P0[i],P0[i+1],O0[i+1]],[(0,i),(.1,i),(.1,i+1),(0,i+1)],CONC); g.face([P1[i],O1[i],O1[i+1],P1[i+1]],[(0,i),(.1,i),(.1,i+1),(0,i+1)],CONC)
        for sd in (-1,1):                     # cable tray
            sweep(g,R,ms,[(sd*(W+1.02),2.52),(sd*(W+.80),2.52),(sd*(W+.80),2.60),(sd*(W+1.02),2.60)][::sd],RUB,flip=False,bank=False)
        for m in np.arange(math.ceil(s0/10)*10,s1,10.):
            if m<a+4 or m>b-4: continue
            for sd in (-1,1):
                ax=R.axes(m); r=ax[0]; tl=np.array(r*(-sd*.72)-up*.69); tl/=np.linalg.norm(tl); sidev=np.cross(tl,ax[2]); c=R.pos(m,sd*3.55,5.42,False)
                g.box(c,(sidev,tl,ax[2]),(.36,.14,1.7),RUB); g.box(c+tl*.075,(sidev,tl,ax[2]),(.26,.02,1.5),LAMP)
        g.build()
    for pi,(e,d) in enumerate(((a,-1),(b,1))):   # portals: voussoir ring, ashlar head wall, cornice, splayed wing walls
        g=Geo(f'portal_{ti}_{pi}'); ax=R.axes(e); F=ax[2]*d; rr=ax[0]; C=R.pos(e,0,0,False)
        def pt(x,y,z): return C+rr*x+up*y+F*z
        inn=[p for p in bore(0,n=20) if p[1]>.18][1:-1]; inn[0]=(inn[0][0],-1.2); inn[-1]=(inn[-1][0],-1.2); hw=11.5; ht=9.4
        def outer(p):
            x,y=p; t=math.atan2(y-1.5,x); c_,s_=math.cos(t),math.sin(t)
            k=min((hw/abs(c_)) if abs(c_)>1e-6 else 1e9,((ht-1.5)/s_) if s_>1e-6 else 1e9); return (x if False else c_*k,1.5+s_*k)
        z0=1.4
        def quad(q,m):
            n_=np.cross(q[1]-q[0],q[2]-q[0]); q=q if np.dot(n_,F)>0 else q[::-1]; g.face(q,[(float(np.dot(p-C,rr)),float(p[1])) for p in q],m)
        mid=[(x*1.13,(y-1.5)*1.1+1.5 if y>1.5 else y) for x,y in inn]
        out=[(math.copysign(hw,p[0]),-1.5) if p[1]<0 else outer(p) for p in mid]
        for i in range(len(inn)-1):
            quad([pt(*mid[i],z0),pt(*out[i],z0),pt(*out[i+1],z0),pt(*mid[i+1],z0)],STONE)
            # corner fill where the outer path changes from side to top
            if abs(out[i][0])!=abs(out[i+1][0]) and (abs(abs(out[i][0])-hw)<1e-6)!=(abs(abs(out[i+1][0])-hw)<1e-6):
                cx=math.copysign(hw,out[i][0] if abs(abs(out[i][0])-hw)<1e-6 else out[i+1][0]); quad([pt(*out[i],z0),pt(cx,ht,z0),pt(*out[i+1],z0)],STONE)
        for i in range(len(inn)-1):              # raised voussoirs
            zz=z0+(.16 if i%2 else .12); q=[inn[i],mid[i],mid[i+1],inn[i+1]]; quad([pt(*p,zz) for p in q],COPE)
            for u,v in ((0,1),(1,2),(2,3),(3,0)):
                w_=-1.8 if (u,v)==(3,0) else z0-.02; qq=[pt(*q[u],zz),pt(*q[v],zz),pt(*q[v],w_),pt(*q[u],w_)]; g.face(qq,[(0,0),(1,0),(1,.5),(0,.5)],COPE); g.face(qq[::-1],[(0,0),(1,0),(1,.5),(0,.5)],COPE)
        g.box(pt(0,ht+.2,z0-.55),(rr,up,F),(hw*2+.7,.42,1.9),COPE); g.box(pt(0,ht+.62,z0-.55),(rr,up,F),(hw*2+.2,.46,1.2),STONE); g.box(pt(0,ht+.92,z0-.55),(rr,up,F),(hw*2+.5,.16,1.5),COPE)
        for sd in (-1,1):
            g.box(pt(sd*hw,ht/2-1,z0-.5),(rr,up,F),(1.3,ht+2.2,2.2),STONE)
            wd=F*.82+rr*sd*.57; wd/=np.linalg.norm(wd); wr=np.cross(up,wd)       # wing wall steps down
            for k in range(4): hh=6.4-k*1.35; g.box(pt(sd*(hw-.2),0,z0)+wd*(1.4+k*2.4)+up*(hh/2-1.2),(wr,up,wd),(.8,hh,2.42),STONE); g.box(pt(sd*(hw-.2),0,z0)+wd*(1.4+k*2.4)+up*(hh-1.1),(wr,up,wd),(1.,.2,2.5),COPE)
        g.build()
# ---- concrete arch viaduct over the inlet
a,b=R.info['bridges'][0]; g=Geo('viaduct'); hw=W+1.35
ms=list(np.append(np.arange(a-3,b+3,3.),b+3))
sweep(g,R,ms,[(-hw,-.05),(-hw-.25,-.12),(-hw-.25,-.55),(-hw+.6,-.75),(-hw+1.1,-1.35),(hw-1.1,-1.35),(hw-.6,-.75),(hw+.25,-.55),(hw+.25,-.12),(hw,-.05)][::-1],CONC,flip=False,caps=True)
g.build(); g=Geo('viaduct_parapet')
for sd in (-1,1):
    lc=sd*(W+1.12); pr=[(lc-.16,-.1),(lc-.16,.18),(lc-.11,.24),(lc+.11,.24),(lc+.16,.18),(lc+.16,-.1)]; sweep(g,R,ms,pr,CONC,caps=False); sweep(g,R,ms,[(lc-.17,.72),(lc-.17,.90),(lc+.17,.90),(lc+.17,.72),(lc-.17,.72)],CONC)
    for m in np.arange(ms[0]+.5,ms[-1],1.05): g.box(R.pos(m,lc,.48),R.axes(m),(.2,.5,.3),CONC,skip=(2,3))
    for m in np.arange(ms[0],ms[-1]+.1,(ms[-1]-ms[0])/12): g.box(R.pos(m,lc,.48),R.axes(m),(.46,1.1,.7),CONC)
g.build()
g=Geo('viaduct_arch'); sa,sb=a+34,b-34; mid=(sa+sb)/2; span=sb-sa; yt=R.at(mid)[0][1]-3.1; ys=min(R.ground(*R.pos(sa,0)[[0,2]]),R.ground(*R.pos(sb,0)[[0,2]])); ys=max(ys,6.); print('arch spring',ys,'crown',yt)
def ya(m): t=(m-mid)/(span/2); return ys+(yt-ys)*(1-t*t)
def yb(m): return R.at(m)[0][1]
seg=np.linspace(sa,sb,45)
for sd in (-1,1):
    lc=sd*3.3
    for i in range(len(seg)-1):
        p,q=seg[i],seg[i+1]; w=1.05; th=lambda m:1.5+1.3*abs((m-mid)/(span/2))**2
        A=[R.pos(p,lc-w,0,False),R.pos(p,lc+w,0,False)]; B=[R.pos(q,lc-w,0,False),R.pos(q,lc+w,0,False)]
        for v_,m_ in ((A,p),(B,q)):
            for x in v_: x[1]=ya(m_)
        dA,dB=np.array([0,th(p),0]),np.array([0,th(q),0]); u0,u1=p,q
        g.face([A[0],A[1],B[1],B[0]],[(u0,0),(u0,2),(u1,2),(u1,0)],CONC,True); g.face([A[0]-dA,B[0]-dB,B[1]-dB,A[1]-dA],[(u0,0),(u1,0),(u1,2),(u0,2)],CONC,True)
        g.face([A[0],B[0],B[0]-dB,A[0]-dA],[(u0,0),(u1,0),(u1,2),(u0,2)],CONC); g.face([A[1],A[1]-dA,B[1]-dB,B[1]],[(u0,0),(u0,2),(u1,2),(u1,0)],CONC)
def pier(m,y0,wx=1.1,wz=.9,cross=True):
    ax=R.axes(m); y1=yb(m)-1.3
    if y1-y0<.6: return
    for sd in (-1,1):
        c=R.pos(m,sd*3.3,0,False); c[1]=(y0+y1)/2; g.box(c,ax,(wx,y1-y0,wz),CONC,skip=(2,3))
    c=R.pos(m,0,0,False); c[1]=y1-.35; g.box(c,ax,(9.2,.7,wz+.3),CONC)
    if cross and y1-y0>14:
        for y in np.arange(y0+9,y1-5,10.): c=R.pos(m,0,0,False); c[1]=y; g.box(c,ax,(6.6,.8,wz*.8),CONC)
for m in np.linspace(sa,sb,15)[1:-1]: pier(m,ya(m)-.2)
for m in (a+8,a+21,sa,sb,b-21,b-8):
    p=R.pos(m,0); gy=min(R.ground(*(R.pos(m,l)[[0,2]])) for l in (-4,0,4))-2.5; big=m in (sa,sb); pier(m,max(gy,-14),2.2 if big else 1.4,2.4 if big else 1.2)
for m in (sa,sb):
    c=R.pos(m,0,0,False); c[1]=ys-6; g.box(c,R.axes(m),(12,14,8),CONC)
for m in np.linspace(sa,sb,9)[1:-1]: c=R.pos(m,0,0,False); c[1]=ya(m)-1; g.box(c,R.axes(m),(5.2,.9,.8),CONC)
o=g.build()
# ---- masonry bridge over the ravine
a,b=R.info['bridges'][1]; g=Geo('stonebridge'); N=4; L=b-a+4; a0=a-2; sp=L/N; rad=sp/2-1.35; hw=W+1.5
ycr=lambda m:R.at(m)[0][1]
for i in range(N):
    c=a0+sp*(i+.5); xs=np.linspace(-sp/2,sp/2,25)
    def arch(x): return -math.inf if abs(x)>=rad else math.sqrt(max(rad*rad-x*x,0))
    crown=min(ycr(c),ycr(c))-1.5
    for j in range(24):
        x0,x1=xs[j],xs[j+1]; m0,m1=c+x0,c+x1
        for sd in (-1,1):
            p0,p1=R.pos(m0,sd*hw,0),R.pos(m1,sd*hw,0); t0,t1=p0[1]+.0,p1[1]+.0; P0,P1=p0.copy(),p1.copy()
            f=lambda x,p:(crown-rad+arch(x)) if abs(x)<rad-1e-6 else R.ground(p[0],p[2])-3
            inside=abs((x0+x1)/2)<rad; y0=(crown-rad+math.sqrt(max(rad*rad-min(abs(x0),rad)**2,0))) if inside else R.ground(p0[0],p0[2])-3; y1=(crown-rad+math.sqrt(max(rad*rad-min(abs(x1),rad)**2,0))) if inside else R.ground(p1[0],p1[2])-3
            q=[np.array([p0[0],y0,p0[2]]),np.array([p1[0],y1,p1[2]]),np.array([p1[0],t1,p1[2]]),np.array([p0[0],t0,p0[2]])]; u=[(m0,y0),(m1,y1),(m1,t1),(m0,t0)]
            g.face(q if sd>0 else q[::-1],u if sd>0 else u[::-1],STONE)
            if inside:   # voussoir band
                k=.55; e0,e1=y0+k,y1+k; o_=R.axes(c)[0]*sd*.09; qq=[q[0]+o_,q[1]+o_,np.array([p1[0],e1,p1[2]])+o_,np.array([p0[0],e0,p0[2]])+o_]; g.face(qq if sd>0 else qq[::-1],[(0,0),(1,0),(1,.5),(0,.5)],COPE)
        l0,r0,l1,r1=R.pos(m0,-hw),R.pos(m0,hw),R.pos(m1,-hw),R.pos(m1,hw)
        if abs((x0+x1)/2)<rad:
            ya0=crown-rad+math.sqrt(max(rad*rad-min(abs(x0),rad)**2,0)); ya1=crown-rad+math.sqrt(max(rad*rad-min(abs(x1),rad)**2,0))
            for v_,y in ((l0,ya0),(r0,ya0),(l1,ya1),(r1,ya1)): v_[1]=y
            g.face([l0,l1,r1,r0],[(m0,-hw),(m1,-hw),(m1,hw),(m0,hw)],STONE,True)
    for e in (-1,1):     # inner pier faces and cutwaters
        m=c+e*rad; l,r=R.pos(m,-hw),R.pos(m,hw); yt_=crown-rad; gl,gr=R.ground(l[0],l[2])-3,R.ground(r[0],r[2])-3
        q=[np.array([l[0],gl,l[2]]),np.array([r[0],gr,r[2]]),np.array([r[0],yt_,r[2]]),np.array([l[0],yt_,l[2]])]; g.face(q if e<0 else q[::-1],[(-hw,gl),(hw,gr),(hw,yt_),(-hw,yt_)] if e<0 else [(-hw,yt_),(hw,yt_),(hw,gr),(-hw,gl)],STONE)
    if i:
        m=a0+sp*i
        for sd in (-1,1): p=R.pos(m,sd*(hw+.3)); gy=R.ground(p[0],p[2])-3; top=p[1]-3.2; g.box(np.array([p[0],(gy+top)/2,p[2]]),R.axes(m),(1.1,top-gy,2.),STONE); g.box(np.array([p[0],top+.12,p[2]]),R.axes(m),(1.4,.25,2.3),COPE)
ms=list(np.linspace(a0-1,a0+L+1,30))
for sd in (-1,1):
    lc=sd*(W+1.2); sweep(g,R,ms,[(lc-.24,-.3),(lc-.22,.8)],STONE); sweep(g,R,ms,[(lc+.22,.8),(lc+.28,-1.)],STONE); sweep(g,R,ms,[(lc-.32,.8),(lc-.32,.95),(lc+.32,.95),(lc+.32,.8),(lc-.32,.8)],COPE,caps=True)
    sweep(g,R,ms,[(sd*(hw+.16),-.35),(sd*(hw+.16),-.1),(sd*(hw-.2),-.1)][::sd],COPE)
g.build()
# ---- furniture: delineator posts, hairpin chevrons, start gantry
g=Geo('delineators')
for m in np.arange(12,R.info['length'],24.):
    i=int(m/R.ds)%R.n
    if R.a[i,9]>.5 or R.a[i,10]>.5: continue
    for sd,col in ((-1,7),(1,8)):
        if R.a[i,col]>.5: continue
        ax=R.axes(m); c=R.pos(m,sd*(W+1.25),0); g.box(c+up*.42,ax,(.13,.95,.055),WHITE); g.box(c+up*.74,ax,(.134,.2,.059),BLACK); g.box(c+up*.74,ax,(.05,.13,.066),AMB)
g.build()
g=Geo('chevrons')
def chevron(m,sd,dirn):
    ax=R.axes(m); f=ax[2]; r=ax[0]; c=R.pos(m,sd*(W+2.35),1.25); face=-f*1.0-r*sd*.5; face/=np.linalg.norm(face); s_=np.cross(up,face)
    g.box(c,(s_,up,face),(1.5,.78,.04),WHITE); g.box(c-face*.05-up*.9,(s_,up,face),(.08,1.7,.06),POST)
    turn=1 if np.dot(s_,r)*(-sd)>0 else -1
    for k in (-.42,.0,.42):
        for h_ in (1,-1):
            a_=[(k-.12,.34*h_),(k+.1,.34*h_),(k+.32,0),(k+.1,0)]; q=[c+face*.024+s_*x*turn+up*y for x,y in a_]; n_=np.cross(q[1]-q[0],q[2]-q[0]); g.face(q if np.dot(n_,face)>0 else q[::-1],[(0,0)]*4,RED)
k=R.a[:,5]; i=0
while i<R.n:
    if abs(k[i])>1/40:
        j=i
        while j<R.n and abs(k[j])>1/40: j+=1
        sd=-1 if k[(i+j)//2]>0 else 1
        for m in np.linspace(i*R.ds-2,j*R.ds,max(3,int((j-i)*R.ds/9))): chevron(m,sd,0)
        i=j
    i+=1
g.build()
g=Geo('gantry'); ax=R.axes(0); hx=W+2.5
for sd in (-1,1):
    c=R.pos(0,sd*hx,0,False); g.box(c+up*2.9,ax,(.34,6.6,.34),RUB); g.box(c+up*.0,ax,(1.1,.9,1.3),CONC)
c=R.pos(0,0,5.95,False); g.box(c,ax,(hx*2+.34,.95,.30),RUB); g.box(c-up*.53,ax,(hx*2-.4,.03,.12),LAMP)
g.build()
export('architecture')
