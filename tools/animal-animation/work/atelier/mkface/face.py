import sys,os,json
from pathlib import Path
for name in ('OPENBLAS_NUM_THREADS','MKL_NUM_THREADS','OMP_NUM_THREADS'):os.environ[name]='1'
sys.dont_write_bytecode=True
import numpy as np
out=Path.cwd()
sys.path.insert(0,str(out.parent))
import skin,eyes
from smooth import mat
d=out.parent/'meerkat'
J=json.loads((d/'rig.json').read_text())
P=np.array(list(J['P'].values()))
I=list(J['P']).index;B=list(J['P'])
z=np.load(d/'poses.npz')
orig=np.load(d/'orig.npz')
V=orig['x'];N=len(V);w=z['weights'][:N];F=orig['a'];X,Y,Z=V.T
edges=np.stack((F.ravel(),F[:,[1,2,0]].ravel()),axis=1)
c=skin.components(edges,N)
head=I('head');jaw=I('Jaw')

data=np.concatenate([z[key] for key in J['clips']]).astype(float)
keys=[(key,t+1) for key in J['clips'] for t in range(len(z[key]))]
R=mat(data[:,:,3:])
T=data[:,:,:3]-np.einsum('tfij,fj->tfi',R,P)
RH=R[:,head].transpose(0,2,1)

a=eyes.periocular('meerkat')
nose=(Z>4.171)&(Y<-1.404)
eaL=(X>.68)&(Z>4)
eaR=(X<-.68)&(Z>4)
mouth=(abs(X)<.189)&(Z>3.9)&(Z<4.054)&(Y<-1.26)
def patch():
    W=w.copy()
    def curve(x,r,t):
        u=np.clip((x-r)/(t-r),0,1)
        return u*u*(3-2*u)
    ear=.704*curve(abs(X),.32,.695)*curve(Y,-.919,-.62)
    ear*=curve(Z,3.966,4.105)*(1.-a)
    ear=np.round(255*ear)/255
    chin=.395*curve(-Y,.985,1.29)*curve(abs(X),.38,.14)*np.clip((4.153-Z)/.169,0.,1.)
    chin=np.round(255*chin)/255
    keep=Z>3.90
    W[keep]=0.
    W[keep,I('EarL')]=(ear*(X>0))[keep]
    W[keep,I('EarR')]=(ear*(X<0))[keep]
    W[keep,I('Jaw')]=chin[keep]
    W[keep,I('Crest')]=w[keep,I('Crest')]*(a[keep]==0)
    W[keep,head]=1.-W[keep].sum(1)
    bridge=(Z>=3.536)&(Z<=3.90)
    blend=np.clip((Z-3.566)/.408,0,1)
    t=blend
    mid= .75*t*(1.-t)
    W[bridge]=0.
    W[bridge,I('Occiput')]=np.round(mid[bridge]*255)/255
    W[bridge,head]=np.round((t-.425*mid)[bridge]*255)/255
    W[bridge,I('neck1')]=1-W[bridge].sum(1)
    collar=(X>.22)&(X<.375)&(Y>-.50)&(Y<-.418)&(Z<3.624)
    W[collar]=w[collar]
    W[3952]=0.
    W[3952,[3,4,5,40]]=np.array([1.,242.,4.,8.])/255.
    W[3951]=W[3952]
    W[829,4]-=2/255.
    W[829,5]+=2/255.
    return W
W=patch()
rows=np.flatnonzero(abs(W-w).sum(1)>1e-8)
ids=np.flatnonzero((Z>3.88)|np.isin(np.arange(N),F[np.isin(F,rows).any(1)]))
tri=F[np.isin(F,rows).any(1)]
edges=np.unique(np.sort(edges[np.isin(edges,rows).any(1)],axis=1),axis=0)
normal=np.cross(V[tri[:,1]]-V[tri[:,0]],V[tri[:,2]]-V[tri[:,0]])
area=np.linalg.norm(normal,axis=1)
valid=area>1e-8
tri=tri[valid];normal=normal[valid];area=area[valid]
length=np.linalg.norm(V[edges[:,0]]-V[edges[:,1]],axis=1)
keep=length>.001
edges=edges[keep];length=length[keep]
pnew=np.array([0,-1.022,4.103])
delt=pnew-P[jaw]
T[:,jaw]+=np.einsum('tij,j->ti',R[:,head]-R[:,jaw],delt)
data[:,jaw,:3]+=np.einsum('tij,j->ti',R[:,head],delt)
P[jaw]=pnew
inverse=np.full(N,-1);inverse[ids]=np.arange(len(ids))
def surf(test):
    # Evaluate each modified surface in head coordinates at every action frame.
    cols=np.where(test[ids].max(0)>0)[0]
    coeff=np.column_stack((V[ids],np.ones(len(ids))))
    basis=(coeff[:,None]*test[ids][:,cols,None]).reshape(len(ids),-1)
    normalWeights=test[tri].mean(1)[:,cols]
    rj=R[:,cols];tj=T[:,cols]
    RH=R[:,head].transpose(0,2,1)
    result={}
    def peak(key,values,indices,sign=1):
        i,j=np.unravel_index(np.argmax(sign*values),values.shape)
        value=float(values[i,j])
        if key not in result or value*sign>result[key][0]*sign:result[key]=[value,keys[b+i],np.asarray(indices[j]).tolist()]
    for b in range(0,len(keys),128):
        s=slice(b,b+128)
        matrix=np.concatenate((rj[s],tj[s,:,:,None]),axis=-1)
        matrix=matrix.transpose(0,2,1,3).reshape(-1,basis.shape[1])
        xx=(matrix@basis.T).reshape(-1,3,len(ids)).transpose(0,2,1)
        norms=rj[s].transpose(0,2,3,1).reshape(-1,len(cols))@normalWeights.T
        ref=np.einsum('tijf,fj->tfi',norms.reshape(-1,3,3,len(tri)),normal)
        A,B,C=xx[:,inverse[tri]].transpose(2,0,1,3)
        actual=np.cross(B-A,C-A)
        signed=(actual*ref).sum(2)/area[None,:]**2
        stretch=np.linalg.norm(xx[:,inverse[edges[:,1]]]-xx[:,inverse[edges[:,0]]],axis=-1)/length[None,:]
        peak('worst_normal',signed,tri,-1)
        peak('max_expansion',stretch,edges)
        peak('max_compression',stretch,edges,-1)
        # Surface displacement relative to rigid head
        local=(xx-T[s,None,head])@R[s,head]
        delta=np.linalg.norm(local-V[ids],axis=-1)
        for region,mask in [('eyes',a>.01),('nose',nose),('chin',mouth),('EarL',eaL),('EarR',eaR)]:
            if not mask[ids].any():continue
            peak(region,delta[:,mask[ids]],ids[mask[ids]])
    return result
if __name__=='__main__':
    report=dict(rows=len(rows),frames=len(keys),faces=len(tri),after=surf(W))
    print(json.dumps(report),flush=True)
    if '--full' in sys.argv:
        report['before']=surf(w)
        print(json.dumps(report['before']),flush=True)
    if report['after']['worst_normal'][0]>0 and '--save' in sys.argv:
        np.savez(out/'changes.npz',rows=rows,updated=W[rows],names=B,jaw=pnew)
        (out/'test.json').write_text(json.dumps(report,indent=2))

