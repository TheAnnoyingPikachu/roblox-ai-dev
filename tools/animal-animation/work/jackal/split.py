from jwbase import *
X=list(v)
islands=list(cl)
W=list(w)
edges={}
faces=[]
for tri in a:
 z=v[tri,2]
 if not (min(z)<.45 and 1.<max(z)<1.61 and cl[tri[0]] in (6653,6278,6803)):
  faces.append(tri);continue
 isolated=np.where((z<.45)==((z<.45).sum()==1))[0][0]
 i,j,k=np.roll(tri,-isolated)
 def mid(u,vv):
  edge=tuple(sorted([int(u),int(vv)]))
  if edge not in edges:
   edges[edge]=len(X);X.append((v[u]+v[vv])*.5);W.append((w[u]+w[vv])*.5);islands.append(cl[u])
  return edges[edge]
 h,l=mid(i,j),mid(i,k)
 faces.extend([[i,h,l],[h,j,k],[h,k,l]])
X=np.asarray(X)
X[5865]=[.579,.319,.027];X[6770]=[.612,.342,.032]
np.savez(D+'split.npz',x=X,a=np.array(faces),w=np.array(W),n=names,cl=np.array(islands),edge=np.array(list(edges)))
print(len(X),len(faces))
