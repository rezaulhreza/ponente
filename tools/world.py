"""Builds heightmap, splat maps, barriers and instance placement around the track. Output: ../world/*.bin + world.json"""
import numpy as np, json, os, sys, cv2
from scipy.ndimage import distance_transform_edt as edt, gaussian_filter as gf, gaussian_filter1d as g1, map_coordinates
from scipy.spatial import cKDTree
import track
PREVIEW=os.environ.get("PONENTE_PREVIEW","/tmp"); OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','world'); os.makedirs(OUT,exist_ok=True)
N=2049; H=1024.0; rng=np.random.default_rng(7)
ax=np.arange(N)-H; X,Z=np.meshgrid(ax,ax)            # [row=z, col=x]
def noise(x,z,scale,seed):
    r=np.random.default_rng(seed); G=256; a=r.random((G,G))*2*np.pi; gx,gz=np.cos(a),np.sin(a)
    u=x/scale+1000; v=z/scale+1000; i=np.floor(u).astype(int); j=np.floor(v).astype(int); fu=u-i; fv=v-j
    s=lambda t:t*t*t*(t*(t*6-15)+10)
    def d(di,dj): I=(i+di)%G; J=(j+dj)%G; return gx[J,I]*(fu-di)+gz[J,I]*(fv-dj)
    a0=d(0,0)*(1-s(fu))+d(1,0)*s(fu); a1=d(0,1)*(1-s(fu))+d(1,1)*s(fu)
    return (a0*(1-s(fv))+a1*s(fv))*1.5
from concurrent.futures import ThreadPoolExecutor
POOL=ThreadPoolExecutor(8)
def fbm(x,z,scale,seed,o=5,g=.5,ridge=False):
    t=0;a=1;m=0
    for n in POOL.map(lambda k:noise(x,z,scale/2**k,seed+k),range(o)):
        n=1-2*abs(n) if ridge else n
        t=t+a*n; m+=a; a*=g
    return t/m
COAST=[(1400,800),(1024,770),(700,720),(480,640),(330,585),(200,565),(90,590),(-20,630),(-130,655),(-250,635),(-345,585),(-425,625),(-530,610),(-600,540),(-598,440),
 (-618,330),(-672,215),(-640,100),(-652,40),(-698,-50),(-775,-170),(-765,-290),(-672,-385),(-560,-438),(-455,-448),(-395,-430),(-365,-380),(-330,-310),(-280,-262),
 (-240,-310),(-215,-380),(-185,-450),(-100,-505),(0,-560),(80,-640),(200,-700),(330,-770),(600,-860),(1024,-950),(1400,-980)]
PEAKS=[(20,-60,150,250,190),(420,-262,105,85,120),(465,-120,60,140,120),(170,120,70,200,170),(760,-330,260,230,240),(980,120,300,260,320),(620,-620,150,220,150),(-690,-300,40,75,70),(560,420,110,180,150),(-330,150,40,130,220)]
def natural(X,Z,sd):
    """natural height from signed coast distance + peaks + noise"""
    cl=17+9*fbm(X,Z,210,11,3)
    up=np.clip(sd,0,None); h=cl*(1-np.exp(-up/9.0))+0.055*np.clip(up-15,0,700)
    for px,pz,ph,sx,sz in PEAKS: h=h+ph*np.exp(-((X-px)/sx)**2-((Z-pz)/sz)**2)*np.clip(up/70,0,1)
    far=np.clip((np.hypot(X-0,Z)-900)/1800,0,1)
    m=np.clip(up/160,0,1)
    h=h+m*(26*fbm(X,Z,260,31,6,.5)+22*np.clip(fbm(X,Z,330,41,5,.5,True),-.3,1))+far*m*(620*np.clip(fbm(X,Z,1500,51,6,.5,True)+.25,0,2))
    h=h+np.clip(up/12,0,1)*2.6*fbm(X,Z,34,61,4)
    return np.where(sd>0,h+0.6,np.maximum(-26,sd*0.55-0.4)+1.6*fbm(X,Z,26,71,3)*np.clip(-sd/8,0,1))
