"""Reassign periocular vertices to the skull using fixed bilateral landmarks.
Pure NumPy. Input and output weights retain four channels and 8-bit precision.
"""
from pathlib import Path
import numpy as np,json
LANDMARKS={
'cheetah':(18,8,22,14),
'cheetah_dino':(40,21,22,14),
'elephant':(87,64,15,11),
'elephant_dino':(68,132,11,10),
'elephant_frost':(84,84,14,12),
'elephant_ocean':(79,59,16,14),
'elephant_sahara':(79,98,10,7),
'elephant_war':(87,93,14,11),
'flamingo':(53,65,14,18),
'flamingo_dino':(60,58,10,8),
'flamingo_frost':(53,60,16,20),
'flamingo_peacock':(50,69,15,18),
'rhino_lava':(72,125,13,9),
'rhino_ocean':(85,115,12,8),
'rhino_sahara':(56,122,13,9),
'tortoise':(43,47,22,16),
'tortoise_dino':(54,49,19,14),
'tortoise_gemshell':(66,90,24,14),
'tortoise_island':(54,20,25,20),
'tortoise_mesa':(46,32,23,17),
'tortoise_sahara':(48,95,10,8),
'tortoise_woodland':(43,33,22,17),
'flamingo_phoenix':(51,65,14,18),
'flamingo_thunderbird':(57,61,15,19),
'giraffe':(42,100,17,12),
'giraffe_acacia':(26,129,14,9),
'giraffe_amber':(39,65,11,8),
'giraffe_diamond':(44,102,17,12),
'giraffe_dino':(42,76,15,11),
'jackal':(90,9,21,14),
'jackal_dino':(98,8,24,14),
'jackal_ocean':(86,4,19,14),
'jackal_odin':(66,32,22,11),
'jackal_pharaoh':(66,22,22,13),
'jackal_sphinx':(59,70,13,8),
'jackal_zeus':(69,59,21,12),
'lion':(101,-17,23,15),
'lion_dino':(34,76,17,10),
'lion_moon':(87,15,24,14),
'lion_ocean':(80,6,17,14),
'lion_sahara':(17,15,10,8),
'lion_shadow':(110,-54,24,15),
'lion_sun':(98,4,23,17),
'meerkat':(63,15,16,17),
'meerkat_blackhole':(64,2,19,18),
'meerkat_dino':(55,-49,19,13),
'meerkat_star':(69,7,15,15),
'meerkat_storm':(75,1,43,29),
'rhino':(72,108,12,9),
'rhino_crystal':(62,120,12,9),
'rhino_dino':(68,108,10,9),
'rhino_earth':(74,132,12,10),
'cheetah_hurricane':(0,-50,15,12),
'cheetah_lightning':(-22,34,19,11),
'cheetah_thunder':(33,-47,19,14),
}
OFFSIDE={'cheetah':(55,-1),'cheetah_lightning':(133,0),'cheetah_thunder':(42,-2),'tortoise_sahara':(24,0),'jackal_dino':(0,0),'lion':(-3,0),'meerkat_dino':(-2,0),'giraffe_acacia':(24,0),'lion_sahara':(39,-1),'meerkat_star':(-20,0)}

