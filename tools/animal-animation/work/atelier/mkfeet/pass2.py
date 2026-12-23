from profilefeet import *
import time
t0=time.time()
q=np.load(K/'bad.npz');f=q['f'];E=q['E'];l=q['widths']
bad=F[f[q['p']<.36]]
ed=E[(q['sh']<.58)|(q['ex']>1.48)]
target=np.unique(np.r_[bad.ravel(),ed.ravel()]);target=target[(X[target,2]>.185)&(X[target,2]<1.94)]
if 'dense' in sys.argv:
 target=np.unique(F[np.isin(F,target).any(1)]);target=target[(X[target,2]>.19)&(X[target,2]<1.94)]
def prior():
 pri=W.copy()
 ref=profile(X,W,names)
 mix=np.clip((.84-X[:,2])/.24,0,1)*.54
 pri=pri*(1-mix[:,None])+ref*mix[:,None]
 top=np.argsort(-pri,axis=1)[:,4:];np.put_along_axis(pri,top,0.,axis=1)
 pri=pri/pri.sum(1,keepdims=True)
 base=quant(W)
 base[target]=quant(pri)[target]
 return base
base=np.load(K/'attempt1.npz')['weights']
def solve(W0,edit,times,sched):
 tris=F[np.isin(F,edit).any(1)]
 e=E[np.isin(E,edit).any(1)]
 v=np.unique(tris);e=np.searchsorted(v,e);tris=np.searchsorted(v,tris);mid=np.isin(v,edit)
 print('Dimensions',len(edit),len(v),len(tris),len(e),len(times),flush=True)
 x=X[v]
 a,b,c=x[tris].transpose(1,0,2);raw=np.cross(b-a,c-a);area=np.maximum(mag(raw),1e-12);no=raw/area[:,None]
 le=np.maximum(mag(x[e[:,1]]-x[e[:,0]]),1e-8)
 g=np.argsort(-base[v],axis=-1)[:,:4]
 initial=np.take_along_axis(W0[v],g,axis=1)
 w=initial.copy();active=(np.take_along_axis(base[v],g,axis=1)>0)&mid[:,None]
 m=getM(Z[times]);r=m[:,:,:,:3]
 bn=np.einsum('tvkij,vj->tvki',m[:,g],np.column_stack([x,np.ones(len(v))]))
 rot=r.transpose(0,2,3,1).reshape(-1,len(names))
 ix=np.arange(len(v))
 def observe(w):
  y=np.einsum('tvki,vk->tvi',bn,w)
  table=np.zeros((len(v),len(names)));np.put_along_axis(table,g,w,1)
  u=(rot@table.T).reshape(len(times),3,3,len(v))
  a,b,c=tris.T
  rr=(u[:,:,:,a]+u[:,:,:,b]+u[:,:,:,c])/3
  normals=np.einsum('tijf,fj->tfi',rr,no)
  sp=np.cross(y[:,b]-y[:,a],y[:,c]-y[:,a])
  value=np.einsum('tfi,tfi->tf',sp,normals)/area
  vec=y[:,e[:,1]]-y[:,e[:,0]]
  length=mag(vec)/le
  return value,normals,sp,y,length,vec
 def move(dw,cnt,vid,G,err,scale):
  ok=active[vid]
  for _ in range(3):
   grad=(G-(G*ok).sum(-1,keepdims=True)/ok.sum(-1,keepdims=True).clip(1))*ok
   ok=ok&((grad*err[:,None,None]>0)|(w[vid]>.0000001))
  delta=scale*grad*(err/(np.square(grad).sum((1,2))+.0001))[:,None,None]
  np.add.at(dw,vid,delta/np.maximum(1,np.abs(delta).max(2,keepdims=True)/.024))
  np.add.at(cnt,vid,scale)
 best=1e8;keep=w.copy()
 for j,(margin,short,long) in enumerate(sched):
  val,n,s,y,length,vec=observe(w);lo=val.min(0)
  if j%5==0 or j==len(sched)-1:
   qw=quant(w);qv,_,_,_,ql,_=observe(qw)
   qlmin=ql.min(0);qlmax=ql.max(0);qa=qv.min(0)
   score=np.sum(np.maximum(.16-qa,0)**2)*8+np.sum(qa<0)*20+np.sum(np.maximum(.49-qlmin,0)**2)+np.sum(np.maximum(qlmax-1.53,0)**2)
   if score<best:best=score;keep=qw
   if j%10==0 or j==len(sched)-1:print(j,'folds',np.sum(qa<0),round(qa.min(),4),'edges',round(qlmin.min(),3),round(qlmax.max(),3),'score',round(score,3),'time',round(time.time()-t0,2),flush=True)
  dw=np.zeros_like(w);cnt=np.zeros(len(w))
  fi=np.where(lo<margin)[0];fr=val[:,fi].argmin(0);vid=tris[fi]
  N=n[fr,fi];xyz=y[fr[:,None],vid]
  dxyz=np.cross(np.roll(xyz,-1,axis=1)-np.roll(xyz,-2,axis=1),N[:,None])
  grad=np.einsum('fvki,fvi->fvk',bn[fr[:,None],vid],dxyz)
  grad+=np.einsum('fvkij,fj,fi->fvk',r[fr[:,None,None],g[vid]],no[fi],s[fr,fi])/3
  grad/=area[fi,None,None]
  move(dw,cnt,vid,grad,margin-lo[fi],1)
  for tar,op,rd in [(short,np.less,np.argmin),(long,np.greater,np.argmax)]:
   idx=rd(length,axis=0);ext=length[idx,np.arange(len(e))]
   ei=np.flatnonzero(op(ext,tar));fr=idx[ei];vid=e[ei]
   dxy=norm(vec[fr,ei])/le[ei,None];grad=np.einsum('fvki,fi->fvk',bn[fr[:,None],vid],dxy)
   grad[:,0]*=-1
   move(dw,cnt,vid,grad,tar-ext[ei],.34)
  w=np.maximum(0.,w+dw/np.maximum(1,cnt**.73)[:,None]*.62)
  w/=w.sum(1,keepdims=True)
 out=W0.copy();out[v]=0.
 out[v[:,None],g]=keep
 return out
def seed(q):
 return np.unique(np.r_[q['ti'][q['p']<.29],q['si'][q['sh']<.58],q['ei'][q['ex']>1.47]])
if __name__=='__main__':
 q=np.load(K/'attempt1.npz');times=seed(q);target=np.unique(np.r_[F[q['f'][q['p']<.255]].ravel(),E[(q['sh']<.44)|(q['ex']>1.58)].ravel()]);target=target[(X[target,2]>.19)&(X[target,2]<1.95)]
 w=base.copy()
 for phase in range(3):
  w=solve(w,target,times,[(.142,.34,1.72)]*95+[(.102,.27,1.85)]*35+[(.08,.23,1.95)]*35)
  res=val(F,X,w,Z,True);q=dict(zip('f p ti E widths sh si ex ei'.split(),res))
  np.savez(K/('pass%d.npz'%phase),weights=w,**q)
  times=seed(q)
  target=np.unique(np.r_[F[q['f'][q['p']<.3]].ravel(),E[(q['sh']<.51)|(q['ex']>1.55)].ravel()])
  target=target[(X[target,2]>.18)&(X[target,2]<1.95)]