def coast_sd(res,half,wob=True):
    n=int(2*half/res)+1; m=np.zeros((n,n),np.uint8); poly=[(max(-half*3,min(half*3,(x if x<1300 else half*3))),z) for x,z in COAST]
    poly=[(half*3,poly[0][1])]+poly+[(half*3,poly[-1][1])]
    cv2.fillPoly(m,[np.array([((x+half)/res,(z+half)/res) for x,z in poly]).round().astype(np.int32)],1)
    return (edt(m)-edt(1-m))*res
t=track.build(); n=t['n']; s=t['s']; W=track.WIDTH
P=np.c_[t['x'],t['z']]; ry=t['y']; ds=t['ds']
def rng_mask(a,b): return (s>=a)&(s<=b)
TUN=[(648,722),(2322,2524)]; BRI=[(960,1178),(3676,3752)]
tun=np.zeros(n,bool); bri=np.zeros(n,bool)
for a,b in TUN: tun|=rng_mask(a,b)
for a,b in BRI: bri|=rng_mask(a,b)
print('sampling terrain')
sd=coast_sd(1.0,H)+7*fbm(X,Z,60,3,4)+2.2*fbm(X,Z,13,5,3)
# ravine for the short stone bridge
i0=np.argmin(abs(s-3714)); c0=P[i0]; nr=t['R'][i0]
along=(X-c0[0])*nr[0]+(Z-c0[1])*nr[1]; across=(X-c0[0])*t['T'][i0][0]+(Z-c0[1])*t['T'][i0][1]+34*fbm(X,Z,120,81,2)
h=natural(X,Z,sd)
rav=np.exp(-(across/17)**2)*np.clip(1-(abs(along)-150)/120,0,1); h=h-rav*np.clip(h-(ry[i0]-19-along*0.06),0,None)
# bench: shift the hillside so it meets the road, fading with distance
hn=map_coordinates(h,[P[:,1]+H,P[:,0]+H],order=1); skip=bri|tun
dl=np.interp(np.arange(n),np.where(~skip)[0],(ry-hn)[~skip]); dl=g1(dl,14,mode='wrap')
tr=cKDTree(P); dd,ii=tr.query(np.c_[X.ravel(),Z.ravel()],workers=-1); dd=dd.reshape(N,N); ii=ii.reshape(N,N)
fld=gf(dl[ii],16); wt=np.exp(-(np.clip(dd-6,0,None)/150)**2)*np.clip(sd/38,0,1); bw=np.interp(np.arange(n),np.arange(n),g1((~bri).astype(float),6,mode='wrap'))[ii]
h=h+fld*wt*np.clip(bw,0,1)
# the outer side of the eastern sweeper falls away to open the view
sg=np.sign((X-P[ii,0])*t['R'][ii,0]+(Z-P[ii,1])*t['R'][ii,1]); ss=ii*ds
v=np.clip(1-abs(ss-2730)/190,0,1)**.5*(sg<0)*np.clip((dd-6)/45,0,1)*np.exp(-(dd/260)**2); h=h-gf(v,9)*62
v=np.clip(1-abs(ss-1560)/330,0,1)**.5*(sg<0)*np.clip((dd-6)/40,0,1)*np.exp(-(dd/160)**2); h=h-gf(v,9)*26
# hill over each tunnel
for a,b in TUN:
    k=np.where(rng_mask(a,b))[0]; tr=cKDTree(P[k]); dd,ii=tr.query(np.c_[X.ravel(),Z.ravel()],distance_upper_bound=95,workers=-1)
    dd=dd.reshape(N,N); ii=ii.reshape(N,N); ok=dd<95; top=np.full((N,N),-99.); q=ii[ok]; edge=np.minimum(q,len(k)-1-q)*ds
    top[ok]=ry[k][q]+11.5+np.minimum(edge*0.55,22)+3*noise(X[ok],Z[ok],23,91)-np.clip(dd[ok]-12,0,90)*(.62+.35*noise(X[ok],Z[ok],48,93))
    kk=5.; h=np.where(ok,np.maximum(h,top)+np.clip(kk-abs(h-top),0,None)**2/(4*kk),h)
