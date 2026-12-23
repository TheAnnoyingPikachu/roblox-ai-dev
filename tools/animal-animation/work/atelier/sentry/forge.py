from pathlib import Path
import os,sys
os.environ['OPENBLAS_NUM_THREADS']='1'
import numpy as np,json,shutil
from collections import defaultdict
D=Path('work/atelier').resolve()
k='meerkat';q=D/'sentry';d=D/k;dest=q/'intermediate'/k;dest.mkdir(parents=True,exist_ok=True)
m=np.load(d/'skin.npz');g=json.load(open(d/'rig.json'));p=g['P'];parents=g['parents']
ns=list(p);z=np.load(d/'poses.npz')
data=np.load(D/'bridge/cache/meerkat.npz')
oldn=len(data['x'])
for f in ['orig.npz','orig.json','par.json']:shutil.copyfile(d/f,dest/f)
def clamp(x):return np.clip(x,0,1)
def smooth(x):x=clamp(x);return x*x*(3-2*x)
def origUV():
 a=m['a'];orig=m['src'];e=m['edges'];s=data['a'][orig]
 u=data['uv'][orig];v=[]
 for i in range(2):
  idx=a.copy();isnew=a>=oldn
  idx[isnew]=e[a[isnew]-oldn,i]
  mask=(idx[:,:,None]==s[:,None,:]);assert mask.any(2).all()
  v.append(u[np.arange(len(a))[:,None],mask.argmax(2)])
 return .5*(v[0]+v[1])
def geometry():
 x=m['x'].astype('d').copy();a=m['a'].copy();uv=origUV()
 F=np.load(q/'group.npy')[m['src']]
 shared=sorted(set(a[F].ravel())&set(a[~F].ravel()))
 # Split at the armpit crease in the original FBX, with a separate inner wall for each surface.
 old=len(x);ids=np.arange(old);ids[shared]=np.arange(len(shared))+old
 x=np.vstack([x,x[shared]])
 mask=np.zeros(len(x),bool)
 a[F]=ids[a[F]]
 mask[np.unique(a[F])]=True
 assert not set(a[F].ravel())&set(a[~F].ravel())
 bodya=a[~F];steps=defaultdict(list)
 for f in bodya:
  for i in range(3):
   u,v=f[i-1],f[i]
   if ids[u]!=u and ids[v]!=v:steps[tuple(sorted((u,v)))].append((u,v))
 # Follow the torso's open edges in winding order, discarding interior diagonals.
 edges=[f[0] for key,f in steps.items() if len(f)==1]
 assert len(edges)==len(shared),(len(edges),len(shared))
 verts=x.tolist();isarm=mask.tolist();tris=[];extra=[]
 def add(c,arm):
  idx=len(verts);verts.append(c.tolist());isarm.append(arm);return idx
 def tri(i,j,h,arm):
  t=[i,j,h] if not arm else [h,j,i]
  pts=np.array([verts[r] for r in t])
  w,b,l=pts.mean(0)
  # Preserve the tan on the inside of each arm, using small intact fur patches from the source atlas.
  u,v=(.3495,.1419) if arm else ((.3763,.1418) if b<-.87 else (.3421,.1394))
  extra.append(np.array([u,v])+np.column_stack([pts[:,1]-b,pts[:,2]-l])*.012)
  tris.append(t)
 for side in [-1,1]:
  ee=[(u,v) for u,v in edges if x[u,0]*side>0]
  adj=defaultdict(list)
  for u,v in ee:adj[u].append(v);adj[v].append(u)
  assert all(len(v)==2 for v in adj.values())
  for arm in [False,True]:
   center=np.array([side*(.215 if arm else .433),-.775,3.062])
   centroid=np.array([side*.39,-.775,3.06])
   pole=add(center,arm)
   ring={u:(ids[u] if arm else u) for u in adj}
   pts={u:x[u] for u in adj}
   for t in [.33,.68]:
    for _ in range(2):
     pts={u:(.52*pts[u]+.24*(pts[f[0]]+pts[f[1]])) for u,f in adj.items()}
    now={}
    for u in ring:
     c=pts[u]*(1-t)+t*center
     c[0]+=side*(-.03 if arm else .018)*np.sin(t*np.pi)
     now[u]=add(c,arm)
    for u,v in ee:
     tri(ring[v],ring[u],now[u],arm);tri(ring[v],now[u],now[v],arm)
    ring=now
   for u,v in ee:tri(ring[v],ring[u],pole,arm)
 x=np.array(verts);a=np.vstack([a,tris]);uv=np.vstack([uv,extra])
 assert len(a)==len(uv) and len(a)+2880<=20000
 mask=np.array(isarm)
 print('Geometry:',len(x),len(a),'vertices along both seams',len(shared),'caps',len(tris),'arm points',mask.sum())
 np.savez(dest/'skin.npz',x=x,a=a,uv=uv,arms=mask,shared=shared)
 return x,a,mask
