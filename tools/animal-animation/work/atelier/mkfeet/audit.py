import numpy as np,json,sys
from pathlib import Path
D=Path('work/atelier/meerkat')
K=D.parent/'mkfeet'
g=json.load(open(D/'rig.json'));names=list(g['P']);P=np.array(list(g['P'].values()))
S=np.load(D/'skin.npz');O=np.load(D/'orig.npz');A=np.load(D/'poses.npz')
W=A['weights'];F=S['a'];X=S['x']
CS=list(g['clips']);Z=[A[c] for c in CS];off=np.cumsum([0]+[len(z) for z in Z]);Z=np.vstack(Z);L=[(k,t+1) for k in CS for t in range(len(A[k]))]

sys.path.insert(0,'work/atlas');import check
def quant(w):
 q=np.rint(w*255).astype(np.int32)
 q[np.arange(len(w)),w.argmax(1)]+=255-q.sum(1)
 return q/255
def mag(x): return np.sqrt((x*x).sum(-1))
def norm(x):return x/np.maximum(mag(x)[...,None],1e-10)
def getM(z):
 R=check.matrix(norm(z[:,:,3:].astype(float)));b=z[:,:,:3]-np.einsum('tbij,bj->tbi',R,P)
 return np.concatenate([R,b[:,:,:,None]],-1)
def val(F,X,W,Z,stats=False):
 low=(X[:,2]<1.65)|(W[:,[16,17,18,19,41]].sum(1)>.001)
 fids=np.where(low[F].any(1))[0]
 E=np.unique(np.sort(np.vstack([F[fids][:,[0,1]],F[fids][:,[0,2]],F[fids][:,[1,2]]])),axis=0)
 M=getM(Z).astype('f')
 V,tri=np.unique(F[fids],return_inverse=True);tri=tri.reshape(-1,3)
 ee=np.searchsorted(V,E)
 A=np.cross(X[F[fids,1]]-X[F[fids,0]], X[F[fids,2]]-X[F[fids,0]])
 area=mag(A);normals=norm(A).astype('f')
 widths=mag(X[E[:,1]]-X[E[:,0]])
 T=(np.column_stack((X[V],np.ones(len(V))))[:,None,:]*W[V,:,None]).reshape(len(V),-1).T.astype('f')
 fW=W[F[fids]].mean(1).astype('f')
 p=np.full((len(fids),),1.,dtype='f');ti=np.zeros(len(fids),int)
 sh=np.ones(len(E));ex=sh.copy();si=np.zeros(len(E),int);ei=si.copy();floors=[]
 for k in range(0,len(Z),32):
  b=M[k:k+32];N=len(b)
  y=(b.transpose(0,2,1,3).reshape(N*3,-1)@T).reshape(N,3,-1)
  floors.append(y[:,2].min(1))
  r=(b[:,:,:,:3].transpose(0,2,3,1).reshape(N*9,-1)@fW.T).reshape(N,3,3,-1)
  u=np.einsum('tijf,fj->tif',r,normals)
  a,b,c=y[:,:,tri].transpose(3,0,1,2)
  val=np.einsum('tif,tif->tf',np.cross(b-a,c-a,axis=1),u)/np.maximum(area,1e-12)
  t=val.argmin(0);lo=val.min(0);ti[lo<p]=t[lo<p]+k;p=np.minimum(p,lo)
  de=y[:,:,ee[:,1]]-y[:,:,ee[:,0]];de=np.sqrt(np.einsum('tif,tif->tf',de,de))/np.maximum(1e-10,widths)
  lo=de.min(0);hi=de.max(0);si[lo<sh]=de.argmin(0)[lo<sh]+k;ei[hi>ex]=de.argmax(0)[hi>ex]+k;sh=np.minimum(sh,lo);ex=np.maximum(ex,hi)
 floors=np.concatenate(floors)
 print('floor',floors.min(),L[floors.argmin()],'bad',(p<0).sum(),'area',np.sum(area[p<0])/2,'min',p.min(),'low',(p<.22).sum(),'short',(sh<.4).sum(),'long',(ex>2).sum(),flush=True)
 if stats:
  for ids,scores,times,wids,labels in [(F[fids],p,ti,area,'faces'),(E,sh,si,widths,'short'),(E,-ex,ei,widths,'long')]:
   print(labels,flush=True)
   for i in np.argsort(scores)[:16]:
    print(ids[i],round(float(scores[i]),3),L[times[i]],round(float(wids[i]),4),X[ids[i]].mean(0).round(2),flush=True)
 return fids,p,ti,E,widths,sh,si,ex,ei
if __name__=='__main__':
 res=val(F,X,quant(W),Z,True);np.savez(K/'bad.npz',**dict(zip('f p ti E widths sh si ex ei'.split(),res)))
