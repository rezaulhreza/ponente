"""Track centreline: control points -> smooth closed spline sampled every DS metres."""
import numpy as np
from scipy.interpolate import CubicSpline, PchipInterpolator
from scipy.ndimage import gaussian_filter1d
PREVIEW = __import__("os").environ.get("CORNICHE_PREVIEW", "/tmp")
DS = 2.0
# x (east), z (south), y (height).  Sea lies west and south, and an inlet cuts in from the north-west.
CP = np.array([
 (-545, 440,20),(-568, 320,22),(-622, 200,26),(-590,  75,31),(-640, -60,37),(-660,-190,42),(-600,-315,46),
 (-470,-385,49),(-310,-405,50),(-150,-405,52),(-30,-440,57),( 90,-505,65),(220,-535,73),(318,-528,80),
 (362,-497,84),(332,-462,88),(235,-452,94),(150,-425,100),(112,-388,104),(140,-350,108),(235,-335,112),(340,-292,116),
 (440,-262,118),(545,-205,117),(612,-105,112),(596,  10,104),(505,  70, 96),(395, 88,87),(318,122, 80),(302,166,75),
 (345,198, 71),(425,226, 66),(462,272, 62),(428,316,57.5),(340,328, 53),(262,372,48),(190,450, 42),( 80,470, 37),(-30,500, 32),
 (-150,570, 26),(-262,560,23),(-345,512,21.5),(-425,540,20),(-508,528,19.5),
],float)
WIDTH = 4.6   # half width of the asphalt
def build():
    p=CP[:,:2]; q=np.vstack([p,p[:1]])
    t=np.r_[0,np.cumsum(np.linalg.norm(np.diff(q,axis=0),axis=1)**0.5)]
    cs=CubicSpline(t,q,bc_type='periodic')
    u=np.linspace(0,t[-1],60001); c=cs(u); L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(c,axis=0),axis=1))]
    n=int(round(L[-1]/DS)); s=np.linspace(0,L[-1],n,endpoint=False)
    xz=np.c_[np.interp(s,L,c[:,0]),np.interp(s,L,c[:,1])]
    xz=gaussian_filter1d(xz,6/DS,axis=0,mode='wrap')
    scp=np.interp(t,u,L)
    y=np.interp(s,scp,np.r_[CP[:,2],CP[0,2]]); y=gaussian_filter1d(y,46/DS,mode='wrap')
    # gentle crests and dips give the suspension something to do
    y+=0.35*np.sin(s*2*np.pi/ (L[-1]/29))*np.clip(np.sin(s*2*np.pi/(L[-1]/7)),0,1)
    d=np.roll(xz,-1,0)-np.roll(xz,1,0); T=d/np.linalg.norm(d,axis=1)[:,None]
    a=np.unwrap(np.arctan2(T[:,1],T[:,0])); k=(np.roll(a,-1)-np.roll(a,1)); k=(k+np.pi)%(2*np.pi)-np.pi; k/=2*DS
    k=gaussian_filter1d(k,6/DS,mode='wrap')
    R=np.c_[-T[:,1],T[:,0]]          # right-hand vector in x,z (y up, travelling along T)
    bank=gaussian_filter1d(np.clip(k*2.6,-0.065,0.065),14/DS,mode='wrap')   # +ve: right turn, right edge low
    ds=L[-1]/n
    return dict(n=n,ds=ds,s=np.arange(n)*ds,x=xz[:,0],z=xz[:,1],y=y,T=T,R=R,k=k,bank=bank,L=L[-1])
if __name__=='__main__':
    import cv2
    t=build(); r=1/np.maximum(abs(t['k']),1e-5)
    g=np.gradient(t['y'],t['ds'])*100
    print('length',round(t['L']),'n',t['n'],'min radius',r.min().round(1),'grade',g.min().round(1),g.max().round(1))
    im=np.full((1000,1000,3),255,np.uint8)
    for i in range(t['n']):
        c=(int(np.clip((r[i]-15)/150,0,1)*200),60,int((1-np.clip((r[i]-15)/150,0,1))*255))
        cv2.circle(im,(int((t['x'][i]+1024)/2.048),int((t['z'][i]+1024)/2.048)),2,c,-1)
        if i%100==0: cv2.putText(im,f"{int(t['s'][i])} h{t['y'][i]:.0f}",(int((t['x'][i]+1024)/2.048)+6,int((t['z'][i]+1024)/2.048)),0,.36,(0,0,0),1)
    cv2.imwrite(PREVIEW+'/track.png',im)
