"""Terrain chunks, road ribbon, barrier colliders, baked sun/sky light and final instance lists -> ../world"""
import numpy as np, json, os, cv2
from scipy.ndimage import gaussian_filter as gf, gaussian_filter1d as g1, map_coordinates
from scipy.spatial import cKDTree
from scipy.interpolate import CubicSpline
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','world'); I=json.load(open(OUT+'/world.json')); N=I['N']; H=1024
h=np.fromfile(OUT+'/height.bin','<f4').reshape(N,N); road=np.fromfile(OUT+'/road.bin','<f4').reshape(-1,I['cols']).astype(float); n=len(road); ds=I['ds']; W=I['width']; LEN=I['length']
gx=np.gradient(h,axis=1); gz=np.gradient(h,axis=0); Ln=np.sqrt(gx**2+gz**2+1); NX,NY,NZ=-gx/Ln,1/Ln,-gz/Ln
blob=open(OUT+'/mesh.bin','wb'); index=[]
def put(name,kind,p,nr,idx,uv=None,col=None,tan=None,**kw):
    e=dict(name=name,kind=kind,nv=len(p),ni=len(idx)*3,off=blob.tell(),uv=uv is not None,col=col is not None,tan=tan is not None,**kw)
    for a,t in ((p,'<f4'),(nr,'<f4'),(idx,'<i4'),(uv,'<f4'),(col,'<f4'),(tan,'<f4')):
        if a is not None: blob.write(np.ascontiguousarray(a,dtype=t).tobytes())
    index.append(e)
# ---- terrain chunks with skirts; triangles wound clockwise from above (Godot front face)
C=128; rp=cKDTree(road[:,[0,2]])
def chunk(ci,cj,st):
    k=C//st+1; jj=np.arange(k)*st+ci*C; ii=np.arange(k)*st+cj*C; J,Ii=np.meshgrid(jj,ii); p=np.dstack([J-H,h[Ii,J],Ii-H]).reshape(-1,3); q=np.dstack([NX[Ii,J],NY[Ii,J],NZ[Ii,J]]).reshape(-1,3)
    a=np.arange(k*k).reshape(k,k); t=[np.c_[a[:-1,:-1].ravel(),a[:-1,1:].ravel(),a[1:,:-1].ravel()],np.c_[a[:-1,1:].ravel(),a[1:,1:].ravel(),a[1:,:-1].ravel()]]
    base=k*k; P=[p];Q=[q]
    for e,rev in ((a[0],True),(a[-1],False),(a[:,0],False),(a[:,-1],True)):
        P.append(p[e]-[0,1.2*st+1,0]); Q.append(q[e]); s=np.arange(k)+base; base+=k; f=np.r_[np.c_[e[:-1],e[1:],s[:-1]],np.c_[e[1:],s[1:],s[:-1]]]; t.append(f[:,::-1] if rev else f); t.append(f if rev else f[:,::-1])
    return np.vstack(P),np.vstack(Q),np.vstack(t)
nc=0
for cj in range(16):
    for ci in range(16):
        b=h[cj*C:cj*C+C+1,ci*C:ci*C+C+1]
        if b.max()<-4: continue
        d=rp.query([ci*C+64-H,cj*C+64-H])[0]; near=d<64*1.42+40; lods=[1,2,4,8] if near else [2,4,8]
        for q,st in enumerate(lods):
            p,q_,t=chunk(ci,cj,st); lo=0 if q==0 else {2:150,4:330,8:700}[st]; hi={1:150,2:330,4:700,8:0}[st]; put(f'terrain_{ci}_{cj}_{st}','terrain',p,q_,t,lo=lo,hi=hi,step=st); nc+=1
