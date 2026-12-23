from probe import *
frames=np.array([i for i,(k,t) in enumerate(keys) if k in ['Groom','Scratch','Drink','sunfall','die','Knockout','Yawn','Heavy','Watch','Shake','pounce','LieCurl','Eat','Run'] and t%5 in (0,2)])
f=F[(Z[F].min(1)<3.9)&(Z[F].max(1)>3.536)]
v=np.unique(f)
tst=W.copy()
def testrow(W,tri,frames):
 f=tri
 v=np.unique(f)
 return getscore(W,v,f,frames)
def refine(W):
 for it in range(18):
  sc=testrow(W,f,frames)
  j=sc.argmin(); row=f[j]; print(it,sc[j],row,flush=True)
  if sc[j]>.23:break
  best=-100;opt=None
  for id in row:
   if not 3.536<Z[id]<3.90:continue
   prior=W[id].copy()
   ng=f[(f==id).any(1)]
   old=testrow(W,ng,frames)
   for n in [3,4,5,40,8 if X[id]>0 else 12]:
    for m in [3,4,5,40,8 if X[id]>0 else 12]:
     if m==n:continue
     for dx in [1,2,3,4,6,8,12,16,26]:
      if prior[m]<dx/255-1e-9:break
      W[id]=prior; W[id,n]+=dx/255;W[id,m]-=dx/255;W[id]=W[id].clip(0,1)
      if (W[id]>1e-8).sum()>4:continue
      s=testrow(W,ng,frames)
      gain=(np.minimum(s,.31)-np.minimum(old,.31)).sum()-.001*dx+min(.35,s.min())-.25*np.maximum(0.,old-s-.2).sum()
      if gain>best and s.min()>sc[j]+.003:
       opt=(id,n,m,dx);best=gain
   W[id]=prior
  if not opt:break
  i,n,m,dx=opt
  W[i,n]+=dx/255;W[i,m]-=dx/255;W[i]=W[i].clip(0,1)
  print('add',i,n,m,dx,flush=True)
refine(tst)
np.savez(out/'optim.npz',ids=np.flatnonzero(np.abs(tst-W).sum(1)>1e-8),weights=tst[np.abs(tst-W).sum(1)>1e-8])
print('final',surf(tst))