from audit import *
import time
q=np.load(K/(sys.argv[1]+'.npz'));w=np.rint(q['weights']*255).astype(int)
target=F[q['f'][q['p']<.18]]
E=q['E'];ed=E[(q['sh']<.41)|(q['ex']>1.8)]
v=np.unique(np.r_[target.ravel(),ed.ravel()]);v=v[(X[v,2]>.18)&(X[v,2]<1.98)]
ti=np.unique(np.r_[q['ti'][q['p']<.25],q['si'][q['sh']<.5],q['ei'][q['ex']>1.7]])
start=time.time()
v=np.array([5841,6669,6672,2617,2621,2616,2620,6671,121,5969,3925,5837,5968,5842,6670,867,2460,3924,2620,2619,2618])
sys.path.insert(0,'work/atelier')
import densify,audit
p=dict(A);p['weights']=w/255.;densify.densify(p,g,X)
Z=np.vstack([p[k] for k in CS]);audit.L=[(k,round(1+j*(len(A[k])-1)/(len(p[k])-1),2)) for k in CS for j in range(len(p[k]))]
q2=np.load(K/'a4.npz')
ti=np.unique(np.r_[q2['ti'][q2['p']<.24],q2['si'][q2['sh']<.38],q2['ei'][q2['ex']>1.8],np.arange(0,len(Z),73)])
v=np.r_[v,7094,7630,4306,2618,6748,3735,2620,2621,6024,6026,865,867,3456,2463,5838,1818,1817,2460]
m=getM(Z[ti]).astype('f');print(len(v),len(ti),flush=True)
def geo():
 a=np.column_stack([X,np.ones(len(X))])
 B=(a[:,None,:]*w[:,:,None]/255).reshape(len(X),-1).astype('f')
 return (m.transpose(0,2,1,3).reshape(len(ti)*3,-1)@B.T).reshape(len(ti),3,len(X)).transpose(0,2,1)
y=geo()
def update(i,step):
 adj=F[(F==i).any(1)]
 b,c=np.stack([np.roll(f,-np.where(f==i)[0][0])[1:] for f in adj]).T
 nb=np.unique(np.r_[b,c]);cols=np.flatnonzero(w[i]);choices=w[i,cols]
 if i in (5841,6669,6672,2617,2621):cols=np.unique(np.r_[cols,21,22,23,32]); choices=w[i,cols]
 if len(cols)<2:return
 unit=np.eye(len(cols),dtype=int)
 delta=((unit[None]-unit[:,None])*step).reshape(-1,len(cols))
 cand=np.unique(np.r_[choices[None],choices[None]+delta],axis=0)
 cand=np.r_[choices[None],cand[(cand>=0).all(1)]]
 cand=cand[(cand>0).sum(-1)<=4]
 u=np.zeros((len(cand),len(names)),dtype='f');u[:,cols]=cand/255
 loc=(m[:,cols]@np.r_[X[i],1]).astype('f')
 pos=np.einsum('tki,mk->mti',loc,u[:,cols])
 n=np.cross(X[b]-X[i],X[c]-X[i]); area=np.maximum((n*n).sum(1),1e-14)
 surf=np.cross(y[:,b]-y[:,c],y[:,c]-pos[:,:,None])
 # cross(B-A,C-A) = cross(B-C,C-A)
 face=((w[b]+w[c])[None]/255+u[:,None])/3
 rot=m[:,:,:,:3].transpose(0,2,3,1).reshape(-1,len(names))@face.astype('f').reshape(-1,len(names)).T
 nr=np.einsum('tijmf,fj->mtfi',rot.reshape(len(m),3,3,len(u),len(b)),n)
 val=(np.einsum('mtfi,mtfi->mtf',surf,nr)/area).min(1)
 lengths=mag(pos[:,:,None]-y[:,nb])/mag(X[nb]-X[i])
 lo=lengths.min(1);hi=lengths.max(1)
 score=920*np.square(np.maximum(.065-val,0)).sum(-1)+np.square(np.maximum(.39-lo,0)).sum(-1)+np.square(np.maximum(hi-1.58,0)).sum(-1)
 score+=np.maximum(-val,0).sum(-1)*20+np.sum(np.square(cand-choices),1)*.000003
 score[(val<np.minimum(val[0],.01)-1e-5).any(1)]=1e9
 idx=score.argmin()
 if idx and score[idx]<score[0]-1e-7:
  w[i,cols]=cand[idx];y[:,i]=pos[idx]
for step in [26,18,12,9,7,6,5,3,2,2,1,1,1,1,1]:
 for i in v:update(i,step)
 print(step,round(time.time()-start,3),flush=True)
res=val(F,X,w/255,Z,True);out=dict(zip('f p ti E widths sh si ex ei'.split(),res))
np.savez(K/(sys.argv[2]+'.npz'),weights=w/255,**out)