SUBJECTS={'giraffe','giraffe_acacia','giraffe_diamond','rhino_sahara','rhino_crystal','rhino','rhino_lava','rhino_earth','rhino_dino','tortoise_gemshell'}
SUBJECTS.update(['flamingo_peacock','flamingo_thunderbird','elephant_dino','jackal_odin','flamingo','flamingo_phoenix','jackal_ocean','flamingo_dino','lion_ocean',"flamingo_frost","meerkat_storm","lion_moon","lion_sahara","lion_shadow","cheetah","cheetah_thunder","cheetah_lightning","elephant_war","elephant_ocean","jackal_dino","meerkat_dino","lion","lion_dino"])
def _mask(k,sg,v,t,h,N=150):
 X,Y,W,H=LANDMARKS[k]
 if sg<0:
  dx,dy=OFFSIDE.get(k,(0,0));X+=dx;Y+=dy
 span=max(.045,float(h[1]-v[:,1].min()))*1.3
 base=np.array([[sg*.6,.8,0],[0,0,-1],[.8*sg,-.6,0]])
 delta=np.array([.54,.62,0])*N+np.array([75-X,75-Y,0])
 aligned=(v-h)@base.T*(N/span)+delta
 raster=aligned[t]
 lo=np.maximum(np.floor(raster[:,:,:2].min(1)).astype(int),0)
 hi=np.minimum(np.ceil(raster[:,:,:2].max(1)).astype(int),N-1)
 size=(hi-lo+1).clip(0,N)
 count=np.prod(size,axis=1)
 ids=np.repeat(np.arange(len(t)),count)
 o=np.arange(len(ids))-np.repeat(np.cumsum(count)-count,count)
 i=lo[ids,0]+o%size[ids,0];j=lo[ids,1]+o//size[ids,0]
 p=raster[ids,0,:];A=raster[ids,1,:]-p;B=raster[ids,2,:]-p
 denom=A[:,0]*B[:,1]-B[:,0]*A[:,1]
 den=np.where(abs(denom)<1e-7,1.,denom)
 x=i-p[:,0];y=j-p[:,1]
 u=(x*B[:,1]-y*B[:,0])/den;w=(y*A[:,0]-x*A[:,1])/den
 valid=(u>=-.00001)&(w>=-.00001)&(u+w<=1.00001)&(abs(denom)>1e-7)
 depth=p[:,2]+u*A[:,2]+w*B[:,2]
 order=np.where(valid)[0];order=order[np.argsort(depth[order])]
 d=np.zeros((N,N),float)-1e4;d[j[order],i[order]]=depth[order]
 chosen=np.where(valid & (depth>=d[j,i]))[0]

 # Use only faces that project near the visible eye, with a smooth
 # roll-off for the lower eyelid, muzzle and nearest cheek.
 y,x=np.mgrid[-75:75,-75:75]
 R=np.sqrt((x/W)**2+(y/H)**2)
 sel=(R[j[chosen],i[chosen]]<1.04)
 if k in ('jackal_ocean','flamingo_dino','lion_ocean'):
  # A few broken triangles open through to the far side of the skull.
  # Recover the orbital rim without pulling those distant vertices.
  depths=depth[chosen]
  center=np.median(depths[sel])
  sel &= abs(depths-center)<max(H,W)*1.5
 tri=ids[chosen[sel]]
 if len(tri)==0:return np.zeros(len(v))
 vertices=np.unique(t[tri])
 samples=aligned[vertices]
 # Transfer to co-located UV seams and feather the entire contour in 3D.
 r=max(3.,min(H,W)*.58)
 near=np.where(((aligned>samples.min(0)-r)&(aligned<samples.max(0)+r)).all(axis=1))[0]
 mask=np.zeros(len(v))
 for a in range(0,len(near),128):
  b=near[a:a+128]
  dist=np.sqrt(np.sum((aligned[b,None,:]-samples[None,:,:])**2,axis=2).min(axis=1))
  f=np.clip(1.-dist/r,0,1)
  mask[b]=f*f*(3.-2.*f)
 return mask
def periocular(k):
 d=Path(__file__).resolve().parent/k
 h=np.array(json.load(open(d/'orig.json'))['head'])
 with np.load(d/'orig.npz') as source:
  v=source['x'];a=source['a']
 return np.maximum(*[_mask(k,side,v,a,h) for side in (1,-1)])
def adjust(k,P,W):
 if k not in SUBJECTS:return W
 head=list(P).index('head')
 amount=periocular(k)
 idx=(amount>1.e-7)&(W[:,head]<(255 if W.max()>1.01 else 1.))
 upper=255 if W.max()>1.01 else 1.
 w=W[idx].astype(float)/upper
 w*=1.-amount[idx,None]
 w[:,head]+=amount[idx]
 keys=np.argpartition(-w,3,axis=1)[:,:4]
 r=np.take_along_axis(w,keys,axis=1)
 r=np.rint(255.*r/r.sum(axis=1,keepdims=True))
 r[np.arange(len(w)),r.argmax(axis=1)]+=255.-r.sum(axis=1)
 w.fill(0.);np.put_along_axis(w,keys,r*(upper/255.),axis=1)
 W[idx]=w
 return W