# clamp terrain to cut and fill slopes along the open road
print('carving'); U=np.full((N,N),1e4); Lw=np.full((N,N),-1e4); R0=70
nz=noise(X,Z,17,101)*.5+noise(X,Z,7,103)*.25
for i in range(0,n):
    if tun[i]: continue
    ci,cj=int(P[i,0]+H),int(P[i,1]+H); x0,x1,z0,z1=max(ci-R0,0),min(ci+R0+1,N),max(cj-R0,0),min(cj+R0+1,N)
    d=np.hypot(X[z0:z1,x0:x1]-P[i,0],Z[z0:z1,x0:x1]-P[i,1]); e=np.clip(d-(W+2.6),0,None)
    U[z0:z1,x0:x1]=np.minimum(U[z0:z1,x0:x1],ry[i]+e*(1.75+.7*nz[z0:z1,x0:x1])+np.clip(d-30,0,99)*3)
    if not bri[i]: Lw[z0:z1,x0:x1]=np.maximum(Lw[z0:z1,x0:x1],ry[i]-0.1-e*(1.15+.5*nz[z0:z1,x0:x1])-np.clip(e-6,0,99)*.9)
h=np.minimum(h,U); h=np.maximum(h,Lw)
# exact bed under the asphalt
tree=cKDTree(P); D,I=tree.query(np.c_[X.ravel(),Z.ravel()],distance_upper_bound=40,workers=-1); D=D.reshape(N,N); I=np.where(I>=n,0,I).reshape(N,N)
near=D<40; dx=X-P[I,0]; dz=Z-P[I,1]; al=dx*t['T'][I,0]+dz*t['T'][I,1]; lat=dx*t['R'][I,0]+dz*t['R'][I,1]
gy=np.gradient(ry,ds); bed=ry[I]+gy[I]*np.clip(al,-2,2)-t['bank'][I]*np.clip(lat,-7.5,7.5)
w=np.clip((9.0-D)/2.6,0,1); w=w*w*(3-2*w); open_=near&~tun[I]&~bri[I]
under=np.where(D<5.6,0.32,0.32-0.30*np.clip((D-5.6)/1.3,0,1))
h=np.where(open_,h*(1-w)+(bed-under)*w,h)
bz=near&bri[I]&(D<9); h=np.where(bz,np.minimum(h,bed-3.2-1.5*np.clip(D/9,0,1)),h)
# smooth the worst single-cell steps away from the road bed and portals
soft=gf(h,1.0); m=np.clip((D-8.5)/4,0,1)*np.where(tun[I]&(D<12),0,1); h=h*(1-m*.65)+soft*m*.65
# portal holes: cells where the hill face would cut the bore
hole=np.zeros((N,N),bool)
for a,b in TUN:
    for e in (a,b):
        i=np.argmin(abs(s-e)); T=t['T'][i]; Rr=t['R'][i]; A=(X-P[i,0])*T[0]+(Z-P[i,1])*T[1]; B=(X-P[i,0])*Rr[0]+(Z-P[i,1])*Rr[1]
        hole|=(abs(A)<3.2)&(abs(B)<6.4)
# the bore itself: hill well above the crown right up to the portal plane, open road bed outside it
for a,b in TUN:
    for e,sgn in ((a,1),(b,-1)):
        i=np.argmin(abs(s-e)); T=t['T'][i]; Rr=t['R'][i]; A=((X-P[i,0])*T[0]+(Z-P[i,1])*T[1])*sgn; B=(X-P[i,0])*Rr[0]+(Z-P[i,1])*Rr[1]; near_=(abs(A)<26)&(abs(B)<10.5)
        ins=near_&(A>=0); h=np.where(ins,np.maximum(h,ry[i]+9.7+.12*np.clip(A,0,20)),h); out_=near_&(A<0)&(A>-14)&(abs(B)<7.2); h=np.where(out_,np.minimum(h,bed-.3),h)
for a,b in TUN:
    m=near&tun[I]&(D<8)&(np.minimum(abs(I*ds-a),abs(I*ds-b))>3); h=np.where(m,np.maximum(h,ry[I]+9.7),h)
