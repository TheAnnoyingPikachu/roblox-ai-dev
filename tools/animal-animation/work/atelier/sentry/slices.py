import numpy as np
from pathlib import Path
d=Path('work/atelier/meerkat')
o=np.load(d/'orig.npz')
x=o['x'];a=o['a'];uv=np.load(d.parent/'bridge/cache/meerkat.npz')['uv']
def lines(h):
 f=x[a];ids=(f[:,:,2].min(1)<=h)&(h<f[:,:,2].max(1))
 f=f[ids];e=np.roll(f,1,1);i=(e[:,:,2]>h)!=(f[:,:,2]>h)
 f=f[i];e=e[i];p=(f+(e-f)*((h-f[:,2])/(e[:,2]-f[:,2]))[:,None])[:,:2].round(5).reshape((-1,2,2))
 import networkx as nx
 graph=nx.Graph();graph.add_edges_from([(tuple(i),tuple(j)) for i,j in p])
 for cc in nx.connected_components(graph):
  pt=min(cc,key=lambda i:i[0])
  w=np.array(list(nx.dfs_preorder_nodes(graph,pt)))
  yield w
if __name__=='__main__':
 for h in [1.98,2.2,2.37,2.47,2.62,2.72,2.88,3.10,3.26,3.42,3.55]:
  print(h)
  for w in lines(h):
   w=w[(w[:,0]>=-.02)&(w[:,1]<.01)]
   if len(w)==0:continue
   p=[]
   for i in w:
    if not p or sum((p[-1]-i)**2)>.0025:p.append(i)
   print(' '.join('%d/%d'%tuple(i*100) for i in p))
