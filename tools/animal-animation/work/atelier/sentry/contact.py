from mathutils.bvhtree import BVHTree
import numpy as np, sys,json
from pathlib import Path
q=Path('work/atelier/sentry').resolve();d=q/'intermediate/meerkat'
sys.path[:0]=[str(q.parent.parent/'atlas'),str(q.parent)]
import check
m=np.load(d/'skin.npz')
x=m['x'];a=m['a'];arm=m['arms']
g=json.load(open(d/'rig.json'));p=np.array(list(g['P'].values()))
z=np.load(d/'poses.npz');ns=list(g['P']);w=z['weights']
v=np.concatenate([(x[:,None,:]-p)*w[:,:,None],w[:,:,None]],axis=2).reshape((len(x),-1)).astype('f')
mid=x[a].mean(1)
def group(c):
 f=a[c];rows,inv=np.unique(f,return_inverse=True)
 polys=inv.reshape(-1,3).tolist()
 def get(y):return BVHTree.FromPolygons(y[rows].tolist(),polys,all_triangles=True)
 return get
hand=arm[a[:,0]]&(mid[:,2]<2.6)
body=(~arm[a[:,0]])&(mid[:,2]>1.15)&(mid[:,1]<-.15)
R=group(hand&(mid[:,0]<0));L=group(hand&(mid[:,0]>0))
head=group(body&(mid[:,2]>3.45));torso=group(body&(mid[:,2]<=3.45))
summary={}
for key in g['clips']:
 if 'limited' in sys.argv and key not in ['Eat','Chew','Groom','Scratch','Run','Sprint','wake','die','Guard','win','Battle','pounce','Stretch','attack','flare','Shake']:continue
 arr=z[key];n=len(arr);sel=np.unique(np.rint(np.linspace(0,n-1,round(g['clips'][key][1]*12)+1)).astype(int));b=arr[sel]
 trans=np.concatenate([check.matrix(b[:,:,3:]),b[:,:,:3,None]],axis=3).transpose(0,2,1,3).reshape(-1,3,len(ns)*4)
 ys=(trans@v.T).transpose(0,2,1)
 report=[]
 for i,y in zip(sel,ys):
  left,right=L(y),R(y)
  t=torso(y);h=head(y)
  hits=[len(a.overlap(b)) for a,b in [(left,right),(left,h),(right,h),(left,t),(right,t)]]
  if max(hits):report.append([round(float(i)*100/(n-1),1),*hits])
 if report:
  print(key,len(report),np.max(np.array(report)[:,1:],axis=0),report[len(report)//2],flush=True)
  summary[key]=report
(q/'contacts.json').write_text(json.dumps(summary))