print('chunks',nc)
fn=I['far_n']; F=np.fromfile(OUT+'/far.bin','<f4').reshape(fn,fn); r=I['far_res']; fa=np.arange(fn)*r-I['far_half']; X,Z=np.meshgrid(fa,fa); fx,fz=np.gradient(F,r,axis=1),np.gradient(F,r,axis=0); fl=np.sqrt(fx**2+fz**2+1)
a=np.arange(fn*fn).reshape(fn,fn); k=(np.maximum.reduce([F[:-1,:-1],F[1:,:-1],F[:-1,1:],F[1:,1:]])>-3)&~((abs(X[:-1,:-1]+r/2)<H-90)&(abs(Z[:-1,:-1]+r/2)<H-90))
t=np.r_[np.c_[a[:-1,:-1][k],a[:-1,1:][k],a[1:,:-1][k]],np.c_[a[:-1,1:][k],a[1:,1:][k],a[1:,:-1][k]]]; u,inv=np.unique(t,return_inverse=True)
put('far','far',np.c_[X.ravel(),F.ravel(),Z.ravel()][u],np.c_[(-fx/fl).ravel(),(1/fl).ravel(),(-fz/fl).ravel()][u],inv.reshape(-1,3)); print('far tris',len(t))
# ---- road: 1 m rings from a spline through the 2 m samples
s2=np.arange(n+1)*ds; w=lambda c:np.r_[road[:,c],road[0,c]]; per=lambda c:CubicSpline(s2,w(c),bc_type='periodic')
M=int(round(LEN)); sm=np.arange(M+1)*LEN/M; cx,cy,cz=per(0),per(1),per(2); x,y,z=cx(sm),cy(sm),cz(sm); T=np.c_[cx(sm,1),cy(sm,1),cz(sm,1)]; Tl=np.linalg.norm(T[:,[0,2]],axis=1); tx,tz=T[:,0]/Tl,T[:,2]/Tl; bank=per(6)(sm); kk=per(5)(sm)
tun=np.interp(sm,s2,w(9))>.5; bri=np.interp(sm,s2,w(10))>.5
# hard = verge squeezed on bridges / in tunnels
hard=np.clip(g1((tun|bri).astype(float),1.2,mode='wrap')*1.0,0,1); hard=np.where(tun|bri,1,np.where(hard>.02,hard,0))
lat=np.array([-W-2.5,-W-1.75,-W-.9,-W-.2,-W*.5,0,W*.5,W+.2,W+.9,W+1.75,W+2.5]); dy=np.array([-.72,-.13,-.035,0,.02,.03,.02,0,-.035,-.13,-.72])
lh=np.array([-W-1.0,-W-.75,-W-.45,-W-.2,-W*.5,0,W*.5,W+.2,W+.45,W+.75,W+1.0]); LT=lat*(1-hard[:,None])+lh*hard[:,None]; DY=dy*(1-hard[:,None])+np.where(abs(lat)<W,dy,-.02)*hard[:,None]
Px=x[:,None]-tz[:,None]*LT; Pz=z[:,None]+tx[:,None]*LT; Py=y[:,None]-bank[:,None]*np.clip(LT,-7,7)+DY
P=np.dstack([Px,Py,Pz]); dl=np.gradient(P,axis=1); da=np.gradient(P,axis=0); da[0]=da[-1]=(P[1]-P[-2])/2; Nn=np.cross(dl,da); Nn*=np.sign(Nn[...,1:2]); Nn/=np.linalg.norm(Nn,axis=2,keepdims=True)
tn=dl/np.linalg.norm(dl,axis=2,keepdims=True); tan=np.dstack([tn,np.full(tn.shape[:2],1.)]); uv=np.dstack([LT,np.repeat(sm[:,None],11,1)]); grip=np.clip(abs(kk)*30,0,1)
col=np.dstack([np.repeat(hard[:,None],11,1),np.repeat(tun[:,None].astype(float),11,1),np.repeat(grip[:,None],11,1),np.repeat((kk[:,None]>0).astype(float),11,1)])
seg=100
for i in range(0,M,seg):
    j=min(i+seg,M)+1; q=lambda A:A[i:j].reshape(-1,A.shape[2]); a=np.arange((j-i)*11).reshape(j-i,11); t=np.r_[np.c_[a[:-1,:-1].ravel(),a[1:,:-1].ravel(),a[:-1,1:].ravel()],np.c_[a[:-1,1:].ravel(),a[1:,:-1].ravel(),a[1:,1:].ravel()]]
    put(f'road_{i//seg}','road',q(P),q(Nn),t,q(uv),q(col),q(tan))