def rig():
 p['Jaw']=[0,-1.022,4.103]
 for s,h in [(1,'L'),(-1,'R')]:
  c='leg_f'+h.lower()
  chain=['Scapula'+h,c,'Forearm'+h,'Wrist'+h,'Palm'+h,'Tips'+h]
  for name,before,v in zip(chain,['chest']+chain,[(.301,-.688,3.219),(.446,-.767,3.227),(.478,-.90,2.83),(.309,-1.294,2.474),(.274,-1.332,2.247),(.252,-1.303,2.102)]):
   p[name]=[v[0]*s,v[1],v[2]];parents[name]=before
  for name,before in [('Sleeve'+h,'Scapula'+h),('Elbow'+h,c),('Carpus'+h,'Forearm'+h)]:
   p[name]=p[{'Sleeve':c,'Elbow':'Forearm'+h,'Carpus':'Wrist'+h}[name[:-1]]]
   parents[name]=before
 # Reorder by parent so decompression needs a single traversal.
 order={}
 while len(order)<len(p):
  count=len(order)
  for n,v in p.items():
   if (n not in parents or parents[n] in order):order[n]=v
  assert len(order)>count
 p.clear();p.update(order)
 return list(p)
def paint(X,A,mask):
 names=list(p);I=names.index
 w=np.zeros((len(X),len(names)))
 base=z['weights'].copy()
 if (q/'patch.npz').exists():base=np.load(q/'patch.npz')['weights']
 w[:len(base),[I(n) for n in ns]]=base
 # Ignore the former arm envelopes entirely, including on the ribs.
 for n in ['leg_fl','leg_fr','ForearmL','ForearmR','WristL','WristR']:
  w[:,I(n)]=0.
 y=X[:,2]
 torso=(~mask)&((y>1.91)&(y<3.529))&(X[:,1]<-.18)
 torso|=(~mask)&(w.sum(1)<.5)
 w[torso]=0
 ch=smooth((y-1.90)/.765);neck=smooth((y-2.76)/.761)
 w[torso,I('chest')]=(ch-neck)[torso]
 w[torso,I('spine')]=(1-ch)[torso]
 w[torso,I('neck1')]=neck[torso]
 for u,h in [(1,'L'),(-1,'R')]:
  c='leg_f'+h.lower()
  inds=np.where(mask&(X[:,0]*u>0))[0]
  T=X[inds];w[inds]=0.
  # Cuts through oblique elbows and the carpal taper. Dark claw faces stay rigid.
  def dist(pt,vec):
   vec=np.array(vec)*[u,1,1]
   return (T-np.array(p[pt]))@vec/np.linalg.norm(vec)
  Z=T[:,2]
  el=dist('Forearm'+h,(-.14,-.49,-.87))
  wr=dist('Wrist'+h,(-.24,-.40,-.87))
  s=.77*smooth((Z-2.835)/.865)
  e0=smooth((el+.327)/.365);e1=smooth((el+.05)/.325)
  w0=smooth((wr+.218)/.235);w1=smooth((wr+.025)/.173)
  for key,weight in [('Sleeve'+h,s*(1-e0)),(c,(1-s)*(1-e0)),('Elbow'+h,e0-e1),('Forearm'+h,e1*(1-w0)),('Carpus'+h,e1*(w0-w1)),('Wrist'+h,e1*w1)]:
   w[inds,I(key)]=weight
 assert w.min()>=-1e-8 and w.sum(1).min()>.49
 ix=w.argsort(1)[:,:-4];np.put_along_axis(w,ix,0,1)
 w/=w.sum(1,keepdims=True)
 Q=np.rint(w*255);Q[np.arange(len(Q)),w.argmax(1)]+=255-Q.sum(1);w=Q/255.
 print('paint',w.shape,'max groups',int((w>0).sum(1).max()))
 return w
if __name__=='__main__':
 x,a,mask=geometry();rig();paint(x,a,mask)
