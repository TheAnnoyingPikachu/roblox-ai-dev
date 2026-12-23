from slices import *
import networkx as nx
from collections import defaultdict
def seg():
 v=x[a];mid=v.mean(1)
 n=np.cross(v[:,1]-v[:,0],v[:,2]-v[:,0])
 ln=np.linalg.norm(n,axis=1)
 n=n/np.maximum(ln[:,None],1e-11)
 # Vertical surfaces along the armpit and the sides of the ribcage
 def field(mid):
  w,b,h=np.array(mid).T;w=np.abs(w);b=-b
  keys=np.array([[1.85,.39,1.13,.38,.99],[2.37,.36,1.115,.405,1.04],[2.47,.319,1.089,.397,1.047],[2.58,.310,1.091,.399,.96],[2.72,.298,1.048,.377,.873],[2.83,.302,1.006,.414,.70],[2.90,.294,1.027,.446,.55],[3.10,.287,1.046,.414,.524],[3.25,.292,1.073,.37,.476],[3.46,.29,1.067,.363,.49]])
  fx,fy,bx,by=[np.interp(h,keys[:,0],c) for c in keys.T[1:]]
  d0=w-fx-(fy-b)*(bx-fx)/(fy-by)
  d1=b-by+1.4*(w-bx)
  d2=np.where(h<2.72, .68*(b-fy)+.33*(w-fx)-.018, np.minimum((b-fy)*.82+.4*(w-fx),np.maximum(w-.267,(b-1.205)*1.6)))
  ret=np.minimum(np.where(b>fy,d2,d0),d1)
  ret=np.where(h<2.465,b-1.19+np.clip(h-2.4,0,.065)*1.43,ret)
  ret=np.minimum(ret,w-.095)
  ret=np.where((b<1.18)&(w<.242),-.15,ret)
  ret=np.minimum(ret,np.minimum(3.445-h,h-2.024))
  return ret
 s=field(mid)
 base=(np.abs(mid[:,0])>.045)&(np.abs(mid[:,0])<.81)&(mid[:,1]<-.28)&(mid[:,2]>1.903)&(mid[:,2]<3.6)
 e=defaultdict(list)
 for j,f in enumerate(a):
  for i in range(3): e[tuple(sorted([f[i],f[i-1]]))].append(j)
 g=nx.DiGraph()
 for j in np.where(base)[0]:
  c=(abs(s[j])/.057)**1.5*ln[j]*26.0
  if abs(s[j])>.058:c+=.7
  if s[j]>0:g.add_edge('arm',j,capacity=c)
  else:g.add_edge(j,'chest',capacity=c)
 for (i,j),fs in e.items():
  if not any(base[f] for f in fs): continue
  for f in fs:
   for t in fs:
    if f==t:continue
    crease=np.dot(n[f]-n[t],mid[t]-mid[f])/(np.linalg.norm(mid[t]-mid[f])+1e-6)
    d=np.linalg.norm(x[j]-x[i])
    cost=d*(.018+np.exp(-4*max(0,crease)))*(.2 if (x[i,2]+x[j,2])*.5>3.38 else 1)
    if not base[t]:g.add_edge(t,'chest',capacity=1e3)
    g.add_edge(f,t,capacity=cost)
 _,(arms,torso)=nx.minimum_cut(g,'arm','chest')
 F=np.array([j in arms for j in range(len(a))])
 g2=nx.Graph()
 for k,fs in e.items():
  if len(fs)==2 and not F[fs].any():g2.add_edge(*fs)
 big=max(nx.connected_components(g2),key=len)
 F[base]=True;F[list(big)]=False
 F[(mid[:,2]<2.04)|(mid[:,2]>3.55)]=False
 return F,e
def analyze(F,e):
 m=nx.Graph()
 for k,fs in e.items():
  if len(set(F[fs]))>1:m.add_edge(*k)
 for cc in sorted(nx.connected_components(m),key=len,reverse=True):
  print(len(cc),'boundary exceptions',[(i,m.degree(i)) for i in cc if m.degree(i)!=2])
  i=min(cc,key=lambda i:x[i,2])
  w=list(nx.dfs_preorder_nodes(m,i))
  p=[]
  for i in w:
   if not p or np.linalg.norm(x[p[-1]]-x[i])>.047:p.append(i)
  print(' '.join('%d/%d/%d'%tuple(x[i]*100) for i in p))
 print(F.sum(),'faces',len(set(a[F].ravel())&set(a[~F].ravel())),'shared points')
 for F1 in [F,~F]:
  mesh=nx.from_edgelist(np.vstack([a[F1,0:2],a[F1,1:3]]))
  print('connected',[(len(cc),np.round(x[list(cc)].mean(0),2).tolist()) for cc in sorted(nx.connected_components(mesh),key=len,reverse=True)[:9]])
if __name__=='__main__':
 F,e=seg()
 np.save(d.parent/'sentry'/'group.npy',F)
 analyze(F,e)