# ---- barrier collision prisms
def strip(name,sd,i0,i1,l0,l1,y0,y1,kind):
    i=np.arange(i0,i1+1)%M; f=lambda l,yy:np.c_[x[i]-tz[i]*sd*l,y[i]-bank[i]*np.clip(sd*l,-7,7)+yy,z[i]+tx[i]*sd*l]; A,B,Cc,D=f(l0,y0),f(l0,y1),f(l1,y1),f(l1,y0); V=np.stack([A,B,Cc,D],1); m=len(i); a=np.arange(m*4).reshape(m,4); t=[]
    for u in range(4): v=(u+1)%4; t+=[np.c_[a[:-1,u],a[1:,u],a[:-1,v]],np.c_[a[:-1,v],a[1:,u],a[1:,v]]]
    t.append(np.array([[a[0,0],a[0,1],a[0,2]],[a[0,0],a[0,2],a[0,3]],[a[-1,0],a[-1,2],a[-1,1]],[a[-1,0],a[-1,3],a[-1,2]]])); put(name,kind,V.reshape(-1,3),np.zeros((m*4,3)),np.vstack(t))
b=0; near=np.minimum((sm[:-1]/ds).round().astype(int),n-1)%n
for si,sd in enumerate((-1,1)):
    typ=np.where(tun[:-1],4,np.where(bri[:-1],3,road[near,7+si].round().astype(int))); i=0
    while i<M:
        j=i
        while j<M and typ[j]==typ[i]: j+=1
        if typ[i]: l0,l1,y1,k={1:(W+1.40,W+1.86,.95,'col_stone'),2:(W+1.33,W+1.6,.95,'col_steel'),3:(W+.95,W+1.35,1.05,'col_stone'),4:(W+.95,W+1.6,3.2,'col_stone')}[typ[i]]; strip(f'wall_{b}',sd,i,j,l0,l1,-.8,y1,k); b+=1
        i=j
print('barrier strips',b)
blob.close(); 
# ---- baked light: soft sun visibility + horizon ambient occlusion
el=np.radians(13.); az=np.arctan2(-.2,-.94); sx,sz=np.cos(az),np.sin(az); I['sun']=[float(np.cos(el)*sx),float(np.sin(el)),float(np.cos(el)*sz)]
hf=h.astype(np.float32); big=cv2.resize(hf[:2048,:2048],(1024,1024),interpolation=cv2.INTER_AREA)
def shift(a,dx,dz): return cv2.warpAffine(a,np.float32([[1,0,dx],[0,1,dz]]),(a.shape[1],a.shape[0]),flags=cv2.INTER_LINEAR|cv2.WARP_INVERSE_MAP,borderMode=cv2.BORDER_REPLICATE)
vis=np.ones((2048,2048),np.float32); src=hf[:2048,:2048]; d=1.5
while d<900: c=shift(src,sx*d,sz*d)-(src+.35+d*np.tan(el)); vis=np.minimum(vis,1-np.clip(c/(d*.016)+.5,0,1)); d*=1.045; d+=.6
sky=np.zeros_like(big); K=12
for q in range(K):
    t=2*np.pi*q/K; hz=np.zeros_like(big); d=2.
    while d<260: hz=np.maximum(hz,(shift(big,np.cos(t)*d/2,np.sin(t)*d/2)-big-.3)/d); d=d*1.35+1
    sky+=1-hz/np.sqrt(1+hz*hz)
sky=cv2.resize(gf(sky/K,.7),(2048,2048),interpolation=cv2.INTER_CUBIC); json.dump(I,open(OUT+'/world.json','w'))
cv2.imwrite(OUT+'/light.png',np.dstack([np.zeros_like(sky),np.clip(sky**1.25,0,1)*255,np.clip(vis,0,1)*255]).astype(np.uint8)); print('sunlit',vis.mean().round(2),'road sunlit',vis[(road[:,2]+H).astype(int),(road[:,0]+H).astype(int)].mean().round(2))
# ---- final instances (houses cleared, cliffs added)
hs=lambda a,x,z:map_coordinates(a,[np.asarray(z)+H,np.asarray(x)+H],order=1,mode='nearest'); hou=np.array(json.load(open(OUT+'/houses.json')))
for k in ('pine','oak','cypress','shrub','rock','grass'):
    v=np.fromfile(f'{OUT}/inst_{k}.bin','<f4').reshape(-1,6); keep=np.ones(len(v),bool); pad={'pine':3,'oak':2.5,'rock':1}.get(k,0)
    for a,b_,r_ in hou: keep&=np.hypot(v[:,0]-a,v[:,2]-b_)>r_*.82+pad
    v[keep].tofile(f'{OUT}/use_{k}.bin')