print('height',h.min().round(1),h.max().round(1))
# maps
gxh=np.gradient(h,axis=1); gzh=np.gradient(h,axis=0); L=np.sqrt(gxh**2+gzh**2+1); slope=np.sqrt(gxh**2+gzh**2)
gb=gf(slope,1.6); nn=fbm(X,Z,45,111,4)
rock=np.clip((gb-0.78+.35*nn)/.35,0,1); rock=np.maximum(rock,np.clip((gf(h,3)-h-0.0)*-0.5+(fbm(X,Z,70,121,5)-.33)*4,0,1)*.8*(gb>.3))
sand=np.clip((4.5+3*nn-h)/3,0,1)*np.clip((1.1-gb)/.4,0,1)
inland=np.clip(sd/120,0,1)
fmask=np.clip((fbm(X,Z,230,131,4)*1.6+.22+.35*np.exp(-(((X-330)/330)**2+((Z+400)/230)**2))-.35*np.exp(-(((X+300)/260)**2+((Z-300)/300)**2)))*2.2,0,1)*np.clip((sd-14)/40,0,1)*np.clip((1.05-gb)/.35,0,1)
gravel=np.clip((9.6+1.4*nn-D)/2.4,0,1)*near*(~tun[I])
ao=np.clip(1-np.clip(gf(h,9)-h,0,None)/16,0.35,1)*np.clip(1-np.clip(gf(h,34)-h,0,None)/75,.5,1)
# ---- vegetation -------------------------------------------------------------
def hs(x,z): return map_coordinates(h,[np.asarray(z)+H,np.asarray(x)+H],order=1,mode='nearest')
def samp(a,x,z): return map_coordinates(a.astype(np.float32),[np.asarray(z)+H,np.asarray(x)+H],order=1,mode='nearest')
def scatter(count,dens,sep,seed,lim=1000):
    r=np.random.default_rng(seed); x=r.uniform(-lim,lim,count); z=r.uniform(-lim,lim,count); k=r.random(count)<samp(dens,x,z); x,z=x[k],z[k]
    tr=cKDTree(np.c_[x,z]); keep=np.ones(len(x),bool)
    pairs=tr.query_pairs(sep,output_type='ndarray')
    for a,b in pairs[np.argsort(pairs[:,0])] if len(pairs) else []:
        if keep[a] and keep[b]: keep[b]=False
    return x[keep],z[keep]
clear=lambda m:np.where(D<m,0,1)
tunrun=np.where(near&tun[I]&(D<9),0,1)
flat=np.clip((1.0-gb)/.4,0,1); landm=(sd>9)&(h>5)
canopy=np.zeros((N,N),np.float32); trees={}
def stamp(x,z,r):
    for a,b in zip(x,z): cv2.circle(canopy,(int(a+H),int(b+H)),int(r),1.0,-1)
def pack(x,z,seed,smin,smax,sink=.1):
    r=np.random.default_rng(seed); k=len(x); return np.c_[x,hs(x,z)-sink,z,r.uniform(0,2*np.pi,k),r.uniform(smin,smax,k),r.random(k)].astype('<f4')
road_edge=np.clip((26-D)/10,0,1)
x,z=scatter(60000,clear(9.5)*landm*flat*tunrun*np.clip(fmask*.55+.012+.05*road_edge*(nn>-.1),0,1),6.2,201); trees['pine']=pack(x,z,1,.78,1.28,.25); stamp(x,z,4)
occ=1-(cv2.GaussianBlur(canopy,(0,0),1.5)>.2)
x,z=scatter(60000,clear(9.0)*landm*flat*tunrun*occ*np.clip((1-fmask)*.10*inland+.10*fmask,0,1),5.5,202); trees['oak']=pack(x,z,2,.7,1.25,.2); stamp(x,z,3)
# cypress rows follow stretches of the road and the villas
cx,cz=[],[]
for a,b,side,st in ((40,170,1,9),(3820,3990,-1,10),(4080,4210,1,9),(2640,2760,-1,11),(1290,1400,1,10)):
    for q in np.arange(a,b,st):
        i=int(q/ds)%n; o=side*(W+6.2+.5*rng.random()); cx.append(P[i,0]+t['R'][i,0]*o); cz.append(P[i,1]+t['R'][i,1]*o)
