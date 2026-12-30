"""Packs the baked plant cards into one 4x4 atlas (albedo+alpha, normal). usage: foliage_atlas.py <cards dir> <out dir>"""
import cv2,numpy as np,sys,os
src,out=sys.argv[1:3]; T=1024; rng=np.random.default_rng(3)
def load(n,key=False):
    a=cv2.imread(f'{src}/{n}_a.png',-1).astype(np.float32)/255; m=cv2.imread(f'{src}/{n}_n.png',-1).astype(np.float32)/255
    if key:  # JPG source had no alpha: near-black texels are background
        k=(a[...,:3].max(2)>.075).astype(np.float32); a[...,3]*=k
    rgb=a[...,:3]*a[...,3:]; nn=(m[...,:3]*2-1)*a[...,3:]
    q=np.dstack([rgb,nn,a[...,3:]]); return cv2.resize(q,(T,T),interpolation=cv2.INTER_AREA)   # premultiplied
def xf(q,ang,sc,tx,ty,flip=False,bright=1.):
    if flip: q=q[:,::-1].copy(); q[...,5]*=-1            # BGR order: channel 5 is normal x
    M=cv2.getRotationMatrix2D((T/2,T/2),ang,sc); M[:,2]+=(tx*T,ty*T); r=cv2.warpAffine(q,M,(T,T),flags=cv2.INTER_AREA)
    c,s=np.cos(np.radians(ang)),np.sin(np.radians(ang)); nx,ny=r[...,5].copy(),r[...,4].copy(); r[...,5]=nx*c-ny*s; r[...,4]=nx*s+ny*c; r[...,:3]*=bright; return r
def over(d,q): return q+d*(1-q[...,6:])
def comp(items):
    d=np.zeros((T,T,7),np.float32)
    for q in items: d=over(d,q)
    return d
L={n:load(n) for n in ('pine0','pine1','pine2','pine3','oak1','fir0','fir1','shrub0','shrub1','shrub4','shrub5','grass0','grass1')}
L.update({n:load(n,True) for n in ('shrub2','shrub3','shrub6','shrub7','grass2')})
def clump(names,k,sc,spread,seed,up=False):
    r=np.random.default_rng(seed); it=[]
    for i in range(k):
        a=r.uniform(-32,32) if up else r.uniform(0,360); t=i/k; rad=spread*(1-t*.7)*np.sqrt(r.random()); th=r.uniform(0,6.28)
        it.append(xf(L[names[i%len(names)]],a,sc*r.uniform(.85,1.15),rad*np.cos(th),rad*np.sin(th),r.random()<.5,.55+.45*t))
    return comp(it)
tiles=[clump(['pine3'],9,.50,.36,1),clump(['pine3','pine0','pine3','pine1'],10,.46,.36,2),clump(['oak1'],9,.44,.34,3),clump(['oak1'],11,.38,.36,4),
 clump(['fir0','fir1'],9,.7,.2,5,True),clump(['fir1','fir0'],8,.62,.24,6,True),L['shrub0'],L['shrub1'],
 L['shrub2'],L['shrub3'],L['shrub4'],L['shrub5'],L['shrub6'],
 comp([xf(L['grass0' if i%2 else 'grass1'],0,.8,x,.12,i%3==0,.75+.25*i/7) for i,x in enumerate((-.3,.3,-.18,.2,-.05,.1,0))]),
 comp([xf(L['grass2'],0,.95,x,.02,i%2==0,.8) for i,x in enumerate((-.22,.2,.05))]+[xf(L['grass0'],0,.8,x,.12,False,.9) for x in (-.1,.12)]),L['shrub7']]
A=np.zeros((4*T,4*T,4),np.float32); Nn=np.zeros((4*T,4*T,3),np.float32)
for i,q in enumerate(tiles):
    q=q.copy(); q[:6]=q[-6:]=0; q[:,:6]=q[:,-6:]=0; al=q[...,6]
    # bleed colour outwards so mips never pick up a dark halo
    acc=q.copy(); lvl=[q]
    while lvl[-1].shape[0]>2: lvl.append(cv2.resize(lvl[-1],None,fx=.5,fy=.5,interpolation=cv2.INTER_AREA))
    f=lvl[-1]
    for l in lvl[-2::-1]: f=cv2.resize(f,(l.shape[1],l.shape[0]),interpolation=cv2.INTER_LINEAR); f=l+f*(1-np.clip(l[...,6:],0,1))
    f=f/np.maximum(f[...,6:],1e-4); y,x=divmod(i,4); A[y*T:y*T+T,x*T:x*T+T,:3]=f[...,:3]; A[y*T:y*T+T,x*T:x*T+T,3]=al
    n=f[...,3:6]; n/=np.maximum(np.linalg.norm(n,axis=2,keepdims=True),1e-4); Nn[y*T:y*T+T,x*T:x*T+T]=n*.5+.5
cv2.imwrite(f'{out}/foliage_a.png',np.clip(A*255,0,255).astype(np.uint8)); cv2.imwrite(f'{out}/foliage_n.png',np.clip(cv2.resize(Nn,(2048,2048),interpolation=cv2.INTER_AREA)*255,0,255).astype(np.uint8))
p=A[...,:3]*A[...,3:]+np.array([.8,.7,.55])*(1-A[...,3:]); cv2.imwrite(os.environ.get('PONENTE_PREVIEW','/tmp')+'/atlas.jpg',cv2.resize(np.clip(p*255,0,255).astype(np.uint8),(1200,1200),interpolation=cv2.INTER_AREA))
