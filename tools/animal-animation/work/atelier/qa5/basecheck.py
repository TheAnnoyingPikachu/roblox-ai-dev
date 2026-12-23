import numpy as np,json
from pathlib import Path
D=Path('work/atelier');Q=D/'qa5'
data=np.load(Q/'basalt.npz');k='rhino_earth';P=json.load(open(D/k/'rig.json'))['P']
z=np.load(D/k/'poses.npz');names=list(P)
x=data['x'];a=data['a'];w=data['w'];parts=data['parts'];comp=data['component'].tolist()
vc=np.zeros(len(x),int);vc[a]=parts[:,None]
tracks=[name for name in z.files if z[name].ndim==3];poses=np.concatenate([z[n] for n in tracks]).astype(float)
def take(i):
 for name in tracks:
  if i<len(z[name]):return name,i
  i-=len(z[name])
def deformed(ids):
 out=np.zeros((len(poses),len(ids)))
 for b in np.flatnonzero(w[ids].max(axis=0)>1e-8):
  idx=np.flatnonzero(w[ids,b]>0);jj=ids[idx];t=poses[:,b]
  r,i,j,k=t[:,3:].T;Z=np.stack((2*(i*k-r*j),2*(j*k+r*i),1-2*(i*i+j*j)),axis=1)
  out[:,idx]+=((Z@(x[jj]-np.array(P[names[b]])).T)+t[:,2:3])*w[jj,b]
 return out
for j,part in enumerate(comp):
 ids=np.where(vc==j)[0]
 p=deformed(ids);ix,k0=np.unravel_index(p.argmin(),p.shape)
 if p.min()<-.0001 or 'Sole' in part or 'Toes' in part or part=='Lower lip':
  print(part,round(p.min(),4),take(ix),x[ids[k0]].round(3), (p.min(axis=1)<-.001).sum())
print(len(poses))