x,z=scatter(9000,clear(11)*landm*flat*tunrun*(1-canopy)*np.clip(fbm(X,Z,120,141,3)*2-.35,0,.4),4,203); cx=np.r_[cx,x]; cz=np.r_[cz,z]
ok=(samp(sd,cx,cz)>8)&(samp(gb,cx,cz)<1.3); trees['cypress']=pack(cx[ok],cz[ok],3,.75,1.25,.2); stamp(cx[ok],cz[ok],1)
x,z=scatter(260000,clear(7.9)*(sd>4)*(h>3)*tunrun*np.clip((1.5-gb)/.5,0,1)*np.clip(.16+.45*np.clip(fbm(X,Z,38,151,3)+.1,0,1)+.25*road_edge,0,1),1.7,204); trees['shrub']=pack(x,z,4,.65,1.7,.08)
x,z=scatter(60000,clear(8.6)*(sd>-7)*tunrun*np.clip(rock*.16+.25*np.exp(-((sd)/6.)**2)+.004,0,1),2.6,205); trees['rock']=pack(x,z,5,.5,1.9,.25)
# roadside grass, dense near the asphalt
r=np.random.default_rng(9); m=230000; i=r.integers(0,n,m); o=(W+1.15+22*r.random(m)**1.9)*np.where(r.random(m)<.5,-1,1)
gx=P[i,0]+t['R'][i,0]*o+r.uniform(-1,1,m)*t['T'][i,0]; gz=P[i,1]+t['R'][i,1]*o+r.uniform(-1,1,m)*t['T'][i,1]
k=(samp(D,gx,gz)>W+1.0)&(samp(rock,gx,gz)<.45)&(samp(sd,gx,gz)>3)&(samp(gb,gx,gz)<1.1)&~tun[i]&~bri[i]&(samp(fbm(X,Z,9,161,3),gx,gz)>-.22)
trees['grass']=pack(gx[k],gz[k],6,.6,1.35,.03)
for k_,v in trees.items(): v.tofile(f'{OUT}/inst_{k_}.bin'); print(k_,len(v))
canopy=cv2.GaussianBlur(canopy,(0,0),2.5)
# ---- barriers: 0 none, 1 stone parapet, 2 steel rail -------------------------
bar=np.zeros((2,n),np.uint8)
for si,sg in enumerate((-1,1)):
    dr=[]
    for o in (9.5,13,18):
        dr.append(ry-hs(P[:,0]+sg*t['R'][:,0]*o,P[:,1]+sg*t['R'][:,1]*o)-(sg*t['bank']*W))
    need=(np.array(dr)>[[1.3],[2.4],[4.0]]).any(0)
    need|=(abs(t['k'])>1/45)&(np.sign(t['k'])==-sg)          # outside of tight corners
    need=np.convolve(np.r_[need[-12:],need,need[:12]],np.ones(17),'same')[12:-12]>0
    need=~(np.convolve(np.r_[~need[-12:],~need,~need[:12]],np.ones(13),'same')[12:-12]>0)|need
    need&=~tun; stone=(s<1240)|(s>3640)|((s>2600)&(s<2830))
    bar[si]=np.where(need&~bri,np.where(stone,1,2),0)
print('barrier %',(bar>0).mean(1).round(2))
# ---- far landscape 48 m grid ------------------------------------------------
print('far'); FR=48.; FH=9600.; fa=np.arange(-FH,FH+1,FR); FX,FZ=np.meshgrid(fa,fa)
fsd=coast_sd(FR,FH)+90*fbm(FX,FZ,700,3,4)*np.clip((np.hypot(FX,FZ)-1100)/900,0,1)
# islands and a cape across the bay
for px,pz,rr in ((-4300,-2500,900),(-5600,-900,520),(-3300,3900,1000),(-1500,5200,1200),(-7000,2400,700)):
    fsd=np.maximum(fsd,rr*(1-np.hypot((FX-px)/1.6,(FZ-pz))/rr)*.55+160*fbm(FX,FZ,600,171,4))
