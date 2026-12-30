"""Packs Poly Haven sets: *_d (albedo + height), *_n (normal xy, roughness, ao). usage: textures.py <src> <out>"""
import cv2,sys,os,numpy as np
from concurrent.futures import ThreadPoolExecutor
src,out=sys.argv[1:3]
SETS=dict(asphalt_track=2048,asphalt_02=2048,asphalt_04=2048,withered_grass=2048,sparse_grass=2048,forest_ground_04=2048,rock_face_03=2048,marble_cliff_03=2048,coast_sand_01=1024,sandy_gravel_02=1024,yellow_stone_wall=2048,concrete_layers_02=2048,white_stucco=1024,clay_roof_tiles_02=1024,pine_bark=1024)
def go(k):
    s=SETS[k]; g=lambda n,f:cv2.resize(cv2.imread(f'{src}/{k}/{n}.jpg',f),(s,s),interpolation=cv2.INTER_AREA) if os.path.exists(f'{src}/{k}/{n}.jpg') else None
    d,n,r,h,a=g('diff',1),g('nor',1),g('rough',0),g('disp',0),g('ao',0); one=np.full((s,s),255,np.uint8); h=one//2 if h is None else cv2.normalize(h,None,0,255,cv2.NORM_MINMAX); a=one if a is None else a
    cv2.imwrite(f'{out}/{k}_d.png',np.dstack([d,h]),[cv2.IMWRITE_PNG_COMPRESSION,6]); cv2.imwrite(f'{out}/{k}_n.png',np.dstack([r,n[...,1],n[...,2],a]),[cv2.IMWRITE_PNG_COMPRESSION,6]); return k,d.reshape(-1,3).mean(0)[::-1].round()
with ThreadPoolExecutor(6) as ex:
    for k,m in ex.map(go,SETS): print(k,m)
