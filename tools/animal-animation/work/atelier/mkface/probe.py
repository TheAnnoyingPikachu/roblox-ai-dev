from face import *

def getscore(W,ids,tri,frames):
    cols=np.flatnonzero(W[ids].max(0)>1e-8)
    mat=np.concatenate((R[frames][:,cols],T[frames][:,cols,:,None]),axis=-1)
    basis=(np.column_stack((V[ids],np.ones(len(ids))))[:,None]*W[ids][:,cols,None]).reshape(len(ids),-1)
    xx=(mat.transpose(0,2,1,3).reshape(-1,basis.shape[1])@basis.T).reshape(-1,3,len(ids)).transpose(0,2,1)
    dw=np.maximum(W[tri].mean(1)[:,cols],0.)
    norm=np.cross(V[tri[:,1]]-V[tri[:,0]],V[tri[:,2]]-V[tri[:,0]])
    ref=np.einsum('tijk,fk,fj->tfi',mat.transpose(0,2,3,1)[:,:,:3,:],dw,norm,optimize=True)
    inv=np.full(N,-1);inv[ids]=np.arange(len(ids))
    A1,B1,C1=xx[:,inv[tri]].transpose(2,0,1,3)
    actual=np.cross(B1-A1,C1-A1)
    signed=(actual*ref).sum(2)/((norm**2).sum(1)[None,:]+1e-24)
    return signed.min(0)
if __name__=='__main__':
    frames=np.array([i for i,(k,t) in enumerate(keys) if k in ['Groom','Scratch','Drink','sunfall','die','Knockout','Yawn','Heavy','watch','Shake'] and t%3==1])
    f=F[(Z[F].min(1)<3.88)&(Z[F].max(1)>3.54)]
    v=np.unique(f)
    a1=getscore(W,v,f,frames)
    a0=getscore(w,v,f,frames)
    for j in np.argsort(a1)[:9]:print(f[j],a1[j].round(3),a0[j].round(3),V[f[j]].round(4))