fh=natural(FX,FZ,fsd); inner=(abs(FX)<H-60)&(abs(FZ)<H-60); hi=hs(np.clip(FX,-H,H),np.clip(FZ,-H,H)); fh=np.where(inner,hi-30,fh)
edge=(np.maximum(abs(FX),abs(FZ))<=H+FR)&~inner; fh=np.where(edge,np.minimum(fh,hi)-4,fh)
fh.astype('<f4').tofile(f'{OUT}/far.bin'); FN=len(fa)
# ---- write ------------------------------------------------------------------
hh=h.astype('<f4'); hh.tofile(f'{OUT}/height.bin')
np.packbits(hole).tofile(f'{OUT}/hole.bin')
def png(name,*c): cv2.imwrite(f'{OUT}/{name}.png',np.dstack([np.clip(q*255,0,255).astype(np.uint8) for q in (c[2],c[1],c[0])+tuple(c[3:])])[:2048,:2048])
png('splat',rock,fmask*np.clip(canopy*1.4+.25,0,1),sand,gravel)
png('tnormal',-gxh/L*.5+.5,-gzh/L*.5+.5,ao,np.where(hole,0,np.clip(1-canopy*.55,.02,1)))
cv2.imwrite(f'{OUT}/sea.png',np.clip((h[:2048,:2048]+30)*4,0,255).astype(np.uint8))
road=np.c_[t['x'],ry,t['z'],t['T'][:,0],t['T'][:,1],t['k'],t['bank'],bar[0],bar[1],tun,bri].astype('<f4'); road.tofile(f'{OUT}/road.bin')
json.dump(dict(n=n,ds=ds,length=t['L'],width=W,cols=road.shape[1],N=N,tunnels=TUN,bridges=BRI,far_n=FN,far_res=FR,far_half=FH),open(f'{OUT}/world.json','w'))
# preview
sun=np.array([-.94,.30,-.2]); sun/=np.linalg.norm(sun); sh=np.clip((-gxh*sun[0]+sun[1]-gzh*sun[2])/L,0,1)
c=np.dstack([np.full_like(h,90),np.full_like(h,140),np.full_like(h,150)])
for a,col in ((fmask,(40,80,50)),(rock,(120,140,160)),(sand,(150,190,210)),(gravel,(120,150,170))): c=c*(1-a[...,None])+np.array(col)*a[...,None]
c=c*(.35+.9*sh[...,None])*ao[...,None]; c[h<0]=(120,90,40); c[D<W]=(60,60,60); c[canopy>.5]*=.6
for q in np.where(tun)[0]: cv2.circle(c,(int(P[q,0]+H),int(P[q,1]+H)),3,(0,0,255),-1)
for q in np.where(bri)[0]: cv2.circle(c,(int(P[q,0]+H),int(P[q,1]+H)),3,(255,255,0),-1)
for si,sg in enumerate((-1,1)):
    for q in np.where(bar[si])[0]: cv2.circle(c,(int(P[q,0]+sg*t['R'][q,0]*7+H),int(P[q,1]+sg*t['R'][q,1]*7+H)),1,(0,200,255) if bar[si,q]==1 else (255,200,200),-1)
cv2.imwrite(PREVIEW+'/world.jpg',cv2.resize(np.clip(c,0,255).astype(np.uint8),(1400,1400),interpolation=cv2.INTER_AREA))

im=np.full((420,1800,3),255,np.uint8)
for o,c in ((-14,(255,120,0)),(14,(0,140,0)),(-30,(255,200,150)),(30,(150,220,150))):
    y=hs(P[:,0]+t['R'][:,0]*o,P[:,1]+t['R'][:,1]*o); cv2.polylines(im,[np.c_[np.arange(n)*1800/n,410-y*2.2].astype(np.int32)],False,c,1)
cv2.polylines(im,[np.c_[np.arange(n)*1800/n,410-ry*2.2].astype(np.int32)],False,(0,0,0),2); cv2.imwrite(PREVIEW+'/prof.png',im)