rng=np.random.default_rng(5); sl=gf(np.hypot(gx,gz),1.5); cnt=60000; px,pz=rng.uniform(-1000,1000,cnt),rng.uniform(-1000,1000,cnt); D=rp.query(np.c_[px,pz],workers=-1); dd=D[0]; nt=road[D[1],9]<.5; ss=hs(sl,px,pz); hy=hs(h,px,pz)
k=(ss>.95)&(dd>8.3)&(hy>-1)&nt&(rng.random(cnt)<np.where(dd<45,1,.35)); px,pz,dd,hy=px[k],pz[k],dd[k],hy[k]; tr=cKDTree(np.c_[px,pz]); keep=np.ones(len(px),bool)
for a,b_ in tr.query_pairs(4.2,output_type='ndarray'):
    if keep[a] and keep[b_]: keep[b_]=False
px,pz,dd,hy=px[keep],pz[keep],dd[keep],hy[keep]; yaw=np.arctan2(-hs(gf(gx,2),px,pz),-hs(gf(gz,2),px,pz)); sc=np.minimum(rng.uniform(.8,1.9,len(px)),np.clip((dd-6.6)/2.6,.35,2)); 
c=np.c_[px,hy-1.1*sc,pz,yaw+rng.uniform(-.25,.25,len(px)),sc,rng.random(len(px))].astype('<f4'); c.tofile(OUT+'/use_cliff.bin'); print('cliffs',len(c))
json.dump(index,open(OUT+'/mesh.json','w'))
# ---- ocean normal map from a wind-wave spectrum (tileable)
m=1024; f=np.fft.fftfreq(m)*m; fx,fz=np.meshgrid(f,f); kq=np.hypot(fx,fz)+1e-6; dirw=(np.abs(fx*.86+fz*.5)/kq)**1.6*.85+.15; amp=np.exp(-(3.2/kq)**2)/kq**1.92*dirw*np.exp(-(kq/330)**2); rr=np.random.default_rng(2); sp=amp*np.exp(1j*rr.uniform(0,2*np.pi,(m,m)))
ht=np.real(np.fft.ifft2(sp)); gx_=np.real(np.fft.ifft2(sp*1j*fx)); gz_=np.real(np.fft.ifft2(sp*1j*fz)); s=1/np.std(gx_)*.24; nn=np.dstack([-gx_*s,-gz_*s,np.ones((m,m))]); nn/=np.linalg.norm(nn,axis=2,keepdims=True); hn=(ht-ht.min())/(ht.max()-ht.min()); A='../assets/tex/'; A=os.path.join(OUT,A)
cv2.imwrite(A+'ocean_n.png',(np.dstack([hn,nn[...,1]*.5+.5,nn[...,0]*.5+.5])*255).astype(np.uint8))
# general purpose noise: R fine fbm, G broad fbm, B cells, A white
def tn_(o,s_): 
    q=np.random.default_rng(s_).normal(size=(512,512)); F_=np.fft.fft2(q); a=np.hypot(*np.meshgrid(np.fft.fftfreq(512)*512,np.fft.fftfreq(512)*512))+1e-3; z_=np.real(np.fft.ifft2(F_/a**o*(a>.5))); z_=(z_-z_.mean())/z_.std(); return np.clip(z_*.19+.5,0,1)
cv2.imwrite(A+'noise.png',(np.dstack([tn_(.6,3),tn_(1.9,2),tn_(1.15,1),np.random.default_rng(4).random((512,512))])*255).astype(np.uint8))
